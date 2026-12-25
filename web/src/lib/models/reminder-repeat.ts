import { L10n } from "@/lib/i18n";

// How a reminder repeats, in the form the server stores:
//
//   weekdays                 Monday to Friday
//   <unit>[:<every>][:done]  weekly, weekly:2, daily:3:done
//
// "done" counts from when the note is marked done rather than from its date.
// Mirrors `models/reminder_repeat.dart` and the server's `repeat.rs`.

export const REPEAT_UNITS = ["daily", "weekly", "monthly", "yearly"] as const;
export type RepeatUnit = (typeof REPEAT_UNITS)[number];

export type ReminderRepeat = "weekdays" | RepeatUnit | `${RepeatUnit}:done` | `${RepeatUnit}:${number}` | `${RepeatUnit}:${number}:done`;

/** What a repeat counts its next turn from. */
export type RepeatFrom = "date" | "done";

/** A repeat taken apart; `unit` is "weekdays" for Monday to Friday. */
export interface RepeatRule {
  readonly unit: RepeatUnit | "weekdays";
  readonly every: number;
  readonly from: RepeatFrom;
}

export const MAX_REPEAT_EVERY = 99;

const DAYS_PER_WEEK = 7;
const MONTHS_PER_YEAR = 12;
const SATURDAY = 6;
const SUNDAY = 0;
const WIRE = /^(daily|weekly|monthly|yearly)(?::([1-9]\d?))?(:done)?$/;

/** The stored form of a rule; an interval of one is left out. */
export function repeatOf(unit: RepeatUnit, every = 1, from: RepeatFrom = "date"): ReminderRepeat {
  return `${unit}${every > 1 ? `:${every}` : ""}${from === "done" ? ":done" : ""}` as ReminderRepeat;
}

export function repeatRule(repeat: ReminderRepeat): RepeatRule {
  if (repeat === "weekdays") {
    return { unit: "weekdays", every: 1, from: "date" };
  }
  const match = WIRE.exec(repeat);
  return { unit: match?.[1] as RepeatUnit, every: Number(match?.[2] ?? 1), from: match?.[3] ? "done" : "date" };
}

/** An unknown repeat, from a newer client, reads as none. */
export function reminderRepeatFromWire(value: unknown): ReminderRepeat | null {
  if (typeof value !== "string") {
    return null;
  }
  return value === "weekdays" || WIRE.test(value) ? (value as ReminderRepeat) : null;
}

export function repeatsAfterDone(repeat: ReminderRepeat | null | undefined): boolean {
  return repeat ? repeatRule(repeat).from === "done" : false;
}

/** "Every 2 weeks", "Every weekday", "3 days after done", in the shown language. */
export function repeatLabel(repeat: ReminderRepeat): string {
  const t = L10n.current;
  const { unit, every, from } = repeatRule(repeat);
  if (from === "done") {
    return t.repeatAfterDone(t.repeatSpan(unit, every));
  }
  return every === 1 ? t.repeatName(unit) : t.repeatEvery(unit, every);
}

/** [first] moved [turns] repeats on, at the same time of day. Months clamp to their last day. */
export function nthRepeat(first: Date, repeat: ReminderRepeat, turns: number): Date {
  const { unit, every } = repeatRule(repeat);
  const at = (year: number, month: number, day: number): Date => new Date(year, month, day, first.getHours(), first.getMinutes());
  const addDays = (days: number): Date => at(first.getFullYear(), first.getMonth(), first.getDate() + days);
  const addMonths = (months: number): Date => {
    const start = new Date(first.getFullYear(), first.getMonth() + months, 1);
    const lastDay = new Date(start.getFullYear(), start.getMonth() + 1, 0).getDate();
    return at(start.getFullYear(), start.getMonth(), Math.min(first.getDate(), lastDay));
  };
  switch (unit) {
    // A turn is a day here; the caller skips the ones on a weekend.
    case "weekdays":
    case "daily":
      return addDays(turns * every);
    case "weekly":
      return addDays(turns * every * DAYS_PER_WEEK);
    case "monthly":
      return addMonths(turns * every);
    case "yearly":
      return addMonths(turns * every * MONTHS_PER_YEAR);
  }
}

/** Whether [repeat] ever falls on [day]. */
export function repeatFallsOn(repeat: ReminderRepeat | null | undefined, day: Date): boolean {
  return repeat !== "weekdays" || (day.getDay() !== SATURDAY && day.getDay() !== SUNDAY);
}

/** [at], or for a weekday repeat the Monday after a weekend it fell on. */
export function firstRepeat(at: Date, repeat: ReminderRepeat | null | undefined): Date {
  let first = at;
  while (!repeatFallsOn(repeat, first)) {
    first = new Date(first.getFullYear(), first.getMonth(), first.getDate() + 1, first.getHours(), first.getMinutes());
  }
  return first;
}

/** When a reminder counted from completion comes back: one interval from today, at its own time of day. */
export function nextAfterDone(at: Date, repeat: ReminderRepeat, now: Date): Date {
  const today = new Date(now.getFullYear(), now.getMonth(), now.getDate(), at.getHours(), at.getMinutes());
  return nthRepeat(today, repeat, 1);
}

const MINUTES_PER_HOUR = 60;
const MS_PER_MINUTE = 60_000;

/**
 * A reminder's time as the server stores it. A repeating one keeps this
 * device's UTC offset, so the server counts weekdays and months on the
 * calendar the person sees.
 */
export function reminderAtToWire(at: Date, repeat: ReminderRepeat | null | undefined): string {
  if (!repeat) {
    return at.toISOString();
  }
  const offset = -at.getTimezoneOffset();
  const pad = (n: number): string => String(n).padStart(2, "0");
  const local = new Date(at.getTime() + offset * MS_PER_MINUTE).toISOString().slice(0, -1);
  const size = Math.abs(offset);
  return `${local}${offset < 0 ? "-" : "+"}${pad(Math.trunc(size / MINUTES_PER_HOUR))}:${pad(size % MINUTES_PER_HOUR)}`;
}
