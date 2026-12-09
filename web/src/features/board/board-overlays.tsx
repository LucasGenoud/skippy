"use client";

import { NoteCard } from "@/features/notes/card/note-card";
import { useT } from "@/lib/i18n";
import { columnTitle } from "@/lib/state/board-layout";
import { COLUMN_WIDTH } from "./board-column";
import { type ColumnIds } from "./board-drag";

export function CardOverlay({ noteId, width, count }: { noteId: string; width: number; count: number }) {
  const t = useT();
  return (
    <div className="relative cursor-grabbing rounded-md shadow-raised" style={{ width }}>
      <NoteCard noteId={noteId} variant="board" />
      {count > 1 ? (
        <span className="absolute -top-2 -right-2 rounded-md bg-primary-container px-1.5 py-0.5 text-2xs font-medium text-on-primary-container shadow-card">
          {t.moveCards(count)}
        </span>
      ) : null}
    </div>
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
