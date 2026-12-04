"use client";

import { useCallback, useRef, useState, type RefObject } from "react";
import { flushSync } from "react-dom";

// Card heights for the grid. Every card reports to one ResizeObserver whose
// callback runs after layout and before paint, so committing there
// (flushSync) means a frame drawn from guessed heights, with cards
// overlapping, never reaches the screen.

interface Size {
  readonly width: number;
  readonly height: number;
}

/** Card heights remembered across grids, so a grid built again lays out right at once. */
const knownHeights = new Map<string, Size>();

/** What the grid is doing, read when a measurement lands. */
export interface MeasureContext {
  readonly opening: RefObject<boolean>;
  readonly arriving: RefObject<ReadonlySet<string>>;
  readonly dragging: RefObject<unknown>;
}

export interface CardHeights {
  /** Heights the observer reported, by card id. */
  readonly measured: ReadonlyMap<string, number>;
  /** The same, current inside handlers and frame callbacks. */
  readonly heightsRef: RefObject<ReadonlyMap<string, number>>;
  /** True for the two frames after a measurement that corrects a guess. */
  readonly measureSnap: boolean;
  /** Reports a card's size to the observer; returns the unsubscribe. */
  readonly observeCard: (element: Element, id: string) => () => void;
}

export function useCardHeights(context: MeasureContext): CardHeights {
  const [measured, setMeasured] = useState<ReadonlyMap<string, number>>(() => new Map());
  const heightsRef = useRef<ReadonlyMap<string, number>>(measured);
  const [measureSnap, setMeasureSnap] = useState(false);
  const cardIds = useRef(new WeakMap<Element, string>());
  const observer = useRef<ResizeObserver | null>(null);
  const { opening, arriving, dragging } = context;

  const onCardsResized = useCallback(
    (entries: ResizeObserverEntry[]) => {
      const current = heightsRef.current;
      const changed = changedHeights(entries, cardIds.current, current);
      if (changed.size === 0) {
        return;
      }

      // A first measurement corrects a guess rather than moving a card: while
      // the grid opens, and for cards built ahead of the scroll, which nobody
      // has seen. Gliding those would start a spring on every card below
      // them, every frame of a scroll. A card arriving in a grid already
      // shown is a move: its neighbours glide out of its way.
      const ids = [...changed.keys()];
      const firstOnly = ids.every((id) => !current.has(id) && !arriving.current.has(id));
      const firstWhileOpening = ids.some((id) => !current.has(id)) && opening.current;
      const snap = (firstOnly || firstWhileOpening) && !dragging.current;

      const next = new Map([...current, ...changed]);
      heightsRef.current = next;
      flushSync(() => {
        if (snap) {
          setMeasureSnap(true);
        }
        setMeasured(next);
      });
      if (snap) {
        requestAnimationFrame(() => requestAnimationFrame(() => setMeasureSnap(false)));
      }
    },
    [opening, arriving, dragging],
  );

  // Each card unobserves itself on unmount, so the observer needs no teardown
  // of its own: one with nothing left to watch is collected with the grid.
  const observeCard = useCallback(
    (element: Element, id: string): (() => void) => {
      if (typeof ResizeObserver === "undefined") {
        return () => undefined;
      }
      observer.current ??= new ResizeObserver(onCardsResized);
      const watching = observer.current;
      cardIds.current.set(element, id);
      watching.observe(element);
      return () => {
        watching.unobserve(element);
        cardIds.current.delete(element);
      };
    },
    [onCardsResized],
  );

  return { measured, heightsRef, measureSnap, observeCard };
}

/** Heights in [entries] that differ from [current]; records every size seen in `knownHeights`. */
function changedHeights(entries: readonly ResizeObserverEntry[], ids: WeakMap<Element, string>, current: ReadonlyMap<string, number>): Map<string, number> {
  const changed = new Map<string, number>();
  for (const entry of entries) {
    const id = ids.get(entry.target);
    const box = entry.borderBoxSize?.[0];
    const size = { width: box ? box.inlineSize : entry.contentRect.width, height: box ? box.blockSize : entry.contentRect.height };
    if (id === undefined || size.height <= 0) {
      continue;
    }
    knownHeights.set(id, size);
    if (current.get(id) !== size.height) {
      changed.set(id, size.height);
    }
  }
  return changed;
}

export interface SeedInput {
  readonly order: readonly string[];
  readonly spans: ReadonlyMap<string, number>;
  readonly columns: number;
  readonly spacing: number;
  readonly width: number;
  readonly measured: ReadonlyMap<string, number>;
}

/** [measured], plus heights earlier grids recorded for these cards at the width they get here. */
export function seededHeights({ order, spans, columns, spacing, width, measured }: SeedInput): ReadonlyMap<string, number> {
  const cols = Math.max(1, columns);
  const columnWidth = (width - spacing * (cols - 1)) / cols;
  let seeded: Map<string, number> | null = null;
  for (const id of order) {
    if (measured.has(id)) {
      continue;
    }
    const span = Math.min(Math.max(1, spans.get(id) ?? 1), cols);
    const known = knownHeights.get(id);
    if (known && Math.abs(known.width - (columnWidth * span + spacing * (span - 1))) < 0.5) {
      seeded ??= new Map(measured);
      seeded.set(id, known.height);
    }
  }
  return seeded ?? measured;
}
