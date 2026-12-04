"use client";

import { useState } from "react";
import { ArchiveRestore } from "@/lib/theme/material-icons";
import { Button } from "@/components/ui/button";
import { useT } from "@/lib/i18n";
import type { BackupBundle } from "@/lib/util/backup/model";
import { CheckRow } from "../kit/check-row";
import { FormDialog } from "@/components/common/form-dialog";

/** Picks which backed-up workspaces replace the owned ones. */
export default function RestoreBackupDialog({
  backup,
  open,
  onOpenChange,
  onRestore,
}: {
  backup: BackupBundle;
  open: boolean;
  onOpenChange: (open: boolean) => void;
  onRestore: (workspaceIds: ReadonlySet<string>) => void;
}) {
  const t = useT();
  const [selected, setSelected] = useState<ReadonlySet<string>>(() => new Set(backup.workspaces.map((w) => w.id)));

  function toggle(id: string, on: boolean) {
    setSelected((s) => {
      const next = new Set(s);
      if (on) {
        next.add(id);
      } else {
        next.delete(id);
      }
      return next;
    });
  }

  return (
    <FormDialog
      open={open}
      onOpenChange={onOpenChange}
      title={t.restoreChooseWorkspaces}
      width="wide"
      footer={
        <>
          <Button variant="ghost" onClick={() => onOpenChange(false)}>
            {t.cancel}
          </Button>
          <Button
            disabled={selected.size === 0}
            onClick={() => {
              onOpenChange(false);
              onRestore(selected);
            }}
          >
            <ArchiveRestore aria-hidden />
            {t.restoreReplace}
          </Button>
        </>
      }
    >
      <div className="flex flex-col gap-3">
        <p className="text-sm text-on-surface">{t.restoreChooseHint}</p>
        <div className="flex flex-col">
          {backup.workspaces.map((w) => (
            <CheckRow
              key={w.id}
              title={w.name}
              subtitle={`${t.notesCount(w.notes.length)} · ${t.labelsCount(w.labels.length)} · ${t.columnsCount(w.stages.length)}`}
              checked={selected.has(w.id)}
              onCheckedChange={(on) => toggle(w.id, on)}
            />
          ))}
        </div>
        <p className="text-sm text-error">{t.restoreIrreversible}</p>
      </div>
    </FormDialog>
  );
}
