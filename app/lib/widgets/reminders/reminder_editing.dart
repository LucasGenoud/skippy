import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/l10n.dart';
import '../../models/saved_location.dart';
import '../../state/notes_store.dart';
import '../../state/reminder_agenda.dart';
import '../../state/settings_store.dart';
import '../../util/location_geofences.dart';
import '../../util/location_reminder_grants.dart';
import '../../util/snack.dart';
import '../reminder_picker.dart';
import '../repeat_field.dart';

/// Most location reminders one account may hold at once; the settings store
/// refuses the next one.
const int _maxLocationReminders = 20;

/// Opens the reminder picker for a note and applies the choice.
///
/// A note is reminded at a time or at a place, never both, so choosing one
/// clears the other. [ensureNote] gives an unsaved draft its id before
/// anything is written to it; without it [noteId] must already exist.
///
/// Answers whether the note's reminder changed.
Future<bool> editNoteReminder(
  BuildContext context, {
  required String? noteId,
  String Function()? ensureNote,
}) async {
  final store = context.read<NotesStore>();
  final settings = context.read<SettingsStore>();
  final note = noteId == null ? null : store.noteById(noteId);
  final selection = await ReminderPicker.show(
    context,
    current: note?.reminderAt,
    currentRepeat: note?.reminderRepeat,
    currentLocation: settings.locationReminderForNote(noteId),
    savedLocations: settings.savedLocations,
    locationMonitored: LocationGeofences.supported,
    use24hTime: settings.use24hTime,
    firstWeekday: settings.firstWeekday,
  );
  if (!context.mounted || selection == null) {
    return false;
  }
  String? resolveId() => ensureNote?.call() ?? noteId;

  if (selection.locationId != null) {
    final granted = await ensureLocationReminderGrants();
    if (!context.mounted || !granted) {
      return false;
    }
    final id = resolveId();
    if (id == null) {
      return false;
    }
    final added = settings.setLocationReminder(
      id,
      selection.locationId!,
      selection.locationTrigger!,
      repeats: selection.locationRepeats,
    );
    if (!added) {
      showLocationReminderCap();
      return false;
    }
    store.setReminder(id, null);
    return true;
  }

  // Clearing never needs a draft materialized; setting a time does.
  final id = selection.at == null ? noteId : resolveId();
  if (id == null) {
    return false;
  }
  settings.removeLocationReminder(id);
  store.setReminder(id, selection.at, selection.repeat);
  return true;
}

/// Says why a place reminder was refused: the account already holds as many
/// as the settings store allows.
void showLocationReminderCap() {
  showAppSnack(
    L10n.current.locationReminderCap(_maxLocationReminders),
    icon: Icons.location_disabled_outlined,
    kind: SnackKind.warning,
  );
}

/// Opens the reminder picker for one checklist row and applies the choice.
Future<bool> editItemReminder(
  BuildContext context, {
  required String noteId,
  required String itemId,
}) async {
  final store = context.read<NotesStore>();
  final settings = context.read<SettingsStore>();
  final current = store.noteById(noteId)?.reminderForItem(itemId);
  final selection = await ReminderPicker.show(
    context,
    current: current?.at,
    currentRepeat: current?.repeat,
    subject: ReminderSubject.item,
    use24hTime: settings.use24hTime,
    firstWeekday: settings.firstWeekday,
  );
  if (!context.mounted || selection == null) {
    return false;
  }
  store.setItemReminder(noteId, itemId, selection.at, selection.repeat);
  return true;
}

/// Moves [reminder] to [at], keeping its cadence, or removes it when [at] is
/// null. Works the same for a note's reminder and a checklist row's.
void rescheduleReminder(
  NotesStore store,
  ReminderOccurrence reminder,
  DateTime? at,
) {
  final item = reminder.item;
  if (item == null) {
    store.setReminder(reminder.note.id, at, reminder.repeat);
    return;
  }
  store.setItemReminder(reminder.note.id, item.id, at, reminder.repeat);
}

/// Removes [reminder], offering to put it back.
void removeReminder(BuildContext context, ReminderOccurrence reminder) {
  final store = context.read<NotesStore>();
  rescheduleReminder(store, reminder, null);
  showAppSnack(
    L10n.current.reminderRemoved,
    icon: Icons.notifications_off_outlined,
    actionLabel: L10n.current.undo,
    onAction: () => rescheduleReminder(store, reminder, reminder.at),
  );
}

/// Marks [reminder] done: ticks its checklist row, or moves one counted from
/// completion to its next turn.
void completeReminder(BuildContext context, ReminderOccurrence reminder) {
  final repeat = reminder.repeat;
  if (reminder.item != null) {
    _completeReminderItem(context, reminder);
    return;
  }
  if (repeat == null) {
    return;
  }
  final store = context.read<NotesStore>();
  final next = repeat.nextAfterDone(reminder.at, DateTime.now());
  rescheduleReminder(store, reminder, next);
  showAppSnack(
    L10n.current.doneNextReminder(
      context.read<SettingsStore>().reminderLabel(next),
    ),
    icon: Icons.check_circle_outline,
    actionLabel: L10n.current.undo,
    onAction: () => rescheduleReminder(store, reminder, reminder.at),
  );
}

/// Ticks off the checklist row [reminder] belongs to. The server drops a
/// checked row's reminder, so undoing restores both.
void _completeReminderItem(BuildContext context, ReminderOccurrence reminder) {
  final item = reminder.item;
  if (item == null) {
    return;
  }
  final store = context.read<NotesStore>();
  store.setChecklistItemDone(reminder.note.id, item.id, true);
  showAppSnack(
    L10n.current.checkedOff(reminder.title),
    icon: Icons.check_circle_outline,
    actionLabel: L10n.current.undo,
    onAction: () {
      store.setChecklistItemDone(reminder.note.id, item.id, false);
      rescheduleReminder(store, reminder, reminder.at);
    },
  );
}

/// Removes a note's place reminder, offering to put it back.
void removePlaceReminder(BuildContext context, LocationReminder reminder) {
  final settings = context.read<SettingsStore>();
  settings.removeLocationReminder(reminder.noteId);
  showAppSnack(
    L10n.current.reminderRemoved,
    icon: Icons.location_off_outlined,
    actionLabel: L10n.current.undo,
    onAction: () => settings.setLocationReminder(
      reminder.noteId,
      reminder.locationId,
      reminder.trigger,
      repeats: reminder.repeats,
    ),
  );
}
