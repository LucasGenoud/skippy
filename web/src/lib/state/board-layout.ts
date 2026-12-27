import { L10n } from "@/lib/i18n";
import { isLiveNote, type Label, type Note, type Stage } from "@/lib/models/note";
import { filtersOnly, parseSearchQuery, queryMatches, searchContext } from "@/lib/util/search-query";
import { ALL_SCOPE, compareByReminder, scopeContains, type SortMode, type WorkspaceScope } from "./note-collection";
import { byPosition, positionBetween, positionsAfterMove } from "./sparse-position";

// Groups notes into board columns. Ported from `state/board_layout.dart`. A
// note's column is its stageId and nothing else; labels play no part.

/** One column: a stage (null for unassigned) and its cards in board order. */
interface BoardColumn {
  readonly stage: Stage | null;
  readonly notes: readonly Note[];
  /** Cards the column holds; more than notes.length only when capped. */
  readonly totalCount: number;
}

const isUnassignedColumn = (c: BoardColumn): boolean => c.stage === null;
export const hiddenCount = (c: BoardColumn): number => c.totalCount - c.notes.length;
/** A column's heading: its stage's name, or "Unassigned". */
export const columnTitle = (c: { readonly stage: Stage | null }): string => c.stage?.name ?? L10n.current.unassigned;

export interface Board {
  readonly columns: readonly BoardColumn[];
}

/** True when the collection has no stages at all. */
export const boardHasNoStages = (b: Board): boolean => b.columns.every(isUnassignedColumn);
/** How many unassigned cards show before collapsing the rest behind a count. */
export const UNASSIGNED_PREVIEW_LIMIT = 20;

interface BuildBoardInput {
  readonly notes: Iterable<Note>;
  readonly stages: Iterable<Stage>;
  readonly scope?: WorkspaceScope;
  readonly query?: string;
  /** Only to resolve `label:` terms in [query]. */
  readonly labels?: Iterable<Label>;
  /** Only to resolve `assignee:me` in [query]. */
  readonly currentUserId?: string | null;
  readonly sortMode?: SortMode;
  readonly showAllUnassigned?: boolean;
  /** Semantic ranking narrows the board; filters still apply. */
  readonly rankedIds?: ReadonlySet<string> | null;
}

export function buildBoard(input: BuildBoardInput): Board {
  const scope = input.scope ?? ALL_SCOPE;
  const sortMode = input.sortMode ?? "custom";
  const rankedIds = input.rankedIds ?? null;
  const all = parseSearchQuery(input.query ?? "");
  const parsed = rankedIds === null ? all : filtersOnly(all);
  const context = searchContext(input.labels ?? [], input.currentUserId);
  const ordered = [...input.stages].sort(byPosition);
  const known = new Set(ordered.map((s) => s.id));

  const unassigned: Note[] = [];
  const buckets = new Map<string, Note[]>(ordered.map((s) => [s.id, []]));
  for (const note of input.notes) {
    if (note.archived || !isLiveNote(note) || !scopeContains(scope, note)) {
      continue;
    }
    if (rankedIds !== null && !rankedIds.has(note.id)) {
      continue;
    }
    if (!queryMatches(parsed, note, context)) {
      continue;
    }
    // A stage the client has not caught up on reads as unassigned.
    const bucket = note.stageId !== null && known.has(note.stageId) ? buckets.get(note.stageId) : undefined;
    (bucket ?? unassigned).push(note);
  }

  const compare = (a: Note, b: Note): number => compareCards(a, b, sortMode);
  unassigned.sort(compare);
  for (const bucket of buckets.values()) {
    bucket.sort(compare);
  }
  const capped = input.showAllUnassigned || unassigned.length <= UNASSIGNED_PREVIEW_LIMIT ? unassigned : unassigned.slice(0, UNASSIGNED_PREVIEW_LIMIT);

  return {
    columns: [
      { stage: null, notes: capped, totalCount: unassigned.length },
      ...ordered.map((stage) => {
        const notes = buckets.get(stage.id) ?? [];
        return { stage, notes, totalCount: notes.length };
      }),
    ],
  };
}

/**
 * The stage positions a card reordered within one column writes, by note id,
 * or null when it did not change order within its pin group. Usually the
 * moved card alone; its whole pin group when the gap ran out of room.
 */
export function boardPositionsForReorder(moved: Note, before: Iterable<Note>, after: Iterable<Note>): ReadonlyMap<string, number> | null {
  const beforePeers = orderingPeers(moved, before);
  const afterPeers = orderingPeers(moved, after);
  const beforeIds = beforePeers.map((n) => n.id);
  const afterIds = afterPeers.map((n) => n.id);
  const beforeSet = new Set(beforeIds);
  if (beforeIds.length !== afterIds.length || !afterIds.every((id) => beforeSet.has(id)) || sameOrder(beforeIds, afterIds)) {
    return null;
  }
  return positionsOf(moved, afterPeers);
}

/** The stage positions [moved] inserted into [ordered] at its slot writes, by note id. */
export function boardPositionsForInsertion(moved: Note, ordered: Iterable<Note>): ReadonlyMap<string, number> | null {
  return positionsOf(moved, orderingPeers(moved, ordered));
}

function orderingPeers(moved: Note, notes: Iterable<Note>): Note[] {
  return [...notes].filter((n) => n.pinned === moved.pinned);
}

// The moved card always has an entry, so a caller never mistakes it for one
// that should go to the end of the column.
function positionsOf(moved: Note, peers: readonly Note[]): Map<string, number> | null {
  const index = peers.findIndex((n) => n.id === moved.id);
  if (index === -1) {
    return null;
  }
  const others = peers.filter((n) => n.id !== moved.id);
  if (others.length === 0) {
    return new Map([[moved.id, positionBetween(null, null)]]);
  }
  const positions = positionsAfterMove(
    others.map((n) => n.stagePosition),
    index,
    moved.stagePosition,
  );
  const placed = [...others.slice(0, index), moved, ...others.slice(index)];
  const writes = new Map<string, number>();
  placed.forEach((note, i) => {
    const position = positions[i] ?? note.stagePosition;
    if (note.id === moved.id || note.stagePosition !== position) {
      writes.set(note.id, position);
    }
  });
  return writes;
}

function sameOrder(a: readonly string[], b: readonly string[]): boolean {
  return a.length === b.length && a.every((id, i) => id === b[i]);
}

/** Pinned cards ride at the top of their column; each group follows the sort. */
function compareCards(a: Note, b: Note, sortMode: SortMode): number {
  if (a.pinned !== b.pinned) {
    return a.pinned ? -1 : 1;
  }
  switch (sortMode) {
    case "custom":
      return a.stagePosition - b.stagePosition;
    case "edited":
      return b.updatedAt.getTime() - a.updatedAt.getTime();
    case "newest":
      return b.createdAt.getTime() - a.createdAt.getTime();
    case "oldest":
      return a.createdAt.getTime() - b.createdAt.getTime();
    case "reminder":
      return compareByReminder(a, b) || a.stagePosition - b.stagePosition;
  }
}
