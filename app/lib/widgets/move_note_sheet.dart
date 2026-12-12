import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/l10n.dart';
import '../models/collection.dart';
import '../models/note.dart';
import '../state/notes_store.dart';
import '../state/settings_store.dart';
import '../theme.dart';
import '../util/label_style.dart';
import '../util/motion.dart';
import 'form_dialog.dart';
import 'note_actions.dart';

/// Where a note can be filed from its editor.
enum NoteMoveTarget { stage, collection, workspace }

extension NoteMoveTargetLabel on NoteMoveTarget {
  /// The tab name, and the end of "Move to …" when it is the only one.
  String get label => switch (this) {
    NoteMoveTarget.stage => L10n.current.column,
    NoteMoveTarget.collection => L10n.current.collection,
    NoteMoveTarget.workspace => L10n.current.workspace,
  };
}

/// Where [note] is filed now, for the move row of its menu: the parts that
/// [targets] can change, as "Work · General · Review".
String? notePlaceHint(
  NotesStore store,
  Note note,
  List<NoteMoveTarget> targets,
) {
  final workspace = store.workspaceById(note.workspaceId);
  final parts = <String>[
    if (targets.contains(NoteMoveTarget.workspace) && workspace != null)
      workspace.name,
    if (targets.contains(NoteMoveTarget.collection))
      for (final c in workspace?.collections ?? const <NoteCollection>[])
        if (c.id == note.collectionId) c.name,
    if (targets.contains(NoteMoveTarget.stage))
      for (final stage in store.stagesForNote(note))
        if (stage.id == note.stageId) stage.name,
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

/// One picker for every place a note can go: column, collection, workspace.
///
/// The editor's menu used to list one row per kind of destination. Here the
/// kinds are tabs over the destinations themselves, so a move is still two
/// taps from the menu, and a note with a single kind of destination shows that
/// list with no tabs at all.
///
/// It also files a whole selection at once: a destination is ticked only
/// when every note is already there, and a note that cannot go somewhere (a
/// workspace move by someone who does not own it) stays where it is.
class MoveNoteSheet extends StatefulWidget {
  final List<String> noteIds;
  final List<NoteMoveTarget> targets;
  final NoteMoveTarget initial;

  const MoveNoteSheet({
    super.key,
    required this.noteIds,
    required this.targets,
    required this.initial,
  });

  static Future<void> show(
    BuildContext context,
    String noteId, {
    required List<NoteMoveTarget> targets,
    NoteMoveTarget? initial,
  }) => showForNotes(context, [noteId], targets: targets, initial: initial);

  /// [anchor] is the control that opened it ([showAdaptiveSelectionSurface]).
  static Future<void> showForNotes(
    BuildContext context,
    Iterable<String> noteIds, {
    required List<NoteMoveTarget> targets,
    NoteMoveTarget? initial,
    Rect? anchor,
  }) {
    final ids = noteIds.toList(growable: false);
    if (targets.isEmpty || ids.isEmpty) {
      return Future.value();
    }
    final store = context.read<NotesStore>();
    return showAdaptiveSelectionSurface<void>(
      context,
      isScrollControlled: true,
      anchor: anchor,
      builder: (_) => ChangeNotifierProvider.value(
        value: store,
        child: MoveNoteSheet(
          noteIds: ids,
          targets: targets,
          initial: initial ?? targets.first,
        ),
      ),
    );
  }

  @override
  State<MoveNoteSheet> createState() => _MoveNoteSheetState();
}

class _MoveNoteSheetState extends State<MoveNoteSheet> {
  late NoteMoveTarget _target = widget.initial;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<NotesStore>();
    final notes = [
      for (final id in widget.noteIds)
        if (store.noteById(id) case final Note note) note,
    ];
    if (notes.isEmpty) {
      return const SizedBox.shrink();
    }

    final tabbed = widget.targets.length > 1;
    final duration = Motion.reduced(context) ? Duration.zero : Motion.base;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ModalHeader(
              title: tabbed
                  ? L10n.current.moveTo
                  : L10n.current.moveToTarget(_target.name),
            ),
            if (tabbed)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  kModalInset,
                  kSpaceSm,
                  kModalInset,
                  0,
                ),
                child: Wrap(
                  spacing: kSpaceSm,
                  children: [
                    for (final target in widget.targets)
                      ChoiceChip(
                        key: ValueKey('move-tab-${target.name}'),
                        label: Text(target.label),
                        selected: target == _target,
                        onSelected: (_) => setState(() => _target = target),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: kSpaceSm),
            // The list grows or shrinks to the tab's length rather than
            // jumping, and the destinations cross-fade.
            Flexible(
              child: AnimatedSize(
                duration: duration,
                curve: Motion.emphasized,
                alignment: Alignment.topCenter,
                child: AnimatedSwitcher(
                  duration: duration,
                  switchInCurve: Motion.standard,
                  switchOutCurve: Motion.standard,
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topCenter,
                    children: [...previous, ?current],
                  ),
                  child: SingleChildScrollView(
                    key: ValueKey(_target),
                    padding: const EdgeInsets.only(bottom: kSpaceSm),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: _destinations(context, store, notes),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _destinations(
    BuildContext context,
    NotesStore store,
    List<Note> notes,
  ) {
    final note = notes.first;
    bool all(bool Function(Note) test) => notes.every(test);
    void each(void Function(Note) move) => _done(() => notes.forEach(move));
    return switch (_target) {
      NoteMoveTarget.stage => [
        _Destination(
          leading: _dot(context, null),
          label: L10n.current.unassigned,
          selected: all((n) => n.stageId == null),
          onTap: () => each((n) => store.setNoteStage(n.id, null)),
        ),
        for (final stage in store.stagesForNote(note))
          _Destination(
            leading: _dot(context, PaletteEntry.hexToColor(stage.color)),
            label: stage.name,
            selected: all((n) => n.stageId == stage.id),
            onTap: () => each((n) => store.setNoteStage(n.id, stage.id)),
          ),
      ],
      NoteMoveTarget.collection => [
        for (final collection
            in store.workspaceById(note.workspaceId)?.collections ?? const [])
          _Destination(
            leading: Icon(
              collection.icon == null
                  ? Icons.folder_outlined
                  : labelIconFor(collection.icon),
              color: PaletteEntry.hexToColor(collection.color),
            ),
            label: collection.name,
            selected: all((n) => n.collectionId == collection.id),
            // A collection belongs to one workspace; notes filed elsewhere stay.
            onTap: () => each((n) {
              if (n.workspaceId == note.workspaceId) {
                store.moveToCollection(n.id, collection.id);
              }
            }),
          ),
      ],
      NoteMoveTarget.workspace => [
        for (final workspace in store.workspaces)
          _Destination(
            leading: const Icon(Icons.workspaces_outlined),
            label: workspace.name,
            subtitle: workspace.isShared
                ? L10n.current.peopleCount(workspace.members.length + 1)
                : null,
            selected: all((n) => n.workspaceId == workspace.id),
            onTap: () => _done(
              () => moveNotesToWorkspace(store, [
                for (final n in notes) n.id,
              ], workspace.id),
            ),
          ),
      ],
    };
  }

  /// Closes the sheet, then moves: the move can take the note out of the
  /// view behind the sheet, and that should not happen under it.
  void _done(VoidCallback move) {
    Navigator.of(context).pop();
    move();
  }

  Widget _dot(BuildContext context, Color? color) => Container(
    width: 16,
    height: 16,
    decoration: BoxDecoration(
      color: color ?? Theme.of(context).colorScheme.onSurfaceVariant,
      shape: BoxShape.circle,
    ),
  );
}

/// One place to move to. Picking where the note already is closes the sheet
/// and changes nothing.
class _Destination extends StatelessWidget {
  final Widget leading;
  final String label;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _Destination({
    required this.leading,
    required this.label,
    this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      // On the sheet's inset, where its title and tabs start.
      contentPadding: const EdgeInsets.symmetric(horizontal: kModalInset),
      leading: leading,
      title: Text(label, overflow: TextOverflow.ellipsis),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: selected ? const Icon(Icons.check) : null,
      selected: selected,
      onTap: selected ? () => Navigator.of(context).pop() : onTap,
    );
  }
}
