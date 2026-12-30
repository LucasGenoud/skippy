"use client";

import { useEffect, useRef, useState } from "react";
import {
  DndContext,
  DragOverlay,
  KeyboardSensor,
  MeasuringStrategy,
  MouseSensor,
  TouchSensor,
  closestCenter,
  defaultDropAnimationSideEffects,
  pointerWithin,
  rectIntersection,
  useSensor,
  useSensors,
  type CollisionDetection,
  type DragEndEvent,
  type DragOverEvent,
  type DragStartEvent,
  type DropAnimation,
  type DropAnimationSideEffects,
} from "@dnd-kit/core";
import { sortableKeyboardCoordinates } from "@dnd-kit/sortable";
import { SquareKanban } from "@/lib/theme/material-icons";
import { animate, useReducedMotion } from "motion/react";
import { EmptyState } from "@/components/common/empty-state";
import { moveCardFocus } from "@/features/notes/card/card-focus";
import { ElsewhereBar } from "@/features/notes/elsewhere";
import { dropTargetAt, NOTE_DROP_EVENT, type NoteDropDetail } from "@/features/notes/masonry/drop";
import { useT } from "@/lib/i18n";
import {
  boardOf,
  boardExitsFor,
  listIdentityEqual,
  semanticSearchAvailable,
  useActiveCollection,
  useActiveSort,
  useNav,
  useNotesController,
  useSelectedIds,
  useSession,
  useSettings,
  useUiController,
} from "@/lib/store";
import type { BoardExit } from "@/lib/store";
import { DURATION, EASE, TRANSITION, cssEase } from "@/lib/theme/motion";
import { BoardColumnView, COLUMN_WIDTH } from "./board-column";
import {
  canDropOnExit,
  columnIdsEqual,
  columnIdsOf,
  columnSelectionOf,
  containerOf,
  dragColumnsOf,
  draggedIdsFor,
  moveToColumn,
  moveWithin,
  planCardDrop,
  stageIdOfKey,
  type BoardExitKind,
  type ColumnIds,
  type DragColumns,
} from "./board-drag";
import { EditStagesDialog, StageEditorDialog } from "./stage-editor";
import { swallowNextClick } from "@/lib/browser/swallow-click";
import { useMinWidth, WIDE_MIN_WIDTH } from "@/hooks/use-media-query";
import { kindOf, stageSortId, suffix } from "./board-ids";
import { CardOverlay, StageOverlay } from "./board-overlays";
import { PagedBoard } from "./board-paged";
import { WideBoard } from "./board-wide";

// The board: one column per stage of the active collection, after Unassigned.
// Wide screens lay the columns side by side and scroll them sideways; phones
// page through them one at a time behind a strip of column chips, because a
// row of 300px columns on a 375px screen is a worse grid, not a board.
//
//   wide                                        phone
//   [Unassigned][Doing][Done][Archive][+ Add]   [Unassigned 3][Doing 2][+]
//    trough      trough trough  /Trash           +----------------------+
//                                                | the open column      |
//
// Dragging: cards reorder within a column and move between columns (one
// `setNoteStage` per card carrying stage and position); on a phone a card is
// carried up to a chip instead of across pages. Stage columns reorder by their
// title on wide screens, and in the column editor everywhere.

/** How far a touch may wander and still count as a stationary long press. */
const hideDropped = defaultDropAnimationSideEffects({ styles: { active: { opacity: "0.4" } } });

/** While a dropped copy flies home it turns solid, so it hands over to the card without a flash. */
const settleCopy: DropAnimationSideEffects = (args) => {
  const face = args.dragOverlay.node.firstElementChild;
  if (face instanceof HTMLElement) {
    void animate(face, { opacity: 1 }, TRANSITION.base);
  }
  return hideDropped(args);
};

const STATIONARY_PX = 8;
const TOUCH_HOLD_MS = 250;
const TOUCH_TOLERANCE_PX = 8;
const MOUSE_DISTANCE_PX = 6;

/** Columns as ids, so a card's change re-renders the card, not the board. */
function useBoardColumns(showAll: boolean): ColumnIds[] {
  const { userId } = useSession();
  const ranking = useSettings((s) => semanticSearchAvailable(s) && s.semanticRanking);
  return useNav((notes, ui) => columnIdsOf(boardOf(notes, ui, userId, ranking, showAll)), columnIdsEqual, [ranking, showAll]);
}

