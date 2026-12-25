import { type PlaceChoice } from "@/components/common/reminder-picker";
import { type ChecklistItem, type NoteKind, type NotePattern as NotePatternId } from "@/lib/models/note";
import { type ReminderRepeat } from "@/lib/models/reminder-repeat";

export interface Draft {
  kind: NoteKind;
  title: string;
  content: string;
  items: readonly ChecklistItem[];
  color: string;
  pattern: NotePatternId;
  labelIds: readonly string[];
  reminder: { at: Date; repeat?: ReminderRepeat } | null;
  /** A place reminder, exclusive with [reminder]; written to settings on create. */
  place: PlaceChoice | null;
  pinned: boolean;
  files: readonly File[];
}

export const emptyDraft = (kind: NoteKind, labelIds: readonly string[]): Draft => ({
  kind,
  title: "",
  content: "",
  items: [],
  color: "default",
  pattern: "none",
  labelIds,
  reminder: null,
  place: null,
  pinned: false,
  files: [],
});

/** Whether a draft is worth a note. A reminder counts: it is an alarm someone set. */
export function draftHasContent(draft: Pick<Draft, "kind" | "title" | "content" | "items" | "files" | "reminder"> & { place?: PlaceChoice | null }): boolean {
  if (draft.title.trim() !== "" || draft.files.length > 0 || draft.reminder !== null || (draft.place ?? null) !== null) {
    return true;
  }
  if (draft.kind === "checklist") {
    return draft.items.some((i) => i.text.trim() !== "");
  }
  return draft.content.trim() !== "";
}
