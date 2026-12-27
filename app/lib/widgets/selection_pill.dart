import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../theme.dart';
import '../util/motion.dart';
import 'form_dialog.dart' show anchorRectOf;
import 'home_top_bar.dart' show AnchoredAction, SelectionActions;
import 'menu_label.dart';
import 'pin_icon.dart';
import 'rolling_count.dart';

/// A wide window's selection controls: a dark bar floating over the bottom of
/// the notes while any are selected, so the actions sit beside the cards
/// rather than across the window in the top bar.
///
///   [x] [3 of 12 ✓✓] | [column] [label] [colour] [pin] [archive] [⋮] | [trash]
///   Cancel                Column   Labels  Color   Pin   Archive  More    Trash
///
/// Each button carries a short caption under its icon; its tooltip and
/// accessible name keep the full action. A picker a button opens hangs over
/// that button, as the "more" menu does, rather than in the middle of the
/// window.
///
/// The accent chip is the count and the select-all toggle at once, the pill's
/// one coloured element. Phones keep the selection in the top bar.
/// Whether the pill's buttons show their caption under the icon.
enum PillCaptions { shown, hidden }

class SelectionPill extends StatelessWidget {
  final SelectionActions actions;
  final PillCaptions captions;

  const SelectionPill({
    super.key,
    required this.actions,
    this.captions = PillCaptions.shown,
  });

  /// The narrowest room the captioned pill fits; below it the captions go.
  static const double captionedMinWidth = 600;

  /// A button's height and narrowest width: an icon over its caption, already
  /// past a finger's target. With [kSpaceXs] around it the pill is 60 high and
  /// each hover shape keeps off its edge.
  static const double _buttonHeight = 52;
  static const double _buttonMinWidth = 56;

  /// A button without its caption: a square.
  static const double _compactButtonSize = 32;

  /// The pill's height.
  static double get height => _buttonHeight + 2 * kSpaceXs;
  static const double _iconSize = kCompactIconSize;
  static const double _dividerHeight = 36;
  static const double _compactDividerHeight = 20;

  /// How strongly the pill's own ink fills a hovered or pressed button.
  static const double _hoverAlpha = 0.12;
  static const double _pressAlpha = 0.20;

  /// The icons' share of the pill's ink, so the count chip leads.
  static const double _iconAlpha = 0.8;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final light = Theme.of(context).brightness == Brightness.light;
    // Dark mode keeps the pill dark, a step above the cards: an inverted light
    // bar would glare over the canvas.
    final fill = light ? scheme.inverseSurface : scheme.surfaceContainerHighest;
    final ink = light ? scheme.onInverseSurface : scheme.onSurface;
    final danger = light ? scheme.errorContainer : scheme.error;
    final a = actions;

    final more = <_MoreAction>[
      _MoreAction(
        Icons.content_copy_outlined,
        context.l10n.copyToClipboard,
        context.l10n.copy,
        (_) => a.onCopy(),
      ),
      if (!a.canRestore)
        _MoreAction(
          Icons.person_add_alt_outlined,
          context.l10n.share,
          context.l10n.share,
          a.onShare,
        ),
      if (a.canAssign)
        _MoreAction(
          Icons.account_circle_outlined,
          context.l10n.assign,
          context.l10n.assign,
          a.onAssign,
        ),
      if (a.canMoveToCollection)
        _MoreAction(
          Icons.folder_outlined,
          context.l10n.moveToCollection,
          context.l10n.collection,
          a.onMoveToCollection,
        ),
      if (a.canMoveToWorkspace)
        _MoreAction(
          Icons.drive_file_move_outlined,
          context.l10n.moveToWorkspace,
          context.l10n.workspace,
          a.onMoveToWorkspace,
        ),
    ];

