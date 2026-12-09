import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state/notes_store.dart';
import '../../state/settings_store.dart';
import '../../theme.dart';
import '../form_dialog.dart';
import '../../l10n/l10n.dart';

/// Picks the column one or more notes belong in.
///
/// The guaranteed way to move a card, available on every platform, and the
/// keyboard and screen-reader path that dragging can never be. It also backs
/// the selection bar's bulk move.
class MoveToStageSheet extends StatelessWidget {
  /// The notes to file. One id for a single card's menu, many for a
  /// selection.
  final List<String> noteIds;

  const MoveToStageSheet({super.key, required this.noteIds});

  static Future<void> show(BuildContext context, String noteId) =>
      showForNotes(context, [noteId]);

  /// [anchor] is the control that opened it ([showAdaptiveSelectionSurface]).
  static Future<void> showForNotes(
    BuildContext context,
    Iterable<String> noteIds, {
    Rect? anchor,
  }) {
    final ids = noteIds.toList(growable: false);
    if (ids.isEmpty) return Future.value();
    final store = context.read<NotesStore>();
    return showAdaptiveSelectionSurface<void>(
      context,
      anchor: anchor,
      builder: (_) => ChangeNotifierProvider.value(
        value: store,
        child: MoveToStageSheet(noteIds: ids),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<NotesStore>();
    // A shared "current" only means anything when every note agrees, which is
    // the single-note case and the already-aligned selection.
    final stageIds = {
      for (final id in noteIds)
        if (store.noteById(id) case final note?) note.stageId,
    };
    final current = stageIds.length == 1 ? stageIds.single : null;
    final title = noteIds.length == 1
        ? L10n.current.moveToColumn
        : L10n.current.moveNotesToColumn(noteIds.length);
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ModalHeader(title: title),
            const SizedBox(height: kSpaceSm),
            _StageOption(
              label: L10n.current.unassigned,
              color: null,
              selected: stageIds.length == 1 && current == null,
              onTap: () => _move(context, store, null),
            ),
            for (final stage in store.stagesForNote(
              store.noteById(noteIds.first),
            ))
              if (noteIds.every(
                (id) => store
                    .stagesForNote(store.noteById(id))
                    .any((s) => s.id == stage.id),
              ))
                _StageOption(
                  label: stage.name,
                  color: PaletteEntry.hexToColor(stage.color),
                  selected: current == stage.id,
                  onTap: () => _move(context, store, stage.id),
                ),
            const SizedBox(height: kSpaceSm),
          ],
        ),
      ),
    );
  }

  void _move(BuildContext context, NotesStore store, String? stageId) {
    Navigator.of(context).pop();
    final moved = [
      for (final id in noteIds)
        if (store.noteById(id) case final note? when note.stageId != stageId)
          id,
    ];
    if (moved.isEmpty) return;
    for (final id in moved) {
      store.setNoteStage(id, stageId);
    }
  }
}

class _StageOption extends StatelessWidget {
  final String label;
  final Color? color;
  final bool selected;
  final VoidCallback onTap;

  const _StageOption({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          color: color ?? scheme.onSurfaceVariant,
          shape: BoxShape.circle,
        ),
      ),
      title: Text(label, overflow: TextOverflow.ellipsis),
      trailing: selected ? const Icon(Icons.check) : null,
      selected: selected,
      onTap: onTap,
    );
  }
}
