"use client";

import type { ReactNode } from "react";
import { PresenceContext } from "motion/react";

/**
 * Lets the motion inside play its entrance when it mounts. An
 * `AnimatePresence initial={false}` above (a list opened with its rows, an
 * editor opened with its note) otherwise makes every descendant mounted
 * later skip straight to its last frame: a celebration would be over before
 * it began.
 */
export function PlaysOnMount({ children }: { children: ReactNode }) {
  return <PresenceContext.Provider value={null}>{children}</PresenceContext.Provider>;
}
