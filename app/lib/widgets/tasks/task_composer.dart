import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/l10n.dart';
import '../../models/note.dart';
import '../../state/notes_store.dart';
import '../../state/settings_store.dart';
import '../../theme.dart';
import '../../util/motion.dart';
import '../../util/widget_payload.dart' show widgetDisplayTitle;
import '../reminder_chip.dart';
import '../reminder_picker.dart';

/// The menu entry that starts a new list rather than picking one.
const String _newListValue = '\u0000new-list';

/// Adds a task to one of [lists], optionally with a reminder. With no list to
/// add to, or after "New list", the field names a new list instead.
///
/// ```text
///   [+  Add a task ................  [Groceries v]  [alarm]]
/// ```
class TaskComposer extends StatefulWidget {
  /// The collection's checklist notes, in its order.
  final List<Note> lists;

  const TaskComposer({super.key, required this.lists});

  @override
  State<TaskComposer> createState() => _TaskComposerState();
}

class _TaskComposerState extends State<TaskComposer> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  String? _targetId;
  bool _naming = false;
  DateTime? _at;
  ReminderRepeat? _repeat;

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// The list a task goes to: the one picked, while it still exists, else
  /// the first with something left to do, else the first.
  Note? get _target {
    for (final list in widget.lists) {
      if (list.id == _targetId) {
        return list;
      }
    }
    for (final list in widget.lists) {
      if (list.items.any((item) => !item.done)) {
        return list;
      }
    }
    return widget.lists.firstOrNull;
  }

  bool get _namesList => _naming || widget.lists.isEmpty;

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      return;
    }

    final store = context.read<NotesStore>();
    if (_namesList) {
      final list = store.createDraft(kind: NoteKind.checklist);
      store.updateNoteContent(list.id, title: text);
      setState(() {
        _targetId = list.id;
        _naming = false;
      });
    } else {
      final target = _target;
      if (target == null) {
        return;
      }
      store.addTask(target.id, text, at: _at, repeat: _repeat);
      setState(() {
        _at = null;
        _repeat = null;
      });
    }
    _controller.clear();
    _focus.requestFocus();
  }

  Future<void> _pickReminder() async {
    final selection = await ReminderPicker.show(
      context,
      current: _at,
      currentRepeat: _repeat,
      use24hTime: context.read<SettingsStore>().use24hTime,
    );
    if (!mounted || selection == null) {
      return;
    }
    setState(() {
      _at = selection.at;
      _repeat = selection.at == null ? null : selection.repeat;
    });
  }

  void _pickList(String value) {
    setState(() {
      _naming = value == _newListValue;
      if (!_naming) {
        _targetId = value;
      }
    });
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final at = _at;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: kBorderRadius,
        border: Border.all(color: hairlineColor(scheme)),
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(
        kSpaceMd,
        kSpaceXs,
        kSpaceXs,
        kSpaceXs,
      ),
      child: Row(
        children: [
          AnimatedSwitcher(
            duration: Motion.fast,
            child: Icon(
              _namesList ? Icons.library_add_outlined : Icons.add,
              key: ValueKey(_namesList),
              size: kCompactIconSize,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: kSpaceSm),
          Expanded(
            child: TextField(
              key: const ValueKey('task-composer-field'),
              controller: _controller,
              focusNode: _focus,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              style: theme.textTheme.bodyLarge,
              decoration: InputDecoration(
                hintText: _namesList
                    ? context.l10n.nameNewList
                    : context.l10n.addATask,
                border: InputBorder.none,
                isCollapsed: true,
                contentPadding: const EdgeInsets.symmetric(vertical: kSpaceSm),
              ),
            ),
          ),
          if (widget.lists.isNotEmpty) _listMenu(context),
          if (!_namesList)
            at == null
                ? IconButton(
                    tooltip: context.l10n.addReminder,
                    onPressed: _pickReminder,
                    icon: Icon(
                      Icons.notification_add_outlined,
                      color: scheme.onSurfaceVariant,
                    ),
                  )
                : Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: kSpaceXs,
                      end: kSpaceXs,
                    ),
                    child: ReminderChip(
                      at: at,
                      repeat: _repeat,
                      tone: ReminderChipTone.deadline,
                      onTap: _pickReminder,
                    ),
                  ),
        ],
      ),
    );
  }

  /// The list the task goes to, and the others to pick from.
  Widget _listMenu(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final target = _target;
    final label = _namesList
        ? context.l10n.newList
        : (target == null ? '' : widgetDisplayTitle(target));
    return PopupMenuButton<String>(
      tooltip: context.l10n.addToList,
      popUpAnimationStyle: Motion.menuFor(context),
      onSelected: _pickList,
      itemBuilder: (context) => [
        for (final list in widget.lists)
          CheckedPopupMenuItem<String>(
            value: list.id,
            checked: !_namesList && list.id == target?.id,
            child: Text(
              widgetDisplayTitle(list),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: _newListValue,
          child: Row(
            children: [
              Icon(Icons.library_add_outlined, size: kCompactIconSize),
              const SizedBox(width: kSpaceMd),
              Text(context.l10n.newList),
            ],
          ),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: kSpaceSm,
          vertical: kSpaceSm,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 160),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.checklist, size: 16, color: scheme.onSurfaceVariant),
              const SizedBox(width: kSpaceXs),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              Icon(
                Icons.arrow_drop_down,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
