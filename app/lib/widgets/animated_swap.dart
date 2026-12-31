import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../util/motion.dart';

/// What a slot does when its content changes size without being swapped.
enum InPlaceResize {
  /// Eases to the new size, for a line of text that rewraps.
  ease,

  /// Takes the new size at once, for a field being typed in: easing would
  /// hide the line the caret just moved to.
  follow,
}

/// One slot of a form, sheet or list whose content changes size when [state]
/// changes: the contents cross-fade while the slot resizes, as one movement.
/// A new [child] for the same [state] updates in place (see [inPlace]).
///
/// Use this rather than an [AnimatedSize] around an [AnimatedSwitcher]. The
/// switcher's stack stays as tall as the taller child until the fade ends, so
/// a slot that shrinks waits, then moves:
///
/// ```text
///   switcher in a size   |== old ==|== old ==|-- shrinks --|
///   AnimatedSwap         |-- shrinks, fading --|
/// ```
class AnimatedSwap extends StatefulWidget {
  final Object? state;
  final Widget child;

  /// The corner or edge both contents stay pinned to while the slot resizes.
  final AlignmentGeometry alignment;

  final InPlaceResize inPlace;

  /// How long the cross-fade takes. The resize always takes [Motion.base].
  final Duration fade;

  const AnimatedSwap({
    super.key,
    required this.state,
    required this.child,
    this.alignment = AlignmentDirectional.topStart,
    this.inPlace = InPlaceResize.ease,
    this.fade = Motion.fast,
  });

  @override
  State<AnimatedSwap> createState() => _AnimatedSwapState();
}

class _AnimatedSwapState extends State<AnimatedSwap>
    with SingleTickerProviderStateMixin {
  Widget _layout(Widget? current, List<Widget> previous) => _SwapStack(
    alignment: widget.alignment,
    children: [...previous, ?current],
  );

  @override
  Widget build(BuildContext context) {
    final reduced = Motion.reduced(context);
    return _SwapSize(
      vsync: this,
      duration: reduced ? Duration.zero : Motion.base,
      alignment: widget.alignment,
      inPlace: widget.inPlace,
      child: AnimatedSwitcher(
        duration: reduced ? Duration.zero : widget.fade,
        switchInCurve: Motion.standard,
        switchOutCurve: Motion.standard,
        layoutBuilder: _layout,
        child: KeyedSubtree(key: ValueKey(widget.state), child: widget.child),
      ),
    );
  }
}

class _SwapSize extends SingleChildRenderObjectWidget {
  final TickerProvider vsync;
  final Duration duration;
  final AlignmentGeometry alignment;
  final InPlaceResize inPlace;

  const _SwapSize({
    required this.vsync,
    required this.duration,
    required this.alignment,
    required this.inPlace,
    required super.child,
  });

  @override
  _RenderSwapSize createRenderObject(BuildContext context) => _RenderSwapSize(
    vsync: vsync,
    duration: duration,
    inPlace: inPlace,
    alignment: alignment,
    textDirection: Directionality.maybeOf(context),
  );

  @override
  void updateRenderObject(BuildContext context, _RenderSwapSize renderObject) {
    renderObject
      ..duration = duration
      ..inPlace = inPlace
      ..alignment = alignment
      ..textDirection = Directionality.maybeOf(context);
  }
}

/// Eases its size to its content's.
///
/// Unlike [RenderAnimatedSize], one of these inside another moves both on the
/// same frame. The framework's notices a resizing child a frame late, which
/// shows as a wobble in whatever sits below.
class _RenderSwapSize extends RenderAligningShiftedBox {
  _RenderSwapSize({
    required TickerProvider vsync,
    required this.duration,
    required this.inPlace,
    required super.alignment,
    required super.textDirection,
  }) {
    _controller = AnimationController(vsync: vsync)
      ..addListener(() {
        if (_controller.value != _laidOutAt) {
          markNeedsLayout();
        }
      });
  }

  Duration duration;
  InPlaceResize inPlace;

  late final AnimationController _controller;
  final _clip = LayerHandle<ClipRectLayer>();

  /// The controller's value at the last layout.
  double _laidOutAt = 0;

  /// Where the running resize started, and the content's size and identity at
  /// the last layout. Null before the first.
  Size? _from;
  Size? _target;
  RenderBox? _arrived;

  /// Something inside resized itself during this layout.
  bool _movedInside = false;

  /// The content's size changed at the last layout too, so it is animating by
  /// some other means.
  bool _changedBefore = false;

  double get _progress => _controller.isAnimating
      ? Motion.emphasized.transform(_controller.value)
      : 1;

