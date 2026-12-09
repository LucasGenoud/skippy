import { describe, expect, it } from "vitest";
import { makeNote, type Note } from "@/lib/models";

import { previewFrame, strokePath } from "./drawing-preview";
import { dayHeading, journalSummary, timelinePlan, type DayWords } from "../journal/journal-rules";
import { cardsToMount, MARGIN_BATCH, packMasonry } from "../masonry/layout";
import { CARD_MOSAIC_TILES, cardMosaicFrame } from "./mosaic-layout";

// The pure decisions behind the card faces, the journal and the grid's
// mounting: what a card's pictures, drawing and day headings come to, and
// which cards a frame builds.

describe("card mosaic", () => {
  it("lays out one tile per picture up to four", () => {
    expect(cardMosaicFrame(1, 1.5).tiles).toHaveLength(1);
    expect(cardMosaicFrame(2, null).tiles).toHaveLength(2);
    expect(cardMosaicFrame(3, null).tiles).toHaveLength(3);
    expect(cardMosaicFrame(9, null).tiles).toHaveLength(CARD_MOSAIC_TILES);
  });

  it("sizes a lone picture by its shape, and estimates it until known", () => {
    expect(cardMosaicFrame(1, null).height).toBe("160px");
    expect(cardMosaicFrame(1, 2).height).toBe("clamp(48px, calc(100cqw / 2), 280px)");
  });
});

describe("drawing preview", () => {
  it("keeps the whole width and crops the blank sheet above and below", () => {
    expect(previewFrame({ left: 100, top: 400, right: 600, bottom: 700 })).toEqual({ top: 360, height: 380 });
  });

  it("keeps a single line tall enough to read as a drawing, and cuts a tall one", () => {
    expect(previewFrame({ left: 0, top: 500, right: 900, bottom: 510 }).height).toBe(300);
    expect(previewFrame({ left: 0, top: 0, right: 900, bottom: 4000 }).height).toBe(1250);
  });

  it("smooths a stroke through the midpoints between samples", () => {
    const d = strokePath({
      color: null,
      width: 4,
      points: [
        { x: 0, y: 0 },
        { x: 10, y: 0 },
        { x: 10, y: 10 },
      ],
    });
    expect(d).toBe("M0 0Q10 0 10 5L10 10");
    expect(strokePath({ color: null, width: 4, points: [] })).toBe("");
  });
});

describe("cards to mount", () => {
  const order = Array.from({ length: 40 }, (_, i) => `n${i}`);
  const heights = new Map(order.map((id) => [id, 100]));
  const layout = packMasonry({ order, spans: new Map(), heights, columns: 1, spacing: 0, width: 300 });
  const viewport = { top: 1010, bottom: 1290 };
  const near = { top: 700, bottom: 1600 };
  const keep = { top: 550, bottom: 1750 };

  it("builds everything on screen at once, and at most a batch of the margin per frame", () => {
    const { ids, pending } = cardsToMount({ order, layout, heights, mounted: new Set(), viewport, near, keep });
    const onScreen = ["n10", "n11", "n12"];
    for (const id of onScreen) {
      expect(ids.has(id)).toBe(true);
    }
    expect(ids.size).toBe(onScreen.length + MARGIN_BATCH);
    expect(pending).toBe(true);
  });

  it("takes the margin nearest the screen first", () => {
    const { ids } = cardsToMount({ order, layout, heights, mounted: new Set(), viewport, near, keep, budget: 2 });
    expect(ids.has("n9")).toBe(true);
    expect(ids.has("n13")).toBe(true);
    expect(ids.has("n7")).toBe(false);
  });

  it("keeps a built card in the wider band, and lets one beyond it go", () => {
    const mounted = new Set(["n6", "n2"]);
    const { ids } = cardsToMount({ order, layout, heights, mounted, viewport, near, keep, budget: 0 });
    expect(ids.has("n6")).toBe(true);
    expect(ids.has("n2")).toBe(false);
  });
});

describe("journal rules", () => {
  const words: DayWords = {
    today: "Today",
    yesterday: "Yesterday",
    weekdays: ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"],
    formatDate: (day, withYear) => `${day.getDate()}/${day.getMonth() + 1}${withYear ? `/${day.getFullYear()}` : ""}`,
  };
  // Wednesday 2 December 2026.
  const now = new Date(2026, 11, 2, 15);

  it("names today, yesterday and this week's days, and dates the rest", () => {
    expect(dayHeading(new Date(2026, 11, 2), now, words)).toEqual({ title: "Today", subtitle: "Wednesday, 2/12", isToday: true });
    expect(dayHeading(new Date(2026, 11, 1), now, words).title).toBe("Yesterday");
    expect(dayHeading(new Date(2026, 10, 28), now, words)).toEqual({ title: "Saturday", subtitle: "28/11", isToday: false });
    expect(dayHeading(new Date(2026, 10, 2), now, words)).toEqual({ title: "2/11", subtitle: "Monday", isToday: false });
    expect(dayHeading(new Date(2025, 10, 2), now, words).title).toBe("2/11/2025");
  });

  const note = (id: string, created: Date): Note => makeNote({ id, workspaceId: "w-default", title: id, createdAt: created, updatedAt: created });
  const notes = [note("a", new Date(2026, 11, 2, 9)), note("b", new Date(2026, 11, 1, 9)), note("c", new Date(2025, 11, 2, 9))];
  const summaryWords = { written: (n: number) => `${n} written`, edited: (n: number) => `${n} edited`, streak: (n: number) => `${n}-day streak` };

  it("counts the month, and the streak only by creation", () => {
    const month = new Date(2026, 11, 1);
    expect(journalSummary(notes, "created", month, now, summaryWords)).toBe("2 written · 2-day streak");
    expect(journalSummary(notes, "edited", month, now, summaryWords)).toBe("2 edited");
  });

  it("leads with the composer on today, and looks back a year on one pane", () => {
    const plan = timelinePlan({ notes, by: "created", month: new Date(2026, 11, 1), selectedDay: null, now, searching: false, panes: "one", canCompose: true });
    expect(plan.writesToday).toBe(true);
    expect(plan.days.map((d) => d.notes.map((n) => n.id))).toEqual([["a"], ["b"]]);
    expect(plan.lookBack.map((n) => n.id)).toEqual(["c"]);
    expect(plan.lookBackAt).toBe("before");
  });

  it("shows only the picked day, and says when a month is empty", () => {
    const picked = timelinePlan({
      notes,
      by: "created",
      month: new Date(2026, 11, 1),
      selectedDay: new Date(2026, 11, 1),
      now,
      searching: false,
      panes: "two",
      canCompose: true,
    });
    expect(picked.writesToday).toBe(false);
    expect(picked.days.map((d) => d.notes.map((n) => n.id))).toEqual([["b"]]);
    expect(picked.lookBackAt).toBeNull();

    const empty = timelinePlan({ notes, by: "created", month: new Date(2026, 8, 1), selectedDay: null, now, searching: false, panes: "one", canCompose: true });
    expect(empty.emptyMonth).toBe(true);
    expect(empty.writesToday).toBe(false);
  });
});
