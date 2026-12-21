import type { Transition } from "motion/react";
import { DURATION, EASE, TRANSITION, transitionFor } from "@/lib/theme/motion";
import { COLUMN_WIDTH } from "./board-column";

/**
 * The opening cascade (Flutter `StaggeredEntrance` from the end): each slot
 * slides in from a tenth of a column to the right as it fades in, one
 * stagger after the slot before it.
 */
export const SLIDE_PX = COLUMN_WIDTH / 10;
const STAGGER_MS = 28;
const STAGGER_CAP_MS = 200;
const MS_PER_S = 1000;

function slideDelay(index: number): number {
  return Math.min(index * STAGGER_MS, STAGGER_CAP_MS) / MS_PER_S;
}

/** Motion props that play the opening cascade for the slot at [index]. */
export function slideIn(index: number, reduced: boolean | null) {
  return {
    initial: { opacity: 0, x: SLIDE_PX },
    animate: { opacity: 1, x: 0 },
    transition: transitionFor(slideTransition(index), reduced),
  };
}

export function slideTransition(index: number): Transition {
  const delay = slideDelay(index);
  return {
    x: { ...TRANSITION.base, delay },
    opacity: { duration: DURATION.base / MS_PER_S, ease: [...EASE.standard], delay },
  };
}
