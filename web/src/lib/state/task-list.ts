import type { ChecklistItem, Note } from "@/lib/models/note";
import { subtreeEnd } from "./checklist-tree";

// The rules behind the task-list layout (`tasks` collections), which reads a
// collection's checklist notes as lists of tasks: each note a list, each
// top-level row a task, its nested rows the task's subtasks. Ported from
// `state/task_list.dart`.
//
//   Groceries            <- a checklist note: one section
//   [ ] Dinner Saturday  <- a task: a top-level row and the rows under it
//       [ ] Lemons
//       [x] Pasta
//   2 done               <- finished tasks, folded away

/** Which tasks the view shows. */
export type TaskFilter = "all" | "today" | "overdue" | "done";

export const TASK_FILTERS: readonly TaskFilter[] = ["all", "today", "overdue", "done"];

/** How tasks are arranged: in sections by list, or one list by due date. */
export type TaskOrder = "list" | "due";

/** The order [filter] opens in: lists keep their own order, dates sort. */
export function defaultTaskOrder(filter: TaskFilter): TaskOrder {
  return filter === "today" || filter === "overdue" ? "due" : "list";
}

/** One task: a top-level row of [note] and the rows nested under it. */
export interface TaskBlock {
  readonly note: Note;
  readonly rows: readonly ChecklistItem[];
  /** The soonest reminder among the task's unfinished rows. */
  readonly due: Date | null;
  readonly finished: boolean;
}

/** One list in the list order: a checklist note and the tasks it shows. */
export interface TaskSection {
  readonly note: Note;
  readonly tasks: readonly TaskBlock[];
  /** Tasks under the "N done" fold; empty under "done", which shows them as [tasks]. */
  readonly finished: readonly TaskBlock[];
  readonly open: number;
}

/** [note]'s tasks in its own order. */
export function taskBlocks(note: Note): TaskBlock[] {
  const items = note.items;
  const blocks: TaskBlock[] = [];
  let index = 0;
  while (index < items.length) {
    const end = subtreeEnd(items, index);
    const rows = items.slice(index, end);
    blocks.push({ note, rows, due: soonestOpenReminder(note, rows), finished: rows[0]?.done ?? false });
    index = end;
  }
  return blocks;
}

function soonestOpenReminder(note: Note, rows: readonly ChecklistItem[]): Date | null {
  let soonest: Date | null = null;
  for (const row of rows) {
    const at = row.done ? null : (note.itemReminders[row.id]?.at ?? null);
    if (at === null) {
      continue;
    }
    if (soonest === null || at.getTime() < soonest.getTime()) {
      soonest = at;
    }
  }
  return soonest;
}

const endOfDay = (now: Date): Date => new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1);

/** Whether [task] belongs in [filter] at [now]. */
export function taskMatches(task: TaskBlock, filter: TaskFilter, now: Date): boolean {
  const due = task.due;
  switch (filter) {
    case "all":
      return !task.finished;
    case "done":
      return task.finished;
    case "today":
      return !task.finished && due !== null && due.getTime() < endOfDay(now).getTime();
    case "overdue":
      return !task.finished && due !== null && due.getTime() < now.getTime();
  }
}

/** The checklist notes among [notes], in the order given: the collection's sort. */
export function taskLists(notes: readonly Note[]): Note[] {
  return notes.filter((note) => note.kind === "checklist");
}

/** [notes] that are not lists, folded into one line under the sections. */
export function nonTaskNotes(notes: readonly Note[]): Note[] {
  return notes.filter((note) => note.kind !== "checklist");
}

/**
 * The sections the list order draws. Under "all" every list shows, even one
 * with nothing left, so it can still be added to; the other filters leave out
 * lists with nothing to show.
 */
export function taskSections(notes: readonly Note[], filter: TaskFilter, now: Date): TaskSection[] {
  const sections: TaskSection[] = [];
  for (const note of taskLists(notes)) {
    const blocks = taskBlocks(note);
    const shown = blocks.filter((b) => taskMatches(b, filter, now));
    if (filter !== "all" && shown.length === 0) {
      continue;
    }
    sections.push({
      note,
      tasks: shown,
      finished: filter === "all" ? blocks.filter((b) => b.finished) : [],
      open: blocks.filter((b) => !b.finished).length,
    });
  }
  return sections;
}

/** The tasks the due order draws: every match across the lists, soonest first, undated after in list order. */
export function tasksByDue(notes: readonly Note[], filter: TaskFilter, now: Date): TaskBlock[] {
  const tasks = taskLists(notes).flatMap((note) => taskBlocks(note).filter((b) => taskMatches(b, filter, now)));
  // Array.prototype.sort is stable, so equal dates keep list order.
  return tasks.sort((a, b) => compareDue(a.due, b.due));
}

function compareDue(a: Date | null, b: Date | null): number {
  if (a === null && b === null) {
    return 0;
  }
  if (a === null) {
    return 1;
  }
  if (b === null) {
    return -1;
  }
  return a.getTime() - b.getTime();
}

/** Open and overdue task counts across [notes], for the view's header. */
export function taskCounts(notes: readonly Note[], now: Date): { open: number; overdue: number } {
  let open = 0;
  let overdue = 0;
  for (const note of taskLists(notes)) {
    for (const block of taskBlocks(note)) {
      if (block.finished) {
        continue;
      }
      open++;
      if (taskMatches(block, "overdue", now)) {
        overdue++;
      }
    }
  }
  return { open, overdue };
}

/**
 * The task rooted at [itemId] lifted out of [from] and appended to [to],
 * re-rooted at the top level. The moved rows take fresh ids from [newId], so
 * they never collide with a row already in [to] (a duplicated list shares its
 * original's); [renamed] maps each old id to its new one. Null when [itemId]
 * is not in [from].
 */
export function moveTaskRows(
  from: readonly ChecklistItem[],
  to: readonly ChecklistItem[],
  itemId: string,
  newId: () => string,
): { from: ChecklistItem[]; to: ChecklistItem[]; renamed: Map<string, string> } | null {
  const index = from.findIndex((item) => item.id === itemId);
  if (index < 0) {
    return null;
  }

  const end = subtreeEnd(from, index);
  const lift = from[index]?.depth ?? 0;
  const renamed = new Map<string, string>();
  const moved = from.slice(index, end).map((row) => {
    const id = newId();
    renamed.set(row.id, id);
    return { id, text: row.text, done: row.done, depth: row.depth - lift };
  });
  return { from: [...from.slice(0, index), ...from.slice(end)], to: [...to, ...moved], renamed };
}