/** The picked card's own width: dnd-kit has not measured it yet when the drag starts. */
function pickedCardWidth(target: EventTarget | null): number {
  const card = target instanceof Element ? target.closest<HTMLElement>("[data-board-card]") : null;
  return card?.offsetWidth ?? COLUMN_WIDTH;
}

export function BoardView() {
  const collection = useActiveCollection();
  // Per-visit state (collapsed columns, the Unassigned cap) resets with the collection.
  return <BoardBody key={collection?.id ?? "none"} collectionId={collection?.id ?? null} />;
}

type Dialogs = { kind: "stages" } | { kind: "stage"; stageId: string | null } | null;

function BoardBody({ collectionId }: { collectionId: string | null }) {
  const t = useT();
  const [showAll, setShowAll] = useState(false);
  const [dialog, setDialog] = useState<Dialogs>(null);
  const [dialogOpen, setDialogOpen] = useState(false);
  const columns = useBoardColumns(showAll);
  const exits = useSettings((s) => boardExitsFor(s, collectionId), listIdentityEqual);
  const wide = useMinWidth(WIDE_MIN_WIDTH);
  const notes = useNotesController();

  const open = (next: NonNullable<Dialogs>): void => {
    setDialog(next);
    setDialogOpen(true);
  };
  const dialogs = (
    <>
      {dialog?.kind === "stages" ? <EditStagesDialog open={dialogOpen} onOpenChange={setDialogOpen} /> : null}
      {dialog?.kind === "stage" ? <StageEditorDialog stageId={dialog.stageId} open={dialogOpen} onOpenChange={setDialogOpen} /> : null}
    </>
  );

  // A board that has never been set up is a different thing from an empty one.
  if (columns.every((c) => c.stage === null) && exits.length === 0) {
    return (
      <div className="h-full">
        <EmptyState icon={SquareKanban} message={t.addColumnsToBuild} actionLabel={t.addAColumn} onAction={() => open({ kind: "stages" })} />
        {dialogs}
      </div>
    );
  }

  return (
    // Arrow keys move focus between cards, across columns too; Enter opens, Space selects.
    <div
      className="flex h-full min-h-0 flex-col"
      data-card-grid
      onKeyDown={(event) => {
        if (moveCardFocus(event.nativeEvent, event.currentTarget)) {
          event.preventDefault();
        }
      }}
    >
      <div className="shrink-0 px-4">
        <ElsewhereBar />
      </div>
      <div className="min-h-0 flex-1">
        <BoardDnd
          columns={columns}
          exits={exits}
          layout={wide ? "wide" : "paged"}
          onShowAll={() => setShowAll(true)}
          onEditStages={() => open({ kind: "stages" })}
          onEditStage={(stageId) => open({ kind: "stage", stageId })}
          onDeleteStage={(stageId) => notes.deleteStage(stageId)}
        />
      </div>
      {dialogs}
    </div>
  );
}

interface BoardDndProps {
  readonly columns: readonly ColumnIds[];
  readonly exits: readonly BoardExit[];
  readonly layout: "wide" | "paged";
  readonly onShowAll: () => void;
  readonly onEditStages: () => void;
  readonly onEditStage: (stageId: string) => void;
  readonly onDeleteStage: (stageId: string) => void;
}

interface CardDragState {
  readonly kind: "card";
  readonly activeId: string;
  readonly draggedIds: readonly string[];
  readonly width: number;
  readonly fromKey: string;
}
interface StageDragState {
  readonly kind: "stage";
  readonly stageId: string;
}
type DragState = CardDragState | StageDragState | null;

