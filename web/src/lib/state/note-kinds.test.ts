import { describe, expect, it } from "vitest";
import { holdsData, makeNote, noteKindFromWire, noteProse } from "@/lib/models";
import { Drawing, simplifyStroke, type Stroke } from "./drawing";
import { Tracker } from "./tracker";

// Ported from `app/test/drawing_test.dart` and `tracker_test.dart`.

describe("drawing", () => {
  const line: Stroke = {
    color: 0xe5484d,
    width: 8,
    points: [
      { x: 10, y: 20 },
      { x: 110, y: 20 },
      { x: 110, y: 220 },
    ],
  };
  const dot: Stroke = { color: null, width: 4, points: [{ x: 500, y: 500 }] };

  it("survives encoding, as whole units with deltas", () => {
    const encoded = new Drawing([line, dot]).encode();
    expect(encoded).toContain('"p":[10,20,100,0,0,200]');
    const back = Drawing.parse(encoded);
    expect(back.strokes).toHaveLength(2);
    expect(back.strokes[0]).toMatchObject({ color: 0xe5484d, width: 8, points: line.points });
    expect(back.strokes[1]).toMatchObject({ color: null, points: dot.points });
  });

  it("encodes a blank sheet as no content, and reads anything unreadable as blank", () => {
    expect(Drawing.empty.encode()).toBe("");
    expect(Drawing.parse("").isEmpty).toBe(true);
    expect(Drawing.parse("not json").isEmpty).toBe(true);
    expect(Drawing.parse('{"s":[{"p":"x"}]}').isEmpty).toBe(true);
    expect(Drawing.parse("[1,2]").isEmpty).toBe(true);
  });

  it("erases only the strokes it touches, else returns the same drawing", () => {
    const drawing = new Drawing([line, dot]);
    expect(drawing.eraseAt({ x: 60, y: 24 }, 2).strokes).toEqual([dot]);
    expect(drawing.eraseAt({ x: 800, y: 50 }, 2)).toBe(drawing);
  });

  it("measures its height and bounds, stroke edges included", () => {
    expect(new Drawing([line]).contentHeight).toBe(224);
    expect(new Drawing([line, dot]).bounds).toEqual({ left: 6, top: 16, right: 502, bottom: 502 });
    expect(Drawing.empty.bounds).toEqual({ left: 0, top: 0, right: 0, bottom: 0 });
  });

  it("simplifies a stroke to its corners", () => {
    const samples = [...Array.from({ length: 101 }, (_, x) => ({ x, y: 0 })), ...Array.from({ length: 100 }, (_, i) => ({ x: 100, y: i + 1 }))];
    expect(simplifyStroke(samples)).toEqual([
      { x: 0, y: 0 },
      { x: 100, y: 0 },
      { x: 100, y: 100 },
    ]);
  });

  it("has no prose for search, exports or previews", () => {
    const note = makeNote({ id: "n", kind: noteKindFromWire("drawing"), content: new Drawing([line]).encode() });
    expect(note.kind).toBe("drawing");
    expect(holdsData(note.kind)).toBe(true);
    expect(noteProse(note)).toBe("");
  });
});

describe("tracker", () => {
  const today = new Date(2026, 10, 26, 15, 30);
  const daysAgo = (n: number): Date => new Date(2026, 10, 26 - n);

  it("counts per day and in total, never below zero", () => {
    let t = Tracker.empty.add(today, 1).add(today, 1).add(daysAgo(3), 5);
    expect(t.on(today)).toBe(2);
    expect(t.total).toBe(7);
    t = t.add(today, -5);
    expect(t.on(today)).toBe(0);
    expect("2026-11-26" in t.log).toBe(false);
    expect(t.total).toBe(5);
  });

  it("survives encoding, keyed by local day; an untouched count is no content", () => {
    const back = Tracker.parse(Tracker.empty.add(today, 3).withStyle("habit").encode());
    expect(back.style).toBe("habit");
    expect(back.log).toEqual({ "2026-11-26": 3 });
    expect(Tracker.empty.encode()).toBe("");
    expect(Tracker.empty.withStyle("habit").encode()).not.toBe("");
  });

  it("reads unreadable content as an empty count", () => {
    expect(Tracker.parse("nope").log).toEqual({});
    expect(Tracker.parse('{"log":{"x":"y","2026-01-01":-2}}').log).toEqual({});
    expect(Tracker.parse('{"style":"weird"}').style).toBe("count");
  });

  it("toggles a day done and undone", () => {
    expect(Tracker.empty.add(today, 4).toggle(today).on(today)).toBe(0);
    expect(Tracker.empty.toggle(today).on(today)).toBe(1);
  });

  it("runs a streak back from today, or from yesterday until today ends, across months", () => {
    let t = Tracker.empty.toggle(daysAgo(1)).toggle(daysAgo(2)).toggle(daysAgo(4));
    expect(t.streak(today)).toBe(2);
    t = t.toggle(today);
    expect(t.streak(today)).toBe(3);
    expect(Tracker.empty.toggle(daysAgo(2)).streak(today)).toBe(0);
    const across = Tracker.empty
      .toggle(new Date(2026, 11, 1))
      .toggle(new Date(2026, 10, 30))
      .toggle(new Date(2026, 10, 29));
    expect(across.streak(new Date(2026, 11, 1))).toBe(3);
  });

  it("counts days in a month and sums itself up", () => {
    const t = Tracker.empty
      .toggle(new Date(2026, 10, 1))
      .toggle(new Date(2026, 10, 30))
      .toggle(new Date(2026, 11, 1));
    expect(t.daysInMonth(today)).toBe(2);
    expect(Tracker.empty.add(today, 2).add(daysAgo(5), 3).summary(today)).toBe("5 in all, 2 today");
    expect(Tracker.empty.toggle(today).withStyle("habit").summary(today)).toBe("1 day streak, 1 day this month");
  });
});
