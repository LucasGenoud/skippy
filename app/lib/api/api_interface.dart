part of 'api_client.dart';

enum UrlSummaryLength { short, medium, long }

class ApiException implements Exception {
  final int statusCode;
  final String message;
  ApiException(this.statusCode, this.message);

  /// Human-readable server error, if the body was our JSON error envelope.
  ///
  /// Never returns something there is no point showing. Every caller pipes
  /// this straight into a banner or a snackbar, and not every response comes
  /// from us: a wrong server URL lands on some other service's empty 404, and
  /// a gateway in front of a self-hosted deployment answers with an HTML page.
  /// Both used to render as an error box with nothing written in it, which is
  /// worse than no error at all. Anything unusable falls back to
  /// [statusSummary].
  String get serverMessage {
    final body = message.trim();
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['error'] is String) {
        final error = (decoded['error'] as String).trim();
        if (error.isNotEmpty) return error;
      }
      // It parsed as JSON but carried no message of its own; putting the raw
      // document on screen would just show braces and quotes.
      return statusSummary;
    } catch (_) {}
    final usable =
        body.isNotEmpty && body.length <= 200 && !body.startsWith('<');
    return usable ? body : statusSummary;
  }

  /// What the status code means in the app's own words, for the failures that
  /// arrive with no message of their own. The number stays in the text: on a
  /// self-hosted server it is the one detail worth relaying to whoever runs it.
  String get statusSummary => switch (statusCode) {
    400 => L10n.current.http400,
    401 => L10n.current.http401,
    403 => L10n.current.http403,
    404 || 405 => L10n.current.httpNotSkippy(statusCode),
    408 => L10n.current.http408,
    409 => L10n.current.http409,
    413 => L10n.current.http413,
    429 => L10n.current.http429,
    502 || 503 || 504 => L10n.current.httpUnavailable(statusCode),
    _ when statusCode >= 500 => L10n.current.httpServerError(statusCode),
    _ => L10n.current.httpRefused(statusCode),
  };

  @override
  String toString() => 'ApiException($statusCode): $message';
}

/// A settings key the server pinned via an env var (see backend `config.rs`).
/// The field is locked in the UI; [value] carries the effective value for
/// non-secret keys and is `null` for secrets (the server never sends those).
class ManagedSetting {
  final bool secret;
  final Object? value;
  const ManagedSetting({required this.secret, this.value});

  factory ManagedSetting.fromJson(Map<String, dynamic> json) =>
      ManagedSetting(secret: json['secret'] == true, value: json['value']);
}

/// Everything the stores need from the backend. Tests swap in a fake.
enum WorkspaceCopyContent { structure, notes }

abstract class Api {
  /// Lightweight reachability probe used by the sync indicator. Implementors
  /// must fail promptly when the server cannot be reached.
  Future<void> checkConnection();

  // auth
  Future<({String token, AuthUser user})> register(
    String name,
    String email,
    String password,
  );
  Future<({String token, AuthUser user})> login(String email, String password);
  Future<void> logout();

  /// Ask the server to email a reset link. Returns normally whether or not
  /// the address has an account here: the server will not say, and neither
  /// does this.
  Future<void> requestPasswordReset(String email);

  /// Redeem an emailed link. Returns the address the link was sent to, so the
  /// sign-in form can be filled in for the person who just used it.
  Future<String> resetPassword(String token, String password);

  /// Where to send the browser to start single sign-on. The server hands the
  /// result to [returnTo] as `sso_code`, collected with [ssoExchange] and the
  /// verifier behind [codeChallenge].
  Uri ssoStartUri({required String returnTo, required String codeChallenge});

  /// Trade a single sign-on handoff code for a session. [created] is true
  /// when this sign-in made the account.
  Future<({String token, AuthUser user, bool created})> ssoExchange(
    String code,
    String codeVerifier,
  );
  Future<AuthUser> me();
  Future<void> deleteAccount(String currentPassword);
  Future<AuthUser> updateAccount({
    String? name,
    String? email,
    String? currentPassword,
    String? newPassword,
  });

  /// Make [png] the account's profile picture.
  Future<AuthUser> setAvatar(Uint8List png);
  Future<AuthUser> removeAvatar();

  /// [userId]'s picture at [version]; null when there is none this account
  /// may see.
  Future<Uint8List?> fetchAvatar(String userId, int version);

  // workspaces
  /// Every workspace the user owns or was invited to, default first.
  Future<List<Workspace>> fetchWorkspaces();
  Future<Workspace> createWorkspace(String id, String name);
  Future<Workspace> renameWorkspace(String id, String name);
  Future<Workspace> updateWorkspaceViews(
    String id, {
    required bool notesEnabled,
    required bool boardEnabled,
  });

