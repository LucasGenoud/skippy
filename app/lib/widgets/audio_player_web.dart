import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

import 'audio_player_view.dart';

/// Counterpart to the native flag: the browser always plays audio back, so the
/// web build never shows the "not supported here" panel.
bool get audioPlaybackSupported => true;

/// Compact inline player for an audio attachment: a play/pause button, a
/// seekable progress bar, and elapsed / total time. Backed by a detached
/// `HTMLAudioElement` (all JS callbacks are synchronous).
class AudioPlayerBar extends StatefulWidget {
  final String url;
  const AudioPlayerBar({super.key, required this.url});

  @override
  State<AudioPlayerBar> createState() => _AudioPlayerBarState();
}

class _AudioPlayerBarState extends State<AudioPlayerBar> {
  /// Seeking far past the end makes Chrome scan a MediaRecorder WebM clip,
  /// which carries no length, and report its real duration.
  static const _pastTheEnd = 1e101;

  late final web.HTMLAudioElement _audio;

  /// Asked to play (the button) versus sound actually moving (the cursor),
  /// which differ while the clip buffers or seeks.
  bool _playing = false;
  bool _advancing = false;
  double _position = 0;
  double _duration = 0;
  bool _measuring = false;
  bool _measureTried = false;

  @override
  void initState() {
    super.initState();
    _audio = web.HTMLAudioElement()..preload = 'auto';
    // Install all listeners before assigning src. A cached clip can load its
    // metadata quickly enough to otherwise miss `loadedmetadata` entirely.
    _audio.onloadedmetadata = ((web.Event _) {
      _updateDuration();
    }).toJS;
    // A normal media file can resolve its duration after `loadedmetadata`.
    _audio.ondurationchange = ((web.Event _) {
      _updateDuration();
    }).toJS;
    // Firefox reports `duration` as Infinity for MediaRecorder WebM clips,
    // but exposes the real end time in `seekable` once enough data is loaded.
    // A full preload makes that information available before playback.
    _audio.onprogress = ((web.Event _) => _updateDuration()).toJS;
    _audio.oncanplay = ((web.Event _) => _updateDuration()).toJS;
    _audio.oncanplaythrough = ((web.Event _) => _updateDuration()).toJS;
    _audio.ontimeupdate = ((web.Event _) {
      if (_measuring) {
        return;
      }
      _set(() => _position = _audio.currentTime);
    }).toJS;
    // The element is the truth about playback: a stall, a refused play(), or
    // the system pausing it all arrive here, never only in [_toggle].
    _audio.onplay = ((web.Event _) => _set(() => _playing = true)).toJS;
    _audio.onplaying = ((web.Event _) => _set(() => _advancing = true)).toJS;
    _audio.onwaiting = ((web.Event _) => _set(() => _advancing = false)).toJS;
    _audio.onseeking = ((web.Event _) => _set(() => _advancing = false)).toJS;
    _audio.onseeked = ((web.Event _) {
      if (_measuring) {
        _updateDuration();
      }
      // Still no length after the jump: give up and rewind rather than
      // freeze the cursor waiting for one.
      if (_measuring) {
        _measuring = false;
        _audio.currentTime = 0;
      }
      _set(() => _advancing = !_audio.paused);
    }).toJS;
    _audio.onpause = ((web.Event _) {
      _set(() {
        _playing = false;
        _advancing = false;
      });
    }).toJS;
    _audio.onended = ((web.Event _) {
      _set(() {
        _playing = false;
        _advancing = false;
        _position = 0;
      });
    }).toJS;
    _audio.src = widget.url;
    _audio.load();
  }

  void _set(VoidCallback change) {
    if (mounted) {
      setState(change);
    }
  }

  void _updateDuration() {
    var duration = _audio.duration;
    if (!duration.isFinite || duration <= 0) {
      final ranges = _audio.seekable;
      if (ranges.length > 0) {
        duration = ranges.end(ranges.length - 1);
      }
    }
    if (!duration.isFinite || duration <= 0) {
      _measure();
      return;
    }
    if (_measuring) {
      _measuring = false;
      _audio.currentTime = 0;
    }
    _set(() => _duration = duration);
  }

  /// Without a length the waveform cannot seek. Once metadata is in, jump past
  /// the end so the browser finds it; [_updateDuration] then rewinds.
  void _measure() {
    if (_measureTried ||
        _audio.readyState < web.HTMLMediaElement.HAVE_METADATA) {
      return;
    }
    if (_audio.duration != double.infinity) {
      return;
    }
    _measureTried = true;
    _measuring = true;
    _audio.currentTime = _pastTheEnd;
  }

  @override
  void dispose() {
    _audio.pause();
    _audio.src = '';
    super.dispose();
  }

  void _toggle() {
    if (!_audio.paused) {
      _audio.pause();
      return;
    }
    // The button answers at once; the cursor waits for `playing`.
    setState(() => _playing = true);
    _audio.play().toDart.catchError((Object _) {
      _set(() => _playing = false);
      return null;
    });
  }

  void _seek(double seconds) => _audio.currentTime = seconds;

  @override
  Widget build(BuildContext context) {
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
