import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:skippy/api/api_client.dart';
import 'package:skippy/models/account_service.dart';
import 'package:skippy/models/api_token.dart';
import 'package:skippy/models/chat.dart';
import 'package:skippy/models/collection.dart';
import 'package:skippy/models/link_preview.dart';
import 'package:skippy/models/note.dart';
import 'package:skippy/models/saved_view.dart';
import 'package:skippy/models/search_stats.dart';
import 'package:skippy/models/share_link.dart';
import 'package:skippy/models/workspace.dart';

/// In-memory [Api] for tests: mirrors the server's semantics closely enough
/// to exercise the store (patch merging, label sets, history), with failure
/// injection for offline/retry paths.
class FakeApi implements Api {
  @override
  Future<Workspace> duplicateWorkspace(
    String id,
    String name,
    WorkspaceCopyContent content, {
    bool reminders = false,
  }) => _run('duplicateWorkspace:$id', () {
    final source = workspaces[id]!;
    final targetId = 'copy-${workspaces.length}';
    final target = Workspace(
      id: targetId,
      name: name,
      owner: UserRef(id: account.id, name: account.name),
      savedViews: [
        for (final v in source.savedViews)
          SavedView.fromJson({...v.toJson(), 'id': '$targetId-${v.id}'})!,
      ],
      collections: [
        for (final c in source.collections)
          NoteCollection.fromJson({
            ...c.toJson(),
            'id': '$targetId-${c.id}',
            'workspace_id': targetId,
          }),
      ],
    );
    final labelMap = <String, String>{};
    for (final label
        in labels.values.where((l) => l.workspaceId == id).toList()) {
      final newId = '$targetId-${label.id}';
      labelMap[label.id] = newId;
      labels[newId] = Label.fromJson({
        ...label.toJson(),
        'id': newId,
        'workspace_id': targetId,
      });
    }
    for (final stage
        in stages.values.where((s) => s.workspaceId == id).toList()) {
      final newId = '$targetId-${stage.id}';
      stages[newId] = Stage.fromJson({
        ...stage.toJson(),
        'id': newId,
        'workspace_id': targetId,
        'collection_id': '$targetId-${stage.collectionId ?? '$id-general'}',
      });
    }
    // A copy of the structure brings the templates without the notes.
    for (final n
        in notes.values
            .where((n) => _workspaceOf(n) == id && !n.trashed)
            .where((n) => n.isTemplate || content == WorkspaceCopyContent.notes)
            .toList()) {
      final newId = '$targetId-${n.id}';
      notes[newId] = Note.fromJson({
        ...n.toJson(),
        'id': newId,
        'workspace_id': targetId,
        'collection_id': '$targetId-${n.collectionId ?? '$id-general'}',
        'stage_id': n.stageId == null ? null : '$targetId-${n.stageId}',
        'label_ids': [
          for (final label in n.labelIds)
            if (labelMap[label] != null) labelMap[label],
        ],
        'owner': {'id': account.id, 'name': account.name},
        'collaborators': [],
        'assignee': null,
        if (!reminders) ...{
          'reminder_at': null,
          'reminder_repeat': null,
          'item_reminders': [],
        },
        'attachments': [
          for (final a in n.attachments)
            {...a.toJson(), 'id': '$targetId-${a.id}', 'url': null},
        ],
      });
    }
    workspaces[targetId] = target;
    return target;
  });

  @override
  Future<void> putCollection(NoteCollection c) =>
      _run('putCollection:${c.id}', () {
        final w = workspaces[c.workspaceId]!;
        workspaces[c.workspaceId] = w.copyWith(
          collections: [...w.collections.where((v) => v.id != c.id), c],
        );
      });

  @override
  Future<void> deleteCollection(String workspaceId, String id) =>
      _run('deleteCollection:$id', () {
        final w = workspaces[workspaceId]!;
        workspaces[workspaceId] = w.copyWith(
          collections: w.collections.where((c) => c.id != id).toList(),
        );
        stages.removeWhere((_, stage) => stage.collectionId == id);
        labels.removeWhere((_, label) => label.collectionId == id);
        for (final n in notes.values.toList()) {
          if (n.collectionId == id) {
            final heir = workspaces[workspaceId]!.collections.firstOrNull?.id;
            if (n.isTemplate && !n.trashed && heir != null) {
              notes[n.id] = n.copyWith(collectionId: heir);
              continue;
            }
            notes[n.id] = n.copyWith(
              trashed: true,
              stageId: null,
              labelIds: n.labelIds.where(labels.containsKey).toSet(),
            );
          }
        }
      });

  @override
  final String baseUrl;

  FakeApi({this.baseUrl = 'http://fake.test'});

  @override
  Future<void> putSavedView(String workspaceId, SavedView view) =>
      _run('putSavedView:$workspaceId:${view.id}', () {
        final workspace = workspaces[workspaceId];
        if (workspace == null) {
          throw ApiException(404, 'not found');
        }
        workspaces[workspaceId] = workspace.copyWith(
          savedViews: [
            for (final old in workspace.savedViews)
              if (old.id != view.id) old,
            view,
          ]..sort((a, b) => a.position.compareTo(b.position)),
        );
      });

