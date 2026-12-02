import { L10n } from "@/lib/i18n";

// The words a restore or import ends with, success or partial failure.

export function restoredMessage(result: { notes: number; attachments: number; workspaces: number }): string {
  const t = L10n.current;
  return t.restoreDone(t.notesCount(result.notes), t.filesCount(result.attachments), t.workspacesCount(result.workspaces));
}

export function importedMessage(result: { notes: number; attachments: number }): string {
  const t = L10n.current;
  return t.keepDone(t.notesCount(result.notes), t.filesCount(result.attachments));
}

/** A failure that stopped partway says how far it got. */
export function partialMessage(message: string, done: number, verb: "restored" | "imported"): string {
  if (done === 0) {
    return message;
  }
  return verb === "restored" ? L10n.current.restorePartial(message, done) : L10n.current.keepPartial(message, done);
}
