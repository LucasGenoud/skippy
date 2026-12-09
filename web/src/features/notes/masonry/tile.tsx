"use client";

import { memo, useContext, useEffect, useLayoutEffect, useRef, useState, type ReactNode } from "react";
import { useDraggable } from "@dnd-kit/core";
import { animate, motion, useMotionValue, type Transition } from "motion/react";
import { cn } from "cn";
import { DURATION, EASE, TRANSITION } from "@/lib/theme/motion";
import { type MasonrySlot } from "./layout";
import { CardHandoffContext } from "./handoff";

/** Long press that selects on touch where no drag is offered. */
const LONG_PRESS_MS = 450;
const LONG_PRESS_SLOP = 8;
/** Opening grids cascade in, offset per card, capped. */
const STAGGER_MS = 24;
const STAGGER_CAP_MS = 168;
const HIDDEN_SCALE = 0.95;
/** How far each card rises into its slot. */
const ENTRANCE_SHIFT_Y = 10;
const GHOST_OPACITY = 0.3;
/** How long a card handed over from another grid paints above the rest. */
const FLIGHT_MS = DURATION.slow * 2;
/** Geometry changes and reduced motion place cards outright. */
export const SNAP: Transition = { duration: 0 };

interface TileProps {
  id: string;
  slot: MasonrySlot;
  transition: Transition;
  arriving: boolean;
  staggerIndex: number | null;
  reduced: boolean;
  ghost: boolean;
  dragDisabled: boolean;
  longPressOnly: boolean;
  raised: boolean;
  /** Reports the card's size to the grid's observer; returns the unsubscribe. */
  observeCard: (element: Element, id: string) => () => void;
  onLongPress?: (id: string) => void;
  guardClick: () => void;
  children: ReactNode;
}

/** Tiles compare their slot by value: every pack makes new slot objects. */
function tilePropsEqual(a: TileProps, b: TileProps): boolean {
  for (const key of Object.keys(b) as (keyof TileProps)[]) {
    if (key === "slot") {
      if (a.slot.x !== b.slot.x || a.slot.y !== b.slot.y || a.slot.width !== b.slot.width) {
        return false;
      }
    } else if (!Object.is(a[key], b[key])) {
      return false;
    }
  }
  return true;
}