    return Semantics(
      container: true,
      label: context.l10n.selectedCount(a.count),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: kCardBorderRadius,
          border: light ? null : Border.all(color: scheme.outline),
          boxShadow: cardShadow(scheme, CardLift.raised),
        ),
        child: _PillInk(
          ink: ink,
          captions: captions,
          child: Padding(
            padding: const EdgeInsets.all(kSpaceXs),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _PillButton(
                  icon: const Icon(Icons.close),
                  caption: context.l10n.cancel,
                  tooltip: context.l10n.cancelSelection,
                  onPressed: a.onCancel,
                ),
                _CountChip(actions: a),
                _Divider(color: ink),
                if (a.canMoveToStage)
                  _PillButton(
                    icon: const Icon(Icons.view_kanban_outlined),
                    caption: context.l10n.column,
                    tooltip: context.l10n.moveSelectedToColumn,
                    onAnchored: a.onMoveToStage,
                  ),
                if (!a.canRestore) ...[
                  _PillButton(
                    icon: const Icon(Icons.label_outline),
                    caption: context.l10n.labels,
                    tooltip: context.l10n.labelSelected,
                    onAnchored: a.onAddLabel,
                  ),
                  _PillButton(
                    icon: const Icon(Icons.palette_outlined),
                    caption: context.l10n.color,
                    tooltip: context.l10n.colorSelected,
                    onAnchored: a.onSetColor,
                  ),
                  _PillButton(
                    icon: _swap(
                      ValueKey(a.pinSelected),
                      PinIcon(pinned: !a.pinSelected, size: _iconSize),
                    ),
                    caption: a.pinSelected
                        ? context.l10n.pin
                        : context.l10n.unpin,
                    tooltip: a.pinSelected
                        ? context.l10n.pinSelected
                        : context.l10n.unpinSelected,
                    onPressed: a.onPin,
                  ),
                ],
                if (a.canArchive)
                  _PillButton(
                    icon: Icon(
                      a.archiveSelected
                          ? Icons.archive_outlined
                          : Icons.unarchive_outlined,
                    ),
                    caption: a.archiveSelected
                        ? context.l10n.archiveAction
                        : context.l10n.unarchive,
                    tooltip: a.archiveSelected
                        ? context.l10n.archiveSelected
                        : context.l10n.unarchiveSelected,
                    onPressed: a.onArchive,
                  ),
                if (a.canRestore)
                  _PillButton(
                    icon: const Icon(Icons.restore_outlined),
                    caption: context.l10n.restore,
                    tooltip: context.l10n.restoreSelected,
                    onPressed: a.onRestore,
                  ),
                // One rarer action alone is shown as itself, not behind a menu.
                if (more.length == 1)
                  _PillButton(
                    icon: Icon(more.single.icon),
                    caption: more.single.caption,
                    tooltip: more.single.label,
                    onAnchored: more.single.run,
                  )
                else
                  _MoreMenu(actions: more),
                if (a.canTrash) ...[
                  _Divider(color: ink),
                  _PillButton(
                    icon: const Icon(Icons.delete_outline),
                    caption: context.l10n.trash,
                    tooltip: context.l10n.trashSelected,
                    color: danger,
                    onPressed: a.onTrash,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The pill's ink and caption choice, for the buttons inside it.
class _PillInk extends InheritedWidget {
  final Color ink;
  final PillCaptions captions;

  const _PillInk({
    required this.ink,
    required this.captions,
    required super.child,
  });

  static _PillInk of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_PillInk>()!;

  @override
  bool updateShouldNotify(_PillInk old) =>
      old.ink != ink || old.captions != captions;
}

/// An icon over its short caption, filled with the pill's ink on hover and
/// press.
class _PillButton extends StatelessWidget {
  final Widget icon;
  final String caption;
  final String tooltip;
  final VoidCallback? onPressed;

  /// In place of [onPressed], for an action that opens a picker over the
  /// button: it is told where the button is.
  final AnchoredAction? onAnchored;

  /// The icon and caption colour; the pill's ink when null.
  final Color? color;

  const _PillButton({
    required this.icon,
    required this.caption,
    required this.tooltip,
    this.onPressed,
    this.onAnchored,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final ink = _PillInk.of(context).ink;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        excludeSemantics: true,
        child: _PillButtonFace(
          icon: icon,
          caption: caption,
          color: color ?? ink.withValues(alpha: SelectionPill._iconAlpha),
          ink: ink,
          onTap: switch (onAnchored) {
            final anchored? => () => anchored(anchorRectOf(context)),
            null => onPressed,
          },
        ),
      ),
    );
  }
}

/// What a pill button draws; the "more" menu's trigger reuses it.
class _PillButtonFace extends StatelessWidget {
  final Widget icon;
  final String caption;
  final Color color;
  final Color ink;

  /// Null when an enclosing control handles the tap.
  final VoidCallback? onTap;

  const _PillButtonFace({
    required this.icon,
    required this.caption,
    required this.color,
    required this.ink,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
      color: color,
      fontWeight: FontWeight.w500,
      height: 1,
    );
    final captioned = _PillInk.of(context).captions == PillCaptions.shown;
    final face = ConstrainedBox(
      constraints: captioned
          ? const BoxConstraints(
              minWidth: SelectionPill._buttonMinWidth,
              minHeight: SelectionPill._buttonHeight,
            )
          : BoxConstraints.tight(
              const Size.square(SelectionPill._compactButtonSize),
            ),
      child: Padding(
        padding: captioned
            ? const EdgeInsets.symmetric(horizontal: kSpaceSm)
            : EdgeInsets.zero,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconTheme.merge(
              data: IconThemeData(color: color, size: SelectionPill._iconSize),
              child: icon,
            ),
            if (captioned) ...[
              const SizedBox(height: kSpaceXs),
              Text(caption, style: style, maxLines: 1, softWrap: false),
            ],
          ],
        ),
      ),
    );
    if (onTap == null) {
      return face;
    }
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: kSmallBorderRadius,
        overlayColor: _overlay(ink),
        child: face,
      ),
    );
  }