  @override
  Future<void> deleteSavedView(String workspaceId, String id) =>
      _run('deleteSavedView:$workspaceId:$id', () {
        final workspace = workspaces[workspaceId];
        if (workspace == null) {
          throw ApiException(404, 'not found');
        }
        workspaces[workspaceId] = workspace.copyWith(
          savedViews: workspace.savedViews.where((v) => v.id != id).toList(),
        );
      });

  final Map<String, Note> notes = {};
  final Map<String, Label> labels = {};
  final Map<String, Stage> stages = {};

  /// Workspaces keyed by id. Seeded with the default one every account has, so
  /// tests that predate workspaces still get a coherent world.
  final Map<String, Workspace> workspaces = {
    'w-default': const Workspace(
      id: 'w-default',
      collections: [
        NoteCollection(
          id: 'w-default-general',
          workspaceId: 'w-default',
          name: 'General',
        ),
      ],
      name: 'My notes',
      owner: UserRef(id: 'u-me', name: 'Me Example'),
      isDefault: true,
    ),
  };

  /// Edit history per note id, newest first (tests seed this directly).
  final Map<String, List<NoteVersion>> versions = {};

  /// Checked-item history keyed by note id (per-note suggestions).
  Map<String, List<String>> history = {};
  Completer<void>? fetchWorkspacesGate;
  Completer<void>? fetchCapabilitiesGate;
  Completer<void>? fetchLabelsGate;
  Completer<void>? fetchHistoryGate;
  Completer<void>? patchGate;
  Completer<void>? rewriteGate;
  Completer<void>? summarizeGate;

  /// URLs whose summary request the client dropped.
  final List<String> abortedSummaries = [];
  Map<String, dynamic> settings = {};

  /// Server feature flags returned by [fetchCapabilities]; tests flip these to
  /// exercise the availability logic.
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
  capabilities = (
    semanticSearch: true,
    audioTranscription: false,
    imageOcr: false,
    passwordReset: false,
    ssoName: null,
    passwordLogin: true,
    registration: true,
    serverVersion: 'test-server',
  );

  /// Server-managed settings returned by [fetchManagedSettings]; empty means
  /// nothing is env-pinned. Tests populate it to exercise field locking.
  Map<String, ManagedSetting> managedSettings = {};

  /// Canned link-preview responses keyed by URL, returned by [unfurl]. Tests
  /// populate it; unknown URLs unfurl to null (no card).
  Map<String, LinkPreview> previews = {};
  Map<String, String> urlSummaries = {};

  /// When set, every call throws it (network-down simulation).
  Exception? failWith;

  /// Every API call, in order, lets tests assert on sync behavior.
  final List<String> log = [];

  final StreamController<void> _events = StreamController<void>.broadcast();

  AuthUser account = const AuthUser(
    id: 'u-me',
    name: 'Me Example',
    email: 'me@example.test',
  );

  void pushChangeEvent() => _events.add(null);

  /// Id of the default workspace, where the server files anything created
  /// without one named.
  String get defaultWorkspaceId =>
      workspaces.values.firstWhere((w) => w.isDefault).id;

  /// A note's effective workspace. Fixtures often build notes directly without
  /// one; the server would have filed those in the default workspace.
  String _workspaceOf(Note note) =>
      note.workspaceId.isEmpty ? defaultWorkspaceId : note.workspaceId;

  Future<T> _run<T>(String op, T Function() body) async {
    log.add(op);
    final fail = failWith;
    if (fail != null) throw fail;
    return body();
  }

  @override
  Future<void> checkConnection() => _run('checkConnection', () {});

  @override
  Future<({String token, AuthUser user})> register(
    String name,
    String email,
    String password,
  ) => _run(
    'register',
    () => (
      token: 't-$email',
      user: AuthUser(id: 'u-$email', name: name, email: email),
    ),
  );

  @override
  Future<({String token, AuthUser user})> login(
    String email,
    String password,
  ) => _run(
    'login',
    () => (
      token: 't-$email',
      user: AuthUser(id: 'u-$email', name: email, email: email),
    ),
  );

  @override
  Future<void> logout() => _run('logout', () {});

  /// Addresses [requestPasswordReset] was called with, in order.
  /// Handoff codes [ssoExchange] accepts, with the verifier each needs.
  final Map<String, String> ssoCodes = {};

  @override
  Uri ssoStartUri({required String returnTo, required String codeChallenge}) =>
      Uri.parse('https://fake.test/api/auth/sso/start').replace(
        queryParameters: {
          'return_to': returnTo,
          'code_challenge': codeChallenge,
        },
      );

  @override
  Future<({String token, AuthUser user, bool created})> ssoExchange(
    String code,
    String codeVerifier,
  ) => _run('ssoExchange', () {
    if (ssoCodes.remove(code) != codeVerifier) {
      throw ApiException(401, 'unauthorized');
    }
    return (
      token: 'sso-token',
      user: const AuthUser(
        id: 'u-sso',
        name: 'SSO user',
        email: 'sso@example.test',
        hasPassword: false,
      ),
      created: true,
    );
  });

  final List<String> passwordResetRequests = [];

  /// Thrown by [requestPasswordReset] and [resetPassword] when set, so tests
  /// can exercise the failure paths.
  Object? passwordResetError;

