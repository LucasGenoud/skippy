/** An element the grid can drop notes on: `data-note-drop` marks it; it receives a `skippy:note-drop` event. */
export const NOTE_DROP_EVENT = "skippy:note-drop";
export interface NoteDropDetail {
  readonly noteIds: readonly string[];
}

export function dropTargetAt(x: number, y: number): HTMLElement | null {
  // jsdom has no hit testing.
  if (typeof document === "undefined" || typeof document.elementsFromPoint !== "function") {
    return null;
  }
  // The drag overlay sits under the pointer, so look through it rather than at the topmost element.
  for (const element of document.elementsFromPoint(x, y)) {
    const target = element instanceof HTMLElement ? element.closest<HTMLElement>("[data-note-drop]") : null;
    if (target) {
      return target;
    }
  }
  return null;
}
