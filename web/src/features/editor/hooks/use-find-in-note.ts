"use client";

import { useMemo, useState } from "react";
import type { Note } from "@/lib/models";
import { matchingRows } from "../checklist/checklist-view";
import { findMatches } from "../lib/body-segments";

export interface FindInNote {
  readonly finding: boolean;
  readonly query: string;
  /** How many places match. */
  readonly count: number;
  /** The highlighted match, clamped to the matches there are. */
  readonly index: number;
  /** The id of the checklist row holding the highlighted match, or null. */
  readonly currentRowId: string | null;
  open(): void;
  close(): void;
  setQuery(query: string): void;
  /** Moves to the next (1) or previous (-1) match, wrapping round. */
  step(direction: 1 | -1): void;
}

/** Find-in-note over the body text, or over the rows of a checklist. */
export function useFindInNote(note: Note | null): FindInNote {
  const [finding, setFinding] = useState(false);
  const [query, setQueryState] = useState("");
  const [rawIndex, setIndex] = useState(0);

  const matches = useMemo(() => {
    if (!finding || !note) {
      return { count: 0, rows: [] as string[] };
    }
    if (note.kind === "checklist") {
      const rows = matchingRows(note.items, query);
      return { count: rows.length, rows };
    }
    return { count: findMatches(note.content, query).length, rows: [] as string[] };
  }, [finding, note, query]);
  const index = matches.count === 0 ? 0 : Math.min(rawIndex, matches.count - 1);

  return {
    finding,
    query,
    count: matches.count,
    index,
    currentRowId: finding ? (matches.rows[index] ?? null) : null,
    open: () => {
      setFinding(true);
      setIndex(0);
    },
    close: () => {
      setFinding(false);
      setQueryState("");
    },
    setQuery: (next) => {
      setQueryState(next);
      setIndex(0);
    },
    step: (direction) => {
      const count = matches.count;
      if (count > 0) {
        setIndex((i) => (((Math.min(i, count - 1) + direction) % count) + count) % count);
      }
    },
  };
}
