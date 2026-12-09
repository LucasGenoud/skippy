"use client";

import { useCallback, useMemo, useRef, useState, type CSSProperties, type ReactNode, type RefObject } from "react";
import {
  KeyboardSensor,
  PointerSensor,
  useSensor,
  useSensors,
  type DragEndEvent,
  type DragMoveEvent,
  type DragStartEvent,
  type Modifier,
  type SensorDescriptor,
  type SensorOptions,
} from "@dnd-kit/core";
import { sortableKeyboardCoordinates, useSortable } from "@dnd-kit/sortable";
import { CSS } from "@dnd-kit/utilities";
import { MAX_ITEM_DEPTH, type ChecklistItem } from "@/lib/models/note";
import { INDENT_STEP, clampDragOffset, dropBlock, sameRows } from "./checklist-view";

// Dragging checklist rows: the handle reorders a task with its subtasks, and
// the sideways offset previews a new depth, a whole indent step at a time.

/** A pointer drag starts after this much movement, so a tap still checks. */
const DRAG_DISTANCE_PX = 4;

export interface RowDrag {
  readonly activeId: string;
  /** The depth change the sideways offset asks for, clamped to what is allowed. */
  readonly depthDelta: number;
}

export interface ChecklistDragInput {
  readonly items: readonly ChecklistItem[];
  readonly byId: ReadonlyMap<string, ChecklistItem>;
  /** Open rows in display order. */
  readonly order: readonly string[];
  readonly composingId: string | null;
  readonly checked: readonly ChecklistItem[];
  readonly onReplace: (items: readonly ChecklistItem[]) => void;
}

export interface ChecklistDrag {
  readonly sensors: SensorDescriptor<SensorOptions>[];
  readonly modifiers: Modifier[];
  /** The list the dragged row is kept inside. */
  readonly listRef: RefObject<HTMLDivElement | null>;
  readonly drag: RowDrag | null;
  /** True for the frame a drop lands in, so the reorder does not replay as a glide. */
  readonly landing: boolean;
  readonly onDragStart: (event: DragStartEvent) => void;
  readonly onDragMove: (event: DragMoveEvent) => void;
  readonly onDragEnd: (event: DragEndEvent) => void;
  readonly onDragCancel: () => void;
}

export function useChecklistDrag({ items, byId, order, composingId, checked, onReplace }: ChecklistDragInput): ChecklistDrag {
  const [drag, setDrag] = useState<RowDrag | null>(null);
  const [landing, setLanding] = useState(false);
  const sensors = useSensors(
    useSensor(PointerSensor, { activationConstraint: { distance: DRAG_DISTANCE_PX } }),
    useSensor(KeyboardSensor, { coordinateGetter: sortableKeyboardCoordinates }),
  );

  // The dragged row stays inside the list, as in Flutter; its collision box
  // moves with it, so it never targets anything past either end.
  const listRef = useRef<HTMLDivElement>(null);
  const keepInList = useCallback<Modifier>(({ transform, activeNodeRect }) => {
    const list = listRef.current;
    if (!list || !activeNodeRect) {
      return transform;
    }
    // Live height: the grabbed row grows by the subtasks it carries once the drag starts.
    const height = list.querySelector("[data-dragging-row]")?.getBoundingClientRect().height ?? activeNodeRect.height;
    const y = clampDragOffset(transform.y, { top: activeNodeRect.top, height }, list.getBoundingClientRect());
    return { ...transform, y };
  }, []);
  const modifiers = useMemo(() => [keepInList], [keepInList]);

  const onDragStart = (event: DragStartEvent): void => {
    setDrag({ activeId: String(event.active.id), depthDelta: 0 });
  };

  const onDragMove = (event: DragMoveEvent): void => {
    const depth = byId.get(String(event.active.id))?.depth ?? 0;
    const wanted = Math.round(event.delta.x / INDENT_STEP);
    const delta = Math.max(-depth, Math.min(MAX_ITEM_DEPTH - depth, wanted));
    setDrag((d) => (d && d.depthDelta !== delta ? { ...d, depthDelta: delta } : d));
  };

  const onDragEnd = (event: DragEndEvent): void => {
    const current = drag;
    setDrag(null);
    if (!current) {
      return;
    }
    const next = dropBlock(items, {
      order,
      composingId,
      checked,
      activeId: current.activeId,
      overId: event.over ? String(event.over.id) : null,
      depthDelta: current.depthDelta,
    });
    // The reorder lands in place: the row is already where it was dropped.
    setLanding(true);
    requestAnimationFrame(() => setLanding(false));
    if (!sameRows(next, items)) {
      onReplace(next);
    }
  };

  return { sensors, modifiers, listRef, drag, landing, onDragStart, onDragMove, onDragEnd, onDragCancel: () => setDrag(null) };
}

export interface SortableRowState {
  setNode(el: HTMLElement | null): void;
  style: CSSProperties;
  handle: Record<string, unknown>;
  dragging: boolean;
}

/** A row's sortable wiring, moving only vertically. */
export function SortableRow({ id, disabled, children }: { id: string; disabled: boolean; children(props: SortableRowState): ReactNode }) {
  const sortable = useSortable({ id, disabled });
  const transform = sortable.transform ? { ...sortable.transform, x: 0, scaleX: 1, scaleY: 1 } : null;
  return children({
    setNode: sortable.setNodeRef,
    style: { transform: CSS.Translate.toString(transform), transition: sortable.transition },
    handle: { ...sortable.attributes, ...sortable.listeners },
    dragging: sortable.isDragging,
  });
}
