"use client";

import { isLiveNote } from "@/lib/models/note";
import { useState } from "react";
import { Copy, Lock, LogOut, Trash2 } from "@/lib/theme/material-icons";
import { showAppSnack } from "@/components/common/snack";
import {
  AlertDialog,
  AlertDialogCancel,
  AlertDialogContent,
  AlertDialogDescription,
  AlertDialogFooter,
  AlertDialogHeader,
  AlertDialogTitle,
} from "@/components/ui/alert-dialog";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { L10n, useT } from "@/lib/i18n";
import type { Workspace } from "@/lib/models";
import { closeTo } from "@/lib/router";
import { useNotesController, useNotesSelector } from "@/lib/store";
import { copyText } from "@/lib/browser/files";
import { Hint, SettingsRow } from "@/components/common/settings-rows";
import { useOpenKey } from "@/hooks/use-open-key";

/** What deleting a workspace with [noteCount] live notes takes with it. */
export function deletionMessage(noteCount: number): string {
  return L10n.current.deleteWorkspaceBody(noteCount);
}

/** Delete (owner, not the default), leave (member), or why neither applies. */
export function DangerZone({ workspace, isOwner }: { workspace: Workspace; isOwner: boolean }) {
  const t = useT();
  const notes = useNotesController();
  const canDelete = useNotesSelector(() => notes.canDeleteWorkspace(workspace.id), Object.is, [workspace.id]);
  const [confirmOpen, setConfirmOpen] = useState(false);
  const confirmKey = useOpenKey(confirmOpen);

  if (canDelete) {
    const noteCount = notes.notesInWorkspace(workspace.id).filter(isLiveNote).length;
    return (
      <div className="flex flex-col gap-3 px-3">
        <Hint className="px-0">{t.deleteWorkspaceHint}</Hint>
        <Button variant="outline" className="h-11 border-error text-error hover:text-error" onClick={() => setConfirmOpen(true)}>
          <Trash2 aria-hidden />
          {t.deleteWorkspace}
        </Button>
        <DeleteWorkspaceDialog
          key={confirmKey}
          workspace={workspace}
          noteCount={noteCount}
          open={confirmOpen}
          onOpenChange={setConfirmOpen}
          onConfirm={() => {
            setConfirmOpen(false);
            closeTo({ name: "home" });
            notes.deleteWorkspace(workspace.id);
            showAppSnack(t.deletedThing(workspace.name), { icon: Trash2, kind: "danger" });
          }}
        />
      </div>
    );
  }
  if (!isOwner) {
    return (
      <SettingsRow
        icon={LogOut}
        title={t.leaveWorkspace}
        subtitle={t.leaveWorkspaceHint}
        trailing={null}
        onClick={() => {
          const me = notes.currentUserId;
          if (me === null) {
            return;
          }
          closeTo({ name: "home" });
          notes.removeWorkspaceMember(workspace.id, me);
        }}
      />
    );
  }
  // The workspace made with the account has nowhere to hand its notes over to.
  return <SettingsRow icon={Lock} title={t.defaultWorkspace} subtitle={t.defaultWorkspaceHint} disabled />;
}

/** The name, typed back, confirms a delete that takes every note with it. */
function DeleteWorkspaceDialog({
  workspace,
  noteCount,
  open,
  onOpenChange,
  onConfirm,
}: {
  workspace: Workspace;
  noteCount: number;
  open: boolean;
  onOpenChange: (open: boolean) => void;
  onConfirm: () => void;
}) {
  const t = useT();
  const [typed, setTyped] = useState("");
  const matches = typed === workspace.name;
  return (
    <AlertDialog open={open} onOpenChange={onOpenChange}>
      <AlertDialogContent>
        <AlertDialogHeader>
          <AlertDialogTitle>{t.deleteThingTitle(workspace.name)}</AlertDialogTitle>
          <AlertDialogDescription>{deletionMessage(noteCount)}</AlertDialogDescription>
        </AlertDialogHeader>
        <form
          className="flex flex-col gap-2"
          onSubmit={(e) => {
            e.preventDefault();
            if (matches) {
              onConfirm();
            }
          }}
        >
          <div className="flex flex-wrap items-center gap-1.5 text-xs text-on-surface-variant">
            {t.typeToConfirmBefore}
            <Button
              type="button"
              variant="secondary"
              size="xs"
              className="max-w-full"
              onClick={() => void copyText(workspace.name)}
              title={t.copyWorkspaceName}
            >
              <Copy aria-hidden />
              <span className="truncate">{workspace.name}</span>
            </Button>
            {t.typeToConfirmAfter}
          </div>
          <Input aria-label={t.workspaceName} autoFocus value={typed} onChange={(e) => setTyped(e.target.value)} />
        </form>
        <AlertDialogFooter>
          <AlertDialogCancel>{t.cancel}</AlertDialogCancel>
          <Button variant="destructive" disabled={!matches} onClick={onConfirm}>
            {t.delete}
          </Button>
        </AlertDialogFooter>
      </AlertDialogContent>
    </AlertDialog>
  );
}
