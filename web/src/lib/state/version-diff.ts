import type { ChecklistItem, NoteKind } from "@/lib/models/note";
import { holdsData } from "@/lib/models/note";

// What changed between two states of a note, for the version history. Ported
// to `state/version_diff.dart`; keep the two in step.
//
//   before        after           rows
//   milk          milk            = milk
//   eggs, 6       eggs, 12        - eggs, [6]
//                 bread           + eggs, [12]
//                                 + bread
//
// Lines are matched first, then the words inside a line that was reworded.

export interface VersionContent {
  readonly kind: NoteKind;
  readonly title: string;
  readonly content: string;
  readonly items: readonly ChecklistItem[];
}

export interface NoteLine {
  readonly type: "title" | "text" | "item";
  readonly text: string;
  /** Checklist rows only. */
  readonly done: boolean;
  readonly depth: number;
}

export type DiffTone = "same" | "added" | "removed";

export interface DiffSpan {
  readonly text: string;
  /** Part of the rewording, rather than of the line around it. */
  readonly changed: boolean;
}

export type DiffEntry =
  | { readonly type: "row"; readonly tone: DiffTone; readonly line: NoteLine; readonly spans: readonly DiffSpan[] }
  /** Unchanged lines left out between two changes. */
  | { readonly type: "gap"; readonly count: number };

/** Unchanged lines kept on each side of a change. */
const CONTEXT_LINES = 1;
/** Past this many comparisons the middle reads as replaced outright. */
const MAX_CELLS = 250_000;
/** Lines sharing less than this read as two lines, not one reworded. */
const MIN_SIMILARITY = 0.4;

const WORDS = /\s+|[\p{L}\p{N}_]+|[^\s\p{L}\p{N}_]/gu;

/** A drawing's or tracker's content is data, so its lines mean nothing. */
export const canDiff = (before: VersionContent, after: VersionContent): boolean => !holdsData(before.kind) && !holdsData(after.kind);

/** The changed lines of [after] against [before], or empty when none did. */
export function diffVersions(before: VersionContent, after: VersionContent): DiffEntry[] {
  const rows = pairWords(align(linesOf(before), linesOf(after), sameLine));
  return rows.some((row) => row.tone !== "same") ? foldUnchanged(rows) : [];
}

function linesOf(version: VersionContent): NoteLine[] {
  const lines: NoteLine[] = [];
  if (version.title.trim() !== "") {
    lines.push({ type: "title", text: version.title, done: false, depth: 0 });
  }
  if (version.kind === "checklist") {
    lines.push(...version.items.map((item): NoteLine => ({ type: "item", text: item.text, done: item.done, depth: item.depth })));
  } else if (version.content !== "") {
    lines.push(...version.content.split("\n").map((text): NoteLine => ({ type: "text", text, done: false, depth: 0 })));
  }
  return lines;
}

const sameLine = (a: NoteLine, b: NoteLine): boolean => a.type === b.type && a.text === b.text && a.done === b.done && a.depth === b.depth;

interface Step<T> {
  readonly tone: DiffTone;
  readonly value: T;
}

/** The shortest edit from [a] to [b], removals before additions in each change. */
function align<T>(a: readonly T[], b: readonly T[], same: (x: T, y: T) => boolean): Step<T>[] {
  let start = 0;
  while (start < a.length && start < b.length && same(a[start]!, b[start]!)) {
    start++;
  }
  let tail = 0;
  while (tail < a.length - start && tail < b.length - start && same(a[a.length - 1 - tail]!, b[b.length - 1 - tail]!)) {
    tail++;
  }

  const keep = (value: T): Step<T> => ({ tone: "same", value });
  return [
    ...b.slice(0, start).map(keep),
    ...alignMiddle(a.slice(start, a.length - tail), b.slice(start, b.length - tail), same),
    ...b.slice(b.length - tail).map(keep),
  ];
}