  /// Tokens [resetPassword] accepts, mapped to the address it answers with.
  /// Anything else is refused the way the server refuses a spent link.
  Map<String, String> resetTokens = {};

  @override
  Future<void> requestPasswordReset(String email) =>
      _run('requestPasswordReset', () {
        final error = passwordResetError;
        if (error != null) throw error;
        passwordResetRequests.add(email);
      });

  @override
  Future<String> resetPassword(String token, String password) =>
      _run('resetPassword', () {
        final error = passwordResetError;
        if (error != null) throw error;
        final email = resetTokens.remove(token);
        if (email == null) {
          throw ApiException(
            403,
            '{"error":"this reset link has expired or was already used"}',
          );
        }
        return email;
      });

  @override
  Future<void> deleteAccount(String currentPassword) =>
      _run('deleteAccount', () {
        notes.clear();
        labels.clear();
        stages.clear();
        workspaces.clear();
      });

  @override
  Future<AuthUser> me() => _run('me', () => account);

  @override
  Future<AuthUser> updateAccount({
    String? name,
    String? email,
    String? currentPassword,
    String? newPassword,
  }) => _run('updateAccount', () {
    account = AuthUser(
      id: account.id,
      name: name ?? account.name,
      email: email ?? account.email,
      hasPassword: account.hasPassword,
      avatar: account.avatar,
    );
    return account;
  });

  /// Profile pictures by user id; [account]'s is set through [setAvatar].
  final Map<String, Uint8List> avatars = {};

  @override
  Future<AuthUser> setAvatar(Uint8List png) => _run('setAvatar', () {
    avatars[account.id] = png;
    account = AuthUser(
      id: account.id,
      name: account.name,
      email: account.email,
      hasPassword: account.hasPassword,
      avatar: (account.avatar ?? 0) + 1,
    );
    return account;
  });

  @override
  Future<AuthUser> removeAvatar() => _run('removeAvatar', () {
    avatars.remove(account.id);
    account = AuthUser(
      id: account.id,
      name: account.name,
      email: account.email,
      hasPassword: account.hasPassword,
    );
    return account;
  });

  @override
  Future<Uint8List?> fetchAvatar(String userId, int version) =>
      _run('fetchAvatar', () => avatars[userId]);

  @override
  Future<List<Workspace>> fetchWorkspaces() async {
    final gate = fetchWorkspacesGate;
    if (gate != null) {
      fetchWorkspacesGate = null;
      await gate.future;
    }
    return _run('fetchWorkspaces', () {
      final list = workspaces.values.toList()
        ..sort((a, b) {
          if (a.isDefault != b.isDefault) return a.isDefault ? -1 : 1;
          return a.name.compareTo(b.name);
        });
      return list;
    });
  }

  @override
  Future<Workspace> createWorkspace(String id, String name) =>
      _run('createWorkspace:$name', () {
        final workspace = Workspace(
          id: id,
          collections: [NoteCollection.general(id)],
          name: name,
          owner: UserRef(id: account.id, name: account.name),
        );
        workspaces[id] = workspace;
        return workspace;
      });

  @override
  Future<Workspace> renameWorkspace(String id, String name) =>
      _run('renameWorkspace:$id', () {
        final existing = workspaces[id];
        if (existing == null) throw ApiException(404, '{"error":"not found"}');
        return workspaces[id] = existing.copyWith(name: name);
      });

  @override
  Future<Workspace> updateWorkspaceViews(
    String id, {
    required bool notesEnabled,
    required bool boardEnabled,
  }) => _run('updateWorkspaceViews:$id:$notesEnabled:$boardEnabled', () {
    final existing = workspaces[id];
    if (existing == null) throw ApiException(404, '{"error":"not found"}');
    if (!notesEnabled && !boardEnabled) {
      throw ApiException(
        400,
        '{"error":"at least one workspace view must remain enabled"}',
      );
    }
    return workspaces[id] = existing.copyWith(
      notesEnabled: notesEnabled,
      boardEnabled: boardEnabled,
    );
  });

  @override
  Future<Workspace> updateWorkspaceAi(String id, AiSwitches switches) =>
      _run('updateWorkspaceAi:$id', () {
        final existing = workspaces[id];
        if (existing == null) throw ApiException(404, '{"error":"not found"}');
        return workspaces[id] = existing.copyWith(
          ai: existing.ai.copyWith(switches: switches),
        );
      });

  @override
  Future<void> deleteWorkspace(String id) => _run('deleteWorkspace:$id', () {
    if (workspaces.remove(id) == null) {
      throw ApiException(404, '{"error":"not found"}');
    }
    notes.removeWhere((_, note) => note.workspaceId == id);
    labels.removeWhere((_, label) => label.workspaceId == id);
    stages.removeWhere((_, stage) => stage.workspaceId == id);
  });

  @override
  Future<Workspace> addWorkspaceMember(String workspaceId, String email) =>
      _run('addWorkspaceMember:$workspaceId:$email', () {
        final existing = workspaces[workspaceId];
        if (existing == null) throw ApiException(404, '{"error":"not found"}');
        if (!email.contains('@')) {
          throw ApiException(400, '{"error":"no account for \'$email\'"}');
        }
        return workspaces[workspaceId] = existing.copyWith(
          members: [
            ...existing.members,
            UserRef(id: 'u-$email', name: email.split('@').first),
          ],
        );
      });

