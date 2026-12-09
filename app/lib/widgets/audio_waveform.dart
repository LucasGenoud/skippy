import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../l10n/l10n.dart';

/// A small, touch-friendly playback waveform. It deliberately uses a stable
/// visual rhythm rather than decoding every recording into PCM just to draw a
/// preview; the coloured portion always reflects the real playback position.
///
/// The player reports its position a few times a second. Between reports the
/// cursor runs on its own clock, so it sweeps at the frame rate, and only a
/// report that disagrees by more than [_tolerance] moves it:
///
/// ```text
/// reports  |----10.0----10.2----10.4----|   (late by a frame or two)
/// cursor   |~~~~~~~~~~~~~~~~~~~~~~~~~~~~|   (smooth, never steps back)
/// ```
///
/// Each frame repaints the bars only; no widget rebuilds while playing.
class AudioWaveform extends StatefulWidget {
  final double position;
  final double duration;

  /// Whether playback is moving, so the cursor should run between reports.
  final bool playing;
  final Color activeColor;
  final Color inactiveColor;
  final Color cursorColor;

  /// The finger's position while dragging, then null if the drag is dropped.
  final ValueChanged<double?>? onScrub;

  /// Called once per tap, or once where a drag lets go.
  final ValueChanged<double>? onSeek;

  const AudioWaveform({
    super.key,
    required this.position,
    required this.duration,
    this.playing = false,
    required this.activeColor,
    required this.inactiveColor,
    required this.cursorColor,
    this.onScrub,
    this.onSeek,
  });

  @override
  State<AudioWaveform> createState() => _AudioWaveformState();
}

