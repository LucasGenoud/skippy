"use client";

import { useLayoutEffect, useMemo, useRef, useState, type ComponentProps, type ReactNode } from "react";
import {
  Archive,
  ArchiveRestore,
  ArrowLeft,
  AudioLines,
  ChevronRight,
  Copy,
  CopyPlus,
  EllipsisVertical,
  Folder,
  FolderInput,
  History,
  Kanban,
  NotebookPen,
  RotateCcw,
  Search,
  Tag,
  Trash2,
  UserCircle,
  UserPlus,
  WandSparkles,
  X,
  LayoutTemplate,
} from "@/lib/theme/material-icons";
import { cn } from "cn";

import { Button } from "@/components/ui/button";
import { Popover, PopoverAnchor, PopoverContent, PopoverTrigger } from "@/components/ui/popover";
import { Sheet, SheetContent, SheetTitle } from "@/components/ui/sheet";
import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip";
import { IconButton } from "@/components/common/icon-button";
import { MenuLabel } from "@/components/common/menu-label";
import { Segmented } from "@/components/common/segmented";
import { menuItem } from "@/components/ui/surface-styles";
import { useT, type Messages } from "@/lib/i18n";
import { holdsData, rewriteTaskLabel, type NoteKind, type NoteRewriteTask } from "@/lib/models/note";
import { LabelIcon } from "@/lib/theme/label-style";
import { Spinner } from "@/features/notes/link-summary-indicator";
import { useMediaQuery, WIDE_QUERY } from "@/hooks/use-media-query";
import { AssigneeChoices } from "@/features/notes/assignee";
import { LabelList } from "../label-picker";
import { MoveDestinations, type NoteMoveTarget } from "./move-destinations";

// Everything you do *to* a note, as opposed to what you put *into* it
// (`note_actions_button.dart`). A note's toolbar composes (colour, labels,
// reminder, image); this manages. It is the one note menu: the card's "more"
// button, its right-click and the editor's "more" button all open it, so a
// thing is always in the same place.
//
//   [Copy] [Find] [Share] [Archive] [Delete]   one tap, same place every time
//   Labels            Work, Ideas  ›           organize: each row shows where
//   Move to…          General      ›           the note is now
//   Version history · Duplicate                the rest, no hints
//   Type    [Text | Checklist | Markdown]      the current one is on
//   Width   [Standard | 2 columns | 3]
//   Rewrite (chips, then "Custom…")
//
// In Trash: [Restore] [Copy] [Delete forever], then history.
// A popover beside the button on a wide window, a sheet from below on a phone.
// The organize rows open their picker beside the menu, which stays in view;
// a phone has no room beside the sheet, so there it takes the sheet's place.

export interface NoteActionsProps {
  kind: NoteKind;
  /** Heads the surface, so it is clear which note the actions act on. */
  title: string;
  isOwner: boolean;
  archived: boolean;
  rewriting: boolean;
  gridSpan: number;
  rewriteTasks: readonly NoteRewriteTask[];
  moveTargets: readonly NoteMoveTarget[];
  /** The note's labels by name, shown beside the Labels row. */
  labelsHint: string | null;
  /** Where the note is filed now, shown beside the Move row. */
  placeHint: string | null;
  /** The notes the Labels row opens on; null leaves the row out. */
  labelsNoteIds: readonly string[] | null;
  onManageLabels: (() => void) | null;
  /** Who has the note, shown beside the Assign row. */
  assigneeHint: string | null;
  /** The notes the Assign row opens on; null leaves the row out. */
  assignNoteIds: readonly string[] | null;
  onFind: (() => void) | null;
  onCopy: (() => void) | null;
  onShare: (() => void) | null;
  onArchive: (() => void) | null;
  onDelete: (() => void) | null;
  onRestore: (() => void) | null;
  /** A trashed note whose collection is gone picks where to come back to. */
  restoreTo: readonly RestoreDestination[] | null;
  onRestoreTo: ((collectionId: string) => void) | null;
  onDeleteForever: (() => void) | null;
  onTranscribe: (() => void) | null;
  /** The note one "Move to…" row picks a place for. */
  moveNoteId: string | null;
  /** A selection's moves are separate dialogs instead: a row per target, each running this. */
  onMove: ((target: NoteMoveTarget) => void) | null;
  onHistory: (() => void) | null;
  onDuplicate: (() => void) | null;
  onSaveAsTemplate: (() => void) | null;
  onConvert: ((kind: NoteKind) => void) | null;
  onRewrite: ((task: NoteRewriteTask) => void) | null;
  /** "Custom…": the caller asks for the instruction. */
  onCustomRewrite: (() => void) | null;
  onGridSpan: ((span: number) => void) | null;
}

