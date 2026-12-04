"use client";

import type { ChecklistItem } from "@/lib/models";
import { normalizeDepths, removeItem, shiftDepth } from "@/lib/state/checklist-tree";
import type { EditKind } from "@/lib/state/editor-history";
import { useNotesController } from "@/lib/store";
import { newId } from "@/lib/util/id";

export interface ChecklistEditing {
  /** Appends a row; returns its id. */
  add(text: string): string;
  /** Inserts an empty row after [afterId]; returns its id. */
  insertAfter(afterId: string): string;
  text(itemId: string, text: string): void;
  toggle(itemId: string): void;
  remove(itemId: string): void;
  clearChecked(): void;
  indent(itemId: string, delta: number): void;
  replace(items: readonly ChecklistItem[]): void;
}

/** Row edits of a checklist note, each recorded for undo. */
export function useChecklistEditing(noteId: string, record: (kind: EditKind) => void): ChecklistEditing {
  const notes = useNotesController();
  const items = (): readonly ChecklistItem[] => notes.noteById(noteId)?.items ?? [];

  const setItems = (next: readonly ChecklistItem[], kind: EditKind = "discrete"): void => {
    notes.updateNoteContent(noteId, { items: next, pace: kind === "typing" ? "typing" : undefined });
    record(kind);
  };

  return {
    add: (text) => {
      const current = items();
      // A new row continues the list at the depth it left off.
      const item: ChecklistItem = { id: newId(), text: text.trim(), done: false, depth: current[current.length - 1]?.depth ?? 0 };
      setItems([...current, item]);
      return item.id;
    },
    insertAfter: (afterId) => {
      const current = [...items()];
      const index = current.findIndex((i) => i.id === afterId);
      const item: ChecklistItem = { id: newId(), text: "", done: false, depth: index < 0 ? 0 : (current[index]?.depth ?? 0) };
      current.splice(index < 0 ? current.length : index + 1, 0, item);
      setItems(current);
      return item.id;
    },
    text: (itemId, text) =>
      setItems(
        items().map((i) => (i.id === itemId ? { ...i, text } : i)),
        "typing",
      ),
    toggle: (itemId) => {
      notes.toggleChecklistItem(noteId, itemId);
      record("discrete");
    },
    // Subtasks are promoted rather than deleted with their task.
    remove: (itemId) => setItems(removeItem(items(), itemId)),
    clearChecked: () => setItems(normalizeDepths(items().filter((i) => !i.done))),
    indent: (itemId, delta) => setItems(shiftDepth(items(), itemId, delta)),
    replace: (next) => setItems(next),
  };
}