  @override
  Future<void> removeWorkspaceMember(String workspaceId, String userId) =>
      _run('removeWorkspaceMember:$workspaceId:$userId', () {
        final existing = workspaces[workspaceId];
        if (existing == null) throw ApiException(404, '{"error":"not found"}');
        workspaces[workspaceId] = existing.copyWith(
          members: existing.members.where((m) => m.id != userId).toList(),
        );
      });

  @override
  Future<List<Note>> fetchNotes() => _run('fetchNotes', () {
    final list = notes.values.toList()
      ..sort((a, b) => a.position.compareTo(b.position));
    return list;
  });

  @override
  Future<Note> createNote(Note note, {bool preserveTimestamps = false}) =>
      _run('createNote:${note.id}', () {
        if (notes.containsKey(note.id)) {
          throw ApiException(409, '{"error":"note id already exists"}');
        }
        notes[note.id] = note.workspaceId.isEmpty
            ? note.copyWith(workspaceId: defaultWorkspaceId)
            : note;
        return notes[note.id]!;
      });

  @override
  Future<Note> patchNote(String id, Map<String, dynamic> fields) async {
    final gate = patchGate;
    if (gate != null) {
      patchGate = null;
      await gate.future;
    }
    return _run('patchNote:$id:${fields.keys.join(',')}', () {
      final existing = notes[id];
      if (existing == null) throw ApiException(404, '{"error":"not found"}');
      if (fields['if_unmodified_since'] case final String expected?) {
        if (!existing.updatedAt.isAtSameMomentAs(DateTime.parse(expected))) {
          throw ApiException(409, '{"error":"note changed elsewhere"}');
        }
      }
      notes[id] = existing.copyWith(
        kind: fields.containsKey('kind')
            ? NoteKind.fromWire(fields['kind'] as String?)
            : null,
        title: fields['title'] as String?,
        content: fields['content'] as String?,
        items: fields.containsKey('items')
            ? [
                for (final j in fields['items'] as List)
                  ChecklistItem.fromJson(j as Map<String, dynamic>),
              ]
            : null,
        workspaceId: fields['workspace_id'] as String?,
        gridSpan: (fields['grid_span'] as num?)?.toInt(),
        collectionId: fields['collection_id'] as String?,
        color: fields['color'] as String?,
        pattern: fields.containsKey('pattern')
            ? NotePattern.fromWire(fields['pattern'] as String?)
            : null,
        pinned: fields['pinned'] as bool?,
        archived: fields['archived'] as bool?,
        trashed: fields['trashed'] as bool?,
        position: (fields['position'] as num?)?.toDouble(),
        reminderAt: fields.containsKey('reminder_at')
            ? (fields['reminder_at'] == null
                  ? null
                  : DateTime.parse(fields['reminder_at'] as String).toLocal())
            : existing.reminderAt,
        reminderRepeat: fields.containsKey('reminder_repeat')
            ? ReminderRepeat.fromWire(fields['reminder_repeat'] as String?)
            : existing.reminderRepeat,
        labelIds: fields.containsKey('label_ids')
            ? (fields['label_ids'] as List).cast<String>().toSet()
            : null,
        // Present-but-null means "back to unassigned", so the key's presence
        // is what decides, matching the server's nested Option. An absent
        // key re-passes the current value, the way reminder_at does above.
        stageId: fields.containsKey('stage_id')
            ? _resolveStage(fields['stage_id'] as String?)
            : existing.stageId,
        stagePosition: (fields['stage_position'] as num?)?.toDouble(),
        assignee: fields.containsKey('assignee_id')
            ? _person(fields['assignee_id'] as String?)
            : existing.assignee,
        updatedAt: DateTime.now(),
      );
      // Like the server, a note keeps only the labels offered where it is
      // filed now.
      final patched = notes[id]!;
      notes[id] = patched.copyWith(
        labelIds: _fitting(patched.labelIds, _collectionOf(patched)),
      );
      // The server prunes an item reminder in the same write that removes or
      // checks off its item; the fake has to, or store tests would see a
      // reminder the real backend would already have dropped.
      notes[id] = notes[id]!.copyWith(
        itemReminders: _pruneItemReminders(notes[id]!),
      );
      return notes[id]!;
    });
  }

  /// The account behind [id], as the server resolves an assignee.
  UserRef? _person(String? id) {
    for (final w in workspaces.values) {
      for (final person in [?w.owner, ...w.members]) {
        if (person.id == id) {
          return person;
        }
      }
    }
    return null;
  }

  /// Item reminders survive only for items that still exist and are unchecked.
  Map<String, ItemReminder> _pruneItemReminders(Note note) => {
    for (final item in note.items)
      if (!item.done && note.itemReminders[item.id] != null)
        item.id: note.itemReminders[item.id]!,
  };

