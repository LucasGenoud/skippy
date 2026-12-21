part of 'masonry.dart';

/// Where a card is in its life on the grid.
enum _Presence {
  arriving,

  /// Arriving while other cards leave, as when a label filter changes: it
  /// waits for them to clear its spot rather than fading in through them.
  following,

  /// Handed over from another grid: shown at once, in flight to its slot.
  handedOff,
  present,
  leaving,
}

/// Fades and lifts a card into an open grid, then fades and shrinks it when
/// it leaves. Always in the tree, so toggling it never remounts the card.
///
/// Fail-open: a tile whose tickers are off (its route covered) skips the
/// entrance and exits at once, so no card can be left invisible or linger.
class _TilePresence extends StatefulWidget {
  final _Presence presence;
  final VoidCallback onDeparted;
  final Widget child;

  const _TilePresence({
    required this.presence,
    required this.onDeparted,
    required this.child,
  });

  @override
  State<_TilePresence> createState() => _TilePresenceState();
}

class _TilePresenceState extends State<_TilePresence>
    with SingleTickerProviderStateMixin {
  static const double _hiddenScale = 0.95;

  /// How long a following card waits for the leaving ones.
  static const Duration _followDelay = Duration(milliseconds: 90);

  late final AnimationController _controller =
      AnimationController(
        vsync: this,
        duration: Motion.base,
        reverseDuration: Motion.fast,
        value: 1,
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed) _rising = false;
      });
  late final CurvedAnimation _curve = CurvedAnimation(
    parent: _controller,
    curve: Motion.emphasized,
    reverseCurve: Motion.standard,
  );
  bool _started = false;
  bool _rising = false;

  bool get _animates =>
      !Motion.reduced(context) && TickerMode.valuesOf(context).enabled;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Only the first call is the mount; later ones are a route covering or
    // uncovering the grid, which must not replay the entrance.
    if (_started) {
      return;
    }

    _started = true;
    if (!_animates) {
      return;
    }
    switch (widget.presence) {
      case _Presence.arriving:
        _rising = true;
        _controller.forward(from: 0);
      case _Presence.following:
        _rising = true;
        _follow();
      case _Presence.handedOff:
      case _Presence.present:
      case _Presence.leaving:
        break;
    }
  }

  /// The entrance, held back by [_followDelay] and then run at its usual
  /// length and curve.
  void _follow() {
    final total = Motion.base + _followDelay;
    _controller.duration = total;
    _curve.curve = Interval(
      _followDelay.inMicroseconds / total.inMicroseconds,
      1,
      curve: Motion.emphasized,
    );
    _controller.forward(from: 0).whenCompleteOrCancel(() {
      _controller.duration = Motion.base;
      _curve.curve = Motion.emphasized;
    });
  }

  @override
  void didUpdateWidget(_TilePresence oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The card already shows where it flies from, in the grid it left.
    if (widget.presence == _Presence.handedOff &&
        oldWidget.presence != _Presence.handedOff) {
      _controller.value = 1;
      return;
    }
    final leaving = widget.presence == _Presence.leaving;
    if (leaving == (oldWidget.presence == _Presence.leaving)) {
      return;
    }

    if (!leaving) {
      _controller.forward();
      return;
    }

    if (!_animates) {
      _controller.value = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onDeparted());
      return;
    }

    // A reverse cancelled by the card coming back never completes.
    _controller.reverse().then((_) => widget.onDeparted());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: widget.presence == _Presence.leaving,
    child: FadeTransition(
      opacity: _curve,
      child: AnimatedBuilder(
        animation: _curve,
        child: widget.child,
        builder: (context, child) => Transform.translate(
          offset: Offset(
            0,
            _rising ? _cardEntranceDistance * (1 - _curve.value) : 0,
          ),
          child: Transform.scale(
            scale: _rising
                ? 1
                : _hiddenScale + (1 - _hiddenScale) * _curve.value,
            child: child,
          ),
        ),
      ),
    ),
  );
}

/// A [Positioned] that glides to a new [left]/[top] on a [Motion.spring].
/// A target that changes mid-glide carries the current speed into the next
/// one, where a restarted tween would jump: cards retarget all through a drag
/// reorder and whenever a card arrives above one still moving.
class _SpringPositioned extends StatefulWidget {
  final bool snap;

  /// Where the card starts from when it was handed over from another grid,
  /// in this grid's coordinates.
  final Offset? flyFrom;

  /// Called when a flight from [flyFrom] comes to rest.
  final VoidCallback? onLanded;
  final double left;
  final double top;
  final double width;
  final Widget child;

  const _SpringPositioned({
    super.key,
    required this.snap,
    this.flyFrom,
    this.onLanded,
    required this.left,
    required this.top,
    required this.width,
    required this.child,
  });

  @override
  State<_SpringPositioned> createState() => _SpringPositionedState();
}

