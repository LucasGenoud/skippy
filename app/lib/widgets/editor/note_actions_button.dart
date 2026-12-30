import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../models/note.dart';
import '../../theme.dart';
import '../app_icon_button.dart';
import '../form_dialog.dart';
import '../menu_label.dart';
import '../move_note_sheet.dart';
import '../note_actions.dart' show askRewriteInstruction;

/// Everything you do *to* a note, as opposed to what you put *into* it.
///
/// The editor has two action surfaces and they are split by intent rather than
/// by depth: the bottom bar composes (colour, labels, reminder, image, file)
/// and this app-bar menu manages (share, file, convert, delete). An earlier
/// design nested the rarer half of one combined menu behind "More note
/// options", which asked the reader to guess whether a thing like "Move to
/// column" counted as advanced, and turned a two-tap job into a hunt.
///
/// So the sheet stays one level, ordered by how often each thing is reached
/// for, and the web client's note menu has the same shape:
///
///   [Copy] [Find] [Share] [Archive] [Delete]   one tap, same place every time
///   Labels            Work, Ideas  >           organize: each row shows where
///   Assign            Bob          >           the note is now
///   Move to...        General      >
///   Version history · Duplicate · Home Screen
///   Type    [Text | Checklist | Markdown]      the current one is on
///   Card width   (wide windows)
///   Rewrite (chips)
///
/// The organize rows open their picker over the sheet, which waits underneath:
/// leaving a picker comes back to it.
///
/// The three kinds of move are tabs of one picker ([MoveNoteSheet]) rather
/// than three rows, and families of siblings are one control each, which is
/// what keeps it short on a phone.
/// The sheet's answer for "write my own instruction".
const _freeTextRewrite = 'rewrite-free';

class NoteActionsButton extends StatefulWidget {
  final bool isOwner;
  final NoteKind kind;

  /// Heads the sheet, so it is clear which note the actions act on. Null for
  /// an untitled note.
  final String? noteTitle;
  final VoidCallback? onFind;
  final VoidCallback? onCopy;
  final VoidCallback? onArchive;

  /// Whether [onArchive] unarchives, which only changes its wording.
  final bool archived;
  final VoidCallback? onShare;
  final VoidCallback? onDelete;
  final VoidCallback? onDuplicate;
  final VoidCallback? onSaveAsTemplate;

  /// Where this note can be moved, in tab order; [onMove] opens the picker on
  /// the one given.
  final List<NoteMoveTarget> moveTargets;
  final FutureOr<void> Function(NoteMoveTarget)? onMove;
  final VoidCallback? onHistory;
  final VoidCallback? onAddToHomeScreen;

  /// Opens the label picker; [labelsHint] names the labels on the note now.
  final FutureOr<void> Function()? onLabels;
  final String? labelsHint;

  /// Opens the people picker; [assigneeHint] names who has the note now.
  final FutureOr<void> Function()? onAssign;
  final String? assigneeHint;

  /// Where the note is filed now, shown beside the Move row.
  final String? placeHint;

  /// Runs Whisper on an audio note's clip again, replacing its transcript.
  final VoidCallback? onTranscribe;
  final void Function(NoteKind target)? onConvert;
  final ValueChanged<NoteRewriteTask>? onRewrite;
  final List<NoteRewriteTask> rewriteTasks;
  final int gridSpan;
  final ValueChanged<int>? onGridSpan;

  /// Swaps the trigger for a spinner while an AI rewrite is in flight, and
  /// disables re-running one from the sheet.
  final bool rewriting;

  const NoteActionsButton({
    super.key,
    required this.isOwner,
    required this.kind,
    this.noteTitle,
    this.onFind,
    this.onCopy,
    this.onArchive,
    this.archived = false,
    this.onShare,
    this.onDelete,
    this.onDuplicate,
    this.onSaveAsTemplate,
    this.moveTargets = const [],
    this.onMove,
    this.onHistory,
    this.onAddToHomeScreen,
    this.onLabels,
    this.labelsHint,
    this.onAssign,
    this.assigneeHint,
    this.placeHint,
    this.onTranscribe,
    this.onConvert,
    this.onRewrite,
    this.rewriteTasks = kDefaultNoteRewriteTasks,
    this.gridSpan = 1,
    this.onGridSpan,
    this.rewriting = false,
  });

