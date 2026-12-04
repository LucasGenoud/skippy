import { useEffect } from "react";
import { isChecklist } from "@/lib/models/note";
import type { NotesStore, SettingsStore } from "@/lib/store";
import { locationReminderForNote } from "@/lib/store";
import { prunedRows } from "./checklist/checklist-view";

// Finalizing waits a tick, so a remount of the same note (React's strict
// double mount, a re-key) does not discard a draft that is still open.
const pendingFinalizes = new WeakMap<NotesStore, Map<string, ReturnType<typeof setTimeout>>>();

function pendingFor(notes: NotesStore): Map<string, ReturnType<typeof setTimeout>> {
  let pending = pendingFinalizes.get(notes);
  if (!pending) {
    pending = new Map();
    pendingFinalizes.set(notes, pending);
  }
  return pending;
}

/** What closing the editor does to its note (`_finalize`). */
export function finalizeEditing(notes: NotesStore, settings: SettingsStore, noteId: string): void {
  const note = notes.noteById(noteId);
  if (note && isChecklist(note)) {
    // Rows that are only whitespace go before the final save.
    const pruned = prunedRows(note.items);
    if (pruned) {
      notes.updateNoteContent(noteId, { items: pruned });
    }
  }
  // A place reminder keeps even a wordless note.
  notes.finalizeNote(noteId, locationReminderForNote(settings.state, noteId) ? "keepEmpty" : "discardIfEmpty");
  notes.endEditing(noteId);
}

export function useEditingLifecycle(notes: NotesStore, settings: SettingsStore, noteId: string, exists: boolean): void {
  useEffect(() => {
    if (!exists) {
      return;
    }
    const pendingFinalize = pendingFor(notes);
    const pending = pendingFinalize.get(noteId);
    if (pending !== undefined) {
      clearTimeout(pending);
      pendingFinalize.delete(noteId);
    } else {
      notes.beginEditing(noteId, notes.isDraft(noteId) ? "new" : "existing");
    }
    return () => {
      pendingFinalize.set(
        noteId,
        setTimeout(() => {
          pendingFinalize.delete(noteId);
          finalizeEditing(notes, settings, noteId);
        }, 0),
      );
    };
  }, [notes, settings, noteId, exists]);
}