  static WidgetStateProperty<Color?> _overlay(Color ink) =>
      WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.pressed)) {
          return ink.withValues(alpha: SelectionPill._pressAlpha);
        }
        if (states.contains(WidgetState.hovered) ||
            states.contains(WidgetState.focused)) {
          return ink.withValues(alpha: SelectionPill._hoverAlpha);
        }
        return null;
      });
}

/// Pops between two states of one control's icon, told apart by [key].
Widget _swap(Key key, Widget child) => AnimatedSwitcher(
  duration: Motion.fast,
  switchInCurve: Motion.standard,
  switchOutCurve: Motion.standard,
  transitionBuilder: (child, animation) => FadeTransition(
    opacity: animation,
    child: ScaleTransition(scale: animation, child: child),
  ),
  child: KeyedSubtree(key: key, child: child),
);

/// "3 of 12" in the accent, which is also select all: picking it takes in every
/// note in view, and once all are in, lets them all go.
class _CountChip extends StatelessWidget {
  final SelectionActions actions;

  const _CountChip({required this.actions});

  static const double _height = 40;
  static const double _compactHeight = 28;
  static const double _iconSize = 18;
  static const double _totalAlpha = 0.75;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final everything = actions.allSelected;
    final text = context.l10n.selectedOfTotal(actions.count, actions.total);
    final at = text.indexOf('${actions.count}');
    final captioned = _PillInk.of(context).captions == PillCaptions.shown;
    final textTheme = Theme.of(context).textTheme;
    final style = (captioned ? textTheme.titleMedium : textTheme.labelLarge)
        ?.copyWith(
          color: scheme.onPrimaryContainer,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        );
    final rest = at < 0 ? text : text.substring(at + '${actions.count}'.length);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kSpaceXs),
      child: Tooltip(
        message: everything ? context.l10n.deselectAll : context.l10n.selectAll,
        child: Material(
          color: scheme.primaryContainer,
          borderRadius: kSmallBorderRadius,
          child: InkWell(
            borderRadius: kSmallBorderRadius,
            onTap: actions.onToggleSelectAll,
            hoverColor: scheme.onPrimaryContainer.withValues(alpha: 0.06),
            highlightColor: scheme.onPrimaryContainer.withValues(alpha: 0.12),
            child: SizedBox(
              height: captioned ? _height : _compactHeight,
              child: Padding(
                padding: captioned
                    ? const EdgeInsetsDirectional.only(
                        start: kSpaceMd,
                        end: kSpaceSm,
                      )
                    : const EdgeInsetsDirectional.only(
                        start: kSpaceSm,
                        end: kSpaceInline,
                      ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (at > 0) Text(text.substring(0, at), style: style),
                    if (at >= 0)
                      RollingCount(count: actions.count, style: style),
                    Text(
                      rest,
                      style: style?.copyWith(
                        fontWeight: FontWeight.w400,
                        color: scheme.onPrimaryContainer.withValues(
                          alpha: _totalAlpha,
                        ),
                      ),
                    ),
                    const SizedBox(width: kSpaceInline),
                    _swap(
                      ValueKey(everything),
                      Icon(
                        everything ? Icons.deselect_outlined : Icons.select_all,
                        size: _iconSize,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  final Color color;

  const _Divider({required this.color});

  static const double _alpha = 0.2;

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: _PillInk.of(context).captions == PillCaptions.shown
        ? SelectionPill._dividerHeight
        : SelectionPill._compactDividerHeight,
    margin: const EdgeInsets.symmetric(horizontal: kSpaceXs),
    color: color.withValues(alpha: _alpha),
  );
}

class _MoreAction {
  final IconData icon;
  final String label;

  /// The word under its icon when it stands alone in the pill.
  final String caption;

  /// Given where the "more" button is, for a picker to open over it.
  final AnchoredAction run;

  const _MoreAction(this.icon, this.label, this.caption, this.run);
}

class _MoreMenu extends StatelessWidget {
  final List<_MoreAction> actions;

  const _MoreMenu({required this.actions});

  @override
  Widget build(BuildContext context) {
    final ink = _PillInk.of(context).ink;
    return PopupMenuButton<_MoreAction>(
      popUpAnimationStyle: Motion.menuFor(context),
      tooltip: context.l10n.moreSelectionActions,
      // Opens upward: the pill sits on the bottom edge.
      position: PopupMenuPosition.over,
      padding: EdgeInsets.zero,
      borderRadius: kSmallBorderRadius,
      child: _PillButtonFace(
        icon: const Icon(Icons.more_vert),
        caption: context.l10n.more,
        color: ink.withValues(alpha: SelectionPill._iconAlpha),
        ink: ink,
      ),
      onSelected: (action) async {
        await Motion.waitForMenuDismissal(context);
        if (!context.mounted) {
          return;
        }
        action.run(anchorRectOf(context));
      },
      itemBuilder: (context) => [
        for (final action in actions)
          PopupMenuItem(
            value: action,
            child: MenuRow(icon: action.icon, label: action.label),
          ),
      ],
    );
  }
}
