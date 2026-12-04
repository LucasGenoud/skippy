import type { Api } from "@/lib/api/client";
import type { Label, Note, Stage, Workspace } from "@/lib/models";
import { reconcileList, reconcileNotes, reconcileValue } from "@/lib/state/snapshot-reuse";
import type { NotesData } from "./notes-store";

export interface NotesSnapshot {
  readonly notes: readonly Note[];
  readonly workspaces: readonly Workspace[];
  readonly labels: readonly Label[];
  readonly stages: readonly Stage[];
  readonly checklistHistory: Readonly<Record<string, readonly string[]>>;
}

export async function fetchNotesSnapshot(api: Api): Promise<NotesSnapshot> {
  const [workspaces, notes, labels, stages, checklistHistory] = await Promise.all([
    api.fetchWorkspaces(),
    api.fetchNotes(),
    api.fetchLabels(),
    api.fetchStages(),
    api.fetchChecklistHistory(),
  ]);
  return { notes, workspaces, labels, stages, checklistHistory };
}

/** Keep unchanged records by reference so a refetch leaves their subscribers alone. */
export function reconcileSnapshot(previous: NotesData, snapshot: NotesSnapshot): NotesData {
  return {
    ...previous,
    ...reconcileNotes(previous, snapshot.notes),
    labels: reconcileList(previous.labels, snapshot.labels),
    stages: reconcileList(previous.stages, snapshot.stages),
    workspaces: reconcileList(previous.workspaces, snapshot.workspaces),
    checklistHistory: reconcileValue(previous.checklistHistory, snapshot.checklistHistory),
  };
}
