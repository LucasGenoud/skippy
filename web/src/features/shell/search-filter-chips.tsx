"use client";

import { AnimatePresence, motion, useReducedMotion } from "motion/react";
import { Ban, Check } from "@/lib/theme/material-icons";
import { cn } from "cn";
import { RollingText } from "@/components/common/roll-switcher";
import { SectionLabel } from "@/components/common/section-label";
import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip";
import { useT } from "@/lib/i18n";
import { useLabels } from "@/lib/store";
import { TRANSITION, transitionFor } from "@/lib/theme/motion";
import { cycleSearchFilter } from "@/lib/util/search-query";
import { chipHint, chipState, chipText, filterGroups } from "./search-rules";

export function SearchFilterChips({ query, onChange }: { query: string; onChange(query: string): void }) {
  const t = useT();
  const labels = useLabels();
  const groups = filterGroups(
    labels.map((label) => label.name),
    t,
  );
  return (
    <div className="flex flex-col gap-4 py-1">
      {groups.map((group) => (
        <div key={group.title} className="flex flex-col gap-2">
          <SectionLabel className="px-0">{group.title}</SectionLabel>
          <div className="flex flex-wrap gap-2">
            {group.tokens.map((token) => (
              <FilterChip key={token} token={token} query={query} onCycle={() => onChange(cycleSearchFilter(query, token))} />
            ))}
          </div>
        </div>
      ))}
    </div>
  );
}

function FilterChip({ token, query, onCycle }: { token: string; query: string; onCycle(): void }) {
  const t = useT();
  const state = chipState(query, token);
  const reduced = useReducedMotion();
  const text = chipText(state, token);
  return (
    <Tooltip>
      <TooltipTrigger asChild>
        <motion.button
          layout="size"
          transition={transitionFor(TRANSITION.fast, reduced)}
          type="button"
          onClick={onCycle}
          aria-pressed={state !== "off"}
          aria-label={state === "excluding" ? t.excludingThing(token) : token}
          className={cn(
            "relative inline-flex h-7 items-center gap-1.5 rounded-md border px-2.5 font-mono text-xs transition-colors duration-150 ease-standard outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50",
            state === "off" && "border-outline-variant text-on-surface hover:bg-hover",
            state === "matching" && "border-transparent bg-secondary-container text-on-secondary-container",
            state === "excluding" && "border-transparent bg-excluded text-on-surface",
          )}
        >
          <AnimatePresence initial={false} mode="popLayout">
            {state !== "off" ? (
              <motion.span
                key={state}
                className="inline-flex"
                initial={{ opacity: 0, scale: 0.5 }}
                animate={{ opacity: 1, scale: 1 }}
                exit={{ opacity: 0, scale: 0.5 }}
                transition={transitionFor(TRANSITION.pop, reduced)}
              >
                {state === "matching" ? <Check aria-hidden className="size-3.5" /> : <Ban aria-hidden className="size-3.5 text-error" />}
              </motion.span>
            ) : null}
          </AnimatePresence>
          {/* Each tap moves the chip on through its cycle, so its text rolls up. */}
          <RollingText label={text} />
        </motion.button>
      </TooltipTrigger>
      <TooltipContent>{chipHint(state, token, t)}</TooltipContent>
    </Tooltip>
  );
}
