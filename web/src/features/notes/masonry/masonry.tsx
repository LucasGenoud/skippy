"use client";

import { useEffect, useLayoutEffect, useMemo, useRef, useState, type ReactNode } from "react";
import { DndContext, DragOverlay } from "@dnd-kit/core";
import { motion, useReducedMotion, type Transition } from "motion/react";
import { cn } from "cn";
import { DURATION, EASE, TRANSITION } from "@/lib/theme/motion";
import { cardsToMount, ESTIMATED_CARD_HEIGHT, mergeDuringDrag, packMasonry, sameSet, type MasonryLayout, type MasonrySlot } from "./layout";
import { useMasonryDrag, type DragSession } from "./drag";
import { seededHeights, useCardHeights } from "./measure";
import { LeavingTile, SNAP, Tile } from "./tile";
import { useViewportBounds } from "./viewport";

// A masonry grid where every layout change animates (`widgets/masonry.dart`).
// Positions are computed in JS (layout.ts) and applied as transforms,
// gliding on a spring that keeps its speed when retargeted mid-flight. Cards
// measure themselves through one shared ResizeObserver (measure.ts);
// only cards near the viewport are mounted, the ones on screen at once and the
// margin around it a few a frame (see `cardsToMount`). Dragging a card flows
// the others around the pointer (drag.ts).

/** Before the grid knows where the screen is: the first cards that could be on it. */
const FIRST_SCREEN_CARDS = 20;

export interface MasonryProps {
  /** Ids in display order. */
  ids: readonly string[];
  spans: ReadonlyMap<string, number>;
  columns: number;
  spacing?: number;
  /** Start the main grid after the pinned cards in the same entrance. */
  entranceOffset?: number;
  renderCard: (id: string) => ReactNode;
  /** Cards already being moved or faded by the parent across sections. */
  handoffIds?: ReadonlySet<string>;
  /** Whether cards can be lifted at all (custom order, selection, or trash). */
  dragEnabled: boolean;
  /** When set, only these can start a drag (selection mode). */
  draggableIds: ReadonlySet<string> | null;
  /** Selected cards that move together. */
  groupIds: ReadonlySet<string>;
  /** Whether a reorder inside the grid is persisted. */
  canReorder: boolean;
  onReorder: (ordered: string[]) => void;
  /** A touch hold released in place (or a long press where nothing drags). */
  onLongPress?: (id: string) => void;
  /** Painted above its neighbours (a card being swiped). */
  raisedId: string | null;
  /** Shown on the lifted card when it carries several. */
  dragLabel?: string;
  /** The element the grid scrolls in; the window when absent. */
  scrollRoot?: { readonly current: HTMLElement | null } | null;
}

interface Departing {
  readonly slot: MasonrySlot;
  readonly height: number;
}