function BoardDnd(props: BoardDndProps) {
  const { columns, exits, layout } = props;
  const notes = useNotesController();
  const ui = useUiController();
  const reduced = useReducedMotion();
  const sort = useActiveSort();
  const selectedIds = useSelectedIds();
  const selected = new Set(selectedIds);
  const dragEnabled = sort === "custom";
  const [drag, setDrag] = useState<DragState>(null);
  const [overrides, setOverrides] = useState<DragColumns | null>(null);
  const [overKey, setOverKey] = useState<string | null>(null);
  const [cardDrop, setCardDrop] = useState<"exit" | "settle" | null>(null);
  const overridesRef = useRef<DragColumns | null>(null);
  const startColumns = useRef<readonly ColumnIds[]>(columns);
  // Read by collision detection, which runs before the state update renders.
  const fromKeyRef = useRef<string | null>(null);
  const pagerRef = useRef<HTMLDivElement | null>(null);
  // Where the pointer is, and the sidebar row under it: a card can leave the
  // board for a collection or label the same way a grid card does.
  const pointerAt = useRef<{ x: number; y: number } | null>(null);
  const hoverTarget = useRef<HTMLElement | null>(null);

  useEffect(() => {
    if (cardDrop === null) {
      return;
    }
    // Keep the drag's presence behavior through the drop render.
    const frame = requestAnimationFrame(() => setCardDrop(null));
    return () => cancelAnimationFrame(frame);
  }, [cardDrop]);

  const sensors = useSensors(
    useSensor(MouseSensor, { activationConstraint: { distance: MOUSE_DISTANCE_PX } }),
    useSensor(TouchSensor, { activationConstraint: { delay: TOUCH_HOLD_MS, tolerance: TOUCH_TOLERANCE_PX } }),
    // Space picks a card up; Enter stays the card's own "open".
    useSensor(KeyboardSensor, {
      coordinateGetter: sortableKeyboardCoordinates,
      keyboardCodes: { start: ["Space"], cancel: ["Escape"], end: ["Space", "Enter"] },
    }),
  );

  const setColumns = (next: DragColumns | null): void => {
    overridesRef.current = next;
    setOverrides(next);
  };

  const shown: readonly ColumnIds[] = overrides === null ? columns : columns.map((c) => ({ ...c, ids: overrides[c.key] ?? c.ids }));
  const cardDrag = drag?.kind === "card" ? drag : null;
  const dimmedIds = new Set(cardDrag ? cardDrag.draggedIds.filter((id) => id !== cardDrag.activeId) : []);

  const collision: CollisionDetection = (args) => {
    const activeKind = kindOf(args.active.id, args.active.data.current);
    const at = args.pointerCoordinates;
    // Not start + delta: dnd-kit's delta includes the board's scroll.
    if (activeKind === "card" && at) {
      pointerAt.current = at;
    }
    if (activeKind === "card" && at && dropTargetAt(at.x, at.y)) {
      return [];
    }
    if (activeKind === "stage") {
      return closestCenter({ ...args, droppableContainers: args.droppableContainers.filter((c) => kindOf(c.id, c.data.current) === "stage") });
    }
    const pointer = pointerWithin(args);
    const target = pointer.find((c) => {
      const kind = kindOf(c.id);
      return kind === "exit" || kind === "chip";
    });
    if (target) {
      return [target];
    }
    const current = overridesRef.current ?? dragColumnsOf(startColumns.current);
    const fromKey = fromKeyRef.current;
    // A phone never carries a card across pages; only the chips move it.
    const allowed = (key: string): boolean => layout === "wide" || key === fromKey;
    const hits = (pointer.length > 0 ? pointer : rectIntersection(args)).filter((c) => kindOf(c.id) === "column" && allowed(suffix(String(c.id))));
    const column = hits[0];
    if (!column) {
      return [];
    }
    const ids = current[suffix(String(column.id))] ?? [];
    const cards = args.droppableContainers.filter((c) => ids.includes(String(c.id)));
    if (cards.length === 0) {
      return [column];
    }
    const closest = closestCenter({ ...args, droppableContainers: cards });
    return closest.length > 0 ? closest : [column];
  };

  const onDragStart = ({ active, activatorEvent }: DragStartEvent): void => {
    const id = String(active.id);
    if (id.startsWith("stage:")) {
      setDrag({ kind: "stage", stageId: suffix(id) });
      return;
    }
    startColumns.current = columns;
    const initial = dragColumnsOf(columns);
    setColumns(initial);
    fromKeyRef.current = containerOf(initial, id);
    setDrag({
      kind: "card",
      activeId: id,
      draggedIds: draggedIdsFor(id, selectedIds),
      width: pickedCardWidth(activatorEvent.target),
      fromKey: containerOf(initial, id) ?? "",
    });
  };

  const onDragMove = (): void => {
    const at = pointerAt.current;
    if (!at) {
      return;
    }
    const target = dropTargetAt(at.x, at.y);
    if (target === hoverTarget.current) {
      return;
    }
    hoverTarget.current?.removeAttribute("data-drop-hover");
    target?.setAttribute("data-drop-hover", "");
    hoverTarget.current = target;
  };

  const onDragOver = ({ active, over }: DragOverEvent): void => {
    const activeId = String(active.id);
    const current = overridesRef.current;
    if (!over || !current || kindOf(active.id, active.data.current) !== "card") {
      setOverKey(null);
      return;
    }
    const overId = String(over.id);
    const overKind = kindOf(over.id, over.data.current);
    if (overKind === "exit" || overKind === "chip") {
      setOverKey(null);
      return;
    }
    const activeKey = containerOf(current, activeId);
    const targetKey = overKind === "column" ? suffix(overId) : containerOf(current, overId);
    setOverKey(targetKey !== null && targetKey !== fromKeyRef.current ? targetKey : null);
    if (activeKey === null || targetKey === null || activeKey === targetKey || layout === "paged") {
      return;
    }
    const targetIds = current[targetKey] ?? [];
    let index = targetIds.length;
    if (overKind !== "column") {
      const overIndex = targetIds.indexOf(overId);
      const dragged = active.rect.current.translated;
      const below = dragged !== null && dragged.top > over.rect.top + over.rect.height / 2;
      index = overIndex + (below ? 1 : 0);
    }
    setColumns(moveToColumn(current, activeId, targetKey, index));
  };

  const finish = (): void => {
    if (drag?.kind === "card") {
      setCardDrop((drop) => drop ?? "settle");
    }
    fromKeyRef.current = null;
    pointerAt.current = null;
    hoverTarget.current?.removeAttribute("data-drop-hover");
    hoverTarget.current = null;
    setDrag(null);
    setColumns(null);
    setOverKey(null);
    swallowNextClick();
  };

  const dropStage = (activeId: string, overId: string | null): void => {
    if (overId === null || !overId.startsWith("stage:") || overId === activeId) {
      return;
    }
    const ordered = columns.filter((c) => c.stage !== null).map((c) => stageSortId(c.stage!.id));
    const to = ordered.indexOf(overId);
    if (to !== -1) {
      notes.moveStage(suffix(activeId), to);
    }
  };

  const dropCard = (event: DragEndEvent, state: CardDragState): void => {
    const { active, over, delta, activatorEvent } = event;
    const activeId = state.activeId;
    const current = overridesRef.current ?? dragColumnsOf(columns);
    if (!over) {
      return;
    }
    const overId = String(over.id);
    const overKind = kindOf(over.id, over.data.current);
    const ids = state.draggedIds;

    if (overKind === "exit") {
      const exit = suffix(overId) as BoardExitKind;
      if (
        !canDropOnExit(
          ids.map((id) => notes.noteById(id)),
          exit,
          (id) => notes.canTrash(id),
        )
      ) {
        return;
      }
      // The dragged preview ends at the exit, and the original can leave immediately.
      setCardDrop("exit");
      for (const id of ids) {
        if (exit === "trash") {
          notes.moveToTrash(id);
        } else {
          notes.setArchived(id, true);
        }
      }
      if (selected.has(activeId)) {
        ui.clearSelection();
      }
      const confirmDrop: unknown = over.data.current?.confirmDrop;
      if (typeof confirmDrop === "function") {
        confirmDrop();
      }
      return;
    }
    if (overKind === "chip") {
      const stageId = stageIdOfKey(suffix(overId));
      for (const id of ids) {
        const note = notes.noteById(id);
        if (note && note.stageId !== stageId) {
          notes.setNoteStage(id, stageId);
        }
      }
      return;
    }

    const moved = notes.noteById(activeId);
    const key = containerOf(current, activeId);
    if (!moved || moved.archived || moved.trashed || key === null) {
      return;
    }
    let shownIds = current[key] ?? [];
    if (overKind !== "column" && overId !== activeId && shownIds.includes(overId)) {
      shownIds = moveWithin(shownIds, shownIds.indexOf(activeId), shownIds.indexOf(overId));
    }
    const before = (startColumns.current.find((c) => c.key === key)?.ids ?? []).map((id) => notes.noteById(id)).filter((n) => n !== null);
    const writes = planCardDrop({ moved, draggedIds: ids, targetStageId: stageIdOfKey(key), shownIds, before, noteById: (id) => notes.noteById(id) });
    for (const write of writes) {
      notes.setNoteStage(write.noteId, write.stageId, write.position);
    }

    // A long press that never moved is the touch gesture for selecting.
    const touch = typeof TouchEvent !== "undefined" && activatorEvent instanceof TouchEvent;
    if (touch && writes.length === 0 && Math.hypot(delta.x, delta.y) < STATIONARY_PX && String(active.id) === activeId) {
      ui.toggleSelected(activeId);
    }
  };

  /** A drop on a sidebar row (a collection, a label, Archive) belongs to that row. */
  const handOff = (state: CardDragState): boolean => {
    const at = pointerAt.current;
    const target = at ? dropTargetAt(at.x, at.y) : null;
    if (!target) {
      return false;
    }
    const before = notes.noteById(state.activeId);
    target.dispatchEvent(new CustomEvent<NoteDropDetail>(NOTE_DROP_EVENT, { detail: { noteIds: state.draggedIds }, bubbles: true }));
    // Filed elsewhere (a collection, Archive, Trash), the preview does not fly
    // back to a column the card has left; given a label, it does.
    const after = notes.noteById(state.activeId);
    if (after !== before && (after?.collectionId !== before?.collectionId || after?.archived || after?.trashed)) {
      setCardDrop("exit");
    }
    return true;
  };

  const onDragEnd = (event: DragEndEvent): void => {
    const state = drag;
    if (state?.kind === "stage") {
      dropStage(String(event.active.id), event.over ? String(event.over.id) : null);
    } else if (state?.kind === "card" && !handOff(state)) {
      dropCard(event, state);
    }
    finish();
  };

  const dropAnimation: DropAnimation | null =
    reduced || cardDrop === "exit" ? null : { duration: DURATION.base, easing: cssEase(EASE.emphasized), sideEffects: settleCopy };

  const toggleSelection = (column: ColumnIds): (() => void) | null => (column.ids.length === 0 ? null : () => ui.toggleSelectAll(column.ids));
  const shared = {
    dragEnabled,
    dragging: cardDrag !== null || cardDrop !== null,
    dimmedIds,
    selectionMode: selectedIds.length > 0,
    onEditStage: props.onEditStage,
    onDeleteStage: props.onDeleteStage,
  };

  return (
    <DndContext
      sensors={sensors}
      collisionDetection={collision}
      measuring={{ droppable: { strategy: MeasuringStrategy.Always } }}
      // Paging under the finger is what the chip strip exists to avoid.
      autoScroll={{ canScroll: (element) => element !== pagerRef.current }}
      onDragStart={onDragStart}
      onDragMove={onDragMove}
      onDragOver={onDragOver}
      onDragEnd={onDragEnd}
      onDragCancel={finish}
    >
      {layout === "wide" ? (
        <WideBoard
          columns={shown}
          exits={exits}
          draggedIds={cardDrag?.draggedIds ?? null}
          renderColumn={(column, extra) => (
            <BoardColumnView
              column={column}
              layout="wide"
              highlighted={overKey === column.key}
              selection={columnSelectionOf(column.ids, selected)}
              onToggleSelection={toggleSelection(column)}
              onShowAll={column.stage === null ? props.onShowAll : undefined}
              {...shared}
              {...extra}
            />
          )}
          onEditStages={props.onEditStages}
        />
      ) : (
        <PagedBoard
          columns={shown}
          exits={exits}
          pagerRef={pagerRef}
          draggedIds={cardDrag?.draggedIds ?? null}
          renderColumn={(column) => (
            <BoardColumnView
              column={column}
              layout="paged"
              highlighted={false}
              collapsed={false}
              selection={columnSelectionOf(column.ids, selected)}
              onToggleSelection={toggleSelection(column)}
              onShowAll={column.stage === null ? props.onShowAll : undefined}
              {...shared}
            />
          )}
          onEditStages={props.onEditStages}
        />
      )}
      <DragOverlay dropAnimation={dropAnimation}>
        {cardDrag ? <CardOverlay noteId={cardDrag.activeId} width={cardDrag.width} count={cardDrag.draggedIds.length} /> : null}
        {drag?.kind === "stage" ? <StageOverlay column={columns.find((c) => c.stage?.id === drag.stageId) ?? null} /> : null}
      </DragOverlay>
    </DndContext>
  );
}
