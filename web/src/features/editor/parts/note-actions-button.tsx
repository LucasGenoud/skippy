"use client";

import { useRef, useState, type ReactNode } from "react";
import {
  Archive,
  ArchiveRestore,
  AudioLines,
  Check,
  Copy,
  CopyPlus,
  EllipsisVertical,
  Folder,
  FolderInput,
  History,
  Kanban,
  ListChecks,
  MarkdownMark,
  NotebookPen,
  Search,
  Text,
  Trash2,
  UserPlus,
  WandSparkles,
} from "@/lib/theme/material-icons";
import { cn } from "cn";

import { Button } from "@/components/ui/button";
import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover";
import { Sheet, SheetContent, SheetTitle } from "@/components/ui/sheet";
import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip";
import { IconButton } from "@/components/common/icon-button";
import { MenuLabel } from "@/components/common/menu-label";
import { menuItem } from "@/components/ui/surface-styles";
import { useT, type Messages } from "@/lib/i18n";
import { holdsData, rewriteTaskLabel, type NoteKind, type NoteRewriteTask } from "@/lib/models/note";
import { Spinner } from "@/features/notes/link-summary-indicator";
import { useMediaQuery, WIDE_QUERY } from "@/hooks/use-media-query";
import type { NoteMoveTarget } from "./move-note-dialog";

// Everything you do *to* a note, as opposed to what you put *into* it
// (`note_actions_button.dart`, d975303). The bottom bar composes; this
// manages. One level, ordered by how often each thing is reached for:
//
//   [Copy] [Find] [Share] [Archive] [Delete]   one tap, same place every time
//   Transcribe again · Move to… · Version history · Duplicate
//   Turn into   (chips)
//   Rewrite     (chips, then "Custom…")
//   Card width  (chips, wide windows)
//
// A popover beside the button on a wide window, a sheet from below on a phone.

export interface NoteActionsButtonProps {
  kind: NoteKind;
  /** Heads the surface, so it is clear which note the actions act on. */
  title: string;
  isOwner: boolean;
  archived: boolean;
  rewriting: boolean;
  gridSpan: number;
  rewriteTasks: readonly NoteRewriteTask[];
  moveTargets: readonly NoteMoveTarget[];
  onFind: (() => void) | null;
  onCopy: (() => void) | null;
  onShare: (() => void) | null;
  onArchive: (() => void) | null;
  onDelete: (() => void) | null;
  onTranscribe: (() => void) | null;
  onMove: ((target: NoteMoveTarget) => void) | null;
  onHistory: (() => void) | null;
  onDuplicate: (() => void) | null;
  onConvert: ((kind: NoteKind) => void) | null;
  onRewrite: ((task: NoteRewriteTask) => void) | null;
  /** "Custom…": the caller asks for the instruction. */
  onCustomRewrite: (() => void) | null;
  onGridSpan: ((span: number) => void) | null;
}

interface Action {
  readonly key: string;
  readonly icon: ReactNode;
  readonly label: string;
  readonly hint: string;
  readonly tone?: "destructive";
  readonly run: () => void;
}

const CONVERT_TARGETS: readonly { kind: NoteKind; icon: ReactNode; label: (t: Messages) => string }[] = [
  { kind: "text", icon: <Text />, label: (t) => t.settingsKindText },
  { kind: "checklist", icon: <ListChecks />, label: (t) => t.kindChecklist },
  { kind: "markdown", icon: <MarkdownMark />, label: (t) => t.kindMarkdown },
];

const MOVE_ICONS: Record<NoteMoveTarget, ReactNode> = { stage: <Kanban />, collection: <Folder />, workspace: <FolderInput /> };
const GRID_SPANS = [1, 2, 3] as const;

