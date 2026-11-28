import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../theme.dart';
import 'package:just_audio/just_audio.dart';

import 'audio_player_view.dart';

/// Whether this platform can play an audio attachment back. `just_audio` ships
/// Android, iOS and macOS implementations but none for Windows or Linux, so
/// those two get an explanation instead of a play button that dies on tap.
/// Recording and transcription are unaffected — `record` covers every desktop.
bool get audioPlaybackSupported =>
    defaultTargetPlatform != TargetPlatform.windows &&
    defaultTargetPlatform != TargetPlatform.linux;

/// Compact inline player for an audio attachment on native platforms, backed by
/// the `just_audio` plugin. Visually identical to the web player: a play/pause
/// button, a seekable progress bar, and elapsed / total time.
class AudioPlayerBar extends StatelessWidget {
  final String url;
  const AudioPlayerBar({super.key, required this.url});

  @override
  Widget build(BuildContext context) => audioPlaybackSupported
      ? _NativeAudioPlayerBar(url: url)
      : const _PlaybackUnavailable();
}

/// Shown where the player would be on a platform without a playback engine.
/// The note's audio is still recorded, stored and transcribed; only listening
/// back in the app is missing, so this says that rather than reading as an
/// error the user could act on.
class _PlaybackUnavailable extends StatelessWidget {
  const _PlaybackUnavailable();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: kSpaceMd,
        vertical: kSpaceSm,
      ),
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: 0.06),
        borderRadius: kBorderRadius,
      ),
      child: Row(
        children: [
          Icon(
            Icons.music_off_outlined,
            size: 18,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(width: kSpaceSm),
          Expanded(
            child: Text(
              'Playback is not supported on this platform yet. The recording '
              'is saved and plays on the phone, macOS and web apps.',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

class _NativeAudioPlayerBar extends StatefulWidget {
  final String url;
  const _NativeAudioPlayerBar({required this.url});

  @override
  State<_NativeAudioPlayerBar> createState() => _AudioPlayerBarState();
}

class _AudioPlayerBarState extends State<_NativeAudioPlayerBar> {
  final AudioPlayer _player = AudioPlayer();
  final List<StreamSubscription<dynamic>> _subs = [];

  /// Asked to play (the button) versus sound actually moving (the cursor):
  /// just_audio keeps `playing` true while it buffers or seeks.
  bool _playing = false;
  bool _advancing = false;
  double _position = 0;
  double _duration = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _subs.add(
      // Not positionStream: that emits as often as every 16ms, rebuilding
      // the bar at 60Hz while playing. A fixed 200ms period (the
      // createPositionStream default) is plenty for a seek bar.
      _player.createPositionStream().listen((p) {
        if (mounted) setState(() => _position = p.inMilliseconds / 1000);
      }),
    );
    // Surface playback-pipeline errors (they otherwise vanish) so a failing
    // load/decode is visible on-device instead of a dead play button.
    _subs.add(
      _player.playbackEventStream.listen(
        (_) {},
        onError: (Object e, StackTrace st) {
          debugPrint('AudioPlayerBar playback error: $e');
          if (mounted) setState(() => _error = '$e');
        },
      ),
    );
    _subs.add(
      _player.durationStream.listen((d) {
        _updateDuration(d);
      }),
    );
    _subs.add(
      _player.playerStateStream.listen((s) {
        if (!mounted) return;
        final done = s.processingState == ProcessingState.completed;
        setState(() {
          _playing = s.playing && !done;
          _advancing = _playing && s.processingState == ProcessingState.ready;
        });
        if (done) {
          _player.pause();
          _player.seek(Duration.zero);
        }
      }),
    );
    // Load the (public) file URL. Report load failures in the bar rather than
    // failing silently, a silent inert bar is exactly the mobile bug we hit.
    _player
        .setUrl(widget.url)
        .then((duration) {
          _updateDuration(duration);
          if (mounted) setState(() => _error = null);
        })
        .catchError((Object e) {
          debugPrint('AudioPlayerBar setUrl error: $e');
          if (mounted) setState(() => _error = '$e');
          return null;
        });
  }

  void _updateDuration(Duration? duration) {
    if (!mounted || duration == null || duration <= Duration.zero) return;
    setState(() => _duration = duration.inMilliseconds / 1000);
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _player.dispose();
    super.dispose();
  }

  void _toggle() {
    if (_player.playing) {
      _player.pause();
    } else {
      if (_player.processingState == ProcessingState.completed) {
        _player.seek(Duration.zero);
      }
      _player.play(); // fire-and-forget; resolves when playback ends
    }
  }

  void _seek(double seconds) {
    _player.seek(Duration(milliseconds: (seconds * 1000).round()));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (_error != null) {
      return Container(
        padding: const EdgeInsets.symmetric(
          horizontal: kSpaceMd,
          vertical: kSpaceSm,
        ),
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: kBorderRadius,
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline, size: 18, color: scheme.onErrorContainer),
            const SizedBox(width: kSpaceSm),
            Expanded(
              child: Text(
                'Audio failed: $_error',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: scheme.onErrorContainer),
              ),
            ),
          ],
        ),
      );
    }
    return AudioPlayerView(
      playing: _playing,
      advancing: _advancing,
      position: _position,
      duration: _duration,
      onToggle: _toggle,
      onSeek: _seek,
    );
  }
}
