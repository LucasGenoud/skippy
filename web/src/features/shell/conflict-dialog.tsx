"use client";

import { useEffect, useMemo, useState } from "react";
import { FormDialog } from "@/components/common/form-dialog";
import { Button } from "@/components/ui/button";
import { VersionChanges } from "@/features/editor/version-changes";
import { useT } from "@/lib/i18n";
import { parseNote, type Note } from "@/lib/models/note";
import type { ConflictChoice, SyncIssue } from "@/lib/state/sync-issue";
import { canDiff } from "@/lib/state/version-diff";
import { formatClock, formatDate, useNotesController, useSettings } from "@/lib/store";
import { LoaderCircle } from "@/lib/theme/material-icons";

type Theirs = { state: "loading" } | { state: "failed" } | { state: "ready"; note: Note };

/**
 * A note changed in two places: both versions in one comparison, and which of
 * them to keep (`ConflictDialog`).
 */
export function ConflictDialog({ issue, open, onOpenChange }: { issue: SyncIssue; open: boolean; onOpenChange(open: boolean): void }) {
  const t = useT();
  const notes = useNotesController();
  const dateFormat = useSettings((s) => s.dateFormat);
  const use24h = useSettings((s) => s.use24hTime);
  const mine = useMemo(() => parseNote(issue.note), [issue]);
  const [theirs, setTheirs] = useState<Theirs>({ state: "loading" });
  const [attempt, setAttempt] = useState(0);

  useEffect(() => {
    let live = true;
    notes
      .conflictingNote(issue)
      .catch(() => null)
      .then((note) => {
        if (live) {
          setTheirs(note ? { state: "ready", note } : { state: "failed" });
        }
      });
    return () => {
      live = false;
    };
  }, [notes, issue, attempt]);

  const retry = (): void => {
    setTheirs({ state: "loading" });
    setAttempt((n) => n + 1);
  };

  const choose = (choice: ConflictChoice): void => {
    if (theirs.state === "ready") {
      notes.resolveConflict(issue, theirs.note, choice);
      onOpenChange(false);
    }
  };

  const stamp = (at: Date): string =>
    `${formatDate(at, dateFormat, at.getFullYear() !== new Date().getFullYear())} · ${formatClock(at, use24h)}`;
  const blocked = theirs.state !== "ready";

  return (
    <FormDialog
      open={open}
      onOpenChange={onOpenChange}
      title={t.conflictTitle}
      width="wide"
      footer={
        <>
          <Button variant="outline" disabled={blocked} onClick={() => choose("both")}>
            {t.conflictKeepBoth}
          </Button>
          <Button variant="outline" disabled={blocked} onClick={() => choose("theirs")}>
            {t.conflictKeepTheirs}
          </Button>
          <Button disabled={blocked} onClick={() => choose("mine")}>
            {t.conflictKeepMine}
          </Button>
        </>
      }
    >
      {theirs.state === "loading" ? (
        <div className="flex justify-center p-6">
          <LoaderCircle aria-hidden className="size-5 animate-spin-pulse text-on-surface-variant" />
        </div>
      ) : theirs.state === "failed" ? (
        <div className="flex flex-col items-start gap-3 text-sm">
          {t.conflictUnavailable}
          <Button type="button" variant="outline" size="sm" onClick={retry}>
            {t.retry}
          </Button>
        </div>
      ) : (
        <div className="flex animate-in flex-col gap-3 fade-in-0">
          <div className="flex flex-col gap-2">
            <Side side="mine" name={t.conflictMine} detail={t.conflictMineHint} />
            <Side side="theirs" name={t.conflictTheirs} detail={stamp(theirs.note.updatedAt)} />
          </div>
          {/* A drawing or a tracker is data, which reads as noise line by line. */}
          {canDiff(theirs.note, mine) ? (
            <div className="overflow-hidden rounded-md border border-hairline px-4 py-2">
              <VersionChanges before={theirs.note} after={mine} />
            </div>
          ) : null}
          <p className="text-xs text-on-surface-variant">{t.conflictKeepBothHint}</p>
        </div>
      )}
    </FormDialog>
  );
}

const SIDES = {
  mine: { sign: "+", className: "bg-(--diff-added-bg) text-(--diff-added-sign)" },
  theirs: { sign: "−", className: "bg-(--diff-removed-bg) text-(--diff-removed-sign)" },
} as const;

/** One version's line in the legend: its sign in the comparison, its name, and where or when it was written. */
function Side({ side, name, detail }: { side: keyof typeof SIDES; name: string; detail: string }) {
  const { sign, className } = SIDES[side];
  return (
    <p className="flex items-center gap-2 text-sm">
      <span aria-hidden className={`flex size-5 shrink-0 items-center justify-center rounded-xs font-mono ${className}`}>
        {sign}
      </span>
      <span className="font-medium text-on-surface">{name}</span>
      <span className="text-xs text-on-surface-variant">{detail}</span>
    </p>
  );
}
