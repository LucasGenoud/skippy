import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/models/collection.dart';
import 'package:skippy/models/note.dart';
import 'package:skippy/models/saved_view.dart';
import 'package:skippy/models/workspace.dart';
import 'package:skippy/state/notes_store.dart';
import 'package:skippy/util/backup.dart';

import 'fake_api.dart';

const homeNoteId = '44444444-4444-4444-8444-444444444444';

void main() {
  final created = DateTime.utc(2020, 1, 2, 3, 4, 5);
  final updated = DateTime.utc(2021, 6, 7, 8, 9, 10);

  test(
    'zip backup round-trips owned workspace data and attachment bytes',
    () async {
      final note = Note(
        id: 'note-old',
        workspaceId: 'w-travel',
        collectionId: 'reading',
        kind: NoteKind.checklist,
        title: 'Packing',
        items: const [
          ChecklistItem(id: 'item-old', text: 'Passport', done: true),
          ChecklistItem(id: 'item-visa', text: 'Visa'),
        ],
        itemReminders: {
          'item-visa': ItemReminder(
            itemId: 'item-visa',
            at: DateTime.utc(2027, 3, 4),
            repeat: ReminderRepeat.monthly,
          ),
        },
        color: 'teal',
        pinned: true,
        archived: true,
        trashed: true,
        position: 42,
        stageId: 'stage-old',
        stagePosition: 84,
        reminderAt: DateTime.utc(2027, 1, 1),
        createdAt: created,
        updatedAt: updated,
        labelIds: const {'label-old'},
        attachments: const [
          Attachment(
            id: 'attachment-old',
            mime: 'application/pdf',
            filename: '../ticket.pdf',
            size: 3,
          ),
        ],
      );
      final bytes = await createBackupArchive(
        workspaces: const [
          Workspace(id: 'w-default', name: 'My notes', isDefault: true),
          Workspace(
            id: 'w-travel',
            collections: [
              NoteCollection(
                id: 'reading',
                workspaceId: 'w-travel',
                name: 'Reading',
                icon: 'book',
                color: '#00897B',
                layout: 'board',
              ),
            ],
            name: 'Travel',
            notesEnabled: false,
            // What the backup keeps is the owner's switches, never the
            // provider behind them.
            ai: WorkspaceAi(
              providerReady: true,
              switches: AiSwitches(labeling: false, assistantAccess: false),
            ),
            savedViews: [
              SavedView(
                id: 'pinned',
                name: 'Pinned',
                query: 'is:pinned',
                position: 1024,
              ),
            ],
          ),
        ],
        notes: [note],
        labels: const [
          Label(
            id: 'label-old',
            workspaceId: 'w-travel',
            name: 'Travel',
            color: '#123456',
            icon: 'flight',
            position: 12,
          ),
        ],
        stages: const [
          Stage(
            id: 'stage-old',
            collectionId: 'reading',
            workspaceId: 'w-travel',
            name: 'Ready',
            color: '#abcdef',
            position: 24,
          ),
        ],
        readAttachment: (_) async => Uint8List.fromList([1, 2, 3]),
        now: DateTime.utc(2026, 7, 22),
      );

      final restored = parseBackupArchive(bytes);
      expect(restored.workspaces.map((workspace) => workspace.name), [
        'My notes',
        'Travel',
      ]);
      final travel = restored.workspaces.last;
      expect(travel.collections.single.layout, 'board');
      expect(travel.notes.single.collectionId, 'reading');
      expect(travel.stages.single.collectionId, 'reading');
      expect(travel.savedViews.single.query, 'is:pinned');
      expect(travel.notesEnabled, isFalse);
      expect(travel.boardEnabled, isTrue);
      expect(
        travel.aiSwitches,
        const AiSwitches(labeling: false, assistantAccess: false),
      );
      expect(restored.workspaces.first.aiSwitches, const AiSwitches());
      expect(travel.labels.single.name, 'Travel');
      expect(travel.labels.single.position, 12);
      expect(travel.stages.single.name, 'Ready');
      expect(travel.stages.single.position, 24);
      expect(travel.notes.single.title, 'Packing');
      expect(travel.notes.single.kind, NoteKind.checklist);
      expect(travel.notes.single.items.first.id, 'item-old');
      expect(travel.notes.single.items.first.text, 'Passport');
      expect(travel.notes.single.items.first.done, isTrue);
      expect(travel.notes.single.items.last.id, 'item-visa');
      expect(travel.notes.single.archived, isTrue);
      expect(travel.notes.single.trashed, isTrue);
      expect(travel.notes.single.position, 42);
      expect(travel.notes.single.stageId, 'stage-old');
      expect(travel.notes.single.stagePosition, 84);
      expect(travel.notes.single.labelIds, ['label-old']);
      expect(travel.notes.single.itemReminders.single.itemId, 'item-visa');
      // Parsed like every other reminder the app reads: the same instant,
      // in this device's zone.
      expect(
        travel.notes.single.itemReminders.single.at.toUtc(),
        DateTime.utc(2027, 3, 4),
      );
      expect(
        travel.notes.single.itemReminders.single.repeat,
        ReminderRepeat.monthly,
      );
      expect(travel.notes.single.attachments.single.filename, '../ticket.pdf');
      expect(travel.notes.single.attachments.single.bytes, [1, 2, 3]);
      expect(
        backupFilename(DateTime.utc(2026, 7, 22)),
        'skippy-backup-2026-07-22.zip',
      );
    },
  );

  test('version 2 backup migrates board-only workspaces into General', () {
    final archive = Archive()
      ..addFile(
        ArchiveFile.string(
          'backup.json',
          jsonEncode({
            'format': 'skippy-backup',
            'version': 2,
            'workspaces': [
              {
                'id': 'old',
                'name': 'Old',
                'is_default': true,
                'notes_enabled': false,
                'board_enabled': true,
                'notes': [],
                'labels': [],
                'stages': [],
              },
            ],
          }),
        ),
      );
    final backup = parseBackupArchive(ZipEncoder().encodeBytes(archive));
    expect(backup.workspaces.single.collections.single.name, 'General');
    expect(backup.workspaces.single.collections.single.layout, 'board');
  });

  test('invalid archives are rejected before restore', () {
    expect(
      () => parseBackupArchive(Uint8List.fromList([1, 2, 3])),
      throwsA(isA<FormatException>()),
    );
  });

  test(
    'restore replaces owned workspaces and leaves invited workspaces alone',
    () async {
      final api = FakeApi();
      api.workspaces['w-old'] = const Workspace(
        id: 'w-old',
        name: 'Old project',
        owner: UserRef(id: 'u-me', name: 'Me'),
      );
      api.workspaces['w-invited'] = const Workspace(
        id: 'w-invited',
        name: 'Shared with me',
        owner: UserRef(id: 'u-other', name: 'Other'),
      );
      api.notes['old-default'] = Note(
        id: 'old-default',
        workspaceId: 'w-default',
        title: 'Delete me',
        createdAt: created,
        updatedAt: updated,
        owner: const UserRef(id: 'u-me', name: 'Me'),
      );
      api.notes['old-project'] = Note(
        id: 'old-project',
        workspaceId: 'w-old',
        title: 'Delete me too',
        createdAt: created,
        updatedAt: updated,
        owner: const UserRef(id: 'u-me', name: 'Me'),
      );
      api.notes['invited-note'] = Note(
        id: 'invited-note',
        workspaceId: 'w-invited',
        title: 'Keep me',
        createdAt: created,
        updatedAt: updated,
        owner: const UserRef(id: 'u-other', name: 'Other'),
      );
      api.labels['old-label'] = const Label(
        id: 'old-label',
        workspaceId: 'w-default',
        name: 'Old',
      );
      api.stages['old-stage'] = const Stage(
        id: 'old-stage',
        workspaceId: 'w-default',
        name: 'Old',
      );
      final store = NotesStore(api: api, currentUserId: 'u-me');
      addTearDown(store.dispose);
      await store.load();
      expect(
        store.ownedWorkspaces.map((workspace) => workspace.id),
        containsAll(['w-default', 'w-old']),
      );
      expect(
        store.ownedWorkspaces.map((workspace) => workspace.id),
        isNot(contains('w-invited')),
      );
      expect(
        store.notesForBackup.map((note) => note.id),
        containsAll(['old-default', 'old-project']),
      );
      expect(
        store.notesForBackup.map((note) => note.id),
        isNot(contains('invited-note')),
      );

      final backup = BackupBundle(
        workspaces: [
          BackupWorkspace(
            id: 'backup-default',
            collections: const [
              NoteCollection(
                id: 'reading',
                workspaceId: 'backup-default',
                name: 'Reading',
                layout: 'board',
              ),
            ],
            savedViews: const [
              SavedView(id: 'v', name: 'Open', query: 'is:open'),
            ],
            name: 'Restored home',
            isDefault: true,
            labels: const [
              BackupLabel(id: 'old-travel', name: 'Travel', position: 10),
            ],
            stages: const [
              BackupStage(
                id: 'old-ready',
                collectionId: 'reading',
                name: 'Ready',
                position: 20,
              ),
            ],
            notes: [
              BackupNote(
                id: homeNoteId,
                collectionId: 'reading',
                kind: NoteKind.text,
                title: 'Home',
                content: 'Restored',
                items: const [],
                color: 'blue',
                pinned: false,
                archived: false,
                position: 30,
                stageId: 'old-ready',
                stagePosition: 40,
                reminderAt: null,
                createdAt: created,
                updatedAt: updated,
                labelIds: const ['old-travel'],
                attachments: const [],
              ),
            ],
          ),
          BackupWorkspace(
            id: 'backup-project',
            name: 'New project',
            isDefault: false,
            boardEnabled: false,
            aiSwitches: const AiSwitches(chat: false),
            labels: const [],
            stages: const [],
            notes: [
              BackupNote(
                id: 'backup-project-note',
                kind: NoteKind.markdown,
                title: 'Imported',
                content:
                    '**kept** [[$homeNoteId|Home]] ![doc](attachment:old-doc)',
                items: const [],
                color: 'green',
                pinned: true,
                archived: true,
                trashed: true,
                reminderAt: DateTime.utc(2027, 2, 3),
                createdAt: created,
                updatedAt: updated,
                labelIds: const [],
                attachments: [
                  BackupAttachment(
                    id: 'old-doc',
                    filename: 'doc.txt',
                    mime: 'text/plain',
                    bytes: Uint8List.fromList([4, 5, 6]),
                  ),
                ],
              ),
            ],
          ),
          const BackupWorkspace(
            id: 'backup-skipped',
            name: 'Do not restore',
            isDefault: false,
            labels: [],
            stages: [],
            notes: [],
          ),
        ],
      );
      var progress = (done: 0, total: 0);
      final result = await store.restoreBackup(
        backup,
        workspaceIds: const {'backup-default', 'backup-project'},
        onProgress: (done, total) => progress = (done: done, total: total),
      );

      expect(api.workspaces['w-default']!.savedViews.single.query, 'is:open');
      final restoredCollection =
          api.workspaces['w-default']!.collections.single;
      expect(restoredCollection.id, isNot('reading'));
      expect(restoredCollection.name, 'Reading');
      expect(restoredCollection.layout, 'board');
      expect(
        api.notes.values.singleWhere((n) => n.title == 'Home').collectionId,
        restoredCollection.id,
      );
      expect(
        api.stages.values.singleWhere((s) => s.name == 'Ready').collectionId,
        restoredCollection.id,
      );
      expect(result.workspaces, 2);
      expect(result.notes, 2);
      expect(result.attachments, 1);
      expect(result.labels, 1);
      expect(result.stages, 1);
      expect(progress.done, progress.total);
      expect(
        api.workspaces.values.map((workspace) => workspace.name),
        containsAll(['Restored home', 'New project', 'Shared with me']),
      );
      expect(
        api.workspaces.values.map((workspace) => workspace.name),
        isNot(contains('Old project')),
      );
      expect(
        api.workspaces.values.map((workspace) => workspace.name),
        isNot(contains('Do not restore')),
      );
      expect(
        api.workspaces.values
            .singleWhere((workspace) => workspace.name == 'New project')
            .boardEnabled,
        isFalse,
      );
      expect(
        api.workspaces.values
            .singleWhere((workspace) => workspace.name == 'New project')
            .ai
            .switches,
        const AiSwitches(chat: false),
      );
      expect(api.notes, isNot(contains('old-default')));
      expect(api.notes, isNot(contains('old-project')));
      expect(api.notes['invited-note']?.title, 'Keep me');
      expect(
        api.notes.values.map((note) => note.title),
        containsAll(['Home', 'Imported', 'Keep me']),
      );
      final restoredHome = api.notes.values.singleWhere(
        (note) => note.title == 'Home',
      );
      expect(restoredHome.labelIds, hasLength(1));
      expect(restoredHome.stageId, isNotNull);
      final restoredProject = api.notes.values.singleWhere(
        (note) => note.title == 'Imported',
      );
      expect(restoredProject.trashed, isTrue);
      // Restored notes get new ids, and links between them follow.
      // Re-uploaded files get new ids too, and pictures in the text follow.
      final doc = restoredProject.attachments.single;
      expect(doc.filename, 'doc.txt');
      expect(
        restoredProject.content,
        '**kept** [[${restoredHome.id}|Home]] ![doc](attachment:${doc.id})',
      );
    },
  );

  test(
    'nested checklists, drawings and trackers survive backup and restore',
    () async {
      const drawing = '{"v":1,"s":[{"w":8,"p":[10,10,5,5]}]}';
      const tracker = '{"v":1,"style":"habit","log":{"2026-11-01":1}}';
      Note note(String id, NoteKind kind, {String content = ''}) => Note(
        id: id,
        workspaceId: 'w-default',
        kind: kind,
        title: id,
        content: content,
        items: kind == NoteKind.checklist
            ? const [
                ChecklistItem(id: 'task', text: 'Pack'),
                ChecklistItem(id: 'sub', text: 'Charger', depth: 1),
              ]
            : const [],
        createdAt: created,
        updatedAt: updated,
      );
      final bytes = await createBackupArchive(
        workspaces: const [
          Workspace(id: 'w-default', name: 'My notes', isDefault: true),
        ],
        notes: [
          note('list', NoteKind.checklist),
          note('sketch', NoteKind.drawing, content: drawing),
          note('habit', NoteKind.tracker, content: tracker),
        ],
        labels: const [],
        stages: const [],
        readAttachment: (_) async => Uint8List(0),
      );

      final api = FakeApi();
      final store = NotesStore(api: api, currentUserId: 'u-me');
      addTearDown(store.dispose);
      await store.load();
      await store.restoreBackup(parseBackupArchive(bytes));

      Note restored(String title) =>
          api.notes.values.singleWhere((n) => n.title == title);
      expect(restored('list').items.map((item) => item.depth), [0, 1]);
      expect(restored('sketch').kind, NoteKind.drawing);
      expect(restored('sketch').content, drawing);
      expect(restored('habit').kind, NoteKind.tracker);
      expect(restored('habit').content, tracker);
    },
  );

  test('a label limited to a collection stays limited after restore', () async {
    final bytes = await createBackupArchive(
      workspaces: const [
        Workspace(
          id: 'w-default',
          name: 'My notes',
          isDefault: true,
          collections: [
            NoteCollection(
              id: 'old-general',
              workspaceId: 'w-default',
              name: 'General',
            ),
            NoteCollection(
              id: 'old-reading',
              workspaceId: 'w-default',
              name: 'Reading',
            ),
          ],
        ),
      ],
      notes: const [],
      labels: const [
        Label(id: 'everywhere', workspaceId: 'w-default', name: 'Urgent'),
        Label(
          id: 'scoped',
          workspaceId: 'w-default',
          name: 'Fiction',
          collectionId: 'old-reading',
        ),
      ],
      stages: const [],
      readAttachment: (_) async => Uint8List(0),
    );

    final api = FakeApi();
    final store = NotesStore(api: api, currentUserId: 'u-me');
    addTearDown(store.dispose);
    await store.load();
    await store.restoreBackup(parseBackupArchive(bytes));

    final reading = api.workspaces.values
        .expand((w) => w.collections)
        .singleWhere((c) => c.name == 'Reading');
    Label restored(String name) =>
        api.labels.values.singleWhere((l) => l.name == name);
    expect(restored('Fiction').collectionId, reading.id);
    expect(restored('Urgent').collectionId, isNull);
  });
}
