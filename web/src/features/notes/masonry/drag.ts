"use client";

import { useCallback, useLayoutEffect, useRef, useState, type MouseEvent, type RefObject } from "react";
import {
  MouseSensor,
  TouchSensor,
  useSensor,
  useSensors,
  type DragEndEvent,
  type DragMoveEvent,
  type DragStartEvent,
  type SensorDescriptor,
  type SensorOptions,
} from "@dnd-kit/core";
import { orderAtPoint, sameMembers, sameOrder, type MasonryLayout } from "./layout";
import { dropTargetAt, NOTE_DROP_EVENT, type NoteDropDetail } from "./drop";

// Dragging cards in the grid (instantly with a mouse, after a hold on touch).
// The others flow around the pointer once it settles on a target; a drop on a
// `data-note-drop` element outside the grid hands the cards to it instead.

/** How long the pointer stays on one target before the grid reflows around it. */
const REORDER_SETTLE_MS = 50;
/** A drag's release swallows the click that follows it. */
const CLICK_GUARD_MS = 350;
/** Mouse drags start after this much movement, so a click still opens. */
const MOUSE_DRAG_DISTANCE = 4;
/** Touch drags start after this hold (`LongPressDraggable` delay). */
const TOUCH_DRAG_DELAY_MS = 220;
const TOUCH_DRAG_TOLERANCE = 6;

interface Point {
  readonly x: number;
  readonly y: number;
}

/** The card being carried and the ones that move with it. */
export interface DragSession {
  readonly id: string;
  readonly ids: ReadonlySet<string>;
  readonly startOrder: readonly string[];
}

export interface MasonryDragOptions {
  readonly containerRef: RefObject<HTMLElement | null>;
  /** The grid's latest pack, order and heights, for hit-testing the pointer. */
  readonly layoutRef: RefObject<MasonryLayout | null>;
  readonly orderRef: RefObject<readonly string[]>;
  readonly heightsRef: RefObject<ReadonlyMap<string, number>>;
  /** Shared with the measurement, which must not snap mid-drag. */
  readonly draggingRef: RefObject<DragSession | null>;
  readonly groupIds: ReadonlySet<string>;
  readonly canReorder: boolean;
  readonly onReorder: (ordered: string[]) => void;
  readonly onLongPress?: (id: string) => void;
}

export interface MasonryDrag {
  readonly sensors: SensorDescriptor<SensorOptions>[];
  readonly dragging: DragSession | null;
  /** The order while a drag reflows the grid; null otherwise. */
  readonly dragOrder: readonly string[] | null;
  readonly onDragStart: (event: DragStartEvent) => void;
  readonly onDragMove: (event: DragMoveEvent) => void;
  readonly onDragEnd: (event: DragEndEvent) => void;
  readonly onDragCancel: () => void;
  /** Swallows the next click (a long press that selected). */
  readonly guardClick: () => void;
  /** The grid's click capture: drops the click a release produces. */
  readonly onClickCapture: (event: MouseEvent) => void;
}

