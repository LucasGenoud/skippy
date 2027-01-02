import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../l10n/l10n.dart';
import '../models/account_service.dart';
import '../models/api_token.dart';
import '../models/chat.dart';
import '../models/collection.dart';
import '../models/link_preview.dart';
import '../models/note.dart';
import '../models/saved_view.dart';
import '../models/search_stats.dart';
import '../models/share_link.dart';
import '../models/workspace.dart';
import '../util/runtime_config.dart';

part 'api_interface.dart';
part 'api_transport.dart';

/// HTTP 404, which a profile-picture fetch reads as "no picture".
const int _kNotFound = 404;

class ApiClient extends _ApiTransport implements Api {
  static const connectionProbeTimeout = Duration(seconds: 3);

  /// Ceiling on any ordinary request. Generous enough for a slow mobile link,
  /// short enough that a dead connection is a fast failure rather than a hang.
  /// Attachment uploads bypass it (see [_uploadClient]).
  static const requestTimeout = Duration(seconds: 15);

  /// Longest wait for one attachment's bytes, as a backup reads every file.
  static const _attachmentTimeout = Duration(seconds: 60);

  /// Ceiling on a request a model answers starting to arrive: a rewrite or a
  /// page summary. A model on a home server can take most of a minute. A long
  /// rewrite takes longer still, but its response starts within seconds and
  /// is kept alive until the note is written, which this does not bound.
  static const aiRequestTimeout = Duration(seconds: 90);

  /// Resolution order: --dart-define=API_BASE (compile-time), then the URL the
  /// server injected into the page (PUBLIC_URL env var), then
  /// same-origin when the app is served by the Rust binary itself, then the
  /// public Skippy service.
  static String defaultBaseUrl() {
    const fromEnv = String.fromEnvironment('API_BASE');
    if (fromEnv.isNotEmpty) return fromEnv;
    final injected = runtimeApiBase();
    if (injected != null && injected.isNotEmpty) return injected;
    if (kIsWeb && Uri.base.port == 8787) return Uri.base.origin;
    return 'https://skippy-notes.com';
  }

  /// [httpClient] and [webSocketFactory] are test seams (a stubbed or
  /// never-answering client stands in for the network); production leaves them
  /// null.
  ApiClient({String? baseUrl, super.httpClient, super.webSocketFactory})
    : super(
        baseUrl: baseUrl ?? defaultBaseUrl(),
        requestTimeout: requestTimeout,
        aiRequestTimeout: aiRequestTimeout,
        probeTimeout: connectionProbeTimeout,
      );

  // -- auth ----------------------------------------------------------------

  Future<({String token, AuthUser user})> _authCall(
    String path,
    Map<String, String> body,
  ) async {
    final data =
        _decode(
              await _client.post(
                _uri(path),
                headers: {'content-type': 'application/json'},
                body: jsonEncode(body),
              ),
              authed: false,
            )
            as Map<String, dynamic>;
    return (
      token: data['token'] as String,
      user: AuthUser.fromJson(data['user'] as Map<String, dynamic>),
    );
  }

  @override
  Future<({String token, AuthUser user})> register(
    String name,
    String email,
    String password,
  ) => _authCall('/auth/register', {
    'name': name,
    'email': email,
    'password': password,
  });

  @override
  Future<({String token, AuthUser user})> login(
    String email,
    String password,
  ) => _authCall('/auth/login', {'email': email, 'password': password});

  @override
  Uri ssoStartUri({required String returnTo, required String codeChallenge}) =>
      _uri('/auth/sso/start').replace(
        queryParameters: {
          'return_to': returnTo,
          'code_challenge': codeChallenge,
        },
      );

