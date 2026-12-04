"use client";

import { memo } from "react";
import { Check, Plus } from "@/lib/theme/material-icons";
import { cn } from "cn";

import { RollingCount } from "@/components/common/rolling-count";
import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip";
import { useT } from "@/lib/i18n";
import type { Tracker } from "@/lib/state/tracker";

// A tracker at card size (`tracker/tracker_card.dart`): the count or streak,
// and a button that counts or ticks off today without opening the note.

/** Days of history a habit card shows, ending today. */
const RECENT_DAYS = 7;

export const TrackerCard = memo(function TrackerCard({
  tracker,
  today,
  onChange,
}: {
  tracker: Tracker;
  today: Date;
  /** Null on a card that cannot be edited, such as one in the trash. */
  onChange: ((tracker: Tracker) => void) | null;
}) {
  const t = useT();
  const habit = tracker.style === "habit";
  const doneToday = tracker.on(today) > 0;
  const value = habit ? tracker.streak(today) : tracker.total;
  const caption = habit ? t.dayStreak : t.countToday(tracker.on(today));
  const label = habit ? (doneToday ? t.doneToday : t.markTodayDone) : t.addOne;

  return (
    <div className="flex flex-col items-start">
      <div className="flex w-full items-start">
        <div className="min-w-0 flex-1">
          <RollingCount count={value} className="text-[28px] leading-9 font-semibold" />
          <p className="text-xs text-on-surface-variant">{caption}</p>
        </div>
        <Tooltip>
          <TooltipTrigger asChild>
            <button
              type="button"
              aria-label={label}
              aria-pressed={habit ? doneToday : undefined}
              disabled={onChange === null}
              onClick={(event) => {
                event.stopPropagation();
                onChange?.(habit ? tracker.toggle(today) : tracker.add(today, 1));
              }}
              onPointerDown={(event) => event.stopPropagation()}
              className={cn(
                "inline-flex size-10 shrink-0 items-center justify-center rounded-md transition-colors duration-150 ease-standard outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50 disabled:opacity-50",
                habit && doneToday
                  ? "bg-primary-container text-on-primary-container"
                  : "bg-secondary-container text-on-secondary-container hover:bg-[color-mix(in_srgb,var(--secondary-container),var(--on-secondary-container)_8%)] active:bg-[color-mix(in_srgb,var(--secondary-container),var(--on-secondary-container)_12%)]",
              )}
            >
              {habit ? <Check aria-hidden className="size-5" /> : <Plus aria-hidden className="size-5" />}
            </button>
          </TooltipTrigger>
          <TooltipContent>{label}</TooltipContent>
        </Tooltip>
      </div>
      {/* The week of dots runs under the button too: beside it there is no room on a phone's two columns. */}
      {habit ? (
        <div className="flex gap-1 pt-2" aria-hidden>
          {Array.from({ length: RECENT_DAYS }, (_, i) => {
            const back = RECENT_DAYS - 1 - i;
            const day = new Date(today.getFullYear(), today.getMonth(), today.getDate() - back);
            return (
              <span
                key={back}
                className={cn(
                  "size-2.5 rounded-full transition-colors duration-150 ease-standard",
                  tracker.on(day) > 0 ? "bg-primary-container" : "bg-hairline",
                )}
              />
            );
          })}
        </div>
      ) : null}
    </div>
  );
});
