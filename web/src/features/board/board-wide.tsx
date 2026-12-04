"use client";

import { useRef, useState, type CSSProperties, type ReactNode } from "react";
import { SortableContext, horizontalListSortingStrategy, useSortable } from "@dnd-kit/sortable";
import { CSS } from "@dnd-kit/utilities";
import { Plus } from "@/lib/theme/material-icons";
import { AnimatePresence, motion, useReducedMotion } from "motion/react";
import { cn } from "cn";
import { useT } from "@/lib/i18n";
import type { BoardExit } from "@/lib/store";
import { DURATION, EASE, TRANSITION, cssEase, transitionFor } from "@/lib/theme/motion";
import { COLUMN_WIDTH, type ColumnDragHandle } from "./board-column";
import { type BoardExitKind, type ColumnIds } from "./board-drag";
import { ExitTarget } from "./board-exits";
import { stageSortId } from "./board-ids";

const EXITS_WIDTH = 180;

type ColumnExtra = { collapsed: boolean; onToggleCollapsed: () => void; handle?: ColumnDragHandle };

export function WideBoard({
  columns,
  exits,
  draggedIds,
  renderColumn,
  onEditStages,
}: {
  columns: readonly ColumnIds[];
  exits: readonly BoardExit[];
  draggedIds: readonly string[] | null;
  renderColumn: (column: ColumnIds, extra: ColumnExtra) => ReactNode;
  onEditStages: () => void;
}) {
  const t = useT();
  const [collapsed, setCollapsed] = useState<ReadonlySet<string>>(() => new Set());
  const toggle = (key: string): void =>
    setCollapsed((prev) => {
      const next = new Set(prev);
      if (!next.delete(key)) {
        next.add(key);
      }
      return next;
    });
  const stageIds = columns.filter((c) => c.stage !== null).map((c) => stageSortId(c.stage!.id));
  const ordered: BoardExitKind[] = (["archive", "trash"] as const).filter((e) => exits.includes(e));

  return (
    <motion.div layoutScroll className="flex h-full min-h-0 gap-3 overflow-x-auto overflow-y-hidden px-4 py-3">
      <SortableContext items={stageIds} strategy={horizontalListSortingStrategy}>
        {/* A column added or deleted opens or closes its slot; the rest slide over. */}
        <AnimatePresence initial={false}>
          {columns.map((column) => {
            const extra = { collapsed: collapsed.has(column.key), onToggleCollapsed: () => toggle(column.key) };
            return (
              <PresenceColumn key={column.key}>
                {column.stage === null ? (
                  <div className="h-full shrink-0">{renderColumn(column, extra)}</div>
                ) : (
                  <SortableStageColumn stageId={column.stage.id} disabled={extra.collapsed}>
                    {(handle) => renderColumn(column, { ...extra, handle })}
                  </SortableStageColumn>
                )}
              </PresenceColumn>
            );
          })}
        </AnimatePresence>
      </SortableContext>
      {ordered.length > 0 ? (
        // Both exits share one slot, stacked, so they read as a pair of
        // destinations rather than two more columns.
        <div className="flex h-full shrink-0 flex-col gap-3" style={{ width: EXITS_WIDTH }}>
          {ordered.map((exit) => (
            <ExitTarget key={exit} exit={exit} draggedIds={draggedIds} variant="large" />
          ))}
        </div>
      ) : null}
      <button
        type="button"
        onClick={onEditStages}
        // A half-strength trough: a column that is not there yet.
        className="flex h-full shrink-0 items-center justify-center gap-2 rounded-md border border-trough-border bg-trough/50 text-sm font-medium text-on-surface-variant transition-colors duration-150 ease-standard outline-none hover:bg-trough hover:text-on-surface focus-visible:ring-[3px] focus-visible:ring-ring/50"
        style={{ width: COLUMN_WIDTH }}
      >
        <Plus className="size-4" />
        {t.addColumn}
      </button>
    </motion.div>
  );
}

/** The board's gap between columns, which a column arriving or leaving takes with it. */
const COLUMN_GAP_PX = 12;

/**
 * A wide board's column slot: opens from nothing as a stage is added and
 * closes as one is deleted, so its neighbours glide instead of jumping. It
 * clips only while its width is moving.
 */
function PresenceColumn({ children }: { children: ReactNode }) {
  const reduced = useReducedMotion();
  const ref = useRef<HTMLDivElement | null>(null);
  const clip = (on: boolean): void => {
    if (ref.current) {
      ref.current.style.overflow = on ? "hidden" : "";
    }
  };
  return (
    <motion.div
      ref={ref}
      className="h-full shrink-0"
      initial={{ width: 0, marginLeft: -COLUMN_GAP_PX, opacity: 0 }}
      animate={{ width: "auto", marginLeft: 0, opacity: 1, transition: transitionFor(TRANSITION.base, reduced) }}
      exit={{ width: 0, marginLeft: -COLUMN_GAP_PX, opacity: 0, transition: transitionFor(TRANSITION.base, reduced) }}
      onAnimationStart={() => clip(true)}
      onAnimationComplete={() => clip(false)}
    >
      {children}
    </motion.div>
  );
}

function SortableStageColumn({ stageId, disabled, children }: { stageId: string; disabled: boolean; children: (handle: ColumnDragHandle) => ReactNode }) {
  const reduced = useReducedMotion();
  const { attributes, listeners, setNodeRef, setActivatorNodeRef, transform, transition, isDragging } = useSortable({
    id: stageSortId(stageId),
    data: { type: "stage" },
    disabled,
    transition: reduced ? null : { duration: DURATION.base, easing: cssEase(EASE.emphasized) },
  });
  const style: CSSProperties = { transform: CSS.Translate.toString(transform), transition };
  return (
    <div ref={setNodeRef} style={style} className={cn("h-full shrink-0 transition-opacity duration-150 ease-standard", isDragging && "opacity-40")}>
      {children({ ref: setActivatorNodeRef, props: { ...attributes, ...listeners } })}
    </div>
  );
}
