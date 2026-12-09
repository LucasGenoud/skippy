"use client";

import { useSyncExternalStore } from "react";
import { useMinWidth } from "@/hooks/use-media-query";

/** Where the top bar names the view instead of collapsing into one search pill. */
export const TITLED_BAR_MIN_WIDTH = 650;

/** Whether the top bar has room to title the view; titled where it cannot tell (tests). */
export const useTitledBar = (): boolean => useMinWidth(TITLED_BAR_MIN_WIDTH, true);

const noSubscription = () => () => undefined;

/** The platform string shortcut hints are worded for ("Cmd" or "Ctrl"). */
export function usePlatformName(): string {
  return useSyncExternalStore(
    noSubscription,
    () => navigator.platform || navigator.userAgent,
    () => "",
  );
}
