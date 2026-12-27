"use client";

import { Trash2 } from "@/lib/theme/material-icons";
import { showAppSnack } from "@/components/common/snack";
import { useAssignablePeople } from "@/features/notes/assignee";
import { copyNotesText } from "@/features/notes/note-actions";
import { useT } from "@/lib/i18n";
import type { Note } from "@/lib/models/note";
import { useActiveLayout, useNotesController, useNotesSelector, useSelectedIds, useUi, useUiController } from "@/lib/store";
import { pinsSelection, selectionOffer, trashMessage, trashPlan, type SelectionOffer } from "./selection-rules";
import { useShellDialogs } from "./shell-dialogs";

function notesEqual(a: readonly Note[], b: readonly Note[]): boolean {
  return a.length === b.length && a.every((n, i) => n === b[i]);
}

/**
 * What can be done to the selected notes, shared by the phone's selection bar,
 * the desktop's floating pill and the right-click menu of a selected card.
 * Each command acts on the whole selection; the ones that file notes away end
 * selection mode, since the selection was a means to that move.
 */
interface SelectionModel {
  readonly ids: readonly string[];
  readonly selected: readonly Note[];
  readonly offer: SelectionOffer;
  /** Whether the pin control pins (some unpinned) or unpins (all pinned). */
  readonly pins: boolean;
  readonly inTrash: boolean;
  readonly board: boolean;
  done(): void;
  setPinned(): void;
  setArchived(archived: boolean): void;
  trash(): void;
  restore(): void;
  copy(): void;
  share(): void;
  color(): void;
  /** Null when the selected notes have nobody in common to give them to. */
  readonly assign: (() => void) | null;
  moveToStage(): void;
  moveToCollection(): void;
  moveToWorkspace(): void;
}

/** Whether the open view is a board, whose columns a selection can be filed into. */
export function useBoardOpen(): boolean {
  const layout = useActiveLayout();
  const destination = useUi((s) => s.destination);
  return destination === "notes" && layout === "board";
}

export function useSelectionModel(): SelectionModel {
  const t = useT();
  const ui = useUiController();
  const notes = useNotesController();
  const dialogs = useShellDialogs();
  const ids = useSelectedIds();
  const destination = useUi((s) => s.destination);
  const board = useBoardOpen();
  const assignable = useAssignablePeople(ids).length > 1 && selectionOffer(destination).asNotes;
  const selected = useNotesSelector((s) => ids.map((id) => s.notes[id]).filter((n): n is Note => n !== undefined), notesEqual, [ids.join("|")]);
  const done = (): void => ui.clearSelection();
  const noteIds = [...ids];
  const openThenClear = (open: () => void): void => {
    open();
    done();
  };

  return {
    ids,
    selected,
    offer: selectionOffer(destination),
    pins: pinsSelection(selected),
    inTrash: destination === "trash",
    board,
    done,
    setPinned: () => {
      const pins = pinsSelection(selected);
      for (const note of selected) {
        if (note.pinned !== pins) {
          notes.togglePin(note.id);
        }
      }
    },
    setArchived: (archived) => {
      for (const note of selected) {
        if (note.archived !== archived) {
          notes.setArchived(note.id, archived);
        }
      }
      done();
    },
    trash: () => {
      const plan = trashPlan(selected, (id) => notes.canTrash(id));
      for (const note of plan.trash) {
        notes.moveToTrash(note.id);
      }
      done();
      const message = trashMessage(plan.trash.length, plan.skipped, t);
      if (!message) {
        return;
      }
      const moved = plan.trash.map((n) => n.id);
      showAppSnack(message.text, {
        icon: message.kind === "danger" ? Trash2 : undefined,
        kind: message.kind,
        undo: moved.length > 0 ? () => moved.forEach((id) => notes.restoreFromTrash(id)) : undefined,
      });
    },
    // A note whose collection is gone needs a new home picked before it can come back.
    restore: () => {
      const homeless: Note[] = [];
      for (const note of selected.filter((n) => n.trashed)) {
        const workspace = notes.workspaceById(note.workspaceId);
        const exists = workspace?.collections.some((c) => c.id === note.collectionId) ?? false;
        if (exists) {
          notes.restoreFromTrash(note.id);
        } else {
          homeless.push(note);
        }
      }
      done();
      const first = homeless[0];
      if (first) {
        dialogs.open({
          type: "restorePicker",
          noteIds: homeless.filter((n) => n.workspaceId === first.workspaceId).map((n) => n.id),
          workspaceId: first.workspaceId,
        });
      }
    },
    copy: () => void copyNotesText(selected),
    share: () => dialogs.open({ type: "bulkShare", noteIds }),
    color: () => dialogs.open({ type: "bulkColor", noteIds }),
    assign: assignable ? () => dialogs.open({ type: "assign", noteIds }) : null,
    moveToStage: () => openThenClear(() => dialogs.open({ type: "moveToStage", noteIds })),
    moveToCollection: () => openThenClear(() => dialogs.open({ type: "moveToCollection", noteIds })),
    moveToWorkspace: () => openThenClear(() => dialogs.open({ type: "moveToWorkspace", noteIds })),
  };
}
