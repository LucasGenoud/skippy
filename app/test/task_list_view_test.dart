import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/models/collection.dart';
import 'package:skippy/models/note.dart';
import 'package:skippy/state/notes_store.dart';
import 'package:skippy/widgets/tasks/task_list_view.dart';
import 'package:skippy/widgets/tasks/task_rows.dart';
import 'fake_api.dart';
import 'widget_test.dart' show homeApp;

const todo = NoteCollection(
  id: 'todo',
  workspaceId: 'w-default',
  name: 'To do',
  layout: 'tasks',
);

Note list(
  String id,
  String title,
  List<ChecklistItem> items, {
  Map<String, DateTime> due = const {},
}) => Note(
  id: id,
  workspaceId: 'w-default',
  collectionId: todo.id,
  kind: NoteKind.checklist,
  title: title,
  items: items,
  itemReminders: {
    for (final e in due.entries)
      e.key: ItemReminder(itemId: e.key, at: e.value),
  },
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

void main() {
  late FakeApi api;
  late NotesStore store;
  final yesterday = DateTime.now().subtract(const Duration(days: 1));

  setUp(() async {
    api = FakeApi();
    api.workspaces['w-default'] = api.workspaces['w-default']!.copyWith(
      collections: [todo],
    );
    for (final n in [
      list('groceries', 'Groceries', const [
        ChecklistItem(id: 'milk', text: 'Milk'),
        ChecklistItem(id: 'eggs', text: 'Eggs', done: true),
      ]),
      list(
        'admin',
        'Admin',
        const [ChecklistItem(id: 'passport', text: 'Renew passport')],
        due: {'passport': yesterday},
      ),
      Note(
        id: 'memo',
        workspaceId: 'w-default',
        collectionId: todo.id,
        title: 'Memo',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      ),
    ]) {
      api.notes[n.id] = n;
    }
    store = NotesStore(api: api, currentUserId: 'u-me');
    await store.load();
    store.selectCollection(todo.id);
  });

  tearDown(() => store.dispose());

  Finder inTasks(String text) => find.descendant(
    of: find.byWidgetPredicate((w) => w is TaskSectionCard || w is TaskGroup),
    matching: find.text(text),
  );

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(homeApp(store));
    await tester.pumpAndSettle();
  }

  testWidgets('shows each list as a section of open tasks', (tester) async {
    await pump(tester);

    expect(find.byType(TaskListView), findsOneWidget);
    expect(inTasks('Groceries'), findsOneWidget);
    expect(find.text('Milk'), findsOneWidget);
    expect(find.text('Eggs'), findsNothing);
    expect(find.text('1 done'), findsOneWidget);
    expect(find.text('2 open · 1 overdue'), findsOneWidget);
    expect(find.text("1 other note isn't a list"), findsOneWidget);

    await tester.tap(find.text('1 done'));
    await tester.pumpAndSettle();
    expect(find.text('Eggs'), findsOneWidget);
  });

  testWidgets('checking a task folds it under done', (tester) async {
    await pump(tester);

    final milkRow = find.ancestor(
      of: find.text('Milk'),
      matching: find.byType(Row),
    );
    await tester.tap(
      find.descendant(of: milkRow.first, matching: find.byType(Checkbox)),
    );
    await tester.pumpAndSettle();

    expect(store.noteById('groceries')!.items.first.done, isTrue);
    expect(find.text('Milk'), findsNothing);
    expect(find.text('2 done'), findsOneWidget);
  });

  testWidgets('overdue filter sorts by date and names each list', (
    tester,
  ) async {
    await pump(tester);

    await tester.tap(find.byKey(const ValueKey('task-filter-overdue')));
    await tester.pumpAndSettle();

    expect(find.text('Renew passport'), findsOneWidget);
    expect(find.text('Milk'), findsNothing);
    // By due date the list name rides on the task, not a section header.
    expect(inTasks('Admin'), findsOneWidget);
    expect(inTasks('Groceries'), findsNothing);
    expect(find.byType(TaskSectionCard), findsNothing);
  });

  testWidgets('the composer adds a task to the chosen list', (tester) async {
    await pump(tester);

    await tester.enterText(
      find.byKey(const ValueKey('task-composer-field')),
      'Bread',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    final first = store.noteById('groceries')!;
    expect(first.items.last.text, 'Bread');
    expect(find.text('Bread'), findsOneWidget);
  });
}
