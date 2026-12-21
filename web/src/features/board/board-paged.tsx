"use client";

import { useEffect, useId, useRef, useState, type KeyboardEvent, type ReactNode } from "react";
import { useDroppable } from "@dnd-kit/core";
import { Plus } from "@/lib/theme/material-icons";
import { motion, useReducedMotion } from "motion/react";
import { cn } from "cn";
import { RollingCount } from "@/components/common/rolling-count";
import { useT } from "@/lib/i18n";
import { useNotesController } from "@/lib/store";
import type { BoardExit } from "@/lib/store";
import { normalizeHex } from "@/lib/theme/palette";
import { columnTitle } from "@/lib/state/board-layout";
import { canDropOnStage, pageAt, type BoardExitKind, type ColumnIds } from "./board-drag";
import { ExitTarget } from "./board-exits";
import { slideIn } from "./board-entrance";
import { chipId } from "./board-ids";

/** Phone pages leave the neighbours peeking in at either edge. */
const PAGE_FRACTION = 0.86;

export function PagedBoard({
  columns,
  exits,
  pagerRef,
  draggedIds,
  renderColumn,
  onEditStages,
}: {
  columns: readonly ColumnIds[];
  exits: readonly BoardExit[];
  pagerRef: React.RefObject<HTMLDivElement | null>;
  draggedIds: readonly string[] | null;
  renderColumn: (column: ColumnIds) => ReactNode;
  onEditStages: () => void;
}) {
  const reduced = useReducedMotion();
  const id = useId();
  const [rawPage, setPage] = useState(0);
  // A stage deleted while the board is open can leave the page past the end.
  const page = Math.max(0, Math.min(rawPage, columns.length - 1));
  const ordered: BoardExitKind[] = (["archive", "trash"] as const).filter((e) => exits.includes(e));
  // Pages there as the board opens cascade in from the right; later ones appear in place.
  const [opening] = useState<ReadonlySet<string>>(() => new Set(columns.map((c) => c.key)));

  const pageWidth = (): number => (pagerRef.current?.clientWidth ?? 0) * PAGE_FRACTION;
  const showPage = (index: number): void => {
    pagerRef.current?.scrollTo({ left: index * pageWidth(), behavior: reduced ? "auto" : "smooth" });
  };

  return (
    <div className="flex h-full min-h-0 flex-col">
      <StageStrip id={id} columns={columns} current={page} onSelect={showPage} draggedIds={draggedIds} exits={ordered} onEditStages={onEditStages} />
      <div
        ref={pagerRef}
        onScroll={(event) => setPage(pageAt(event.currentTarget.scrollLeft, pageWidth(), columns.length))}
        className="flex min-h-0 flex-1 snap-x snap-mandatory overflow-x-auto overflow-y-hidden overscroll-x-contain [scrollbar-width:none]"
        style={{ paddingInline: `${((1 - PAGE_FRACTION) / 2) * 100}%` }}
      >
        {columns.map((column, index) => (
          // The pager's padding already leaves the neighbours their edges, so a
          // page is the whole padded box: PAGE_FRACTION of the screen.
          <motion.div
            key={column.key}
            {...(opening.has(column.key) ? slideIn(index, reduced) : {})}
            id={`${id}-panel-${index}`}
            role="tabpanel"
            aria-labelledby={`${id}-tab-${index}`}
            inert={index !== page}
            className="h-full w-full shrink-0 snap-center px-1 pb-3"
          >
            {renderColumn(column)}
          </motion.div>
        ))}
      </div>
    </div>
  );
}

/**
 * The phone board's column switcher: names and counts, the open one filled.
 * Doubles as the phone's drop target: a card is carried up to a chip rather
 * than across pages, so nothing turns under the finger.
 */