class _SpringPositionedState extends State<_SpringPositioned>
    with TickerProviderStateMixin {
  late final AnimationController _x = AnimationController.unbounded(
    vsync: this,
    value: widget.left,
  );
  late final AnimationController _y = AnimationController.unbounded(
    vsync: this,
    value: widget.top,
  );
  late final Listenable _both = Listenable.merge([_x, _y]);

  @override
  void didUpdateWidget(_SpringPositioned oldWidget) {
    super.didUpdateWidget(oldWidget);
    final jump =
        widget.snap ||
        Motion.reduced(context) ||
        !TickerMode.valuesOf(context).enabled;
    final from = widget.flyFrom;
    if (from != null && from != oldWidget.flyFrom && !Motion.reduced(context)) {
      _x.value = from.dx;
      _y.value = from.dy;
      _x.animateWith(Motion.springTo(from.dx, widget.left));
      _y
          .animateWith(Motion.springTo(from.dy, widget.top))
          .whenCompleteOrCancel(() => widget.onLanded?.call());
      return;
    }
    _glide(_x, oldWidget.left, widget.left, jump);
    _glide(_y, oldWidget.top, widget.top, jump);
  }

  void _glide(AnimationController axis, double from, double to, bool jump) {
    if (jump) {
      axis.value = to;
      return;
    }
    if (from == to) {
      return;
    }
    axis.animateWith(Motion.springTo(axis.value, to, velocity: axis.velocity));
  }

  @override
  void dispose() {
    _x.dispose();
    _y.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _both,
    child: widget.child,
    builder: (context, child) => Positioned(
      left: _x.value,
      top: _y.value,
      width: widget.width,
      child: child!,
    ),
  );
}

/// The opening a hovering card is about to drop into: an outline where the
/// card will be, rather than a hint that the column will take it somewhere.
class _IncomingSlot extends StatelessWidget {
  const _IncomingSlot();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.10),
        borderRadius: kBorderRadius,
        border: Border.all(color: scheme.primary, width: 2),
      ),
    );
  }
}

/// The floating tile that follows the pointer: lifts with a quick scale and
/// shadow animation on pick-up.
class _DragFeedback extends StatelessWidget {
  /// How much bigger the lifted copy is than the card.
  static const double liftScale = 0.04;
  static const double liftOpacity = 0.84;

  /// The card left behind in its slot, and the ones carried along with it.
  static const double ghostOpacity = 0.30;

  final double width;
  final String? label;
  final Widget child;
  const _DragFeedback({required this.width, this.label, required this.child});

  /// The lifted copy's shadow at lift [t] (0 resting, 1 held).
  static BoxShadow shadow(double t) => BoxShadow(
    color: Colors.black.withValues(alpha: 0.28 * t),
    blurRadius: 18,
    offset: const Offset(0, 8),
  );

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Motion.fast,
      curve: Motion.standard,
      // The lifted card is repositioned on every pointer sample. Without a
      // boundary of its own, each of those moves repaints the whole card *and*
      // its blurred shadow; with one, the rasterized layer is simply moved.
      child: Opacity(
        opacity: liftOpacity,
        child: RepaintBoundary(
          child: Material(
            type: MaterialType.transparency,
            child: Stack(
              children: [
                child,
                if (label != null)
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Material(
                      color: Theme.of(context).colorScheme.primary,
                      borderRadius: kBorderRadius,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: kSpaceMd,
                          vertical: kSpaceInline,
                        ),
                        child: Text(
                          label!,
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                color: Theme.of(context).colorScheme.onPrimary,
                              ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      builder: (context, t, child) {
        return Transform.scale(
          scale: 1 + liftScale * t,
          child: Container(
            width: width,
            decoration: BoxDecoration(
              borderRadius: kBorderRadius,
              boxShadow: [shadow(t)],
            ),
            child: child,
          ),
        );
      },
    );
  }
}

/// A card let go mid-air settles from the lifted copy's look (a little
/// larger, translucent, shadowed) into a resting card while it flies home,
/// so the hand-over from the copy to the card is not a jump.
class _DropSettle extends StatefulWidget {
  /// True in the frame the card was let go.
  final bool released;
  final Widget child;

  const _DropSettle({required this.released, required this.child});

  @override
  State<_DropSettle> createState() => _DropSettleState();
}

class _DropSettleState extends State<_DropSettle>
    with SingleTickerProviderStateMixin {
  // At rest (0) by default; a release jumps to 1 and eases back down.
  late final AnimationController _lift = AnimationController(
    vsync: this,
    duration: Motion.base,
  );
  late final Animation<double> _eased = CurvedAnimation(
    parent: _lift,
    curve: Motion.emphasized.flipped,
  );

  @override
  void didUpdateWidget(_DropSettle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.released && !oldWidget.released) {
      _lift.reverse(from: 1);
    }
  }

  @override
  void dispose() {
    _lift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _eased,
    child: widget.child,
    // The same widgets at rest as in flight: swapping them out would rebuild
    // the card beneath.
    builder: (context, child) {
      final t = _eased.value;
      return Transform.scale(
        scale: 1 + _DragFeedback.liftScale * t,
        child: Opacity(
          opacity: 1 - (1 - _DragFeedback.liftOpacity) * t,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: kBorderRadius,
              boxShadow: [_DragFeedback.shadow(t)],
            ),
            child: child,
          ),
        ),
      );
    },
  );
}
