// Typing rules for markdown notes, kept pure so they are tested without a
// field: lists carry on when you press Enter, a marker typed over a selection
// wraps it, and a task in the preview can be ticked by its position. Ported
// from `state/markdown_editing.dart`, whose formatters compare the field's
// value before and after an edit; call these from the editor's input handler
// with the same two values.

/** A text field's content and selection (start <= end; equal for a caret). */
export interface TextValue {
  readonly text: string;
  readonly selectionStart: number;
  readonly selectionEnd: number;
}

/**
 * A list or quote line: its indent and quote markers, its bullet or number,
 * an optional task box, and what follows.
 *
 *   "  - [ ] milk"  ->  indent "  ", bullet "-", task "[ ] ", rest "milk"
 *   "> 3. step"     ->  indent "> ", number 3 ")" or ".", rest "step"
 */
const LIST_LINE = /^((?:\s*>)*\s*)(?:([-*+])|(\d{1,9})([.)]))\s(\[[ xX]\]\s)?(.*)$/;

/** A quote line that is not a list item: "> text". */
const QUOTE_LINE = /^(\s*(?:>\s?)+)(.*)$/;

/** A task item's box, wherever the parser would find one. */
const TASK_LINE = /^((?:\s*>)*\s*(?:[-*+]|\d{1,9}[.)])\s\[)([ xX])\]/;

const FENCE = /^\s*(```|~~~)/;

/** The characters that wrap a selection when typed over it. */
const WRAP_MARKERS = new Set(["*", "_", "`", "~"]);

const caretAt = (text: string, offset: number): TextValue => ({ text, selectionStart: offset, selectionEnd: offset });

function insideFence(text: string, lineStart: number): boolean {
  let fenced = false;
  for (const line of text.slice(0, lineStart).split("\n")) {
    if (FENCE.test(line)) {
      fenced = !fenced;
    }
  }
  return fenced;
}

/**
 * Puts [prefix] on a new line at [at], or, when the current item is empty,
 * clears the current line's marker instead.
 */
function continueLine(text: string, at: number, lineStart: number, prefix: string, rest: string): TextValue {
  if (rest.trim() === "") {
    return caretAt(text.slice(0, lineStart) + text.slice(at), lineStart);
  }
  const inserted = `\n${prefix}`;
  return caretAt(text.slice(0, at) + inserted + text.slice(at), at + inserted.length);
}

/**
 * Continues a list when Enter is pressed: the new line gets the same indent
 * and bullet, the next number, and an empty task box after a task. Enter on
 * an empty item ends the list instead, clearing its marker. Returns [next]
 * unchanged when the edit was anything else.
 */
export function continueMarkdownList(previous: TextValue, next: TextValue): TextValue {
  if (previous.selectionStart !== previous.selectionEnd || previous.selectionStart < 0) {
    return next;
  }
  // Exactly one newline typed at the caret, nothing else changed.
  const at = previous.selectionStart;
  const before = previous.text;
  if (next.text !== `${before.slice(0, at)}\n${before.slice(at)}`) {
    return next;
  }
  const lineStart = at === 0 ? 0 : before.lastIndexOf("\n", at - 1) + 1;
  const line = before.slice(lineStart, at);
  if (insideFence(before, lineStart)) {
    return next;
  }

  const item = LIST_LINE.exec(line);
  if (item) {
    const indent = item[1] ?? "";
    const bullet = item[2];
    const marker = bullet !== undefined ? `${bullet} ` : `${Number.parseInt(item[3] ?? "0", 10) + 1}${item[4] ?? "."} `;
    const box = item[5] === undefined ? "" : "[ ] ";
    return continueLine(before, at, lineStart, `${indent}${marker}${box}`, item[6] ?? "");
  }

  const quote = QUOTE_LINE.exec(line);
  if (quote && line.trimStart().startsWith(">")) {
    return continueLine(before, at, lineStart, quote[1] ?? "", quote[2] ?? "");
  }
  return next;
}

/**
 * Typing `*`, `_`, `` ` `` or `~` over a selection wraps it instead of
 * replacing it, and keeps it selected, so a second `*` makes it bold.
 */
export function wrapMarkdownSelection(previous: TextValue, next: TextValue): TextValue {
  const start = Math.min(previous.selectionStart, previous.selectionEnd);
  const end = Math.max(previous.selectionStart, previous.selectionEnd);
  if (start < 0 || start === end) {
    return next;
  }
  const before = previous.text;
  const typedLength = next.text.length - (before.length - (end - start));
  if (typedLength !== 1) {
    return next;
  }
  const typed = next.text.slice(start, start + 1);
  if (!WRAP_MARKERS.has(typed) || next.text !== before.slice(0, start) + typed + before.slice(end)) {
    return next;
  }
  const selected = before.slice(start, end);
  return {
    text: `${before.slice(0, start)}${typed}${selected}${typed}${before.slice(end)}`,
    selectionStart: start + 1,
    selectionEnd: start + 1 + selected.length,
  };
}

/** Offsets of each task's box character (the space or x), skipping fenced code. */
function taskOffsets(source: string): number[] {
  const offsets: number[] = [];
  let fenced = false;
  let lineStart = 0;
  for (const line of source.split("\n")) {
    if (FENCE.test(line)) {
      fenced = !fenced;
    } else if (!fenced) {
      const task = TASK_LINE.exec(line);
      if (task) {
        offsets.push(lineStart + (task[1] ?? "").length);
      }
    }
    lineStart += line.length + 1;
  }
  return offsets;
}

/** How many task items [source] holds, in the order a preview draws them. */
export function taskCount(source: string): number {
  return taskOffsets(source).length;
}

/** Ticks or unticks the [index]th task in [source]. Out of range leaves it unchanged. */
export function toggleTask(source: string, index: number): string {
  const offsets = taskOffsets(source);
  const at = offsets[index];
  if (index < 0 || at === undefined) {
    return source;
  }
  const checked = source[at] !== " ";
  return source.slice(0, at) + (checked ? " " : "x") + source.slice(at + 1);
}