  @override
  Future<void> setItemReminder(
    String noteId,
    String itemId, {
    DateTime? at,
    ReminderRepeat? repeat,
  }) => _run('setItemReminder:$noteId:$itemId', () {
    final existing = notes[noteId];
    if (existing == null) throw ApiException(404, '{"error":"not found"}');
    final reminders = Map<String, ItemReminder>.from(existing.itemReminders);
    if (at == null) {
      // Clearing stays idempotent, even for an item that is already gone.
      reminders.remove(itemId);
    } else {
      final item = existing.items.where((i) => i.id == itemId).firstOrNull;
      if (item == null) throw ApiException(404, '{"error":"not found"}');
      if (item.done) {
        throw ApiException(
          400,
          '{"error":"a checked item cannot carry a reminder"}',
        );
      }
      reminders[itemId] = ItemReminder(itemId: itemId, at: at, repeat: repeat);
    }
    // Deliberately no updatedAt bump: an alarm moving is not an edit.
    notes[noteId] = existing.copyWith(itemReminders: reminders);
  });

  /// A stage the server would refuse, unknown, or from another workspace,
  /// is dropped rather than honoured, so client tests meet the same rule the
  /// API tests pin down.
  String? _resolveStage(String? id) => stages.containsKey(id) ? id : null;

  @override
  Future<Note> rewriteNote(String id, NoteRewriteTask task) async {
    final gate = rewriteGate;
    if (gate != null) await gate.future;
    return _run('rewriteNote:$id:${task.id}', () {
      final note = notes[id];
      if (note == null) throw ApiException(404, '{"error":"not found"}');
      final updated = note.copyWith(
        content: '${task.name}: ${note.content}',
        updatedAt: DateTime.now(),
      );
      notes[id] = updated;
      _events.add(null);
      return updated;
    });
  }

  @override
  Future<void> deleteNote(String id) => _run('deleteNote:$id', () {
    if (notes.remove(id) == null) {
      throw ApiException(404, '{"error":"not found"}');
    }
  });

  @override
  Future<void> reorderNotes(List<String> ids) =>
      _run('reorder:${ids.join('|')}', () {
        for (var i = 0; i < ids.length; i++) {
          final note = notes[ids[i]];
          if (note != null) {
            notes[ids[i]] = note.copyWith(position: (i + 1) * 1024.0);
          }
        }
      });

  @override
  Future<List<NoteVersion>> fetchNoteVersions(String noteId) => _run(
    'fetchVersions:$noteId',
    () => List<NoteVersion>.from(versions[noteId] ?? const []),
  );

  @override
  Future<Note> restoreNoteVersion(String noteId, String versionId) =>
      _run('restoreVersion:$noteId:$versionId', () {
        final note = notes[noteId];
        if (note == null) throw ApiException(404, '{"error":"not found"}');
        final list = versions[noteId] ?? const [];
        final v = list.firstWhere(
          (e) => e.id == versionId,
          orElse: () => throw ApiException(404, '{"error":"not found"}'),
        );
        // Checkpoint the current state, then roll content back, mirrors the
        // server so the store's optimistic replace is exercised faithfully.
        versions[noteId] = [
          NoteVersion(
            id: 'chk-${list.length}',
            noteId: noteId,
            kind: note.kind,
            title: note.title,
            content: note.content,
            items: note.items,
            createdAt: DateTime.now(),
          ),
          ...list,
        ];
        final restored = note.copyWith(
          kind: v.kind,
          title: v.title,
          content: v.content,
          items: v.items,
          updatedAt: DateTime.now(),
        );
        notes[noteId] = restored;
        return restored;
      });

  @override
  Future<Map<String, List<String>>> fetchChecklistHistory() async {
    final result = await _run(
      'fetchHistory',
      () => {
        for (final entry in history.entries)
          entry.key: List<String>.from(entry.value),
      },
    );
    final gate = fetchHistoryGate;
    if (gate != null) await gate.future;
    return result;
  }

  // -- public share links -----------------------------------------------------

  /// Links this fake has published, keyed by token.
  final Map<String, ShareLink> shareLinks = {};

  /// Public payloads keyed by token, for tests that read a link.
  final Map<String, PublicShare> publicShares = {};

  int _shareTokens = 0;

  @override
  Future<List<ShareLink>> fetchShareLinks() =>
      _run('fetchShareLinks', () => shareLinks.values.toList());

  @override
  Future<ShareLink> createShareLink({
    required ShareTarget target,
    String? noteId,
    String? workspaceId,
    String? collectionId,
    String? labelId,
    DateTime? expiresAt,
  }) => _run('createShareLink', () {
    // Same idempotence as the server: publishing one thing twice hands back
    // the link that already exists.
    for (final link in shareLinks.values) {
      if (link.target == target &&
          link.noteId == noteId &&
          link.workspaceId == workspaceId &&
          link.collectionId == collectionId &&
          link.labelId == labelId) {
        return link;
      }
    }
    final link = ShareLink(
      token: 'tok-${_shareTokens++}',
      target: target,
      noteId: noteId,
      workspaceId: workspaceId,
      collectionId: collectionId,
      labelId: labelId,
      title: noteId != null ? (notes[noteId]?.title ?? '') : 'Shared view',
      createdAt: DateTime(2026, 1, 1),
      expiresAt: expiresAt,
    );
    shareLinks[link.token] = link;
    return link;
  });

