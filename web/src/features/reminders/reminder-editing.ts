import { BellOff, CalendarDays, CircleCheck, MapPinOff, MapPinX } from "@/lib/theme/material-icons";

import type { PlaceChoice } from "@/components/common/reminder-picker";
import { formatMediumWhen, type ReminderValue } from "@/components/common/reminder-format";
import { showAppSnack } from "@/components/common/snack";
import { movedToDay, occurrenceTitle, type ReminderOccurrence } from "@/lib/state/reminder-agenda";
import { L10n } from "@/lib/i18n";
import { nextAfterDone } from "@/lib/models/reminder-repeat";
import { LOCATION_REMINDER_CAP, type LocationReminder } from "@/lib/models";
import type { NotesStore, SettingsStore } from "@/lib/store";

// What a reminder row can do to its reminder (`reminder_editing.dart`). The
// same calls serve a note's own reminder and a checklist row's.

/** Moves [reminder] to [at] keeping its cadence, or removes it when [at] is null. */
export function rescheduleReminder(notes: NotesStore, reminder: ReminderOccurrence, at: Date | null): void {
  const item = reminder.item;
  if (item === null) {
    notes.setReminder(reminder.note.id, at, reminder.repeat);
    return;
  }
  notes.setItemReminder(reminder.note.id, item.id, at, reminder.repeat);
}

/** Removes [reminder], offering to put it back. */
export function removeReminder(notes: NotesStore, reminder: ReminderOccurrence): void {
  rescheduleReminder(notes, reminder, null);
  showAppSnack(L10n.current.reminderRemoved, { icon: BellOff, undo: () => rescheduleReminder(notes, reminder, reminder.at) });
}

/** Marks [reminder] done: ticks its checklist row, or moves one counted from completion to its next turn. */
export function completeReminder(notes: NotesStore, reminder: ReminderOccurrence, use24h: boolean): void {
  if (reminder.item !== null) {
    completeReminderItem(notes, reminder);
    return;
  }
  if (reminder.repeat === null) {
    return;
  }
  const next = nextAfterDone(reminder.at, reminder.repeat, new Date());
  rescheduleReminder(notes, reminder, next);
  showAppSnack(L10n.current.doneNextReminder(formatMediumWhen(next, use24h)), {
    icon: CircleCheck,
    undo: () => rescheduleReminder(notes, reminder, reminder.at),
  });
}

/** Ticks off the row [reminder] belongs to. The server drops a checked row's reminder, so undo restores both. */
function completeReminderItem(notes: NotesStore, reminder: ReminderOccurrence): void {
  const item = reminder.item;
  if (item === null) {
    return;
  }
  notes.setChecklistItemDone(reminder.note.id, item.id, true);
  showAppSnack(L10n.current.checkedOff(occurrenceTitle(reminder)), {
    icon: CircleCheck,
    undo: () => {
      notes.setChecklistItemDone(reminder.note.id, item.id, false);
      rescheduleReminder(notes, reminder, reminder.at);
    },
  });
}

/** Carries [reminder] onto [day], keeping its time of day. */
export function moveReminderToDay(notes: NotesStore, reminder: ReminderOccurrence, day: Date, dayLabel: string): void {
  rescheduleReminder(notes, reminder, movedToDay(reminder.at, day));
  showAppSnack(L10n.current.movedToDate(dayLabel), { icon: CalendarDays, undo: () => rescheduleReminder(notes, reminder, reminder.at) });
}

/** Clears every reminder in [earlier], offering to put them all back. */
export function clearReminders(notes: NotesStore, earlier: readonly ReminderOccurrence[]): void {
  for (const reminder of earlier) {
    rescheduleReminder(notes, reminder, null);
  }
  showAppSnack(L10n.current.clearedPastReminders(earlier.length), {
    icon: BellOff,
    undo: () => {
      for (const reminder of earlier) {
        rescheduleReminder(notes, reminder, reminder.at);
      }
    },
  });
}

// A note is reminded at a time or at a place, never both, so setting one
// clears the other.

/** Sets the note's time reminder, or with null removes whichever it has. */
export function setNoteTimeReminder(notes: NotesStore, settings: SettingsStore, noteId: string, value: ReminderValue | null): void {
  settings.removeLocationReminder(noteId);
  notes.setReminder(noteId, value?.at ?? null, value?.repeat ?? null);
}

/** Sets the note's place reminder. False, with a snack saying why, at the cap. */
export function setNotePlaceReminder(notes: NotesStore, settings: SettingsStore, noteId: string, choice: PlaceChoice): boolean {
  if (!settings.setLocationReminder(noteId, choice.locationId, choice.trigger, choice.repeats)) {
    showLocationReminderCap();
    return false;
  }
  if (notes.noteById(noteId)?.reminderAt) {
    notes.setReminder(noteId, null);
  }
  return true;
}

/** Says why a place reminder was refused. */
export function showLocationReminderCap(): void {
  showAppSnack(L10n.current.locationReminderCap(LOCATION_REMINDER_CAP), { icon: MapPinX, kind: "warning" });
}

/** Removes a note's place reminder, offering to put it back. */
export function removePlaceReminder(settings: SettingsStore, reminder: LocationReminder): void {
  settings.removeLocationReminder(reminder.noteId);
  showAppSnack(L10n.current.reminderRemoved, {
    icon: MapPinOff,
    undo: () => settings.setLocationReminder(reminder.noteId, reminder.locationId, reminder.trigger, reminder.repeats),
  });
}