interface RestoreDestination {
  readonly id: string;
  readonly name: string;
  readonly icon: string | null;
}

/** Every action off: a base callers spread their own over. */
export const NO_NOTE_ACTIONS: Omit<NoteActionsProps, "kind" | "title" | "isOwner" | "archived" | "rewriting" | "gridSpan"> = {
  rewriteTasks: [],
  moveTargets: [],
  labelsHint: null,
  placeHint: null,
  labelsNoteIds: null,
  onManageLabels: null,
  assigneeHint: null,
  assignNoteIds: null,
  onFind: null,
  onCopy: null,
  onShare: null,
  onArchive: null,
  onDelete: null,
  onRestore: null,
  restoreTo: null,
  onRestoreTo: null,
  onDeleteForever: null,
  onTranscribe: null,
  moveNoteId: null,
  onMove: null,
  onHistory: null,
  onDuplicate: null,
  onSaveAsTemplate: null,
  onConvert: null,
  onRewrite: null,
  onCustomRewrite: null,
  onGridSpan: null,
};

interface Action {
  readonly key: string;
  readonly icon: ReactNode;
  readonly label: string;
  readonly hint?: string;
  readonly tone?: "destructive";
  readonly run: () => void;
}

/** What an organize row opens. */
type Panel = "labels" | "assign" | "move";

/** A row that opens a picker, with what it is set to now. */
interface OrganizeAction extends Omit<Action, "run" | "tone"> {
  readonly opens: Panel | (() => void);
}

const KINDS: readonly { kind: NoteKind; label: (t: Messages) => string }[] = [
  { kind: "text", label: (t) => t.settingsKindText },
  { kind: "checklist", label: (t) => t.noteTypeChecklist },
  { kind: "markdown", label: (t) => t.kindMarkdown },
];

/** Glyph widths do not shrink exactly in step with the font size. */
const QUICK_LABEL_FIT_MARGIN = 0.96;

/**
 * Five quick tiles share a phone's width, so when the longest label (French
 * "Désarchiver") does not fit, every label shrinks by the same amount and the
 * row stays even. Returns the ref for the row holding `[data-quick-label]`s.
 */
function useEvenLabelFit() {
  const row = useRef<HTMLDivElement>(null);
  useLayoutEffect(() => {
    const node = row.current;
    if (!node) {
      return;
    }
    const fit = () => {
      const labels = [...node.querySelectorAll<HTMLElement>("[data-quick-label]")];
      labels.forEach((label) => label.style.removeProperty("font-size"));
      // Nothing to fit before layout (or without one, as in tests).
      if (labels.some((label) => label.clientWidth === 0)) {
        return;
      }
      // A range measures the text to the subpixel; scrollWidth rounds, which
      // leaves the widest label a pixel short and still cut. Dividing by the
      // label's own box undoes the surface's opening zoom.
      const textWidth = (label: HTMLElement) => {
        const range = document.createRange();
        range.selectNodeContents(label);
        const zoom = label.getBoundingClientRect().width / Math.max(label.offsetWidth, 1);
        return range.getBoundingClientRect().width / zoom;
      };
      const scale = Math.min(1, ...labels.map((label) => label.clientWidth / Math.max(textWidth(label), 1)));
      const first = labels[0];
      if (!first || scale >= 1) {
        return;
      }
      const size = parseFloat(getComputedStyle(first).fontSize) * scale * QUICK_LABEL_FIT_MARGIN;
      labels.forEach((label) => (label.style.fontSize = `${size}px`));
    };
    fit();
    const observer = new ResizeObserver(fit);
    observer.observe(node);
    return () => observer.disconnect();
  });
  return row;
}

const MOVE_ICONS: Record<NoteMoveTarget, ReactNode> = { stage: <Kanban />, collection: <Folder />, workspace: <FolderInput /> };
const GRID_SPANS = ["1", "2", "3"] as const;

type View = "actions" | Panel;

