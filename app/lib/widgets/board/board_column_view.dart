import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/note.dart';
import '../../state/board_layout.dart';
import '../../state/notes_store.dart';
import '../../state/settings_store.dart';
import '../../screens/editor_screen.dart';
import '../../theme.dart';
import '../../util/motion.dart';
import '../form_dialog.dart';
import '../masonry.dart';
import '../note_card.dart';
import '../note_zoom.dart';
import '../rolling_count.dart';
import 'stage_editor.dart';
import '../../l10n/l10n.dart';

/// One column of the board: a header and the cards filed in it.
///
/// The same widget serves both layouts, side by side on a wide screen, one per
/// page on a phone. Only the container around it differs, so the column's
/// behaviour is defined once.
///
/// Dragging is split along the line that keeps each half simple:
///
/// - **Within the column**, [AnimatedMasonry] does the work it already does for
///   the grid, lift, reflow around the pointer, edge auto-scroll, and reports
///   an explicit [MasonryReorder]. The board's pure ordering policy turns that
///   into one sparse-position write.
/// - **Between columns**, this widget is a [DragTarget] for cards it does not
///   already hold. It holds a slot open under the carried card and drops it
///   there, so arriving in a column and placing it are one gesture rather than
///   two. Keeping the target here rather than inside the masonry is what lets
///   an empty column receive a card at all (an empty masonry has no size).
class BoardColumnView extends StatefulWidget {
  final BoardColumn column;

  /// The active search query, forwarded to cards for match highlighting.
  final String query;

  /// Invoked when the "show the rest" affordance on a capped Unassigned column
  /// is tapped. Null on every other column.
  final VoidCallback? onShowAll;

  /// Whether to draw the column's own header. The phone layout shows stage
  /// names in its page strip instead, so it turns this off.
  final bool showHeader;

  /// Whether cards in this column can be picked up.
  final bool dragEnabled;
  final Set<String> droppedIds;
  final ValueChanged<Iterable<String>> onDropCards;

  /// Selection state, owned by the home screen so the top bar's action row
  /// works over the board exactly as it does over the grid.
  final bool selectionMode;
  final Set<String> selectedIds;
  final void Function(String noteId, bool selected)? onSelectionChanged;

  /// Selects this column's cards, or deselects them when all already are.
  final void Function(List<Note> notes)? onToggleColumnSelection;

  /// A collapsed column keeps its title and count in a narrow rail.
  final bool collapsed;
  final VoidCallback? onToggleCollapsed;

  const BoardColumnView({
    super.key,
    required this.column,
    this.query = '',
    this.onShowAll,
    this.showHeader = true,
    this.dragEnabled = true,
    required this.droppedIds,
    required this.onDropCards,
    this.selectionMode = false,
    this.selectedIds = const {},
    this.onSelectionChanged,
    this.onToggleColumnSelection,
    this.collapsed = false,
    this.onToggleCollapsed,
  });

  @override
  State<BoardColumnView> createState() => _BoardColumnViewState();
}

class _BoardColumnViewState extends State<BoardColumnView> {
  /// Each column scrolls on its own, and the masonry needs this for its edge
  /// auto-scroll while a card is being dragged.
  final _scrollController = ScrollController();

  /// Reached for to read the pointer back into a drop index. Replaced when the
  /// column changes underneath us, so cards do not glide between unrelated
  /// columns.
  GlobalKey<AnimatedMasonryState> _masonryKey = GlobalKey();

  /// Where a card from another column would land right now, or null when
  /// nothing is hovering.
  int? _incomingIndex;

