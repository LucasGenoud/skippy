import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderSliver;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../models/note.dart';
import '../theme.dart';
import '../util/motion.dart';
import '../util/platform.dart';
import 'measure_size.dart';

part 'masonry_tiles.dart';

/// How long a finger rests on a card before it lifts for dragging: a gesture
/// threshold, not a transition.
const Duration _kLongPressLift = Duration(milliseconds: 220);
const double _cardEntranceDistance = 10;

/// The result of one drag reorder.
///
/// The layout owns these gesture facts; consumers should not have to infer the
/// dragged item from two lists, which is ambiguous for adjacent moves. Whether
/// an ancestor [DragTarget] accepted the drop is included so each consumer can
/// decide whether the reorder or the target action owns the gesture.
@immutable
class MasonryReorder {
  final String draggedId;
  final int fromIndex;
  final int toIndex;
  final List<String> orderedIds;
  final bool acceptedByTarget;

  MasonryReorder({
    required this.draggedId,
    required this.fromIndex,
    required this.toIndex,
    required Iterable<String> orderedIds,
    required this.acceptedByTarget,
  }) : orderedIds = List<String>.unmodifiable(orderedIds);
}

/// Card heights measured by earlier grids, shared by the grids one screen
/// builds over time.
///
/// A grid starts by guessing every card's height and moves the cards once
/// they are measured. A grid built again for notes already measured (another
/// collection and back, another view) reads them here instead, so it lays
/// out right on its first frame. A height recorded at another width, or for
/// a note that has changed since, is only a better guess: the card is
/// measured anyway and corrects it.
class MasonryHeights {
  final Map<String, ({double width, double height})> _byId = {};

  double? _heightOf(String id, double width) {
    final known = _byId[id];
    return known != null && known.width == width ? known.height : null;
  }

  void _record(String id, Size size) =>
      _byId[id] = (width: size.width, height: size.height);
}

/// Lets a card that leaves one grid and joins another in the same frame fly
/// from where it was to where it lands, instead of fading out of one and in to
/// the other: a note pinned rises from Others into Pinned, a card moved to
/// another board column crosses to it. Share one between the grids.
///
/// ```text
///   frame 1   grid A: card leaving, recorded with its rect on screen
///             grid B: card arriving, recorded, still invisible
///   after     paired by note id: A drops its copy, B starts the card at
///             A's rect and springs it to its slot
/// ```
class MasonryHandoff {
  final Map<String, ({Rect rect, VoidCallback release})> _leaving = {};
  final Map<String, ValueChanged<Rect>> _arriving = {};
  bool _pairing = false;

  void _leave(String id, Rect rect, VoidCallback release) {
    _leaving[id] = (rect: rect, release: release);
    _schedulePairing();
  }

  void _arrive(String id, ValueChanged<Rect> land) {
    _arriving[id] = land;
    _schedulePairing();
  }

  /// Pairs once every grid has built this frame, whichever built first.
  void _schedulePairing() {
    if (_pairing) {
      return;
    }
    _pairing = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _pairing = false;
      for (final MapEntry(key: id, value: land) in _arriving.entries) {
        final leaving = _leaving[id];
        if (leaving == null) {
          continue;
        }
        leaving.release();
        land(leaving.rect);
      }
      _leaving.clear();
      _arriving.clear();
    });
  }
}

/// What the masonry should do with its temporary order after the callback.
enum MasonryReorderDecision { keep, restore }

/// Persists or otherwise accepts a reorder.
///
/// Return [MasonryReorderDecision.keep] after accepting the reorder. Return
/// [MasonryReorderDecision.restore] when another target owns the gesture or the
/// reorder is stale/invalid; the masonry then restores the order supplied
/// through [AnimatedMasonry.notes].
typedef MasonryReorderCallback =
    MasonryReorderDecision Function(MasonryReorder reorder);

/// Asks the enclosing [AnimatedMasonry] to paint one tile above the others.
///
/// Tiles are absolutely positioned siblings in a Stack, so a card that moves
/// out of its own slot under a finger — a swipe — slides *under* whichever
/// neighbour the packer happened to place after it, and over the ones it
/// placed before: the same gesture would look different in each column. A tile
/// dispatches this while it is off its slot, and again with [raised] false
/// once it has settled back.
class MasonryRaiseTileNotification extends Notification {
  final String noteId;
  final bool raised;

  const MasonryRaiseTileNotification(this.noteId, {required this.raised});
}

/// A masonry grid where every layout change animates.
///
/// Tiles are absolutely positioned in a Stack; their heights are measured
/// after layout, and any reflow (reorder, edit, insert, column change) glides
/// tiles to their new spots with [AnimatedPositioned]. Long-pressing a tile
/// lifts it into a drag; the remaining tiles flow around the pointer in real
/// time and the grid auto-scrolls near the viewport edges.
///
/// Positions are recomputed for the full item set, but only cards near the
/// viewport are mounted. Unseen cards use an estimated height until measured.
class AnimatedMasonry extends StatefulWidget {
  final List<Note> notes;
  final int columns;
  final double spacing;

  /// Position of this grid's first card in the view's entrance sequence.
  final int? entranceOffset;
  final Widget Function(BuildContext context, Note note) itemBuilder;

