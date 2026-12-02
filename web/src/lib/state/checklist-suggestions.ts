// Ranking of checklist typing suggestions, including near matches a letter or
// two off. Ported from `state/checklist_suggestions.dart`.

/** Shortest query worth correcting: below this a single edit matches almost anything. */
const MIN_FUZZY_LENGTH = 3;

/** Query length from which two edits are forgiven instead of one. */
const TWO_EDIT_LENGTH = 6;

/**
 * Checklist typing suggestions from [history], best first.
 *
 * Prefix matches come first, then substring matches, then near matches: an
 * item a word of which starts with something a letter or two away from the
 * query, so "mlik" still offers "Milk". [history] is most-used first and keeps
 * that order within each tier. An empty query offers everything.
 */
export function rankSuggestions(history: readonly string[], query: string, exclude: Iterable<string> = []): string[] {
  const q = query.trim().toLowerCase();
  const excluded = new Set([...exclude].map((e) => e.trim().toLowerCase()));
  const allowed = allowedEdits(q.length);
  const prefix: string[] = [];
  const contains: string[] = [];
  const near: { text: string; distance: number; i: number }[] = [];

  for (const text of history) {
    const lower = text.toLowerCase();
    if (excluded.has(lower)) {
      continue;
    }
    if (q === "" || lower.startsWith(q)) {
      prefix.push(text);
      continue;
    }
    if (lower.includes(q)) {
      contains.push(text);
      continue;
    }
    if (allowed === 0) {
      continue;
    }
    const distance = wordPrefixDistance(lower, q, allowed);
    if (distance <= allowed) {
      near.push({ text, distance, i: near.length });
    }
  }

  // Stable: equal distances keep history order.
  near.sort((a, b) => a.distance - b.distance || a.i - b.i);
  return [...prefix, ...contains, ...near.map((n) => n.text)];
}

function allowedEdits(length: number): number {
  if (length < MIN_FUZZY_LENGTH) {
    return 0;
  }
  return length >= TWO_EDIT_LENGTH ? 2 : 1;
}

/** The fewest edits turning [query] into the start of any word in [text]. */
function wordPrefixDistance(text: string, query: string, allowed: number): number {
  let best = allowed + 1;
  for (let start = 0; start < text.length; start++) {
    const isWordStart = start === 0 || text[start - 1] === " ";
    if (!isWordStart || text[start] === " ") {
      continue;
    }
    best = Math.min(best, prefixDistance(query, text, start, allowed));
    if (best === 0) {
      return 0;
    }
  }
  return best;
}

/**
 * The fewest edits turning [query] into some prefix of [text] from [start], or
 * `allowed + 1` when none is within [allowed]. Optimal string alignment,
 * computed for every prefix length at once within a band of the diagonal.
 */
function prefixDistance(query: string, text: string, start: number, allowed: number): number {
  const over = allowed + 1;
  const n = query.length;
  const m = Math.min(text.length - start, n + allowed);
  const minEnd = Math.max(1, n - allowed);
  if (m < minEnd) {
    return over;
  }

  // Three rows: the swap reaches two rows back.
  let twoBack = new Array<number>(m + 1).fill(over);
  let previous = Array.from({ length: m + 1 }, (_, j) => Math.min(j, over));
  let current = new Array<number>(m + 1).fill(over);
  for (let i = 1; i <= n; i++) {
    current.fill(over);
    current[0] = Math.min(i, over);
    let rowMin = current[0];
    const a = query.charCodeAt(i - 1);
    const to = Math.min(m, i + allowed);
    for (let j = Math.max(1, i - allowed); j <= to; j++) {
      const b = text.charCodeAt(start + j - 1);
      let d = Math.min(previous[j]! + 1, current[j - 1]! + 1, previous[j - 1]! + (a === b ? 0 : 1));
      const swapped = i > 1 && j > 1 && a === text.charCodeAt(start + j - 2) && query.charCodeAt(i - 2) === b;
      if (swapped) {
        d = Math.min(d, twoBack[j - 2]! + 1);
      }
      current[j] = Math.min(d, over);
      rowMin = Math.min(rowMin, current[j]!);
    }
    if (rowMin > allowed) {
      return over;
    }
    const spare = twoBack;
    twoBack = previous;
    previous = current;
    current = spare;
  }

  let best = over;
  for (let j = minEnd; j <= m; j++) {
    best = Math.min(best, previous[j]!);
  }
  return best;
}