export function useMasonryDrag(options: MasonryDragOptions): MasonryDrag {
  const { containerRef, layoutRef, orderRef, heightsRef, draggingRef, groupIds, canReorder, onReorder, onLongPress } = options;
  const sensors = useSensors(
    useSensor(MouseSensor, { activationConstraint: { distance: MOUSE_DRAG_DISTANCE } }),
    useSensor(TouchSensor, { activationConstraint: { delay: TOUCH_DRAG_DELAY_MS, tolerance: TOUCH_DRAG_TOLERANCE } }),
  );
  const [dragging, setDragging] = useState<DragSession | null>(null);
  const [dragOrder, setDragOrder] = useState<readonly string[] | null>(null);
  const pointerStart = useRef<Point | null>(null);
  const lastPointer = useRef<Point | null>(null);
  const moved = useRef(false);
  const changedOrder = useRef(false);
  const settleTimer = useRef<ReturnType<typeof setTimeout> | null>(null);
  const pendingOrder = useRef<string[] | null>(null);
  const hoverTarget = useRef<HTMLElement | null>(null);
  const clickGuardUntil = useRef(0);

  useLayoutEffect(() => {
    draggingRef.current = dragging;
  }, [draggingRef, dragging]);

  const cancelPending = (): void => {
    if (settleTimer.current) {
      clearTimeout(settleTimer.current);
    }
    settleTimer.current = null;
    pendingOrder.current = null;
  };

  const orderAtPointer = (point: Point, current: readonly string[]): string[] | null => {
    const element = containerRef.current;
    const active = draggingRef.current;
    const layout = layoutRef.current;
    if (!element || !active || !layout) {
      return null;
    }
    const rect = element.getBoundingClientRect();
    return orderAtPoint(
      { order: current, layout, heights: heightsRef.current, dragging: active.ids, draggingId: active.id, gridWidth: rect.width },
      { x: point.x - rect.left, y: point.y - rect.top },
    );
  };

  const applyPending = (): void => {
    cancelPending();
    const point = lastPointer.current;
    const next = point ? orderAtPointer(point, orderRef.current) : null;
    if (!next || sameOrder(next, orderRef.current)) {
      return;
    }
    orderRef.current = next;
    setDragOrder(next);
    changedOrder.current = true;
  };

  const markHover = (point: Point): void => {
    const target = dropTargetAt(point.x, point.y);
    if (target === hoverTarget.current) {
      return;
    }
    hoverTarget.current?.removeAttribute("data-drop-hover");
    target?.setAttribute("data-drop-hover", "");
    hoverTarget.current = target;
  };

  const onDragStart = (event: DragStartEvent): void => {
    const id = String(event.active.id);
    const order = orderRef.current;
    pointerStart.current = activatorPoint(event.activatorEvent);
    moved.current = false;
    changedOrder.current = false;
    const ids = groupIds.has(id) ? new Set(order.filter((other) => groupIds.has(other))) : new Set([id]);
    const next = { id, ids, startOrder: [...order] };
    draggingRef.current = next;
    setDragging(next);
    setDragOrder([...order]);
    // The whole page shows the grab while a card is carried, not just the card.
    document.body.style.cursor = "grabbing";
  };

  const onDragMove = (event: DragMoveEvent): void => {
    const start = pointerStart.current;
    if (!start) {
      return;
    }
    if (event.delta.x !== 0 || event.delta.y !== 0) {
      moved.current = true;
    }
    const point = { x: start.x + event.delta.x, y: start.y + event.delta.y };
    lastPointer.current = point;
    markHover(point);

    // Debounced on the target, not the pointer, so jitter inside a card does not postpone it.
    const next = orderAtPointer(point, orderRef.current);
    if (!next) {
      return;
    }
    if (sameOrder(next, orderRef.current)) {
      cancelPending();
      return;
    }
    if (sameOrder(next, pendingOrder.current)) {
      return;
    }
    pendingOrder.current = next;
    if (settleTimer.current) {
      clearTimeout(settleTimer.current);
    }
    settleTimer.current = setTimeout(applyPending, REORDER_SETTLE_MS);
  };

  /** A drop onto a target outside the grid (a sidebar label, a collection) owns the gesture. */
  const handOff = (active: DragSession, point: Point | null): boolean => {
    const target = point ? dropTargetAt(point.x, point.y) : null;
    if (!target) {
      return false;
    }
    const ids = active.startOrder.filter((id) => active.ids.has(id));
    target.dispatchEvent(new CustomEvent<NoteDropDetail>(NOTE_DROP_EVENT, { detail: { noteIds: ids }, bubbles: true }));
    return true;
  };

  const finishDrag = (event: DragEndEvent | null): void => {
    if (settleTimer.current) {
      applyPending();
    }
    const active = draggingRef.current;
    const point = lastPointer.current;
    lastPointer.current = null;
    pointerStart.current = null;
    hoverTarget.current?.removeAttribute("data-drop-hover");
    hoverTarget.current = null;
    clickGuardUntil.current = Date.now() + CLICK_GUARD_MS;
    document.body.style.cursor = "";
    if (!active) {
      return;
    }

    const final = orderRef.current;
    const accepted = event !== null && handOff(active, point);
    const keep =
      event !== null && changedOrder.current && !accepted && canReorder && sameMembers(active.startOrder, final) && !sameOrder(active.startOrder, final);
    setDragging(null);
    if (keep) {
      onReorder([...final]);
    }
    setDragOrder(null);
    const stationary = !moved.current;
    changedOrder.current = false;
    if (event && stationary && isTouch(event)) {
      onLongPress?.(active.id);
    }
  };

  const guardClick = useCallback(() => {
    clickGuardUntil.current = Date.now() + CLICK_GUARD_MS;
  }, []);

  const onClickCapture = (event: MouseEvent): void => {
    if (Date.now() < clickGuardUntil.current) {
      event.stopPropagation();
      event.preventDefault();
    }
  };

  return {
    sensors,
    dragging,
    dragOrder,
    onDragStart,
    onDragMove,
    onDragEnd: finishDrag,
    onDragCancel: () => finishDrag(null),
    guardClick,
    onClickCapture,
  };
}

function activatorPoint(activator: Event): Point | null {
  const event = activator as PointerEvent | TouchEvent | MouseEvent;
  const point = "touches" in event ? event.touches[0] : event;
  return point ? { x: point.clientX, y: point.clientY } : null;
}

function isTouch(event: DragEndEvent): boolean {
  return typeof TouchEvent !== "undefined" && event.activatorEvent instanceof TouchEvent;
}
