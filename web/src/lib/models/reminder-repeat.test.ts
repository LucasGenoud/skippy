import { describe, expect, it } from "vitest";

import { firstRepeat, nextAfterDone, nthRepeat, reminderAtToWire, reminderRepeatFromWire, repeatLabel, repeatOf, repeatRule } from "./reminder-repeat";

describe("reminder repeats", () => {
  it("reads only the spellings the server stores", () => {
    for (const valid of ["daily", "weekdays", "weekly:2", "daily:3:done", "monthly:done", "yearly:99"]) {
      expect(reminderRepeatFromWire(valid)).toBe(valid);
    }
    for (const invalid of ["hourly", "weekly:0", "weekly:02", "weekly:100", "weekdays:done", "", null]) {
      expect(reminderRepeatFromWire(invalid)).toBeNull();
    }
  });

  it("round-trips a rule, leaving out an interval of one", () => {
    expect(repeatOf("weekly", 1)).toBe("weekly");
    expect(repeatOf("daily", 3, "done")).toBe("daily:3:done");
    expect(repeatRule("daily:3:done")).toEqual({ unit: "daily", every: 3, from: "done" });
  });

  it("names each repeat", () => {
    expect(repeatLabel("weekdays")).toBe("Every weekday");
    expect(repeatLabel("weekly:2")).toBe("Every 2 weeks");
    expect(repeatLabel("daily:done")).toBe("1 day after done");
  });

  it("moves by its interval and clamps short months", () => {
    expect(nthRepeat(new Date(2026, 11, 1, 9), "weekly:2", 1)).toEqual(new Date(2026, 11, 15, 9));
    expect(nthRepeat(new Date(2026, 0, 31, 9), "monthly", 1)).toEqual(new Date(2026, 1, 28, 9));
  });

  it("counts from completion at the reminder's own time", () => {
    const due = new Date(2026, 11, 1, 9);
    expect(nextAfterDone(due, "daily:3:done", new Date(2026, 11, 10, 22))).toEqual(new Date(2026, 11, 13, 9));
  });

  it("starts a weekday repeat after the weekend", () => {
    expect(firstRepeat(new Date(2026, 11, 26, 9), "weekdays")).toEqual(new Date(2026, 11, 28, 9));
    expect(firstRepeat(new Date(2026, 11, 26, 9), "weekly")).toEqual(new Date(2026, 11, 26, 9));
  });

  it("keeps the device's offset on a repeating reminder's time", () => {
    const at = new Date(2026, 11, 1, 9);
    expect(reminderAtToWire(at, null)).toBe(at.toISOString());
    const wire = reminderAtToWire(at, "weekdays");
    expect(wire).toMatch(/^2026-12-01T09:00:00\.000[+-]\d\d:\d\d$/);
    expect(new Date(wire)).toEqual(at);
  });
});
