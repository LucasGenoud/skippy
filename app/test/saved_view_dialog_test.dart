import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:skippy/state/notes_store.dart';
import 'package:skippy/widgets/saved_view_dialog.dart';
import 'fake_api.dart';

void main() {
  testWidgets('smart view filter chips show at once and edit the query', (
    tester,
  ) async {
    final store = NotesStore(api: FakeApi(), currentUserId: 'u-me');
    addTearDown(store.dispose);
    await store.load();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: const MaterialApp(
          home: SavedViewDialog(initialQuery: 'project'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // The search sheet's chips, with no toggle to open first.
    expect(find.text('Search filters'), findsNothing);
    await tester.ensureVisible(find.text('is:pinned').first);
    await tester.tap(find.text('is:pinned').first);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField).at(1)).controller!.text,
      'project is:pinned',
    );
    expect(store.savedViews, isEmpty);
  });

  testWidgets('an open smart view editor handles a deleted view', (
    tester,
  ) async {
    final store = NotesStore(api: FakeApi(), currentUserId: 'u-me');
    addTearDown(store.dispose);
    await store.load();
    final view = store.addSavedView(name: 'Pinned', query: 'is:pinned');
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: MaterialApp(home: SavedViewDialog(savedViewId: view.id)),
      ),
    );
    await tester.pumpAndSettle();
    store.removeSavedView(view.id);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('This smart view is no longer available'), findsOneWidget);
  });
}
