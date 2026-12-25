/// The buttons on a reminder's notification and what each one does. Pure
/// rules: the background handler and the app both go through them, so an
/// answer means the same thing whichever of them gets to it first.
library;

import '../l10n/l10n.dart';
import '../models/note.dart';

/// A button on a reminder. Its name is stored in alarms already armed, so it
/// never changes.
enum ReminderAction {
  done,
  snoozeHour,
  snoozeTomorrow;

  String get label => switch (this) {
    done => L10n.current.notifyDone,
    snoozeHour => L10n.current.notifySnoozeHour,
    snoozeTomorrow => L10n.current.tomorrow,
  };
}

/// One press of a button, kept until the app has seen it.
class ReminderActionOp {
  final String noteId;

  /// The checklist row the reminder was on, null for the note's own.
  final String? itemId;

  /// When the reminder was due. One that has moved since is not the one that
  /// was answered.
  final DateTime due;
  final ReminderAction action;
  final DateTime pressedAt;

  const ReminderActionOp({
    required this.noteId,
    required this.due,
    required this.action,
    required this.pressedAt,
    this.itemId,
  });

  Map<String, dynamic> toJson() => {
    'note': noteId,
    if (itemId != null) 'item': itemId,
    'due': due.millisecondsSinceEpoch,
    'action': action.name,
    'pressed_at': pressedAt.millisecondsSinceEpoch,
  };

  factory ReminderActionOp.fromJson(Map<String, dynamic> json) =>
      ReminderActionOp(
        noteId: json['note'] as String,
        itemId: json['item'] as String?,
        due: DateTime.fromMillisecondsSinceEpoch(json['due'] as int),
        action: ReminderAction.values.byName(json['action'] as String),
        pressedAt: DateTime.fromMillisecondsSinceEpoch(
          json['pressed_at'] as int,
        ),
      );

  /// When a snooze comes back: an hour from the press, or tomorrow at the
  /// time the reminder was for.
  DateTime get snoozedUntil {
    final time = due.toLocal();
    return action == ReminderAction.snoozeTomorrow
        ? DateTime(
            pressedAt.year,
            pressedAt.month,
            pressedAt.day + 1,
            time.hour,
            time.minute,
          )
        : pressedAt.add(const Duration(hours: 1));
  }
}

/// What a press changes.
sealed class ReminderChange {
  const ReminderChange();
}

/// The reminder moves to [at], or goes away when that is null.
class MoveReminder extends ReminderChange {
  final DateTime? at;
  final ReminderRepeat? repeat;

  const MoveReminder(this.at, [this.repeat]);
}

/// The checklist row is ticked, which takes its reminder with it.
class TickItem extends ReminderChange {
  final String itemId;

  const TickItem(this.itemId);
}

/// One more alarm on this device. The reminder keeps its own schedule.
class SnoozeAlarm extends ReminderChange {
  final DateTime at;

  const SnoozeAlarm(this.at);
}

/// What [op] still has to change on [note], null when nothing: it was already
/// applied, the reminder has moved on, or it comes back by itself.
ReminderChange? resolveReminderAction(Note note, ReminderActionOp op) {
  if (note.trashed) {
    return null;
  }
  final itemId = op.itemId;
  final row = itemId == null ? null : note.itemReminders[itemId];
  final at = itemId == null ? note.reminderAt : row?.at;
  final repeat = itemId == null ? note.reminderRepeat : row?.repeat;
  if (at == null) {
    return null;
  }
  final done = op.action == ReminderAction.done;
  if (done && itemId != null) {
    return TickItem(itemId);
  }
  // The server moves this one on by itself, so its date says nothing about
  // whether the press was seen.
  if (repeat != null && !repeat.isAfterDone) {
    return done ? null : SnoozeAlarm(op.snoozedUntil);
  }
  if (at.millisecondsSinceEpoch != op.due.millisecondsSinceEpoch) {
    return null;
  }
  if (!done) {
    return MoveReminder(op.snoozedUntil, repeat);
  }
  return repeat == null
      ? const MoveReminder(null)
      : MoveReminder(repeat.nextAfterDone(at.toLocal(), op.pressedAt), repeat);
}
