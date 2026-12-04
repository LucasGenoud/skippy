"use client";

import { useState, type ReactNode } from "react";
import { ChevronLeft, ChevronRight } from "@/lib/theme/material-icons";
import { AnimatePresence, motion, useReducedMotion, type PanInfo, type Transition } from "motion/react";
import { cn } from "cn";

import { Button } from "@/components/ui/button";
import { calendarNames, useT, type Messages } from "@/lib/i18n";
import { DURATION, EASE, transitionFor } from "@/lib/theme/motion";

import { IconButton } from "./icon-button";
import { RollingText } from "./roll-switcher";

// A month of days, each marked with how many things fall on it
// (`widgets/month_calendar.dart`), shared by Reminders and the journal.

/** Always six weeks, so paging between months never changes the height. */
const WEEKS_SHOWN = 6;
const DAYS_PER_WEEK = 7;
const CELL_HEIGHT = 48;

/** More marks than this on one day still show this many dots. */
const MAX_DOTS = 3;

/** A horizontal drag this far, or this fast (px/s), turns the page. */
const SWIPE_DISTANCE = 48;
const SWIPE_VELOCITY = 400;

/** The page turn: both months slide together, SLOW on the emphasized curve (`PageView.animateToPage`). */
const PAGE_TURN: Transition = { duration: DURATION.slow / 1000, ease: [...EASE.emphasized] };

/** Whether the calendar draws its own month title, Today button and arrows. */
export type CalendarHeader = "shown" | "hidden";

/** How a day before today draws its marks: faded (reminders) or plain (a journal). */
export type PastMarks = "faded" | "plain";

/** Local midnight, as the key `counts` returns. */
export function dayKey(day: Date): number {
  return new Date(day.getFullYear(), day.getMonth(), day.getDate()).getTime();
}

const monthOf = (t: Date): Date => new Date(t.getFullYear(), t.getMonth(), 1);
const addMonths = (month: Date, n: number): Date => new Date(month.getFullYear(), month.getMonth() + n, 1);
const sameMonth = (a: Date, b: Date): boolean => a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth();

interface Strings {
  today: string;
  previousMonth: string;
  nextMonth: string;
  /** January first. */
  monthNames: readonly string[];
  /** Sunday first, like Date.getDay(). */
  weekdayInitials: readonly string[];
}

/** The shown language's words, which `strings` may override. */
function defaultStrings(t: Messages): Strings {
  const names = calendarNames(t);
  // calendarNames lists weekdays Monday first; Date.getDay() starts on Sunday.
  const mondayFirst = names.weekdaysShort.map((day) => day.charAt(0).toUpperCase());
  return {
    today: t.today,
    previousMonth: t.previousMonth,
    nextMonth: t.nextMonth,
    monthNames: names.months,
    weekdayInitials: [...mondayFirst.slice(-1), ...mondayFirst.slice(0, -1)],
  };
}

/**
 * A month of days, each marked with up to three dots for how many things fall
 * on it. Arrows, a horizontal swipe, or a day in a neighbouring month's row
 * change the month; tapping a day picks it. The month follows `month` when the
 * caller drives it, and otherwise the month of a newly selected day.
 */
