"use client"

import { useRef, type ReactNode } from "react"
import { AnimatePresence, motion, useIsPresent, useReducedMotion } from "motion/react"
import { cn } from "cn"

import { viewSwapVariants } from "@/lib/theme/motion"

const CARD_ENTRANCE = { opacity: 1, y: 0, transition: { duration: 0 } }

/**
 * Swaps one view of notes for another (`ViewSwap`): when `viewKey` changes,
 * the old view fades out where it is over FAST, and the new one fades in a
 * beat later, rising 12px into place over BASE. The first view is just there.
 *
 * The old view leaves as a frozen copy of its last markup, not as live
 * components. A view reads the store's active collection and workspace, which
 * have already changed by the time it starts leaving, so a live board would
 * spend its exit redrawing itself as the collection replacing it.
 *
 *   frame n    [ board A ]                      live
 *   switch     [ copy of A ]  fades             frozen, inert
 *              [ grid B ]     rises, fades in   live
 *
 * Both share one grid cell, clipped, so neither moves the page around them.
 */
export function ViewSwap({
  viewKey,
  className,
  children,
  entrance = "view",
}: {
  viewKey: string | number
  className?: string
  children: ReactNode
  entrance?: "view" | "cards"
}) {
  const view = viewSwapVariants(useReducedMotion())
  const variants = entrance === "cards" ? { ...view, enter: CARD_ENTRANCE, shown: CARD_ENTRANCE } : view
  return (
    <div className={cn("grid overflow-clip", className)}>
      <AnimatePresence initial={false}>
        <motion.div
          key={viewKey}
          variants={variants}
          initial="enter"
          animate="shown"
          exit="leave"
          className="col-start-1 row-start-1 min-h-0 min-w-0"
        >
          <FrozenOnExit>{children}</FrozenOnExit>
        </motion.div>
      </AnimatePresence>
    </div>
  )
}

/**
 * `children`, until their view starts leaving; from then on a static copy of
 * the markup they last drew, taken in the render that starts the exit,
 * before React commits anything.
 */
function FrozenOnExit({ children }: { children: ReactNode }) {
  const present = useIsPresent()
  const ref = useRef<HTMLDivElement>(null)
  const frozen = useRef<string | null>(null)
  if (present) {
    return (
      <div ref={ref} className="h-full">
        {children}
      </div>
    )
  }

  frozen.current ??= ref.current?.innerHTML ?? ""
  // eslint-disable-next-line react-hooks/refs -- the copy taken above, not live state.
  return <div ref={ref} className="pointer-events-none h-full" inert aria-hidden dangerouslySetInnerHTML={{ __html: frozen.current }} />
}
