import { dequal } from "dequal";
import type { Label, Note } from "@/lib/models/note";

// Keeps the previous instance of each record a refetch returned unchanged, so
// identity-based selectors skip what did not change (`snapshot_reuse.dart`).

export const byPosition = <T extends { position: number }>(a: T, b: T): number => a.position - b.position;

/** Sidebar order: position, then name for labels that share one. */
export function byLabelPosition(a: Label, b: Label): number {
  const p = a.position - b.position;
  if (p !== 0) {
    return p;
  }
  const an = a.name.toLowerCase();
  const bn = b.name.toLowerCase();
  return an < bn ? -1 : an > bn ? 1 : 0;
}

/** [next] with every element deep-equal to one in [previous] replaced by that one. */
export function reconcileList<T extends { id: string }>(previous: readonly T[], next: readonly T[]): readonly T[] {
  const old = new Map(previous.map((item) => [item.id, item]));
  let same = previous.length === next.length;
  const merged = next.map((item, i) => {
    const prior = old.get(item.id);
    const kept = prior !== undefined && dequal(prior, item) ? prior : item;
    if (kept !== previous[i]) {
      same = false;
    }
    return kept;
  });
  return same ? previous : merged;
}

/** [value], or [previous] when the two are deep-equal. */
export function reconcileValue<T>(previous: T, value: T): T {
  return dequal(previous, value) ? previous : value;
}

/**
 * A fetched note list merged over the notes held: position-sorted, unchanged
 * notes keep their instance, and an unchanged record or order is returned as is.
 */
export function reconcileNotes(
  previous: { readonly notes: Readonly<Record<string, Note>>; readonly order: readonly string[] },
  fetched: readonly Note[],
): { notes: Readonly<Record<string, Note>>; order: readonly string[] } {
  const sorted = [...fetched].sort(byPosition);
  const merged: Record<string, Note> = {};
  let notesChanged = Object.keys(previous.notes).length !== sorted.length;
  for (const note of sorted) {
    const prior = previous.notes[note.id];
    if (prior !== undefined && dequal(prior, note)) {
      merged[note.id] = prior;
    } else {
      merged[note.id] = note;
      notesChanged = true;
    }
  }
  const order = sorted.map((n) => n.id);
  const orderSame = order.length === previous.order.length && order.every((id, i) => id === previous.order[i]);
  return { notes: notesChanged ? merged : previous.notes, order: orderSame ? previous.order : order };
}
