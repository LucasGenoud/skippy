import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import '../l10n/l10n.dart';
import '../models/note.dart';
import '../util/network_error.dart';
import '../util/sso_browser.dart' as sso;
import 'local_cache.dart';
import 'starter_notes.dart';

enum AuthStatus { restoring, signedOut, signedIn }

AccountOrigin _existingAccount() => AccountOrigin.existing;

class AuthStore extends ChangeNotifier {
  final ApiClient api;

  AuthStatus status = AuthStatus.restoring;
  AuthUser? user;
  bool busy = false;
  String? error;

  /// True only when the current session came from this installation's saved
  /// token. The notes cache uses this to migrate the one legacy, unscoped
  /// cache exactly once; a fresh login to another server must never claim it.
  bool restoredSession = false;

  /// Set by registration, so the new account's notes store can welcome it.
  AccountOrigin accountOrigin = AccountOrigin.existing;

  /// What registration asked the new account to start with.
  StarterContent starterContent = StarterContent.welcome;

  /// HTTP status of the last auth failure, when it was an [ApiException].
  /// Lets the login screen decide which fields to flag red (401 = both
  /// credentials, 409 = email taken); null for network/other errors.
  int? errorStatus;

  /// The session this device last saved, for code that runs without the app.
  /// Null when signed out. A null [baseUrl] is the build's own default.
  static ({String token, String userId, String? baseUrl})? savedSession(
    SharedPreferences prefs,
  ) {
    final token = prefs.getString(_tokenKey);
    final user = prefs.getString(_userKey);
    if (token == null || token.isEmpty || user == null) {
      return null;
    }
    return (
      token: token,
      userId: AuthUser.fromJson(
        (jsonDecode(user) as Map).cast<String, dynamic>(),
      ).id,
      baseUrl: prefs.getString(_activeUrlKey),
    );
  }

  static const _tokenKey = 'sticky_notes_token';
  static const _userKey = 'sticky_notes_user';
  static const _urlsKey = 'sticky_notes_backend_urls';
  static const _activeUrlKey = 'sticky_notes_active_url';

  /// A web sign-in in flight: its PKCE verifier and the server it started
  /// on, kept across the page load the provider round trip costs.
  static const _ssoPendingKey = 'sticky_notes_sso_pending';

  /// Bytes of randomness in a PKCE verifier (43 base64url characters).
  static const _verifierBytes = 32;

  /// Whether a single sign-on browser session is open.
  bool _ssoOpen = false;

  /// Invalidates authentication work when another attempt or a server/session
  /// switch supersedes it.
  int _authGeneration = 0;

  /// All backend URLs the user has saved.
  List<String> savedUrls = [];

  /// The currently active backend URL.
  String get activeUrl => api.baseUrl;

  /// Opens the provider and returns the URL the sign-in came back on, or
  /// null when it was abandoned. Replaceable so tests need no browser.
  final Future<Uri?> Function(Uri start) _openSso;

  AuthStore({required this.api, Future<Uri?> Function(Uri start)? openSso})
    : _openSso = openSso ?? sso.runSsoBrowser {
    api.onUnauthorized = _onSessionRejected;
  }

  // ── Backend URL management ──────────────────────────────────────────────

  /// Load saved URLs from disk (call early, before [restore]).
  Future<void> loadSavedUrls() async {
    final prefs = await SharedPreferences.getInstance();
    savedUrls = prefs.getStringList(_urlsKey) ?? [];
    final active = prefs.getString(_activeUrlKey);
    if (active != null && active.isNotEmpty) {
      api.baseUrl = active;
    }
    // Ensure the current URL is always in the saved list.
    if (!savedUrls.contains(api.baseUrl)) {
      savedUrls.insert(0, api.baseUrl);
      await prefs.setStringList(_urlsKey, savedUrls);
    }
    notifyListeners();
  }