  void _ease(Size from) {
    if (duration == Duration.zero) {
      return;
    }

    _from = from;
    _laidOutAt = 0;
    _controller.duration = duration;
    _controller.forward(from: 0);
  }

  void _settle() {
    _controller.stop();
    _from = null;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    markNeedsLayout();
  }

  @override
  void detach() {
    _controller.stop();
    super.detach();
  }

  @override
  void performLayout() {
    final content = child;
    _laidOutAt = _controller.value;
    _movedInside = false;
    if (content is! _RenderSwapStack) {
      size = constraints.smallest;
      return;
    }

    content.layout(constraints, parentUsesSize: true);
    final shown = hasSize && _target != null ? size : content.size;
    _follow(content, shown);
    _target = content.size;
    _arrived = content.lastChild;

    size = constraints.constrain(
      Size.lerp(_from ?? content.size, content.size, _progress)!,
    );
    alignChild();
    // The last step of a resize counts too, or an outer slot would ease it.
    if (_from != null || _movedInside) {
      _tellOuter();
    }
    if (!_controller.isAnimating) {
      _from = null;
    }
  }

  /// Decides whether the content's new size is eased to, or matched because
  /// the content is already moving.
  void _follow(_RenderSwapStack content, Size shown) {
    final changed = _target != null && content.size != _target;
    final swapped = _arrived != null && content.lastChild != _arrived;
    if (swapped) {
      _ease(shown);
    } else if (changed && !_movedInside) {
      if (_changedBefore || inPlace == InPlaceResize.follow) {
        _settle();
      } else {
        _ease(shown);
      }
    }
    _changedBefore = changed && !_movedInside && !swapped;
  }

  void _tellOuter() {
    for (RenderObject? up = parent; up != null; up = up.parent) {
      if (up is _RenderSwapSize) {
        up._movedInside = true;
        return;
      }
    }
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final target = child?.getDryLayout(constraints) ?? Size.zero;
    return constraints.constrain(
      Size.lerp(_from ?? target, target, _progress)!,
    );
  }

  /// Clips while shrinking too: the leaving content is taller than the slot
  /// then, and must not paint over what slides up below it.
  @override
  void paint(PaintingContext context, Offset offset) {
    final content = child;
    if (content is! _RenderSwapStack ||
        (content.childCount < 2 && !_controller.isAnimating)) {
      _clip.layer = null;
      super.paint(context, offset);
      return;
    }

    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      super.paint,
      oldLayer: _clip.layer,
    );
  }

  @override
  void dispose() {
    _clip.layer = null;
    _controller.dispose();
    super.dispose();
  }
}

class _SwapStack extends Stack {
  const _SwapStack({required super.alignment, required super.children})
    : super(clipBehavior: Clip.none);

  @override
  _RenderSwapStack createRenderObject(BuildContext context) => _RenderSwapStack(
    alignment: alignment,
    textDirection: Directionality.maybeOf(context),
  );
}

/// A stack only as large as its last child, the content arriving. The ones
/// leaving are drawn under it, but take no space and no touches.
class _RenderSwapStack extends RenderStack {
  _RenderSwapStack({required super.alignment, required super.textDirection})
    : super(clipBehavior: Clip.none);

  @override
  void performLayout() {
    final arriving = lastChild;
    if (arriving == null) {
      size = constraints.smallest;
      return;
    }

    final loose = constraints.loosen();
    for (RenderBox? c = firstChild; c != null; c = childAfter(c)) {
      c.layout(loose, parentUsesSize: true);
    }
    size = constraints.constrain(arriving.size);

    final pin = alignment.resolve(textDirection);
    for (RenderBox? c = firstChild; c != null; c = childAfter(c)) {
      final data = c.parentData! as StackParentData;
      data.offset = pin.alongOffset(size - c.size as Offset);
    }
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    lastChild?.getDryLayout(constraints.loosen()) ?? Size.zero,
  );

  @override
  double computeMinIntrinsicWidth(double height) =>
      lastChild?.getMinIntrinsicWidth(height) ?? 0;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      lastChild?.getMaxIntrinsicWidth(height) ?? 0;

  @override
  double computeMinIntrinsicHeight(double width) =>
      lastChild?.getMinIntrinsicHeight(width) ?? 0;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      lastChild?.getMaxIntrinsicHeight(width) ?? 0;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final arriving = lastChild;
    if (arriving == null) {
      return false;
    }

    final data = arriving.parentData! as StackParentData;
    return result.addWithPaintOffset(
      offset: data.offset,
      position: position,
      hitTest: (result, position) =>
          arriving.hitTest(result, position: position),
    );
  }
}