function alignMiddle<T>(a: readonly T[], b: readonly T[], same: (x: T, y: T) => boolean): Step<T>[] {
  const removed = (value: T): Step<T> => ({ tone: "removed", value });
  const added = (value: T): Step<T> => ({ tone: "added", value });
  if (a.length === 0 || b.length === 0 || a.length * b.length > MAX_CELLS) {
    return [...a.map(removed), ...b.map(added)];
  }

  // common[i][j]: the longest common run of a[i..] and b[j..], flattened.
  const width = b.length + 1;
  const common = new Uint32Array((a.length + 1) * width);
  for (let i = a.length - 1; i >= 0; i--) {
    for (let j = b.length - 1; j >= 0; j--) {
      common[i * width + j] = same(a[i]!, b[j]!) ? common[(i + 1) * width + j + 1]! + 1 : Math.max(common[(i + 1) * width + j]!, common[i * width + j + 1]!);
    }
  }

  const steps: Step<T>[] = [];
  let pending: Step<T>[] = [];
  let i = 0;
  let j = 0;
  while (i < a.length || j < b.length) {
    if (i < a.length && j < b.length && same(a[i]!, b[j]!)) {
      steps.push(...pending, { tone: "same", value: b[j]! });
      pending = [];
      i++;
      j++;
    } else if (j === b.length || (i < a.length && common[(i + 1) * width + j]! >= common[i * width + j + 1]!)) {
      steps.push(removed(a[i]!));
      i++;
    } else {
      pending.push(added(b[j]!));
      j++;
    }
  }
  return [...steps, ...pending];
}

type Row = Extract<DiffEntry, { type: "row" }>;

/** Marks the reworded words where a run of removals meets its additions. */
function pairWords(steps: readonly Step<NoteLine>[]): Row[] {
  const rows = steps.map(({ tone, value }): Row => ({ type: "row", tone, line: value, spans: [{ text: value.text, changed: false }] }));
  let at = 0;
  while (at < rows.length) {
    const removed = runLength(rows, at, "removed");
    const added = runLength(rows, at + removed, "added");
    for (let k = 0; k < Math.min(removed, added); k++) {
      const before = rows[at + k]!;
      const after = rows[at + removed + k]!;
      const spans = before.line.type === after.line.type ? diffWords(before.line.text, after.line.text) : null;
      if (spans) {
        rows[at + k] = { ...before, spans: spans.before };
        rows[at + removed + k] = { ...after, spans: spans.after };
      }
    }
    at += Math.max(removed + added, 1);
  }
  return rows;
}

function runLength(rows: readonly Row[], from: number, tone: DiffTone): number {
  let length = 0;
  while (rows[from + length]?.tone === tone) {
    length++;
  }
  return length;
}

/** Null when the lines share too little to be one line reworded. */
function diffWords(before: string, after: string): { before: DiffSpan[]; after: DiffSpan[] } | null {
  const steps = align(before.match(WORDS) ?? [], after.match(WORDS) ?? [], (a, b) => a === b);
  const shared = steps.filter((s) => s.tone === "same").reduce((sum, s) => sum + s.value.trim().length, 0);
  const longest = Math.max(before.replace(/\s/g, "").length, after.replace(/\s/g, "").length);
  if (longest === 0 || shared / longest < MIN_SIMILARITY) {
    return null;
  }
  return { before: spansWithout(steps, "added"), after: spansWithout(steps, "removed") };
}

function spansWithout(steps: readonly Step<string>[], dropped: DiffTone): DiffSpan[] {
  const spans: { text: string; changed: boolean }[] = [];
  for (const { tone, value } of steps) {
    if (tone === dropped) {
      continue;
    }
    const changed = tone !== "same";
    const last = spans.at(-1);
    if (last?.changed === changed) {
      last.text += value;
    } else {
      spans.push({ text: value, changed });
    }
  }
  return spans;
}

function foldUnchanged(rows: readonly Row[]): DiffEntry[] {
  const out: DiffEntry[] = [];
  let at = 0;
  while (at < rows.length) {
    const run = runLength(rows, at, "same");
    if (run === 0) {
      out.push(rows[at]!);
      at++;
      continue;
    }
    const head = at === 0 ? 0 : CONTEXT_LINES;
    const foot = at + run === rows.length ? 0 : CONTEXT_LINES;
    const hidden = run - head - foot;
    // Folding a single line would only trade it for a line saying so.
    if (hidden > 1) {
      out.push(...rows.slice(at, at + head), { type: "gap", count: hidden }, ...rows.slice(at + run - foot, at + run));
    } else {
      out.push(...rows.slice(at, at + run));
    }
    at += run;
  }
  return out;
}
