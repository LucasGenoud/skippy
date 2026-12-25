/// Answers a button pressed on a reminder, in the isolate the OS starts for
/// it: the app may be closed.
library;

import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import '../l10n/l10n.dart';
import '../models/note.dart';
import '../state/auth_store.dart';
import '../state/checklist_tree.dart';
import '../state/local_cache.dart';
import '../state/notes_cache_doc.dart';
import '../state/pending_operation.dart';
import '../state/pending_operation_executor.dart';
import '../state/reminder_action_queue.dart';
import 'local_notifications.dart';
import 'reminder_actions.dart';
import 'reminder_schedule.dart';

/// Saves the press first, so nothing after it can lose it; then arms the new
/// alarm, which needs no network; then tells the server, so other devices
/// know before this app is next opened.
@pragma('vm:entry-point')
Future<void> onReminderAction(NotificationResponse response) async {
  final action = ReminderAction.values.asNameMap()[response.actionId];
  final target = ScheduledReminder.targetFromPayload(response.payload);
  if (action == null || target == null) {
    return;
  }
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  if (target.language case final language?) {
    L10n.use(Locale(language));
  }
  final op = ReminderActionOp(
    noteId: target.noteId,
    itemId: target.itemId,
    due: target.due,
    action: action,
    pressedAt: DateTime.now(),
  );
  await PrefsReminderActionQueue().add(op);

  final prefs = await SharedPreferences.getInstance();
  await prefs.reload();
  final session = AuthStore.savedSession(prefs);
  if (session == null) {
    return;
  }
  final api = ApiClient(baseUrl: session.baseUrl)..token = session.token;
  final json = await PrefsLocalCache().read(
    notesCacheKey(api.baseUrl, session.userId),
  );
  if (json == null) {
    return;
  }
  final doc = NotesCacheDoc.fromJson(json);
  final note = doc.notes.where((n) => n.id == op.noteId).firstOrNull;
  final change = note == null ? null : resolveReminderAction(note, op);
  if (note == null || change == null) {
    return;
  }
  if (snoozedAlarm(note, op, change) case final alarm?) {
    await LocalNotifications().apply(
      ReminderScheduleDiff(cancel: const [], schedule: [alarm]),
    );
  }

  // An older write still waiting for the app has to go up before this one.
  final write = _writeFor(note, op, change);
  if (write == null || doc.queue.isNotEmpty) {
    return;
  }
  try {
    await PendingOperationExecutor(
      api: api,
      noteById: (id) => id == note.id ? note : null,
      serverUpdatedAt: Map.of(doc.serverUpdatedAt),
    ).run(write);
  } catch (e) {
    // Offline or refused: the saved press is applied when the app opens.
    debugPrint('reminder action not sent: $e');
  }
}

/// [change] as the write the app would have queued, null when the server has
/// nothing to know.
PendingOp? _writeFor(Note note, ReminderActionOp op, ReminderChange change) {
  switch (change) {
    case MoveReminder(:final at, :final repeat):
      final itemId = op.itemId;
      return itemId == null
          ? PendingOp(
              PendingOpKind.patch,
              id: note.id,
              data: {
                'reminder_at': at == null ? null : reminderAtToWire(at, repeat),
                'reminder_repeat': repeat?.wire,
              },
            )
          : PendingOp(
              PendingOpKind.itemReminder,
              id: note.id,
              data: {
                'itemId': itemId,
                'at': at?.toUtc().toIso8601String(),
                'repeat': repeat?.wire,
              },
            );
    case TickItem(:final itemId):
      return PendingOp(
        PendingOpKind.patch,
        id: note.id,
        data: {
          'items': Note.itemsToJson(setDoneCascading(note.items, itemId, true)),
        },
      );
    case SnoozeAlarm():
      return null;
  }
}
