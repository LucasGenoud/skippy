import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/models/collection.dart';
import 'package:skippy/models/note.dart';
import 'package:skippy/models/workspace.dart';
import 'package:skippy/state/note_availability.dart';
import 'package:skippy/state/notes_store.dart';
import 'package:skippy/state/tracker.dart';
import 'package:skippy/util/backup.dart';
import 'package:skippy/util/workspace_stats.dart';
import 'package:skippy/widgets/template_picker.dart';

import 'fake_api.dart';
import 'notes_store_test.dart' show serverNote;
import 'widget_test.dart' show flushTimers, homeApp;

const _me = UserRef(id: 'u-me', name: 'Ada');
const _home = 'w-default';

Note _packing({bool trashed = false}) {
  final now = DateTime(2026, 12);
  return Note(
    id: 't1',
    workspaceId: _home,
    collectionId: 'trips',
    kind: NoteKind.checklist,
    isTemplate: true,
    trashed: trashed,
    title: 'Packing',
    color: 'teal',
    items: const [
      ChecklistItem(id: 'a', text: 'Clothes', done: true),
      ChecklistItem(id: 'b', text: 'Socks', depth: 1),
    ],
    labelIds: const {'everywhere', 'trips-only'},
    createdAt: now,
    updatedAt: now,
    owner: _me,
  );
}

