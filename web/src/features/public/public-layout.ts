import { byPosition } from "@/lib/state/sparse-position";
import { L10n } from "@/lib/i18n";
import type { ChecklistItem, Note, Stage } from "@/lib/models/note";

// The public page's layout rules (`screens/public_share_screen.dart`), pure so
// they can be tested without a browser.

/** A card is about this wide in the grid. */
const TARGET_CARD_WIDTH = 250;
const MAX_GRID_COLUMNS = 4;

/** A card previews this many checklist rows; the single-note page shows all. */
export const CHECKLIST_PREVIEW_ROWS = 8;

export function gridColumnCount(width: number): number {
  return Math.min(MAX_GRID_COLUMNS, Math.max(1, Math.floor(width / TARGET_CARD_WIDTH)));
}

export interface PublicBoardColumn {
  readonly key: string;
  readonly title: string;
  readonly notes: readonly Note[];
}

/** Unassigned first when it has cards, then the stages left to right, each in its own order. */
export function boardColumns(notes: readonly Note[], stages: readonly Stage[]): PublicBoardColumn[] {
  const unassigned = notes.filter((n) => n.stageId === null);
  const columns: PublicBoardColumn[] = [];
  if (unassigned.length > 0) {
    columns.push({ key: "unassigned", title: L10n.current.unassigned, notes: unassigned });
  }
  for (const stage of [...stages].sort(byPosition)) {
    columns.push({
      key: stage.id,
      title: stage.name,
      notes: notes.filter((n) => n.stageId === stage.id).sort((a, b) => a.stagePosition - b.stagePosition),
    });
  }
  return columns;
}

/** Pending rows first, then the done ones; capped unless [expanded]. */
export function checklistPreview(items: readonly ChecklistItem[], expanded: "full" | "preview"): { shown: ChecklistItem[]; hidden: number } {
  const ordered = [...items.filter((i) => !i.done), ...items.filter((i) => i.done)];
  if (expanded === "full" || ordered.length <= CHECKLIST_PREVIEW_ROWS) {
    return { shown: ordered, hidden: 0 };
  }
  return { shown: ordered.slice(0, CHECKLIST_PREVIEW_ROWS), hidden: ordered.length - CHECKLIST_PREVIEW_ROWS };
}
