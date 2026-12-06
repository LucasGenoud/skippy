import { CalendarDays } from "@/lib/theme/material-icons";
import { cn } from "cn";

import { formatWhen, REPEAT_LABELS, type ReminderRepeat } from "./reminder-format";

/** How a passed reminder reads: struck through as history, or in the error colour as a slipped deadline on an open task. */
export type ReminderChipTone = "history" | "deadline";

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
  tone = "history",
  className,
}: {
  at: Date;
  repeat?: ReminderRepeat | null;
  /** Overrides the formatted date (the settings' own date format). */
  label?: string;
  /** "Now", for deciding whether it has passed. Defaults to the clock. */
  now?: Date;
  onClick?: () => void;
  tone?: ReminderChipTone;
  className?: string;
}) {
  const past = at.getTime() < (now ?? new Date()).getTime();
  const late = past && tone === "deadline";
  const when = label ?? formatWhen(at, { now });
  const text = repeat ? `${when} · ${REPEAT_LABELS[repeat]}` : when;
  const classes = cn(
    "inline-flex max-w-full min-w-0 items-center gap-1 rounded-md px-2 py-chip text-2xs font-medium",
    late ? "bg-error-container text-on-error-container" : "bg-on-surface/8 text-on-surface-variant",
    onClick && "transition-colors duration-150 ease-standard outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50",
    onClick && !late && "hover:bg-on-surface/12 active:bg-on-surface/16",
    onClick && late && "hover:brightness-95",
    className,
  );
  const content = (
    <>
      <CalendarDays aria-hidden className="size-[13px] shrink-0" />
      <span className={cn("truncate", past && !late && "line-through")}>{text}</span>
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
