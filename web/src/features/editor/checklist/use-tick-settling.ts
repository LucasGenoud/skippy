"use client";

import { useEffect, useRef, useState } from "react";
import type { ChecklistItem } from "@/lib/models/note";
import { DURATION } from "@/lib/theme/motion";

type Timer = ReturnType<typeof setTimeout>;

/**
 * Rows just ticked, held where the finger left them while the checkbox pops,
 * then filed away into the checked section. Reduced motion files them at once.
 */
export function useTickSettling(reduced: boolean): { settling: ReadonlySet<string>; settle: (item: ChecklistItem) => void } {
  const [settling, setSettling] = useState<ReadonlySet<string>>(() => new Set());
  const timers = useRef(new Map<string, Timer>());

  useEffect(() => {
    const pending = timers.current;
    return () => pending.forEach((t) => clearTimeout(t));
  }, []);

  const release = (id: string): void =>
    setSettling((s) => {
      if (!s.has(id)) {
        return s;
      }
      const next = new Set(s);
      next.delete(id);
      return next;
    });

  /** Call as [item] toggles, with its state before the toggle. */
  const settle = (item: ChecklistItem): void => {
    const timer = timers.current.get(item.id);
    if (timer !== undefined) {
      clearTimeout(timer);
      timers.current.delete(item.id);
    }
    if (item.done || reduced) {
      release(item.id);
      return;
    }
    setSettling((s) => new Set(s).add(item.id));
    timers.current.set(
      item.id,
      setTimeout(() => {
        timers.current.delete(item.id);
        release(item.id);
      }, DURATION.slow),
    );
  };

  return { settling, settle };
}

/** A key for each all-done burst while it plays; null when none is. */
export function useCelebration(): { celebration: number | null; celebrate: () => void; finish: () => void } {
  const [celebration, setCelebration] = useState<number | null>(null);
  const count = useRef(0);
  const celebrate = (): void => {
    count.current += 1;
    setCelebration(count.current);
  };
  return { celebration, celebrate, finish: () => setCelebration(null) };
}
