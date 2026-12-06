import '../models/note.dart';
import 'checklist_tree.dart';

/// The rules behind the task-list layout, which reads a collection's checklist
/// notes as lists of tasks: each note a list, each top-level row a task, its
/// nested rows the task's subtasks.
///
/// ```text
///   Groceries            <- a checklist note: one section
///   [ ] Dinner Saturday  <- a task: a top-level row and the rows under it
///       [ ] Lemons
///       [x] Pasta
///   2 done               <- finished tasks, folded away
/// ```

/// Which tasks the view shows.
enum TaskFilter {
  /// Every open task.
  all,

  /// Open tasks due before the end of today, overdue ones included.
  today,

  /// Open tasks whose reminder has passed.
  overdue,

  /// Finished tasks.
  done;

  /// The order this filter opens in: lists keep their own order, dates sort.
  TaskOrder get defaultOrder => switch (this) {
    TaskFilter.all || TaskFilter.done => TaskOrder.list,
    TaskFilter.today || TaskFilter.overdue => TaskOrder.due,
  };
}

/// How tasks are arranged.
enum TaskOrder {
  /// In sections, one per list, each in its note's own row order.
  list,

  /// One list across every section, soonest reminder first, undated last.
  due,
}

/// One task: a top-level row of [note] and the rows nested under it.
typedef TaskBlock = ({
  Note note,
  List<ChecklistItem> rows,

  /// The soonest reminder among the task's unfinished rows.
  DateTime? due,
  bool finished,
});

/// One list in [TaskOrder.list]: a checklist note and the tasks it shows.
typedef TaskSection = ({
  Note note,
  List<TaskBlock> tasks,

  /// Tasks under the "N done" fold. Empty under [TaskFilter.done], which
  /// shows them as [tasks] instead.
  List<TaskBlock> finished,
  int open,
});

/// [note]'s tasks in its own order. Rows above the first top-level row, which
/// the server's depth rules never leave, would belong to no task.
List<TaskBlock> taskBlocks(Note note) {
  final items = note.items;
  final blocks = <TaskBlock>[];
  var index = 0;
  while (index < items.length) {
    final end = subtreeEnd(items, index);
    final rows = items.sublist(index, end);
    blocks.add((
      note: note,
      rows: rows,
      due: _soonestOpenReminder(note, rows),
      finished: rows.first.done,
    ));
    index = end;
  }
  return blocks;
}

DateTime? _soonestOpenReminder(Note note, List<ChecklistItem> rows) {
  DateTime? soonest;
  for (final row in rows) {
    final at = row.done ? null : note.reminderForItem(row.id)?.at;
    if (at == null) {
      continue;
    }
    if (soonest == null || at.isBefore(soonest)) {
      soonest = at;
    }
  }
  return soonest;
}

/// Whether [task] belongs in [filter] at [now].
bool taskMatches(TaskBlock task, TaskFilter filter, DateTime now) {
  final due = task.due;
  return switch (filter) {
    TaskFilter.all => !task.finished,
    TaskFilter.done => task.finished,
    TaskFilter.today =>
      !task.finished && due != null && due.isBefore(_endOfDay(now)),
    TaskFilter.overdue => !task.finished && due != null && due.isBefore(now),
  };
}

DateTime _endOfDay(DateTime now) => DateTime(now.year, now.month, now.day + 1);

/// The checklist notes among [notes], kept in the order given: the
/// collection's sort.
Iterable<Note> taskLists(Iterable<Note> notes) =>
    notes.where((note) => note.kind == NoteKind.checklist);

/// [notes] that are not lists, folded into one line under the sections.
List<Note> nonTaskNotes(Iterable<Note> notes) => [
  for (final note in notes)
    if (note.kind != NoteKind.checklist) note,
];

/// The sections [TaskOrder.list] draws. Under [TaskFilter.all] every list
/// shows, even one with nothing left, so it can still be added to; the other
/// filters leave out lists with nothing to show.
List<TaskSection> taskSections(
  Iterable<Note> notes,
  TaskFilter filter,
  DateTime now,
) {
  final sections = <TaskSection>[];
  for (final note in taskLists(notes)) {
    final blocks = taskBlocks(note);
    final shown = [
      for (final b in blocks)
        if (taskMatches(b, filter, now)) b,
    ];
    final folded = filter == TaskFilter.all
        ? [
            for (final b in blocks)
              if (b.finished) b,
          ]
        : const <TaskBlock>[];
    if (filter != TaskFilter.all && shown.isEmpty) {
      continue;
    }
    sections.add((
      note: note,
      tasks: shown,
      finished: folded,
      open: blocks.where((b) => !b.finished).length,
    ));
  }
  return sections;
}

/// The tasks [TaskOrder.due] draws: every matching task across the lists,
/// soonest first, undated ones after in list order.
List<TaskBlock> tasksByDue(
  Iterable<Note> notes,
  TaskFilter filter,
  DateTime now,
) {
  final tasks = [
    for (final note in taskLists(notes))
      for (final b in taskBlocks(note))
        if (taskMatches(b, filter, now)) b,
  ];
  // List.sort is not stable; the original index breaks ties.
  final indexed = tasks.indexed.toList()
    ..sort((a, b) {
      final byDue = _compareDue(a.$2.due, b.$2.due);
      return byDue != 0 ? byDue : a.$1.compareTo(b.$1);
    });
  return [for (final (_, task) in indexed) task];
}

int _compareDue(DateTime? a, DateTime? b) {
  if (a == null && b == null) {
    return 0;
  }
  if (a == null) {
    return 1;
  }
  if (b == null) {
    return -1;
  }
  return a.compareTo(b);
}

/// Open and overdue task counts across [notes], for the view's header.
({int open, int overdue}) taskCounts(Iterable<Note> notes, DateTime now) {
  var open = 0;
  var overdue = 0;
  for (final note in taskLists(notes)) {
    for (final b in taskBlocks(note)) {
      if (b.finished) {
        continue;
      }
      open++;
      if (taskMatches(b, TaskFilter.overdue, now)) {
        overdue++;
      }
    }
  }
  return (open: open, overdue: overdue);
}

/// The task rooted at [itemId] lifted out of [from] and appended to [to],
/// re-rooted at the top level. The moved rows take fresh ids from [newId], so
/// they never collide with a row already in [to] (a duplicated list shares its
/// original's); [renamed] maps each old id to its new one. Null when [itemId]
/// is not in [from].
({
  List<ChecklistItem> from,
  List<ChecklistItem> to,
  Map<String, String> renamed,
})?
moveTaskRows(
  List<ChecklistItem> from,
  List<ChecklistItem> to,
  String itemId, {
  required String Function() newId,
}) {
  final index = from.indexWhere((item) => item.id == itemId);
  if (index < 0) {
    return null;
  }

  final end = subtreeEnd(from, index);
  final lift = from[index].depth;
  final renamed = <String, String>{};
  final moved = <ChecklistItem>[];
  for (final row in from.sublist(index, end)) {
    final id = newId();
    renamed[row.id] = id;
    moved.add(
      ChecklistItem(
        id: id,
        text: row.text,
        done: row.done,
        depth: row.depth - lift,
      ),
    );
  }
  return (
    from: [...from.sublist(0, index), ...from.sublist(end)],
    to: [...to, ...moved],
    renamed: renamed,
  );
}
