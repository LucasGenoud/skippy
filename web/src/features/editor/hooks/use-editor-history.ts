"use client";

import { useCallback, useRef, useState, type RefObject } from "react";
import { makeNote, type Note } from "@/lib/models";
import { EditorHistory, type EditKind, type EditorSnapshot } from "@/lib/state/editor-history";
import { useNotesController } from "@/lib/store";
import type { BodyFieldHandle } from "../parts/body-field";
import { syncGrow } from "../parts/growing-textarea";

/** The editor's two free-text fields, which hold their own text while the caret is in them. */
export interface EditorFields {
  readonly title: RefObject<HTMLTextAreaElement | null>;
  readonly body: RefObject<BodyFieldHandle | null>;
}

export interface EditorHistoryApi {
  /** Records the note as it now stands; typing edits group. */
  record(kind: EditKind): void;
  undo(): void;
  redo(): void;
  readonly canUndo: boolean;
  readonly canRedo: boolean;
  /** True while the fields are being written from outside (undo, a rewrite): such edits are not recorded. */
  isRestoring(): boolean;
  /** Writes [note]'s title (and body, unless a checklist) into the fields without recording it. */
  showInFields(note: Note): void;
}

/** Writes [value] into an uncontrolled title field and regrows it. */
function setFieldValue(field: HTMLTextAreaElement | null, value: string): void {
  if (field) {
    field.value = value;
    syncGrow(field);
  }
}

function snapshotOf(note: Note): EditorSnapshot {
  return { kind: note.kind, title: note.title, content: note.content, items: note.items };
}

/** Undo and redo for one editor session, starting from the note as opened. */
export function useEditorHistory(noteId: string, fields: EditorFields): EditorHistoryApi {
  const notes = useNotesController();
  const [history] = useState(() => new EditorHistory(snapshotOf(notes.noteById(noteId) ?? makeNote({ id: noteId }))));
  const [canUndo, setCanUndo] = useState(false);
  const [canRedo, setCanRedo] = useState(false);
  const restoring = useRef(false);

  const syncButtons = useCallback((): void => {
    setCanUndo(history.canUndo);
    setCanRedo(history.canRedo);
  }, [history]);

  const record = useCallback(
    (kind: EditKind): void => {
      const current = notes.noteById(noteId);
      if (restoring.current || !current) {
        return;
      }
      history.record(snapshotOf(current), kind);
      syncButtons();
    },
    [notes, noteId, history, syncButtons],
  );

  // Field writes fire input events; those must not land as edits of their own.
  const writeFields = (title: string, content: string | null): void => {
    setFieldValue(fields.title.current, title);
    if (content !== null) {
      fields.body.current?.setText(content);
    }
  };

  const unrecorded = (write: () => void): void => {
    restoring.current = true;
    try {
      write();
    } finally {
      restoring.current = false;
    }
  };

  const apply = (snapshot: EditorSnapshot): void => {
    unrecorded(() => {
      if (document.activeElement instanceof HTMLElement) {
        document.activeElement.blur();
      }
      writeFields(snapshot.title, snapshot.content);
      notes.updateNoteContent(noteId, { kind: snapshot.kind, title: snapshot.title, content: snapshot.content, items: snapshot.items });
      history.resetTo(snapshot);
    });
    syncButtons();
  };

  const step = (direction: "undo" | "redo"): void => {
    const current = notes.noteById(noteId);
    if (!current) {
      return;
    }
    const target = direction === "undo" ? history.undo(snapshotOf(current)) : history.redo(snapshotOf(current));
    if (target) {
      apply(target);
    }
  };

  return {
    record,
    undo: () => step("undo"),
    redo: () => step("redo"),
    canUndo,
    canRedo,
    isRestoring: () => restoring.current,
    showInFields: (note) => unrecorded(() => writeFields(note.title, note.kind === "checklist" ? null : note.content)),
  };
}
