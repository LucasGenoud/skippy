"use client";

import { useState } from "react";
import { ChevronLeft, ChevronRight, Circle, CircleCheck, Minus, Plus } from "@/lib/theme/material-icons";
import { AnimatePresence, motion, useReducedMotion, type Variants } from "motion/react";
import { cn } from "cn";

import { Button } from "@/components/ui/button";
import { ToggleGroup, ToggleGroupItem } from "@/components/ui/toggle-group";
import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip";
import { IconButton } from "@/components/common/icon-button";
import { RollingText } from "@/components/common/roll-switcher";
import { CrossFade } from "@/components/common/reveal";
import { calendarNames, useCurrentLocale, useT } from "@/lib/i18n";
import { TRACKER_STYLES, type Tracker, type TrackerStyle } from "@/lib/state/tracker";
import { firstWeekday, useSettings } from "@/lib/store";
import { DURATION, EASE } from "@/lib/theme/motion";

// A counter or habit note (`tracker_editor.dart`). The style switch on top
// reads the same day-by-day log two ways: a tally with a big add button, or a
// month of days to tick off with a streak. Every change goes out as a new
// Tracker; the numbers roll rather than snap.

const WEEKS_SHOWN = 6;
const DAYS_PER_WEEK = 7;
const MS = 1000;
/** How far a month page slides as the next one comes in, in its own width. */
const MONTH_SLIDE = "25%";

export function TrackerEditor({ tracker, today, onChange }: { tracker: Tracker; today: Date; onChange: ((tracker: Tracker) => void) | null }) {
  const t = useT();
  const label: Record<TrackerStyle, string> = { count: t.trackerCount, habit: t.trackerHabit };
  return (
    <div className="flex flex-col gap-4">
      <ToggleGroup
        type="single"
        variant="outline"
        value={tracker.style}
        disabled={onChange === null}
        onValueChange={(value) => {
          const style = TRACKER_STYLES.find((s) => s === value);
          if (style && style !== tracker.style) {
            onChange?.(tracker.withStyle(style));
          }
        }}
      >
        {TRACKER_STYLES.map((style) => (
          <ToggleGroupItem key={style} value={style} className="px-4">
            {label[style]}
          </ToggleGroupItem>
        ))}
      </ToggleGroup>
      <CrossFade stateKey={tracker.style} fit="slot" className="justify-items-center">
        {tracker.style === "count" ? (
          <CountView tracker={tracker} today={today} onChange={onChange} />
        ) : (
          <HabitView tracker={tracker} today={today} onChange={onChange} />
        )}
      </CrossFade>
    </div>
  );
}

function CountView({ tracker, today, onChange }: { tracker: Tracker; today: Date; onChange: ((tracker: Tracker) => void) | null }) {
  const t = useT();
  const todayCount = tracker.on(today);
  return (
    <div className="flex flex-col items-center gap-1">
      <RollingText value={tracker.total} label={String(tracker.total)} className="text-6xl leading-[1.15] font-semibold tabular-nums" />
      <RollingText value={todayCount} label={t.countToday(todayCount)} className="text-sm text-on-surface-variant" />
      <div className="mt-4 flex items-center gap-4">
        <BigButton
          label={t.takeOneOff}
          size="small"
          disabled={onChange === null || todayCount === 0}
          onClick={() => onChange?.(tracker.add(today, -1))}
          icon={<Minus />}
        />
        <BigButton label={t.addOne} size="large" disabled={onChange === null} onClick={() => onChange?.(tracker.add(today, 1))} icon={<Plus />} />
      </div>
    </div>
  );
}

/** The tally's two buttons: the accent fill for adding, the quiet tray for taking one off. */
function BigButton({
  label,
  size,
  disabled,
  onClick,
  icon,
}: {
  label: string;
  size: "small" | "large";
  disabled: boolean;
  onClick(): void;
  icon: React.ReactNode;
}) {
  return (
    <Tooltip>
      <TooltipTrigger asChild>
        <button
          type="button"
          aria-label={label}
          disabled={disabled}
          onClick={onClick}
          className={cn(
            "inline-flex items-center justify-center rounded-xl outline-none transition-[opacity,background-color,scale] duration-150 ease-standard focus-visible:ring-[3px] focus-visible:ring-ring/50 active:scale-95 disabled:opacity-40",
            size === "large"
              ? "size-18 bg-primary-container text-on-primary-container hover:bg-primary-container/90 [&_svg]:size-8"
              : "size-13 bg-toolbar-tray text-on-surface hover:bg-hover [&_svg]:size-6",
          )}
        >
          {icon}
        </button>
      </TooltipTrigger>
      <TooltipContent>{label}</TooltipContent>
    </Tooltip>
  );
}

function Stat({ value, label }: { value: number; label: string }) {
  return (
    <div className="flex flex-1 flex-col items-center">
      <RollingText value={value} label={String(value)} className="text-3xl leading-10 font-semibold tabular-nums" />
      <span className="text-xs text-on-surface-variant">{label}</span>
    </div>
  );
}

