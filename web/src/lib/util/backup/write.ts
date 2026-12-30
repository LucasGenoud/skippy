import JSZip from "jszip";
import { aiSwitchesToJson, collectionToJson, savedViewToJson, type Workspace } from "@/lib/models/workspace";
import { itemReminderToJson, itemsToJson, orderedItemReminders, type Attachment, type Label, type Note, type Stage } from "@/lib/models/note";
import { byPosition } from "@/lib/state/sparse-position";
import { BACKUP_FORMAT, BACKUP_VERSION, MANIFEST } from "./format";
import type { BackupProgress } from "./model";

type AttachmentReader = (attachment: Attachment) => Promise<Uint8Array>;

const two = (v: number): string => String(v).padStart(2, "0");

export function backupFilename(now: Date = new Date()): string {
  return `skippy-backup-${now.getFullYear()}-${two(now.getMonth() + 1)}-${two(now.getDate())}.zip`;
}

function safeName(filename: string): string {
  const cleaned = filename.replace(/[/\\\x00-\x1f]/g, "_").trim();
  return cleaned || "file";
}

/** One zip of every supplied (owned) workspace. Memberships are never serialized. */
export async function createBackupArchive(input: {
  workspaces: readonly Workspace[];
  notes: readonly Note[];
  labels: readonly Label[];
  stages: readonly Stage[];
  readAttachment: AttachmentReader;
  now?: Date;
  onProgress?: BackupProgress;
}): Promise<Uint8Array> {
  const zip = new JSZip();
  const total = input.notes.reduce((n, note) => n + note.attachments.length, 0);
  let completed = 0;
  const workspaceDocs: Record<string, unknown>[] = [];

  for (const [workspaceIndex, workspace] of input.workspaces.entries()) {
    const labels = input.labels.filter((l) => l.workspaceId === workspace.id).sort(byPosition);
    const stages = input.stages.filter((s) => s.workspaceId === workspace.id).sort(byPosition);
    const notes = input.notes.filter((n) => n.workspaceId === workspace.id).sort(byPosition);
    const noteDocs: Record<string, unknown>[] = [];
    for (const [noteIndex, note] of notes.entries()) {
      const attachmentDocs: Record<string, unknown>[] = [];
      for (const [attachmentIndex, attachment] of note.attachments.entries()) {
        const bytes = await input.readAttachment(attachment);
        const path = `files/${workspaceIndex}/${noteIndex}/${attachmentIndex}-${safeName(attachment.filename)}`;
        zip.file(path, bytes);
        attachmentDocs.push({ id: attachment.id, path, filename: attachment.filename, mime: attachment.mime, size: bytes.length });
        completed++;
        input.onProgress?.(completed, total);
      }
      noteDocs.push({
        id: note.id,
        collection_id: note.collectionId,
        kind: note.kind,
        title: note.title,
        content: note.content,
        items: itemsToJson(note.items),
        color: note.color,
        pattern: note.pattern,
        pinned: note.pinned,
        archived: note.archived,
        trashed: note.trashed,
        ...(note.isTemplate ? { is_template: true } : {}),
        position: note.position,
        grid_span: note.gridSpan,
        stage_id: note.stageId,
        stage_position: note.stagePosition,
        reminder_at: note.reminderAt?.toISOString() ?? null,
        reminder_repeat: note.reminderRepeat,
        item_reminders: orderedItemReminders(note).map(itemReminderToJson),
        created_at: note.createdAt.toISOString(),
        updated_at: note.updatedAt.toISOString(),
        label_ids: [...note.labelIds],
        attachments: attachmentDocs,
      });
    }
    workspaceDocs.push({
      id: workspace.id,
      name: workspace.name,
      is_default: workspace.isDefault,
      notes_enabled: workspace.notesEnabled,
      board_enabled: workspace.boardEnabled,
      ai: aiSwitchesToJson(workspace.ai.switches),
      collections: workspace.collections.map(collectionToJson),
      smart_views: workspace.savedViews.map(savedViewToJson),
      labels: labels.map((l) => ({
        id: l.id,
        name: l.name,
        color: l.color,
        icon: l.icon,
        position: l.position,
        collection_id: l.collectionId ?? null,
      })),
      stages: stages.map((s) => ({ id: s.id, collection_id: s.collectionId, name: s.name, color: s.color, position: s.position })),
      notes: noteDocs,
    });
  }

  const manifest = JSON.stringify(
    {
      format: BACKUP_FORMAT,
      version: BACKUP_VERSION,
      exported_at: (input.now ?? new Date()).toISOString(),
      workspaces: workspaceDocs,
    },
    null,
    2,
  );
  zip.file(MANIFEST, manifest);
  return zip.generateAsync({ type: "uint8array", compression: "DEFLATE" });
}