  /// Everything [itemBuilder] reads besides the note itself, per card.
  ///
  /// [itemBuilder] is a closure rebuilt with its parent, so it is never equal
  /// to the previous one and cannot say whether it would still produce the
  /// same card. Left null, the tile cache is therefore dropped on *every*
  /// parent rebuild, which is always correct but can be very wasteful: the
  /// parent rebuilds for reasons that have nothing to do with the cards, and
  /// the grid in particular is built inside a `LayoutBuilder`, so the keyboard
  /// sliding up (which changes the available height, never the width) re-ran
  /// it on every frame of the animation and rebuilt every card with it.
  ///
  /// Return the state the builder closes over (selection, query) for [note].
  /// A selection change then rebuilds only cards whose own key changed.
  final Object? Function(Note note)? itemBuildKey;

  final bool dragEnabled;

  /// When set, only these notes can start a drag.
  final Set<String>? draggableIds;

  /// Selected notes that reorder together inside this masonry. Other views
  /// can allow multi-card drops without changing their own ordering policy.
  final Set<String> reorderGroupIds;

  /// A short label shown on the floating drag preview.
  final String? dragFeedbackLabel;
  final MasonryReorderCallback? onReorder;

  /// Touch long presses that end without movement select this note; moving
  /// after the hold keeps the existing reorder behavior.
  final ValueChanged<String>? onStationaryLongPress;

  /// Cards whose drag already provided the visual feedback for moving.
  final Set<String> skipPresenceIds;

  /// The page-level scroll controller, used for edge auto-scroll while
  /// dragging.
  final ScrollController? scrollController;

  /// Where a card carried in from outside is about to land, or null when
  /// nothing is hovering.
  ///
  /// The grid holds a slot open at this index and marks it, so a drop from
  /// another column can promise a place rather than an unspecified arrival.
  /// Pair it with [insertionIndexAt], which reads a pointer back into one of
  /// these indices. Reordering *within* the grid does not use this, a lifted
  /// tile is already in [notes] and reflows on its own.
  final int? incomingIndex;

  /// Heights to start from and to record into; see [MasonryHeights].
  final MasonryHeights? heights;

  /// Shared with the grids a card can move to; see [MasonryHandoff].
  final MasonryHandoff? handoff;

  const AnimatedMasonry({
    super.key,
    required this.notes,
    required this.columns,
    required this.itemBuilder,
    this.itemBuildKey,
    this.spacing = 8,
    this.entranceOffset,
    this.dragEnabled = true,
    this.draggableIds,
    this.reorderGroupIds = const {},
    this.dragFeedbackLabel,
    this.onReorder,
    this.onStationaryLongPress,
    this.skipPresenceIds = const {},
    this.scrollController,
    this.incomingIndex,
    this.heights,
    this.handoff,
  });

  @override
  State<AnimatedMasonry> createState() => AnimatedMasonryState();
}

class _Slot {
  final double x;
  final double y;
  final double width;
  const _Slot(this.x, this.y, this.width);
}

class _Layout {
  final Map<String, _Slot> slots;
  final double columnWidth;
  final double totalHeight;

  /// The slot held open for an incoming card, or null when none is hovering.
  final Rect? incomingSlot;

  const _Layout(
    this.slots,
    this.columnWidth,
    this.totalHeight, [
    this.incomingSlot,
  ]);
}

