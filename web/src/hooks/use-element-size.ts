"use client";

import { useLayoutEffect, useState, type RefObject } from "react";

/**
 * The content width of the element behind [ref], kept current as it resizes;
 * 0 until measured.
 */
export function useElementWidth(ref: RefObject<HTMLElement | null>): number {
  const [width, setWidth] = useState(0);

  useLayoutEffect(() => {
    const element = ref.current;
    if (!element) {
      return;
    }
    setWidth(element.clientWidth);
    if (typeof ResizeObserver === "undefined") {
      return;
    }
    const observer = new ResizeObserver(([entry]) => setWidth(entry?.contentRect.width ?? 0));
    observer.observe(element);
    return () => observer.disconnect();
  }, [ref]);

  return width;
}

/** The border-box height of the element behind [ref], or "auto" until measured. */
export function useElementHeight(ref: RefObject<HTMLElement | null>): number | "auto" {
  const [height, setHeight] = useState<number | "auto">("auto");

  useLayoutEffect(() => {
    const element = ref.current;
    if (!element || typeof ResizeObserver === "undefined") {
      return;
    }
    const observer = new ResizeObserver(() => setHeight(element.offsetHeight));
    observer.observe(element);
    return () => observer.disconnect();
  }, [ref]);

  return height;
}