function HabitView({ tracker, today, onChange }: { tracker: Tracker; today: Date; onChange: ((tracker: Tracker) => void) | null }) {
  const t = useT();
  const locale = useCurrentLocale();
  const reduced = useReducedMotion();
  const weekStart = useSettings((s) => firstWeekday(s));
  const [month, setMonth] = useState(() => new Date(today.getFullYear(), today.getMonth(), 1));
  const [forward, setForward] = useState(true);
  const doneToday = tracker.on(today) > 0;
  const names = calendarNames(t);
  const atCurrentMonth = month.getFullYear() === today.getFullYear() && month.getMonth() === today.getMonth();
  const shift = (by: number): void => {
    setForward(by > 0);
    setMonth((m) => new Date(m.getFullYear(), m.getMonth() + by, 1));
  };
  // Monday-first names, turned to start on the week's first day.
  const initials = Array.from({ length: DAYS_PER_WEEK }, (_, i) => (names.weekdaysShort[(weekStart + i + 6) % DAYS_PER_WEEK] ?? "").slice(0, 1));
  // The exiting page reads the direction through `custom`, so it leaves the way the new one came from.
  const pageVariants: Variants = {
    enter: (ahead: boolean) => ({ x: reduced ? 0 : ahead ? MONTH_SLIDE : `-${MONTH_SLIDE}`, opacity: 0 }),
    shown: { x: 0, opacity: 1, transition: { duration: reduced ? 0 : DURATION.base / MS, ease: [...EASE.emphasized] } },
    gone: (ahead: boolean) => ({
      x: reduced ? 0 : ahead ? `-${MONTH_SLIDE}` : MONTH_SLIDE,
      opacity: 0,
      transition: { duration: reduced ? 0 : DURATION.base / MS, ease: [...EASE.accelerate] },
    }),
  };
  return (
    <div className="flex flex-col">
      <div className="flex">
        <Stat value={tracker.streak(today)} label={t.dayStreak} />
        <Stat value={tracker.daysInMonth(today)} label={t.daysThisMonth} />
      </div>
      <div className="mt-4 flex justify-center">
        <Button variant="secondary" disabled={onChange === null} onClick={() => onChange?.(tracker.toggle(today))}>
          {doneToday ? <CircleCheck /> : <Circle />}
          <RollingText value={doneToday ? 1 : 0} label={doneToday ? t.doneToday : t.markTodayDone} />
        </Button>
      </div>
      <div className="mt-4 flex items-center">
        <IconButton label={t.previousMonth} icon={<ChevronLeft />} onClick={() => shift(-1)} />
        <RollingText
          value={month}
          label={`${names.months[month.getMonth()] ?? ""} ${month.getFullYear()}`}
          className="flex-1 text-center text-sm font-semibold"
        />
        <IconButton label={t.nextMonth} icon={<ChevronRight />} disabled={atCurrentMonth} onClick={() => shift(1)} />
      </div>
      <div className="grid grid-cols-7">
        {initials.map((initial, i) => (
          <span key={i} className="text-center text-xs font-medium text-on-surface-variant">
            {initial}
          </span>
        ))}
      </div>
      <div className="relative mt-1 grid overflow-hidden">
        <AnimatePresence initial={false} mode="popLayout" custom={forward}>
          <motion.div
            key={month.getTime()}
            className="col-start-1 row-start-1"
            custom={forward}
            variants={pageVariants}
            initial="enter"
            animate="shown"
            exit="gone"
          >
            <HabitMonth
              month={month}
              weekStart={weekStart}
              tracker={tracker}
              today={today}
              locale={locale}
              onToggle={onChange ? (day) => onChange(tracker.toggle(day)) : null}
            />
          </motion.div>
        </AnimatePresence>
      </div>
    </div>
  );
}

function HabitMonth({
  month,
  weekStart,
  tracker,
  today,
  locale,
  onToggle,
}: {
  month: Date;
  weekStart: number;
  tracker: Tracker;
  today: Date;
  locale: string;
  onToggle: ((day: Date) => void) | null;
}) {
  const lead = (month.getDay() - weekStart + DAYS_PER_WEEK) % DAYS_PER_WEEK;
  const last = new Date(today.getFullYear(), today.getMonth(), today.getDate());
  const full = new Intl.DateTimeFormat(locale, { dateStyle: "full" });
  const days = Array.from({ length: WEEKS_SHOWN * DAYS_PER_WEEK }, (_, i) => new Date(month.getFullYear(), month.getMonth(), 1 - lead + i));
  return (
    <div className="grid grid-cols-7">
      {days.map((day) => {
        const inMonth = day.getMonth() === month.getMonth();
        const future = day > last;
        const done = tracker.on(day) > 0;
        const isToday = day.getTime() === last.getTime();
        return (
          <button
            key={day.getTime()}
            type="button"
            role="checkbox"
            aria-checked={done}
            aria-label={full.format(day)}
            disabled={future || onToggle === null}
            onClick={() => onToggle?.(day)}
            className="group flex h-11 items-center justify-center outline-none"
          >
            <span
              className={cn(
                "flex size-[34px] items-center justify-center rounded-full text-sm tabular-nums transition-colors duration-150 ease-standard group-focus-visible:ring-[3px] group-focus-visible:ring-ring/50",
                done ? "bg-primary-container font-semibold text-on-primary-container" : "group-enabled:group-hover:bg-hover",
                isToday && !done && "ring-[1.5px] ring-primary",
                !done && (future || !inMonth) && "text-on-surface/35",
              )}
            >
              {day.getDate()}
            </span>
          </button>
        );
      })}
    </div>
  );
}
