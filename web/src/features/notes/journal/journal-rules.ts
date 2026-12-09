import { addDays, addMonths, differenceInCalendarDays, startOfDay, startOfMonth } from "date-fns";
import type { Note } from "@/lib/models/note";
import { journalCounts, journalDays, journalStreak, onThisDay, type JournalDate, type JournalDay } from "@/lib/state/journal";

// The decisions the journal (calendar layout) makes about what to show, kept
// pure so they can be tested without rendering (`journal_view.dart`).

/** Whether the calendar and the timeline share the width or stack. */
export type JournalPanes = "one" | "two";

export const nextMonth = (month: Date, by = 1): Date => startOfMonth(addMonths(startOfMonth(month), by));
const sameDay = (a: Date | null, b: Date | null): boolean => a !== null && b !== null && a.getTime() === b.getTime();

export interface DayWords {
  readonly today: string;
  readonly yesterday: string;
  /** Monday first. */
  readonly weekdays: readonly string[];
  readonly formatDate: (day: Date, withYear: boolean) => string;
}

/** A day's title line (`_DayHeader`): "Today  Sunday, 29 Nov", "Friday  27 Nov", "12 Oct  Monday". */
export function dayHeading(day: Date, now: Date, words: DayWords): { title: string; subtitle: string; isToday: boolean } {
  const date = words.formatDate(day, day.getFullYear() !== now.getFullYear());
  const weekday = words.weekdays[(day.getDay() + 6) % 7] ?? "";
  const offset = differenceInCalendarDays(day, now);
  const relative = offset === 0 ? words.today : offset === -1 ? words.yesterday : offset < -1 && offset > -7 ? weekday : null;
  if (relative === null) {
    return { title: date, subtitle: weekday, isToday: false };
  }
  return { title: relative, subtitle: relative === weekday ? date : `${weekday}, ${date}`, isToday: offset === 0 };
}

export interface SummaryWords {
  readonly written: (count: number) => string;
  readonly edited: (count: number) => string;
  readonly streak: (days: number) => string;
}

/** "12 notes written · 4-day streak": the month's count, and the streak while counting by creation. */
export function journalSummary(notes: readonly Note[], by: JournalDate, month: Date, now: Date, words: SummaryWords): string {
  let count = 0;
  for (const n of journalCounts(notes, by, month, nextMonth(month)).values()) {
    count += n;
  }
  const parts = [by === "created" ? words.written(count) : words.edited(count)];
  const streak = by === "created" ? journalStreak(notes, by, now) : 0;
  if (streak > 1) {
    parts.push(words.streak(streak));
  }
  return parts.join(" · ");
}

export interface TimelineInput {
  readonly notes: readonly Note[];
  readonly by: JournalDate;
  readonly month: Date;
  readonly selectedDay: Date | null;
  readonly now: Date;
  readonly searching: boolean;
  readonly panes: JournalPanes;
  /** Whether the view can write a note in place (a composer exists). */
  readonly canCompose: boolean;
}

export interface TimelinePlan {
  /** The composer leads: today is showing and nothing is being searched. */
  readonly writesToday: boolean;
  /** Earlier years' notes from this date, shown in the timeline (one pane only; two panes keep them under the calendar). */
  readonly lookBack: readonly Note[];
  /** Where the look back sits: before the days (the month), after the picked day, or nowhere. */
  readonly lookBackAt: "before" | "after" | null;
  /** The month's days, or just the picked one (possibly with no notes). */
  readonly days: readonly JournalDay[];
  /** The month holds nothing (only without a picked day). */
  readonly emptyMonth: boolean;
}

/** The month's days, or the picked day, and what surrounds them (`_timeline`). */
export function timelinePlan(input: TimelineInput): TimelinePlan {
  const { notes, by, month, selectedDay, now, searching, panes, canCompose } = input;
  const today = startOfDay(now);
  const thisMonth = month.getTime() === startOfMonth(today).getTime();
  const writesToday = canCompose && !searching && thisMonth && (selectedDay === null || sameDay(selectedDay, today));
  const lookBack = panes === "one" && !searching ? onThisDay(notes, by, selectedDay ?? today) : [];
  const showLookBack = lookBack.length > 0 && (selectedDay !== null || thisMonth);

  if (selectedDay !== null) {
    const found = journalDays(notes, by, selectedDay, startOfDay(addDays(selectedDay, 1)));
    return {
      writesToday,
      lookBack: showLookBack ? lookBack : [],
      lookBackAt: showLookBack ? "after" : null,
      days: [{ day: selectedDay, notes: found[0]?.notes ?? [] }],
      emptyMonth: false,
    };
  }

  const days = journalDays(notes, by, month, nextMonth(month));
  return {
    writesToday,
    lookBack: showLookBack ? lookBack : [],
    lookBackAt: showLookBack ? "before" : null,
    days,
    emptyMonth: days.length === 0,
  };
}

/** The first line a look-back row names a note by: its title, else its first line of text. */
export function lookBackTitle(note: Note, prose: string, untitled: string): string {
  const title = note.title.trim();
  if (title !== "") {
    return title;
  }
  const firstLine = prose.trim().split("\n")[0]?.trim() ?? "";
  return firstLine === "" ? untitled : firstLine;
}
