"use client";

import type { HTMLAttributes, Ref } from "react";
import { useDroppable } from "@dnd-kit/core";
import { SortableContext, verticalListSortingStrategy } from "@dnd-kit/sortable";
import { ChevronsLeft, ChevronsRight, Download, EllipsisVertical, Inbox, ListChecks, Pencil, Plus, Trash2, type LucideIcon } from "@/lib/theme/material-icons";
import { AnimatePresence, LayoutGroup, motion, useReducedMotion } from "motion/react";
import { cn } from "cn";

import { IconButton } from "@/components/common/icon-button";
import { MenuLabel } from "@/components/common/menu-label";
import { Reveal } from "@/components/common/reveal";
import { RollingText } from "@/components/common/roll-switcher";
import { RollingCount } from "@/components/common/rolling-count";
import { Button } from "@/components/ui/button";
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";
import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip";
import { useT } from "@/lib/i18n";
import { columnTitle } from "@/lib/state/board-layout";
import { openNote } from "@/features/editor/lib/morph";
import { useComposeLabelIds, useNotesController } from "@/lib/store";
import { TRANSITION, transitionFor } from "@/lib/theme/motion";
import { normalizeHex } from "@/lib/theme/palette";

import { BoardCard } from "./board-card";
import { UNASSIGNED_KEY, type ColumnIds, type ColumnSelection } from "./board-drag";

// One column of the board: one trough for the whole column, header included.
// The stage's colour washes its top and marks its title, the cards below. The
// same component serves both layouts, side by side on a wide screen and one
// per page on a phone; only the container differs.
//
//   +----------------------------------+  .:::  stage wash (its colour, fading)
//   |  # Title ..... [ 3 | Select 3 ] [...]     header (wide only)
//   |  [ + Add note ]                  |
//   |  card                            |
//   |  card                            |
//   +----------------------------------+

export const COLUMN_WIDTH = 300;
const COLLAPSED_WIDTH = 52;

const columnDroppableId = (key: string): string => `column:${key}`;

/** Compose a note filed in [stageId] from birth, as composing into a label view does. */
function useAddNoteToStage(): (stageId: string | null, source: HTMLElement) => void {
  const notes = useNotesController();
  const labelIds = useComposeLabelIds();
  return (stageId, source) => {
    const draft = notes.createDraft({ stageId, labelIds });
    notes.beginEditing(draft.id, "new");
    openNote(draft.id, source);
  };
}

export interface ColumnDragHandle {
  readonly ref: Ref<HTMLElement>;
  readonly props: HTMLAttributes<HTMLElement>;
}

interface BoardColumnProps {
  readonly column: ColumnIds;
  readonly layout: "wide" | "paged";
  readonly dragEnabled: boolean;
  readonly dragging: boolean;
  readonly dimmedIds: ReadonlySet<string>;
  /** A card from another column hovers this one. */
  readonly highlighted: boolean;
  readonly collapsed: boolean;
  readonly onToggleCollapsed?: () => void;
  readonly selectionMode: boolean;
  readonly selection: ColumnSelection;
  /** Null when the column holds nothing to select. */
  readonly onToggleSelection: (() => void) | null;
  /** The "show the rest" tail of a capped Unassigned column. */
  readonly onShowAll?: () => void;
  readonly onEditStage: (stageId: string) => void;
  readonly onDeleteStage: (stageId: string) => void;
  /** Picks the column up to reorder it (wide, stage columns only). */
  readonly handle?: ColumnDragHandle;
}

