part of 'home_top_bar.dart';

class _SortButton extends StatelessWidget {
  const _SortButton();

  @override
  Widget build(BuildContext context) {
    // select, not watch: only the sort mode shows here, not every note edit.
    final sortMode = context.select<NotesStore, SortMode>((s) => s.sortMode);
    final store = context.read<NotesStore>();
    final scheme = Theme.of(context).colorScheme;
    return PopupMenuButton<SortMode>(
      popUpAnimationStyle: Motion.menuFor(context),
      icon: const Icon(Icons.swap_vert),
      // Popup menus otherwise resolve their icon through a different theme
      // path than the neighboring IconButtons, which made this control read
      // as a different colour in the top bar.
      iconColor: scheme.onSurfaceVariant,
      tooltip: context.l10n.sortBy,
      initialValue: sortMode,
      onSelected: store.setSortMode,
      itemBuilder: (context) => [
        for (final (mode, label) in _sortModes)
          PopupMenuItem(
            value: mode,
            child: MenuRow(
              icon: sortMode == mode ? Icons.check : null,
              label: label,
            ),
          ),
      ],
    );
  }
}

/// Phone counterpart of [_SortButton]: the same options as a bottom sheet,
/// reached from the avatar menu since the pill has no room for a sort icon.
void _showSortSheet(BuildContext context) {
  final store = context.read<NotesStore>();
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (mode, label) in _sortModes)
            ListTile(
              leading: Icon(
                store.sortMode == mode
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                color: store.sortMode == mode
                    ? Theme.of(context).colorScheme.primary
                    : null,
              ),
              title: Text(label),
              onTap: () {
                store.setSortMode(mode);
                Navigator.pop(context);
              },
            ),
        ],
      ),
    ),
  );
}
