import { describe, expect, it } from "vitest";
import { makeNote, type ChecklistItem, type Note } from "@/lib/models";
import {
  defaultTaskOrder,
  moveTaskRows,
  nonTaskNotes,
  taskBlocks,
  taskCounts,
  taskMatches,
  taskSections,
  tasksByDue,
  type TaskBlock,
  type TaskFilter,
} from "./task-list";

// Ported from `app/test/task_list_test.dart`.

const row = (id: string, { done = false, depth = 0 } = {}): ChecklistItem => ({ id, text: id, done, depth });

const list = (id: string, items: ChecklistItem[], due: Record<string, Date> = {}): Note =>
  makeNote({
    id,
    workspaceId: "w",
    kind: "checklist",
    title: id,
    items,
    itemReminders: Object.fromEntries(Object.entries(due).map(([itemId, at]) => [itemId, { itemId, at, repeat: null }])),
  });

const ids = (b: TaskBlock): string[] => b.rows.map((r) => r.id);
const now = new Date(2026, 11, 6, 12);

describe("task list", () => {
  it("reads a task as a top-level row and the rows nested under it", () => {
    const blocks = taskBlocks(
      list("n", [row("a"), row("a1", { depth: 1 }), row("a2", { depth: 2, done: true }), row("b", { done: true }), row("b1", { depth: 1, done: true })]),
    );
    expect(blocks.map(ids)).toEqual([
      ["a", "a1", "a2"],
      ["b", "b1"],
    ]);
    expect(blocks.map((b) => b.finished)).toEqual([false, true]);
  });

  it("dates a task by its soonest open reminder, subtasks included", () => {
    const note = list("n", [row("a"), row("a1", { depth: 1 }), row("a2", { depth: 1, done: true })], {
      a: new Date(2026, 11, 9),
      a1: new Date(2026, 11, 7),
    });
    expect(taskBlocks(note)[0]?.due).toEqual(new Date(2026, 11, 7));
  });

  it("splits open tasks by when they are due", () => {
    const note = list("n", [row("late"), row("today"), row("later"), row("undated"), row("done", { done: true })], {
      late: new Date(2026, 11, 5),
      today: new Date(2026, 11, 6, 18),
      later: new Date(2026, 11, 8),
    });
    const shown = (f: TaskFilter) =>
      taskBlocks(note)
        .filter((b) => taskMatches(b, f, now))
        .map((b) => b.rows[0]?.id);
    expect(shown("all")).toEqual(["late", "today", "later", "undated"]);
    expect(shown("today")).toEqual(["late", "today"]);
    expect(shown("overdue")).toEqual(["late"]);
    expect(shown("done")).toEqual(["done"]);
  });

  it("opens each filter in the order that suits it", () => {
    expect(["all", "today", "overdue", "done"].map((f) => defaultTaskOrder(f as TaskFilter))).toEqual(["list", "due", "due", "list"]);
  });

  describe("sections", () => {
    const groceries = list("groceries", [row("milk"), row("eggs", { done: true })]);
    const weekend = list("weekend", [row("hike", { done: true })]);
    const empty = list("empty", []);
    const memo = makeNote({ id: "memo", workspaceId: "w" });
    const notes = [groceries, memo, weekend, empty];

    it("show every list under all, done tasks folded", () => {
      const sections = taskSections(notes, "all", now);
      expect(sections.map((s) => s.note.id)).toEqual(["groceries", "weekend", "empty"]);
      expect(sections[0]?.tasks.map(ids)).toEqual([["milk"]]);
      expect(sections[0]?.finished.map(ids)).toEqual([["eggs"]]);
      expect(sections.map((s) => s.open)).toEqual([1, 0, 0]);
    });

    it("leave out lists with nothing to show under other filters", () => {
      const sections = taskSections(notes, "done", now);
      expect(sections.map((s) => s.note.id)).toEqual(["groceries", "weekend"]);
      expect(sections[0]?.tasks.map(ids)).toEqual([["eggs"]]);
      expect(sections[0]?.finished).toEqual([]);
    });

    it("fold the notes that are not lists into one line", () => {
      expect(nonTaskNotes(notes).map((n) => n.id)).toEqual(["memo"]);
    });
  });

  it("orders by due date across lists, undated last", () => {
    const a = list("a", [row("a-undated"), row("a-late")], { "a-late": new Date(2026, 11, 9) });
    const b = list("b", [row("b-soon"), row("b-undated")], { "b-soon": new Date(2026, 11, 7) });
    expect(tasksByDue([a, b], "all", now).map((t) => t.rows[0]?.id)).toEqual(["b-soon", "a-late", "a-undated", "b-undated"]);
  });

  it("counts open and overdue tasks", () => {
    const note = list("n", [row("late"), row("later"), row("done", { done: true })], { late: new Date(2026, 11, 1), later: new Date(2027, 0, 1) });
    expect(taskCounts([note], now)).toEqual({ open: 2, overdue: 1 });
  });

  describe("moving a task", () => {
    const ids = () => {
      let next = 0;
      return () => `new${next++}`;
    };

    it("takes its subtasks along, re-rooted, under fresh ids", () => {
      const moved = moveTaskRows([row("a"), row("b"), row("b1", { depth: 1 }), row("c")], [row("x")], "b", ids());
      expect(moved?.from.map((r) => r.id)).toEqual(["a", "c"]);
      expect(moved?.to.map((r) => [r.text, r.depth])).toEqual([
        ["x", 0],
        ["b", 0],
        ["b1", 1],
      ]);
      expect([...(moved?.renamed ?? [])]).toEqual([
        ["b", "new0"],
        ["b1", "new1"],
      ]);
    });

    it("lifts a nested task to the top level", () => {
      const moved = moveTaskRows([row("a"), row("a1", { depth: 1 }), row("a2", { depth: 2 })], [], "a1", ids());
      expect(moved?.from.map((r) => r.id)).toEqual(["a"]);
      expect(moved?.to.map((r) => r.depth)).toEqual([0, 1]);
    });

    it("is nothing when the row is not there", () => {
      expect(moveTaskRows([row("a")], [], "ghost", ids())).toBeNull();
    });
  });
});
