"use client";

import type { NoteMoveTarget } from "@/features/editor/parts/move-note-dialog";
import { useLabelsForNote, useNote, useStagesForNote, useWorkspace } from "@/lib/store";

// What the note menu's organize rows show beside their names: the labels a
// note carries, and where it is filed. A row then says where the note is,
// not what the row does.

const SEPARATOR = " · ";

export interface NoteHints {
  readonly labels: string | null;
  readonly place: string | null;
}

/** [targets] are the menu's move tabs; the column joins the place only when one of them is. */
export function useNoteHints(noteId: string, targets: readonly NoteMoveTarget[]): NoteHints {
  const note = useNote(noteId);
  const offered = useLabelsForNote(noteId);
  const stages = useStagesForNote(noteId);
  const workspace = useWorkspace(note?.workspaceId);
  if (!note) {
    return { labels: null, place: null };
  }

  const names = offered.filter((l) => note.labelIds.includes(l.id)).map((l) => l.name);
  const parts: string[] = [];
  if (targets.includes("workspace") && workspace) {
    parts.push(workspace.name);
  }
  const collection = workspace?.collections.find((c) => c.id === note.collectionId);
  if (targets.includes("collection") && collection) {
    parts.push(collection.name);
  }
  const stage = stages.find((s) => s.id === note.stageId);
  if (targets.includes("stage") && stage) {
    parts.push(stage.name);
  }
  return { labels: names.length > 0 ? names.join(", ") : null, place: parts.length > 0 ? parts.join(SEPARATOR) : null };
}