  /// Chip labels: the heading above them already says "Turn into", so the
  /// chips name only the destination.
  static Map<NoteKind, String> get _kindLabels => {
    NoteKind.text: L10n.current.settingsKindText,
    NoteKind.checklist: L10n.current.noteTypeChecklist,
    NoteKind.markdown: L10n.current.kindMarkdown,
  };

  /// Audio notes come from a recording, so they are convertible away from but
  /// never a conversion target. Drawings and trackers have no text form, so
  /// they are neither.
  List<NoteKind> get _convertTargets => onConvert == null || kind.holdsData
      ? const []
      : [
          for (final target in NoteKind.values)
            if (target != kind && target != NoteKind.audio && !target.holdsData)
              target,
        ];

  bool get _offersRewrite => onRewrite != null && !kind.holdsData;

  bool get _offersMove => onMove != null && moveTargets.isNotEmpty;

  List<_NoteAction> _quick(ColorScheme scheme) => [
    if (onCopy != null)
      _NoteAction(
        value: 'copy',
        icon: Icons.content_copy_outlined,
        label: L10n.current.copy,
        hint: L10n.current.copyToClipboard,
      ),
    if (onFind != null)
      _NoteAction(
        value: 'find',
        icon: Icons.search,
        label: L10n.current.find,
        hint: L10n.current.findInNote,
      ),
    if (onShare != null)
      _NoteAction(
        value: 'share',
        icon: Icons.person_add_alt_outlined,
        label: L10n.current.share,
        hint: L10n.current.collaborators,
      ),
    if (onArchive != null)
      archived
          ? _NoteAction(
              value: 'archive',
              icon: Icons.unarchive_outlined,
              label: L10n.current.unarchive,
              hint: L10n.current.unarchiveHint,
            )
          : _NoteAction(
              value: 'archive',
              icon: Icons.archive_outlined,
              label: L10n.current.archiveAction,
              hint: L10n.current.archiveHint,
            ),
    if (isOwner && onDelete != null)
      _NoteAction(
        value: 'delete',
        icon: Icons.delete_outline,
        label: L10n.current.delete,
        hint: L10n.current.moveToTrash,
        color: scheme.error,
      ),
  ];

  /// The rows that say where the note is now: its labels, who has it and its
  /// place.
  List<_NoteAction> get _organize => [
    if (onLabels != null)
      _NoteAction(
        value: 'labels',
        icon: Icons.label_outline,
        label: L10n.current.labels,
        hint: labelsHint,
      ),
    if (onAssign != null)
      _NoteAction(
        value: 'assign',
        icon: Icons.account_circle_outlined,
        label: L10n.current.assign,
        hint: assigneeHint,
      ),
    if (_offersMove)
      moveTargets.length == 1
          ? _NoteAction(
              value: 'move:${moveTargets.single.name}',
              icon: _moveIcon(moveTargets.single),
              label: L10n.current.moveToTarget(moveTargets.single.name),
              hint: placeHint,
            )
          : _NoteAction(
              value: 'move:${moveTargets.first.name}',
              icon: Icons.drive_file_move_outlined,
              label: L10n.current.moveToEllipsis,
              hint: placeHint,
            ),
  ];

  List<_NoteAction> get _rows => [
    if (onTranscribe != null && kind == NoteKind.audio)
      _NoteAction(
        value: 'transcribe',
        icon: Icons.graphic_eq,
        label: L10n.current.transcribeAgain,
        hint: L10n.current.transcribeAgainHint,
      ),
    if (onHistory != null)
      _NoteAction(
        value: 'history',
        icon: Icons.history,
        label: L10n.current.versionHistory,
      ),
    if (onDuplicate != null)
      _NoteAction(
        value: 'duplicate',
        icon: Icons.copy_all_outlined,
        label: L10n.current.duplicate,
      ),
    if (onSaveAsTemplate != null)
      _NoteAction(
        value: 'template',
        icon: Icons.dashboard_customize_outlined,
        label: L10n.current.saveAsTemplate,
      ),
    // Only where the device has a home screen to put it on.
    if (onAddToHomeScreen != null)
      _NoteAction(
        value: 'homescreen',
        icon: Icons.widgets_outlined,
        label: L10n.current.addToHomeScreen,
      ),
  ];

