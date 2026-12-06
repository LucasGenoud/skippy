import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/l10n.dart';
import '../../models/note.dart';
import '../../screens/editor_screen.dart';
import '../../state/notes_store.dart';
import '../../state/settings_store.dart';
import '../../state/task_list.dart';
import '../../theme.dart';
import '../../util/motion.dart';
import '../../util/note_routes.dart';
import '../../util/platform.dart';
import '../../util/widget_payload.dart' show widgetDisplayTitle;
import '../animated_presence.dart';
import '../animated_reveal.dart';
import '../checklist/pop_checkbox.dart';
import '../note_zoom.dart';
import '../reminder_chip.dart';
import '../reminders/reminder_editing.dart';

/// How far each level of subtask steps in, matching the editor's indent.
const double _indentStep = 24;

/// What a dragged task carries: the list it leaves and its top row.
typedef TaskDrag = ({String noteId, String itemId});

/// Whether a task row names the list it belongs to.
enum TaskListTag {
  /// Inside its list's section, which already names it.
  hidden,

  /// In the due-date order, where tasks from every list mix.
  shown,
}

/// The rounded surface a group of task rows sits on, like Reminders' groups.
/// [highlighted] outlines it in the accent while a task hovers over it.
class TaskGroup extends StatelessWidget {
  final Widget child;
  final bool highlighted;

  const TaskGroup({super.key, required this.child, this.highlighted = false});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: Motion.fast,
      curve: Motion.standard,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: kBorderRadius,
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: kBorderRadius,
        border: Border.all(
          color: highlighted ? scheme.primary : hairlineColor(scheme),
          width: highlighted ? 2 : 1,
        ),
      ),
      child: ClipRRect(borderRadius: kBorderRadius, child: child),
    );
  }
}

/// One list: its title, its open tasks, and its finished ones folded under
/// "N done". A task dropped on it moves here.
class TaskSectionCard extends StatefulWidget {
  final TaskSection section;
  final TaskFilter filter;

  const TaskSectionCard({
    super.key,
    required this.section,
    required this.filter,
  });

  @override
  State<TaskSectionCard> createState() => _TaskSectionCardState();
}

class _TaskSectionCardState extends State<TaskSectionCard> {
  /// A list with nothing left opens folded; one the user opened stays open.
  late bool _collapsed =
      widget.filter == TaskFilter.all && widget.section.open == 0;
  bool _showDone = false;

