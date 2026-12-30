"use client";

import { createContext, useContext, type RefObject } from "react";
import type { NoteKind } from "@/lib/models/note";
import { navigate } from "@/lib/router";
import { openNote } from "@/features/editor/lib/morph";
import { destinationsEqual } from "@/lib/state/notes-cache-doc";
import { chatAvailability } from "@/features/chat/chat-availability";
import {
  composeLabelIdsOf,
  composePurposeOf,
  offersKind,
  serviceRunsIn,
  useAiIn,
  useNotesController,
  useSettings,
  useSettingsController,
  useUi,
  useUiController,
  type Destination,
} from "@/lib/store";
import { prefersReducedMotion } from "@/lib/theme/motion";
import { useShellDialogs } from "./shell-dialogs";

// Actions several shell surfaces share: open a destination, start a note.

/** The element the shell's content scrolls in. */
export const ScrollRootContext = createContext<RefObject<HTMLElement | null> | null>(null);

/**
 * The shell's scroll container, for a view that virtualises against it or
 * restores a position. Null outside the shell.
 */
export function useShellScrollRoot(): RefObject<HTMLElement | null> | null {
  return useContext(ScrollRootContext);
}

/**
 * Open a sidebar destination (`_selectView`): a new view starts at its top;
 * picking the one already shown glides back up instead. Clears the search
 * and the selection, and remembers the choice for the workspace.
 */
export function useOpenDestination(): (destination: Destination, collectionId?: string) => void {
  const ui = useUiController();
  const notes = useNotesController();
  const scroll = useContext(ScrollRootContext);
  return (destination, collectionId) => {
    const sameCollection = collectionId === undefined || collectionId === notes.activeCollection?.id;
    const same = sameCollection && destinationsEqual(destination, ui.state.destination);
    const element = scroll?.current;
    if (element) {
      if (same) {
        element.scrollTo?.({ top: 0, behavior: prefersReducedMotion() ? "auto" : "smooth" });
      } else {
        element.scrollTo?.({ top: 0 });
      }
    }
    if (collectionId !== undefined) {
      notes.selectCollection(collectionId);
    }
    ui.selectDestination(destination);
  };
}

/**
 * Start a note of [requested] kind (the user's default kind when null) in the
 * open collection, carrying the open label so it stays in view (`_newNote`).
 * A kind the user hid starts nothing. With no collection to write into, offer
 * to create one instead.
 */
export function useNewNote(): (requested: NoteKind | null, source?: HTMLElement) => void {
  const notes = useNotesController();
  const settings = useSettingsController();
  const ui = useUiController();
  const dialogs = useShellDialogs();
  return (requested, source) => {
    const kind = requested ?? settings.state.defaultNoteKind;
    if (!offersKind(settings.state, kind)) {
      return;
    }
    if (notes.activeCollection === null) {
      const workspaceId = notes.activeWorkspaceId;
      if (workspaceId !== null) {
        dialogs.open({ type: "collection", workspaceId });
      }
      return;
    }
    const draft = notes.createDraft({ kind, labelIds: composeLabelIdsOf(ui.state), purpose: composePurposeOf(ui.state) });
    notes.beginEditing(draft.id, "new");
    if (source) {
      openNote(draft.id, source);
    } else {
      navigate({ name: "note", noteId: draft.id });
    }
  };
}

/** Whether to offer notes chat for the open workspace, by the chat screen's own rule. */
export function useChatAvailable(): boolean {
  const workspaceId = useUi((s) => s.activeWorkspaceId);
  const ai = useAiIn(workspaceId);
  const settingsLoaded = useSettings((s) => s.loaded);
  const searchReady = useSettings((s) => serviceRunsIn(s, ai, "search"));
  return chatAvailability({ settingsLoaded, searchReady, ai }) === "ready";
}