  static IconData _moveIcon(NoteMoveTarget target) => switch (target) {
    NoteMoveTarget.stage => Icons.view_kanban_outlined,
    NoteMoveTarget.collection => Icons.folder_outlined,
    NoteMoveTarget.workspace => Icons.drive_file_move_outlined,
  };

  void _dispatch(String value) {
    if (value == 'find') onFind?.call();
    if (value == 'copy') onCopy?.call();
    if (value == 'archive') onArchive?.call();
    if (value == 'share') onShare?.call();
    if (value == 'delete') onDelete?.call();
    if (value == 'duplicate') onDuplicate?.call();
    if (value == 'template') onSaveAsTemplate?.call();
    if (value == 'history') onHistory?.call();
    if (value == 'homescreen') onAddToHomeScreen?.call();
    if (value == 'transcribe') onTranscribe?.call();
    if (value.startsWith('rewrite:')) {
      final id = value.substring('rewrite:'.length);
      for (final task in rewriteTasks) {
        if (task.id == id) onRewrite?.call(task);
      }
    }
    if (value.startsWith('span:')) {
      onGridSpan?.call(int.parse(value.substring('span:'.length)));
    }
    for (final target in NoteKind.values) {
      if (value == 'convert:${target.name}') onConvert?.call(target);
    }
  }

  /// Opens the picker behind an organize row; done once it has closed.
  Future<void> _openPicker(String value) async {
    if (value == 'labels') {
      await onLabels?.call();
    }
    if (value == 'assign') {
      await onAssign?.call();
    }
    for (final target in NoteMoveTarget.values) {
      if (value == 'move:${target.name}') {
        await onMove?.call(target);
      }
    }
  }

  @override
  State<NoteActionsButton> createState() => _NoteActionsButtonState();
}

class _NoteActionsButtonState extends State<NoteActionsButton> {
  /// Redraws the open sheet when the note changes under a picker.
  final _current = ValueNotifier<int>(0);

  @override
  void didUpdateWidget(NoteActionsButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The sheet is another route, which cannot be marked dirty mid-build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _current.value++;
      }
    });
  }

  @override
  void dispose() {
    _current.dispose();
    super.dispose();
  }

  (String?, String?) get _filing => (widget.assigneeHint, widget.placeHint);

  /// Opens a picker over the sheet. Giving the note a new person or place is
  /// the end of the errand, so the sheet goes too; labels are ticked several
  /// at a time and come back to it.
  Future<void> _openPicker(BuildContext sheet, String value) async {
    final before = _filing;
    await widget._openPicker(value);
    // The button hears about the change with the next frame.
    await WidgetsBinding.instance.endOfFrame;
    if (mounted && sheet.mounted && _filing != before) {
      Navigator.pop(sheet);
    }
  }

  Widget _sheet(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: _current,
    builder: (context, _, _) => _NoteActionsSheet(
      title: widget.noteTitle,
      quick: widget._quick(Theme.of(context).colorScheme),
      organize: widget._organize,
      onOrganize: (value) => _openPicker(context, value),
      rows: widget._rows,
      kind: widget.kind,
      convertTargets: widget._convertTargets,
      offersRewrite: widget._offersRewrite,
      rewriteTasks: widget.rewriteTasks,
      rewriting: widget.rewriting,
      gridSpan: widget.gridSpan,
      offersGridSpan: _offersGridSpan(context),
    ),
  );

  // A phone's grid is two columns wide, so a choice of card width there
  // would mostly do nothing; it stays on wider windows.
  bool _offersGridSpan(BuildContext context) =>
      widget.onGridSpan != null && !isNarrowScreen(context);

  @override
  Widget build(BuildContext context) {
    final empty =
        widget._quick(Theme.of(context).colorScheme).isEmpty &&
        widget._organize.isEmpty &&
        widget._rows.isEmpty &&
        widget._convertTargets.isEmpty &&
        !widget._offersRewrite &&
        !_offersGridSpan(context);
    return AppIconButton(
      icon: widget.rewriting
          ? const SizedBox(
              key: ValueKey('editor-rewrite-progress'),
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.25),
            )
          : const Icon(Icons.more_vert),
      tooltip: context.l10n.noteActions,
      onPressed: empty
          ? null
          : () async {
              // The surface already waits out its own dismissal before
              // returning, so an action that opens another route never
              // overlaps this one on the way out.
              final action = await showAdaptiveSelectionSurface<String>(
                context,
                maxWidth: 440,
                isScrollControlled: true,
                builder: _sheet,
              );
              if (action == _freeTextRewrite && context.mounted) {
                final task = await askRewriteInstruction(context);
                if (task != null) {
                  widget.onRewrite?.call(task);
                }
                return;
              }
              if (action != null) widget._dispatch(action);
            },
    );
  }
}

