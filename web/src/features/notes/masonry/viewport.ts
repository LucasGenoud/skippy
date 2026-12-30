"use client";

import { useLayoutEffect, useState, type RefObject } from "react";
import type { Band } from "./layout";

/** Cards are built this far around the screen, as a share of its height. */
const VIEWPORT_MARGIN = 1;
/** Built cards stay built this far around it, so a scroll back is free. */
const KEEP_MARGIN = 1.5;

interface ViewportBounds {
  readonly viewport: Band;
  readonly near: Band;
  readonly keep: Band;
}

/**
 * Where the screen is, in grid coordinates: measured on mount (before the
 * first paint, one read for the whole grid), then on any scroll (captured at
 * the document, so a nested scroller counts), resize, and change of height
 * around the grid, once a frame. Null until measured.
 */
export function useViewportBounds(
  containerRef: RefObject<HTMLElement | null>,
  scrollRoot: { readonly current: HTMLElement | null } | null | undefined,
  totalHeight: number,
): ViewportBounds | null {
  const [bounds, setBounds] = useState<ViewportBounds | null>(null);

  useLayoutEffect(() => {
    const measure = (): void => {
      const element = containerRef.current;
      if (!element) {
        return;
      }
      const next = boundsWithin(element.getBoundingClientRect(), scrollRoot?.current?.getBoundingClientRect());
      setBounds((current) => (current && sameViewport(current.viewport, next.viewport) ? current : next));
    };

    let frameId: number | null = null;
    const onScroll = (): void => {
      if (frameId !== null) {
        return;
      }
      frameId = requestAnimationFrame(() => {
        frameId = null;
        measure();
      });
    };

    measure();
    document.addEventListener("scroll", onScroll, { capture: true, passive: true });
    window.addEventListener("resize", onScroll);
    // What sits above the grid can grow or shrink with no scroll, moving it;
    // the boxes around both then change height.
    const around = typeof ResizeObserver === "undefined" ? null : new ResizeObserver(onScroll);
    const root = scrollRoot?.current ?? null;
    for (let box = containerRef.current?.parentElement; box && box !== root; box = box.parentElement) {
      around?.observe(box);
    }
    return () => {
      around?.disconnect();
      document.removeEventListener("scroll", onScroll, { capture: true });
      window.removeEventListener("resize", onScroll);
      if (frameId !== null) {
        cancelAnimationFrame(frameId);
      }
    };
    // totalHeight: a grid that grew or shrank moved what is on screen.
  }, [containerRef, scrollRoot, totalHeight]);

  return bounds;
}

/** The screen relative to [grid]: the scroller's box ([clip]), clipped to the window. */
function boundsWithin(grid: DOMRect, clip: DOMRect | undefined): ViewportBounds {
  const clipTop = Math.max(0, clip?.top ?? 0);
  const clipBottom = Math.min(window.innerHeight, clip?.bottom ?? window.innerHeight);
  const height = clipBottom - clipTop;
  const top = clipTop - grid.top;
  const bottom = clipBottom - grid.top;
  return {
    viewport: { top, bottom },
    near: { top: top - height * VIEWPORT_MARGIN, bottom: bottom + height * VIEWPORT_MARGIN },
    keep: { top: top - height * KEEP_MARGIN, bottom: bottom + height * KEEP_MARGIN },
  };
}

function sameViewport(a: Band, b: Band): boolean {
  return Math.abs(a.top - b.top) < 1 && Math.abs(a.bottom - b.bottom) < 1;
}