export function BoardColumnView(props: BoardColumnProps) {
  const { column, layout, collapsed, highlighted } = props;
  const reduced = useReducedMotion();
  const { setNodeRef } = useDroppable({ id: columnDroppableId(column.key), data: { type: "column", key: column.key } });
  const fade = transitionFor(TRANSITION.base, reduced);
  const width = layout === "paged" ? undefined : collapsed ? COLLAPSED_WIDTH : COLUMN_WIDTH;

  return (
    <motion.section
      ref={setNodeRef}
      aria-label={columnTitle(column)}
      initial={false}
      animate={width === undefined ? undefined : { width }}
      transition={fade}
      className={cn("relative h-full shrink-0 overflow-hidden rounded-md", layout === "paged" && "w-full")}
      style={width === undefined ? undefined : { width }}
    >
      {/* The drop tint sits behind the trough, the ring above it. */}
      <div
        aria-hidden
        className={cn(
          "pointer-events-none absolute inset-0 rounded-md bg-primary/8 transition-opacity duration-150 ease-standard",
          highlighted ? "opacity-100" : "opacity-0",
        )}
      />
      <AnimatePresence initial={false}>
        {collapsed ? (
          <motion.div
            key="collapsed"
            className="absolute inset-y-0 left-0"
            style={{ width: COLLAPSED_WIDTH }}
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            transition={fade}
          >
            <CollapsedRail column={column} onExpand={props.onToggleCollapsed} />
          </motion.div>
        ) : (
          <motion.div
            key="expanded"
            className={cn("flex h-full flex-col", layout === "wide" && "absolute inset-y-0 left-0")}
            // A fixed width while the column grows, so its contents do not reflow.
            style={layout === "wide" ? { width: COLUMN_WIDTH } : undefined}
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            transition={fade}
          >
            <Trough {...props} />
          </motion.div>
        )}
      </AnimatePresence>
      <div
        aria-hidden
        className={cn(
          "pointer-events-none absolute inset-0 rounded-md ring-2 ring-primary ring-inset transition-opacity duration-150 ease-standard",
          highlighted ? "opacity-100" : "opacity-0",
        )}
      />
    </motion.section>
  );
}

/**
 * The stage's colour as a wash that fades down from the top of the trough,
 * so a column reads as coloured from across the board without a hard band
 * across its edge. Uncoloured stages, and Unassigned, draw none.
 */
function StageWash({ column }: { column: ColumnIds }) {
  const hex = normalizeHex(column.stage?.color);
  if (hex === null) {
    return null;
  }
  return (
    <div
      aria-hidden
      className="pointer-events-none absolute inset-x-0 top-0 -z-10 h-24"
      style={{ background: `linear-gradient(to bottom, color-mix(in srgb, ${hex} 22%, transparent), transparent)` }}
    />
  );
}

/** The stage's colour beside its title, the same square the phone's column chips carry. */
function StageMark({ column }: { column: ColumnIds }) {
  const hex = normalizeHex(column.stage?.color);
  return <span aria-hidden className="size-2.5 shrink-0 rounded-xs" style={{ background: hex ?? "var(--outline)" }} />;
}

function Trough(props: BoardColumnProps) {
  const { column, dragEnabled, dragging, dimmedIds, layout } = props;
  const t = useT();
  const addNote = useAddNoteToStage();
  const hidden = column.totalCount - column.ids.length;
  const stageId = column.key === UNASSIGNED_KEY ? null : column.key;

  return (
    <div className="relative isolate flex min-h-0 flex-1 flex-col overflow-hidden rounded-md border border-trough-border bg-trough">
      <StageWash column={column} />
      {layout === "wide" ? (
        <ColumnHeader {...props} />
      ) : (
        // The phone's strip names the column, so only the selection toggle needs a row.
        <Reveal>
          {props.selectionMode && props.onToggleSelection ? (
            <div className="flex justify-end px-2 pt-1">
              <SelectColumnButton column={column} selection={props.selection} onToggle={props.onToggleSelection} />
            </div>
          ) : null}
        </Reveal>
      )}
      <div className="px-2 pt-2">
        {/* Quiet grey, not the accent: every column has one. */}
        <button
          type="button"
          onClick={(event) => addNote(stageId, event.currentTarget)}
          className="flex h-8 w-full items-center justify-center gap-1.5 rounded-md bg-on-surface/7 text-sm font-medium text-on-surface-variant transition-colors duration-150 ease-standard outline-none hover:bg-on-surface/10 hover:text-on-surface active:bg-on-surface/12 focus-visible:ring-[3px] focus-visible:ring-ring/50"
        >
          <Plus className="size-4" />
          {t.addNote}
        </button>
      </div>
      {/* Contained vertically only, so a sideways swipe over a column still moves the board. */}
      <motion.div layoutScroll className="relative min-h-0 flex-1 overflow-y-auto overscroll-y-contain px-2 pt-2 pb-24">
        {/* Before the cards, so they fade out over it. */}
        <EmptyColumn column={column} />
        <SortableContext id={column.key} items={column.ids as string[]} strategy={verticalListSortingStrategy}>
          <LayoutGroup id={column.key}>
            <div className="flex flex-col gap-2">
              <AnimatePresence initial={false} custom={dragging}>
                {column.ids.map((id) => (
                  <BoardCard key={id} noteId={id} dragEnabled={dragEnabled} dragging={dragging} dimmed={dimmedIds.has(id)} />
                ))}
              </AnimatePresence>
            </div>
          </LayoutGroup>
        </SortableContext>
        {hidden > 0 ? (
          // Says how much is held back, so nothing is silently missing.
          <Button variant="outline" size="sm" className="mt-2 w-full text-on-surface-variant" onClick={props.onShowAll}>
            {t.showMore(hidden)}
          </Button>
        ) : null}
      </motion.div>
    </div>
  );
}

