import { L10n, calendarNames, type Messages } from "@/lib/i18n";
import { dayOf, type ReminderOccurrence } from "@/lib/state/reminder-agenda";

// Wording of the Reminders view, kept pure so the rules are testable without
// rendering (`reminders_view.dart`). The month grid is the shared
// `MonthCalendar`.

const DAYS_PER_WEEK = 7;
const MS_PER_DAY = 86_400_000;

/** "2 later today · 5 upcoming · 1 at a place", or "Nothing coming up". */
export function remindersSummary(scheduled: readonly ReminderOccurrence[], now: Date, t: Messages = L10n.current, placeCount = 0): string {
  const today = dayOf(now).getTime();
  const upcoming = scheduled.filter((r) => r.at.getTime() > now.getTime());
  const laterToday = upcoming.filter((r) => dayOf(r.at).getTime() === today).length;
  const parts: string[] = [];
  if (laterToday > 0) {
    parts.push(t.laterToday(laterToday));
  }
  if (upcoming.length > 0) {
    parts.push(t.upcomingCount(upcoming.length));
  }
  if (placeCount > 0) {
    parts.push(t.atPlacesCount(placeCount));
  }
  return parts.length === 0 ? t.nothingComingUp : parts.join(" · ");
}

/** Whole calendar days from [from] to [to], so a daylight-saving night still counts as one. */
export function daysBetween(from: Date, to: Date): number {
  const a = Date.UTC(from.getFullYear(), from.getMonth(), from.getDate());
  const b = Date.UTC(to.getFullYear(), to.getMonth(), to.getDate());
  return Math.round((b - a) / MS_PER_DAY);
}

export interface DayHeading {
  readonly title: string;
  readonly subtitle: string;
  /** The one group that is "now", drawn in the accent. */
  readonly isToday: boolean;
}

/** The weekday's full name; the catalogue lists them Monday first, Date.getDay() starts on Sunday. */
function weekdayName(day: Date, t: Messages): string {
  return calendarNames(t).weekdays[(day.getDay() + DAYS_PER_WEEK - 1) % DAYS_PER_WEEK] ?? "";
}

/**
 * A day group's title line: "Today  Wednesday, 7 Oct", "Friday  9 Oct",
 * "14 Nov  Saturday". [formatDate] renders the date in the user's format.
 */
export function dayHeading(day: Date, now: Date, formatDate: (day: Date, withYear: boolean) => string, t: Messages = L10n.current): DayHeading {
  const date = formatDate(day, day.getFullYear() !== now.getFullYear());
  const weekday = weekdayName(day, t);
  const offset = daysBetween(now, day);
  let relative: string | null = null;
  if (offset === -1) {
    relative = t.yesterday;
  } else if (offset === 0) {
    relative = t.today;
  } else if (offset === 1) {
    relative = t.tomorrow;
  } else if (offset > 1 && offset < DAYS_PER_WEEK) {
    relative = weekday;
  }
  if (relative === null) {
    return { title: date, subtitle: weekday, isToday: false };
  }
  return { title: relative, subtitle: relative === weekday ? date : `${weekday}, ${date}`, isToday: offset === 0 };
}

/** Which of the agenda's empty states applies (`_agenda`). */
export function emptyAgendaMessage(searching: boolean, t: Messages = L10n.current, placeCount = 0): string {
  if (searching) {
    return t.noMatchingReminders;
  }
  return placeCount === 0 ? t.emptyReminders : t.nothingScheduled;
}