class AnimatedMasonryState extends State<AnimatedMasonry>
    with TickerProviderStateMixin {
  static const double _estimatedHeight = 120;
  static const int _buildBatchSize = 20;

  /// How many off-screen cards in the margin around the viewport join per
  /// frame; see [_cardsToBuild].
  static const int _marginBatchSize = 3;
  static const _entranceStep = Duration(milliseconds: 24);
  static const _entranceCap = Duration(milliseconds: 168);
  static const _entranceShift = Offset(0, _cardEntranceDistance);

  /// How long the pointer has to stay on one target before the grid reflows
  /// around it. Sweeping across a large grid would otherwise re-lay out every
  /// card passed on the way.
  static const Duration _reorderSettle = Duration(milliseconds: 50);

  /// How tall a slot held open for an incoming card is. The card's own height
  /// is unknowable while it belongs to somewhere else, so this is a stand-in
  /// big enough to read as a card-shaped opening.
  static const double _incomingSlotHeight = 72;

  final Map<String, double> _heights = {};

  /// Cards placed by a height from [AnimatedMasonry.heights] that they have
  /// not yet confirmed by measuring themselves here.
  final Set<String> _seeded = {};

  /// Until the cards this grid opened with have measured themselves. Their
  /// first frame stood on guesses nobody watched settle, so correcting those
  /// is not a move; a card joining a grid already shown is, and its
  /// neighbours glide out of its way.
  bool _opening = true;
  final _entranceRanks = <String, int>{};
  AnimationController? _entrance;
  List<String> _orderIds = [];
  int _unscrolledCount = 0;
  bool _batchScheduled = false;
  Set<String> _visibleIds = const {};
  Rect? _viewportBounds;
  bool _viewportScheduled = false;
  String? _draggingId;
  Set<String> _draggingIds = const {};
  List<String>? _dragStartOrder;

  /// The tile that asked to paint last; see [MasonryRaiseTileNotification].
  String? _raisedId;

  /// Cards that left [AnimatedMasonry.notes] and are fading out where they
  /// last stood. They no longer take part in the layout, so the rest of the
  /// grid closes the gap while they go.
  final Map<String, ({Note note, _Slot slot})> _departing = {};

  /// Cards that joined [AnimatedMasonry.notes] since the last frame. Only a
  /// tile mounting in that frame fades in, so one mounted later by scrolling
  /// or progressive loading shows at once.
  final Set<String> _arriving = {};

  /// Cards handed over from another grid this frame, at the offset in this
  /// grid they start their flight from; see [MasonryHandoff].
  final Map<String, Offset> _landing = {};

  /// Handed-over cards still flying, painted above the cards they pass.
  final Set<String> _flying = {};

  /// A card let go this frame, which flies home from where its lifted copy
  /// was and settles from that copy's lift into a resting card.
  String? _released;

  // Tile widgets, kept between our own rebuilds. A note card is expensive to
  // build (markdown, linkified spans, image resolution, an OpenContainer
  // each), while a reorder changes where cards go, not what they are, so the
  // same widget instances are handed back and the framework skips their
  // subtrees outright (`Element.updateChild` short-circuits on an identical
  // widget). Dragging is exactly this case: the grid setStates on every step
  // and nothing about the cards themselves has changed.
  //
  // A changed note or per-card build key drops just that card. Without a key,
  // every parent rebuild drops the cache because the builder may have changed.
  final Map<String, Widget> _tiles = {};
  final Map<String, Note> _tileNotes = {};
  final Map<String, Object?> _tileKeys = {};

  Widget _tileFor(Note note) {
    final cached = _tiles[note.id];
    final key = widget.itemBuildKey?.call(note);
    if (cached != null &&
        identical(_tileNotes[note.id], note) &&
        _tileKeys[note.id] == key) {
      return cached;
    }
    final built = widget.itemBuilder(context, note);
    _tiles[note.id] = built;
    _tileNotes[note.id] = note;
    _tileKeys[note.id] = key;
    return built;
  }

  /// Whether the user actually moved anything during this drag. Guards
  /// against committing order changes that came from elsewhere (e.g. a
  /// collaborator's update merged mid-drag).
  bool _dragChangedOrder = false;
  bool _dragMoved = false;

  // Skip the glide animation for one frame after geometry changes (initial
  // build, window resize, column count change) so tiles snap instead of
  // melting across the screen.
  double _lastWidth = -1;
  int _lastColumns = -1;
  bool _snapFrame = true;

  Offset? _lastGlobalDragPoint;
  Timer? _reorderTimer;
  List<String>? _pendingOrder;
  late final Ticker _autoScrollTicker;
  Duration _lastTick = Duration.zero;

  @override
  void initState() {
    super.initState();
    _orderIds = [for (final n in widget.notes) n.id];
    if (widget.entranceOffset case final int offset) {
      for (var i = 0; i < _orderIds.length; i++) {
        _entranceRanks[_orderIds[i]] = offset + i;
      }
    }
    _unscrolledCount = math.min(_buildBatchSize, _orderIds.length);
    // The first frame lays the cards out on guesses and they measure
    // themselves after it; the frame after that places them. Registered
    // from the first post-frame pass, so it runs after that second frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _opening = false);
    });
    widget.scrollController?.addListener(_onScroll);
    _autoScrollTicker = createTicker(_onAutoScrollTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = Motion.reduced(context);
    if (_entrance == null && _entranceRanks.isNotEmpty) {
      final duration = Motion.swapLead + _entranceCap + Motion.fast;
      _entrance = AnimationController(
        vsync: this,
        duration: duration,
        value: reduced ? 1 : 0,
      )..forward();
    } else if (reduced && _entrance?.isAnimating == true) {
      _entrance!.value = 1;
    }
  }

  @override
  void dispose() {
    widget.scrollController?.removeListener(_onScroll);
    _reorderTimer?.cancel();
    _autoScrollTicker.dispose();
    _entrance?.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(AnimatedMasonry oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController?.removeListener(_onScroll);
      widget.scrollController?.addListener(_onScroll);
      _viewportBounds = null;
    }
    final ids = [for (final n in widget.notes) n.id];
    _trackPresence(oldWidget, ids);
    if (_draggingId == null) {
      _orderIds = ids;
    } else {
      // Keep the in-progress drag order; just add/remove what changed.
      final incoming = ids.toSet();
      final existing = _orderIds.toSet();
      _orderIds = [
        for (final id in _orderIds)
          if (incoming.contains(id)) id,
        for (final id in ids)
          if (!existing.contains(id)) id,
      ];
    }
    final live = {...ids, ..._departing.keys};
    _unscrolledCount = math.min(
      math.max(_unscrolledCount, math.min(_buildBatchSize, ids.length)),
      ids.length,
    );
    _heights.removeWhere((id, _) => !live.contains(id));
    _seeded.removeWhere((id) => !live.contains(id));
    // The usual way a raised tile ends is the note leaving the view, which is
    // exactly what it was swiped off the grid for.
    if (_raisedId != null && !ids.contains(_raisedId)) {
      _raisedId = null;
    }
    // With per-card keys, [_tileFor] decides which survivors changed. No key
    // means the builder may have changed arbitrarily, so drop them all.
    if (widget.itemBuildKey == null) {
      _tiles.clear();
      _tileNotes.clear();
      _tileKeys.clear();
    } else {
      _tiles.removeWhere((id, _) => !live.contains(id));
      _tileNotes.removeWhere((id, _) => !live.contains(id));
      _tileKeys.removeWhere((id, _) => !live.contains(id));
    }
    _invalidateLayout();
  }

  // The packed layout only changes when the order, the heights, or the
  // geometry do, not when a finger moves. Dragging asks for it on every
  // pointer sample, so hand back the last one instead of rebuilding the slot
  // map dozens of times a second.
  _Layout? _layout;
  double _layoutWidth = -1;

  void _invalidateLayout() => _layout = null;

  _Layout _computeLayout(double maxWidth) {
    final cached = _layout;
    if (cached != null && _layoutWidth == maxWidth) return cached;
    final layout = _packLayout(maxWidth, gapAt: widget.incomingIndex);
    _layout = layout;
    _layoutWidth = maxWidth;
    return layout;
  }

  Set<String> _cardsNearViewport(_Layout layout) {
    if (widget.scrollController == null) {
      return _orderIds.take(_unscrolledCount).toSet();
    }
    final viewport = _viewportBounds;
    if (viewport == null) return _firstScreen(layout);
    final margin = viewport.height / 2;
    final top = viewport.top - margin;
    final bottom = viewport.bottom + margin;
    return {
      for (final id in _orderIds)
        if (layout.slots[id] case final _Slot slot)
          if (slot.y <= bottom &&
              slot.y + (_heights[id] ?? _estimatedHeight) >= top)
            id,
    };
  }

  /// Before the grid has a place on screen: the first cards, but none that
  /// starts below the bottom of the screen. The margin around the viewport
  /// follows later, which keeps a new grid's first frame, the one a switch
  /// waits on, as short as what it has to show.
  Set<String> _firstScreen(_Layout layout) {
    final first = _orderIds.take(_buildBatchSize);
    final controller = widget.scrollController!;
    if (!controller.hasClients || !controller.position.hasViewportDimension) {
      return first.toSet();
    }

    final position = controller.position;
    final bottom =
        position.pixels + position.viewportDimension - _offsetInScroll();
    return {
      for (final id in first)
        if (layout.slots[id] case final _Slot slot)
          if (slot.y < bottom) id,
    };
  }

  /// How far down the scrolled content this grid starts, as far as the
  /// layout in progress knows: what the slivers before it take up, such as
  /// the pinned grid above the rest. Zero outside a sliver.
  ///
  /// Only valid while this grid lays out, inside its sliver's layout.
  double _offsetInScroll() {
    final sliver = context.findAncestorRenderObjectOfType<RenderSliver>();
    return sliver?.constraints.precedingScrollExtent ?? 0;
  }

  /// [_cardsNearViewport], except that the margin around the screen joins a
  /// few cards a frame. Nobody sees those arrive, and building them all at
  /// once made the frame after a switch as heavy as the switch itself:
  ///
  ///   frame 1   cards on screen          (the switch)
  ///   frame 2   + 3 margin cards
  ///   frame 3   + 3 margin cards ...     until the margin is full
  ///
  /// A card scrolled onto the screen is always built at once.
  Set<String> _cardsToBuild(_Layout layout) {
    final near = _cardsNearViewport(layout);
    final viewport = _viewportBounds;
    if (viewport == null) {
      return near;
    }

    var budget = _marginBatchSize;
    final cards = <String>{};
    for (final id in _orderIds) {
      if (!near.contains(id)) {
        continue;
      }

      if (_visibleIds.contains(id) || _isOnScreen(layout, id, viewport)) {
        cards.add(id);
      } else if (budget > 0) {
        budget--;
        cards.add(id);
      }
    }
    return cards;
  }

  bool _isOnScreen(_Layout layout, String id, Rect viewport) {
    final slot = layout.slots[id];
    if (slot == null) {
      return false;
    }

    final height = _heights[id] ?? _estimatedHeight;
    return slot.y <= viewport.bottom && slot.y + height >= viewport.top;
  }

  void _onScroll() => _scheduleViewportUpdate();

  void _scheduleViewportUpdate() {
    if (_viewportScheduled || widget.scrollController == null) return;
    _viewportScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _viewportScheduled = false;
      if (!mounted || _layout == null) return;
      final viewport = _viewportRect();
      final box = context.findRenderObject() as RenderBox?;
      if (viewport == null || box == null || !box.attached || !box.hasSize) {
        return;
      }
      _viewportBounds = Rect.fromPoints(
        box.globalToLocal(viewport.topLeft),
        box.globalToLocal(viewport.bottomRight),
      );
      // The build decides which of them join this frame; see [_cardsToBuild].
      if (!setEquals(_cardsNearViewport(_layout!), _visibleIds)) {
        setState(() {});
      }
    });
  }

  _Layout _packLayout(double maxWidth, {int? gapAt}) {
    final columns = widget.columns;
    final spacing = widget.spacing;
    final columnWidth = (maxWidth - spacing * (columns - 1)) / columns;
    final columnHeights = List<double>.filled(columns, 0);
    final slots = <String, _Slot>{};
    final notesById = {for (final note in widget.notes) note.id: note};
    Rect? incoming;

    int shortestColumn() {
      var col = 0;
      for (var c = 1; c < columns; c++) {
        if (columnHeights[c] < columnHeights[col] - 0.5) col = c;
      }
      return col;
    }

    // The opening goes where the card itself would go, so the tiles below it
    // move by exactly what the drop will cost them.
    void reserveIncoming() {
      final col = shortestColumn();
      incoming = Rect.fromLTWH(
        col * (columnWidth + spacing),
        columnHeights[col],
        columnWidth,
        _incomingSlotHeight,
      );
      columnHeights[col] += _incomingSlotHeight + spacing;
    }

    for (var i = 0; i < _orderIds.length; i++) {
      if (gapAt == i) reserveIncoming();
      final id = _orderIds[i];
      final span = (notesById[id]?.gridSpan ?? 1).clamp(1, columns);
      var col = 0;
      var y = double.infinity;
      for (var start = 0; start <= columns - span; start++) {
        final top = columnHeights.sublist(start, start + span).reduce(math.max);
        if (top < y - 0.5) {
          col = start;
          y = top;
        }
      }
      final width = columnWidth * span + spacing * (span - 1);
      slots[id] = _Slot(col * (columnWidth + spacing), y, width);
      if (!_heights.containsKey(id)) {
        if (widget.heights?._heightOf(id, width) case final double known) {
          _heights[id] = known;
          _seeded.add(id);
        }
      }
      final bottom = y + (_heights[id] ?? _estimatedHeight) + spacing;
      for (var c = col; c < col + span; c++) {
        columnHeights[c] = bottom;
      }
    }
    if (gapAt != null && gapAt >= _orderIds.length) reserveIncoming();

    final total = columnHeights.reduce(math.max);
    return _Layout(
      slots,
      columnWidth,
      total <= 0 ? 0 : total - spacing,
      incoming,
    );
  }

  /// Which index a card carried in from outside would land at.
  ///
  /// [globalTop] is the top edge of the card being carried, not the pointer:
  /// a [DragTarget] reports the corner of the feedback widget, and that is
  /// also what the user sees hovering over the column, so the slot lines up
  /// with the card they are holding. Tiles claim the half of themselves the
  /// card's edge has passed, which makes the answer stable while the pointer
  /// jitters inside one of them.
  int insertionIndexAt(Offset globalTop) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return _orderIds.length;
    final local = box.globalToLocal(globalTop);
    // Hit-tested against the grid as it would sit with nothing hovering:
    // measuring against a layout that already holds a slot open would let the
    // opening drive the answer that put it there.
    final layout = _packLayout(box.size.width);
    for (var i = 0; i < _orderIds.length; i++) {
      final id = _orderIds[i];
      final slot = layout.slots[id]!;
      final height = _heights[id] ?? _estimatedHeight;
      if (local.dy < slot.y + height / 2) return i;
    }
    return _orderIds.length;
  }

  /// Records which cards just arrived and which just left, before the order
  /// and caches forget the leavers. A card on screen that leaves keeps its
  /// last slot while it fades; one coming back mid-exit simply returns.
  void _trackPresence(AnimatedMasonry oldWidget, List<String> ids) {
    final incoming = ids.toSet();
    final previous = {for (final n in oldWidget.notes) n.id};
    _departing.removeWhere((id, _) => incoming.contains(id));
    final handoff = widget.handoff;
    for (final id in incoming) {
      if (!previous.contains(id) && !widget.skipPresenceIds.contains(id)) {
        _arriving.add(id);
        handoff?._arrive(id, (from) => _land(id, from));
      }
    }

    // Mid-drag the drag owns every card's position; let leavers just go.
    final slots = _layout?.slots;
    if (_draggingId != null || slots == null) {
      return;
    }

    for (final note in oldWidget.notes) {
      final slot = slots[note.id];
      if (incoming.contains(note.id) ||
          widget.skipPresenceIds.contains(note.id) ||
          slot == null ||
          !_visibleIds.contains(note.id)) {
        continue;
      }
      _departing[note.id] = (note: note, slot: slot);
      if (_globalRect(note.id, slot) case final rect? when handoff != null) {
        handoff._leave(note.id, rect, () => _onDeparted(note.id));
      }
    }
  }

  /// Where [slot] is on screen, as laid out in the last frame.
  Rect? _globalRect(String id, _Slot slot) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) {
      return null;
    }
    final height = _heights[id] ?? _estimatedHeight;
    return box.localToGlobal(Offset(slot.x, slot.y)) & Size(slot.width, height);
  }

  void _landed(String id) {
    if (mounted && _flying.remove(id)) {
      setState(() {});
    }
  }

  /// A card handed over from another grid starts at [from], on screen.
  void _land(String id, Rect from) {
    final box = context.findRenderObject();
    if (!mounted ||
        Motion.reduced(context) ||
        box is! RenderBox ||
        !box.hasSize ||
        !_orderIds.contains(id)) {
      return;
    }
    setState(() {
      _landing[id] = box.globalToLocal(from.topLeft);
      _flying.add(id);
    });
  }

  /// Starts [id] at [from], the lifted copy's corner on screen, flying to its
  /// slot. The flight reuses a hand-off's landing.
  void _flyHome(String id, Offset from) {
    final box = context.findRenderObject();
    if (Motion.reduced(context) || box is! RenderBox || !box.hasSize) {
      return;
    }
    setState(() {
      _landing[id] = box.globalToLocal(from);
      _flying.add(id);
      _released = id;
    });
  }

  void _onDeparted(String id) {
    if (!mounted || !_departing.containsKey(id)) {
      return;
    }

    setState(() {
      _departing.remove(id);
      _flying.remove(id);
      _heights.remove(id);
      _seeded.remove(id);
      _tiles.remove(id);
      _tileNotes.remove(id);
      _tileKeys.remove(id);
    });
  }

  void _onHeightMeasured(String id, Size size) {
    if (!mounted) return;
    if (_departing.containsKey(id)) {
      return;
    }
    widget.heights?._record(id, size);
    final height = size.height;
    // A first measurement corrects a guess rather than moving a card, so the
    // card goes straight to its place instead of gliding there from a slot
    // it never really had. A drag keeps its glides.
    final guessed = !_heights.containsKey(id) | _seeded.remove(id);
    if ((_heights[id] ?? -1) == height) return;
    final snap = guessed && _opening && _draggingId == null;
    setState(() {
      _heights[id] = height;
      _invalidateLayout();
      if (snap) {
        _snapFrame = true;
      }
    });
  }

  // -------------------------------------------------------------------
  // Drag handling

  void _onDragStarted(String id) {
    HapticFeedback.mediumImpact();
    _dragChangedOrder = false;
    _dragMoved = false;
    _dragStartOrder = List<String>.unmodifiable(_orderIds);
    setState(() {
      _draggingId = id;
      _draggingIds = widget.reorderGroupIds.contains(id)
          ? {
              for (final noteId in _orderIds)
                if (widget.reorderGroupIds.contains(noteId)) noteId,
            }
          : {id};
    });
  }

  void _onDragMove(Offset globalPosition) {
    _lastGlobalDragPoint = globalPosition;
    _scheduleReorder(globalPosition);
    _updateAutoScroll(globalPosition);
  }

  // Debounced on the target rather than the pointer, so jitter inside one
  // card does not keep postponing its reorder.
  void _scheduleReorder(Offset globalPosition) {
    final next = _orderAtPointer(globalPosition);
    if (next == null) {
      return;
    }

    if (listEquals(next, _orderIds)) {
      _cancelPendingReorder();
      return;
    }

    if (listEquals(next, _pendingOrder)) {
      return;
    }

    _pendingOrder = next;
    _reorderTimer?.cancel();
    _reorderTimer = Timer(_reorderSettle, _applyPendingReorder);
  }

  // Re-read at the pointer, since the grid may have scrolled or changed
  // since the target was chosen.
  void _applyPendingReorder() {
    _cancelPendingReorder();
    final point = _lastGlobalDragPoint;
    final next = point == null ? null : _orderAtPointer(point);
    if (next == null || listEquals(next, _orderIds)) {
      return;
    }

    setState(() {
      _orderIds = next;
      _invalidateLayout();
    });
    _dragChangedOrder = true;
    HapticFeedback.selectionClick();
  }

  void _cancelPendingReorder() {
    _reorderTimer?.cancel();
    _reorderTimer = null;
    _pendingOrder = null;
  }

  /// The order with the dragged cards moved to the target under the pointer,
  /// or null when the pointer is over no target.
  List<String>? _orderAtPointer(Offset globalPosition) {
    final draggingId = _draggingId;
    if (draggingId == null) return null;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return null;
    final local = box.globalToLocal(globalPosition);
    final layout = _computeLayout(box.size.width);

    String? targetId;
    for (final id in _orderIds) {
      if (_draggingIds.contains(id)) continue;
      final slot = layout.slots[id]!;
      final rect = Rect.fromLTWH(
        slot.x,
        slot.y,
        slot.width,
        _heights[id] ?? _estimatedHeight,
      );
      if (rect.contains(local)) {
        targetId = id;
        break;
      }
    }

    final atEnd =
        targetId == null &&
        local.dy > layout.totalHeight &&
        local.dx >= 0 &&
        local.dx <= box.size.width;
    if (targetId == null && !atEnd) return null;

    final from = _orderIds.indexOf(draggingId);
    final targetIndex = targetId == null
        ? _orderIds.length
        : _orderIds.indexOf(targetId);
    final moving = [
      for (final id in _orderIds)
        if (_draggingIds.contains(id)) id,
    ];
    final remaining = [
      for (final id in _orderIds)
        if (!_draggingIds.contains(id)) id,
    ];
    final insertAt = targetId == null
        ? remaining.length
        : remaining.indexOf(targetId) + (targetIndex > from ? 1 : 0);
    return [...remaining]..insertAll(insertAt, moving);
  }

  /// [tookIt] records that a [DragTarget] accepted the card. The consumer owns
  /// what that means: a grid ignores the incidental reorder on the way to a
  /// sidebar action, while a board verifies whether the card actually changed
  /// columns. Keeping that policy outside this layout avoids target-specific
  /// behavior in a generic masonry widget.
  ///
  /// [releasedAt] is where the lifted copy was let go, on screen. A card no
  /// target took flies home from there instead of reappearing in its slot.
  void _onDragEnd({
    bool selectWhenStationary = false,
    bool tookIt = false,
    Offset? releasedAt,
  }) {
    _stopAutoScroll();
    // A drop before the pointer settled still lands where it was held.
    if (_reorderTimer != null) {
      _applyPendingReorder();
    }
    _lastGlobalDragPoint = null;
    final draggingId = _draggingId;
    if (draggingId == null) return;
    final stationary = !_dragMoved;
    setState(() {
      _draggingId = null;
      _draggingIds = const {};
    });
    final original = _dragStartOrder ?? [for (final n in widget.notes) n.id];
    final fromIndex = original.indexOf(draggingId);
    final toIndex = _orderIds.indexOf(draggingId);
    final sameItems =
        original.length == _orderIds.length &&
        setEquals(original.toSet(), _orderIds.toSet());
    var decision = MasonryReorderDecision.restore;
    if (_dragChangedOrder &&
        sameItems &&
        fromIndex >= 0 &&
        toIndex >= 0 &&
        !listEquals(original, _orderIds)) {
      decision =
          widget.onReorder?.call(
            MasonryReorder(
              draggedId: draggingId,
              fromIndex: fromIndex,
              toIndex: toIndex,
              orderedIds: _orderIds,
              acceptedByTarget: tookIt,
            ),
          ) ??
          MasonryReorderDecision.restore;
    }
    if (decision == MasonryReorderDecision.restore) {
      setState(() {
        _orderIds = [for (final note in widget.notes) note.id];
        _invalidateLayout();
      });
    }
    _dragChangedOrder = false;
    _dragStartOrder = null;
    if (releasedAt != null && !tookIt && !stationary) {
      _flyHome(draggingId, releasedAt);
    }
    if (selectWhenStationary && stationary) {
      widget.onStationaryLongPress?.call(draggingId);
    }
  }

  // -------------------------------------------------------------------
  // Edge auto-scroll while dragging

  static const double _edgeZone = 110;
  static const double _maxScrollSpeed = 1000; // px/s

  double _scrollVelocity = 0;

  void _updateAutoScroll(Offset globalPosition) {
    final controller = widget.scrollController;
    if (controller == null || !controller.hasClients) return;
    final viewportRect = _viewportRect();
    if (viewportRect == null) return;

    final topGap = globalPosition.dy - viewportRect.top;
    final bottomGap = viewportRect.bottom - globalPosition.dy;
    double v = 0;
    if (topGap < _edgeZone) {
      v = -_maxScrollSpeed * (1 - (topGap / _edgeZone)).clamp(0.0, 1.0);
    } else if (bottomGap < _edgeZone) {
      v = _maxScrollSpeed * (1 - (bottomGap / _edgeZone)).clamp(0.0, 1.0);
    }
    _scrollVelocity = v;
    if (v != 0 && !_autoScrollTicker.isActive) {
      _lastTick = Duration.zero;
      _autoScrollTicker.start();
    } else if (v == 0) {
      _stopAutoScroll();
    }
  }

  Rect? _viewportRect() {
    if (widget.scrollController?.hasClients != true) return null;
    final context =
        widget.scrollController?.position.context.notificationContext;
    final box = context?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  void _onAutoScrollTick(Duration elapsed) {
    final controller = widget.scrollController;
    if (controller == null || !controller.hasClients || _scrollVelocity == 0) {
      _stopAutoScroll();
      return;
    }
    final dt = _lastTick == Duration.zero
        ? 1 / 60.0
        : (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    final position = controller.position;
    final next = (position.pixels + _scrollVelocity * dt).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (next != position.pixels) {
      controller.jumpTo(next);
      // The grid moved under a stationary pointer; re-evaluate the target.
      if (_lastGlobalDragPoint != null) {
        _scheduleReorder(_lastGlobalDragPoint!);
      }
    }
  }

  void _stopAutoScroll() {
    _scrollVelocity = 0;
    if (_autoScrollTicker.isActive) _autoScrollTicker.stop();
    _lastTick = Duration.zero;
  }

  // -------------------------------------------------------------------

  /// One card at its slot. Arriving, staying and leaving cards share this
  /// exact shape, so a card that leaves (or returns) keeps its element and
  /// every bit of state below it, a swiped-away card stays swiped away while
  /// it fades.
  Widget _positionedTile(
    Note note,
    _Slot slot,
    _Layout layout,
    _Presence presence,
  ) => _SpringPositioned(
    key: ValueKey(note.id),
    snap: _snapFrame,
    flyFrom: _landing[note.id],
    onLanded: () => _landed(note.id),
    left: slot.x,
    top: slot.y,
    width: slot.width,
    child: _TilePresence(
      presence: presence,
      onDeparted: () => _onDeparted(note.id),
      child: _DropSettle(
        released: _released == note.id,
        child: _groupDim(
          note.id,
          MeasureSize(
            onChange: (size) => _onHeightMeasured(note.id, size),
            child: _enterCard(
              note.id,
              RepaintBoundary(child: _buildTile(note, layout)),
            ),
          ),
        ),
      ),
    ),
  );

  /// Fades the cards carried along with a selection while it is in the air,
  /// and back once it lands.
  Widget _groupDim(String id, Widget child) => AnimatedOpacity(
    opacity: _draggingIds.contains(id) && id != _draggingId
        ? _DragFeedback.ghostOpacity
        : 1,
    duration: Motion.reduced(context) ? Duration.zero : Motion.fast,
    curve: Motion.standard,
    child: child,
  );

  Widget _enterCard(String id, Widget child) {
    final animation = _entrance;
    final rank = _entranceRanks[id];
    if (animation == null || rank == null) {
      return child;
    }
    // The first card waits for the grid this one replaces to be gone.
    final delay =
        Motion.swapLead.inMilliseconds +
        math.min(
          rank * _entranceStep.inMilliseconds,
          _entranceCap.inMilliseconds,
        );
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final elapsed = animation.value * animation.duration!.inMilliseconds;
        final progress = ((elapsed - delay) / Motion.fast.inMilliseconds).clamp(
          0.0,
          1.0,
        );
        return IgnorePointer(
          ignoring: progress == 0,
          child: Opacity(
            opacity: Motion.standard.transform(progress),
            child: Transform.translate(
              offset:
                  _entranceShift * (1 - Motion.emphasized.transform(progress)),
              child: child,
            ),
          ),
        );
      },
    );
  }

  Widget _buildTile(Note note, _Layout layout) {
    final child = _tileFor(note);
    // Dimmed by [_groupDim] while it rides along with the carried card.
    if (_draggingIds.contains(note.id) && note.id != _draggingId) {
      return child;
    }
    final reorders = widget.dragEnabled && widget.onReorder != null;
    final canDrag =
        reorders &&
        (widget.draggableIds == null || widget.draggableIds!.contains(note.id));
    // The wrapper stays mounted when a card cannot be dragged, by selection
    // or by a view with no order to change, with its drags switched off (a
    // draggable allowed none adds no recognizer). Dropping it would remount
    // every card a label switch keeps on screen.

    // Built through a Builder so the second copy of the card only comes into
    // existence when a drag actually lifts one. Eagerly building feedback for
    // every tile doubled the cost of every grid rebuild, and rebuilds happen
    // on each reorder step, which is exactly when the frame budget is tight.
    // It must be its own instance rather than the cached child: both are
    // mounted at once during a drag.
    final feedback = Builder(
      builder: (context) => _DragFeedback(
        width: layout.slots[note.id]!.width,
        label: widget.dragFeedbackLabel,
        child: widget.itemBuilder(context, note),
      ),
    );
    final ghost = Opacity(opacity: _DragFeedback.ghostOpacity, child: child);

    // Mouse users get instant grab-and-drag (desktop scrolls with the wheel,
    // so nothing competes for the gesture). On touch, moving after the hold
    // reorders while releasing in place selects the card.
    if (!isTouchPrimaryPlatform) {
      return Draggable<String>(
        data: note.id,
        feedback: feedback,
        childWhenDragging: ghost,
        onDragStarted: () => _onDragStarted(note.id),
        onDragUpdate: (details) {
          _dragMoved = true;
          _onDragMove(details.globalPosition);
        },
        onDraggableCanceled: (velocity, offset) =>
            _onDragEnd(releasedAt: offset),
        onDragEnd: (details) =>
            _onDragEnd(tookIt: details.wasAccepted, releasedAt: details.offset),
        maxSimultaneousDrags: canDrag ? 1 : 0,
        child: child,
      );
    }
    return LongPressDraggable<String>(
      data: note.id,
      delay: _kLongPressLift,
      feedback: feedback,
      childWhenDragging: ghost,
      onDragStarted: () => _onDragStarted(note.id),
      onDragUpdate: (details) {
        if (details.delta != Offset.zero) _dragMoved = true;
        if (_dragMoved) _onDragMove(details.globalPosition);
      },
      onDraggableCanceled: (velocity, offset) =>
          _onDragEnd(selectWhenStationary: true, releasedAt: offset),
      onDragEnd: (details) => _onDragEnd(
        selectWhenStationary: true,
        tookIt: details.wasAccepted,
        releasedAt: details.offset,
      ),
      maxSimultaneousDrags: canDrag ? 1 : 0,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) =>
      PaintMoveListener(onMove: _scheduleViewportUpdate, child: _grid(context));

  Widget _grid(BuildContext context) {
    // Cards still leaving play out even when none stay.
    if (widget.notes.isEmpty && _departing.isEmpty) {
      return const SizedBox.shrink();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width != _lastWidth || widget.columns != _lastColumns) {
          _lastWidth = width;
          _lastColumns = widget.columns;
          _snapFrame = true;
          _invalidateLayout();
        }
        final layout = _computeLayout(width);
        final notesById = {for (final n in widget.notes) n.id: n};
        if (widget.scrollController == null &&
            _unscrolledCount < _orderIds.length &&
            !_batchScheduled) {
          _batchScheduled = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _batchScheduled = false;
            if (!mounted) return;
            setState(() {
              _unscrolledCount = math.min(
                _unscrolledCount + _buildBatchSize,
                _orderIds.length,
              );
            });
          });
        }
        _visibleIds = _cardsToBuild(layout);
        _scheduleViewportUpdate();
        final snap = _snapFrame;
        // Re-arm the glide animation for the frames that follow this one.
        if (snap) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _snapFrame = false);
          });
        }
        // Painting order, which is the order of this list, is the packed
        // order — except for leaving cards, which go first so the ones
        // gliding into their gap pass over them, and a raised tile, which
        // goes last. Every tile is keyed, so moving one to the end of the
        // list moves what it paints over, not the element it is built from.
        final tiles = <Widget>[
          for (final gone in _departing.values)
            _positionedTile(gone.note, gone.slot, layout, _Presence.leaving),
        ];
        Widget? raised;
        final flying = <Widget>[];
        for (final id in _orderIds) {
          if (!_visibleIds.contains(id)) continue;
          if (notesById[id] case final Note note) {
            final tile = _positionedTile(
              note,
              layout.slots[note.id]!,
              layout,
              _landing.containsKey(note.id)
                  ? _Presence.handedOff
                  : !_arriving.contains(note.id)
                  ? _Presence.present
                  : _departing.isEmpty
                  ? _Presence.arriving
                  : _Presence.following,
            );
            if (note.id == _raisedId) {
              raised = tile;
            } else if (_flying.contains(note.id)) {
              // In flight over the cards it passes.
              flying.add(tile);
            } else {
              tiles.add(tile);
            }
          }
        }
        tiles.addAll(flying);
        if (raised != null) tiles.add(raised);
        if (_arriving.isNotEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _arriving.clear();
          });
        }
        // Only the flights this frame started: a hand-off paired after this
        // build, in the same post-frame pass, starts in the next one.
        if (_landing.isNotEmpty) {
          final started = [..._landing.keys];
          WidgetsBinding.instance.addPostFrameCallback((_) {
            started.forEach(_landing.remove);
          });
        }
        if (_released != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _released = null;
          });
        }

        return NotificationListener<MasonryRaiseTileNotification>(
          onNotification: (notification) {
            final next = notification.raised
                ? notification.noteId
                : (_raisedId == notification.noteId ? null : _raisedId);
            if (next != _raisedId) setState(() => _raisedId = next);
            return true;
          },
          child: SizedBox(
            height: layout.totalHeight,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // First, so tiles gliding out of the way pass over it.
                if (layout.incomingSlot case final Rect slot)
                  Positioned.fromRect(rect: slot, child: const _IncomingSlot()),
                ...tiles,
              ],
            ),
          ),
        );
      },
    );
  }
}
