import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:skippy/models/collection.dart';
import 'package:skippy/models/note.dart';
import 'package:skippy/state/notes_store.dart';
import 'package:skippy/widgets/labels_sheet.dart';

import 'fake_api.dart';

const _reading = NoteCollection(
  id: 'reading',
  workspaceId: 'w-default',
  name: 'Reading',
);
const _projects = NoteCollection(
  id: 'projects',
  workspaceId: 'w-default',
  name: 'Projects',
);

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 600));

/// A workspace with two collections, a label offered everywhere, one offered
/// in Reading only, and a note in each collection carrying the first.
Future<(FakeApi, NotesStore)> _setUp() async {
  final api = FakeApi();
  api.workspaces['w-default'] = api.workspaces['w-default']!.copyWith(
    collections: [_reading, _projects],
  );
  api.labels['urgent'] = const Label(
    id: 'urgent',
    workspaceId: 'w-default',
    name: 'Urgent',
  );
  api.labels['fiction'] = const Label(
    id: 'fiction',
    workspaceId: 'w-default',
    name: 'Fiction',
    collectionId: 'reading',
  );
  final now = DateTime.now();
  for (final (id, collection, labelIds) in [
    ('book', _reading.id, {'urgent', 'fiction'}),
    ('plan', _projects.id, {'urgent'}),
  ]) {
    api.notes[id] = Note(
      id: id,
      workspaceId: 'w-default',
      collectionId: collection,
      title: id,
      labelIds: labelIds,
      createdAt: now,
      updatedAt: now,
    );
  }
  final store = NotesStore(api: api, currentUserId: 'u-me');
  await store.load();
  return (api, store);
}

void main() {
  test('a collection lists the workspace labels plus its own', () async {
    final (_, store) = await _setUp();

    store.selectCollection(_reading.id);
    expect(store.labels.map((l) => l.id), ['fiction', 'urgent']);
    store.selectCollection(_projects.id);
    expect(store.labels.map((l) => l.id), ['urgent']);
    expect(store.labelsForNote(store.noteById('book')!).map((l) => l.id), [
      'fiction',
      'urgent',
    ]);
    store.dispose();
  });

  test('a new label is limited to the open collection when there are '
      'several', () async {
    final (api, store) = await _setUp();
    store.selectCollection(_projects.id);

    final label = store.createLabel('Q3', collectionId: store.newLabelScope());
    expect(label.collectionId, _projects.id);
    await _settle();
    expect(api.labels[label.id]!.collectionId, _projects.id);
    store.dispose();
  });

  test(
    'moving a note drops the labels limited to its old collection',
    () async {
      final (api, store) = await _setUp();

      store.moveToCollection('book', _projects.id);
      expect(store.noteById('book')!.labelIds, {'urgent'});
      await _settle();
      expect(api.notes['book']!.labelIds, {'urgent'});
      store.dispose();
    },
  );

  test('narrowing a label takes it off notes in other collections', () async {
    final (api, store) = await _setUp();

    expect(store.notesLosingLabel('urgent', _reading.id), 1);
    store.setLabelCollection('urgent', _reading.id);
    expect(store.labelById('urgent')!.collectionId, _reading.id);
    expect(store.noteById('plan')!.labelIds, isEmpty);
    expect(store.noteById('book')!.labelIds, {'urgent', 'fiction'});
    await _settle();
    expect(api.labels['urgent']!.collectionId, _reading.id);
    expect(api.notes['plan']!.labelIds, isEmpty);

    // Renaming leaves the scope alone; widening sends an explicit null.
    store.updateLabel('urgent', name: 'Now');
    await _settle();
    expect(api.labels['urgent']!.collectionId, _reading.id);
    store.setLabelCollection('urgent', null);
    await _settle();
    expect(api.labels['urgent']!.collectionId, isNull);
    store.dispose();
  });

  test('deleting a collection deletes its labels', () async {
    final (api, store) = await _setUp();

    store.deleteCollection(_reading.id);
    expect(store.labelById('fiction'), isNull);
    expect(store.noteById('book')!.labelIds, {'urgent'});
    await _settle();
    expect(api.labels.containsKey('fiction'), isFalse);
    store.dispose();
  });

  group('label editor', () {
    /// Pumps a button that runs [open] against [store].
    Future<void> pumpOpener(
      WidgetTester tester,
      NotesStore store,
      void Function(BuildContext) open,
    ) async {
      tester.view.physicalSize = const Size(1000, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      // Above the app, as in production: sheets open on a route of their own.
      await tester.pumpWidget(
        ChangeNotifierProvider<NotesStore>.value(
          value: store,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => open(context),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('a new label starts limited to the open collection', (
      tester,
    ) async {
      final (_, store) =
          await tester.runAsync(_setUp) ?? (throw StateError(''));
      addTearDown(store.dispose);
      store.selectCollection(_projects.id);
      await pumpOpener(tester, store, (c) => LabelEditorDialog.show(c, null));

      expect(find.text('Only in Projects'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'Q3');
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();
      expect(
        store
            .labelsInWorkspace('w-default')
            .singleWhere((l) => l.name == 'Q3')
            .collectionId,
        _projects.id,
      );
    });

    testWidgets('limiting a label asks first when notes would lose it', (
      tester,
    ) async {
      final (_, store) =
          await tester.runAsync(_setUp) ?? (throw StateError(''));
      addTearDown(store.dispose);
      store.selectCollection(_reading.id);
      await pumpOpener(
        tester,
        store,
        (c) => LabelEditorDialog.show(c, 'urgent'),
      );

      await tester.tap(find.text('Only in Reading'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Limit Urgent to Reading?'), findsOneWidget);
      expect(find.textContaining('comes off 1 note'), findsOneWidget);
      await tester.tap(find.text('Limit label'));
      await tester.pumpAndSettle();

      expect(store.labelById('urgent')!.collectionId, _reading.id);
      expect(store.noteById('plan')!.labelIds, isEmpty);
    });

    testWidgets('a note is offered only the labels of its collection', (
      tester,
    ) async {
      final (_, store) =
          await tester.runAsync(_setUp) ?? (throw StateError(''));
      addTearDown(store.dispose);
      await pumpOpener(tester, store, (c) => LabelsSheet.show(c, 'plan'));

      expect(find.text('Urgent'), findsOneWidget);
      expect(find.text('Fiction'), findsNothing);
    });

    testWidgets('the sheet lists what the note carries first, and keeps it '
        'there while ticking', (tester) async {
      final (_, store) =
          await tester.runAsync(_setUp) ?? (throw StateError(''));
      addTearDown(store.dispose);
      store.createLabel('Alpha');
      await pumpOpener(tester, store, (c) => LabelsSheet.show(c, 'plan'));

      double top(String name) => tester.getTopLeft(find.text(name)).dy;
      Finder tick(String name) => find.descendant(
        of: find.widgetWithText(ListTile, name),
        matching: find.byIcon(Icons.check),
      );
      expect(top('Urgent'), lessThan(top('Alpha')));
      expect(tick('Urgent'), findsOneWidget);
      expect(tick('Alpha'), findsNothing);
      expect(find.text('Manage labels'), findsOneWidget);

      await tester.tap(find.text('Urgent'));
      await tester.pumpAndSettle();
      expect(store.noteById('plan')!.labelIds, isEmpty);
      expect(tick('Urgent'), findsNothing);
      expect(top('Urgent'), lessThan(top('Alpha')));
    });
  });
}