/** One card at its slot: glides on a spring, fades in when it joins a grid already shown. */
export const Tile = memo(function Tile({
  id,
  slot,
  transition,
  arriving,
  staggerIndex,
  reduced,
  ghost,
  dragDisabled,
  longPressOnly,
  raised,
  observeCard,
  onLongPress,
  guardClick,
  children,
}: TileProps) {
  const { setNodeRef, listeners } = useDraggable({ id, disabled: dragDisabled });
  const measureRef = useRef<HTMLDivElement | null>(null);
  const press = useRef<{ x: number; y: number; timer: ReturnType<typeof setTimeout> } | null>(null);

  useLayoutEffect(() => {
    const element = measureRef.current;
    return element ? observeCard(element, id) : undefined;
  }, [id, observeCard]);

  // The card's place. A snap (opening, resize, column change) jumps the values
  // and writes them before the next paint; motion's own render would land a
  // frame later and show the cards in their old places for that frame. Any
  // other move glides, keeping its speed when retargeted mid-flight.
  const placeRef = useRef<HTMLDivElement | null>(null);
  const x = useMotionValue(slot.x);
  const y = useMotionValue(slot.y);
  // A card handed over from another grid flies from where it was; a snap
  // meanwhile (its new grid measuring it) retargets the flight, not the card.
  const handoff = useContext(CardHandoffContext);
  const flyingRef = useRef(false);
  const [flying, setFlying] = useState(false);
  useLayoutEffect(() => {
    if (transition === SNAP && !flyingRef.current) {
      x.jump(slot.x);
      y.jump(slot.y);
      if (placeRef.current) {
        placeRef.current.style.transform = `translateX(${slot.x}px) translateY(${slot.y}px)`;
      }
      return;
    }
    // A card just built is already in place: no animation to start.
    if (x.get() === slot.x && y.get() === slot.y && !x.isAnimating() && !y.isAnimating()) {
      return;
    }
    const glide = flyingRef.current ? TRANSITION.spring : transition;
    animate(x, slot.x, glide);
    animate(y, slot.y, glide);
  }, [x, y, slot.x, slot.y, transition]);

  useLayoutEffect(() => {
    const from = handoff?.claim(id);
    const place = placeRef.current;
    const grid = place?.parentElement;
    if (!from || !place || !grid || reduced) {
      return;
    }
    const origin = grid.getBoundingClientRect();
    const startX = from.left - origin.left;
    const startY = from.top - origin.top;
    x.jump(startX);
    y.jump(startY);
    place.style.transform = `translateX(${startX}px) translateY(${startY}px)`;
    flyingRef.current = true;
    setFlying(true);
    animate(x, slot.x, TRANSITION.spring);
    animate(y, slot.y, TRANSITION.spring);
    const landed = setTimeout(() => {
      flyingRef.current = false;
      setFlying(false);
    }, FLIGHT_MS);
    return () => clearTimeout(landed);
    // Claimed once, as the tile mounts.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const entering = (arriving || staggerIndex !== null) && !reduced;
  const delay = staggerIndex !== null ? Math.min(staggerIndex * STAGGER_MS, STAGGER_CAP_MS) / 1000 : 0;
  const slide: Transition = staggerIndex !== null ? { ...TRANSITION.fast, ease: [...EASE.emphasized], delay } : TRANSITION.base;

  const cancelPress = (): void => {
    if (press.current) {
      clearTimeout(press.current.timer);
      press.current = null;
    }
  };

  return (
    // The outer layer only places the card, so a corrected height snaps or
    // glides with the grid; the inner one plays the fade and rise
    // and never drags the card's position along with it.
    <motion.div ref={placeRef} className="absolute top-0 left-0" style={{ width: slot.width, zIndex: flying ? 3 : raised ? 2 : 1, x, y }}>
      <motion.div
        ref={measureRef}
        initial={entering ? { y: ENTRANCE_SHIFT_Y, opacity: 0 } : false}
        animate={{ y: 0, opacity: ghost ? GHOST_OPACITY : 1 }}
        transition={{
          y: slide,
          opacity: { ...(ghost || staggerIndex !== null ? TRANSITION.fast : TRANSITION.base), delay },
        }}
      >
        <div
          ref={setNodeRef}
          {...(dragDisabled ? {} : listeners)}
          className={cn((longPressOnly || !dragDisabled) && "touch-pan-y")}
          onPointerDown={(event) => {
            if (!dragDisabled) {
              listeners?.onPointerDown?.(event);
            }
            if (!longPressOnly || event.pointerType !== "touch") {
              return;
            }
            const start = { x: event.clientX, y: event.clientY };
            press.current = {
              ...start,
              timer: setTimeout(() => {
                press.current = null;
                guardClick();
                onLongPress?.(id);
              }, LONG_PRESS_MS),
            };
          }}
          onPointerMove={(event) => {
            const p = press.current;
            if (p && Math.hypot(event.clientX - p.x, event.clientY - p.y) > LONG_PRESS_SLOP) {
              cancelPress();
            }
          }}
          onPointerUp={cancelPress}
          onPointerCancel={cancelPress}
          onContextMenu={(event) => {
            // A touch hold is ours, not the browser's menu.
            if (longPressOnly || !dragDisabled) {
              if ((event.nativeEvent as PointerEvent).pointerType === "touch") {
                event.preventDefault();
              }
            }
          }}
        >
          {children}
        </div>
      </motion.div>
    </motion.div>
  );
}, tilePropsEqual);

/** A card that left the grid, fading where it last stood while the rest closes the gap. */
export function LeavingTile({ slot, reduced, onGone, children }: { slot: MasonrySlot; reduced: boolean; onGone: () => void; children: ReactNode }) {
  useEffect(() => {
    if (reduced) {
      onGone();
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [reduced]);
  return (
    <motion.div
      aria-hidden
      className="pointer-events-none absolute top-0 left-0"
      style={{ width: slot.width, zIndex: 0 }}
      initial={{ x: slot.x, y: slot.y, opacity: 1, scale: 1 }}
      animate={{ x: slot.x, y: slot.y, opacity: 0, scale: HIDDEN_SCALE }}
      transition={TRANSITION.fast}
      onAnimationComplete={onGone}
    >
      {children}
    </motion.div>
  );
}
