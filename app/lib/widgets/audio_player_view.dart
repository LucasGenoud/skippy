import 'dart:async';

import 'package:flutter/material.dart';

import '../theme.dart';
import '../util/motion.dart';
import 'audio_waveform.dart';

/// The inline player both platform engines draw: a play/pause button, a
/// seekable waveform, and elapsed / total time. Holds no playback state, so
/// the web and native players look the same by construction.
///
/// It does own the seek in flight. Until the player reports arriving near
/// the target, its reports are from before the seek and would drag the
/// cursor back, so the target is shown instead; a seek that never lands
/// gives way after [_giveUp].
class AudioPlayerView extends StatefulWidget {
  const AudioPlayerView({
    super.key,
    required this.playing,
    this.advancing,
    required this.position,
    required this.duration,
    required this.onToggle,
    required this.onSeek,
  });

  /// Whether the listener asked to play: drives the button.
  final bool playing;

  /// Whether the sound is actually moving: drives the cursor. False while
  /// the clip buffers or seeks. Defaults to [playing].
  final bool? advancing;

  /// Seconds; [duration] is 0 until the clip's length is known.
  final double position;
  final double duration;
  final VoidCallback onToggle;
  final ValueChanged<double> onSeek;

  @override
  State<AudioPlayerView> createState() => _AudioPlayerViewState();
}

class _AudioPlayerViewState extends State<AudioPlayerView> {
  /// How close a report must come to a seek's target to count as landed.
  static const _landed = 0.75;
  static const _giveUp = Duration(seconds: 2);

  double? _scrub;
  double? _pending;
  Timer? _pendingTimer;

  double get _shown => _scrub ?? _pending ?? widget.position;

  @override
  void didUpdateWidget(covariant AudioPlayerView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final pending = _pending;
    if (pending != null && (widget.position - pending).abs() <= _landed) {
      _clearPending();
    }
  }

  void _clearPending() {
    _pendingTimer?.cancel();
    _pendingTimer = null;
    _pending = null;
  }

  void _onScrub(double? seconds) => setState(() => _scrub = seconds);

  void _onSeek(double seconds) {
    _pendingTimer?.cancel();
    _pendingTimer = Timer(_giveUp, () {
      if (mounted) {
        setState(_clearPending);
      }
    });
    setState(() {
      _scrub = null;
      _pending = seconds;
    });
    widget.onSeek(seconds);
  }

  @override
  void dispose() {
    _pendingTimer?.cancel();
    super.dispose();
  }

  static String _clock(double seconds) {
    if (!seconds.isFinite || seconds < 0) {
      seconds = 0;
    }
    final total = seconds.round();
    final m = (total ~/ 60).toString();
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final duration = widget.duration;
    final max = duration > 0 ? duration : 1.0;
    final value = _shown.clamp(0.0, max);
    final advancing =
        (widget.advancing ?? widget.playing) &&
        _scrub == null &&
        _pending == null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: 0.06),
        borderRadius: kBorderRadius,
      ),
      child: Row(
        children: [
          Material(
            color: scheme.primary,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: widget.onToggle,
              child: Padding(
                padding: const EdgeInsets.all(8),
                // The triangle folds into the bars and back, so the button
                // answers the tap itself instead of relying on the waveform
                // to show that anything happened.
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: widget.playing ? 1.0 : 0.0),
                  duration: Motion.fast,
                  curve: Motion.standard,
                  builder: (context, progress, _) => AnimatedIcon(
                    icon: AnimatedIcons.play_pause,
                    progress: AlwaysStoppedAnimation(progress),
                    color: scheme.onPrimary,
                    size: 22,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: kSpaceSm),
          Expanded(
            child: AudioWaveform(
              position: value.toDouble(),
              duration: duration,
              playing: advancing,
              activeColor: scheme.primary,
              inactiveColor: scheme.onSurface.withValues(alpha: 0.14),
              cursorColor: scheme.surface,
              onScrub: _onScrub,
              onSeek: duration > 0 ? _onSeek : null,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8, left: 4),
            child: Text(
              '${_clock(value.toDouble())} / ${_clock(duration)}',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
