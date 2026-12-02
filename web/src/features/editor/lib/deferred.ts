"use client";

import { startTransition, useEffect, useState } from "react";
import { useReducedMotion } from "motion/react";

// Keeping the editor's first frame light (`DeferredBuild`). Opening a note
// starts a morph, and whatever is built in the frame that starts it delays the
// whole animation. Parts that are not visible yet, or that sit in a slot of
// fixed size, are built a few frames later instead, as a transition React may
// interrupt, so the work lands between animation frames rather than on one.
// With reduced motion the editor is visible at once, so nothing waits.

/** True once [frames] animation frames have passed since the caller mounted. */
export function useAfterFrames(frames: number): boolean {
  const reduced = useReducedMotion() ?? false;
  const [ready, setReady] = useState(false);
  useEffect(() => {
    if (ready || reduced) {
      return;
    }
    let left = frames;
    let id = 0;
    const tick = (): void => {
      left--;
      if (left <= 0) {
        startTransition(() => setReady(true));
        return;
      }
      id = requestAnimationFrame(tick);
    };
    id = requestAnimationFrame(tick);
    return () => cancelAnimationFrame(id);
  }, [frames, ready, reduced]);
  return ready || reduced;
}

/** Rows of [rowHeight] that fill one window's height, plus a margin: what the first frame can show. */
export function rowsForOneScreen(rowHeight: number): number {
  const height = typeof window === "undefined" ? 0 : window.innerHeight;
  return Math.max(ONE_SCREEN_MIN_ROWS, Math.ceil(height / rowHeight) + 1);
}

const ONE_SCREEN_MIN_ROWS = 12;
