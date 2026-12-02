"use client"

import { useState, type ReactNode } from "react"
import { AnimatePresence, motion, useReducedMotion } from "motion/react"
import { cn } from "cn"

import { ROLL_PANE_PX, rollVariants, type RollCustom, type RollDirection } from "@/lib/theme/motion"

/** Each half of a text roll travels this share of the font size, so it clears the mask. */
const TEXT_TRAVEL_EM = 0.6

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
 * controls; a pane of content leaves it unclipped.
 */
export function RollSwitcher({
  stateKey,
  direction,
  travel = ROLL_PANE_PX,
  clip = "none",
  className,
  children,
}: {
  stateKey: string | number
  direction: RollDirection
  /** How far each half travels: px, or a number of em as `"0.6em"`. */
  travel?: RollCustom["travel"]
  clip?: "none" | "clip"
  className?: string
  children: ReactNode
}) {
  const reduced = useReducedMotion()
  const variants = rollVariants(reduced)
  const custom: RollCustom = { direction, travel }
  return (
    <div className={cn("grid", clip === "clip" && "overflow-hidden", className)}>
      <AnimatePresence initial={false} custom={custom}>
        <motion.div
          key={stateKey}
          custom={custom}
          variants={variants}
          initial="enter"
          animate="shown"
          exit="leave"
          className="col-start-1 row-start-1 min-w-0"
        >
          {children}
        </motion.div>
      </AnimatePresence>
    </div>
  )
}

type Ordered = number | string | Date

function compare(a: Ordered, b: Ordered): number {
  const x = a instanceof Date ? a.getTime() : a
  const y = b instanceof Date ? b.getTime() : b
  if (x === y) {
    return 0
  }
  return x > y ? 1 : -1
}

function keyOf(value: Ordered | undefined, label: string): string | number {
  if (value === undefined) {
    return label
  }
  return value instanceof Date ? value.getTime() : value
}

/**
 * One line of text that rolls when it changes (`RollingText`). With an
 * ordered `value` (a month, a count) it rolls up as the value grows and down
 * as it shrinks, and the same value never rolls; without one it rolls
 * `direction` whenever the label changes. Truncates with an ellipsis.
 */
export function RollingText({
  label,
  value,
  direction = "up",
  className,
}: {
  label: string
  value?: Ordered
  direction?: RollDirection
  className?: string
}) {
  const [previous, setPrevious] = useState(value)
  const [ordered, setOrdered] = useState<RollDirection>("up")
  if (value !== undefined && previous !== undefined && compare(value, previous) !== 0) {
    setOrdered(compare(value, previous) > 0 ? "up" : "down")
    setPrevious(value)
  } else if (value !== previous) {
    setPrevious(value)
  }

  return (
    <RollSwitcher
      stateKey={keyOf(value, label)}
      direction={value === undefined ? direction : ordered}
      travel={`${TEXT_TRAVEL_EM}em`}
      clip="clip"
      className={className}
    >
      <span className="block truncate">{label}</span>
    </RollSwitcher>
  )
}