  @override
  void didUpdateWidget(BoardColumnView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.column.stage?.id != _stageId) {
      _masonryKey = GlobalKey();
      _incomingIndex = null;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  String? get _stageId => widget.column.stage?.id;

  /// Null when the column has nothing to select or no one listens.
  VoidCallback? get _toggleSelection {
    final toggle = widget.onToggleColumnSelection;
    if (toggle == null || widget.column.notes.isEmpty) {
      return null;
    }
    return () => toggle(widget.column.notes);
  }

  _ColumnSelection get _columnSelection {
    final notes = widget.column.notes;
    final count = notes.where((n) => widget.selectedIds.contains(n.id)).length;
    if (count == 0) {
      return _ColumnSelection.none;
    }
    return count == notes.length ? _ColumnSelection.all : _ColumnSelection.some;
  }

  Iterable<String> _draggedIds(String noteId) =>
      widget.selectedIds.contains(noteId) ? widget.selectedIds : [noteId];

  /// A selection is foreign when at least one of its cards changes column.
  bool _isForeign(String noteId) {
    final here = {for (final note in widget.column.notes) note.id};
    return _draggedIds(noteId).any((id) => !here.contains(id));
  }

  /// Follow the carried card, but only rebuild when it crosses into a new
  /// slot, pointer samples arrive far faster than the answer changes, and
  /// each rebuild costs the masonry its tile cache.
  void _trackIncoming(Offset globalTop) {
    final index = _masonryKey.currentState?.insertionIndexAt(globalTop) ?? 0;
    if (index != _incomingIndex) setState(() => _incomingIndex = index);
  }

  void _clearIncoming() {
    if (_incomingIndex != null) setState(() => _incomingIndex = null);
  }

  void _acceptForeign(String noteId) {
    final store = context.read<NotesStore>();
    final moved = store.noteById(noteId);
    if (moved == null) return;
    final index = _incomingIndex;
    _clearIncoming();
    final ids = _draggedIds(noteId);
    widget.onDropCards(ids);
    // No confirmation snack here: the card visibly glides into its new slot,
    // which is the confirmation. A toast on top of a drag you just watched
    // happen is noise, not information.
    final positions = index == null
        ? const <String, double>{}
        : _positionsForIncoming(moved, index) ?? const {};
    for (final id in ids) {
      final note = store.noteById(id);
      if (note == null || note.stageId == _stageId) continue;
      store.setNoteStage(id, _stageId, position: positions[id]);
    }

    // Cards already here that a crowded gap respaced.
    for (final MapEntry(key: id, value: position) in positions.entries) {
      if (ids.contains(id)) {
        continue;
      }
      store.setNoteStage(id, _stageId, position: position);
    }
  }

  /// Inserts [moved] into the visual slot and lets the board's ordering policy
  /// resolve the numeric positions inside its pinning group.
  Map<String, double>? _positionsForIncoming(Note moved, int index) {
    final ordered = List<Note>.from(widget.column.notes);
    var safeIndex = index;
    if (safeIndex < 0) safeIndex = 0;
    if (safeIndex > ordered.length) safeIndex = ordered.length;
    ordered.insert(safeIndex, moved);
    return boardPositionsForInsertion(moved: moved, ordered: ordered);
  }

  /// A drag inside the column: exactly one card moved, so write one position,
  /// the midpoint between where it now sits, unless that gap ran out.
  MasonryReorderDecision _reorderWithin(MasonryReorder reorder) {
    final store = context.read<NotesStore>();
    final moved = store.noteById(reorder.draggedId);
    // A neighbouring phone page or stage-strip target can accept the drag
    // while this masonry is finishing its animation. The target has already
    // updated the store in that case, so the old source column must never
    // write the carried card back into itself.
    if (moved == null ||
        moved.archived ||
        moved.trashed ||
        moved.stageId != _stageId) {
      return MasonryReorderDecision.restore;
    }
    final after = [
      for (final id in reorder.orderedIds)
        if (store.noteById(id) case final Note note) note,
    ];
    final positions = boardPositionsForReorder(
      moved: moved,
      before: widget.column.notes,
      after: after,
    );
    final unchanged =
        positions != null &&
        positions.length == 1 &&
        positions[moved.id] == moved.stagePosition;
    if (positions == null || unchanged) {
      return MasonryReorderDecision.restore;
    }
    for (final MapEntry(key: id, value: position) in positions.entries) {
      store.setNoteStage(id, _stageId, position: position);
    }
    return MasonryReorderDecision.keep;
  }

  @override
  Widget build(BuildContext context) {
    // The target covers the whole column, header included, aiming for a
    // column means aiming at its title as often as at its cards.
    return DragTarget<String>(
      onWillAcceptWithDetails: (details) => _isForeign(details.data),
      // Every column the pointer is over hears this, including one that just
      // refused the card, `_DragAvatar` reports moves to all entered targets,
      // not only the accepting one. Without the check, a card being lifted out
      // of this column would open a slot in it for itself.
      onMove: (details) => _isForeign(details.data)
          ? _trackIncoming(details.offset)
          : _clearIncoming(),
      onLeave: (_) => _clearIncoming(),
      onAcceptWithDetails: (details) => _acceptForeign(details.data),
      builder: (context, candidate, _) => _DropHighlight(
        active: candidate.isNotEmpty,
        child: AnimatedSwitcher(
          duration: Motion.reduced(context) ? Duration.zero : Motion.base,
          switchInCurve: Motion.standard,
          switchOutCurve: Motion.standard,
          transitionBuilder: (child, animation) =>
              widget.onToggleCollapsed != null &&
                  child.key == const ValueKey('expanded')
              ? OverflowBox(
                  minWidth: 300,
                  maxWidth: 300,
                  alignment: Alignment.topLeft,
                  child: FadeTransition(opacity: animation, child: child),
                )
              : FadeTransition(opacity: animation, child: child),
          child: widget.collapsed
              ? _CollapsedColumn(
                  key: const ValueKey('collapsed'),
                  column: widget.column,
                  onExpand: widget.onToggleCollapsed,
                )
              : _Trough(
                  key: const ValueKey('expanded'),
                  // One surface for the whole column, header included: the
                  // stage's colour washes its top, the title sits on it, the
                  // cards below.
                  column: widget.column,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.showHeader)
                        _BoardColumnHeader(
                          column: widget.column,
                          onToggleCollapsed: widget.onToggleCollapsed,
                          selection: _columnSelection,
                          onToggleSelection: _toggleSelection,
                          selecting: widget.selectionMode,
                        )
                      else
                        // The phone has no header to hold the toggle, so it
                        // gets a row of its own while selecting.
                        _AppearWhen(
                          visible:
                              widget.selectionMode && _toggleSelection != null,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                              child: _SelectColumnButton(
                                title: widget.column.title,
                                count: widget.column.notes.length,
                                selection: _columnSelection,
                                onPressed: _toggleSelection,
                              ),
                            ),
                          ),
                        ),
                      Padding(
                        // The card list below brings its own top inset.
                        padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                        child: SizedBox(
                          width: double.infinity,
                          // Quiet grey, not the accent: every column has one,
                          // and a row of tinted buttons outshouted the cards.
                          // A shade darker than the trough so it still reads
                          // as a button.
                          child: TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                              backgroundColor: Theme.of(
                                context,
                              ).colorScheme.onSurface.withValues(alpha: 0.07),
                            ),
                            onPressed: () => addCardToStage(context, _stageId),
                            icon: const Icon(Icons.add, size: 18),
                            label: Text(context.l10n.addNote),
                          ),
                        ),
                      ),
                      Expanded(child: _body()),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _body() {
    final cards = SingleChildScrollView(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 96),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedMasonry(
            key: _masonryKey,
            notes: widget.column.notes,
            incomingIndex: _incomingIndex,
            columns: 1,
            spacing: 8,
            dragEnabled: widget.dragEnabled,
            skipPresenceIds: widget.droppedIds,
            draggableIds: widget.selectionMode ? widget.selectedIds : null,
            dragFeedbackLabel:
                widget.selectionMode && widget.selectedIds.length > 1
                ? context.l10n.moveCards(widget.selectedIds.length)
                : null,
            scrollController: _scrollController,
            onReorder: _reorderWithin,
            onStationaryLongPress: (id) => widget.onSelectionChanged?.call(
              id,
              !widget.selectedIds.contains(id),
            ),
            itemBuildKey: (note) => Object.hash(
              widget.query,
              widget.selectionMode,
              widget.selectedIds.contains(note.id),
            ),
            itemBuilder: (context, note) => NoteTile(
              key: ValueKey(note.id),
              note: note,
              query: widget.query,
              selectionMode: widget.selectionMode,
              selected: widget.selectedIds.contains(note.id),
              openedFromBoard: true,
              onSelectionChanged: (selected) =>
                  widget.onSelectionChanged?.call(note.id, selected),
            ),
          ),
          if (widget.column.hiddenCount > 0)
            _ShowAllTile(
              hidden: widget.column.hiddenCount,
              onTap: widget.onShowAll,
            ),
        ],
      ),
    );
    // Keep the grid mounted so it can animate the first card to arrive.
    return Stack(
      fit: StackFit.expand,
      children: [
        cards,
        if (widget.column.notes.isEmpty)
          IgnorePointer(child: _EmptyColumn(column: widget.column)),
      ],
    );
  }
}

/// Compose a note already filed in [stageId] (null for Unassigned).
///
/// Mirrors how the home screen composes into a label view: the draft is filed
/// from birth rather than created loose and moved afterwards.
Future<void> addCardToStage(BuildContext context, String? stageId) {
  return openNoteEditor(
    context,
    stageId: stageId,
    openedFromBoard: true,
    openFullscreen: () => Navigator.of(context).push(
      NoteZoomRoute(
        builder: (_) => EditorScreen(stageId: stageId, openedFromBoard: true),
      ),
    ),
  );
}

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
