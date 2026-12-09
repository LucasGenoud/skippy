"use client";

import { useRef, type ReactNode } from "react";
import { motion, useReducedMotion } from "motion/react";
import { cn } from "cn";
import { useElementHeight } from "@/hooks/use-element-size";
import { TRANSITION, transitionFor } from "@/lib/theme/motion";

/**
 * Animates its height to fit its content (`AnimatedSize`), so swapping one
 * state of a surface for another grows or shrinks it instead of jumping.
 * `inset` keeps focus rings at the edges from being clipped.
 */
export function AutoHeight({ children, inset = false }: { children: ReactNode; inset?: boolean }) {
  const inner = useRef<HTMLDivElement>(null);
  const height = useElementHeight(inner);
  const reduced = useReducedMotion();

  return (
    <motion.div initial={false} animate={{ height }} transition={transitionFor(TRANSITION.base, reduced)} className={cn("overflow-hidden", inset && "-m-1")}>
      <div ref={inner} className={cn(inset && "p-1")}>
        {children}
      </div>
    </motion.div>
  );
}