class _NoteActionsSheet extends StatelessWidget {
  final String? title;
  final List<_NoteAction> quick;
  final List<_NoteAction> organize;

  /// Opens the picker of the organize row with this value.
  final ValueChanged<String> onOrganize;
  final List<_NoteAction> rows;
  final NoteKind kind;
  final List<NoteKind> convertTargets;
  final bool offersRewrite;
  final List<NoteRewriteTask> rewriteTasks;
  final bool rewriting;
  final int gridSpan;
  final bool offersGridSpan;

  const _NoteActionsSheet({
    required this.title,
    required this.quick,
    required this.organize,
    required this.onOrganize,
    required this.rows,
    required this.kind,
    required this.convertTargets,
    required this.offersRewrite,
    required this.rewriteTasks,
    required this.rewriting,
    required this.gridSpan,
    required this.offersGridSpan,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        // Hugs its content, and scrolls rather than growing into a near
        // full-screen destination on a note that offers everything.
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Text(
                  (title?.trim().isNotEmpty ?? false)
                      ? title!.trim()
                      : context.l10n.noteActions,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (quick.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: _QuickActionRow(actions: quick),
                ),
              for (final row in organize)
                _OrganizeRow(action: row, onTap: () => onOrganize(row.value)),
              if (organize.isNotEmpty && rows.isNotEmpty)
                const Divider(
                  height: kSpaceSm,
                  indent: kModalInset,
                  endIndent: kModalInset,
                ),
              for (final row in rows)
                ListTile(
                  key: ValueKey('note-action-${row.value}'),
                  leading: Icon(row.icon, color: row.color),
                  title: MenuLabel(row.label, hint: row.hint, color: row.color),
                  onTap: () => Navigator.pop(context, row.value),
                ),
              if (offersRewrite || convertTargets.isNotEmpty || offersGridSpan)
                const Divider(height: 24),
              if (convertTargets.isNotEmpty)
                _Section(
                  title: context.l10n.noteType,
                  child: _KindChoice(kind: kind, targets: convertTargets),
                ),
              if (offersGridSpan)
                _Section(
                  title: context.l10n.cardWidth,
                  child: SegmentedButton<int>(
                    key: const ValueKey('note-action-width'),
                    showSelectedIcon: false,
                    segments: [
                      for (var span = 1; span <= 3; span++)
                        ButtonSegment(
                          value: span,
                          label: Text(
                            span == 1
                                ? context.l10n.llmSummaryStandard
                                : context.l10n.columnsCount(span),
                          ),
                        ),
                    ],
                    selected: {gridSpan},
                    onSelectionChanged: (picked) =>
                        Navigator.pop(context, 'span:${picked.first}'),
                  ),
                ),
              if (offersRewrite)
                _Section(
                  title: context.l10n.rewriteWithAi,
                  child: Wrap(
                    spacing: kSpaceSm,
                    runSpacing: kSpaceSm,
                    children: [
                      for (final task in rewriteTasks)
                        ActionChip(
                          avatar: const Icon(
                            Icons.auto_fix_high_outlined,
                            size: 18,
                          ),
                          label: Text(task.label),
                          onPressed: rewriting
                              ? null
                              : () => Navigator.pop(
                                  context,
                                  'rewrite:${task.id}',
                                ),
                        ),
                      ActionChip(
                        key: const ValueKey('note-action-rewrite-custom'),
                        avatar: const Icon(Icons.edit_note_outlined, size: 18),
                        label: Text(context.l10n.rewriteCustom),
                        onPressed: rewriting
                            ? null
                            : () => Navigator.pop(context, _freeTextRewrite),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The sheet's most-used actions as a row of equal tiles. Five share a
/// phone's width, so when the longest label (French "Désarchiver") does not
/// fit, every label shrinks by the same amount and the row stays even.
class _QuickActionRow extends StatelessWidget {
  final List<_NoteAction> actions;

  const _QuickActionRow({required this.actions});

  /// How much the labels must shrink so the widest fits [labelWidth].
  double _labelScale(
    BuildContext context,
    TextStyle? style,
    double labelWidth,
  ) {
    var widest = 0.0;
    for (final action in actions) {
      final painter = TextPainter(
        text: TextSpan(text: action.label, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    return widest <= labelWidth ? 1 : labelWidth / widest;
  }

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelMedium;
    return LayoutBuilder(
      builder: (context, constraints) {
        final gaps = kSpaceInline * (actions.length - 1);
        final labelWidth =
            (constraints.maxWidth - gaps) / actions.length -
            _QuickAction.horizontalPadding * 2;
        final scale = _labelScale(context, style, labelWidth);
        // Letter spacing is fixed, not relative, so it shrinks alongside.
        final scaled = style?.copyWith(
          fontSize: (style.fontSize ?? 12) * scale,
          letterSpacing: (style.letterSpacing ?? 0) * scale,
        );
        return Row(
          children: [
            for (final (i, action) in actions.indexed) ...[
              if (i > 0) const SizedBox(width: kSpaceInline),
              Expanded(
                child: _QuickAction(action: action, style: scaled),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// One quick action: an icon over a one-word label. The tooltip and screen
/// reader get the full name.
class _QuickAction extends StatelessWidget {
  static const horizontalPadding = kSpaceXs;

  final _NoteAction action;
  final TextStyle? style;

  const _QuickAction({required this.action, required this.style});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = action.color ?? scheme.onSurface;
    return Tooltip(
      message: action.hint,
      child: Material(
        key: ValueKey('note-action-${action.value}'),
        color: scheme.surfaceContainerHigh,
        borderRadius: kBorderRadius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.pop(context, action.value),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: kSpaceMd,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(action.icon, color: color, size: 22),
                const SizedBox(height: kSpaceInline),
                // Sized by the row to fit; the ellipsis is only a backstop.
                Text(
                  action.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style?.copyWith(color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A family of related choices under its name, so it costs one block
/// instead of one row per option.
class _Section extends StatelessWidget {
  final String title;
  final Widget child;

  const _Section({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: kSpaceSm),
          child,
        ],
      ),
    );
  }
}

/// The note's kind among the ones it can become, the current one on. An
/// audio note is none of them, so nothing is on.
class _KindChoice extends StatelessWidget {
  final NoteKind kind;
  final List<NoteKind> targets;

  const _KindChoice({required this.kind, required this.targets});

  @override
  Widget build(BuildContext context) {
    final kinds = [
      for (final k in NoteActionsButton._kindLabels.keys)
        if (k == kind || targets.contains(k)) k,
    ];
    return SegmentedButton<NoteKind>(
      key: const ValueKey('note-action-kind'),
      showSelectedIcon: false,
      emptySelectionAllowed: true,
      segments: [
        for (final k in kinds)
          ButtonSegment(
            value: k,
            // Names only: three icons and names do not fit a phone's width.
            label: Text(
              NoteActionsButton._kindLabels[k]!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      selected: {if (kinds.contains(kind)) kind},
      onSelectionChanged: (picked) {
        if (picked.isEmpty || picked.first == kind) {
          return;
        }
        Navigator.pop(context, 'convert:${picked.first.name}');
      },
    );
  }
}

/// A row that opens a picker, with what it is set to now on the right.
class _OrganizeRow extends StatelessWidget {
  final _NoteAction action;
  final VoidCallback onTap;

  const _OrganizeRow({required this.action, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final hint = action.hint;
    return ListTile(
      key: ValueKey('note-action-${action.value}'),
      leading: Icon(action.icon),
      title: Text(action.label, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: ConstrainedBox(
        // The name keeps the room it needs; a long place gives way.
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.4,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hint != null)
              Flexible(
                child: Text(
                  hint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ),
            const SizedBox(width: kSpaceXs),
            Icon(Icons.chevron_right, size: kCompactIconSize, color: muted),
          ],
        ),
      ),
      onTap: onTap,
    );
  }
}

class _NoteAction {
  final String value;
  final IconData icon;
  final String label;

  /// A few grey words beside the label: what the row is set to, or what it
  /// does when that is not plain from its name.
  final String? hint;

  /// Tints icon and label, used to flag the destructive Delete.
  final Color? color;

  const _NoteAction({
    required this.value,
    required this.icon,
    required this.label,
    this.hint,
    this.color,
  });
}
