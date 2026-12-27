import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/l10n.dart';
import '../../models/note.dart';
import '../../state/board_layout.dart';
import '../../state/notes_store.dart';
import '../../state/settings_store.dart';
import '../../theme.dart';
import '../../util/motion.dart';
import '../../util/search_query.dart';
import '../empty_state.dart';
import '../rolling_count.dart';
import '../screen_width.dart';
import '../staggered_entrance.dart';
import 'board_column_view.dart';
import 'stage_editor.dart';

/// The board: one column per stage, plus Unassigned.
///
/// Two containers over one column widget. Wide screens scroll the columns
/// horizontally and show them side by side; phones page through them one at a
/// time behind a strip of column names, because a row of 300px columns on a
/// 375px screen is a worse grid rather than a board.
class BoardView extends StatefulWidget {
  /// The active search query, forwarded to cards for match highlighting.
  final String query;

  /// Note ids the server ranked for a semantic search, or null when the board
  /// is filtering by keyword. Only these cards stay on the board.
  final Set<String>? rankedIds;

  /// Selection state, owned by the home screen so the top bar's action row
  /// works the same here as it does over the grid.
  final bool selectionMode;
  final Set<String> selectedIds;
  final void Function(String noteId, bool selected)? onSelectionChanged;

  /// Selects a column's cards, or deselects them when all already are.
  final void Function(List<Note> notes)? onToggleColumnSelection;

  /// Called once a drop has filed the selection off the board (archive,
  /// trash), so the screen can leave selection.
  final VoidCallback? onSelectionFiled;

  const BoardView({
    super.key,
    this.query = '',
    this.rankedIds,
    this.selectionMode = false,
    this.selectedIds = const {},
    this.onSelectionChanged,
    this.onToggleColumnSelection,
    this.onSelectionFiled,
  });

  /// Below this the board pages instead of laying columns side by side. Matches
  /// the breakpoint the rest of the app uses for its phone layout.
  static const double pagedBreakpoint = kWideBreakpoint;

  static const double _columnWidth = 300;
  static const double _collapsedColumnWidth = 52;