/**
 * What an empty column says (`_EmptyColumn`): an inbox over a line, so the
 * column reads as a drop target at board zoom. Fades in and out as the last
 * card leaves or the first arrives, out of the flow: the leaving cards still
 * hold their room, so a hint below them would jump up once they are gone.
 */
function EmptyColumn({ column }: { column: ColumnIds }) {
  const t = useT();
  const reduced = useReducedMotion();
  const unassigned = column.stage === null;
  // Unassigned holds what was never placed; a stage column takes drops (an arrow into the tray).
  const Icon: LucideIcon = unassigned ? Inbox : Download;
  return (
    <AnimatePresence initial={false}>
      {column.ids.length === 0 ? (
        <motion.div
          key="empty"
          data-empty-column=""
          className="pointer-events-none absolute inset-x-2 top-2 flex flex-col items-center gap-2 p-6 text-center"
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          exit={{ opacity: 0, transition: transitionFor(TRANSITION.fast, reduced) }}
          transition={transitionFor(TRANSITION.base, reduced)}
        >
          <Icon aria-hidden className="size-7 text-on-surface-variant" strokeWidth={1.75} />
          <p className="text-xs text-on-surface-variant">{unassigned ? t.unplacedNotesHere : t.dropNotesHere}</p>
        </motion.div>
      ) : null}
    </AnimatePresence>
  );
}

/**
 * Selects every card in a column, and says so (`_SelectColumnButton`):
 * "Select 4" names the action and what it adds. Once the whole column is
 * picked it turns accent and offers to clear it; the words roll and the
 * width eases between the two.
 */
function SelectColumnButton({ column, selection, onToggle }: { column: ColumnIds; selection: ColumnSelection; onToggle: () => void }) {
  const t = useT();
  const reduced = useReducedMotion();
  const all = selection === "all";
  const title = columnTitle(column);
  const count = column.ids.length;
  return (
    <Tooltip>
      <TooltipTrigger asChild>
        <motion.button
          type="button"
          layout="size"
          transition={transitionFor(TRANSITION.fast, reduced)}
          onClick={onToggle}
          aria-pressed={all}
          aria-label={all ? t.deselectAllIn(title) : t.selectAllIn(title)}
          className={cn(
            "inline-flex h-7.5 shrink-0 items-center rounded-md border px-2 text-xs font-semibold whitespace-nowrap outline-none transition-colors duration-150 ease-standard focus-visible:ring-[3px] focus-visible:ring-ring/50",
            all
              ? "border-primary-container bg-primary-container text-on-primary-container"
              : "border-outline-variant bg-surface text-on-surface hover:bg-hover",
          )}
        >
          <RollingText label={all ? t.allCountClear(count) : t.selectCount(count)} />
        </motion.button>
      </TooltipTrigger>
      <TooltipContent>{all ? t.deselectAllIn(title) : t.selectAllIn(title)}</TooltipContent>
    </Tooltip>
  );
}