export function Masonry({
  ids,
  spans,
  columns,
  spacing = 8,
  entranceOffset = 0,
  renderCard,
  handoffIds,
  dragEnabled,
  draggableIds,
  groupIds,
  canReorder,
  onReorder,
  onLongPress,
  raisedId,
  dragLabel,
  scrollRoot,
}: MasonryProps) {
  const reduced = useReducedMotion() ?? false;
  const containerRef = useRef<HTMLDivElement | null>(null);
  const { width, sized } = useGridWidth(containerRef);
  const { opening, openingRef } = useOpening();
  const [mounted, setMounted] = useState<ReadonlySet<string>>(() => new Set());
  // Advances once a frame while the margin still has cards to build.
  const [frame, setFrame] = useState(0);
  const spentFrame = useRef(-1);
  const visibleRef = useRef<ReadonlySet<string>>(new Set());
  // Slots as last drawn, for cards that leave.
  const lastSlots = useRef<ReadonlyMap<string, MasonrySlot>>(new Map());
  const [departing, setDeparting] = useState<ReadonlyMap<string, Departing>>(new Map());
  const [arriving, setArriving] = useState<ReadonlySet<string>>(new Set());
  const arrivingRef = useRef<ReadonlySet<string>>(arriving);
  const [mountOrder] = useState<ReadonlyMap<string, number>>(() => new Map(ids.map((id, i) => [id, entranceOffset + i])));
  const previousIds = useRef<readonly string[]>(ids);
  // Mirrors for event handlers and frame callbacks, synced after each render.
  const layoutRef = useRef<MasonryLayout | null>(null);
  const draggingRef = useRef<DragSession | null>(null);
  const orderRef = useRef<readonly string[]>(ids);

  const { measured, heightsRef, measureSnap, observeCard } = useCardHeights({ opening: openingRef, arriving: arrivingRef, dragging: draggingRef });
  const drag = useMasonryDrag({ containerRef, layoutRef, orderRef, heightsRef, draggingRef, groupIds, canReorder, onReorder, onLongPress });
  const { dragging, dragOrder } = drag;

  const order = useMemo(() => (dragOrder ? mergeDuringDrag(dragOrder, ids) : [...ids]), [dragOrder, ids]);

  // Geometry changes (resize, column count) place cards at once rather than
  // gliding them across; two frames later moves glide again.
  const geometry = `${width}:${columns}`;
  const settledGeometry = useSettled(geometry);
  const snap = settledGeometry !== geometry || measureSnap;

  const heights = useMemo(() => seededHeights({ order, spans, columns, spacing, width, measured }), [order, spans, columns, spacing, width, measured]);
  const layout = useMemo(() => packMasonry({ order, spans, heights, columns, spacing, width }), [order, spans, heights, columns, spacing, width]);

  // Arrivals and departures, before the caches forget the leavers.
  useLayoutEffect(() => {
    const previous = previousIds.current;
    previousIds.current = ids;
    if (previous === ids) {
      return;
    }
    const incoming = new Set(ids);
    const before = new Set(previous);
    const arrived = ids.filter((id) => !before.has(id));
    const left = previous.filter((id) => !incoming.has(id));
    if (arrived.length > 0 && !openingRef.current) {
      setArriving(new Set(arrived));
    }
    if (left.length === 0 && arrived.length === 0) {
      return;
    }
    setDeparting((current) => {
      const next = new Map(current);
      for (const id of arrived) {
        next.delete(id);
      }
      // Mid-drag the drag owns every position; leavers just go.
      if (dragging) {
        return next;
      }
      const prior = lastSlots.current;
      for (const id of left) {
        const slot = prior.get(id);
        if (slot && !handoffIds?.has(id) && visibleRef.current.has(id)) {
          next.set(id, { slot, height: heightsRef.current.get(id) ?? ESTIMATED_CARD_HEIGHT });
        }
      }
      return next;
    });
  }, [ids, dragging, handoffIds, openingRef, heightsRef]);

  useLayoutEffect(() => {
    lastSlots.current = layout.slots;
    layoutRef.current = layout;
  }, [layout]);
  useLayoutEffect(() => {
    orderRef.current = order;
  }, [order]);
  useLayoutEffect(() => {
    arrivingRef.current = arriving;
  }, [arriving]);

  const bounds = useViewportBounds(containerRef, scrollRoot, layout.totalHeight);

  // The cards to build: everything on screen now, the margin three a frame.
  // Runs before paint, so a card scrolled into view is never a frame late.
  useLayoutEffect(() => {
    if (!bounds) {
      return;
    }
    const budget = spentFrame.current === frame ? 0 : undefined;
    spentFrame.current = frame;
    const next = cardsToMount({ order, layout, heights, mounted, ...bounds, budget });
    for (const id of dragging?.ids ?? []) {
      next.ids.add(id);
    }
    if (!sameSet(next.ids, mounted)) {
      setMounted(next.ids);
    }
    if (!next.pending) {
      return;
    }
    const id = requestAnimationFrame(() => setFrame((f) => f + 1));
    return () => cancelAnimationFrame(id);
  }, [bounds, order, layout, heights, mounted, frame, dragging]);

  const visible = useMemo(() => (bounds ? mounted : new Set(order.slice(0, FIRST_SCREEN_CARDS))), [bounds, order, mounted]);
  useLayoutEffect(() => {
    visibleRef.current = visible;
  }, [visible]);

  const activeId = dragging?.id ?? null;
  const activeSlot = activeId ? layout.slots.get(activeId) : undefined;

  // One element per card for as long as the order holds, so a re-pack (a
  // card growing, a neighbour arriving) only re-renders the tiles that move.
  const cards = useMemo(() => new Map(order.map((id) => [id, renderCard(id)])), [order, renderCard]);

  const spring: Transition = reduced || snap ? SNAP : TRANSITION.spring;
  const rendered = sized ? order.filter((id) => visible.has(id) && layout.slots.has(id)) : [];
  // Leaving cards paint first, so cards gliding into their gap pass over them; a raised card paints last.
  const raised = raisedId && rendered.includes(raisedId) ? raisedId : null;
  const tiles = raised ? [...rendered.filter((id) => id !== raised), raised] : rendered;
  const canDrag = (id: string): boolean => dragEnabled && (draggableIds === null || draggableIds.has(id));
  const forget = (id: string): void =>
    setDeparting((current) => {
      const next = new Map(current);
      next.delete(id);
      return next;
    });

  return (
    <DndContext
      sensors={drag.sensors}
      onDragStart={drag.onDragStart}
      onDragMove={drag.onDragMove}
      onDragEnd={drag.onDragEnd}
      onDragCancel={drag.onDragCancel}
      autoScroll={{ threshold: { x: 0, y: 0.15 } }}
    >
      <div
        ref={containerRef}
        className={cn("relative", !snap && !reduced && "transition-[height] duration-240 ease-emphasized")}
        style={{ height: layout.totalHeight }}
        onClickCapture={drag.onClickCapture}
      >
        {[...departing.entries()].map(([id, gone]) => (
          <LeavingTile key={id} slot={gone.slot} reduced={reduced} onGone={() => forget(id)}>
            {renderCard(id)}
          </LeavingTile>
        ))}
        {tiles.map((id) => (
          <Tile
            key={id}
            id={id}
            slot={layout.slots.get(id)!}
            transition={spring}
            arriving={arriving.has(id) && !handoffIds?.has(id)}
            staggerIndex={opening && !handoffIds?.has(id) ? (mountOrder.get(id) ?? null) : null}
            reduced={reduced}
            ghost={dragging?.ids.has(id) ?? false}
            dragDisabled={!canDrag(id)}
            longPressOnly={Boolean(onLongPress) && !canDrag(id)}
            raised={id === raised}
            observeCard={observeCard}
            onLongPress={onLongPress}
            guardClick={drag.guardClick}
          >
            {cards.get(id) ?? renderCard(id)}
          </Tile>
        ))}
      </div>
      <DragOverlay dropAnimation={reduced ? null : { duration: DURATION.base, easing: `cubic-bezier(${EASE.emphasized.join(",")})` }} zIndex={60}>
        {activeId && activeSlot ? (
          <motion.div
            className="pointer-events-none relative rounded-md shadow-raised"
            style={{ width: activeSlot.width }}
            initial={{ scale: 1, opacity: 1 }}
            animate={{ scale: 1.04, opacity: 0.84 }}
            transition={TRANSITION.fast}
          >
            {renderCard(activeId)}
            {dragLabel ? (
              <span className="absolute right-2 bottom-2 rounded-md bg-primary-container px-2.5 py-1.5 text-sm font-medium text-on-primary-container shadow-card">
                {dragLabel}
              </span>
            ) : null}
          </motion.div>
        ) : null}
      </DragOverlay>
    </DndContext>
  );
}