  /// Switch to a different saved backend URL.
  Future<void> setActiveUrl(String url) async {
    if (url == api.baseUrl) return;
    // Sign out of the current server first.
    await _clearSession();
    api.baseUrl = url;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_activeUrlKey, url);
    notifyListeners();
  }

  /// Add a new backend URL and switch to it.
  Future<void> addUrl(String url) async {
    final normalized = url.trimRight().replaceAll(RegExp(r'/+$'), '');
    if (normalized.isEmpty) return;
    if (!savedUrls.contains(normalized)) {
      savedUrls.add(normalized);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_urlsKey, savedUrls);
    }
    await setActiveUrl(normalized);
  }

  /// Edit a saved URL in place, preserving its position in the list. Editing
  /// the active URL updates the live connection too.
  Future<void> editUrl(String oldUrl, String newUrl) async {
    final normalized = newUrl.trimRight().replaceAll(RegExp(r'/+$'), '');
    if (normalized.isEmpty || normalized == oldUrl) return;
    if (savedUrls.contains(normalized)) return;
    final index = savedUrls.indexOf(oldUrl);
    if (index == -1) return;
    savedUrls[index] = normalized;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_urlsKey, savedUrls);
    if (oldUrl == api.baseUrl) {
      await _clearSession();
      api.baseUrl = normalized;
      await prefs.setString(_activeUrlKey, normalized);
    }
    notifyListeners();
  }

  /// The first of [candidates] that answers as a Skippy server, or null.
  Future<String?> findServer(List<String> candidates) async {
    for (final url in candidates) {
      try {
        await api.checkConnectionAt(url);
        return url;
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  /// Remove a saved URL (cannot remove the currently active one).
  Future<void> removeUrl(String url) async {
    if (url == api.baseUrl || savedUrls.length <= 1) return;
    savedUrls.remove(url);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_urlsKey, savedUrls);
    notifyListeners();
  }

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_tokenKey);
    if (saved == null) {
      restoredSession = false;
      status = AuthStatus.signedOut;
      notifyListeners();
      return;
    }
    restoredSession = true;
    accountOrigin = AccountOrigin.existing;
    api.token = saved;
    final cached = _cachedUser(prefs);
    if (cached != null) {
      // Open on the cached session immediately: the notes cache is keyed by
      // user id, so this is what lets the app paint real notes on launch with
      // no network at all. The token is still checked, just off the critical
      // path, in [_verifySession].
      user = cached;
      status = AuthStatus.signedIn;
      notifyListeners();
      unawaited(_verifySession(prefs));
      return;
    }
    // No cached profile (a session saved by an older build, or a write that
    // never landed): the server has to say who this token belongs to before
    // the per-user cache can be keyed, so this one call is worth waiting for.
    try {
      user = await api.me();
      await prefs.setString(_userKey, jsonEncode(user!.toJson()));
      status = AuthStatus.signedIn;
    } on ApiException catch (e) {
      if (_isRejection(e)) {
        api.token = null;
        await prefs.remove(_tokenKey);
        await prefs.remove(_userKey);
        status = AuthStatus.signedOut;
      } else {
        // Without a cached profile there is no trustworthy user id with which
        // to open the offline cache or evaluate owner-only UI. Keep the saved
        // token for a later launch, but do not manufacture a null-user session.
        api.token = null;
        status = AuthStatus.signedOut;
        error = "Can't restore the saved session: ${e.serverMessage}";
      }
    } catch (e) {
      api.token = null;
      status = AuthStatus.signedOut;
      error =
          "Can't restore the saved session. "
          '${describeConnectionFailure(e, api.baseUrl)}';
    }
    notifyListeners();
  }

  /// Confirm a restored token after the UI is already up, and refresh the
  /// stored profile. Only an outright rejection signs the user out, being
  /// unable to reach the server is exactly the case the cached session exists
  /// for, and must never cost someone access to their notes.
  Future<void> _verifySession(SharedPreferences prefs) async {
    final verifyingToken = api.token;
    final verifyingBaseUrl = api.baseUrl;
    if (verifyingToken == null) return;
    try {
      final fresh = await api.me();
      if (api.token != verifyingToken || api.baseUrl != verifyingBaseUrl) {
        return;
      }
      user = fresh;
      await prefs.setString(_userKey, jsonEncode(fresh.toJson()));
      notifyListeners();
    } on ApiException catch (e) {
      // A 401 already tripped `onUnauthorized`; clearing again is harmless and
      // covers a 403 the interceptor doesn't watch for.
      if (_isRejection(e) &&
          api.token == verifyingToken &&
          api.baseUrl == verifyingBaseUrl) {
        await _clearSession();
      }
    } catch (_) {
      // Offline: keep the session exactly as it is.
    }
  }

  /// Whether the server actively refused this session, as opposed to failing
  /// to answer (5xx, timeouts), which says nothing about the token.
  bool _isRejection(ApiException e) =>
      e.statusCode == 401 || e.statusCode == 403;

  AuthUser? _cachedUser(SharedPreferences prefs) {
    final raw = prefs.getString(_userKey);
    if (raw == null) return null;
    try {
      return AuthUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<bool> _authenticate(
    Future<({String token, AuthUser user})> Function() call, {
    AccountOrigin Function() origin = _existingAccount,
    StarterContent starter = StarterContent.welcome,
    String? rejected,
  }) async {
    final generation = ++_authGeneration;
    final baseUrl = api.baseUrl;
    bool isCurrent() => generation == _authGeneration && api.baseUrl == baseUrl;

    busy = true;
    error = null;
    errorStatus = null;
    notifyListeners();
    try {
      final result = await call();
      if (!isCurrent()) return false;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, result.token);
      if (!isCurrent()) {
        if (prefs.getString(_tokenKey) == result.token) {
          await prefs.remove(_tokenKey);
          await prefs.remove(_userKey);
        }
        return false;
      }
      await prefs.setString(_userKey, jsonEncode(result.user.toJson()));
      if (!isCurrent()) {
        if (prefs.getString(_tokenKey) == result.token) {
          await prefs.remove(_tokenKey);
          await prefs.remove(_userKey);
        }
        return false;
      }
      restoredSession = false;
      accountOrigin = origin();
      starterContent = starter;
      api.token = result.token;
      user = result.user;
      status = AuthStatus.signedIn;
      return true;
    } on ApiException catch (e) {
      if (!isCurrent()) return false;
      errorStatus = e.statusCode;
      error = switch (e.statusCode) {
        401 => rejected ?? L10n.current.wrongCredentials,
        409 => L10n.current.emailTaken,
        _ => e.serverMessage,
      };
      return false;
    } catch (e) {
      if (!isCurrent()) return false;
      error = describeConnectionFailure(e, baseUrl);
      return false;
    } finally {
      if (generation == _authGeneration) {
        busy = false;
        notifyListeners();
      }
    }
  }

  /// Clear the last auth error (e.g. when switching between sign-in and
  /// create-account so a stale message doesn't linger).
  void clearError() {
    if (error == null) return;
    error = null;
    errorStatus = null;
    notifyListeners();
  }

  Future<bool> signIn(String email, String password) =>
      _authenticate(() => api.login(email, password));

  Future<bool> registerAccount(
    String name,
    String email,
    String password, {
    StarterContent starter = StarterContent.welcome,
  }) => _authenticate(
    () => api.register(name, email, password),
    origin: () => AccountOrigin.justCreated,
    starter: starter,
  );

  /// Sign in through the server's identity provider. On the web the page
  /// leaves for the provider and [completeSsoReturn] finishes on its return;
  /// natively the whole round trip happens here.
  Future<bool> signInWithSso() async {
    // The platform allows one auth session at a time; a second tap while the
    // browser is up would only fail or hang.
    if (_ssoOpen) return false;
    _ssoOpen = true;
    try {
      return await _signInWithSso();
    } finally {
      _ssoOpen = false;
    }
  }

  Future<bool> _signInWithSso() async {
    final verifier = _pkceVerifier();
    final start = api.ssoStartUri(
      returnTo: sso.ssoReturnTo(),
      codeChallenge: _pkceChallenge(verifier),
    );
    error = null;
    errorStatus = null;
    if (sso.ssoLeavesPage) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _ssoPendingKey,
        jsonEncode({'verifier': verifier, 'server': api.baseUrl}),
      );
      await _openSso(start);
      return false;
    }

    final Uri? back;
    try {
      back = await _openSso(start);
    } catch (_) {
      error = "Couldn't open the sign-in page";
      notifyListeners();
      return false;
    }
    // Closed by the person: nothing to report.
    if (back == null) {
      notifyListeners();
      return false;
    }
    return _finishSso(back, verifier);
  }

  /// Finish a web sign-in the page was reloaded with (see
  /// `sso_browser_web.dart`). The pending verifier is spent either way.
  Future<bool> completeSsoReturn(Uri back) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_ssoPendingKey);
    await prefs.remove(_ssoPendingKey);
    final pending = raw == null ? null : jsonDecode(raw);
    final verifier = switch (pending) {
      {'verifier': final String v, 'server': final String server}
          when server == api.baseUrl =>
        v,
      _ => null,
    };
    if (verifier == null) {
      error = L10n.current.signInExpired;
      notifyListeners();
      return false;
    }
    return _finishSso(back, verifier);
  }

  Future<bool> _finishSso(Uri back, String verifier) {
    final code = back.queryParameters['sso_code'];
    if (code == null) {
      final reason =
          back.queryParameters['sso_error'] ?? L10n.current.signInUnfinished;
      error = _sentence(reason);
      errorStatus = null;
      notifyListeners();
      return Future.value(false);
    }
    var origin = AccountOrigin.existing;
    return _authenticate(
      () async {
        final result = await api.ssoExchange(code, verifier);
        if (result.created) origin = AccountOrigin.justCreated;
        return (token: result.token, user: result.user);
      },
      origin: () => origin,
      rejected: L10n.current.signInExpired,
    );
  }

  static String _pkceVerifier() {
    final random = Random.secure();
    final bytes = List<int>.generate(
      _verifierBytes,
      (_) => random.nextInt(256),
    );
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  static String _pkceChallenge(String verifier) => base64UrlEncode(
    sha256.convert(utf8.encode(verifier)).bytes,
  ).replaceAll('=', '');

  /// Server reasons are lowercase fragments ("sign-in was cancelled").
  static String _sentence(String reason) => reason.isEmpty
      ? reason
      : '${reason[0].toUpperCase()}${reason.substring(1)}';

  Future<void> updateAccount({
    String? name,
    String? email,
    String? currentPassword,
    String? newPassword,
  }) async {
    final updated = await api.updateAccount(
      name: name,
      email: email,
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
    await _adopt(updated);
  }

  /// Make [png] the account's profile picture.
  Future<void> setAvatar(Uint8List png) async =>
      _adopt(await api.setAvatar(png));

  Future<void> removeAvatar() async => _adopt(await api.removeAvatar());

  /// Take [updated] as the signed-in profile, here and in the offline copy.
  Future<void> _adopt(AuthUser updated) async {
    user = updated;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userKey, jsonEncode(updated.toJson()));
    notifyListeners();
  }

  /// Permanently delete the server account, then remove this installation's
  /// session and offline note cache. [beforeSignOut] lets a caller close any
  /// authenticated routes before their providers are torn down.
  Future<void> deleteAccount(
    String currentPassword, {
    VoidCallback? beforeSignOut,
  }) async {
    final deletedUserId = user!.id;
    final cacheKey = notesCacheKey(api.baseUrl, deletedUserId);
    await api.deleteAccount(currentPassword);
    beforeSignOut?.call();
    await _clearSession();
    // Let the app dispose its NotesStore before removing the cache, so a
    // queued persistence microtask cannot recreate deleted local data.
    await Future<void>.delayed(Duration.zero);
    try {
      final cache = PrefsLocalCache();
      await cache.clear(cacheKey);
      await cache.clear(navigationCacheKey(cacheKey));
    } catch (_) {
      // The server deletion already succeeded. A best-effort local cleanup
      // failure must not leave the UI pretending the account still exists.
    }
  }

  /// Signing out is a local decision, so the session goes first and the server
  /// is told afterwards, best-effort. Waiting on that round trip meant that
  /// with no connection the button appeared dead for the length of the request
  /// timeout, and then signed out anyway.
  Future<void> signOut() async {
    // Started before the token is cleared: [ApiClient.logout] builds its
    // headers synchronously, so the request still carries the token it is
    // asking the server to revoke. Unreachable server = the token lives out
    // its natural life there; nothing local depends on the answer.
    unawaited(api.logout().catchError((Object _) {}));
    await _clearSession();
  }

  void _onSessionRejected() {
    if (status == AuthStatus.signedIn) {
      _clearSession();
    }
  }

  Future<void> _clearSession() async {
    _authGeneration++;
    busy = false;
    restoredSession = false;
    api.token = null;
    user = null;
    status = AuthStatus.signedOut;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userKey);
    notifyListeners();
  }
}
