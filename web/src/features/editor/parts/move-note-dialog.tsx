"use client";

import { useState, type ReactNode } from "react";
import { Check, Folder, Layers } from "@/lib/theme/material-icons";
import { useReducedMotion } from "motion/react";
import { cn } from "cn";

import { Dialog, DialogContent, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Button } from "@/components/ui/button";
import { CrossFade } from "@/components/common/reveal";
import { menuItem } from "@/components/ui/surface-styles";
import { useT } from "@/lib/i18n";
import { isWorkspaceShared } from "@/lib/models/workspace";
import { useNote, useNotesController, useStagesForNote, useWorkspaces } from "@/lib/store";
import { normalizeHex } from "@/lib/theme/palette";
import { LabelIcon } from "@/lib/theme/label-style";

// Where a note can go (`move_note_sheet.dart`): a column of its board, another
// collection of its workspace, or another workspace. The kinds of move are
// tabs of one picker rather than three menu rows; the current place is ticked,
// and picking one closes the picker, then moves.

export type NoteMoveTarget = "stage" | "collection" | "workspace";

export function MoveNoteDialog({
  noteId,
  targets,
  initial,
  onOpenChange,
}: {
  noteId: string;
  targets: readonly NoteMoveTarget[];
  /** The tab shown first, or null while closed. */
  initial: NoteMoveTarget | null;
  onOpenChange(open: boolean): void;
}) {
  return (
    <Dialog open={initial !== null} onOpenChange={onOpenChange}>
      <DialogContent aria-describedby={undefined} className="max-h-[70dvh]">
        {initial !== null ? <Destinations noteId={noteId} targets={targets} initial={initial} onDone={() => onOpenChange(false)} /> : null}
      </DialogContent>
    </Dialog>
  );
}

function Destinations({ noteId, targets, initial, onDone }: { noteId: string; targets: readonly NoteMoveTarget[]; initial: NoteMoveTarget; onDone(): void }) {
  const t = useT();
  const store = useNotesController();
  const note = useNote(noteId);
  const stages = useStagesForNote(noteId);
  const workspaces = useWorkspaces();
  const reduced = useReducedMotion();
  const [target, setTarget] = useState(initial);
  if (!note) {
    return null;
  }
  const tabbed = targets.length > 1;
  const tabLabel: Record<NoteMoveTarget, string> = { stage: t.column, collection: t.collection, workspace: t.workspace };
  const done = (move: () => void) => () => {
    onDone();
    move();
  };

  let rows: ReactNode;
  if (target === "stage") {
    rows = (
      <>
        <Destination
          leading={<Dot color={null} />}
          label={t.unassigned}
          selected={note.stageId === null}
          onPick={done(() => store.setNoteStage(note.id, null))}
        />
        {stages.map((stage) => (
          <Destination
            key={stage.id}
            leading={<Dot color={stage.color} />}
            label={stage.name}
            selected={note.stageId === stage.id}
            onPick={done(() => store.setNoteStage(note.id, stage.id))}
          />
        ))}
      </>
    );
  } else if (target === "collection") {
    const collections = workspaces.find((w) => w.id === note.workspaceId)?.collections ?? [];
    rows = collections.map((c) => (
      <Destination
        key={c.id}
        leading={
          c.icon ? (
            <LabelIcon iconKey={c.icon} style={{ color: normalizeHex(c.color) ?? undefined }} />
          ) : (
            <Folder style={{ color: normalizeHex(c.color) ?? undefined }} />
          )
        }
        label={c.name}
        selected={note.collectionId === c.id}
        onPick={done(() => store.moveToCollection(note.id, c.id))}
      />
    ));
  } else {
    rows = workspaces.map((w) => (
      <Destination
        key={w.id}
        leading={<Layers />}
        label={w.name}
        subtitle={isWorkspaceShared(w) ? t.peopleCount(w.members.length + 1) : undefined}
        selected={note.workspaceId === w.id}
        onPick={done(() => store.moveNoteToWorkspace(note.id, w.id))}
      />
    ));
  }

  return (
    <>
      <DialogHeader>
        <DialogTitle>{tabbed ? t.moveTo : t.moveToTarget(target)}</DialogTitle>
      </DialogHeader>
      {tabbed ? (
        <div role="tablist" className="flex flex-wrap gap-2">
          {targets.map((tab) => (
            <Button
              key={tab}
              role="tab"
              aria-selected={tab === target}
              variant={tab === target ? "secondary" : "outline"}
              size="sm"
              onClick={() => setTarget(tab)}
            >
              {tabLabel[tab]}
            </Button>
          ))}
        </div>
      ) : null}
      <div className="-mx-modal min-h-0 overflow-y-auto px-3">
        <CrossFade stateKey={reduced ? "static" : target} className="w-full">
          <div className="flex w-full flex-col">{rows}</div>
        </CrossFade>
      </div>
    </>
  );
}

function Dot({ color }: { color: string | null }) {
  const hex = normalizeHex(color);
  return <span className={cn("size-4 rounded-full", hex === null && "bg-on-surface-variant")} style={hex ? { background: hex } : undefined} />;
}

function Destination({
  leading,
  label,
  subtitle,
  selected,
  onPick,
}: {
  leading: ReactNode;
  label: string;
  subtitle?: string;
  selected: boolean;
  onPick(): void;
}) {
  return (
    <button
      type="button"
      aria-current={selected || undefined}
      onClick={onPick}
      className={cn(
        menuItem,
        "mb-row w-full py-2 text-left hover:bg-hover focus-visible:bg-hover",
        selected && "bg-secondary-container text-on-secondary-container",
      )}
    >
      <span className="flex size-5 items-center justify-center">{leading}</span>
      <span className="flex min-w-0 flex-1 flex-col">
        <span className="truncate">{label}</span>
        {subtitle ? <span className="truncate text-xs text-on-surface-variant">{subtitle}</span> : null}
      </span>
      {selected ? <Check className="text-primary" /> : null}
    </button>
  );
}
