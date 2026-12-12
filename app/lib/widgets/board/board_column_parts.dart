part of 'board_column_view.dart';

/// Tints a column while a card from elsewhere hovers over it, so the drop
/// target is legible without previewing a slot the drop does not promise.
class _DropHighlight extends StatelessWidget {
  final bool active;
  final Widget child;

  const _DropHighlight({required this.active, required this.child});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: Motion.fast,
      curve: Motion.standard,
      decoration: BoxDecoration(
        color: active
            ? scheme.primary.withValues(alpha: 0.08)
            : Colors.transparent,
        borderRadius: kBorderRadius,
      ),
      // The ring is a *foreground* decoration: a real border would inset the
      // column by its own width, and the header's stage rule has to reach the
      // column's edges whether a card is hovering or not.
      foregroundDecoration: BoxDecoration(
        borderRadius: kBorderRadius,
        border: Border.all(
          color: active ? scheme.primary : Colors.transparent,
          width: 2,
        ),
      ),
      child: child,
    );
  }
}

/// How much of a column the selection covers.
enum _ColumnSelection { none, some, all }

/// Grows in and fades in rather than popping, and takes no room while hidden.
class _AppearWhen extends StatelessWidget {
  final bool visible;
  final Widget child;

  const _AppearWhen({required this.visible, required this.child});

  @override
  Widget build(BuildContext context) {
    final duration = Motion.reduced(context) ? Duration.zero : Motion.base;
    return AnimatedSize(
      duration: duration,
      curve: Motion.emphasized,
      alignment: Alignment.centerRight,
      child: AnimatedSwitcher(
        duration: duration,
        switchInCurve: Motion.standard,
        switchOutCurve: Motion.standard,
        child: visible ? child : const SizedBox.shrink(),
      ),
    );
  }
}

/// Selects every card in a column, and says so: "Select 4" names the action
/// and what it adds, where a bare checkbox read like a property of the column.
/// Once the whole column is picked it turns accent and offers to clear it.
class _SelectColumnButton extends StatelessWidget {
  final String title;
  final int count;
  final _ColumnSelection selection;
  final VoidCallback? onPressed;

  const _SelectColumnButton({
    required this.title,
    required this.count,
    required this.selection,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final all = selection == _ColumnSelection.all;
    final duration = Motion.reduced(context) ? Duration.zero : Motion.fast;
    final label = all
        ? context.l10n.allCountClear(count)
        : context.l10n.selectCount(count);
    return Tooltip(
      message: all
          ? context.l10n.deselectAllIn(title)
          : context.l10n.selectAllIn(title),
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: kSpaceSm),
          minimumSize: const Size(0, 30),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          foregroundColor: all ? scheme.onPrimaryContainer : scheme.onSurface,
          backgroundColor: all ? scheme.primaryContainer : scheme.surface,
          side: BorderSide(
            color: all ? scheme.primaryContainer : scheme.outlineVariant,
          ),
          shape: const RoundedRectangleBorder(borderRadius: kBorderRadius),
          textStyle: Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
          animationDuration: duration,
        ),
        // The label resizes the button, so the width eases while the words
        // cross-fade.
        child: AnimatedSize(
          duration: duration,
          curve: Motion.standard,
          child: AnimatedSwitcher(
            duration: duration,
            child: Text(label, key: ValueKey(label)),
          ),
        ),
      ),
    );
  }
}

/// What the column menu was asked to do.
enum _ColumnAction { selectAll, rename, delete }

class _BoardColumnHeader extends StatelessWidget {
  final BoardColumn column;
  final VoidCallback? onToggleCollapsed;
  final _ColumnSelection selection;

  /// Null when the column holds nothing to select.
  final VoidCallback? onToggleSelection;

  /// Cards are being picked. Only then does the header offer its "Select N";
  /// otherwise the column menu does.
  final bool selecting;

  const _BoardColumnHeader({
    required this.column,
    this.onToggleCollapsed,
    this.selection = _ColumnSelection.none,
    this.onToggleSelection,
    this.selecting = false,
  });

  bool get _offersSelect => selecting && onToggleSelection != null;

  bool get _hasMenu => column.stage != null || onToggleSelection != null;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // A fully picked column wears the accent, so it reads as selected at
        // a glance across the board.
        AnimatedContainer(
          duration: Motion.reduced(context) ? Duration.zero : Motion.fast,
          curve: Motion.standard,
          color: selection == _ColumnSelection.all
              ? theme.colorScheme.primaryContainer.withValues(alpha: 0.18)
              : Colors.transparent,
          padding: EdgeInsets.fromLTRB(
            onToggleCollapsed == null ? kSpaceMd : kSpaceXs,
            kSpaceXs,
            kSpaceXs,
            0,
          ),
          child: Row(
            children: [
              if (onToggleCollapsed != null)
                IconButton(
                  icon: const Icon(Icons.keyboard_double_arrow_left, size: 20),
                  tooltip: context.l10n.collapseThing(column.title),
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 36,
                    height: 36,
                  ),
                  onPressed: onToggleCollapsed,
                ),
              Padding(
                padding: const EdgeInsets.only(right: kSpaceSm),
                child: _StageMark(column: column),
              ),
              Expanded(
                child: Text(
                  column.title,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              // "Select 4" already says how many, so it takes the count's
              // place rather than crowding a narrow header.
              _AppearWhen(
                visible: _offersSelect,
                child: Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: _SelectColumnButton(
                    title: column.title,
                    count: column.notes.length,
                    selection: selection,
                    onPressed: onToggleSelection,
                  ),
                ),
              ),
              _AppearWhen(
                visible: !_offersSelect,
                child: Padding(
                  padding: const EdgeInsets.only(left: 4, right: 8),
                  child: _CountChip(count: column.totalCount),
                ),
              ),
              if (_hasMenu)
                IconButton(
                  icon: const Icon(Icons.more_vert, size: 18),
                  tooltip: context.l10n.thingOptions(column.title),
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 36,
                    height: 36,
                  ),
                  onPressed: () => _showColumnMenu(context),
                )
              else
                const SizedBox(width: kSpaceSm),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _showColumnMenu(BuildContext context) async {
    final store = context.read<NotesStore>();
    final stage = column.stage;
    final action = await showAdaptiveSelectionSurface<_ColumnAction>(
      context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (onToggleSelection != null && selection != _ColumnSelection.all)
              ListTile(
                leading: const Icon(Icons.select_all),
                title: Text(context.l10n.selectAllCards),
                onTap: () => Navigator.pop(context, _ColumnAction.selectAll),
              ),
            if (stage != null) ...[
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: Text(context.l10n.renameColumn),
                onTap: () => Navigator.pop(context, _ColumnAction.rename),
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text(context.l10n.deleteColumn),
                subtitle: Text(context.l10n.deleteColumnHint),
                onTap: () => Navigator.pop(context, _ColumnAction.delete),
              ),
            ],
          ],
        ),
      ),
    );
    if (!context.mounted || action == null) {
      return;
    }

    switch (action) {
      case _ColumnAction.selectAll:
        onToggleSelection?.call();
      case _ColumnAction.rename:
        await StageEditorDialog.show(context, stage!.id);
      case _ColumnAction.delete:
        store.deleteStage(stage!.id);
    }
  }
}