  /// Set which AI the workspace allows. Owner only.
  Future<Workspace> updateWorkspaceAi(String id, AiSwitches switches);
  Future<Workspace> duplicateWorkspace(
    String id,
    String name,
    WorkspaceCopyContent content, {
    bool reminders = false,
  });
  Future<void> putCollection(NoteCollection collection);
  Future<void> deleteCollection(String workspaceId, String id);
  Future<void> putSavedView(String workspaceId, SavedView view);
  Future<void> deleteSavedView(String workspaceId, String id);
  Future<void> deleteWorkspace(String id);

  /// Invite someone by email; returns the workspace with its new roster.
  Future<Workspace> addWorkspaceMember(String workspaceId, String email);

  /// Remove a member, or leave the workspace by passing your own id.
  Future<void> removeWorkspaceMember(String workspaceId, String userId);

  // notes
  Future<List<Note>> fetchNotes();
  Future<Note> createNote(Note note, {bool preserveTimestamps = false});
  Future<Note> patchNote(String id, Map<String, dynamic> fields);

  /// Set (or, with a null [at], clear) the reminder on one checklist item.
  ///
  /// A sub-resource rather than a field on [patchNote], so two devices working
  /// on two rows of the same list never overwrite each other, and so a note
  /// patch carrying a stale `items` array cannot take the reminders with it.
  Future<void> setItemReminder(
    String noteId,
    String itemId, {
    DateTime? at,
    ReminderRepeat? repeat,
  });

  /// Ask the user's enabled AI provider to rewrite a note, returning the
  /// server-updated note so the local store can replace its current copy.
  Future<Note> rewriteNote(String id, NoteRewriteTask task);
  Future<void> deleteNote(String id);
  Future<void> reorderNotes(List<String> ids);

  /// A note's edit history, newest first.
  Future<List<NoteVersion>> fetchNoteVersions(String noteId);

  /// Roll a note's content back to a past version; returns the updated note.
  /// The server checkpoints the pre-restore state, so this is reversible.
  Future<Note> restoreNoteVersion(String noteId, String versionId);

  /// Previously checked item texts, grouped per note id, most used first.
  /// Suggestions are scoped per note, one note's history never leaks into
  /// another's rows.
  Future<Map<String, List<String>>> fetchChecklistHistory();

  // public share links
  /// Every public link this account has published, newest first.
  Future<List<ShareLink>> fetchShareLinks();

  /// Publish (or hand back the existing link for) one target. Only the owner
  /// of the note, or of the workspace behind a view, may do this.
  Future<ShareLink> createShareLink({
    required ShareTarget target,
    String? noteId,
    String? workspaceId,
    String? collectionId,
    String? labelId,
    DateTime? expiresAt,
  });

  /// Revoke a link. The page it served stops resolving immediately.
  Future<void> deleteShareLink(String token);

  // personal access tokens, for MCP clients
  Future<List<ApiToken>> fetchApiTokens();

  /// Create a token; the result carries its secret, which is never sent again.
  Future<CreatedApiToken> createApiToken(String name, TokenAccess access);

  /// Change what a token may do and where. Its secret stays.
  Future<ApiToken> updateApiToken(String id, TokenAccess access);

  /// Revoke a token. A client using it is refused from its next request.
  Future<void> deleteApiToken(String id);

  /// Read a public link's payload. Deliberately unauthenticated: the token is
  /// the credential, and the reader usually has no account at all.
  Future<PublicShare> fetchPublicShare(String token);

  // labels
  Future<List<Label>> fetchLabels();
  Future<void> createLabel(
    String id,
    String name, {
    required String workspaceId,
    String? collectionId,
    String? color,
    String? icon,
    double? position,
  });
  Future<void> updateLabel(
    String id,
    String name, {
    String? color,
    String? icon,
    double? position,
    LabelScope? scope,
  });
  Future<void> deleteLabel(String id);

  // stages (board columns), deliberately parallel to labels rather than
  // sharing an abstraction with them; the two are independent systems.
  Future<List<Stage>> fetchStages();
  Future<void> createStage(
    String id,
    String name, {
    required String workspaceId,
    String? collectionId,
    String? color,
    double? position,
  });
  Future<void> updateStage(
    String id,
    String name, {
    String? color,
    double? position,
  });
  Future<void> deleteStage(String id);

  // sharing
  Future<Note> addCollaborator(String noteId, String email);
  Future<void> removeCollaborator(String noteId, String userId);

  // attachments
  Future<Attachment> uploadAttachment(
    String noteId,
    Uint8List bytes,
    String mime,
    String filename,
  );
  Future<void> deleteAttachment(String attachmentId);
  String fileUrl(String attachmentId);

