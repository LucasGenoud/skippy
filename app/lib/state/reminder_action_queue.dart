import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../util/reminder_actions.dart';

/// Presses on reminder notifications, kept until the app has applied them.
abstract class ReminderActionQueue {
  Future<void> add(ReminderActionOp op);

  /// Oldest first.
  Future<List<ReminderActionOp>> pending();
  Future<void> remove(ReminderActionOp op);

  /// Forgets every press. For sign-out: they belong to the last account.
  Future<void> clear();
}

/// One entry per press rather than one list, so the background isolate adding
/// and the app removing never overwrite each other. The uncached preferences,
/// because each side has to see what the other just wrote.
class PrefsReminderActionQueue implements ReminderActionQueue {
  static const String _prefix = 'reminder_action:';

  static String _keyOf(ReminderActionOp op) =>
      '$_prefix${op.pressedAt.millisecondsSinceEpoch}:'
      '${op.noteId}:${op.itemId ?? ''}';

  @override
  Future<void> add(ReminderActionOp op) =>
      SharedPreferencesAsync().setString(_keyOf(op), jsonEncode(op.toJson()));

  @override
  Future<List<ReminderActionOp>> pending() async {
    try {
      final prefs = SharedPreferencesAsync();
      final keys = await _keys(prefs);
      return [
        for (final key in keys)
          if (await prefs.getString(key) case final raw?)
            ReminderActionOp.fromJson(
              (jsonDecode(raw) as Map).cast<String, dynamic>(),
            ),
      ];
    } catch (e) {
      // Arming alarms must not depend on this; the next pass reads again.
      debugPrint('reminder actions unreadable: $e');
      return const [];
    }
  }

  @override
  Future<void> remove(ReminderActionOp op) =>
      SharedPreferencesAsync().remove(_keyOf(op));

  @override
  Future<void> clear() async {
    try {
      final prefs = SharedPreferencesAsync();
      for (final key in await _keys(prefs)) {
        await prefs.remove(key);
      }
    } catch (e) {
      debugPrint('reminder actions not cleared: $e');
    }
  }

  static Future<List<String>> _keys(SharedPreferencesAsync prefs) async => [
    for (final key in await prefs.getKeys())
      if (key.startsWith(_prefix)) key,
  ]..sort();
}