void main() {
  late FakeApi api;
  late NotesStore store;

  setUp(() {
    api = FakeApi();
    final home = api.workspaces[_home]!;
    api.workspaces[_home] = Workspace(
      id: home.id,
      name: home.name,
      isDefault: true,
      owner: _me,
      collections: [
        ...home.collections,
        const NoteCollection(id: 'trips', workspaceId: _home, name: 'Trips'),
      ],
    );
    api.labels['everywhere'] = const Label(
      id: 'everywhere',
      name: 'Everywhere',
      workspaceId: _home,
    );
    api.labels['trips-only'] = const Label(
      id: 'trips-only',
      name: 'Trips only',
      workspaceId: _home,
      collectionId: 'trips',
    );
    api.notes['t1'] = _packing();
    api.notes['n1'] = serverNote('n1', title: 'Rome', workspaceId: _home);
    store = NotesStore(api: api, currentUserId: 'u-me');
  });

  tearDown(() => store.dispose());

  List<String> shown(ViewSelection view, [String query = '']) {
    final sections = store.notesFor(view, query);
    return [
      for (final note in [...sections.pinned, ...sections.others]) note.id,
    ];
  }

  test('templates show on their own page and nowhere else', () async {
    await store.load();
    expect(shown(ViewSelection.templates), ['t1']);
    expect(shown(ViewSelection.all), ['n1']);
    expect(shown(ViewSelection.all, 'packing'), isEmpty);
    store.selectCollection('trips');
    expect(shown(ViewSelection.notes), isEmpty);
    expect(shown(const ViewSelection(NoteView.label, 'everywhere')), isEmpty);
    expect(store.linkTargets('Pack'), isEmpty);
    expect(store.notesForExport.map((n) => n.id), ['n1']);

    final stats = computeWorkspaceStats(
      now: DateTime(2026, 12),
      notes: store.notesInWorkspace(_home),
      labels: store.labels,
      stages: const [],
    );
    expect(stats.activeNotes, 1);
  });

  test('a trashed template waits in Trash and comes back as one', () async {
    await store.load();
    store.moveToTrash('t1');
    expect(shown(ViewSelection.templates), isEmpty);
    expect(shown(ViewSelection.trash), ['t1']);
    store.restoreFromTrash('t1');
    expect(shown(ViewSelection.templates), ['t1']);
  });

  test('a note starts from a template in the open collection', () async {
    await store.load();
    final open = store.activeCollection!.id;
    expect(open, isNot('trips'));
    final note = store.startFromTemplate('t1')!;

    expect(note.isTemplate, isFalse);
    expect(note.title, 'Packing');
    expect(note.color, 'teal');
    expect(note.collectionId, open);
    expect(note.items.map((i) => i.text), ['Clothes', 'Socks']);
    expect(note.items.map((i) => i.depth), [0, 1]);
    expect(note.items.any((i) => i.done), isFalse);
    // A label limited to another collection has no place here.
    expect(note.labelIds, {'everywhere'});
    await pumpEventQueue();
    expect(api.notes[note.id]!.isTemplate, isFalse);
    expect(api.notes['t1']!.isTemplate, isTrue);
  });

  test('saving a note as a template leaves the note alone', () async {
    api.notes['n1'] = serverNote(
      'n1',
      title: 'Rome',
      kind: NoteKind.checklist,
      workspaceId: _home,
      reminderAt: DateTime(2099),
      items: const [ChecklistItem(id: 'x', text: 'Tickets', done: true)],
    );
    await store.load();
    final template = store.saveAsTemplate('n1')!;
    expect(template.isTemplate, isTrue);
    expect(template.title, 'Rome');
    expect(template.reminderAt, isNull);
    expect(template.items.single.done, isFalse);
    expect(store.noteById('n1')!.items.single.done, isTrue);
    await pumpEventQueue();
    expect(api.notes[template.id]!.isTemplate, isTrue);
  });

  test('a tracker template starts from nothing logged', () async {
    final log = const Tracker(
      style: TrackerStyle.habit,
    ).toggle(DateTime(2026, 12, 1)).encode();
    api.notes['n1'] = serverNote(
      'n1',
      kind: NoteKind.tracker,
      content: log,
      workspaceId: _home,
    );
    await store.load();
    final tracker = Tracker.parse(store.saveAsTemplate('n1')!.content);
    expect(tracker.style, TrackerStyle.habit);
    expect(tracker.log, isEmpty);
  });

  test('a copy of a template is a template', () async {
    await store.load();
    expect(store.duplicate('t1')!.isTemplate, isTrue);
  });

  test('deleting a collection keeps its templates', () async {
    await store.load();
    final other = store.activeCollection!.id;
    store.deleteCollection('trips');
    expect(store.noteById('t1')!.trashed, isFalse);
    expect(store.noteById('t1')!.collectionId, other);
    expect(store.noteById('t1')!.labelIds, {'everywhere'});
  });

  test('a template takes nothing that belongs to a note', () async {
    await store.load();
    final can = NoteAvailability(store, store.noteById('t1'));
    expect(can.canUseAsNote, isFalse);
    expect(can.canArchive, isFalse);
    expect(can.canAssign, isFalse);
    expect(can.canMoveToCollection, isFalse);
    expect(can.canSaveAsTemplate, isFalse);
    expect(can.canStartNote, isTrue);
    expect(can.canTrash, isTrue);
  });

  test('templates survive a backup and an offline restart', () async {
    await store.load();
    final bytes = await createBackupArchive(
      workspaces: store.ownedWorkspaces,
      notes: store.notesForBackup,
      labels: store.labelsForBackup,
      stages: store.stagesForBackup,
      readAttachment: (_) async => throw StateError('no files'),
    );
    final notes = parseBackupArchive(bytes).workspaces.single.notes;
    expect(
      {for (final n in notes) n.id: n.isTemplate},
      {'t1': true, 'n1': false},
    );
    expect(Note.fromJson(_packing().toJson()).isTemplate, isTrue);
  });

  testWidgets('the new-note button offers templates and opens a note', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await store.load();
    await tester.pumpWidget(homeApp(store));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('New note'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Template'));
    await tester.pumpAndSettle();
    expect(find.byType(TemplatePicker), findsOneWidget);
    await tester.tap(find.text('Packing'));
    await tester.pumpAndSettle();

    // Editing the new note, so nothing calls it a template.
    expect(find.text('Use template'), findsNothing);
    expect(store.notesFor(ViewSelection.notes, '').others, hasLength(2));
    await flushTimers(tester);
  });

  testWidgets('without templates the new-note button does not mention them', (
    tester,
  ) async {
    api.notes.remove('t1');
    await store.load();
    await tester.pumpWidget(homeApp(store));
    await tester.pumpAndSettle();
    expect(find.text('Template', skipOffstage: false), findsNothing);
    expect(find.byTooltip('New from template'), findsNothing);
  });

  testWidgets('the Templates page writes and uses templates', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await store.load();
    await tester.pumpWidget(homeApp(store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Templates'));
    await tester.pumpAndSettle();
    expect(find.text('Rome'), findsNothing);

    await tester.tap(find.byTooltip('New template'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Note').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Title').last,
      'Standup',
    );
    await tester.pumpAndSettle();
    final made = store.templates.firstWhere((t) => t.title == 'Standup');
    expect(made.isTemplate, isTrue);

    // Using it carries on in a note.
    await tester.tap(find.text('Use template'));
    await tester.pumpAndSettle();
    expect(find.text('Use template'), findsNothing);
    final notes = store.notesFor(ViewSelection.all, 'standup').others;
    expect(notes.single.isTemplate, isFalse);
    await flushTimers(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