class _CollapsedColumn extends StatelessWidget {
  final BoardColumn column;
  final VoidCallback? onExpand;

  const _CollapsedColumn({super.key, required this.column, this.onExpand});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: context.l10n.expandThing(column.title),
      child: InkWell(
        onTap: onExpand,
        mouseCursor: SystemMouseCursors.click,
        hoverColor: Colors.transparent,
        splashColor: Colors.transparent,
        child: _Trough(
          column: column,
          child: Column(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.keyboard_double_arrow_right,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: kSpaceSm),
                    _StageMark(column: column),
                    const SizedBox(height: kSpaceSm),
                    RotatedBox(
                      quarterTurns: 3,
                      child: Text(
                        '${column.title} (${column.totalCount})',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(height: kSpaceSm),
                    RotatedBox(
                      quarterTurns: 3,
                      child: Text(
                        context.l10n.expand,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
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

/// The recessed region a column is: the trough of the depth model in
/// `theme.dart`, holding the column's header as well as its cards.
class _Trough extends StatelessWidget {
  final BoardColumn column;
  final Widget child;

  const _Trough({super.key, required this.column, required this.child});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: boardColumnColor(scheme),
        borderRadius: kBorderRadius,
        border: Border.all(color: boardColumnBorderColor(scheme)),
      ),
      // The stage wash runs to the trough's edge, so the corners cut it.
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: _StageWash(column: column),
          ),
          Positioned.fill(child: child),
        ],
      ),
    );
  }
}

/// The stage's colour as a wash fading down from the top of the trough, so
/// a column reads as coloured from across the board without a hard band
/// across its edge. Uncoloured stages, and Unassigned, draw none.
class _StageWash extends StatelessWidget {
  final BoardColumn column;

  const _StageWash({required this.column});

  static const _height = 96.0;
  static const _alpha = 0.22;

  @override
  Widget build(BuildContext context) {
    final color = PaletteEntry.hexToColor(column.stage?.color);
    if (color == null) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: Container(
        height: _height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              color.withValues(alpha: _alpha),
              color.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );
  }
}

/// The stage's colour beside its title, the same square the phone's column
/// chips carry. Uncoloured stages show it in the outline colour.
class _StageMark extends StatelessWidget {
  final BoardColumn column;

  const _StageMark({required this.column});

  static const _size = 10.0;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: _size,
      height: _size,
      decoration: BoxDecoration(
        color:
            PaletteEntry.hexToColor(column.stage?.color) ??
            Theme.of(context).colorScheme.outline,
        borderRadius: const BorderRadius.all(Radius.circular(kRadiusXs)),
      ),
    );
  }
}

/// How many cards a column holds. Drawn on the card fill rather than as bare
/// text, so it reads as a tally attached to the column instead of as a number
/// floating between the title and the buttons.
class _CountChip extends StatelessWidget {
  final int count;

  const _CountChip({required this.count});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 40),
      alignment: Alignment.center,
      padding: kBadgePadding,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: kBorderRadius,
        border: Border.all(color: boardColumnBorderColor(scheme)),
      ),
      child: RollingCount(
        count: count,
        style: Theme.of(
          context,
        ).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
      ),
    );
  }
}

class _EmptyColumn extends StatelessWidget {
  final BoardColumn column;

  const _EmptyColumn({required this.column});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              column.isUnassigned
                  ? Icons.inbox_outlined
                  : Icons.move_to_inbox_outlined,
              size: 28,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(height: 8),
            Text(
              column.isUnassigned
                  ? context.l10n.unplacedNotesHere
                  : context.l10n.dropNotesHere,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tail of a capped Unassigned column: says how much is held back and opens
/// the rest, so nothing is silently missing.
class _ShowAllTile extends StatelessWidget {
  final int hidden;
  final VoidCallback? onTap;

  const _ShowAllTile({required this.hidden, this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurfaceVariant,
          side: BorderSide(color: hairlineColor(scheme)),
          shape: const RoundedRectangleBorder(borderRadius: kBorderRadius),
        ),
        child: Text(context.l10n.showMore(hidden)),
      ),
    );
  }
}
