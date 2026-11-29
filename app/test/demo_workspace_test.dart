import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/models/note.dart';
import 'package:skippy/state/demo_workspace.dart';
import 'package:skippy/state/note_links.dart';
import 'package:skippy/state/notes_store.dart';
import 'package:skippy/state/starter_notes.dart';

import 'fake_api.dart';

NotesStore _storeFor(FakeApi api, StarterContent starter) => NotesStore(
  api: api,
  currentUserId: 'u-me',
  accountOrigin: AccountOrigin.justCreated,
  starterContent: starter,
);

/// The demo reads its pictures from the asset bundle, real I/O that an
/// event-queue pump does not wait for, so this polls until writes stop.
Future<void> _settle(NotesStore store) async {
  const poll = Duration(milliseconds: 5);
  for (var quiet = 0, i = 0; quiet < 20 && i < 2000; i++) {
    await Future<void>.delayed(poll);
    quiet = store.hasPendingWork ? 0 : quiet + 1;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime(2026, 11, 29, 12);

  test('the demo shows every note kind but audio, and every layout', () {
    final demo = demoWorkspace(now);

    expect(
      demo.notes.map((note) => note.kind).toSet(),
      NoteKind.values.toSet()..remove(NoteKind.audio),
    );
    expect(demo.collections.map((c) => c.layout).toSet(), {
      'masonry',
      'board',
      'calendar',
      'list',
    });
    expect(
      demo.notes.expand((note) => note.items).map((item) => item.depth),
      contains(1),
    );
  });

  test('demo links point at demo notes and reminders lie ahead', () {
    final demo = demoWorkspace(now);
    final ids = {for (final note in demo.notes) note.id};

    final links = [
      for (final note in demo.notes) ...findNoteLinks(note.content),
    ];
    expect(links, isNotEmpty);
    for (final link in links) {
      expect(ids, contains(link.noteId));
    }

    for (final note in demo.notes) {
      for (final at in [
        ?note.reminderAt,
        for (final reminder in note.itemReminders) reminder.at,
      ]) {
        expect(at.isAfter(now), isTrue, reason: note.title);
      }
    }
  });

  test('a new account asking for the demo gets it, and opens it', () async {
    final api = FakeApi();
    final store = _storeFor(api, StarterContent.demo);
    addTearDown(store.dispose);

    await store.load();
    await _settle(store);

    final demo = api.workspaces.values.singleWhere(
      (workspace) => workspace.name == kDemoWorkspaceName,
    );
    final demoNotes = api.notes.values.where((n) => n.workspaceId == demo.id);
    expect(demoNotes.length, demoWorkspace(now).notes.length);
    expect(
      demoNotes.expand((note) => note.attachments),
      hasLength(kDemoPhotos.length),
    );
    expect(store.activeWorkspace?.id, demo.id);
    // The starter notes still welcome the account in its own workspace.
    expect(
      api.notes.values.where((n) => n.workspaceId == api.defaultWorkspaceId),
      hasLength(3),
    );
  });

  test('a new account without the demo gets only the starter notes', () async {
    final api = FakeApi();
    final store = _storeFor(api, StarterContent.welcome);
    addTearDown(store.dispose);

    await store.load();
    await _settle(store);

    expect(api.workspaces.values.map((w) => w.name), isNot(contains('Demo')));
    expect(api.notes, hasLength(3));
  });
}