  @override
  Widget build(BuildContext context) {
    final section = widget.section;
    final store = context.read<NotesStore>();
    return DragTarget<TaskDrag>(
      onWillAcceptWithDetails: (details) =>
          details.data.noteId != section.note.id,
      onAcceptWithDetails: (details) => store.moveTask(
        details.data.noteId,
        section.note.id,
        details.data.itemId,
      ),
      builder: (context, candidates, _) => TaskGroup(
        highlighted: candidates.isNotEmpty,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(context),
            AnimatedReveal(child: _collapsed ? null : _body(context)),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final section = widget.section;
    final count = section.open == 0 && widget.filter == TaskFilter.all
        ? context.l10n.taskListAllDone
        : context.l10n.tasksOpen(section.open);
    return Padding(
      padding: const EdgeInsets.fromLTRB(kSpaceXs, kSpaceXs, kSpaceSm, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: _collapsed
                ? context.l10n.tasksShowNotes
                : context.l10n.tasksHideNotes,
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => _collapsed = !_collapsed),
            icon: AnimatedRotation(
              turns: _collapsed ? -0.25 : 0,
              duration: Motion.fast,
              curve: Motion.standard,
              child: Icon(
                Icons.expand_more,
                size: kCompactIconSize,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: _OpensNote(
              note: section.note,
              builder: (open) => InkWell(
                onTap: open,
                borderRadius: kSmallBorderRadius,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: kSpaceXs,
                    vertical: kSpaceSm,
                  ),
                  child: Text(
                    widgetDisplayTitle(section.note),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: _collapsed && section.open == 0
                          ? scheme.onSurfaceVariant
                          : scheme.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: kSpaceSm),
          Text(
            count,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context) {
    final section = widget.section;
    final finished = section.finished;
    return Padding(
      padding: const EdgeInsets.only(bottom: kSpaceXs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TaskRows(tasks: section.tasks),
          if (finished.isNotEmpty) ...[
            _DoneFold(
              count: finished.length,
              open: _showDone,
              onToggle: () => setState(() => _showDone = !_showDone),
            ),
            AnimatedReveal(child: _showDone ? TaskRows(tasks: finished) : null),
          ],
        ],
      ),
    );
  }
}

/// The "N done" line that folds a list's finished tasks away.
class _DoneFold extends StatelessWidget {
  final int count;
  final bool open;
  final VoidCallback onToggle;

  const _DoneFold({
    required this.count,
    required this.open,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kSpaceXs),
      child: InkWell(
        onTap: onToggle,
        borderRadius: kSmallBorderRadius,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(
            end: kSpaceSm,
            top: kSpaceSm,
            bottom: kSpaceSm,
          ),
          // The chevron sits in the checkbox column and the count starts
          // where task text does.
          child: Row(
            children: [
              SizedBox(
                width: PopCheckbox.sizeOf(context),
                child: AnimatedRotation(
                  turns: open ? 0 : -0.25,
                  duration: Motion.fast,
                  curve: Motion.standard,
                  child: Icon(
                    Icons.expand_more,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: kSpaceXs),
              Text(
                context.l10n.tasksDoneCount(count),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tasks as rows, each followed by its subtasks. Rows that leave, checked off
/// or moved, shrink out rather than popping.
class TaskRows extends StatelessWidget {
  final List<TaskBlock> tasks;
  final TaskListTag tag;

  const TaskRows({
    super.key,
    required this.tasks,
    this.tag = TaskListTag.hidden,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedPresence(
      layout: (children) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
      children: [
        for (final task in tasks)
          _DraggableTask(
            key: ValueKey('${task.note.id}/${task.rows.first.id}'),
            task: task,
            tag: tag,
          ),
      ],
    );
  }
}

/// A task and its subtasks, picked up together to move to another list: with
/// a long press on touch, a plain drag with a mouse.
class _DraggableTask extends StatelessWidget {
  final TaskBlock task;
  final TaskListTag tag;

  const _DraggableTask({super.key, required this.task, required this.tag});

  @override
  Widget build(BuildContext context) {
    final rows = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in task.rows)
          TaskTile(
            key: ValueKey(row.id),
            note: task.note,
            item: row,
            listTag: tag == TaskListTag.shown && row == task.rows.first
                ? widgetDisplayTitle(task.note)
                : null,
          ),
      ],
    );
    final data = (noteId: task.note.id, itemId: task.rows.first.id);
    final feedback = _DragFeedback(text: task.rows.first.text);
    final dimmed = Opacity(opacity: 0.4, child: rows);
    if (isTouchPrimaryPlatform) {
      return LongPressDraggable<TaskDrag>(
        data: data,
        feedback: feedback,
        childWhenDragging: dimmed,
        child: rows,
      );
    }
    return Draggable<TaskDrag>(
      data: data,
      feedback: feedback,
      childWhenDragging: dimmed,
      child: rows,
    );
  }
}

/// What follows the pointer while a task is dragged: its title on a surface.
class _DragFeedback extends StatelessWidget {
  final String text;

  const _DragFeedback({required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      elevation: 4,
      borderRadius: kBorderRadius,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: kSpaceMd,
            vertical: kSpaceSm,
          ),
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium,
          ),
        ),
      ),
    );
  }
}

/// One row: its box, its text, and when it is due. The box ticks it off in
/// place; the text opens the list; the date picks a new one.
class TaskTile extends StatefulWidget {
  final Note note;
  final ChecklistItem item;

  /// The list's name, when the row sits among other lists' tasks.
  final String? listTag;

  const TaskTile({
    super.key,
    required this.note,
    required this.item,
    this.listTag,
  });

  @override
  State<TaskTile> createState() => _TaskTileState();
}

class _TaskTileState extends State<TaskTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final note = widget.note;
    final item = widget.item;
    final reminder = item.done ? null : note.reminderForItem(item.id);
    final listTag = widget.listTag;
    void editReminder() =>
        editItemReminder(context, noteId: note.id, itemId: item.id);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: kSpaceXs + item.depth * _indentStep,
          end: kSpaceSm,
        ),
        child: Row(
          children: [
            PopCheckbox(
              value: item.done,
              sideColor: scheme.onSurfaceVariant,
              onChanged: (done) => context
                  .read<NotesStore>()
                  .setChecklistItemDone(note.id, item.id, done ?? false),
            ),
            Expanded(
              child: _OpensNote(
                note: note,
                builder: (open) => InkWell(
                  onTap: open,
                  borderRadius: kSmallBorderRadius,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: kSpaceXs,
                      vertical: kSpaceSm,
                    ),
                    child: AnimatedDefaultTextStyle(
                      duration: Motion.fast,
                      curve: Motion.standard,
                      style: theme.textTheme.bodyMedium!.copyWith(
                        color: item.done
                            ? scheme.onSurfaceVariant
                            : scheme.onSurface,
                        decoration: item.done
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                      child: Text(item.text),
                    ),
                  ),
                ),
              ),
            ),
            if (listTag != null) ...[
              const SizedBox(width: kSpaceSm),
              _ListTag(name: listTag),
            ],
            if (reminder != null) ...[
              const SizedBox(width: kSpaceSm),
              ReminderChip(
                at: reminder.at,
                repeat: reminder.repeat,
                tone: ReminderChipTone.deadline,
                onTap: editReminder,
              ),
            ] else if (!item.done && !isTouchPrimaryPlatform)
              AnimatedOpacity(
                opacity: _hovered ? 1 : 0,
                duration: Motion.fast,
                curve: Motion.standard,
                child: IconButton(
                  tooltip: context.l10n.addReminder,
                  visualDensity: VisualDensity.compact,
                  onPressed: editReminder,
                  icon: Icon(
                    Icons.notification_add_outlined,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The list a task belongs to, named beside it where lists mix.
class _ListTag extends StatelessWidget {
  final String name;

  const _ListTag({required this.name});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 140),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.checklist, size: 14, color: scheme.onSurfaceVariant),
          const SizedBox(width: kSpaceXs),
          Flexible(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A note in the collection that is not a list, opened with a tap.
class OtherNoteRow extends StatelessWidget {
  final Note note;

  const OtherNoteRow({super.key, required this.note});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _OpensNote(
      note: note,
      builder: (open) => InkWell(
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: kSpaceMd,
            vertical: kSpaceMd,
          ),
          child: Text(
            widgetDisplayTitle(note),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium,
          ),
        ),
      ),
    );
  }
}

/// Opens [note] in the editor: grown from the tapped spot on a phone, as a
/// dialog on a wide window.
class _OpensNote extends StatelessWidget {
  final Note note;
  final Widget Function(VoidCallback open) builder;

  const _OpensNote({required this.note, required this.builder});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;
    final fill = context.select<SettingsStore, Color?>(
      (s) => s.resolveColor(note.color, brightness),
    );
    return NoteZoom(
      routeSettings: RouteSettings(name: noteRouteName(note.id)),
      closedColor: scheme.surface,
      openColor: fill ?? scheme.surface,
      closedShape: const RoundedRectangleBorder(),
      openBuilder: (context) => EditorScreen(noteId: note.id),
      closedBuilder: (context, open) => builder(
        () => openNoteEditor(context, noteId: note.id, openFullscreen: open),
      ),
    );
  }
}