  @override
  Future<void> deleteShareLink(String token) =>
      _run('deleteShareLink', () => shareLinks.remove(token));

  // -- personal access tokens -------------------------------------------------

  /// Tokens keyed by id.
  final Map<String, ApiToken> apiTokens = {};

  int _apiTokens = 0;

  @override
  Future<List<ApiToken>> fetchApiTokens() =>
      _run('fetchApiTokens', () => apiTokens.values.toList());

  @override
  Future<CreatedApiToken> createApiToken(String name, TokenAccess access) =>
      _run('createApiToken', () {
        final id = 'api-${_apiTokens++}';
        final token = ApiToken(
          id: id,
          name: name,
          scope: access.scope,
          createdAt: DateTime(2026, 1, 1),
          workspaceIds: access.workspaceIds,
        );
        apiTokens[id] = token;
        return CreatedApiToken(token: token, secret: 'skp_secret_$id');
      });

  @override
  Future<ApiToken> updateApiToken(String id, TokenAccess access) =>
      _run('updateApiToken', () {
        final old =
            apiTokens[id] ?? (throw ApiException(404, '{"error":"not found"}'));
        return apiTokens[id] = ApiToken(
          id: old.id,
          name: old.name,
          scope: access.scope,
          createdAt: old.createdAt,
          lastUsedAt: old.lastUsedAt,
          workspaceIds: access.workspaceIds,
        );
      });

  @override
  Future<void> deleteApiToken(String id) =>
      _run('deleteApiToken', () => apiTokens.remove(id));

  @override
  Future<PublicShare> fetchPublicShare(String token) => _run(
    'fetchPublicShare',
    () =>
        publicShares[token] ??
        (throw ApiException(404, '{"error":"not found"}')),
  );

