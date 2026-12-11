part of 'collection_settings.dart';

/// How a collection lays its notes out, as the editor offers them.
enum _Layout {
  masonry('masonry', Icons.dashboard_outlined),
  list('list', Icons.view_agenda_outlined),
  board('board', Icons.view_kanban_outlined),
  calendar('calendar', Icons.calendar_month_outlined);

  final String wire;
  final IconData icon;

  const _Layout(this.wire, this.icon);

  String get label => switch (this) {
    _Layout.masonry => L10n.current.layoutMasonry,
    _Layout.list => L10n.current.layoutList,
    _Layout.board => L10n.current.layoutBoard,
    _Layout.calendar => L10n.current.layoutCalendar,
  };

  static _Layout of(String wire) =>
      values.firstWhere((l) => l.wire == wire, orElse: () => masonry);
}

/// The layouts side by side, each a tile with its glyph over its name, so
/// four fit a phone's width without truncating.
class _LayoutPicker extends StatelessWidget {
  final _Layout selected;
  final ValueChanged<_Layout> onSelected;

  const _LayoutPicker({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final l in _Layout.values) ...[
          if (l != _Layout.values.first) const SizedBox(width: kSpaceSm),
          Expanded(
            child: _LayoutTile(
              layout: l,
              selected: l == selected,
              onTap: () => onSelected(l),
            ),
          ),
        ],
      ],
    );
  }
}

class _LayoutTile extends StatelessWidget {
  final _Layout layout;
  final bool selected;
  final VoidCallback onTap;

  const _LayoutTile({
    required this.layout,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ink = selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: kBorderRadius,
        // The fill and border settle onto the chosen tile, and its glyph
        // lifts a touch, rather than the choice snapping across.
        child: AnimatedContainer(
          duration: Motion.fast,
          curve: Motion.standard,
          padding: const EdgeInsets.symmetric(vertical: kSpaceMd),
          decoration: BoxDecoration(
            borderRadius: kBorderRadius,
            color: selected
                ? scheme.primaryContainer
                : scheme.primaryContainer.withValues(alpha: 0),
            border: Border.all(
              color: selected ? scheme.primaryContainer : scheme.outlineVariant,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: selected ? 1.1 : 1,
                duration: Motion.fast,
                curve: Motion.pop,
                child: TweenAnimationBuilder<Color?>(
                  tween: ColorTween(end: ink),
                  duration: Motion.fast,
                  curve: Motion.standard,
                  builder: (context, color, _) =>
                      Icon(layout.icon, size: 22, color: color),
                ),
              ),
              const SizedBox(height: kSpaceXs),
              AnimatedDefaultTextStyle(
                duration: Motion.fast,
                curve: Motion.standard,
                style: theme.textTheme.labelMedium!.copyWith(
                  color: ink,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
                child: Text(
                  layout.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