  /// Absolute, ready-to-load URL for an attachment. Prefers the server's
  /// signed, time-limited URL (so plain `<img>`/`<audio>` loads stay
  /// authorized); falls back to the bare path for older servers.
  String attachmentUrl(Attachment attachment);

  /// An attachment's bytes, loaded through its signed URL.
  Future<Uint8List> attachmentBytes(Attachment attachment);

  /// Origin of the server this client talks to, for building links a person
  /// can paste elsewhere (see [publicShareUrl]).
  String get baseUrl;

  // per-user settings (opaque JSON document, synced across devices)
  Future<Map<String, dynamic>> fetchSettings();
  Future<void> putSettings(Map<String, dynamic> settings);

  /// Meaning-based search; returns note ids ranked by similarity. Pass
  /// [workspaceId] to keep results inside the open workspace.
  /// Throws [ApiException] (503) when the server has it disabled.
  Future<List<String>> semanticSearch(
    String query, {
    int limit = 20,
    String? workspaceId,
  });

  /// Which optional, service-backed features this server has enabled. Drives
  /// semantic-search availability, whether audio recordings are transcribed,
  /// whether uploaded pictures are read for text, and what the login screen
  /// offers: a password reset, single sign-on, the password form.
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
  fetchCapabilities();

  /// Semantic-search index diagnostics: embedding model, vector width, and how
  /// many of the user's notes are indexed. Powers the Settings stats panel.
  Future<SearchStats> fetchSearchStats();

  /// Re-embed all of the user's notes; returns how many will be embedded. The
  /// work runs on the server; poll [fetchReindexStatus] to track it.
  Future<int> reindexEmbeddings();

  /// Progress of a running re-embed job: `running` is false when idle or done,
  /// `done`/`total` drive the progress bar.
  Future<({bool running, int done, int total})> fetchReindexStatus();

  /// Which settings keys the self-hoster pinned via env vars. Keyed by the
  /// settings-document key (e.g. `llm_base_url`); a present key locks that
  /// field in the UI. Secret keys carry no value.
  Future<Map<String, ManagedSetting>> fetchManagedSettings();

  /// Ask the server to (re)transcribe an audio note's clip. Used to retry a
  /// failed transcription.
  Future<void> transcribeNote(String noteId);

  /// Fetch link-preview metadata (Open Graph / HTML) for [url]. Returns null
  /// when the server rejects the URL (invalid/blocked) or the fetch fails.
  Future<LinkPreview?> unfurl(String url);

  /// Fetch a webpage and ask the writing model of [noteId]'s workspace for a
  /// very short plain-text summary.
  ///
  /// Completing [abort] drops the request; it then throws.
  Future<String> summarizeUrl(
    String url, {
    required String noteId,
    UrlSummaryLength length = UrlSummaryLength.short,
    Future<void>? abort,
  });

  /// Stop the automatic link summaries the server is running for [noteId].
  Future<void> cancelLinkSummaries(String noteId);

  /// Server-push change events; emits whenever this user's notes change.
  Stream<void> changeEvents();

  /// Probe an LLM configuration without saving it; powers the "Test
  /// connection" button in Settings. A failed probe resolves normally with
  /// `ok: false` and the reason.
  Future<({bool ok, String? error})> testLlm({
    required String baseUrl,
    required String apiKey,
    required String model,
  });

  /// Send [service] a small real request with [settings], its keys as they'd
  /// be saved, without saving them. Resolves like [testLlm].
  Future<({bool ok, String? error})> testService(
    AccountService service,
    Map<String, String> settings,
  );

  /// Probe a notification configuration by sending a real test message;
  /// powers the "Send test" button in Settings. [config] carries the
  /// connector keys exactly as they'd be saved (ntfy_url,
  /// telegram_bot_token, …), so new channels need no API changes. Resolves
  /// normally with `ok: false` and the reason on delivery failure.
  Future<({bool ok, String? error})> testNotify(Map<String, String> config);

  /// The addresses this account may receive reminders at through the server's
  /// own mail server.
  Future<List<String>> confirmedEmails();

  /// Mail a code to [email], which [confirmEmail] then takes.
  Future<void> sendEmailCode(String email);

  Future<void> confirmEmail(String email, String code);

  /// One notes-chat turn: sends [message] with prior [history] and emits the
  /// server's frames (sources, streamed deltas, then done/error). The stream
  /// closes after the terminal event. [workspaceId] scopes retrieval, and any
  /// note the turn writes, to one workspace, and without it the turn reads
  /// every workspace; [collectionId] is where new notes go, and with
  /// [collectionOnly] all the turn reads. A [readOnly] turn answers and never
  /// writes.
  Stream<ChatEvent> chat(
    String message,
    List<ChatMessage> history, {
    String? workspaceId,
    String? collectionId,
    bool collectionOnly = false,
    bool readOnly = false,
  });
}
