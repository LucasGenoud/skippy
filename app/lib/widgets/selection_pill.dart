import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../theme.dart';
import '../util/motion.dart';
import '../util/platform.dart';
import 'home_top_bar.dart' show SelectionActions;
import 'menu_label.dart';
import 'pin_icon.dart';
import 'rolling_count.dart';

/// A wide window's selection controls: a dark bar floating over the bottom of
/// the notes while any are selected, so the actions sit beside the cards
/// rather than across the window in the top bar.
///
///   [x] [3 of 12 ✓✓] | [column] [label] [colour] [pin] [archive] [⋮] | [trash]
///
/// The accent chip is the count and the select-all toggle at once, the pill's
/// one coloured element. Phones keep the selection in the top bar.
class SelectionPill extends StatelessWidget {
  final SelectionActions actions;

  const SelectionPill({super.key, required this.actions});

  /// A button's square inside the pill; with [kSpaceXs] around it the pill is
  /// 40 high and each hover shape keeps off its edge. A touch screen pads each
  /// button out to a finger's target.
  static const double _buttonSize = 32;
  static const double _touchTarget = 48;

  /// The pill's height on this platform.
  static double get height =>
      (isTouchPrimaryPlatform ? _touchTarget : _buttonSize) + 2 * kSpaceXs;
  static const double _iconSize = 18;
  static const double _dividerHeight = 20;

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
        a.onCopy,
      ),
      if (!a.canRestore)
        _MoreAction(
          Icons.person_add_alt_outlined,
          context.l10n.share,
          a.onShare,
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
        child: IconButtonTheme(
          data: IconButtonThemeData(
            style: IconButton.styleFrom(
              fixedSize: const Size.square(_buttonSize),
              minimumSize: const Size.square(_buttonSize),
              padding: EdgeInsets.zero,
              tapTargetSize: isTouchPrimaryPlatform
                  ? MaterialTapTargetSize.padded
                  : MaterialTapTargetSize.shrinkWrap,
              iconSize: _iconSize,
              foregroundColor: ink.withValues(alpha: _iconAlpha),
              shape: const RoundedRectangleBorder(
                borderRadius: kSmallBorderRadius,
              ),
            ).copyWith(overlayColor: _overlay(ink)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(kSpaceXs),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _button(Icons.close, context.l10n.cancelSelection, a.onCancel),
                _CountChip(actions: a),
                _Divider(color: ink),
                if (a.canMoveToStage)
                  _button(
                    Icons.view_kanban_outlined,
                    context.l10n.moveSelectedToColumn,
                    a.onMoveToStage,
                  ),
                if (!a.canRestore) ...[
                  _button(
                    Icons.label_outline,
                    context.l10n.labelSelected,
                    a.onAddLabel,
                  ),
                  _button(
                    Icons.palette_outlined,
                    context.l10n.colorSelected,
                    a.onSetColor,
                  ),
                  IconButton(
                    icon: _swap(
                      ValueKey(a.pinSelected),
                      PinIcon(pinned: !a.pinSelected, size: _iconSize),
                    ),
                    tooltip: a.pinSelected
                        ? context.l10n.pinSelected
                        : context.l10n.unpinSelected,
                    onPressed: a.onPin,
                  ),
                ],
                if (a.canArchive)
                  _button(
                    a.archiveSelected
                        ? Icons.archive_outlined
                        : Icons.unarchive_outlined,
                    a.archiveSelected
                        ? context.l10n.archiveSelected
                        : context.l10n.unarchiveSelected,
                    a.onArchive,
                  ),
                if (a.canRestore)
                  _button(
                    Icons.restore_outlined,
                    context.l10n.restoreSelected,
                    a.onRestore,
                  ),
                // One rarer action alone is shown as itself, not behind a menu.
                if (more.length == 1)
                  _button(more.single.icon, more.single.label, more.single.run)
                else
                  _MoreMenu(actions: more),
                if (a.canTrash) ...[
                  _Divider(color: ink),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    color: danger,
                    tooltip: context.l10n.trashSelected,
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

  static Widget _button(
    IconData icon,
    String tooltip,
    VoidCallback onPressed,
  ) => IconButton(icon: Icon(icon), tooltip: tooltip, onPressed: onPressed);

  static WidgetStateProperty<Color?> _overlay(Color ink) =>
      WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.pressed)) {
          return ink.withValues(alpha: _pressAlpha);
        }
        if (states.contains(WidgetState.hovered) ||
            states.contains(WidgetState.focused)) {
          return ink.withValues(alpha: _hoverAlpha);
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

  static const double _height = 28;
  static const double _iconSize = 16;
  static const double _totalAlpha = 0.75;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final everything = actions.allSelected;
    final text = context.l10n.selectedOfTotal(actions.count, actions.total);
    final at = text.indexOf('${actions.count}');
    final style = Theme.of(context).textTheme.labelLarge?.copyWith(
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
              height: _height,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(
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
    height: SelectionPill._dividerHeight,
    margin: const EdgeInsets.symmetric(horizontal: kSpaceXs),
    color: color.withValues(alpha: _alpha),
  );
}

class _MoreAction {
  final IconData icon;
  final String label;
  final VoidCallback run;

  const _MoreAction(this.icon, this.label, this.run);
}

class _MoreMenu extends StatelessWidget {
  final List<_MoreAction> actions;

  const _MoreMenu({required this.actions});

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_MoreAction>(
      popUpAnimationStyle: Motion.menuFor(context),
      tooltip: context.l10n.moreSelectionActions,
      // Opens upward: the pill sits on the bottom edge.
      position: PopupMenuPosition.over,
      icon: const Icon(Icons.more_vert),
      // The pill's own button shape, not the menu button's 48px default.
      style: IconButtonTheme.of(context).style,
      padding: EdgeInsets.zero,
      onSelected: (action) async {
        await Motion.waitForMenuDismissal(context);
        action.run();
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
