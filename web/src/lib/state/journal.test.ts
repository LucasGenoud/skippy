import { describe, expect, it } from "vitest";
import { makeNote, type Note } from "@/lib/models";
import { journalCounts, journalDays, journalStreak, latestMonth, onThisDay } from "./journal";

// Ported from the rules group of `app/test/journal_test.dart`.

const note = (id: string, created: Date, updated: Date = created): Note =>
  makeNote({ id, workspaceId: "w-default", collectionId: "journal", title: id, createdAt: created, updatedAt: updated });

const nov = new Date(2026, 10, 1);
const dec = new Date(2026, 11, 1);

describe("journal", () => {
  it("groups a month by day, newest day and newest note first", () => {
    const notes = [
      note("a", new Date(2026, 10, 3, 9)),
      note("b", new Date(2026, 10, 3, 18)),
      note("c", new Date(2026, 10, 20, 7)),
      note("october", new Date(2026, 9, 31, 23)),
      note("december", new Date(2026, 11, 1)),
    ];
    const days = journalDays(notes, "created", nov, dec);
    expect(days.map((d) => d.day)).toEqual([new Date(2026, 10, 20), new Date(2026, 10, 3)]);
    expect(days[1]?.notes.map((n) => n.id)).toEqual(["b", "a"]);
  });

  it("files a note by its last edit on the edited basis", () => {
    const notes = [note("old", new Date(2026, 7, 1), new Date(2026, 10, 29, 10))];
    expect(journalDays(notes, "created", nov, dec)).toEqual([]);
    expect(journalDays(notes, "edited", nov, dec)[0]?.day).toEqual(new Date(2026, 10, 29));
  });

  it("counts notes per local day within the range", () => {
    const notes = [note("a", new Date(2026, 10, 3, 9)), note("b", new Date(2026, 10, 3, 18)), note("c", new Date(2026, 11, 3))];
    expect(journalCounts(notes, "created", nov, dec)).toEqual(new Map([[new Date(2026, 10, 3).getTime(), 2]]));
  });

  it("finds the same date in earlier years only, leap days only to leap days", () => {
    const notes = [
      note("2024", new Date(2024, 10, 29, 8)),
      note("2025", new Date(2025, 10, 29, 8)),
      note("today", new Date(2026, 10, 29, 8)),
      note("other day", new Date(2025, 10, 28)),
    ];
    expect(onThisDay(notes, "created", new Date(2026, 10, 29)).map((n) => n.id)).toEqual(["2025", "2024"]);
    const leap = [note("leap", new Date(2024, 1, 29)), note("march", new Date(2023, 2, 1))];
    expect(onThisDay(leap, "created", new Date(2028, 1, 29)).map((n) => n.id)).toEqual(["leap"]);
  });

  it("counts a streak back from today, or yesterday while today is unwritten", () => {
    const now = new Date(2026, 10, 29, 12);
    const notes = [note("a", new Date(2026, 10, 28)), note("b", new Date(2026, 10, 27)), note("c", new Date(2026, 10, 25))];
    expect(journalStreak(notes, "created", now)).toBe(2);
    expect(journalStreak([...notes, note("d", new Date(2026, 10, 29, 8))], "created", now)).toBe(3);
    const across = [note("x", new Date(2026, 11, 1)), note("y", new Date(2026, 10, 30))];
    expect(journalStreak(across, "created", new Date(2026, 11, 1, 9))).toBe(2);
  });

  it("names the newest note's month", () => {
    expect(latestMonth([], "created")).toBeNull();
    expect(latestMonth([note("a", new Date(2026, 4, 9)), note("b", new Date(2026, 8, 2))], "created")).toEqual(new Date(2026, 8, 1));
  });
});