export function MonthCalendar({
  now,
  selectedDay,
  month: drivenMonth,
  onDaySelected,
  onMonthChanged,
  counts,
  describe,
  formatDay,
  weekStart = 0,
  pastMarks = "faded",
  header = "shown",
  wrapDay,
  strings,
  className,
}: {
  now: Date;
  selectedDay: Date | null;
  /** The month to show, for a caller that keeps its own. */
  month?: Date;
  onDaySelected: (day: Date) => void;
  onMonthChanged?: (month: Date) => void;
  /** Marks per day from `start` (inclusive) to `end` (exclusive), keyed by dayKey. */
  counts: (start: Date, end: Date) => ReadonlyMap<number, number>;
  /** How a day's marks are read out: "3 reminders". */
  describe: (count: number) => string;
  /** A day as the settings format it, for its accessible name. */
  formatDay: (day: Date) => string;
  /** The week's first day, 0 for Sunday as in Date.getDay(). */
  weekStart?: number;
  pastMarks?: PastMarks;
  header?: CalendarHeader;
  /** Wraps a day's cell, e.g. in a drop target; `cell(true)` tints it as a landing spot. */
  wrapDay?: (day: Date, cell: (highlighted: boolean) => ReactNode) => ReactNode;
  strings?: Partial<Strings>;
  className?: string;
}) {
  const t = useT();
  const text = { ...defaultStrings(t), ...strings };
  const reduced = useReducedMotion();
  const [shown, setShown] = useState(() => monthOf(drivenMonth ?? selectedDay ?? now));
  const [direction, setDirection] = useState<1 | -1>(1);
  const [followedMonth, setFollowedMonth] = useState(drivenMonth?.getTime());
  const [followedDay, setFollowedDay] = useState(selectedDay?.getTime());

  const turnTo = (next: Date): void => {
    const target = monthOf(next);
    if (sameMonth(target, shown)) {
      return;
    }
    setDirection(target.getTime() > shown.getTime() ? 1 : -1);
    setShown(target);
  };

  // Follow a month the caller drives, or a selection made elsewhere (the Today
  // button, a day in the next month's leading row), to its month.
  if (drivenMonth && drivenMonth.getTime() !== followedMonth) {
    setFollowedMonth(drivenMonth.getTime());
    turnTo(drivenMonth);
  } else if (selectedDay && selectedDay.getTime() !== followedDay) {
    setFollowedDay(selectedDay.getTime());
    turnTo(selectedDay);
  }

  const page = (step: 1 | -1): void => {
    const next = addMonths(shown, step);
    turnTo(next);
    onMonthChanged?.(next);
  };

  const today = new Date(dayKey(now));
  const showingToday = sameMonth(today, shown) && selectedDay !== null && dayKey(selectedDay) === today.getTime();
  const onPanEnd = (_: PointerEvent, info: PanInfo): void => {
    const { offset, velocity } = info;
    if (Math.abs(offset.x) < Math.abs(offset.y)) {
      return;
    }
    if (offset.x <= -SWIPE_DISTANCE || velocity.x <= -SWIPE_VELOCITY) {
      page(1);
    } else if (offset.x >= SWIPE_DISTANCE || velocity.x >= SWIPE_VELOCITY) {
      page(-1);
    }
  };

  return (
    <div className={cn("flex flex-col", className)}>
      {header === "shown" ? (
        <div className="mb-1 flex items-center">
          <RollingText
            value={shown}
            label={`${text.monthNames[shown.getMonth()]} ${shown.getFullYear()}`}
            className="ml-2 min-w-0 flex-1 text-base font-semibold"
          />
          <Button
            variant="ghost"
            size="sm"
            disabled={showingToday}
            onClick={() => {
              onDaySelected(today);
              turnTo(today);
            }}
            // Fades out rather than greying out: there is nothing to go back to.
            className="transition-opacity duration-150 ease-standard disabled:opacity-0"
          >
            {text.today}
          </Button>
          <IconButton label={text.previousMonth} icon={<ChevronLeft />} onClick={() => page(-1)} />
          <IconButton label={text.nextMonth} icon={<ChevronRight />} onClick={() => page(1)} />
        </div>
      ) : null}

      <div aria-hidden className="mb-1 grid grid-cols-7">
        {Array.from({ length: DAYS_PER_WEEK }, (_, i) => (
          <span key={i} className="text-center text-2xs font-medium text-on-surface-variant">
            {text.weekdayInitials[(weekStart + i) % DAYS_PER_WEEK]}
          </span>
        ))}
      </div>

      <motion.div className="relative grid touch-pan-y overflow-hidden" style={{ height: CELL_HEIGHT * WEEKS_SHOWN }} onPanEnd={onPanEnd}>
        <AnimatePresence initial={false} custom={direction}>
          <motion.div
            key={shown.getTime()}
            custom={direction}
            variants={{
              enter: (d: number) => ({ x: `${d * 100}%` }),
              shown: { x: "0%" },
              leave: (d: number) => ({ x: `${-d * 100}%` }),
            }}
            initial="enter"
            animate="shown"
            exit="leave"
            transition={transitionFor(PAGE_TURN, reduced)}
            className="col-start-1 row-start-1"
          >
            <MonthGrid
              month={shown}
              today={today}
              selectedDay={selectedDay}
              weekStart={weekStart}
              pastMarks={pastMarks}
              counts={counts}
              describe={describe}
              formatDay={formatDay}
              onDaySelected={onDaySelected}
              wrapDay={wrapDay}
            />
          </motion.div>
        </AnimatePresence>
      </motion.div>
    </div>
  );
}

