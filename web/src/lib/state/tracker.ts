// A counter or habit note, encoded into its `content`. Ported from
// `state/tracker.dart`.
//
// Both styles keep the same day-by-day log, `{"2026-11-26": 3}`, so turning a
// tally into a habit keeps every day it counted. Days with nothing logged are
// left out. The wire shape is `{"v":1,"style":"count","log":{...}}`.

const FORMAT_VERSION = 1;

/** How a tracker reads its log: a tally (`count`) or ticked-off days (`habit`). */
export type TrackerStyle = "count" | "habit";
export const TRACKER_STYLES: readonly TrackerStyle[] = ["count", "habit"];

const days = (n: number): string => (n === 1 ? "1 day" : `${n} days`);
const pad = (value: number, width: number): string => String(value).padStart(width, "0");

/** The `yyyy-mm-dd` key a local calendar day is logged under. */
function trackerDay(day: Date): string {
  return `${pad(day.getFullYear(), 4)}-${pad(day.getMonth() + 1, 2)}-${pad(day.getDate(), 2)}`;
}

export class Tracker {
  static readonly empty = new Tracker();

  constructor(
    readonly style: TrackerStyle = "count",
    readonly log: Readonly<Record<string, number>> = {},
  ) {}

  /** Everything ever counted. */
  get total(): number {
    return Object.values(this.log).reduce((sum, n) => sum + n, 0);
  }

  on(day: Date): number {
    return this.log[trackerDay(day)] ?? 0;
  }

  /** [by] more (or fewer) on [day], never below zero. */
  add(day: Date, by: number): Tracker {
    const key = trackerDay(day);
    const next = (this.log[key] ?? 0) + by;
    const updated: Record<string, number> = { ...this.log };
    delete updated[key];
    if (next > 0) {
      updated[key] = next;
    }
    return new Tracker(this.style, updated);
  }

  /** Marks [day] done, or undone if it already was. */
  toggle(day: Date): Tracker {
    const count = this.on(day);
    return this.add(day, count > 0 ? -count : 1);
  }

  /** The same tracker with nothing logged. */
  cleared(): Tracker {
    return new Tracker(this.style);
  }

  withStyle(style: TrackerStyle): Tracker {
    return new Tracker(style, this.log);
  }

  /**
   * Days in a row with something logged, ending today. A streak still counts
   * until today is over, so it runs from yesterday when today is not done yet.
   */
  streak(today: Date): number {
    let day = new Date(today.getFullYear(), today.getMonth(), today.getDate());
    if (this.on(day) === 0) {
      day = new Date(day.getFullYear(), day.getMonth(), day.getDate() - 1);
    }
    let length = 0;
    while (this.on(day) > 0) {
      length++;
      day = new Date(day.getFullYear(), day.getMonth(), day.getDate() - 1);
    }
    return length;
  }

  /** Days with something logged in [day]'s month. */
  daysInMonth(day: Date): number {
    const prefix = trackerDay(day).slice(0, 8);
    return Object.keys(this.log).filter((key) => key.startsWith(prefix)).length;
  }

  /** One line saying where the tracker stands, for exports and copies. */
  summary(today: Date): string {
    switch (this.style) {
      case "count":
        return `${this.total} in all, ${this.on(today)} today`;
      case "habit":
        return `${days(this.streak(today))} streak, ${days(this.daysInMonth(today))} this month`;
    }
  }

  /** The note content: empty for a fresh count, so an untouched tracker is an empty note. */
  encode(): string {
    if (Object.keys(this.log).length === 0 && this.style === "count") {
      return "";
    }
    return JSON.stringify({ v: FORMAT_VERSION, style: this.style, log: this.log });
  }

  /** Reads note content back; anything unreadable is an empty tracker. */
  static parse(content: string): Tracker {
    if (content.trim() === "") {
      return Tracker.empty;
    }
    let json: unknown;
    try {
      json = JSON.parse(content);
    } catch {
      return Tracker.empty;
    }
    if (json === null || typeof json !== "object" || Array.isArray(json)) {
      return Tracker.empty;
    }
    const map = json as Record<string, unknown>;
    const style = TRACKER_STYLES.find((s) => s === map.style) ?? "count";
    const log: Record<string, number> = {};
    const rawLog = map.log;
    if (rawLog !== null && typeof rawLog === "object" && !Array.isArray(rawLog)) {
      for (const [key, value] of Object.entries(rawLog as Record<string, unknown>)) {
        if (typeof value === "number" && Number.isInteger(value) && value > 0) {
          log[key] = value;
        }
      }
    }
    return new Tracker(style, log);
  }
}