export function NoteActionsButton(props: NoteActionsButtonProps) {
  const t = useT();
  const wide = useMediaQuery(WIDE_QUERY);
  const [open, setOpen] = useState(false);
  const surface = useRef<HTMLDivElement>(null);

  const quick: Action[] = [];
  if (props.onCopy) {
    quick.push({ key: "copy", icon: <Copy />, label: t.copy, hint: t.copyToClipboard, run: props.onCopy });
  }
  if (props.onFind) {
    quick.push({ key: "find", icon: <Search />, label: t.find, hint: t.findInNote, run: props.onFind });
  }
  if (props.onShare) {
    quick.push({ key: "share", icon: <UserPlus />, label: t.share, hint: t.collaborators, run: props.onShare });
  }
  if (props.onArchive) {
    quick.push(
      props.archived
        ? { key: "archive", icon: <ArchiveRestore />, label: t.unarchive, hint: t.unarchiveHint, run: props.onArchive }
        : { key: "archive", icon: <Archive />, label: t.archiveAction, hint: t.archiveHint, run: props.onArchive },
    );
  }
  if (props.isOwner && props.onDelete) {
    quick.push({ key: "delete", icon: <Trash2 />, label: t.delete, hint: t.moveToTrash, tone: "destructive", run: props.onDelete });
  }

  const rows: Action[] = [];
  if (props.onTranscribe && props.kind === "audio") {
    rows.push({ key: "transcribe", icon: <AudioLines />, label: t.transcribeAgain, hint: t.transcribeAgainHint, run: props.onTranscribe });
  }
  const onMove = props.onMove;
  const [onlyTarget] = props.moveTargets;
  if (onMove && onlyTarget) {
    const moveHint: Record<NoteMoveTarget, string> = { stage: t.moveStageHint, collection: t.moveCollectionHint, workspace: t.moveWorkspaceHint };
    const targetLabel: Record<NoteMoveTarget, string> = { stage: t.column, collection: t.collection, workspace: t.workspace };
    rows.push(
      props.moveTargets.length === 1
        ? { key: "move", icon: MOVE_ICONS[onlyTarget], label: t.moveToTarget(onlyTarget), hint: moveHint[onlyTarget], run: () => onMove(onlyTarget) }
        : {
            key: "move",
            icon: <FolderInput />,
            label: t.moveToEllipsis,
            hint: props.moveTargets.map((m) => targetLabel[m]).join(", "),
            run: () => onMove(onlyTarget),
          },
    );
  }
  if (props.onHistory) {
    rows.push({ key: "history", icon: <History />, label: t.versionHistory, hint: t.versionHistoryHint, run: props.onHistory });
  }
  if (props.onDuplicate) {
    rows.push({ key: "duplicate", icon: <CopyPlus />, label: t.duplicate, hint: t.duplicateHint, run: props.onDuplicate });
  }

  // Audio comes from a recording, so it is never a target; drawings and trackers have no text form.
  const convertTargets = props.onConvert && !holdsData(props.kind) ? CONVERT_TARGETS.filter((c) => c.kind !== props.kind) : [];
  const offersRewrite = props.onRewrite !== null && props.kind !== "audio" && !holdsData(props.kind);
  // A phone's grid is two columns wide, so a choice of card width there would mostly do nothing.
  const offersGridSpan = props.onGridSpan !== null && wide;
  const empty = quick.length === 0 && rows.length === 0 && convertTargets.length === 0 && !offersRewrite && !offersGridSpan;

  // The surface closes before the action runs, so a dialog it opens never overlaps it.
  const pick = (run: () => void) => () => {
    setOpen(false);
    run();
  };

  const body = (
    <div className="flex flex-col pb-3">
      <p className="truncate px-5 pt-1 pb-3 text-base font-semibold">{props.title.trim() || t.noteActions}</p>
      {quick.length > 0 ? (
        <div className="flex gap-1.5 px-3 pb-2">
          {quick.map((action) => (
            <Tooltip key={action.key}>
              <TooltipTrigger asChild>
                <button
                  type="button"
                  onClick={pick(action.run)}
                  className={cn(
                    "flex min-w-0 flex-1 flex-col items-center gap-1.5 rounded-md bg-surface-container-high px-1 py-3 outline-none transition-colors duration-150 ease-standard hover:bg-[color-mix(in_srgb,var(--surface-container-high),var(--on-surface)_6%)] active:bg-[color-mix(in_srgb,var(--surface-container-high),var(--on-surface)_10%)] focus-visible:ring-[3px] focus-visible:ring-ring/50 [&_svg]:size-[22px]",
                    action.tone === "destructive" ? "text-error" : "text-on-surface",
                  )}
                >
                  {action.icon}
                  <span className="w-full truncate text-center text-xs font-medium">{action.label}</span>
                </button>
              </TooltipTrigger>
              <TooltipContent>{action.hint}</TooltipContent>
            </Tooltip>
          ))}
        </div>
      ) : null}
      {rows.length > 0 ? (
        <div className="flex flex-col px-1">
          {rows.map((row) => (
            <button key={row.key} type="button" onClick={pick(row.run)} className={cn(menuItem, "w-full text-left hover:bg-hover focus-visible:bg-hover")}>
              {row.icon}
              <MenuLabel label={row.label} hint={row.hint} />
            </button>
          ))}
        </div>
      ) : null}
      {convertTargets.length > 0 || offersRewrite || offersGridSpan ? <div className="mx-5 my-3 h-px bg-hairline" /> : null}
      {convertTargets.length > 0 ? (
        <ChipRow title={t.turnInto}>
          {convertTargets.map((c) => (
            <Button key={c.kind} variant="outline" size="sm" onClick={pick(() => props.onConvert?.(c.kind))}>
              {c.icon}
              {c.label(t)}
            </Button>
          ))}
        </ChipRow>
      ) : null}
      {offersRewrite ? (
        <ChipRow title={t.rewriteWithAi}>
          {props.rewriteTasks.map((task) => (
            <Button key={task.id} variant="outline" size="sm" disabled={props.rewriting} onClick={pick(() => props.onRewrite?.(task))}>
              <WandSparkles />
              {rewriteTaskLabel(task)}
            </Button>
          ))}
          <Button variant="outline" size="sm" disabled={props.rewriting || props.onCustomRewrite === null} onClick={pick(() => props.onCustomRewrite?.())}>
            <NotebookPen />
            {t.rewriteCustom}
          </Button>
        </ChipRow>
      ) : null}
      {offersGridSpan ? (
        <ChipRow title={t.cardWidth}>
          {GRID_SPANS.map((span) => (
            <Button
              key={span}
              variant={props.gridSpan === span ? "secondary" : "outline"}
              size="sm"
              aria-pressed={props.gridSpan === span}
              onClick={pick(() => props.onGridSpan?.(span))}
            >
              {props.gridSpan === span ? <Check /> : null}
              {span === 1 ? t.llmSummaryStandard : t.columnsCount(span)}
            </Button>
          ))}
        </ChipRow>
      ) : null}
    </div>
  );

  const trigger = (
    <IconButton
      label={t.noteActions}
      disabled={empty}
      icon={props.rewriting ? <Spinner className="size-5" /> : <EllipsisVertical />}
      onClick={wide ? undefined : () => setOpen(true)}
    />
  );

  if (!wide) {
    return (
      <>
        {trigger}
        <Sheet open={open} onOpenChange={setOpen}>
          <SheetContent side="bottom" className="max-h-[70dvh] overflow-y-auto pt-4">
            <SheetTitle className="sr-only">{t.noteActions}</SheetTitle>
            {body}
          </SheetContent>
        </Sheet>
      </>
    );
  }
  return (
    <Popover open={open} onOpenChange={setOpen}>
      <PopoverTrigger asChild>{trigger}</PopoverTrigger>
      <PopoverContent
        ref={surface}
        tabIndex={-1}
        align="end"
        className="max-h-[70dvh] w-[min(440px,calc(100vw-2rem))] overflow-y-auto p-0 pt-3 outline-none"
        // Focus the surface, not its first tile: a focused tile shows its
        // tooltip, which would sit over the note's title.
        onOpenAutoFocus={(event) => {
          event.preventDefault();
          surface.current?.focus();
        }}
      >
        {body}
      </PopoverContent>
    </Popover>
  );
}

/** A family of related choices as one row of chips, so it costs one line instead of one per option. */
function ChipRow({ title, children }: { title: string; children: ReactNode }) {
  return (
    <div className="flex flex-col gap-2 px-5 pt-1 pb-3">
      <span className="text-sm font-medium text-on-surface-variant">{title}</span>
      <div className="flex flex-wrap gap-2">{children}</div>
    </div>
  );
}
