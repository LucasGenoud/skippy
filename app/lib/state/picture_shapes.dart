import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../util/attachment_image.dart';

/// The width over height of every note picture seen on this device, so one
/// opened again gets its real room at once instead of pushing the note around
/// when it arrives. Attachment bytes never change, so a shape stays true.
///
/// Kept across launches once [load] has run. (Web: `note-image.tsx`.)
class PictureShapes {
  PictureShapes._();

  static final PictureShapes instance = PictureShapes._();

  static const String _storeKey = 'skippy_picture_shapes';
  static const int _cap = 400;

  /// By attachment id, or by provider for a picture that is not a file.
  final Map<Object, double> _shapes = {};
  SharedPreferences? _prefs;
  bool _saving = false;
  bool _changed = false;

  static Object _keyOf(ImageProvider picture) =>
      picture is AttachmentImage ? picture.attachmentId : picture;

  double? of(ImageProvider picture) => _shapes[_keyOf(picture)];

  double? ofAttachment(String id) => _shapes[id];

  void learn(ImageProvider picture, double shape) =>
      _learn(_keyOf(picture), shape);

  void learnAttachment(String id, double shape) => _learn(id, shape);

  void _learn(Object key, double shape) {
    if (!shape.isFinite || shape <= 0 || _shapes[key] == shape) {
      return;
    }

    // Re-inserted to the end, so the oldest falls off first.
    _shapes
      ..remove(key)
      ..[key] = shape;
    if (_shapes.length > _cap) {
      _shapes.remove(_shapes.keys.first);
    }
    _changed = true;
    _save();
  }

  /// Reads what earlier launches learnt. Shapes learnt meanwhile win.
  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = jsonDecode(prefs.getString(_storeKey) ?? '{}');
      if (stored is Map<String, dynamic>) {
        for (final MapEntry(:key, :value) in stored.entries) {
          if (value is num && value > 0) {
            _shapes.putIfAbsent(key, value.toDouble);
          }
        }
      }
      _prefs = prefs;
    } catch (_) {
      // Unreadable: shapes are learnt again.
    }
    await _save();
  }

  /// Writes once for a burst of pictures arriving together.
  Future<void> _save() async {
    final prefs = _prefs;
    if (prefs == null || _saving) {
      return;
    }

    _saving = true;
    try {
      while (_changed) {
        _changed = false;
        await prefs.setString(
          _storeKey,
          jsonEncode({
            for (final MapEntry(:key, :value) in _shapes.entries)
              if (key is String) key: value,
          }),
        );
      }
    } catch (_) {
      // Storage refused: they are still known until the app closes.
    } finally {
      _saving = false;
    }
  }

  /// Forgets everything held in memory, as a new launch would.
  @visibleForTesting
  void reset() {
    _shapes.clear();
    _prefs = null;
    _changed = false;
  }
}
