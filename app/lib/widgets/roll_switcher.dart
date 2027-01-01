import 'package:flutter/material.dart';

import '../util/motion.dart';

/// Which way a [RollSwitcher] turns: [up] moves on (the old child leaves
/// upward, the new one rises from below), [down] goes back.
enum RollDirection { up, down }

/// What a [RollSwitcher] measures while both children are on screen.
enum RollSizing {
  /// The larger of the two, so the slot never cuts either.
  largest,

  /// The incoming child alone, so a parent animating the slot's size
  /// ([AnimatedSize]) moves on the same beat as the roll. The leaving child
  /// may spill past the slot sideways; the parent clips it.
  incoming,
}

/// Swaps its keyed [child] by rolling it vertically rather than fading it in
/// place, so a new value reads as the next one, not a replacement.
///
///   up     old ↑ out, new ↑ in from below
///   down   old ↓ out, new ↓ in from above
class RollSwitcher extends StatelessWidget {
  final Widget child;
  final RollDirection direction;

  /// How far each half travels, in logical pixels.
  final double travel;
  final AlignmentGeometry alignment;

  /// Masks the roll to the child's box, for a line of text among controls.
  final Clip clip;

  final RollSizing sizing;

  /// For a pane of content: far enough to read as movement.
  static const double paneTravel = 24;

  const RollSwitcher({
    super.key,
    required this.child,
    required this.direction,
    this.travel = paneTravel,
    this.alignment = Alignment.topCenter,
    this.clip = Clip.none,
    this.sizing = RollSizing.largest,
  });

  Widget _roll(Widget child, Animation<double> animation) {
    final incoming = child.key == this.child.key;
    final up = direction == RollDirection.up;
    // Incoming starts below when moving up; outgoing (run in reverse) ends
    // above. Moving down mirrors both.
    final from = (up == incoming) ? travel : -travel;
    final eased = animation.drive(CurveTween(curve: Motion.emphasized));

    return AnimatedBuilder(
      animation: eased,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, from * (1 - eased.value)),
        child: child,
      ),
      child: FadeTransition(
        // The old child is gone by the time the new one is half visible, so
        // the two never read as one blur.
        opacity: animation.drive(
          CurveTween(
            curve: incoming
                ? const Interval(0.3, 1, curve: Motion.standard)
                : const Interval(0.4, 1),
          ),
        ),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // May overlap: the two sides move apart.
    final switcher = AnimatedSwitcher(
      duration: Motion.reduced(context) ? Duration.zero : Motion.base,
      layoutBuilder: (current, previous) => switch (sizing) {
        RollSizing.largest => Stack(
          alignment: alignment,
          children: [...previous, ?current],
        ),
        RollSizing.incoming => Stack(
          alignment: alignment,
          clipBehavior: Clip.none,
          children: [
            for (final child in previous)
              PositionedDirectional(start: 0, top: 0, child: child),
            ?current,
          ],
        ),
      },
      transitionBuilder: _roll,
      child: child,
    );
    if (clip == Clip.none) {
      return switcher;
    }
    return ClipRect(
      clipBehavior: clip,
      // Masks only the roll itself when the leaving child may spill sideways.
      clipper: sizing == RollSizing.incoming ? const _RollMask() : null,
      child: switcher,
    );
  }
}

/// The slot's height, unbounded sideways.
class _RollMask extends CustomClipper<Rect> {
  const _RollMask();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-size.width, 0, size.width * 2, size.height);

  @override
  bool shouldReclip(_RollMask oldClipper) => false;
}

/// One line of text that rolls when it changes. With an ordered [value] (a
/// month, a count) it rolls up as the value grows and down as it shrinks;
/// without one it rolls [direction].
class RollingText extends StatefulWidget {
  final String label;

  /// Picks the direction by comparison with the previous value, and keys the
  /// line, so the same value never rolls.
  final Comparable<dynamic>? value;

  /// The roll when there is no [value] to compare.
  final RollDirection direction;
  final TextStyle? style;
  final AlignmentGeometry alignment;
  final TextAlign? textAlign;
  final String? semanticsLabel;
  final RollSizing sizing;

  const RollingText({
    super.key,
    required this.label,
    this.value,
    this.direction = RollDirection.up,
    this.style,
    this.alignment = AlignmentDirectional.centerStart,
    this.textAlign,
    this.semanticsLabel,
    this.sizing = RollSizing.largest,
  });

  @override
  State<RollingText> createState() => _RollingTextState();
}

class _RollingTextState extends State<RollingText> {
  RollDirection _ordered = RollDirection.up;

  /// Each half travels this share of the font size, so it clears the mask.
  static const double _travelShare = 0.6;

  @override
  void didUpdateWidget(RollingText old) {
    super.didUpdateWidget(old);
    final value = widget.value;
    final previous = old.value;
    if (value == null || previous == null || value == previous) {
      return;
    }
    _ordered = value.compareTo(previous) > 0
        ? RollDirection.up
        : RollDirection.down;
  }

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(widget.style);
    return RollSwitcher(
      direction: widget.value == null ? widget.direction : _ordered,
      travel: (style.fontSize ?? kDefaultFontSize) * _travelShare,
      alignment: widget.alignment,
      clip: Clip.hardEdge,
      sizing: widget.sizing,
      child: Text(
        widget.label,
        key: ValueKey(widget.value ?? widget.label),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: widget.textAlign,
        semanticsLabel: widget.semanticsLabel,
        style: widget.style,
      ),
    );
  }
}