function ColumnHeader(props: BoardColumnProps) {
  const { column, selection, onToggleSelection, handle, selectionMode } = props;
  const t = useT();
  const reduced = useReducedMotion();
  const title = columnTitle(column);
  const stage = column.stage;
  const hasMenu = stage !== null || onToggleSelection !== null;
  const all = selection === "all";
  // "Select 4" already says how many, so it takes the count's place while picking.
  const offersSelect = selectionMode && onToggleSelection !== null;
  const swap = transitionFor(TRANSITION.fast, reduced);

  return (
    // A fully picked column wears the accent, so it reads as selected at a glance across the board.
    <div
      className={cn(
        "flex h-11 shrink-0 items-center gap-1 pt-1 pr-1 transition-colors duration-150 ease-standard",
        props.onToggleCollapsed ? "pl-1" : "pl-3",
        all ? "bg-primary-container/18" : "bg-transparent",
      )}
    >
      {props.onToggleCollapsed ? <IconButton label={t.collapseThing(title)} size="sm" icon={<ChevronsLeft />} onClick={props.onToggleCollapsed} /> : null}
      <StageMark column={column} />
      <h2
        ref={handle?.ref as Ref<HTMLHeadingElement> | undefined}
        {...handle?.props}
        className={cn(
          "min-w-0 flex-1 truncate rounded-xs pl-1 text-sm font-semibold text-on-surface outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50",
          handle && "cursor-grab touch-none active:cursor-grabbing",
        )}
      >
        {title}
      </h2>
      <AnimatePresence initial={false} mode="popLayout">
        {offersSelect && onToggleSelection ? (
          <motion.span
            key="select"
            className="ml-1 inline-flex"
            initial={{ opacity: 0, scale: 0.9 }}
            animate={{ opacity: 1, scale: 1 }}
            exit={{ opacity: 0, scale: 0.9 }}
            transition={swap}
          >
            <SelectColumnButton column={column} selection={selection} onToggle={onToggleSelection} />
          </motion.span>
        ) : (
          <motion.span
            key="count"
            className="mr-1 ml-1 inline-flex min-w-10 justify-center rounded-md border border-trough-border bg-surface px-1.5 py-0.5 text-2xs text-on-surface-variant"
            initial={{ opacity: 0, scale: 0.9 }}
            animate={{ opacity: 1, scale: 1 }}
            exit={{ opacity: 0, scale: 0.9 }}
            transition={swap}
          >
            <RollingCount count={column.totalCount} />
          </motion.span>
        )}
      </AnimatePresence>
      {hasMenu ? (
        <DropdownMenu>
          <DropdownMenuTrigger asChild>
            <IconButton label={t.thingOptions(title)} size="sm" icon={<EllipsisVertical />} />
          </DropdownMenuTrigger>
          <DropdownMenuContent align="end" className="min-w-56">
            {onToggleSelection && !all ? (
              <DropdownMenuItem onSelect={onToggleSelection}>
                <ListChecks />
                <MenuLabel label={t.selectAllCards} />
              </DropdownMenuItem>
            ) : null}
            {stage ? (
              <>
                <DropdownMenuItem onSelect={() => props.onEditStage(stage.id)}>
                  <Pencil />
                  <MenuLabel label={t.renameColumn} />
                </DropdownMenuItem>
                <DropdownMenuItem variant="destructive" onSelect={() => props.onDeleteStage(stage.id)}>
                  <Trash2 />
                  <MenuLabel label={t.deleteColumn} hint={t.deleteColumnHint} tone="destructive" />
                </DropdownMenuItem>
              </>
            ) : null}
          </DropdownMenuContent>
        </DropdownMenu>
      ) : (
        <span className="w-2" />
      )}
    </div>
  );
}

function CollapsedRail({ column, onExpand }: { column: ColumnIds; onExpand?: () => void }) {
  const t = useT();
  const title = columnTitle(column);
  return (
    <Tooltip>
      <TooltipTrigger asChild>
        <button
          type="button"
          onClick={onExpand}
          aria-label={t.expandThing(title)}
          className="relative isolate flex h-full w-full flex-col overflow-hidden rounded-md border border-trough-border bg-trough text-on-surface-variant outline-none transition-colors duration-150 ease-standard hover:text-on-surface focus-visible:ring-[3px] focus-visible:ring-ring/50"
        >
          <StageWash column={column} />
          <span className="flex flex-1 flex-col items-center justify-center gap-2 py-4">
            <ChevronsRight className="size-5" />
            <StageMark column={column} />
            <span className="rotate-180 text-sm font-medium whitespace-nowrap [writing-mode:vertical-rl]">
              {title} ({column.totalCount})
            </span>
            <span className="rotate-180 text-2xs [writing-mode:vertical-rl]">{t.expand}</span>
          </span>
        </button>
      </TooltipTrigger>
      <TooltipContent side="right">{t.expandThing(title)}</TooltipContent>
    </Tooltip>
  );
}
