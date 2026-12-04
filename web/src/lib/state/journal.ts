import type { Note } from "@/lib/models/note";
import { dayOf } from "./reminder-agenda";

// The rules behind the calendar layout (`calendar` collections), which files
// a collection's notes on the days they were written or last edited, like
// entries in a journal. Ported from `state/journal.dart`.

/** Which of a note's dates places it on the calendar. */
export type JournalDate = "created" | "edited";

/** One day of entries, newest first. */
export interface JournalDay {
  /** Local midnight. */
  readonly day: Date;
  readonly notes: readonly Note[];
}

/** When [note] falls on the calendar. */
export function journalTime(note: Note, by: JournalDate): Date {
  return by === "created" ? note.createdAt : note.updatedAt;
}

const within = (at: Date, from: Date, to: Date): boolean => at.getTime() >= from.getTime() && at.getTime() < to.getTime();
const newestFirst = (by: JournalDate) => (a: Note, b: Note) => journalTime(b, by).getTime() - journalTime(a, by).getTime();

/** Days with notes, newest first, with optional inclusive start and exclusive end. */
export function journalDays(notes: Iterable<Note>, by: JournalDate, from?: Date, to?: Date): JournalDay[] {
  const inRange = [...notes]
    .filter((note) => {
      const at = journalTime(note, by).getTime();
      return (from === undefined || at >= from.getTime()) && (to === undefined || at < to.getTime());
    })
    .sort(newestFirst(by));
  const days: { day: Date; notes: Note[] }[] = [];
  for (const note of inRange) {
    const day = dayOf(journalTime(note, by));
    const last = days[days.length - 1];
    if (!last || last.day.getTime() !== day.getTime()) {
      days.push({ day, notes: [note] });
      continue;
    }
    last.notes.push(note);
  }
  return days;
}

/** How many notes fall on each day from [from] to [to], keyed by local-midnight ms. */
export function journalCounts(notes: Iterable<Note>, by: JournalDate, from: Date, to: Date): Map<number, number> {
  const counts = new Map<number, number>();
  for (const note of notes) {
    const at = journalTime(note, by);
    if (!within(at, from, to)) {
      continue;
    }
    const key = dayOf(at).getTime();
    counts.set(key, (counts.get(key) ?? 0) + 1);
  }
  return counts;
}

/**
 * Notes from the same date as [day] in earlier years, most recent year first.
 * A 29 February looks back only to other leap days.
 */
export function onThisDay(notes: Iterable<Note>, by: JournalDate, day: Date): Note[] {
  return [...notes]
    .filter((n) => {
      const at = journalTime(n, by);
      return at.getFullYear() < day.getFullYear() && at.getMonth() === day.getMonth() && at.getDate() === day.getDate();
    })
    .sort(newestFirst(by));
}

/**
 * Consecutive days with at least one note, counting back from today, or from
 * yesterday while today is still unwritten. Zero when neither has one.
 */
export function journalStreak(notes: Iterable<Note>, by: JournalDate, now: Date): number {
  const written = new Set<number>();
  for (const note of notes) {
    written.add(dayOf(journalTime(note, by)).getTime());
  }
  let day = dayOf(now);
  if (!written.has(day.getTime())) {
    day = new Date(day.getFullYear(), day.getMonth(), day.getDate() - 1);
  }
  let streak = 0;
  while (written.has(day.getTime())) {
    streak++;
    day = new Date(day.getFullYear(), day.getMonth(), day.getDate() - 1);
  }
  return streak;
}

/** The first day of the most recent note's month, to jump to from an empty one. */
export function latestMonth(notes: Iterable<Note>, by: JournalDate): Date | null {
  let latest: Date | null = null;
  for (const note of notes) {
    const at = journalTime(note, by);
    if (latest === null || at.getTime() > latest.getTime()) {
      latest = at;
    }
  }
  return latest === null ? null : new Date(latest.getFullYear(), latest.getMonth(), 1);
}
