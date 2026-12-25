import type { NoteCollection } from "@/lib/models";

type EditableField = "name" | "icon" | "color" | "layout" | "sort";
const EDITABLE: readonly EditableField[] = ["name", "icon", "color", "layout", "sort"];

/**
 * Applies an editor's changes to the latest copy of its collection
 * (`collection_edit.dart`).
 *
 * The editor opened on `original`; `live` is the collection now, which a
 * reorder or another member may have changed since. Only the fields the
 * editor changed are taken from `edited`, so those other changes survive the
 * full PUT. Position is never the editor's to set.
 */
export function mergeCollectionEdit(original: NoteCollection, edited: NoteCollection, live: NoteCollection): NoteCollection {
  const merged: NoteCollection = { ...live };
  for (const field of EDITABLE) {
    if (edited[field] !== original[field]) {
      Object.assign(merged, { [field]: edited[field] });
    }
  }
  return merged;
}
