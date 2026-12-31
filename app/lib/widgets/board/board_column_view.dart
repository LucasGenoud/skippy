import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/l10n.dart';
import '../../models/note.dart';
import '../../screens/editor_screen.dart';
import '../../state/board_layout.dart';
import '../../state/notes_store.dart';
import '../../state/settings_store.dart';
import '../../theme.dart';
import '../../util/motion.dart';
import '../animated_swap.dart';
import '../form_dialog.dart';
import '../masonry.dart';
import '../note_card.dart';
import '../note_zoom.dart';
import '../rolling_count.dart';
import 'stage_editor.dart';

part 'board_column_parts.dart';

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
