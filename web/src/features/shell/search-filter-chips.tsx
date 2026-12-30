"use client";

import { AnimatePresence, motion, useReducedMotion } from "motion/react";
import { Ban, Check } from "@/lib/theme/material-icons";
import { cn } from "cn";
import { RollingText } from "@/components/common/roll-switcher";
import { SectionLabel } from "@/components/common/section-label";
import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip";
import { useT } from "@/lib/i18n";
import { useActiveWorkspace, useLabels, useSession } from "@/lib/store";
import { TRANSITION, transitionFor } from "@/lib/theme/motion";
import { cycleSearchFilter } from "@/lib/util/search-query";
import { chipHint, chipState, chipText, filterGroups } from "./search-rules";

export function SearchFilterChips({ query, onChange }: { query: string; onChange(query: string): void }) {
  const t = useT();
  const labels = useLabels();
  const workspace = useActiveWorkspace();
  const { userId } = useSession();
  const teammates = workspace ? [workspace.owner, ...workspace.members].filter((p) => p && p.id !== userId).map((p) => p!.name) : [];
  const groups = filterGroups(
    labels.map((label) => label.name),
    t,
    teammates,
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

/** The mark's glyph (size-3.5) plus the gap before the label. */
const MARK_SLOT_PX = 20;

function FilterChip({ token, query, onCycle }: { token: string; query: string; onCycle(): void }) {
  const t = useT();
  const state = chipState(query, token);
  const reduced = useReducedMotion();
  const text = chipText(state, token);
  return (
    <Tooltip>
      <TooltipTrigger asChild>
        <button
          type="button"
          onClick={onCycle}
          aria-pressed={state !== "off"}
          aria-label={state === "excluding" ? t.excludingThing(token) : token}
          className={cn(
            "relative inline-flex h-7 items-center overflow-hidden rounded-md border px-2.5 font-mono text-xs transition-colors duration-240 ease-emphasized outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50",
            state === "off" && "border-outline-variant text-on-surface hover:bg-hover",
            state === "matching" && "border-transparent bg-secondary-container text-on-secondary-container",
            state === "excluding" && "border-transparent bg-excluded text-on-surface",
          )}
        >
          {/* One beat: the mark's slot opens, its glyph swaps in place and the
              label rolls to its new width, all over BASE. */}
          <motion.span
            className="relative inline-flex h-3.5 shrink-0 items-center"
            initial={false}
            animate={{ width: state === "off" ? 0 : MARK_SLOT_PX }}
            transition={transitionFor(TRANSITION.base, reduced)}
          >
            <AnimatePresence initial={false}>
              {state !== "off" ? (
                <motion.span
                  key={state}
                  className="absolute top-0 left-0 inline-flex"
                  initial={{ opacity: 0, scale: 0.5 }}
                  animate={{ opacity: 1, scale: 1 }}
                  exit={{ opacity: 0, scale: 0.5 }}
                  transition={transitionFor(TRANSITION.base, reduced)}
                >
                  {state === "matching" ? <Check aria-hidden className="size-3.5" /> : <Ban aria-hidden className="size-3.5 text-error" />}
                </motion.span>
              ) : null}
            </AnimatePresence>
          </motion.span>
          {/* Each tap moves the chip on through its cycle, so its text rolls up. */}
          <RollingText label={text} sizing="incoming" />
        </button>
      </TooltipTrigger>
      <TooltipContent>{chipHint(state, token, t)}</TooltipContent>
    </Tooltip>
  );
}