  @override
  Future<({String token, AuthUser user, bool created})> ssoExchange(
    String code,
    String codeVerifier,
  ) async {
    final data =
        _decode(
              await _client.post(
                _uri('/auth/sso/exchange'),
                headers: {'content-type': 'application/json'},
                body: jsonEncode({'code': code, 'code_verifier': codeVerifier}),
              ),
              authed: false,
            )
            as Map<String, dynamic>;
    return (
      token: data['token'] as String,
      user: AuthUser.fromJson(data['user'] as Map<String, dynamic>),
      created: data['created'] == true,
    );
  }

  @override
  Future<void> requestPasswordReset(String email) async {
    _decode(
      await _client.post(
        _uri('/auth/forgot-password'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'email': email}),
      ),
      authed: false,
    );
  }

  @override
  Future<String> resetPassword(String token, String password) async {
    final data = _decode(
      await _client.post(
        _uri('/auth/reset-password'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'token': token, 'password': password}),
      ),
      authed: false,
    );
    return ((data as Map?) ?? const {})['email']?.toString() ?? '';
  }

  @override
  Future<void> logout() async {
    _decode(
      await _client.post(_uri('/auth/logout'), headers: _headers()),
      authed: false,
    );
  }

  @override
  Future<AuthUser> me() async {
    final requestToken = token;
    final data = _decode(
      await _client.get(_uri('/auth/me'), headers: _headers()),
      requestToken: requestToken,
    );
    return AuthUser.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<void> deleteAccount(String currentPassword) async {
    final requestToken = token;
    _decode(
      await _client.delete(
        _uri('/auth/me'),
        headers: _headers(),
        body: jsonEncode({'current_password': currentPassword}),
      ),
      requestToken: requestToken,
    );
  }

  @override
  Future<AuthUser> updateAccount({
    String? name,
    String? email,
    String? currentPassword,
    String? newPassword,
  }) async {
    final body = <String, String>{};
    if (name != null) body['name'] = name;
    if (email != null) body['email'] = email;
    if (currentPassword != null) body['current_password'] = currentPassword;
    if (newPassword != null) body['new_password'] = newPassword;
    final data = await _patch('/auth/me', body);
    return AuthUser.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<AuthUser> setAvatar(Uint8List png) async {
    _decode(
      await _client.put(
        _uri('/auth/me/avatar'),
        headers: {..._headers(json: false), 'content-type': 'image/png'},
        body: png,
      ),
    );
    return me();
  }

  @override
  Future<AuthUser> removeAvatar() async {
    await _delete('/auth/me/avatar');
    return me();
  }

  @override
  Future<Uint8List?> fetchAvatar(String userId, int version) async {
    final response = await _client.get(
      _uri('/users/${Uri.encodeComponent(userId)}/avatar?v=$version'),
      headers: _headers(json: false),
    );
    if (response.statusCode == _kNotFound) {
      return null;
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      // Raises the error, and signs out on a refused session, like any call.
      _decode(response);
    }
    return response.bodyBytes;
  }

  // -- workspaces ------------------------------------------------------------

  @override
  Future<List<Workspace>> fetchWorkspaces() async {
    final data = await _get('/workspaces') as List;
    return data
        .map((j) => Workspace.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<Workspace> createWorkspace(String id, String name) async {
    final data = await _post('/workspaces', {'id': id, 'name': name});
    return Workspace.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<Workspace> renameWorkspace(String id, String name) async {
    final data = await _patch('/workspaces/$id', {'name': name});
    return Workspace.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<Workspace> updateWorkspaceViews(
    String id, {
    required bool notesEnabled,
    required bool boardEnabled,
  }) async {
    final data = await _patch('/workspaces/$id', {
      'notes_enabled': notesEnabled,
      'board_enabled': boardEnabled,
    });
    return Workspace.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<Workspace> updateWorkspaceAi(String id, AiSwitches switches) async {
    final data = await _patch('/workspaces/$id', {'ai': switches.toJson()});
    return Workspace.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<Workspace> duplicateWorkspace(
    String id,
    String name,
    WorkspaceCopyContent content, {
    bool reminders = false,
  }) async {
    final data = _decode(
      await _uploadClient.post(
        _uri('/workspaces/$id/duplicate'),
        headers: _headers(),
        body: jsonEncode({
          'name': name,
          'content': content.name,
          'reminders': reminders,
        }),
      ),
    );
    return Workspace.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<void> putCollection(NoteCollection collection) async {
    await _put(
      '/workspaces/${collection.workspaceId}/collections/${collection.id}',
      collection.toJson(),
    );
  }

  @override
  Future<void> deleteCollection(String workspaceId, String id) async {
    await _delete('/workspaces/$workspaceId/collections/$id');
  }

  @override
  Future<void> putSavedView(String workspaceId, SavedView view) async {
    await _put(
      '/workspaces/$workspaceId/smart-views/${view.id}',
      view.toJson(),
    );
  }

  @override
  Future<void> deleteSavedView(String workspaceId, String id) async {
    await _delete('/workspaces/$workspaceId/smart-views/$id');
  }

  @override
  Future<void> deleteWorkspace(String id) async {
    await _delete('/workspaces/$id');
  }

  @override
  Future<Workspace> addWorkspaceMember(String workspaceId, String email) async {
    final data = await _post('/workspaces/$workspaceId/members', {
      'email': email,
    });
    return Workspace.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<void> removeWorkspaceMember(String workspaceId, String userId) async {
    await _delete('/workspaces/$workspaceId/members/$userId');
  }

  // -- notes ---------------------------------------------------------------

  @override
  Future<List<Note>> fetchNotes() async {
    final data = await _get('/notes') as List;
    return data.map((j) => Note.fromJson(j as Map<String, dynamic>)).toList();
  }

  @override
  Future<Note> createNote(Note note, {bool preserveTimestamps = false}) async {
    final data = await _post('/notes', {
      'id': note.id,
      if (note.workspaceId.isNotEmpty) 'workspace_id': note.workspaceId,
      'collection_id': note.collectionId,
      'kind': note.kind.wire,
      'title': note.title,
      'content': note.content,
      'items': Note.itemsToJson(note.items),
      'color': note.color,
      'pattern': note.pattern.wire,
      'pinned': note.pinned,
      'position': note.position,
      'grid_span': note.gridSpan,
      if (note.reminderAt != null)
        'reminder_at': reminderAtToWire(note.reminderAt!, note.reminderRepeat),
      if (note.reminderRepeat != null)
        'reminder_repeat': note.reminderRepeat!.wire,
      // A checklist composed offline arrives with its item alarms in the
      // same request; there is no note yet to hang a sub-resource off.
      if (note.itemReminders.isNotEmpty)
        'item_reminders': Note.itemRemindersToJson(note.itemReminders),
      // A note composed inside a label view is already filed when it
      // reaches the server; the draft never had a chance to PATCH them.
      'label_ids': note.labelIds.toList(),
      // Same for one composed inside a board column.
      if (note.stageId != null) 'stage_id': note.stageId,
      'stage_position': note.stagePosition,
      if (note.assignee != null) 'assignee_id': note.assignee!.id,
      if (note.isTemplate) 'is_template': true,
      if (preserveTimestamps) ...{
        'archived': note.archived,
        'trashed': note.trashed,
        'created_at': note.createdAt.toUtc().toIso8601String(),
        'updated_at': note.updatedAt.toUtc().toIso8601String(),
      },
    });
    return Note.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<Note> patchNote(String id, Map<String, dynamic> fields) async {
    final data = await _patch('/notes/$id', fields);
    return Note.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<void> setItemReminder(
    String noteId,
    String itemId, {
    DateTime? at,
    ReminderRepeat? repeat,
  }) async {
    await _put('/notes/$noteId/item-reminders/${Uri.encodeComponent(itemId)}', {
      'reminder_at': at == null ? null : reminderAtToWire(at, repeat),
      'reminder_repeat': at == null ? null : repeat?.wire,
    });
  }

  @override
  Future<Note> rewriteNote(String id, NoteRewriteTask task) async {
    final data = await _postToAi('/notes/$id/rewrite', {
      if (task.isFreeText) 'instruction': task.prompt else 'task_id': task.id,
      'keep_alive': true,
    });
    _ApiTransport._throwLateError(data);
    return Note.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<void> deleteNote(String id) async {
    await _delete('/notes/$id');
  }

  @override
  Future<void> reorderNotes(List<String> ids) async {
    await _post('/notes/reorder', {'ids': ids});
  }

  @override
  Future<List<NoteVersion>> fetchNoteVersions(String noteId) async {
    final data = await _get('/notes/$noteId/versions') as List;
    return data
        .map((j) => NoteVersion.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<Note> restoreNoteVersion(String noteId, String versionId) async {
    final data = await _post('/notes/$noteId/versions/$versionId/restore');
    return Note.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<Map<String, List<String>>> fetchChecklistHistory() async {
    final data = await _get('/checklist-history') as List;
    final byNote = <String, List<String>>{};
    for (final entry in data) {
      final map = entry as Map;
      byNote
          .putIfAbsent(map['note_id'] as String, () => [])
          .add(map['text'] as String);
    }
    return byNote;
  }

  // -- public share links ----------------------------------------------------

  @override
  Future<List<ShareLink>> fetchShareLinks() async {
    final data = await _get('/share-links') as List;
    return data
        .map((j) => ShareLink.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<ShareLink> createShareLink({
    required ShareTarget target,
    String? noteId,
    String? workspaceId,
    String? collectionId,
    String? labelId,
    DateTime? expiresAt,
  }) async {
    final data = await _post('/share-links', {
      'target': target.wire,
      'note_id': ?noteId,
      'workspace_id': ?workspaceId,
      'collection_id': ?collectionId,
      'label_id': ?labelId,
      'expires_at': ?expiresAt?.toUtc().toIso8601String(),
    });
    return ShareLink.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<void> deleteShareLink(String token) async {
    await _delete('/share-links/$token');
  }

  // -- personal access tokens ------------------------------------------------

  @override
  Future<List<ApiToken>> fetchApiTokens() async {
    final data = await _get('/tokens') as List;
    return data
        .map((j) => ApiToken.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<CreatedApiToken> createApiToken(
    String name,
    TokenAccess access,
  ) async {
    final data = await _post('/tokens', {
      'name': name,
      'scope': access.scope.wire,
      'workspace_ids': ?access.workspaceIds,
      // A server from before several could be chosen reads only this one, and
      // must not take its absence for "every workspace".
      'workspace_id': ?access.workspaceIds?.firstOrNull,
    });
    return CreatedApiToken.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<ApiToken> updateApiToken(String id, TokenAccess access) async {
    final data = await _patch('/tokens/$id', {
      'scope': access.scope.wire,
      'workspace_ids': access.workspaceIds,
    });
    return ApiToken.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<void> deleteApiToken(String id) async {
    await _delete('/tokens/$id');
  }

  @override
  Future<PublicShare> fetchPublicShare(String token) async {
    // No Authorization header: a reader following the link is usually signed
    // out, and sending a stale session token would only risk a 401 handler
    // firing on a page that has nothing to do with the session.
    final data = _decode(
      await _client.get(_uri('/public/$token')),
      authed: false,
    );
    return PublicShare.fromJson(data as Map<String, dynamic>);
  }

  // -- labels ---------------------------------------------------------------

  @override
  Future<List<Label>> fetchLabels() async {
    final data = await _get('/labels') as List;
    return data.map((j) => Label.fromJson(j as Map<String, dynamic>)).toList();
  }

  @override
  Future<void> createLabel(
    String id,
    String name, {
    required String workspaceId,
    String? collectionId,
    String? color,
    String? icon,
    double? position,
  }) async {
    _decode(
      await _client.post(
        _uri('/labels'),
        headers: _headers(),
        // Empty strings clear the field server-side; an omitted position
        // appends the label to the end of the sidebar list.
        body: jsonEncode({
          'id': id,
          if (workspaceId.isNotEmpty) 'workspace_id': workspaceId,
          'collection_id': ?collectionId,
          'name': name,
          'color': color ?? '',
          'icon': icon ?? '',
          'position': ?position,
        }),
      ),
    );
  }

  @override
  Future<void> updateLabel(
    String id,
    String name, {
    String? color,
    String? icon,
    double? position,
    LabelScope? scope,
  }) async {
    await _patch('/labels/$id', {
      'name': name,
      'color': color ?? '',
      'icon': icon ?? '',
      'position': ?position,
      // Absent keeps the label's scope; null offers it workspace-wide.
      if (scope != null) 'collection_id': scope.collectionId,
    });
  }

  @override
  Future<void> deleteLabel(String id) async {
    await _delete('/labels/$id');
  }

  // -- stages ---------------------------------------------------------------

  @override
  Future<List<Stage>> fetchStages() async {
    final data = await _get('/stages') as List;
    return data.map((j) => Stage.fromJson(j as Map<String, dynamic>)).toList();
  }

  @override
  Future<void> createStage(
    String id,
    String name, {
    required String workspaceId,
    String? collectionId,
    String? color,
    double? position,
  }) async {
    _decode(
      await _client.post(
        _uri('/stages'),
        headers: _headers(),
        // Empty string clears the colour server-side; an omitted position
        // appends the column to the right of the board.
        body: jsonEncode({
          'id': id,
          if (workspaceId.isNotEmpty) 'workspace_id': workspaceId,
          'collection_id': collectionId,
          'name': name,
          'color': color ?? '',
          'position': ?position,
        }),
      ),
    );
  }

  @override
  Future<void> updateStage(
    String id,
    String name, {
    String? color,
    double? position,
  }) async {
    await _patch('/stages/$id', {
      'name': name,
      'color': color ?? '',
      'position': ?position,
    });
  }

  @override
  Future<void> deleteStage(String id) async {
    await _delete('/stages/$id');
  }

  // -- sharing ----------------------------------------------------------------

  @override
  Future<Note> addCollaborator(String noteId, String email) async {
    final data = await _post('/notes/$noteId/collaborators', {'email': email});
    return Note.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<void> removeCollaborator(String noteId, String userId) async {
    await _delete('/notes/$noteId/collaborators/$userId');
  }

  // -- attachments --------------------------------------------------------------

  @override
  Future<Attachment> uploadAttachment(
    String noteId,
    Uint8List bytes,
    String mime,
    String filename,
  ) async {
    final request =
        http.MultipartRequest('POST', _uri('/notes/$noteId/attachments'))
          ..headers.addAll(_headers(json: false))
          ..files.add(
            http.MultipartFile.fromBytes(
              'file',
              bytes,
              filename: filename.isEmpty ? 'file' : filename,
              contentType: MediaType.parse(mime),
            ),
          );
    final streamed = await _uploadClient.send(request);
    final res = await http.Response.fromStream(streamed);
    final data = _decode(res);
    return Attachment.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<void> deleteAttachment(String attachmentId) async {
    await _delete('/attachments/$attachmentId');
  }

  @override
  String fileUrl(String attachmentId) => '$baseUrl/api/files/$attachmentId';

  @override
  String attachmentUrl(Attachment attachment) {
    final signed = attachment.url;
    if (signed != null && signed.isNotEmpty) return '$baseUrl$signed';
    return fileUrl(attachment.id);
  }

  @override
  Future<Uint8List> attachmentBytes(Attachment attachment) async {
    // The signed URL is the capability; no session header is needed. Not
    // through [_client]: a large file outlasts the ordinary request timeout.
    final response = await _uploadClient
        .get(Uri.parse(attachmentUrl(attachment)))
        .timeout(_attachmentTimeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(response.statusCode, response.body);
    }
    return response.bodyBytes;
  }

  // -- settings -----------------------------------------------------------------

  @override
  Future<Map<String, dynamic>> fetchSettings() async {
    final data = await _get('/settings');
    return (data as Map?)?.cast<String, dynamic>() ?? {};
  }

  @override
  Future<void> putSettings(Map<String, dynamic> settings) async {
    await _put('/settings', settings);
  }

  @override
  Future<List<String>> semanticSearch(
    String query, {
    int limit = 20,
    String? workspaceId,
  }) async {
    final uri = _uri('/search').replace(
      queryParameters: {
        'q': query,
        'limit': '$limit',
        if (workspaceId != null && workspaceId.isNotEmpty)
          'workspace_id': workspaceId,
      },
    );
    final data = _decode(await _client.get(uri, headers: _headers())) as List;
    return [for (final hit in data) (hit as Map)['note_id'] as String];
  }

  @override
  Future<LinkPreview?> unfurl(String url) async {
    final uri = _uri('/unfurl').replace(queryParameters: {'url': url});
    try {
      final data = _decode(await _client.get(uri, headers: _headers()));
      if (data is! Map<String, dynamic>) return null;
      return LinkPreview.fromJson(data);
    } on ApiException {
      // Invalid/blocked URL (400) or auth/transient error, no preview.
      return null;
    }
  }

  @override
  Future<String> summarizeUrl(
    String url, {
    required String noteId,
    UrlSummaryLength length = UrlSummaryLength.short,
    Future<void>? abort,
  }) async {
    final data = await _postToAi('/unfurl/summary', {
      'url': url,
      'note_id': noteId,
      'length': length.name,
    }, abort: abort);
    return (data as Map<String, dynamic>)['summary'] as String;
  }

  @override
  Future<void> cancelLinkSummaries(String noteId) async {
    await _delete('/notes/$noteId/link-summaries');
  }

  // -- capabilities & transcription --------------------------------------------

  @override
  Future<
    ({
      bool semanticSearch,
      bool audioTranscription,
      bool imageOcr,
      bool passwordReset,
      String? ssoName,
      bool passwordLogin,
      bool registration,
      String? serverVersion,
    })
  >
  fetchCapabilities() async {
    // Unauthenticated endpoint; no bearer needed.
    final data = _decode(
      await _client.get(_uri('/capabilities')),
      authed: false,
    );
    final map = (data as Map?) ?? const {};
    return (
      semanticSearch: map['semantic_search'] == true,
      audioTranscription: map['audio_transcription'] == true,
      imageOcr: map['image_ocr'] == true,
      // Absent on servers older than the reset feature, which reads as off.
      passwordReset: map['password_reset'] == true,
      // Null when the server offers no single sign-on, or predates it.
      ssoName: switch (map['sso']) {
        {'name': final Object name} => name.toString(),
        _ => null,
      },
      // Absent on servers older than the switch, which always allowed it.
      passwordLogin: map['password_login'] != false,
      // Likewise: older servers let anyone create an account.
      registration: map['registration'] != false,
      // Older servers do not advertise their version; leave it unavailable
      // rather than treating a missing field as a malformed response.
      serverVersion: map['server_version']?.toString(),
    );
  }

  @override
  Future<SearchStats> fetchSearchStats() async {
    final data = await _get('/search/stats');
    return SearchStats.fromJson(
      ((data as Map?) ?? const {}).cast<String, dynamic>(),
    );
  }

  @override
  Future<int> reindexEmbeddings() async {
    final data = await _post('/search/reindex');
    return ((data as Map?)?['total'] as num?)?.toInt() ?? 0;
  }

  @override
  Future<({bool running, int done, int total})> fetchReindexStatus() async {
    final data = await _get('/search/reindex/status');
    final map = (data as Map?) ?? const {};
    return (
      running: map['running'] == true,
      done: (map['done'] as num?)?.toInt() ?? 0,
      total: (map['total'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  Future<Map<String, ManagedSetting>> fetchManagedSettings() async {
    final data = await _get('/managed-settings');
    final map = (data as Map?) ?? const {};
    return {
      for (final entry in map.entries)
        if (entry.value is Map)
          entry.key as String: ManagedSetting.fromJson(
            (entry.value as Map).cast<String, dynamic>(),
          ),
    };
  }

  @override
  Future<void> transcribeNote(String noteId) async {
    await _post('/notes/$noteId/transcribe');
  }

  // -- live sync ---------------------------------------------------------------

  /// How long the live-sync socket waits before its first reconnect.
  static const liveSyncRetryDelay = Duration(seconds: 5);

  /// Ceiling on that wait. A server that stays unreachable is retried once a
  /// minute rather than continuously.
  static const maxLiveSyncRetryDelay = Duration(minutes: 1);

  /// Wait before the [attempt]-th consecutive reconnect (0-based): 5s, 10s,
  /// 20s, 40s, then the ceiling. A connection that comes up resets the ladder,
  /// so an ordinary blip is still retried promptly while a host that is simply
  /// gone stops costing anything.
  static Duration liveSyncBackoff(int attempt) {
    final delay = liveSyncRetryDelay * (1 << attempt.clamp(0, 16));
    return delay > maxLiveSyncRetryDelay ? maxLiveSyncRetryDelay : delay;
  }

  @override
  Stream<void> changeEvents() {
    final controller = StreamController<void>();
    WebSocketChannel? channel;
    StreamSubscription<dynamic>? frames;
    Timer? reconnect;
    var closed = false;
    var attempt = 0;

    late final Future<void> Function() connect;

    void scheduleReconnect() {
      // One pending timer at a time. Without this the reconnects compound:
      // every scheduled attempt that fails schedules more than one successor.
      if (closed || reconnect != null) return;
      final delay = liveSyncBackoff(attempt);
      attempt++;
      reconnect = Timer(delay, () {
        reconnect = null;
        connect();
      });
    }

    connect = () async {
      final sessionToken = token;
      if (closed || sessionToken == null) return;

      WebSocketChannel? socket;
      var retried = false;

      // A failed connection announces itself more than once: the socket raises
      // an error, the stream then closes, and `ready` rejects on top of that.
      // Retrying on each signal doubled the number of live attempts every
      // cycle, which is how one unreachable host pinned the app at 100% CPU.
      // The first signal for this attempt wins; the rest are noise.
      void retry() {
        if (retried) return;
        retried = true;
        // Release this attempt's socket: a handshake that failed, or a server
        // that hung up, can leave the subscription or the sink open behind us.
        _ignoreFailure(frames?.cancel());
        _ignoreFailure(socket?.sink.close());
        scheduleReconnect();
      }

      try {
        socket = _connectWebSocket('/ws');
        channel = socket;
        frames = socket.stream.listen(
          (_) => controller.add(null),
          onDone: retry,
          onError: (Object _) => retry(),
          cancelOnError: true,
        );
        // The sink only accepts frames once the handshake has landed. Writing
        // before that throws asynchronously, into a zone with no handler —
        // the unhandled WebSocketChannelExceptions that flooded the log.
        await socket.ready;
        if (closed || retried) return;
        attempt = 0;
        socket.sink.add(jsonEncode({'token': sessionToken}));
      } catch (_) {
        retry();
      }
    };

    controller.onListen = connect;
    controller.onCancel = () {
      closed = true;
      reconnect?.cancel();
      _ignoreFailure(frames?.cancel());
      _ignoreFailure(channel?.sink.close());
    };
    return controller.stream;
  }

  // -- LLM ---------------------------------------------------------------------

  @override
  Future<({bool ok, String? error})> testLlm({
    required String baseUrl,
    required String apiKey,
    required String model,
  }) async {
    final data = await _post('/llm/test', {
      'base_url': baseUrl,
      'api_key': apiKey,
      'model': model,
    });
    final map = (data as Map?) ?? const {};
    return (ok: map['ok'] == true, error: map['error'] as String?);
  }

  @override
  Future<({bool ok, String? error})> testService(
    AccountService service,
    Map<String, String> settings,
  ) async {
    final data = await _postToAi('/services/test', {
      'service': service.wire,
      'settings': settings,
    });
    final map = (data as Map?) ?? const {};
    return (ok: map['ok'] == true, error: map['error'] as String?);
  }

  @override
  Future<({bool ok, String? error})> testNotify(
    Map<String, String> config,
  ) async {
    final data = await _post('/notify/test', config);
    final map = (data as Map?) ?? const {};
    return (ok: map['ok'] == true, error: map['error'] as String?);
  }

  @override
  Future<List<String>> confirmedEmails() async {
    final data = await _get('/notify/email');
    return [for (final email in (data as Map)['confirmed'] as List) '$email'];
  }

  @override
  Future<void> sendEmailCode(String email) async {
    await _post('/notify/email/code', {'email': email});
  }

  @override
  Future<void> confirmEmail(String email, String code) async {
    await _post('/notify/email/confirm', {'email': email, 'code': code});
  }

  @override
  Stream<ChatEvent> chat(
    String message,
    List<ChatMessage> history, {
    String? workspaceId,
    String? collectionId,
    bool collectionOnly = false,
    bool readOnly = false,
  }) {
    // One WebSocket per turn: the server answers a single request per
    // connection, which keeps both ends free of reconnect bookkeeping. A
    // turn's latency is dominated by the model anyway.
    final controller = StreamController<ChatEvent>();
    WebSocketChannel? channel;
    var terminal = false;

    void emit(ChatEvent event) {
      if (controller.isClosed) return;
      controller.add(event);
      if (event is ChatDoneEvent || event is ChatErrorEvent) {
        terminal = true;
        _ignoreFailure(channel?.sink.close());
        controller.close();
      }
    }

    controller.onListen = () async {
      final sessionToken = token;
      if (sessionToken == null) {
        emit(ChatErrorEvent(L10n.current.chatSignIn));
        return;
      }
      try {
        final socket = _connectWebSocket('/chat');
        channel = socket;
        socket.stream.listen(
          (frame) {
            try {
              final decoded = jsonDecode(frame as String);
              if (decoded is Map<String, dynamic>) {
                final event = ChatEvent.fromJson(decoded);
                if (event != null) emit(event);
              }
            } catch (_) {
              // Ignore malformed frames; the terminal frame settles the turn.
            }
          },
          onDone: () {
            if (!terminal) emit(ChatErrorEvent(L10n.current.connectionLost));
          },
          onError: (Object _) {
            if (!terminal) emit(ChatErrorEvent(L10n.current.connectionLost));
          },
        );
        // As in [changeEvents]: the request frame has to wait for the
        // handshake, or a failed connection throws it into the zone instead of
        // into the catch below.
        await socket.ready;
        if (terminal) return;
        socket.sink.add(
          jsonEncode({
            'token': sessionToken,
            'message': message,
            'history': [for (final m in history) m.toJson()],
            if (workspaceId != null && workspaceId.isNotEmpty)
              'workspace_id': workspaceId,
            if (collectionId != null && collectionId.isNotEmpty)
              'collection_id': collectionId,
            if (collectionOnly) 'collection_only': true,
            if (readOnly) 'read_only': true,
          }),
        );
      } catch (_) {
        emit(ChatErrorEvent(L10n.current.probeUnreachable));
      }
    };
    controller.onCancel = () {
      terminal = true;
      _ignoreFailure(channel?.sink.close());
    };
    return controller.stream;
  }
}