  @override
  Future<List<Label>> fetchLabels() async {
    final result = await _run('fetchLabels', () {
      final list = labels.values.toList()
        ..sort((a, b) {
          final byPosition = a.position.compareTo(b.position);
          return byPosition != 0
              ? byPosition
              : a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
      return list;
    });
    final gate = fetchLabelsGate;
    if (gate != null) {
      fetchLabelsGate = null;
      await gate.future;
    }
    return result;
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
  }) => _run('createLabel:$name', () {
    labels[id] = Label(
      id: id,
      workspaceId: workspaceId,
      name: name,
      color: (color ?? '').isEmpty ? null : color,
      icon: (icon ?? '').isEmpty ? null : icon,
      position: position ?? _nextLabelPosition(workspaceId),
      collectionId: collectionId,
    );
  });

  double _nextLabelPosition(String workspaceId) {
    var max = 0.0;
    for (final label in labels.values) {
      if (label.workspaceId == workspaceId && label.position > max) {
        max = label.position;
      }
    }
    return max + 1024.0;
  }

  @override
  Future<void> updateLabel(
    String id,
    String name, {
    String? color,
    String? icon,
    double? position,
    LabelScope? scope,
  }) => _run('updateLabel:$id', () {
    final existing = labels[id];
    final label = Label(
      id: id,
      workspaceId: existing?.workspaceId ?? '',
      name: name,
      color: (color ?? '').isEmpty ? null : color,
      icon: (icon ?? '').isEmpty ? null : icon,
      position: position ?? existing?.position ?? 0,
      collectionId: scope == null ? existing?.collectionId : scope.collectionId,
    );
    labels[id] = label;
    // Narrowing a label takes it off the notes filed elsewhere.
    for (final n in notes.values.toList()) {
      if (n.labelIds.contains(id) && !label.fits(_collectionOf(n))) {
        notes[n.id] = n.copyWith(labelIds: {...n.labelIds}..remove(id));
      }
    }
  });

  static String _collectionOf(Note note) =>
      note.collectionId ?? NoteCollection.generalId(note.workspaceId);

  /// [labelIds] without the labels a note in [collectionId] may not carry.
  Set<String> _fitting(Iterable<String> labelIds, String collectionId) => {
    for (final id in labelIds)
      if (labels[id]?.fits(collectionId) ?? true) id,
  };

  @override
  Future<void> deleteLabel(String id) => _run('deleteLabel:$id', () {
    labels.remove(id);
  });

  @override
  Future<List<Stage>> fetchStages() => _run('fetchStages', () {
    final list = stages.values.toList()
      ..sort((a, b) => a.position.compareTo(b.position));
    return list;
  });

  @override
  Future<void> createStage(
    String id,
    String name, {
    required String workspaceId,
    String? collectionId,
    String? color,
    double? position,
  }) => _run('createStage:$name', () {
    stages[id] = Stage(
      id: id,
      workspaceId: workspaceId,
      collectionId: collectionId,
      name: name,
      color: (color ?? '').isEmpty ? null : color,
      position: position ?? _nextStagePosition(workspaceId),
    );
  });

  double _nextStagePosition(String workspaceId) {
    var max = 0.0;
    for (final stage in stages.values) {
      if (stage.workspaceId == workspaceId && stage.position > max) {
        max = stage.position;
      }
    }
    return max + 1024.0;
  }

  @override
  Future<void> updateStage(
    String id,
    String name, {
    String? color,
    double? position,
  }) => _run('updateStage:$id', () {
    final existing = stages[id];
    stages[id] = Stage(
      id: id,
      workspaceId: existing?.workspaceId ?? '',
      collectionId: existing?.collectionId,
      name: name,
      color: (color ?? '').isEmpty ? null : color,
      position: position ?? existing?.position ?? 0,
    );
  });

  @override
  Future<void> deleteStage(String id) => _run('deleteStage:$id', () {
    stages.remove(id);
    // Notes outlive their column, exactly as the server's delete does.
    for (final entry in notes.entries.toList()) {
      if (entry.value.stageId == id) {
        notes[entry.key] = entry.value.copyWith(stageId: null);
      }
    }
  });

  @override
  Future<Note> addCollaborator(String noteId, String email) =>
      _run('addCollaborator:$noteId:$email', () {
        final note = notes[noteId];
        if (note == null) throw ApiException(404, '{"error":"not found"}');
        if (email == 'nobody@example.test') {
          throw ApiException(400, '{"error":"no account for email"}');
        }
        final name = email.split('@').first;
        final updated = note.copyWith(
          collaborators: [
            ...note.collaborators,
            UserRef(id: 'u-$email', name: name),
          ],
        );
        notes[noteId] = updated;
        return updated;
      });

  @override
  Future<void> removeCollaborator(String noteId, String userId) => _run(
    'removeCollaborator:$noteId:$userId',
    () {
      final note = notes[noteId];
      if (note == null) throw ApiException(404, '{"error":"not found"}');
      notes[noteId] = note.copyWith(
        collaborators: note.collaborators.where((c) => c.id != userId).toList(),
      );
    },
  );

  @override
  Future<Attachment> uploadAttachment(
    String noteId,
    Uint8List bytes,
    String mime,
    String filename,
  ) => _run('upload:$noteId:$filename', () {
    final note = notes[noteId];
    if (note == null) throw ApiException(404, '{"error":"not found"}');
    final attachment = Attachment(
      id: 'att-${bytes.length}',
      mime: mime,
      filename: filename,
      size: bytes.length,
    );
    notes[noteId] = note.copyWith(
      attachments: [...note.attachments, attachment],
    );
    return attachment;
  });

  @override
  Future<void> deleteAttachment(String attachmentId) =>
      _run('deleteAttachment:$attachmentId', () {
        for (final MapEntry(:key, :value) in notes.entries.toList()) {
          final kept = value.attachments
              .where((attachment) => attachment.id != attachmentId)
              .toList();
          if (kept.length != value.attachments.length) {
            notes[key] = value.copyWith(attachments: kept);
          }
        }
      });

  @override
  String fileUrl(String attachmentId) => 'http://fake.test/files/$attachmentId';

  @override
  Future<Uint8List> attachmentBytes(Attachment attachment) =>
      _run('attachmentBytes:${attachment.id}', () => Uint8List(0));

  @override
  String attachmentUrl(Attachment attachment) => attachment.url != null
      ? 'http://fake.test${attachment.url}'
      : fileUrl(attachment.id);

  /// When set, semantic search returns exactly these ids. Lets a test model a
  /// real ranking, one that reaches notes sharing no word with the query,
  /// which the keyword fallback below could never produce.
  List<String>? semanticIds;

  /// Every query the embedder was actually asked to rank, so a test can assert
  /// that operators were stripped before it was called.
  final List<String> semanticQueries = [];

  /// Poor-man's semantic search: keyword containment ranked by match count.
  @override
  Future<List<String>> semanticSearch(
    String query, {
    int limit = 20,
    String? workspaceId,
  }) => _run('semanticSearch:$query', () {
    semanticQueries.add(query);
    if (semanticIds case final List<String> ids) return ids;
    final terms = query.toLowerCase().split(RegExp(r'\s+'));
    final scored = <(String, int)>[];
    for (final note in notes.values) {
      if (workspaceId != null && _workspaceOf(note) != workspaceId) continue;
      final text =
          '${note.title} ${note.content} ${note.items.map((i) => i.text).join(' ')}'
              .toLowerCase();
      final score = terms.where(text.contains).length;
      if (score > 0) scored.add((note.id, score));
    }
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    return [for (final s in scored.take(limit)) s.$1];
  });

  @override
  Future<LinkPreview?> unfurl(String url) =>
      _run('unfurl:$url', () => previews[url]);

  @override
  Future<String> summarizeUrl(
    String url, {
    required String noteId,
    UrlSummaryLength length = UrlSummaryLength.short,
    Future<void>? abort,
  }) async {
    var aborted = false;
    unawaited(abort?.then((_) => aborted = true));
    final gate = summarizeGate;
    if (gate != null) {
      await Future.any([gate.future, ?abort]);
    }
    if (aborted) {
      abortedSummaries.add(url);
      throw Exception('aborted');
    }
    return _run(
      'summarizeUrl:$url',
      () =>
          urlSummaries[url] ?? (throw ApiException(400, 'summary unavailable')),
    );
  }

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
    final gate = fetchCapabilitiesGate;
    if (gate != null) {
      fetchCapabilitiesGate = null;
      await gate.future;
    }
    return _run('fetchCapabilities', () => capabilities);
  }

