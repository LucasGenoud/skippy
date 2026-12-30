"use client";

import { useLayoutEffect, useRef, useState, type ReactNode } from "react";
import { AnimatePresence, motion, useIsPresent, useReducedMotion } from "motion/react";
import { cn } from "cn";

import { ROLL_PANE_PX, rollVariants, TRANSITION, transitionFor, type RollCustom, type RollDirection } from "@/lib/theme/motion";

/**
 * How a roll's slot is sized while the two sides cross:
 *
 *   largest   the larger side holds the slot
 *   incoming  the slot grows or shrinks to the new side over the roll, and
 *             the old side leaves within it (for a label in a chip)
 */
export type RollSizing = "largest" | "incoming";

/** Each half of a text roll travels this share of the font size, so it clears the mask. */
const TEXT_TRAVEL_EM = 0.6;

/**
 * Swaps its content by rolling it vertically rather than fading it in place
 * (`RollSwitcher`), so a new value reads as the next one, not a replacement.
 * The content changes whenever `stateKey` does.
 *
 *   up     old ↑ out, new ↑ in from below
 *   down   old ↓ out, new ↓ in from above
 *
 * Both sides share one grid cell, so the slot keeps the larger one's size
 * while they cross. `clip` masks the roll to the slot, for a line among
 * controls; a pane of content leaves it unclipped. `sizing` "incoming"
 * instead eases the slot to the new side's width, clipped to it.
 */
export function RollSwitcher({
  stateKey,
  direction,
  travel = ROLL_PANE_PX,
  clip = "none",
  sizing = "largest",
  className,
  children,
}: {
  stateKey: string | number;
  direction: RollDirection;
  /** How far each half travels: px, or a number of em as `"0.6em"`. */
  travel?: RollCustom["travel"];
  clip?: "none" | "clip";
  sizing?: RollSizing;
  className?: string;
  children: ReactNode;
}) {
  const reduced = useReducedMotion();
  const variants = rollVariants(reduced);
  const custom: RollCustom = { direction, travel };
  if (sizing === "incoming") {
    return (
      <IncomingSlot className={className}>
        <AnimatePresence initial={false} custom={custom}>
          <motion.div key={stateKey} custom={custom} variants={variants} initial="enter" animate="shown" exit="leave" className="col-start-1 row-start-1">
            <LeavesFlow>{children}</LeavesFlow>
          </motion.div>
        </AnimatePresence>
      </IncomingSlot>
    );
  }
  return (
    <div className={cn("grid", clip === "clip" && "overflow-hidden", className)}>
      <AnimatePresence initial={false} custom={custom}>
        <motion.div key={stateKey} custom={custom} variants={variants} initial="enter" animate="shown" exit="leave" className="col-start-1 row-start-1 min-w-0">
          {children}
        </motion.div>
      </AnimatePresence>
    </div>
  );
}

/**
 * A clipping slot whose width eases to its content's: the content sits in a
 * `w-max` grid, watched for size, and the slot animates to what it reports.
 * A leaving side is out of flow (`LeavesFlow`), so only the new one counts.
 */
function IncomingSlot({ className, children }: { className?: string; children: ReactNode }) {
  const reduced = useReducedMotion();
  const inner = useRef<HTMLDivElement>(null);
  const [width, setWidth] = useState<number>();

  useLayoutEffect(() => {
    const node = inner.current;
    if (node === null) {
      return;
    }
    // Laid-out widths: the box on screen is smaller while a dialog zooms in.
    setWidth(node.offsetWidth);
    const observer = new ResizeObserver((entries) => {
      const entry = entries.at(-1);
      if (entry) {
        setWidth(entry.contentRect.width);
      }
    });
    observer.observe(node);
    return () => observer.disconnect();
  }, []);

  return (
    <motion.div
      className={cn("overflow-hidden", className)}
      initial={false}
      animate={width === undefined ? undefined : { width }}
      transition={transitionFor(TRANSITION.base, reduced)}
    >
      <div ref={inner} className="relative grid w-max">
        {children}
      </div>
    </motion.div>
  );
}

/** Takes a side out of flow once it starts leaving, so the slot sizes to the new one. */
function LeavesFlow({ children }: { children: ReactNode }) {
  const present = useIsPresent();
  return <div className={cn(!present && "absolute top-0 left-0")}>{children}</div>;
}

type Ordered = number | string | Date;

function compare(a: Ordered, b: Ordered): number {
  const x = a instanceof Date ? a.getTime() : a;
  const y = b instanceof Date ? b.getTime() : b;
  if (x === y) {
    return 0;
  }
  return x > y ? 1 : -1;
}

function keyOf(value: Ordered | undefined, label: string): string | number {
  if (value === undefined) {
    return label;
  }
  return value instanceof Date ? value.getTime() : value;
}

/**
 * One line of text that rolls when it changes (`RollingText`). With an
 * ordered `value` (a month, a count) it rolls up as the value grows and down
 * as it shrinks, and the same value never rolls; without one it rolls
 * `direction` whenever the label changes. Truncates with an ellipsis, except
 * with `sizing` "incoming", where the slot follows the label's width.
 */
export function RollingText({
  label,
  value,
  direction = "up",
  sizing = "largest",
  className,
}: {
  label: string;
  value?: Ordered;
  direction?: RollDirection;
  sizing?: RollSizing;
  className?: string;
}) {
  const [previous, setPrevious] = useState(value);
  const [ordered, setOrdered] = useState<RollDirection>("up");
  if (value !== undefined && previous !== undefined && compare(value, previous) !== 0) {
    setOrdered(compare(value, previous) > 0 ? "up" : "down");
    setPrevious(value);
  } else if (value !== previous) {
    setPrevious(value);
  }

  return (
    <RollSwitcher
      stateKey={keyOf(value, label)}
      direction={value === undefined ? direction : ordered}
      travel={`${TEXT_TRAVEL_EM}em`}
      clip="clip"
      sizing={sizing}
      className={className}
    >
      <span className={cn("block", sizing === "largest" ? "truncate" : "whitespace-nowrap")}>{label}</span>
    </RollSwitcher>
  );
}
