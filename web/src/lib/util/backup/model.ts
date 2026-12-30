import type { AiSwitches, NoteCollection, SavedView } from "@/lib/models/workspace";
import type { ItemReminder, NoteKind, NotePattern } from "@/lib/models/note";
import { type ReminderRepeat } from "@/lib/models/reminder-repeat";

// Shared by archive parsing, restore, and demo data without loading JSZip.
export type BackupProgress = (completed: number, total: number) => void;

export interface BackupLabel {
  readonly id: string;
  readonly name: string;
  readonly color: string | null;
  readonly icon: string | null;
  readonly position: number;
  /**
   * The collection the label is limited to, or null for every collection.
   * Absent in backups written before labels could be limited.
   */
  readonly collectionId?: string | null;
}

export interface BackupStage {
  readonly collectionId: string | null;
  readonly id: string;
  readonly name: string;
  readonly color: string | null;
  readonly position: number;
}

export interface BackupChecklistItem {
  readonly id: string;
  readonly text: string;
  readonly done: boolean;
  /** Nesting level; absent (0) in backups written before subtasks existed. */
  readonly depth?: number;
}

export interface BackupAttachment {
  /**
   * The attachment's id when backed up, so a restore can point pictures
   * placed in the text at the re-uploaded file. Empty in older backups.
   */
  readonly id?: string;
  readonly filename: string;
  readonly mime: string;
  readonly bytes: Uint8Array;
}

export interface BackupNote {
  readonly collectionId: string | null;
  readonly id: string;
  readonly kind: NoteKind;
  readonly title: string;
  readonly content: string;
  readonly items: readonly BackupChecklistItem[];
  readonly color: string;
  readonly pattern: NotePattern;
  readonly pinned: boolean;
  readonly archived: boolean;
  readonly trashed: boolean;
  readonly isTemplate: boolean;
  readonly position: number;
  readonly gridSpan: number;
  readonly stageId: string | null;
  readonly stagePosition: number;
  readonly reminderAt: Date | null;
  readonly reminderRepeat: ReminderRepeat | null;
  readonly itemReminders: readonly ItemReminder[];
  readonly createdAt: Date;
  readonly updatedAt: Date;
  readonly labelIds: readonly string[];
  readonly attachments: readonly BackupAttachment[];
}

export interface BackupWorkspace {
  readonly collections: readonly NoteCollection[];
  readonly savedViews: readonly SavedView[];
  readonly id: string;
  readonly name: string;
  readonly isDefault: boolean;
  readonly notesEnabled: boolean;
  readonly boardEnabled: boolean;
  /** A backup from before switches reads as everything on. */
  readonly aiSwitches: AiSwitches;
  readonly labels: readonly BackupLabel[];
  readonly stages: readonly BackupStage[];
  readonly notes: readonly BackupNote[];
}

export interface BackupBundle {
  readonly workspaces: readonly BackupWorkspace[];
}

export const workspaceAttachmentCount = (w: BackupWorkspace): number => w.notes.reduce((n, note) => n + note.attachments.length, 0);
export interface BackupRestoreResult {
  readonly workspaces: number;
  readonly notes: number;
  readonly attachments: number;
  readonly labels: number;
  readonly stages: number;
}

/** A restore or import that could not complete; the message is for the user. */
export class BackupRestoreError extends Error {
  constructor(
    message: string,
    readonly restoredNotes: number,
  ) {
    super(message);
    this.name = "BackupRestoreError";
  }
}
