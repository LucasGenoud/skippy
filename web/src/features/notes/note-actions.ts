"use client";

import { Archive, ArchiveArrowUp, CircleAlert, Copy, CopyPlus, LayoutTemplate, Trash2, WandSparkles } from "@/lib/theme/material-icons";

import { showAppSnack } from "@/components/common/snack";
import { L10n } from "@/lib/i18n";
import { ApiError, errorMessage } from "@/lib/api/errors";
import type { DroppedFile } from "@/lib/models/misc";
import { isNoteEmpty, type Note, type NoteRewriteTask } from "@/lib/models/note";
import { navigate } from "@/lib/router";
import type { NotesStore } from "@/lib/store";
import { MAX_UPLOAD_BYTES } from "@/lib/util/mime";
import { noteToPlainText } from "@/lib/util/note-export";

import { rewriteFailureSentence } from "./card/card-rules";

// What the card, the editor and the home screen all do to a note, written
// once so they cannot drift apart: each changes the store and says what
// happened, with an undo where there is one. Ported from `note_actions.dart`.

const BYTES_PER_MEGABYTE = 1024 * 1024;

/** Archives [note], or brings it back out of the archive, offering an undo. */
export function toggleArchive(store: NotesStore, note: Note): void {
  const wasArchived = note.archived;
  store.setArchived(note.id, !wasArchived);
  showAppSnack(wasArchived ? L10n.current.noteUnarchived : L10n.current.noteArchived, {
    icon: wasArchived ? ArchiveArrowUp : Archive,
    undo: () => store.setArchived(note.id, wasArchived),
  });
}

/** Moves the note to Trash, offering an undo. */
export function trashNote(store: NotesStore, id: string): void {
  store.moveToTrash(id);
  showAppSnack(L10n.current.noteMovedToTrash, { icon: Trash2, kind: "danger", undo: () => store.restoreFromTrash(id) });
}

/** Puts [note] on the clipboard as plain text, labels left out like the Dart client. */
export async function copyNoteText(note: Note): Promise<void> {
  await writeNoteClipboard(noteToPlainText(note).trimEnd());
}

export async function copyNotesText(notes: readonly Note[]): Promise<void> {
  const copyable = notes.filter((note) => !isNoteEmpty(note));
  if (copyable.length === 0) {
    showAppSnack(L10n.current.nothingToCopy);
    return;
  }

  const text = copyable.map((note) => noteToPlainText(note).trimEnd()).join("\n\n");
  if (await writeNoteClipboard(text)) {
    showAppSnack(L10n.current.notesCopied(copyable.length), { icon: Copy });
  }
}

async function writeNoteClipboard(text: string): Promise<boolean> {
  try {
    await navigator.clipboard.writeText(text);
    return true;
  } catch {
    showAppSnack(L10n.current.copyNoteFailed, { icon: CircleAlert, kind: "danger" });
    return false;
  }
}

/** Duplicates [id] and names the copy, offering the way in (`_duplicate` in note_card.dart). */
export function duplicateNote(store: NotesStore, id: string): Note | null {
  const copy = store.duplicate(id);
  if (!copy) {
    return null;
  }
  // The copy lands at the front, which is not necessarily where you are
  // looking; opening it outright would get in the way of duplicating a few.
  showAppSnack(L10n.current.duplicatedAs(copy.title), {
    icon: CopyPlus,
    action: { label: L10n.current.open, onClick: () => navigate({ name: "note", noteId: copy.id }) },
  });
  return copy;
}

/** Keeps a copy of note [id] among the templates, and says so. */
export function saveNoteAsTemplate(store: NotesStore, id: string): void {
  if (store.saveAsTemplate(id)) {
    showAppSnack(L10n.current.savedAsTemplate, { icon: LayoutTemplate });
  }
}

/** Starts a note from template [id] and opens it. */
export function openFromTemplate(store: NotesStore, id: string, labelIds: readonly string[] = []): void {
  const note = store.startFromTemplate(id, labelIds);
  if (note) {
    navigate({ name: "note", noteId: note.id });
  }
}

/** Has the workspace's AI rewrite the note, and says how that went. */
export async function rewriteWithAi(store: NotesStore, id: string, task: NoteRewriteTask): Promise<boolean> {
  try {
    await store.rewriteNote(id, task);
  } catch (error) {
    const reason = error instanceof ApiError ? error.serverMessage : errorMessage(error);
    showAppSnack(L10n.current.rewriteFailed(rewriteFailureSentence(reason)), { icon: CircleAlert, kind: "danger" });
    return false;
  }
  showAppSnack(L10n.current.taskComplete(task.name), { icon: WandSparkles });
  return true;
}

/** [files] without the ones over the upload limit, saying so when any were left out. */
export function filesWithinLimit<T extends { readonly size: number }>(files: readonly T[]): T[] {
  const accepted = files.filter((f) => f.size <= MAX_UPLOAD_BYTES);
  if (accepted.length !== files.length) {
    showAppSnack(L10n.current.filesLimited(MAX_UPLOAD_BYTES / BYTES_PER_MEGABYTE), { icon: CircleAlert, kind: "warning" });
  }
  return accepted;
}

/** A picked browser file as the store's upload input. */
export function droppedFile(file: File): DroppedFile {
  return { name: file.name || "file", mime: file.type || "application/octet-stream", bytes: file };
}

/** Uploads [files] onto [noteId] one by one, naming each that failed. */
export async function uploadFiles(store: NotesStore, noteId: string, files: readonly File[]): Promise<void> {
  for (const file of files) {
    try {
      await store.uploadFile(noteId, file, file.type || "application/octet-stream", file.name || "file");
    } catch {
      showAppSnack(file.name ? L10n.current.uploadNamedFailed(file.name) : L10n.current.uploadFileFailed, { icon: CircleAlert, kind: "danger" });
    }
  }
}
