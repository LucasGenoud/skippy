import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/models/note.dart';
import 'package:skippy/state/task_list.dart';

Note list(
  String id,
  List<ChecklistItem> items, {
  Map<String, DateTime> due = const {},
}) => Note(
  id: id,
  workspaceId: 'w',
  kind: NoteKind.checklist,
  title: id,
  items: items,
  itemReminders: {
    for (final e in due.entries)
      e.key: ItemReminder(itemId: e.key, at: e.value),
  },
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

ChecklistItem row(String id, {bool done = false, int depth = 0}) =>
    ChecklistItem(id: id, text: id, done: done, depth: depth);

List<String> ids(TaskBlock b) => [for (final r in b.rows) r.id];

void main() {
  final now = DateTime(2026, 12, 6, 12);

  test('a task is a top-level row and the rows nested under it', () {
    final note = list('n', [
      row('a'),
      row('a1', depth: 1),
      row('a2', depth: 2, done: true),
      row('b', done: true),
      row('b1', depth: 1, done: true),
    ]);

    final blocks = taskBlocks(note);

    expect(blocks.map(ids), [
      ['a', 'a1', 'a2'],
      ['b', 'b1'],
    ]);
    expect(blocks.map((b) => b.finished), [false, true]);
  });

  test('a task is due at its soonest open reminder, subtasks included', () {
    final note = list(
      'n',
      [row('a'), row('a1', depth: 1), row('a2', depth: 1, done: true)],
      due: {'a': DateTime(2026, 12, 9), 'a1': DateTime(2026, 12, 7)},
    );

    expect(taskBlocks(note).single.due, DateTime(2026, 12, 7));
  });

  test('filters split open tasks by when they are due', () {
    final note = list(
      'n',
      [
        row('late'),
        row('today'),
        row('later'),
        row('undated'),
        row('done', done: true),
      ],
      due: {
        'late': DateTime(2026, 12, 5),
        'today': DateTime(2026, 12, 6, 18),
        'later': DateTime(2026, 12, 8),
      },
    );
    List<String> shown(TaskFilter f) => [
      for (final b in taskBlocks(note))
        if (taskMatches(b, f, now)) b.rows.first.id,
    ];

    expect(shown(TaskFilter.all), ['late', 'today', 'later', 'undated']);
    expect(shown(TaskFilter.today), ['late', 'today']);
    expect(shown(TaskFilter.overdue), ['late']);
    expect(shown(TaskFilter.done), ['done']);
  });

  test('each filter opens in the order that suits it', () {
    expect(TaskFilter.all.defaultOrder, TaskOrder.list);
    expect(TaskFilter.done.defaultOrder, TaskOrder.list);
    expect(TaskFilter.today.defaultOrder, TaskOrder.due);
    expect(TaskFilter.overdue.defaultOrder, TaskOrder.due);
  });

  group('sections', () {
    final groceries = list('groceries', [row('milk'), row('eggs', done: true)]);
    final finished = list('weekend', [row('hike', done: true)]);
    final empty = list('empty', const []);
    final text = Note(
      id: 'memo',
      workspaceId: 'w',
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    final notes = [groceries, text, finished, empty];

    test('show every list under All, done tasks folded', () {
      final sections = taskSections(notes, TaskFilter.all, now);

      expect(sections.map((s) => s.note.id), ['groceries', 'weekend', 'empty']);
      expect(sections.first.tasks.map(ids), [
        ['milk'],
      ]);
      expect(sections.first.finished.map(ids), [
        ['eggs'],
      ]);
      expect(sections.map((s) => s.open), [1, 0, 0]);
    });

    test('leave out lists with nothing to show under other filters', () {
      final sections = taskSections(notes, TaskFilter.done, now);

      expect(sections.map((s) => s.note.id), ['groceries', 'weekend']);
      expect(sections.first.tasks.map(ids), [
        ['eggs'],
      ]);
      expect(sections.first.finished, isEmpty);
    });

    test('fold the notes that are not lists into one line', () {
      expect(nonTaskNotes(notes).map((n) => n.id), ['memo']);
    });
  });

  test('due order runs across lists, soonest first, undated last', () {
    final a = list(
      'a',
      [row('a-undated'), row('a-late')],
      due: {'a-late': DateTime(2026, 12, 9)},
    );
    final b = list(
      'b',
      [row('b-soon'), row('b-undated')],
      due: {'b-soon': DateTime(2026, 12, 7)},
    );

    final order = tasksByDue([a, b], TaskFilter.all, now);

    expect(order.map((t) => t.rows.first.id), [
      'b-soon',
      'a-late',
      'a-undated',
      'b-undated',
    ]);
  });

  test('counts open and overdue tasks', () {
    final note = list(
      'n',
      [row('late'), row('later'), row('done', done: true)],
      due: {'late': DateTime(2026, 12, 1), 'later': DateTime(2027)},
    );

    expect(taskCounts([note], now), (open: 2, overdue: 1));
  });

  group('moving a task', () {
    var next = 0;
    String newId() => 'new${next++}';
    setUp(() => next = 0);

    test('takes its subtasks along, re-rooted, under fresh ids', () {
      final moved = moveTaskRows(
        [row('a'), row('b'), row('b1', depth: 1), row('c')],
        [row('x')],
        'b',
        newId: newId,
      )!;

      expect(moved.from.map((r) => r.id), ['a', 'c']);
      expect(moved.to.map((r) => (r.text, r.depth)), [
        ('x', 0),
        ('b', 0),
        ('b1', 1),
      ]);
      expect(moved.renamed, {'b': 'new0', 'b1': 'new1'});
      expect(moved.to.last.id, 'new1');
    });

    test('lifts a nested task to the top level', () {
      final moved = moveTaskRows(
        [row('a'), row('a1', depth: 1), row('a2', depth: 2)],
        const [],
        'a1',
        newId: newId,
      )!;

      expect(moved.from.map((r) => r.id), ['a']);
      expect(moved.to.map((r) => r.depth), [0, 1]);
    });

    test('is nothing when the row is not there', () {
      expect(moveTaskRows([row('a')], const [], 'ghost', newId: newId), isNull);
    });
  });
}