function MonthGrid({
  month,
  today,
  selectedDay,
  weekStart,
  pastMarks,
  counts,
  describe,
  formatDay,
  onDaySelected,
  wrapDay,
}: {
  month: Date;
  today: Date;
  selectedDay: Date | null;
  weekStart: number;
  pastMarks: PastMarks;
  counts: (start: Date, end: Date) => ReadonlyMap<number, number>;
  describe: (count: number) => string;
  formatDay: (day: Date) => string;
  onDaySelected: (day: Date) => void;
  wrapDay?: (day: Date, cell: (highlighted: boolean) => ReactNode) => ReactNode;
}) {
  // Back up from the 1st to the week's first day: the grid opens on the tail
  // of the previous month and closes on the head of the next one.
  const lead = (month.getDay() - weekStart + DAYS_PER_WEEK) % DAYS_PER_WEEK;
  const start = new Date(month.getFullYear(), month.getMonth(), 1 - lead);
  const end = new Date(start.getFullYear(), start.getMonth(), start.getDate() + WEEKS_SHOWN * DAYS_PER_WEEK);
  const byDay = counts(start, end);
  const selected = selectedDay ? dayKey(selectedDay) : null;

  return (
    <div className="grid grid-cols-7" style={{ gridAutoRows: CELL_HEIGHT }}>
      {Array.from({ length: WEEKS_SHOWN * DAYS_PER_WEEK }, (_, i) => {
        const day = new Date(start.getFullYear(), start.getMonth(), start.getDate() + i);
        const key = day.getTime();
        const cell = (highlighted: boolean): ReactNode => (
          <DayCell
            day={day}
            inMonth={day.getMonth() === month.getMonth()}
            isToday={key === today.getTime()}
            isSelected={key === selected}
            fadeMarks={pastMarks === "faded" && key < today.getTime()}
            isDropTarget={highlighted}
            count={byDay.get(key) ?? 0}
            label={`${formatDay(day)}, ${describe(byDay.get(key) ?? 0)}`}
            onSelect={() => onDaySelected(day)}
          />
        );
        return (
          <div key={key} className="min-w-0">
            {wrapDay ? wrapDay(day, cell) : cell(false)}
          </div>
        );
      })}
    </div>
  );
}

function DayCell({
  day,
  inMonth,
  isToday,
  isSelected,
  fadeMarks,
  isDropTarget,
  count,
  label,
  onSelect,
}: {
  day: Date;
  inMonth: boolean;
  isToday: boolean;
  isSelected: boolean;
  fadeMarks: boolean;
  isDropTarget: boolean;
  count: number;
  label: string;
  onSelect: () => void;
}) {
  let number = "text-on-surface";
  if (isSelected) {
    number = "font-semibold text-on-primary-container";
  } else if (isToday) {
    number = "font-semibold text-primary";
  } else if (!inMonth) {
    number = "text-on-surface-variant/50";
  }

  let fill = "bg-primary-container/0";
  if (isSelected) {
    fill = "bg-primary-container";
  } else if (isDropTarget) {
    fill = "bg-primary-container/40";
  }

  return (
    <button
      type="button"
      aria-label={label}
      aria-pressed={isSelected}
      onClick={onSelect}
      className="group/day relative flex size-full flex-col items-center justify-center outline-none"
    >
      <span
        className={cn(
          "relative flex size-8 items-center justify-center rounded-full border-[1.5px] text-sm transition-[background-color,border-color,color] duration-150 ease-standard",
          fill,
          isToday && !isSelected ? "border-primary" : "border-primary/0",
          number,
        )}
      >
        {/* The hover and press circle, on the selection circle's exact outline. */}
        <span
          aria-hidden
          className="absolute -inset-[1.5px] rounded-full transition-colors duration-150 ease-standard group-hover/day:bg-hover group-active/day:bg-pressed group-focus-visible/day:ring-[3px] group-focus-visible/day:ring-ring/50"
        />
        {day.getDate()}
      </span>
      <span aria-hidden className="relative mt-hair flex h-[5px] items-center justify-center gap-hair">
        {Array.from({ length: Math.min(count, MAX_DOTS) }, (_, i) => (
          // Marks grow in as the day fills rather than appearing.
          <span
            key={i}
            className={cn("size-[5px] animate-in rounded-full duration-150 ease-pop zoom-in-0", fadeMarks ? "bg-on-surface-variant/50" : "bg-primary")}
          />
        ))}
      </span>
    </button>
  );
}
