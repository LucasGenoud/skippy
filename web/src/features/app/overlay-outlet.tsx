"use client";

import { useCallback, useEffect, useMemo, useRef, useState, type ReactNode } from "react";
import { OverlayPresenceProvider, type OverlayPresenceSlot } from "@/components/common/overlay-presence";
import { EXIT_TIMEOUT_MS } from "@/lib/theme/motion";

// The slot `/n/<id>` and `/n/<id>/history` render into. An overlay the route
// has left stays mounted, told it is no longer present, until it releases
// itself (see components/common/overlay-presence.tsx), so closing with the
// browser's back button plays the same exit as the close button.

/** The overlay the route asks for: [key] names one instance. */
export interface OverlayEntry {
  readonly key: string;
  readonly node: ReactNode;
}

interface Item {
  readonly id: number;
  readonly key: string;
  readonly node: ReactNode;
  readonly present: boolean;
}

interface OutletState {
  readonly items: readonly Item[];
  readonly key: string | null;
  readonly nextId: number;
}

function routeTo(state: OutletState, entries: readonly OverlayEntry[], key: string): OutletState {
  const leaving = state.items
    .filter((item) => !entries.some((entry) => entry.key === item.key))
    .map((item) => (item.present ? { ...item, present: false } : item));
  let nextId = state.nextId;
  const active = entries.map((entry): Item => {
    const existing = state.items.find((item) => item.present && item.key === entry.key);
    return existing ?? { ...entry, id: nextId++, present: true };
  });
  // A closing overlay stays atop its parent until the reverse transition finishes.
  const pushed = active.some((item) => item.id >= state.nextId);
  return { items: pushed ? [...leaving, ...active] : [...active, ...leaving], key, nextId };
}

export function OverlayOutlet({ entry, parents = [] }: { entry: OverlayEntry | null; parents?: readonly OverlayEntry[] }) {
  const entries = entry ? [...parents, entry] : [];
  const key = JSON.stringify(entries.map((item) => item.key));
  const [state, setState] = useState(() => routeTo({ items: [], key: null, nextId: 0 }, entries, key));
  let current = state;
  if (key !== state.key) {
    current = routeTo(state, entries, key);
    setState(current);
  }

  const remove = useCallback((id: number) => {
    setState((s) => ({ ...s, items: s.items.filter((item) => item.id !== id) }));
  }, []);

  return (
    <>
      {current.items.map((item) => (
        <PresenceSlot key={item.id} id={item.id} present={item.present} covered={item.present && item.key !== entry?.key} onRemove={remove}>
          {/* The current overlay renders with fresh props; a leaving one keeps its last. */}
          {(item.present ? entries.find((entry) => entry.key === item.key)?.node : null) ?? item.node}
        </PresenceSlot>
      ))}
    </>
  );
}

const STAY = (): void => {};

function PresenceSlot({
  id,
  present,
  covered,
  onRemove,
  children,
}: {
  id: number;
  present: boolean;
  covered: boolean;
  onRemove(id: number): void;
  children: ReactNode;
}) {
  const registered = useRef(0);
  const released = useRef(false);

  const release = useCallback(() => {
    if (released.current) {
      return;
    }
    released.current = true;
    onRemove(id);
  }, [id, onRemove]);

  const register = useCallback(() => {
    registered.current += 1;
    return () => {
      registered.current -= 1;
    };
  }, []);

  useEffect(() => {
    if (present) {
      return;
    }
    // Nothing inside will report back: remove at once.
    if (registered.current === 0) {
      release();
      return;
    }
    const timer = window.setTimeout(release, EXIT_TIMEOUT_MS);
    return () => window.clearTimeout(timer);
  }, [present, release]);

  // Only the slot's leaving render hands out the real release, so an
  // overlay cannot remove itself while its route is still current.
  const value = useMemo<OverlayPresenceSlot>(
    () => ({ present, covered, safeToRemove: present ? STAY : release, register }),
    [present, covered, release, register],
  );
  return <OverlayPresenceProvider value={value}>{children}</OverlayPresenceProvider>;
}
