import { CalendarDays } from "@/lib/theme/material-icons";
import { cn } from "cn";

import { repeatLabel, repeatsAfterDone } from "@/lib/models/reminder-repeat";

import { formatWhen, type ReminderRepeat } from "./reminder-format";

/**
 * The "when" pill for a reminder, shared by the card (a note's reminder) and
 * the checklist editor (one row's). A reminder in the past keeps its place,
 * struck through: it is history, not an error. With `onClick` it is a button.
 */
export function ReminderChip({
  at,
  repeat,
  label,
  now,
  onClick,
  className,
}: {
  at: Date;
  repeat?: ReminderRepeat | null;
  /** Overrides the formatted date (the settings' own date format). */
  label?: string;
  /** "Now", for deciding whether it has passed. Defaults to the clock. */
  now?: Date;
  onClick?: () => void;
  className?: string;
}) {
  const past = at.getTime() < (now ?? new Date()).getTime();
  const when = label ?? formatWhen(at, { now });
  const text = repeat ? `${when} · ${repeatLabel(repeat)}` : when;
  const classes = cn(
    "inline-flex max-w-full min-w-0 items-center gap-1 rounded-md bg-on-surface/8 px-2 py-chip text-2xs font-medium text-on-surface-variant",
    onClick &&
      "transition-colors duration-150 ease-standard outline-none hover:bg-on-surface/12 active:bg-on-surface/16 focus-visible:ring-[3px] focus-visible:ring-ring/50",
    className,
  );
  const content = (
    <>
      <CalendarDays aria-hidden className="size-[13px] shrink-0" />
      <span className={cn("truncate", past && !repeatsAfterDone(repeat) && "line-through")}>{text}</span>
    </>
  );
  if (!onClick) {
    return <span className={classes}>{content}</span>;
  }
  return (
    <button type="button" className={classes} onClick={onClick}>
      {content}
    </button>
  );
}