/**
 * The grid's width. Cards mount only once it has been read (before the first
 * paint), so none is first placed for a zero-width grid and then moved.
 */
function useGridWidth(ref: { readonly current: HTMLElement | null }): { width: number; sized: boolean } {
  const [width, setWidth] = useState(0);
  const [sized, setSized] = useState(false);
  useLayoutEffect(() => {
    const element = ref.current;
    if (!element) {
      return;
    }
    setWidth(element.getBoundingClientRect().width);
    setSized(true);
    if (typeof ResizeObserver === "undefined") {
      return;
    }
    const observer = new ResizeObserver(([entry]) => setWidth(entry?.contentRect.width ?? 0));
    observer.observe(element);
    return () => observer.disconnect();
  }, [ref]);
  return { width, sized };
}

/** True for the grid's first two frames: its guesses are corrected without glides; after that a change is a move. */
function useOpening(): { opening: boolean; openingRef: { readonly current: boolean } } {
  const [opening, setOpening] = useState(true);
  const openingRef = useRef(true);
  useEffect(() => {
    const frame = requestAnimationFrame(() =>
      requestAnimationFrame(() => {
        openingRef.current = false;
        setOpening(false);
      }),
    );
    return () => cancelAnimationFrame(frame);
  }, []);
  return { opening, openingRef };
}

/** [value] two frames after it last changed. */
function useSettled(value: string): string | null {
  const [settled, setSettled] = useState<string | null>(null);
  useEffect(() => {
    let inner = 0;
    const outer = requestAnimationFrame(() => {
      inner = requestAnimationFrame(() => setSettled(value));
    });
    return () => {
      cancelAnimationFrame(outer);
      cancelAnimationFrame(inner);
    };
  }, [value]);
  return settled;
}
