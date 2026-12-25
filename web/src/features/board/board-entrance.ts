import type { Transition } from "motion/react";
import { DURATION, EASE, TRANSITION, transitionFor } from "@/lib/theme/motion";

/**
 * The opening cascade (Flutter `StaggeredEntrance` from below): each
 * slot rises a tenth of its height into place as it fades in, one stagger
 * after the slot before it.
 */
export const RISE = "10%";
const STAGGER_MS = 28;
const STAGGER_CAP_MS = 200;
const MS_PER_S = 1000;

function riseDelay(index: number): number {
  return Math.min(index * STAGGER_MS, STAGGER_CAP_MS) / MS_PER_S;
}

/** Motion props that play the opening cascade for the slot at [index]. */
export function riseIn(index: number, reduced: boolean | null) {
  return {
    initial: { opacity: 0, y: RISE },
    animate: { opacity: 1, y: 0 },
    transition: transitionFor(riseTransition(index), reduced),
  };
}

export function riseTransition(index: number): Transition {
  const delay = riseDelay(index);
  return {
    y: { ...TRANSITION.base, delay },
    opacity: { duration: DURATION.base / MS_PER_S, ease: [...EASE.standard], delay },
  };
}
