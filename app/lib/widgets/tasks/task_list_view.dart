import 'dart:async';

import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../models/note.dart';
import '../../state/task_list.dart';
import '../../theme.dart';
import '../../util/motion.dart';
import '../animated_reveal.dart';
import '../page_header.dart';
import 'task_composer.dart';
import 'task_rows.dart';

/// Entries read best as one column; wider and a task's text runs too long.
const double _maxWidth = 640;

/// Room under the last list for the phone's floating new-note buttons.
const double _fabClearance = 96;

/// The task-list layout: a collection's checklist notes as lists of tasks.
///
/// ```text
///   9 open · 2 overdue                       [order]
///   (All) (Today) (Overdue) (Done)
///   [+ Add a task ........... Groceries v  alarm]
///   +- Groceries ------------------- 3 open -+
///   | [ ] Coffee beans        Today 18:00    |
///   | [ ] Dinner Saturday                    |
///   |     [ ] Lemons                         |
///   | > 2 done                               |
///   +----------------------------------------+
///   2 other notes aren't lists  Show
/// ```
///
/// In list order each list is a section; by due date the sections give way to
/// one list across all of them, each task naming its list.
class TaskListView extends StatefulWidget {
  /// The collection's notes, already in its sort and narrowed by search.
  final List<Note> notes;

  /// Whether the view shows its composer: not while searching.
  final bool composes;

  const TaskListView({super.key, required this.notes, this.composes = true});

  @override
  State<TaskListView> createState() => _TaskListViewState();
}

class _TaskListViewState extends State<TaskListView> {
  TaskFilter _filter = TaskFilter.all;
  TaskOrder _order = TaskFilter.all.defaultOrder;
  bool _showOthers = false;

  /// Moves "overdue" along while the view sits open.
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _setFilter(TaskFilter filter) {
    setState(() {
      _filter = filter;
      _order = filter.defaultOrder;
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final lists = taskLists(widget.notes).toList();
    final others = nonTaskNotes(widget.notes);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        kSpaceLg,
        kSpaceLg,
        kSpaceLg,
        _fabClearance,
      ),
      children: [
        for (final child in [
          _header(context, now),
          const SizedBox(height: kSpaceSm),
          _filters(context),
          if (widget.composes) ...[
            const SizedBox(height: kSpaceLg),
            TaskComposer(lists: lists),
          ],
          const SizedBox(height: kSpaceLg),
          AnimatedSwitcher(
            duration: Motion.base,
            switchInCurve: Motion.standard,
            switchOutCurve: Motion.standard,
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.topCenter,
              children: [...previous, ?current],
            ),
            child: KeyedSubtree(
              key: ValueKey((_filter, _order)),
              child: _tasks(context, now),
            ),
          ),
          if (others.isNotEmpty) _others(context, others),
        ])
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxWidth),
              child: SizedBox(width: double.infinity, child: child),
            ),
          ),
      ],
    );
  }

  Widget _header(BuildContext context, DateTime now) {
    final counts = taskCounts(widget.notes, now);
    final parts = [context.l10n.tasksOpen(counts.open)];
    if (counts.overdue > 0) {
      parts.add(context.l10n.tasksOverdue(counts.overdue));
    }
    final byDue = _order == TaskOrder.due;
    return PageHeader(
      title: null,
      subtitle: parts.join(' · '),
      trailing: IconButton(
        key: const ValueKey('task-order'),
        tooltip: byDue ? context.l10n.taskOrderList : context.l10n.taskOrderDue,
        isSelected: byDue,
        onPressed: () =>
            setState(() => _order = byDue ? TaskOrder.list : TaskOrder.due),
        icon: const Icon(Icons.event_outlined),
        selectedIcon: const Icon(Icons.event),
      ),
    );
  }

  Widget _filters(BuildContext context) {
    String label(TaskFilter filter) => switch (filter) {
      TaskFilter.all => context.l10n.taskFilterAll,
      TaskFilter.today => context.l10n.taskFilterToday,
      TaskFilter.overdue => context.l10n.taskFilterOverdue,
      TaskFilter.done => context.l10n.taskFilterDone,
    };
    return Wrap(
      spacing: kSpaceSm,
      runSpacing: kSpaceSm,
      children: [
        for (final filter in TaskFilter.values)
          ChoiceChip(
            key: ValueKey('task-filter-${filter.name}'),
            label: Text(label(filter)),
            selected: filter == _filter,
            onSelected: (_) => _setFilter(filter),
          ),
      ],
    );
  }

  Widget _tasks(BuildContext context, DateTime now) {
    if (_order == TaskOrder.due) {
      final tasks = tasksByDue(widget.notes, _filter, now);
      if (tasks.isEmpty) {
        return _Empty(message: _emptyMessage(context));
      }
      return TaskGroup(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: kSpaceXs),
          child: TaskRows(tasks: tasks, tag: TaskListTag.shown),
        ),
      );
    }

    final sections = taskSections(widget.notes, _filter, now);
    if (sections.isEmpty) {
      return _Empty(message: _emptyMessage(context));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final section in sections)
          Padding(
            key: ValueKey(section.note.id),
            padding: const EdgeInsets.only(bottom: kSpaceMd),
            child: TaskSectionCard(section: section, filter: _filter),
          ),
      ],
    );
  }

  String _emptyMessage(BuildContext context) {
    if (taskLists(widget.notes).isEmpty) {
      return context.l10n.tasksNoLists;
    }
    return switch (_filter) {
      TaskFilter.all => context.l10n.tasksNoLists,
      TaskFilter.today => context.l10n.tasksNoneToday,
      TaskFilter.overdue => context.l10n.tasksNoneOverdue,
      TaskFilter.done => context.l10n.tasksNoneDone,
    };
  }

  /// The collection's other notes, folded into one line that lists them.
  Widget _others(BuildContext context, List<Note> others) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.only(top: kSpaceSm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const SizedBox(width: kSpaceSm),
              Icon(
                Icons.description_outlined,
                size: 16,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: kSpaceInline),
              Flexible(
                child: Text(
                  context.l10n.tasksOtherNotes(others.length),
                  style: muted,
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _showOthers = !_showOthers),
                child: Text(
                  _showOthers
                      ? context.l10n.tasksHideNotes
                      : context.l10n.tasksShowNotes,
                ),
              ),
            ],
          ),
          AnimatedReveal(
            child: _showOthers
                ? TaskGroup(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final note in others) OtherNoteRow(note: note),
                      ],
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

/// A short line where the tasks would be.
class _Empty extends StatelessWidget {
  final String message;

  const _Empty({required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
