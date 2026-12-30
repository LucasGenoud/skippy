import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Reports the child's laid-out size, so parents can position children by
/// their real measured heights (used by the masonry grid and the animated
/// checklist).
class MeasureSize extends SingleChildRenderObjectWidget {
  final ValueChanged<Size> onChange;
  const MeasureSize({super.key, required this.onChange, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderMeasureSize(onChange);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderMeasureSize renderObject,
  ) {
    renderObject.onChange = onChange;
  }
}

class RenderMeasureSize extends RenderProxyBox {
  ValueChanged<Size> onChange;
  Size? _reported;

  RenderMeasureSize(this.onChange);

  @override
  void performLayout() {
    super.performLayout();
    if (_reported != size) {
      _reported = size;
      final reported = size;
      WidgetsBinding.instance.addPostFrameCallback((_) => onChange(reported));
    }
  }
}

/// Reports when the child is painted somewhere new. A grid below another one
/// moves when that one grows or shrinks, without being laid out or scrolled.
class PaintMoveListener extends SingleChildRenderObjectWidget {
  final VoidCallback onMove;
  const PaintMoveListener({super.key, required this.onMove, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderPaintMoveListener(onMove);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderPaintMoveListener renderObject,
  ) {
    renderObject.onMove = onMove;
  }
}

class RenderPaintMoveListener extends RenderProxyBox {
  VoidCallback onMove;
  Offset? _painted;

  RenderPaintMoveListener(this.onMove);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_painted != offset) {
      _painted = offset;
      onMove();
    }
    super.paint(context, offset);
  }
}
