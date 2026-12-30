"use client";

import { CopyPlus, LayoutTemplate, Trash2 } from "@/lib/theme/material-icons";
import { showAppSnack } from "@/components/common/snack";
import { copyNotesText, rewriteWithAi, toggleArchive, trashNote } from "@/features/notes/note-actions";
import { useT } from "@/lib/i18n";
import type { Note, NoteKind, NoteRewriteTask } from "@/lib/models";
import { navigate } from "@/lib/router";
import { useActiveLayout, useNoteAvailability, useNotesController } from "@/lib/store";
import type { NoteMoveTarget } from "../parts/move-destinations";
import type { EditorHistoryApi } from "./use-editor-history";

interface EditorActions {
  archive(): void;
  restore(): void;
  deleteForever(): void;
  moveToTrash(): void;
  copyText(): void;
  duplicate(): void;
  /** Starts a note from the open template and carries on in it. */
  startNote(): void;
  convert(target: NoteKind): void;
  rewrite(task: NoteRewriteTask): void;
  /** Where the note may move from here: its column, collection, or workspace. */
  readonly moveTargets: readonly NoteMoveTarget[];
}

function isBlank(note: Note): boolean {
  return note.title.trim() === "" && note.content.trim() === "" && note.items.length === 0 && note.attachments.length === 0;
}

/** Whether [note] has anything to share yet; says so when not. */
export function readyToShare(note: Note | null, message: string): boolean {
  if (!note || isBlank(note)) {
    showAppSnack(message);
    return false;
  }
  return true;
}

/** What the editor's menus do to the open note. Each one that leaves the note closes the editor first. */
export function useEditorActions(
  noteId: string,
  options: { readonly onClose: () => void; readonly history: EditorHistoryApi; readonly onConverted: () => void },
): EditorActions {
  const t = useT();
  const notes = useNotesController();
  const can = useNoteAvailability(noteId);
  const onBoard = useActiveLayout() === "board";
  const { onClose, history } = options;
  const latest = (): Note | null => notes.noteById(noteId);

  const moveTargets: NoteMoveTarget[] = [];
  if (onBoard && can.canMoveToStage) {
    moveTargets.push("stage");
  }
  if (can.canMoveToCollection) {
    moveTargets.push("collection");
  }
  if (can.canMoveToWorkspace) {
    moveTargets.push("workspace");
  }

  const rewrite = async (task: NoteRewriteTask): Promise<void> => {
    if (!can.canRewrite || notes.isRewritingNote(noteId) || !(await rewriteWithAi(notes, noteId, task))) {
      return;
    }
    const updated = latest();
    if (updated) {
      history.showInFields(updated);
    }
    history.record("discrete");
  };

  // The copy is what you keep editing (`_continueIn`): the original is left
  // behind with the ending a close gives it, and the copy opens in place.
  const continueIn = (copy: Note): void => {
    notes.finalizeNote(noteId, "keepEmpty");
    navigate({ name: "note", noteId: copy.id }, { replace: true });
  };

  return {
    moveTargets,
    archive: () => {
      const current = latest();
      if (current && can.canArchive) {
        onClose();
        toggleArchive(notes, current);
      }
    },
    restore: () => {
      notes.restoreFromTrash(noteId);
      onClose();
    },
    deleteForever: () => {
      onClose();
      notes.deleteForever(noteId);
      showAppSnack(t.noteDeletedForever, { icon: Trash2, kind: "danger" });
    },
    moveToTrash: () => {
      onClose();
      trashNote(notes, noteId);
    },
    copyText: () => {
      const current = latest();
      if (current) {
        void copyNotesText([current]);
      }
    },
    duplicate: () => {
      const copy = notes.duplicate(noteId);
      if (copy) {
        continueIn(copy);
        showAppSnack(t.duplicatedEditing(copy.title), { icon: CopyPlus });
      }
    },
    startNote: () => {
      const started = notes.startFromTemplate(noteId);
      if (started) {
        continueIn(started);
        showAppSnack(t.startedFromTemplate, { icon: LayoutTemplate });
      }
    },
    convert: (target) => {
      notes.convertKind(noteId, target);
      history.record("discrete");
      options.onConverted();
    },
    rewrite: (task) => void rewrite(task),
  };
}
