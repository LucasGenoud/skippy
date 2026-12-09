import type { Variants } from "motion/react";

// How rows enter, leave and cross between the open list and the checked
// section. A row ticked or unticked glides between them as one element
// (`layoutId`), rather than leaving one and entering the other.

export const CHECKLIST_LAYOUT = "checklist-row";
export const NO_IDS: readonly string[] = [];
const INSTANT_OUT = { opacity: 0, transition: { duration: 0 } };

/** Which rows each section drew last, so a row crossing over is told apart from a new one. */
export interface Sections {
  readonly open: readonly string[];
  readonly checked: readonly string[];
  readonly wasOpen: ReadonlySet<string>;
  readonly wasChecked: ReadonlySet<string>;
}

export const NO_SECTIONS: Sections = { open: [], checked: [], wasOpen: new Set(), wasChecked: new Set() };

export function sameIds(a: readonly string[], b: readonly string[]): boolean {
  return a.length === b.length && a.every((id, i) => id === b[i]);
}

/**
 * An open row: slides in when new, folds away when removed, and leaves at
 * once when it is crossing to the checked section, whose copy takes over.
 */
export function rowVariants(id: string, dragging: boolean): Variants {
  return {
    enter: { opacity: 0, y: 6 },
    shown: { opacity: 1, y: 0 },
    gone: (elsewhere: ReadonlySet<string> | undefined) => (dragging || elsewhere?.has(id) ? INSTANT_OUT : { opacity: 0, height: 0 }),
  };
}

/** A checked row: unfolds with its section, and hands over to the list when unticked. */
export function checkedVariants(id: string): Variants {
  return {
    enter: { opacity: 0, height: 0 },
    shown: { opacity: 1, height: "auto" },
    gone: (elsewhere: ReadonlySet<string> | undefined) => (elsewhere?.has(id) ? INSTANT_OUT : { opacity: 0, height: 0 }),
  };
}
