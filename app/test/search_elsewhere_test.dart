import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/models/collection.dart';
import 'package:skippy/state/notes_store.dart';
import 'package:skippy/state/settings_store.dart';

import 'collections_test.dart' show projects, reading;
import 'fake_api.dart';
import 'notes_store_test.dart' show serverNote;
import 'widget_test.dart' show homeApp;

void main() {
  late FakeApi api;
  late NotesStore store;
  late SettingsStore settings;
  final general = NoteCollection.generalId('w-default');

  setUp(() async {
    api = FakeApi();
    final workspace = api.workspaces['w-default']!;
    api.workspaces['w-default'] = workspace.copyWith(
      collections: [...workspace.collections, reading, projects],
    );
    api.notes['todo'] = serverNote(
      'todo',
      title: 'Call the library',
      workspaceId: 'w-default',
    ).copyWith(collectionId: general);
    api.notes['book'] = serverNote(
      'book',
      title: 'Dune',
      workspaceId: 'w-default',
    ).copyWith(collectionId: reading.id);
    store = NotesStore(api: api, currentUserId: 'u-me');
    settings = SettingsStore(api: api);
    await store.load();
    store.selectCollection(general);
  });

  Future<void> pumpHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(homeApp(store, settings: settings));
    await tester.pumpAndSettle();
  }

  Future<void> search(WidgetTester tester, String query) async {
    await tester.enterText(find.byType(TextField).first, query);
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    store.dispose();
    await tester.pumpAndSettle();
  }

  test('finds what the open collection does not hold', () {
    List<String> ids(ViewSelection view) => [
      for (final n in store.notesElsewhere(view, 'dune')) n.id,
    ];

    expect(ids(ViewSelection.notes), ['book']);
    expect(ids(ViewSelection.all), isEmpty);
    expect([
      for (final n in store.notesFor(ViewSelection.all, '').others) n.id,
    ], unorderedEquals(['todo', 'book']));
    store.dispose();
  });

  testWidgets('shows matches from other collections under their name', (
    tester,
  ) async {
    await pumpHome(tester);
    expect(find.text('Dune'), findsNothing);

    await search(tester, 'dune');
    expect(find.text('No matches in General'), findsOneWidget);
    expect(find.text('In other collections'), findsOneWidget);
    expect(find.text('Dune'), findsOneWidget);

    await tester.tap(find.text('Reading'));
    await tester.pumpAndSettle();
    expect(store.activeCollection?.id, reading.id);
    expect(find.text('Dune'), findsOneWidget);
    expect(find.text('In other collections'), findsNothing);
    await close(tester);
  });

  testWidgets('a board says how many are elsewhere and opens All notes', (
    tester,
  ) async {
    store.selectCollection(projects.id);
    await pumpHome(tester);
    await search(tester, 'dune');

    expect(find.text('1 match in other collections'), findsOneWidget);
    await tester.tap(find.text('Show'));
    await tester.pumpAndSettle();
    expect(find.text('All notes'), findsOneWidget);
    expect(find.text('Dune'), findsOneWidget);
    await close(tester);
  });
}