function StageStrip({
  id,
  columns,
  current,
  onSelect,
  draggedIds,
  exits,
  onEditStages,
}: {
  id: string;
  columns: readonly ColumnIds[];
  current: number;
  onSelect: (index: number) => void;
  draggedIds: readonly string[] | null;
  exits: readonly BoardExitKind[];
  onEditStages: () => void;
}) {
  const t = useT();
  const reduced = useReducedMotion();
  const chips = useRef<Map<number, HTMLElement>>(new Map());

  // Keep the open column's chip on screen: off the edge it is unreachable as
  // a drop target, because the strip cannot scroll while a card is held.
  useEffect(() => {
    chips.current.get(current)?.scrollIntoView?.({ inline: "center", block: "nearest", behavior: reduced ? "auto" : "smooth" });
  }, [current, reduced]);

  const moveFocus = (event: KeyboardEvent<HTMLButtonElement>, index: number): void => {
    const last = columns.length - 1;
    let target: number;
    switch (event.key) {
      case "ArrowLeft":
        target = index === 0 ? last : index - 1;
        break;
      case "ArrowRight":
        target = index === last ? 0 : index + 1;
        break;
      case "Home":
        target = 0;
        break;
      case "End":
        target = last;
        break;
      default:
        return;
    }
    event.preventDefault();
    chips.current.get(target)?.focus({ preventScroll: true });
    onSelect(target);
  };

  return (
    <div className="flex h-11 shrink-0 items-center gap-2 overflow-x-auto px-3 [scrollbar-width:none]">
      <div className="flex shrink-0 items-center gap-2" role="tablist" aria-label={t.layoutBoard}>
        {columns.map((column, index) => (
          <StageChip
            key={column.key}
            id={`${id}-tab-${index}`}
            panelId={`${id}-panel-${index}`}
            column={column}
            selected={index === current}
            draggedIds={draggedIds}
            onSelect={() => onSelect(index)}
            onKeyDown={(event) => moveFocus(event, index)}
            chipRef={(node) => {
              if (node) {
                chips.current.set(index, node);
              } else {
                chips.current.delete(index);
              }
            }}
          />
        ))}
      </div>
      {exits.map((exit) => (
        <ExitTarget key={exit} exit={exit} draggedIds={draggedIds} variant="compact" />
      ))}
      <button
        type="button"
        onClick={onEditStages}
        className="flex h-8 shrink-0 items-center gap-1.5 rounded-md border border-hairline px-3 text-sm font-medium text-on-surface-variant transition-colors duration-150 ease-standard outline-none hover:bg-hover active:bg-pressed focus-visible:ring-[3px] focus-visible:ring-ring/50"
      >
        <Plus className="size-4" />
        {t.addColumn}
      </button>
    </div>
  );
}

function StageChip({
  id,
  panelId,
  column,
  selected,
  draggedIds,
  onSelect,
  onKeyDown,
  chipRef,
}: {
  id: string;
  panelId: string;
  column: ColumnIds;
  selected: boolean;
  draggedIds: readonly string[] | null;
  onSelect: () => void;
  onKeyDown: (event: KeyboardEvent<HTMLButtonElement>) => void;
  chipRef: (node: HTMLElement | null) => void;
}) {
  const notes = useNotesController();
  const { setNodeRef, isOver } = useDroppable({ id: chipId(column.key), data: { type: "chip" } });
  const stageId = column.stage?.id ?? null;
  // A chip does not light up for the column the card is already in.
  const hovered =
    isOver &&
    draggedIds !== null &&
    canDropOnStage(
      draggedIds.map((id) => notes.noteById(id)),
      stageId,
    );
  const hex = normalizeHex(column.stage?.color);

  return (
    <button
      ref={(node) => {
        setNodeRef(node);
        chipRef(node);
      }}
      type="button"
      role="tab"
      id={id}
      aria-controls={panelId}
      aria-selected={selected}
      tabIndex={selected ? 0 : -1}
      onClick={onSelect}
      onKeyDown={onKeyDown}
      className={cn(
        "flex h-8 shrink-0 items-center gap-2 rounded-md border px-3 text-sm font-medium transition-[background-color,border-color,color] duration-150 ease-standard outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50",
        hovered
          ? "border-primary bg-primary-container text-on-primary-container ring-1 ring-primary"
          : selected
            ? "border-transparent bg-secondary-container text-on-secondary-container"
            : "border-hairline text-on-surface-variant hover:bg-hover active:bg-pressed",
      )}
    >
      <span aria-hidden className="size-2 rounded-xs" style={{ background: hex ?? "var(--on-surface-variant)" }} />
      <span className="max-w-40 truncate">{columnTitle(column)}</span>
      <RollingCount count={column.totalCount} className="text-2xs text-on-surface-variant" />
    </button>
  );
}
