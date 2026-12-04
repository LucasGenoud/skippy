"use client";

import { useSyncExternalStore } from "react";

// Media-query answers as subscriptions. A component re-renders only when its
// answer flips, so a window drag rebuilds nothing between breakpoints
// (`ScreenWidth.isAtLeast`).

/** Where the sidebar docks, the board lays columns side by side, and dialogs centre (`kWideBreakpoint`). */
export const WIDE_MIN_WIDTH = 600;

/** Wide enough for an index and its page side by side (settings, collections). */
export const SPLIT_MIN_WIDTH = 840;

export const WIDE_QUERY = minWidthQuery(WIDE_MIN_WIDTH);
export const SPLIT_QUERY = minWidthQuery(SPLIT_MIN_WIDTH);

/** A mouse or trackpad: hover rows of actions, focus fields on open. */
export const FINE_POINTER_QUERY = "(hover: hover) and (pointer: fine)";

/** A finger: swipe to archive, long press to select (`isTouchPrimaryPlatform`). */
export const TOUCH_QUERY = "(hover: none) and (pointer: coarse)";

type Subscribe = (onChange: () => void) => () => void;

const noopUnsubscribe = (): void => {};

// One subscribe function per query, so useSyncExternalStore never resubscribes
// on a re-render.
const subscribers = new Map<string, Subscribe>();

function mediaList(query: string): MediaQueryList | null {
  if (typeof window === "undefined" || typeof window.matchMedia !== "function") {
    return null;
  }
  return window.matchMedia(query);
}

function subscriberFor(query: string): Subscribe {
  let found = subscribers.get(query);
  if (!found) {
    found = (onChange) => {
      const list = mediaList(query);
      if (!list) {
        return noopUnsubscribe;
      }
      list.addEventListener("change", onChange);
      return () => list.removeEventListener("change", onChange);
    };
    subscribers.set(query, found);
  }
  return found;
}

export function minWidthQuery(px: number): string {
  return `(min-width: ${px}px)`;
}

/**
 * Whether [query] matches now, for event handlers. [fallback] answers where
 * the browser cannot tell (no `matchMedia`, as in tests).
 */
export function mediaMatches(query: string, fallback = false): boolean {
  return mediaList(query)?.matches ?? fallback;
}

/** Whether [query] matches, kept current. */
export function useMediaQuery(query: string, fallback = false): boolean {
  return useSyncExternalStore(
    subscriberFor(query),
    () => mediaMatches(query, fallback),
    () => fallback,
  );
}

/** Whether the window is at least [px] wide. */
export function useMinWidth(px: number, fallback = false): boolean {
  return useMediaQuery(minWidthQuery(px), fallback);
}

/** Whether the shell is wide enough to dock the sidebar; wide where it cannot tell. */
export function useWide(): boolean {
  return useMinWidth(WIDE_MIN_WIDTH, true);
}

/** Whether the primary pointer is a finger. */
export function useTouchPrimary(): boolean {
  return useMediaQuery(TOUCH_QUERY);
}
