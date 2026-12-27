import { aiAllows, type WorkspaceAi } from "@/lib/models/workspace";
import { peopleOn } from "@/lib/state/assignees";
import { holdsData, isNoteEmpty, isNoteOwnedBy, type Note, type NoteRewriteTask, type Stage, type Workspace } from "@/lib/models";

// Which actions a note offers right now, so the card's menu and the editor's
// cannot disagree. A null note is the editor's unsaved draft. Ported from
// `state/note_availability.dart`.

/** What availability needs from the notes store. */
interface AvailabilitySource {
  readonly currentUserId: string | null;
  readonly workspaces: readonly Workspace[];
  canAutoDiscard(id: string): boolean;
  aiIn(workspaceId: string | null | undefined): WorkspaceAi;
  workspaceById(id: string | null | undefined): Workspace | null;
  stagesForNote(note: Note | null): Stage[];
}

export interface NoteAvailability {
  /** Trash and moving between workspaces are the owner's calls. */
  readonly isOwner: boolean;
  /** Everything except reading is off in Trash. */
  readonly canEdit: boolean;
  /**
   * Reminders, files, people and filing belong to notes. A template is only
   * ever copied from, so it takes none of them.
   */
  readonly canUseAsNote: boolean;
  readonly canArchive: boolean;
  readonly canTrash: boolean;
  /** There has to be someone else to give it to. */
  readonly canAssign: boolean;
  readonly canCopy: boolean;
  readonly canDuplicate: boolean;
  /** A clip belongs to its own note, so an audio note has nothing to keep. */
  readonly canSaveAsTemplate: boolean;
  /** A template with something in it can start a note. */
  readonly canStartNote: boolean;
  readonly canShowHistory: boolean;
  readonly canSetGridSpan: boolean;
  readonly canMoveToCollection: boolean;
  readonly canMoveToWorkspace: boolean;
  readonly canMoveToStage: boolean;
  /** AI editing follows the note's workspace: its switch, its owner's tasks. */
  readonly canRewrite: boolean;
  readonly rewriteTasks: readonly NoteRewriteTask[];
  /** A page summary is appended to the body, which checklists and audio lack. */
  readonly canSummarizeLinks: boolean;
}

export function noteAvailability(source: AvailabilitySource, note: Note | null): NoteAvailability {
  const live = !(note?.trashed ?? false);
  const usable = live && !(note?.isTemplate ?? false);
  const hasContent = note !== null && !isNoteEmpty(note);
  // An empty draft is thrown away on close; filing it first would let it outlive its editor.
  const discardable = note === null ? true : source.canAutoDiscard(note.id);
  const ai = source.aiIn(note?.workspaceId);
  const isOwner = note === null ? true : isNoteOwnedBy(note, source.currentUserId);
  const isAudio = note?.kind === "audio";
  const isChecklist = note?.kind === "checklist";
  // A drawing's strokes or a tracker's log are data no model may rewrite.
  const isData = note !== null && holdsData(note.kind);
  return {
    isOwner,
    canEdit: live,
    canUseAsNote: usable,
    canArchive: usable && !discardable,
    canTrash: live && isOwner && !discardable,
    canAssign: usable && note !== null && peopleOn(note, source.workspaceById(note.workspaceId), source.currentUserId).length > 1,
    canCopy: hasContent,
    canDuplicate: live && hasContent,
    canSaveAsTemplate: usable && hasContent && !isAudio,
    canStartNote: live && !usable && hasContent,
    canShowHistory: hasContent,
    canSetGridSpan: live && note !== null,
    canMoveToCollection: usable && source.workspaceById(note?.workspaceId) !== null,
    canMoveToWorkspace: live && hasContent && isOwner && source.workspaces.length > 1,
    canMoveToStage: usable && hasContent && source.stagesForNote(note).length > 0,
    // An audio note's text is its transcript, which can be rewritten too.
    canRewrite: live && hasContent && !isData && aiAllows(ai, "writing"),
    rewriteTasks: ai.rewriteTasks,
    canSummarizeLinks: live && !isChecklist && !isAudio && !isData && aiAllows(ai, "writing"),
  };
}

export function availabilityEqual(a: NoteAvailability, b: NoteAvailability): boolean {
  return (Object.keys(a) as (keyof NoteAvailability)[]).every((k) => a[k] === b[k]);
}
