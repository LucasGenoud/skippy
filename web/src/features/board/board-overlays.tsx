"use client";

import { motion } from "motion/react";

import { NoteCard } from "@/features/notes/card/note-card";
import { useT } from "@/lib/i18n";
import { columnTitle } from "@/lib/state/board-layout";
import { COLUMN_WIDTH } from "./board-column";
import { type ColumnIds } from "./board-drag";
import { DRAG_COPY_OPACITY, TRANSITION } from "@/lib/theme/motion";

export function CardOverlay({ noteId, width, count }: { noteId: string; width: number; count: number }) {
  const t = useT();
  return (
    // See-through, so the slot it would land in shows beneath it.
    <motion.div
      data-drag-copy=""
      className="relative cursor-grabbing rounded-md shadow-raised"
      style={{ width }}
      initial={{ opacity: 1 }}
      animate={{ opacity: DRAG_COPY_OPACITY }}
      transition={TRANSITION.fast}
    >
      <NoteCard noteId={noteId} variant="board" />
      {count > 1 ? (
        <span className="absolute -top-2 -right-2 rounded-md bg-primary-container px-1.5 py-0.5 text-2xs font-medium text-on-primary-container shadow-card">
          {t.moveCards(count)}
        </span>
      ) : null}
    </motion.div>
  );
}

export function StageOverlay({ column }: { column: ColumnIds | null }) {
  if (!column) {
    return null;
  }
  return (
    <div
      className="flex h-11 cursor-grabbing items-center gap-2 rounded-md border border-trough-border bg-surface px-3 shadow-raised"
      style={{ width: COLUMN_WIDTH }}
    >
      <span className="min-w-0 flex-1 truncate text-sm font-semibold text-on-surface">{columnTitle(column)}</span>
      <span className="text-2xs text-on-surface-variant">{column.totalCount}</span>
    </div>
  );
}