/** The families of choices the surface offers. */
function offerFor(props: NoteActionsProps, wide: boolean) {
  // Audio comes from a recording, so it is never a target; drawings and trackers have no text form.
  const convertible = props.onConvert !== null && !holdsData(props.kind);
  const offersRewrite = props.onRewrite !== null && !holdsData(props.kind);
  // A phone's grid is two columns wide, so a choice of card width there would mostly do nothing.
  const offersGridSpan = props.onGridSpan !== null && wide;
  return { convertible, offersRewrite, offersGridSpan };
}

function NoteActionsBody({
  props,
  wide,
  view,
  onView,
  close,
}: {
  props: NoteActionsProps;
  wide: boolean;
  view: View;
  onView(view: View): void;
  close(): void;
}) {
  const t = useT();
  const quickRow = useEvenLabelFit();
  const [flyout, setFlyout] = useState<Panel | null>(null);
  const { convertible, offersRewrite, offersGridSpan } = offerFor(props, wide);

  if (view !== "actions") {
    return <PanelBody panel={view} props={props} close={close} onBack={() => onView("actions")} />;
  }

  // The surface closes before the action runs, so a dialog it opens never overlaps it.
  const pick = (run: () => void) => () => {
    close();
    run();
  };

  const quick: Action[] = [];
  if (props.onRestore) {
    quick.push({ key: "restore", icon: <RotateCcw />, label: t.restore, hint: t.restoreHint, run: props.onRestore });
  }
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
  if (props.isOwner && props.onDeleteForever) {
    quick.push({ key: "deleteForever", icon: <X />, label: t.deleteForever, hint: t.cannotBeUndone, tone: "destructive", run: props.onDeleteForever });
  }

  // Organize: the rows that say where the note is now.
  const organize: OrganizeAction[] = [];
  if (props.labelsNoteIds) {
    organize.push({ key: "labels", icon: <Tag />, label: t.labels, hint: props.labelsHint ?? undefined, opens: "labels" });
  }
  if (props.assignNoteIds) {
    organize.push({ key: "assign", icon: <UserCircle />, label: t.assign, hint: props.assigneeHint ?? undefined, opens: "assign" });
  }
  const onMove = props.onMove;
  const [onlyTarget] = props.moveTargets;
  if (onMove) {
    for (const target of props.moveTargets) {
      organize.push({ key: `move-${target}`, icon: MOVE_ICONS[target], label: t.moveToTarget(target), opens: pick(() => onMove(target)) });
    }
  } else if (props.moveNoteId && onlyTarget) {
    const single = props.moveTargets.length === 1;
    organize.push({
      key: "move",
      icon: single ? MOVE_ICONS[onlyTarget] : <FolderInput />,
      label: single ? t.moveToTarget(onlyTarget) : t.moveToEllipsis,
      hint: props.placeHint ?? undefined,
      opens: "move",
    });
  }

  const rows: Action[] = [];
  if (props.onTranscribe && props.kind === "audio") {
    rows.push({ key: "transcribe", icon: <AudioLines />, label: t.transcribeAgain, hint: t.transcribeAgainHint, run: pick(props.onTranscribe) });
  }
  if (props.onHistory) {
    rows.push({ key: "history", icon: <History />, label: t.versionHistory, run: pick(props.onHistory) });
  }
  if (props.onDuplicate) {
    rows.push({ key: "duplicate", icon: <CopyPlus />, label: t.duplicate, run: pick(props.onDuplicate) });
  }
  if (props.onSaveAsTemplate) {
    rows.push({ key: "template", icon: <LayoutTemplate />, label: t.saveAsTemplate, run: pick(props.onSaveAsTemplate) });
  }

  const restoreTo = props.restoreTo ?? [];
  const editing = convertible || offersRewrite || offersGridSpan;

  return (
    <div className="flex flex-col pb-3">
      <p className="truncate px-5 pt-1 pb-3 text-base font-semibold">{props.title.trim() || t.noteActions}</p>
      {quick.length > 0 ? (
        <div ref={quickRow} className="flex gap-1.5 px-3 pb-2">
          {quick.map((action) => (
            <Tooltip key={action.key}>
              <TooltipTrigger asChild>
                <button
                  type="button"
                  aria-label={action.hint}
                  onClick={pick(action.run)}
                  className={cn(
                    "flex min-w-0 flex-1 flex-col items-center gap-1.5 rounded-md bg-surface-container-high px-1 py-3 outline-none transition-colors duration-150 ease-standard hover:bg-[color-mix(in_srgb,var(--surface-container-high),var(--on-surface)_6%)] active:bg-[color-mix(in_srgb,var(--surface-container-high),var(--on-surface)_10%)] focus-visible:ring-[3px] focus-visible:ring-ring/50 [&_svg]:size-[22px]",
                    action.tone === "destructive" ? "text-error" : "text-on-surface",
                  )}
                >
                  {action.icon}
                  <span data-quick-label className="w-full truncate text-center text-xs font-medium">
                    {action.label}
                  </span>
                </button>
              </TooltipTrigger>
              <TooltipContent>{action.hint}</TooltipContent>
            </Tooltip>
          ))}
        </div>
      ) : null}
      {restoreTo.length > 0 ? (
        <ChipRow title={t.restoreTo}>
          {restoreTo.map((c) => (
            <Button key={c.id} variant="outline" size="sm" onClick={pick(() => props.onRestoreTo?.(c.id))}>
              {c.icon ? <LabelIcon iconKey={c.icon} /> : <Folder />}
              {c.name}
            </Button>
          ))}
        </ChipRow>
      ) : null}
      {organize.length > 0 ? (
        <div className="flex flex-col px-1">
          {organize.map((row) => {
            const opens = row.opens;
            if (typeof opens === "function") {
              return <OrganizeRow key={row.key} row={row} onClick={opens} />;
            }
            return wide ? (
              <FlyoutRow
                key={row.key}
                row={row}
                open={flyout === opens}
                // One closing late must not take the one opened after it along.
                onOpenChange={(next) => setFlyout((current) => (next ? opens : current === opens ? null : current))}
              >
                <PanelBody panel={opens} props={props} close={close} />
              </FlyoutRow>
            ) : (
              <OrganizeRow key={row.key} row={row} onClick={() => onView(opens)} />
            );
          })}
        </div>
      ) : null}
      {organize.length > 0 && rows.length > 0 ? <div className="mx-5 my-1.5 h-px bg-hairline" /> : null}
      <Rows rows={rows} />
      {editing ? <div className="mx-5 my-3 h-px bg-hairline" /> : null}
      {convertible ? (
        <ChoiceRow title={t.noteType}>
          <Segmented
            label={t.noteType}
            value={props.kind}
            onChange={(kind) => {
              if (kind !== props.kind) {
                pick(() => props.onConvert?.(kind))();
              }
            }}
            options={KINDS.map((k) => ({ value: k.kind, label: k.label(t) }))}
          />
        </ChoiceRow>
      ) : null}
      {offersGridSpan ? (
        <ChoiceRow title={t.cardWidth}>
          <Segmented
            label={t.cardWidth}
            value={String(props.gridSpan) as (typeof GRID_SPANS)[number]}
            onChange={(span) => pick(() => props.onGridSpan?.(Number(span)))()}
            options={GRID_SPANS.map((span) => ({ value: span, label: span === "1" ? t.llmSummaryStandard : t.columnsCount(Number(span)) }))}
          />
        </ChoiceRow>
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
    </div>
  );
}

/** The picker an organize row opens; [onBack] where it took the menu's place. */
function PanelBody({ panel, props, close, onBack }: { panel: Panel; props: NoteActionsProps; close(): void; onBack?(): void }) {
  const t = useT();
  if (panel === "labels") {
    const manage = props.onManageLabels;
    return (
      <LabelList
        noteIds={[...(props.labelsNoteIds ?? [])]}
        focus={onBack ? "onMount" : "byOpener"}
        onBack={onBack}
        onManage={
          manage
            ? () => {
                close();
                manage();
              }
            : null
        }
      />
    );
  }

  const [onlyTarget] = props.moveTargets;
  const moveTitle = props.moveTargets.length === 1 && onlyTarget ? t.moveToTarget(onlyTarget) : t.moveTo;
  return (
    <div className="flex min-h-0 flex-col">
      <div className="flex items-center gap-1 px-3 pt-3 pb-2">
        {onBack ? <IconButton label={t.back} size="sm" icon={<ArrowLeft />} onClick={onBack} className="-ml-1.5" /> : null}
        <p className="truncate text-base font-semibold text-on-surface">{panel === "assign" ? t.assignTo : moveTitle}</p>
      </div>
      {panel === "assign" ? (
        <div className="min-h-0 overflow-y-auto px-1">
          <AssigneeChoices noteIds={props.assignNoteIds ?? []} onDone={close} />
        </div>
      ) : props.moveNoteId ? (
        <MoveDestinations noteId={props.moveNoteId} targets={props.moveTargets} onDone={close} />
      ) : null}
    </div>
  );
}

const FLYOUT_WIDTH = 288;
/** Clears the row's inset inside the menu, then leaves 4px between the two surfaces. */
const FLYOUT_OFFSET = 8;
const FLYOUT_ROOM = FLYOUT_WIDTH + FLYOUT_OFFSET + 8;

/**
 * An organize row whose picker opens beside the menu, on whichever side has
 * room. With none on either, it hangs under the row, so the row still shows.
 */
function FlyoutRow({ row, open, onOpenChange, children }: { row: OrganizeAction; open: boolean; onOpenChange(open: boolean): void; children: ReactNode }) {
  const [side, setSide] = useState<"right" | "bottom">("right");
  const trigger = useRef<HTMLButtonElement>(null);
  return (
    <Popover
      open={open}
      onOpenChange={(next) => {
        const box = trigger.current?.getBoundingClientRect();
        if (next && box) {
          setSide(window.innerWidth - box.right >= FLYOUT_ROOM || box.left >= FLYOUT_ROOM ? "right" : "bottom");
        }
        onOpenChange(next);
      }}
    >
      <PopoverTrigger asChild>
        <OrganizeRow ref={trigger} row={row} className="data-[state=open]:bg-hover" />
      </PopoverTrigger>
      <PopoverContent
        side={side}
        align="start"
        sideOffset={side === "right" ? FLYOUT_OFFSET : 4}
        collisionPadding={8}
        aria-label={row.label}
        tabIndex={-1}
        className="flex max-h-[min(70dvh,var(--radix-popover-content-available-height))] flex-col overflow-hidden p-0 outline-none"
        style={{ width: FLYOUT_WIDTH }}
        // The label search where there is one, else the surface: a focused row would look picked.
        onOpenAutoFocus={(event) => {
          event.preventDefault();
          const surface = event.currentTarget as HTMLElement;
          (surface.querySelector<HTMLElement>("[cmdk-input]") ?? surface).focus();
        }}
      >
        {children}
      </PopoverContent>
    </Popover>
  );
}

function OrganizeRow({ row, className, ...button }: { row: OrganizeAction } & ComponentProps<"button">) {
  return (
    <button type="button" {...button} className={cn(menuItem, "w-full text-left hover:bg-hover focus-visible:bg-hover", className)}>
      {row.icon}
      <MenuLabel label={row.label} hint={row.hint} />
      <ChevronRight className="-mr-1 size-4!" />
    </button>
  );
}

/** List rows: an icon and the label. */
function Rows({ rows }: { rows: readonly Action[] }) {
  if (rows.length === 0) {
    return null;
  }
  return (
    <div className="flex flex-col px-1">
      {rows.map((row) => (
        <button key={row.key} type="button" onClick={row.run} className={cn(menuItem, "w-full text-left hover:bg-hover focus-visible:bg-hover")}>
          {row.icon}
          <MenuLabel label={row.label} hint={row.hint} />
        </button>
      ))}
    </div>
  );
}

/** A choice among siblings: its name on the left, the options on the right. */
function ChoiceRow({ title, children }: { title: string; children: ReactNode }) {
  return (
    <div className="flex items-center justify-between gap-3 px-5 pb-2.5">
      <span className="text-sm font-medium text-on-surface-variant">{title}</span>
      {children}
    </div>
  );
}

/** A family of related actions as one row of chips, so it costs one line instead of one per option. */
function ChipRow({ title, children }: { title: string; children: ReactNode }) {
  return (
    <div className="flex flex-col gap-2 px-5 pt-1 pb-3">
      <span className="text-sm font-medium text-on-surface-variant">{title}</span>
      <div className="flex flex-wrap gap-2">{children}</div>
    </div>
  );
}

/** An empty surface disables its trigger. */
function isEmpty(props: NoteActionsProps, wide: boolean): boolean {
  const offer = offerFor(props, wide);
  const anyAction = [
    props.onCopy,
    props.onFind,
    props.onShare,
    props.onArchive,
    props.onDelete,
    props.onRestore,
    props.onDeleteForever,
    props.onTranscribe,
    props.onHistory,
    props.onDuplicate,
    props.labelsNoteIds,
    props.assignNoteIds,
  ].some((a) => a !== null);
  return !anyAction && props.moveTargets.length === 0 && !offer.convertible && !offer.offersRewrite && !offer.offersGridSpan;
}

/** Where the surface opens from: its own "more" button, or the pointer of a right-click. */
type Opener = { kind: "button"; trigger: "editor" | "card" } | { kind: "point"; x: number; y: number };

function NoteActionsSurface({
  props,
  opener,
  open,
  onOpenChange,
}: {
  props: NoteActionsProps;
  opener: Opener;
  open: boolean;
  onOpenChange(open: boolean): void;
}) {
  const t = useT();
  const wide = useMediaQuery(WIDE_QUERY);
  const [view, setView] = useState<View>("actions");
  const surface = useRef<HTMLDivElement>(null);
  const empty = isEmpty(props, wide);
  const change = (next: boolean): void => {
    if (next) {
      setView("actions");
    }
    onOpenChange(next);
  };
  const point = opener.kind === "point" ? opener : null;
  const virtual = useMemo(
    () => (point ? { current: { getBoundingClientRect: () => DOMRect.fromRect({ x: point.x, y: point.y, width: 0, height: 0 }) } } : null),
    [point?.x, point?.y], // eslint-disable-line react-hooks/exhaustive-deps
  );
  const body = <NoteActionsBody props={props} wide={wide} view={view} onView={setView} close={() => change(false)} />;

  const trigger =
    opener.kind === "button" ? (
      opener.trigger === "card" ? (
        <IconButton
          label={t.moreNoteOptions}
          size="sm"
          disabled={empty}
          icon={<EllipsisVertical />}
          onClick={(event) => {
            event.stopPropagation();
            if (!wide) {
              change(true);
            }
          }}
          onPointerDown={(event) => event.stopPropagation()}
        />
      ) : (
        <IconButton
          label={t.noteActions}
          disabled={empty}
          icon={props.rewriting ? <Spinner className="size-5" /> : <EllipsisVertical />}
          onClick={wide ? undefined : () => change(true)}
        />
      )
    ) : null;

  if (!wide) {
    return (
      <>
        {trigger}
        <Sheet open={open} onOpenChange={change}>
          <SheetContent side="bottom" className="max-h-[70dvh] overflow-y-auto pt-4" onClick={(event) => event.stopPropagation()}>
            <SheetTitle className="sr-only">{t.noteActions}</SheetTitle>
            {body}
          </SheetContent>
        </Sheet>
      </>
    );
  }
  return (
    <Popover open={open} onOpenChange={change}>
      {trigger ? <PopoverTrigger asChild>{trigger}</PopoverTrigger> : virtual ? <PopoverAnchor virtualRef={virtual} /> : null}
      <PopoverContent
        ref={surface}
        tabIndex={-1}
        align={point ? "start" : "end"}
        className="max-h-[70dvh] w-[min(440px,calc(100vw-2rem))] overflow-y-auto p-0 pt-3 outline-none"
        onClick={(event) => event.stopPropagation()}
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

/** The note menu behind a "more" button: the editor's, or a card's smaller one. */
export function NoteActionsButton({
  trigger = "editor",
  onOpenChange,
  ...props
}: NoteActionsProps & { trigger?: "editor" | "card"; onOpenChange?(open: boolean): void }) {
  const [open, setOpen] = useState(false);
  return (
    <NoteActionsSurface
      props={props}
      opener={{ kind: "button", trigger }}
      open={open}
      onOpenChange={(next) => {
        setOpen(next);
        onOpenChange?.(next);
      }}
    />
  );
}

/** The same menu, opened where a right-click landed; null [at] keeps it closed. */
export function NoteActionsAtPoint({ at, onClose, ...props }: NoteActionsProps & { at: { x: number; y: number } | null; onClose(): void }) {
  // Closing keeps the last point, so the menu fades out where it stood.
  const [last, setLast] = useState(at);
  if (at && at !== last) {
    setLast(at);
  }
  const point = at ?? last;
  return (
    <NoteActionsSurface
      props={props}
      opener={{ kind: "point", x: point?.x ?? 0, y: point?.y ?? 0 }}
      open={at !== null}
      onOpenChange={(next) => {
        if (!next) {
          onClose();
        }
      }}
    />
  );
}