  @override
  State<BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<BoardView> {
  /// Whether the Unassigned column is showing everything rather than its
  /// capped preview. Resets when the board is left, which is the point: the
  /// cap is about what you open onto.
  bool _showAllUnassigned = false;

  /// Columns do not fill the page: the neighbours peek in at either edge, so
  /// a phone shows that a board *has* columns rather than presenting one list
  /// at a time. It also puts the next column within drag reach.
  final _pageController = PageController(viewportFraction: 0.86);

  /// Horizontal scroll of the whole board on wide screens; also what the edge
  /// zones drive while a card is being carried.
  final _boardController = ScrollController();
  final _collapsedStageIds = <String?>{};
  final _droppedIds = <String>{};
  int _page = 0;

  /// Columns built in the board's first frame cascade in from below;
  /// any built later (scrolled to, added) appear in place.
  EntranceFrom _entrance = EntranceFrom.below;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _entrance = EntranceFrom.none,
    );
  }

  /// [child], the board's [index]th slot, cascading in on the first frame.
  Widget _entering(int index, Widget child) =>
      StaggeredEntrance(index: index, from: _entrance, child: child);

  @override
  void dispose() {
    _pageController.dispose();
    _boardController.dispose();
    super.dispose();
  }

  /// The free text of [BoardView.query], for match highlighting; the
  /// operators in it filter the board rather than tint words in a card.
  String get _highlight => parseSearchQuery(widget.query).text;

  Widget _column(
    BoardColumn column, {
    required bool dragEnabled,
    bool showHeader = true,
    bool collapsed = false,
    VoidCallback? onToggleCollapsed,
  }) => BoardColumnView(
    column: column,
    query: _highlight,
    dragEnabled: dragEnabled,
    droppedIds: _droppedIds,
    onDropCards: _recordDrop,
    onShowAll: column.isUnassigned ? _showAll : null,
    selectionMode: widget.selectionMode,
    selectedIds: widget.selectedIds,
    onSelectionChanged: widget.onSelectionChanged,
    onToggleColumnSelection: widget.onToggleColumnSelection,
    showHeader: showHeader,
    collapsed: collapsed,
    onToggleCollapsed: onToggleCollapsed,
  );

  @override
  Widget build(BuildContext context) {
    final notes = context.select<NotesStore, List<Note>>(
      (store) => store.displayNotesInActiveWorkspace,
    );
    context.select<NotesStore, int>(
      (store) => Object.hash(
        store.activeWorkspaceId,
        store.activeCollection?.id,
        store.sortMode,
        Object.hashAll(store.workspaces),
        Object.hashAll(store.stages),
        Object.hashAll(store.labels),
      ),
    );
    final store = context.read<NotesStore>();
    final exits = context.select<SettingsStore, Set<String>>(
      (settings) => settings.boardExitsFor(store.activeCollection?.id),
    );
    final board = buildBoard(
      notes: notes,
      stages: store.stages,
      scope: store.collectionScope,
      query: widget.query,
      labels: store.labels,
      currentUserId: store.currentUserId,
      sortMode: store.sortMode,
      showAllUnassigned: _showAllUnassigned,
      rankedIds: widget.rankedIds,
    );

    if (board.hasNoStages && exits.isEmpty) {
      return _NoStagesYet(hasNotes: !board.isEmpty);
    }

    final paged = !ScreenWidth.isAtLeast(context, BoardView.pagedBreakpoint);
    final dragEnabled = store.sortMode == SortMode.custom;
    return paged
        ? _buildPaged(board, dragEnabled: dragEnabled, exits: exits)
        : _buildColumns(board, dragEnabled: dragEnabled, exits: exits);
  }

  void _showAll() => setState(() => _showAllUnassigned = true);

  void _toggleCollapsed(String? stageId) => setState(() {
    if (!_collapsedStageIds.add(stageId)) _collapsedStageIds.remove(stageId);
  });

  /// A card carried up from the page below and dropped on a stage chip. This
  /// is the phone's move gesture: short travel, and no page turns under the
  /// finger the way dragging across a `PageView` would.
  void _dropOnStage(String noteId, BoardColumn column) {
    final store = context.read<NotesStore>();
    final ids = _draggedIds(noteId);
    _recordDrop(ids);
    for (final id in ids) {
      store.setNoteStage(id, column.stage?.id);
    }
  }

  bool _canDropOnStage(String noteId, BoardColumn column) {
    final store = context.read<NotesStore>();
    final ids = widget.selectedIds.contains(noteId)
        ? widget.selectedIds
        : {noteId};
    return ids.any((id) => store.noteById(id)?.stageId != column.stage?.id);
  }

  Set<String> _draggedIds(String noteId) =>
      widget.selectedIds.contains(noteId) ? widget.selectedIds : {noteId};

  void _recordDrop(Iterable<String> ids) {
    _droppedIds.addAll(ids);
    WidgetsBinding.instance.addPostFrameCallback((_) => _droppedIds.clear());
  }

  bool _canDropOnAction(String noteId, bool trash) {
    final store = context.read<NotesStore>();
    return _draggedIds(noteId).every((id) {
      final note = store.noteById(id);
      return note != null &&
          !note.archived &&
          !note.trashed &&
          (!trash || store.canTrash(id));
    });
  }

  bool _dropOnAction(String noteId, bool trash) {
    if (!_canDropOnAction(noteId, trash)) return false;
    final store = context.read<NotesStore>();
    final ids = _draggedIds(noteId);
    _recordDrop(ids);
    for (final id in ids) {
      if (trash) {
        store.moveToTrash(id);
      } else {
        store.setArchived(id, true);
      }
    }
    if (widget.selectedIds.contains(noteId)) {
      widget.onSelectionFiled?.call();
    }
    return true;
  }

  Widget _buildColumns(
    Board board, {
    required bool dragEnabled,
    required Set<String> exits,
  }) {
    final actions = [
      if (exits.contains('archive')) false,
      if (exits.contains('trash')) true,
    ];
    return Stack(
      children: [
        Positioned.fill(
          child: ListView.builder(
            controller: _boardController,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            // The exits follow the stage columns, then the add-column tile.
            // Both exits share one slot, stacked, so they read as a pair of
            // destinations rather than two more columns.
            itemCount: board.columns.length + (actions.isEmpty ? 0 : 1) + 1,
            itemBuilder: (context, index) {
              if (index == board.columns.length && actions.isNotEmpty) {
                return _entering(
                  index,
                  Container(
                    width: 180,
                    margin: const EdgeInsets.only(right: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, trash) in actions.indexed) ...[
                          if (i > 0) const SizedBox(height: kSpaceMd),
                          Expanded(
                            child: _BoardActionTarget(
                              trash: trash,
                              onWillDrop: (id) => _canDropOnAction(id, trash),
                              onDrop: (id) => _dropOnAction(id, trash),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }
              if (index >= board.columns.length) {
                return _entering(index, const _AddColumnTile());
              }
              final column = board.columns[index];
              final collapsed = _collapsedStageIds.contains(column.stage?.id);
              return _entering(
                index,
                AnimatedContainer(
                  width: collapsed
                      ? BoardView._collapsedColumnWidth
                      : BoardView._columnWidth,
                  duration: Motion.reduced(context)
                      ? Duration.zero
                      : Motion.base,
                  curve: Motion.standard,
                  margin: const EdgeInsets.only(right: 12),
                  child: _column(
                    column,
                    dragEnabled: dragEnabled,
                    collapsed: collapsed,
                    onToggleCollapsed: () => _toggleCollapsed(column.stage?.id),
                  ),
                ),
              );
            },
          ),
        ),
        // Carrying a card to a column that is off-screen needs the board to
        // move under it. These two strips do that while a card hovers them.
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          child: _EdgeScrollZone(
            controller: _boardController,
            towardsStart: true,
          ),
        ),
        Positioned(
          right: 0,
          top: 0,
          bottom: 0,
          child: _EdgeScrollZone(
            controller: _boardController,
            towardsStart: false,
          ),
        ),
      ],
    );
  }

  Widget _buildPaged(
    Board board, {
    required bool dragEnabled,
    required Set<String> exits,
  }) {
    // A stage deleted while the board is open can leave the controller past
    // the end; clamp rather than page into nothing.
    final page = _page.clamp(0, board.columns.length - 1);
    return Column(
      children: [
        _StageStrip(
          columns: board.columns,
          current: page,
          onSelect: (index) => _pageController.animateToPage(
            index,
            duration: Motion.base,
            curve: Motion.standard,
          ),
          onWillDrop: _canDropOnStage,
          onDrop: _dropOnStage,
          onWillDropAction: _canDropOnAction,
          onDropAction: _dropOnAction,
          actions: [
            if (exits.contains('archive')) false,
            if (exits.contains('trash')) true,
          ],
        ),
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            itemCount: board.columns.length,
            onPageChanged: (index) => setState(() => _page = index),
            itemBuilder: (context, index) {
              final column = board.columns[index];
              // The column draws its own trough, so the page reads as one
              // column of the board rather than as the whole of it.
              return _entering(
                index,
                Container(
                  margin: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                  child: _column(
                    column,
                    dragEnabled:
                        dragEnabled, // The strip above already names the column and counts it.
                    showHeader: false,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// The stage columns' tail on wide screens: opens the column editor.
///
/// Sits where the next column would go, which is where you reach for it. Drawn
/// at half the fill of a real column so it reads as an invitation and not as a
/// column holding nothing.
class _AddColumnTile extends StatelessWidget {
  const _AddColumnTile();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: BoardView._columnWidth,
      margin: const EdgeInsets.only(right: 12),
      child: InkWell(
        onTap: () => EditStagesDialog.show(context),
        borderRadius: kBorderRadius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            // A half-strength trough: a column that isn't there yet. At full
            // strength it would read as an empty column, and with no fill at
            // all it disappeared next to the filled ones.
            color: boardColumnColor(scheme).withValues(alpha: 0.5),
            borderRadius: kBorderRadius,
            border: Border.all(color: boardColumnBorderColor(scheme)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add, size: 18, color: scheme.onSurfaceVariant),
              const SizedBox(width: kSpaceSm),
              Text(
                L10n.current.addColumn,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Board exits are drop targets, not stages: archiving or trashing a card
/// keeps its stage so restoring it puts it back in the same column.
class _BoardActionTarget extends StatefulWidget {
  final bool trash;
  final bool compact;
  final bool Function(String noteId) onWillDrop;
  final bool Function(String noteId) onDrop;

  const _BoardActionTarget({
    required this.trash,
    required this.onWillDrop,
    required this.onDrop,
    this.compact = false,
  });

  @override
  State<_BoardActionTarget> createState() => _BoardActionTargetState();
}

class _BoardActionTargetState extends State<_BoardActionTarget>
    with SingleTickerProviderStateMixin {
  late final _confirmation = AnimationController(
    vsync: this,
    duration: Motion.base,
  );
  late final _scale = _confirmation.drive(
    TweenSequence([
      TweenSequenceItem(
        tween: Tween(
          begin: 1.0,
          end: 0.78,
        ).chain(CurveTween(curve: Motion.standard)),
        weight: 35,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 0.78,
          end: 1.0,
        ).chain(CurveTween(curve: Motion.standard)),
        weight: 65,
      ),
    ]),
  );

  @override
  void dispose() {
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = Motion.reduced(context);
    final trash = widget.trash;
    final compact = widget.compact;
    final scheme = Theme.of(context).colorScheme;
    final title = trash ? L10n.current.trash : L10n.current.archive;
    final icon = ScaleTransition(
      scale: _scale,
      child: Icon(
        trash ? Icons.delete_outline : Icons.archive_outlined,
        size: compact ? 16 : 32,
        color: compact ? null : scheme.onSurfaceVariant,
      ),
    );
    return DragTarget<String>(
      onWillAcceptWithDetails: (details) => widget.onWillDrop(details.data),
      onAcceptWithDetails: (details) {
        if (widget.onDrop(details.data) && !reduced) {
          _confirmation.forward(from: 0);
        }
      },
      builder: (context, candidate, _) {
        final active = candidate.isNotEmpty;
        // Trash lights up red: the drop is destructive, and the same cue the
        // sidebar's Trash row gives.
        final activeFill = trash
            ? scheme.errorContainer
            : scheme.primaryContainer;
        final activeBorder = trash ? scheme.error : scheme.primary;
        return AnimatedContainer(
          duration: reduced ? Duration.zero : Motion.fast,
          curve: Motion.standard,
          height: compact ? 32 : null,
          padding: compact
              ? const EdgeInsets.symmetric(horizontal: 12)
              : const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: active ? activeFill : boardColumnColor(scheme),
            borderRadius: kBorderRadius,
            border: Border.all(
              color: active ? activeBorder : boardColumnBorderColor(scheme),
            ),
          ),
          child: compact
              ? Row(
                  children: [
                    icon,
                    const SizedBox(width: kSpaceInline),
                    Text(title),
                  ],
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    icon,
                    const SizedBox(height: kSpaceMd),
                    Text(title, style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: kSpaceXs),
                    Text(
                      L10n.current.dropNotesHere,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}

/// A thin strip at the board's edge that scrolls it while a dragged card
/// hovers there, so a column off the side of the screen is still reachable.
///
/// A `DragTarget` that never accepts: it only wants to know a card is over it.
/// `onMove` stops firing when the pointer holds still, so the scrolling is
/// driven by a timer between enter and leave rather than by pointer samples.
class _EdgeScrollZone extends StatefulWidget {
  final ScrollController controller;

  /// Which way to travel: towards the board's start (left) or its end.
  final bool towardsStart;

  const _EdgeScrollZone({required this.controller, required this.towardsStart});

  static const double width = 56;
  static const double _pixelsPerTick = 14;

  @override
  State<_EdgeScrollZone> createState() => _EdgeScrollZoneState();
}

class _EdgeScrollZoneState extends State<_EdgeScrollZone> {
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 16), (_) {
      final position = widget.controller.position;
      final delta = widget.towardsStart
          ? -_EdgeScrollZone._pixelsPerTick
          : _EdgeScrollZone._pixelsPerTick;
      final next = (position.pixels + delta).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      if (next == position.pixels) return;
      widget.controller.jumpTo(next);
    });
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  Widget build(BuildContext context) {
    return DragTarget<String>(
      // Never accepts: a drop here should fall through to whatever column has
      // scrolled under the pointer, not vanish into the edge.
      onWillAcceptWithDetails: (_) => false,
      onMove: (_) {
        if (_timer == null && widget.controller.hasClients) _start();
      },
      onLeave: (_) => _stop(),
      builder: (context, _, _) => const SizedBox(width: _EdgeScrollZone.width),
    );
  }
}

/// The phone board's column switcher: names and counts, scrollable, current
/// one highlighted. Doubles as the header the paged columns leave out, and as
/// the phone's drop target, a card is carried up to a chip rather than across
/// pages, so nothing has to turn under the finger.
class _StageStrip extends StatefulWidget {
  final List<BoardColumn> columns;
  final int current;
  final ValueChanged<int> onSelect;

  /// Whether [noteId] may be dropped on [column], false for the column it is
  /// already in, so the chip does not light up for a no-op.
  final bool Function(String noteId, BoardColumn column)? onWillDrop;

  /// A card was carried up from the page below and dropped on a chip.
  final void Function(String noteId, BoardColumn column)? onDrop;
  final bool Function(String noteId, bool trash) onWillDropAction;
  final bool Function(String noteId, bool trash) onDropAction;
  final List<bool> actions;

  const _StageStrip({
    required this.columns,
    required this.current,
    required this.onSelect,
    this.onWillDrop,
    this.onDrop,
    required this.onWillDropAction,
    required this.onDropAction,
    required this.actions,
  });

  @override
  State<_StageStrip> createState() => _StageStripState();
}

class _StageStripState extends State<_StageStrip> {
  final _controller = ScrollController();
  final Map<int, GlobalKey> _chipKeys = {};

  @override
  void didUpdateWidget(_StageStrip old) {
    super.didUpdateWidget(old);
    if (old.current != widget.current) _revealCurrent();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Keep the open column's chip on screen. Without this a chip can sit past
  /// the right edge, which is not merely awkward to tap, it is unreachable as
  /// a drop target, because you cannot scroll the strip while holding a card.
  void _revealCurrent() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      final chip = _chipKeys[widget.current]?.currentContext;
      if (chip == null) return;
      Scrollable.ensureVisible(
        chip,
        alignment: 0.5,
        duration: Motion.base,
        curve: Motion.standard,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    // Every chip is built, not just the visible ones: a board has a handful of
    // columns, and [Scrollable.ensureVisible] can only reach a chip that
    // exists, which is exactly the off-screen one it is needed for.
    return SizedBox(
      height: 44,
      child: SingleChildScrollView(
        controller: _controller,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: kSpaceMd,
          vertical: kSpaceInline,
        ),
        child: Row(
          children: [
            for (final (index, column) in widget.columns.indexed)
              Padding(
                key: _chipKeys.putIfAbsent(index, GlobalKey.new),
                padding: const EdgeInsets.only(right: 8),
                child: DragTarget<String>(
                  onWillAcceptWithDetails: (details) =>
                      widget.onWillDrop?.call(details.data, column) ?? false,
                  onAcceptWithDetails: (details) =>
                      widget.onDrop?.call(details.data, column),
                  builder: (context, candidate, _) => _StageChip(
                    column: column,
                    selected: index == widget.current,
                    hovered: candidate.isNotEmpty,
                    onTap: () => widget.onSelect(index),
                  ),
                ),
              ),
            // The board exits follow the stages; Add column comes last.
            for (final trash in widget.actions)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: _BoardActionTarget(
                  trash: trash,
                  compact: true,
                  onWillDrop: (id) => widget.onWillDropAction(id, trash),
                  onDrop: (id) => widget.onDropAction(id, trash),
                ),
              ),
            const _AddColumnChip(),
          ],
        ),
      ),
    );
  }
}

/// The chip after the stage columns: opens the column editor.
class _AddColumnChip extends StatelessWidget {
  const _AddColumnChip();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: () => EditStagesDialog.show(context),
      borderRadius: kBorderRadius,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          borderRadius: kBorderRadius,
          border: Border.all(color: hairlineColor(scheme)),
        ),
        child: Row(
          children: [
            Icon(Icons.add, size: 16, color: scheme.onSurfaceVariant),
            const SizedBox(width: kSpaceInline),
            Text(
              L10n.current.addColumn,
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// One column's chip in the phone strip: a navigation control and, while a
/// card is in the air, a drop target.
class _StageChip extends StatelessWidget {
  final BoardColumn column;
  final bool selected;
  final bool hovered;
  final VoidCallback onTap;

  const _StageChip({
    required this.column,
    required this.selected,
    required this.hovered,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent =
        PaletteEntry.hexToColor(column.stage?.color) ?? scheme.onSurfaceVariant;
    return InkWell(
      onTap: onTap,
      borderRadius: kBorderRadius,
      // Both of this chip's states are worth easing: switching columns walks
      // the fill along the strip, and a card coming over it lights it up as a
      // drop target while the finger is still moving.
      child: AnimatedContainer(
        duration: Motion.fast,
        curve: Motion.standard,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: hovered
              ? scheme.primaryContainer
              : selected
              ? scheme.secondaryContainer
              : Colors.transparent,
          borderRadius: kBorderRadius,
          border: Border.all(
            color: hovered
                ? scheme.primary
                : selected
                ? Colors.transparent
                : hairlineColor(scheme),
            width: hovered ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
            ),
            const SizedBox(width: kSpaceSm),
            AnimatedDefaultTextStyle(
              duration: Motion.fast,
              curve: Motion.standard,
              style:
                  Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: selected
                        ? scheme.onSecondaryContainer
                        : scheme.onSurfaceVariant,
                  ) ??
                  const TextStyle(),
              child: Text(column.title),
            ),
            const SizedBox(width: kSpaceInline),
            RollingCount(
              count: column.totalCount,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown when the workspace has no columns: the board exists but has never
/// been set up, which is a different thing from an empty board.
class _NoStagesYet extends StatelessWidget {
  final bool hasNotes;

  const _NoStagesYet({required this.hasNotes});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Expanded(
          child: EmptyState(
            icon: Icons.view_kanban_outlined,
            message: L10n.current.addColumnsToBuild,
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 48),
          child: FilledButton.icon(
            onPressed: () => EditStagesDialog.show(context),
            icon: const Icon(Icons.add),
            label: Text(L10n.current.addAColumn),
          ),
        ),
      ],
    );
  }
}