class _AudioWaveformState extends State<AudioWaveform>
    with SingleTickerProviderStateMixin {
  /// How far a report may stray from the cursor's own clock before it wins.
  static const _tolerance = 0.3;

  late final Ticker _ticker = createTicker(_tick);
  final ValueNotifier<double> _progress = ValueNotifier(0);

  /// The cursor's clock: [_anchor] seconds at ticker time [_anchorAt].
  double _anchor = 0;
  Duration _anchorAt = Duration.zero;
  Duration _now = Duration.zero;
  double? _dragSeconds;

  bool get _running => widget.playing && widget.duration > 0;

  double get _predicted {
    if (!_running) {
      return _anchor;
    }
    final elapsed = (_now - _anchorAt).inMicroseconds / 1e6;
    return _anchor + elapsed;
  }

  @override
  void initState() {
    super.initState();
    _anchor = widget.position;
    _syncTicker();
    _paint();
  }

  @override
  void didUpdateWidget(covariant AudioWaveform oldWidget) {
    super.didUpdateWidget(oldWidget);
    final restarted =
        oldWidget.playing != widget.playing ||
        oldWidget.duration != widget.duration;
    if (restarted) {
      _syncTicker();
      _reanchor();
    } else if (oldWidget.position != widget.position) {
      final drift = (widget.position - _predicted).abs();
      if (!_running || drift > _tolerance) {
        _reanchor();
      }
    }
    _paint();
  }

  void _reanchor() {
    _anchor = widget.position;
    _anchorAt = _now;
  }

  void _syncTicker() {
    if (_running && !_ticker.isActive) {
      _now = Duration.zero;
      _ticker.start();
    } else if (!_running && _ticker.isActive) {
      _ticker.stop();
    }
  }

  void _tick(Duration elapsed) {
    _now = elapsed;
    _paint();
  }

  void _paint() {
    final duration = widget.duration;
    final seconds = _dragSeconds ?? _predicted;
    _progress.value = duration > 0
        ? (seconds / duration).clamp(0.0, 1.0).toDouble()
        : 0.0;
  }

  double _secondsAt(Offset local, double width) {
    final fraction = width > 0 ? (local.dx / width).clamp(0.0, 1.0) : 0.0;
    return widget.duration * fraction;
  }

  void _drag(Offset local, double width) {
    _dragSeconds = _secondsAt(local, width);
    _paint();
    widget.onScrub?.call(_dragSeconds);
  }

  void _endDrag() {
    final seconds = _dragSeconds;
    _dragSeconds = null;
    if (seconds == null) {
      return;
    }
    _anchor = seconds;
    _anchorAt = _now;
    _paint();
    widget.onSeek?.call(seconds);
  }

  void _cancelDrag() {
    _dragSeconds = null;
    _paint();
    widget.onScrub?.call(null);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.duration > 0 && widget.onSeek != null;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return Semantics(
          label: L10n.current.audioPosition,
          value: widget.duration > 0
              ? L10n.current.secondsOf(
                  widget.position.round(),
                  widget.duration.round(),
                )
              : L10n.current.audioLoading,
          button: enabled,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            // On release, not on touch: a finger that lands here to scroll
            // the note must not move the playhead.
            onTapUp: enabled
                ? (details) {
                    _dragSeconds = _secondsAt(details.localPosition, width);
                    _endDrag();
                  }
                : null,
            onHorizontalDragStart: enabled
                ? (details) => _drag(details.localPosition, width)
                : null,
            onHorizontalDragUpdate: enabled
                ? (details) => _drag(details.localPosition, width)
                : null,
            onHorizontalDragEnd: enabled ? (_) => _endDrag() : null,
            onHorizontalDragCancel: enabled ? _cancelDrag : null,
            child: RepaintBoundary(
              child: SizedBox(
                height: 34,
                child: CustomPaint(
                  painter: _AudioWaveformPainter(
                    progress: _progress,
                    activeColor: widget.activeColor,
                    inactiveColor: widget.inactiveColor,
                    cursorColor: widget.cursorColor,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AudioWaveformPainter extends CustomPainter {
  final ValueListenable<double> progress;
  final Color activeColor;
  final Color inactiveColor;
  final Color cursorColor;

  _AudioWaveformPainter({
    required this.progress,
    required this.activeColor,
    required this.inactiveColor,
    required this.cursorColor,
  }) : super(repaint: progress);

  static const _barWidth = 3.0;
  static const _gap = 2.5;

  // The bars depend only on the size, so every frame and every player of
  // the same width share one path.
  static Size? _barsSize;
  static Path? _barsPath;

  static Path _bars(Size size) {
    if (_barsSize == size && _barsPath != null) {
      return _barsPath!;
    }
    final path = Path();
    final count = math.max(1, (size.width / (_barWidth + _gap)).floor());
    final center = size.height / 2;
    const radius = Radius.circular(_barWidth / 2);
    for (var i = 0; i < count; i++) {
      // Several low-frequency waves make a calm, recognisable audio silhouette
      // at every width without the cost of decoding the recording.
      final x = i / math.max(1, count - 1);
      final shape =
          0.24 +
          0.76 *
              ((math.sin(x * 19.0) +
                          math.sin(x * 43.0 + 1.7) * 0.45 +
                          math.sin(x * 7.0 + 0.8) * 0.3 +
                          1.75) /
                      3.5)
                  .clamp(0.0, 1.0);
      final height = 6.0 + shape * (size.height - 8.0);
      final rect = Rect.fromCenter(
        center: Offset(i * (_barWidth + _gap) + _barWidth / 2, center),
        width: _barWidth,
        height: height,
      );
      path.addRRect(RRect.fromRectAndRadius(rect, radius));
    }
    _barsSize = size;
    _barsPath = path;
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final bars = _bars(size);
    final x = size.width * progress.value;
    canvas.drawPath(bars, Paint()..color = inactiveColor);
    // A moving clip reveals partial bars at the playhead, so it sweeps smoothly
    // rather than flipping one whole bar at a time.
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, x, size.height));
    canvas.drawPath(bars, Paint()..color = activeColor);
    canvas.restore();
    final playhead = Offset(x, size.height / 2);
    canvas.drawCircle(playhead, 6, Paint()..color = activeColor);
    canvas.drawCircle(playhead, 3.5, Paint()..color = cursorColor);
  }

  @override
  bool shouldRepaint(_AudioWaveformPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.inactiveColor != inactiveColor ||
      oldDelegate.cursorColor != cursorColor;
}