  /// Number of notes queued by the most recent [reindexEmbeddings] call.
  int reindexedCount = 0;

  @override
  Future<SearchStats> fetchSearchStats() => _run('fetchSearchStats', () {
    if (!capabilities.semanticSearch) return SearchStats.disabled;
    return SearchStats(
      enabled: true,
      model: 'fake-embedder',
      dimensions: 8,
      totalNotes: notes.length,
      indexedNotes: notes.length,
    );
  });

  @override
  Future<int> reindexEmbeddings() => _run('reindexEmbeddings', () {
    reindexedCount = notes.length;
    return notes.length;
  });

  /// Reindex progress returned by [fetchReindexStatus]; tests can set this to
  /// simulate an in-flight job. Defaults to "idle/finished".
  ({bool running, int done, int total}) reindexStatus = (
    running: false,
    done: 0,
    total: 0,
  );

  @override
  Future<({bool running, int done, int total})> fetchReindexStatus() =>
      _run('fetchReindexStatus', () => reindexStatus);

  @override
  Future<Map<String, ManagedSetting>> fetchManagedSettings() =>
      _run('fetchManagedSettings', () => managedSettings);

  @override
  Future<void> cancelLinkSummaries(String noteId) =>
      _run('cancelLinkSummaries:$noteId', () {
        if (notes[noteId] case final Note note) {
          notes[noteId] = note.copyWith(summarizingLinks: false);
        }
      });

  @override
  Future<void> transcribeNote(String noteId) => _run('transcribe:$noteId', () {
    if (!notes.containsKey(noteId)) {
      throw ApiException(404, '{"error":"not found"}');
    }
  });

  @override
  Future<Map<String, dynamic>> fetchSettings() =>
      _run('fetchSettings', () => Map<String, dynamic>.from(settings));

  @override
  Future<void> putSettings(Map<String, dynamic> value) =>
      _run('putSettings', () => settings = Map<String, dynamic>.from(value));

  @override
  Stream<void> changeEvents() => _events.stream;

  /// Result of [testLlm]; tests flip this to exercise the failure path.
  bool llmTestOk = true;

  @override
  Future<({bool ok, String? error})> testLlm({
    required String baseUrl,
    required String apiKey,
    required String model,
  }) => _run(
    'testLlm',
    () => (ok: llmTestOk, error: llmTestOk ? null : 'connection refused'),
  );

  /// Result of [testService]; tests flip this to exercise the failure path.
  bool serviceTestOk = true;

  /// What the most recent [testService] call was given.
  (AccountService, Map<String, String>)? lastServiceTest;

  @override
  Future<({bool ok, String? error})> testService(
    AccountService service,
    Map<String, String> settings,
  ) => _run('testService', () {
    lastServiceTest = (service, settings);
    return (
      ok: serviceTestOk,
      error: serviceTestOk ? null : 'connection refused',
    );
  });

  /// Result of [testNotify]; tests flip this to exercise the failure path.
  bool notifyTestOk = true;

  /// Config sent with the most recent [testNotify] call.
  Map<String, String>? lastNotifyTestConfig;

  @override
  Future<({bool ok, String? error})> testNotify(Map<String, String> config) =>
      _run('testNotify', () {
        lastNotifyTestConfig = Map<String, String>.from(config);
        return (ok: notifyTestOk, error: notifyTestOk ? null : 'ntfy: boom');
      });

  /// Addresses [confirmEmail] accepted, and the code it accepts.
  final List<String> confirmedEmailList = [];
  static const String emailCode = '123456';

  @override
  Future<List<String>> confirmedEmails() =>
      _run('confirmedEmails', () => [...confirmedEmailList]);

  @override
  Future<void> sendEmailCode(String email) =>
      _run('sendEmailCode:$email', () {});

  @override
  Future<void> confirmEmail(String email, String code) =>
      _run('confirmEmail:$email', () {
        if (code != emailCode) {
          throw ApiException(403, '{"error":"wrong"}');
        }
        confirmedEmailList.add(email);
      });

  /// Frames [chat] replays for a turn; tests override to script a chat.
  List<ChatEvent> chatScript = const [
    ChatSourcesEvent([]),
    ChatDeltaEvent('Hello '),
    ChatDeltaEvent('there.'),
    ChatDoneEvent(),
  ];

  /// History sent with the most recent [chat] call.
  List<ChatMessage>? lastChatHistory;

  /// Workspace sent with the most recent [chat] call.
  String? lastChatWorkspaceId;

  /// Collection and read-only flag sent with the most recent [chat] call.
  String? lastChatCollectionId;
  bool? lastChatCollectionOnly;
  bool? lastChatReadOnly;

  @override
  Stream<ChatEvent> chat(
    String message,
    List<ChatMessage> history, {
    String? workspaceId,
    String? collectionId,
    bool collectionOnly = false,
    bool readOnly = false,
  }) {
    log.add('chat:$message');
    lastChatHistory = history;
    lastChatWorkspaceId = workspaceId;
    lastChatCollectionId = collectionId;
    lastChatCollectionOnly = collectionOnly;
    lastChatReadOnly = readOnly;
    final fail = failWith;
    if (fail != null) return Stream.error(fail);
    return Stream.fromIterable(chatScript);
  }
}
