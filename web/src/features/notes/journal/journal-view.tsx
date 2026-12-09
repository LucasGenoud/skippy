"use client";

import { addDays, startOfDay, startOfMonth } from "date-fns";

import { useEffect, useMemo, useRef, useState, type ReactNode } from "react";
import { NotebookPen, SearchX } from "@/lib/theme/material-icons";
import { AnimatePresence } from "motion/react";
import { cn } from "cn";
import { EmptyState } from "@/components/common/empty-state";
import { MonthCalendar } from "@/components/common/month-calendar";
import { PageHeader } from "@/components/common/page-header";
import { Reveal } from "@/components/common/reveal";
import { RollSwitcher } from "@/components/common/roll-switcher";
import { Button } from "@/components/ui/button";
import { useShellScrollRoot } from "@/features/shell";
import { calendarNames, useT } from "@/lib/i18n";
import { type Note } from "@/lib/models/note";
import { journalCounts, journalDays, latestMonth, onThisDay } from "@/lib/state/journal";
import { firstWeekday, formatDate, useSettings } from "@/lib/store";
import type { RollDirection } from "@/lib/theme/motion";
import { PresenceRow } from "@/components/common/motion-kit";
import { journalSummary, nextMonth, timelinePlan, type JournalPanes } from "./journal-rules";
import { DaySection, EmptyMonth, MonthBar, OnThisDay } from "./journal-parts";

// The calendar layout (`widgets/journal/journal_view.dart`): a collection's
// notes filed on the days they were written, with a month browser and an
// all-dates timeline.
//
//   wide                                  narrow
//   +------------+--------------------+   +-----------------------+
//   | November   | [composer]         |   | 12 notes  [Calendar|…]|
//   |  calendar  | Today              |   | < November 2026 >  [#]|
//   |            |  09:12  [card]     |   | (month, when opened)  |
//   | On this day| Friday 27 Nov      |   | Today                 |
//   |   2025 ... |  18:40  [card]     |   |  09:12  [card]        |
//   +------------+--------------------+   +-----------------------+
//
// Picking a day narrows the timeline to it; picking it again widens it back
// to the month. The shell scrolls the page; on a wide window the calendar
// stays in view beside the timeline.

/** Below this the calendar folds into a bar over the timeline; above it the two sit side by side. */
export const JOURNAL_TWO_PANE_FROM = 840;
const CALENDAR_PANE_WIDTH = 360;
/** Entries read best as one column; wider and a card's text runs too long. */
const TIMELINE_MAX_WIDTH = 640;

export interface JournalViewProps {
  /** The collection's notes, already filtered by the open view and search. */
  notes: readonly Note[];
  query: string;
  /** Shown over the current month's entries, to write today's. */
  composer: ReactNode | null;
  /** The width the view has, which decides its panes. */
  width: number;
}

export function JournalView({ notes, query, composer, width }: JournalViewProps) {
  const t = useT();
  const dateFormat = useSettings((s) => s.dateFormat);
  const weekStart = useSettings(firstWeekday);
  const by = "created";
  const [showTimeline, setShowTimeline] = useState(false);
  const [now, setNow] = useState(() => new Date());
  const [month, setMonth] = useState(() => startOfMonth(now));
  const [selectedDay, setSelectedDay] = useState<Date | null>(null);
  const [timelineMonth, setTimelineMonth] = useState(() => startOfMonth(now));
  const [timelineDay, setTimelineDay] = useState<Date | null>(null);
  const shellScroll = useShellScrollRoot();
  const timelineDays = useRef<HTMLDivElement>(null);
  const timelineHeader = useRef<HTMLDivElement>(null);
  const [calendarOpen, setCalendarOpen] = useState(false);
  const [roll, setRoll] = useState<RollDirection>("up");
  const panes: JournalPanes = width >= JOURNAL_TWO_PANE_FROM ? "two" : "one";
  const searching = query.trim() !== "";
  const names = calendarNames(t);

  // "Today" moves along at midnight while the view sits open.
  useEffect(() => {
    const next = startOfDay(addDays(now, 1));
    const timer = setTimeout(() => setNow(new Date()), next.getTime() - Date.now() + 1000);
    return () => clearTimeout(timer);
  }, [now]);

  /** Rolls up when the timeline moves later, down when earlier. */
  const moveFocus = (nextMonthShown: Date, nextDay: Date | null): void => {
    const before = (selectedDay ?? month).getTime();
    const after = (nextDay ?? nextMonthShown).getTime();
    if (after !== before) {
      setRoll(after > before ? "up" : "down");
    }
    setMonth(nextMonthShown);
    setSelectedDay(nextDay);
  };
  const toggleDay = (day: Date): void => moveFocus(startOfMonth(day), selectedDay?.getTime() === day.getTime() ? null : day);
  const showMonth = (shown: Date): void => {
    const target = startOfMonth(shown);
    const keep = selectedDay && startOfMonth(selectedDay).getTime() === target.getTime() ? selectedDay : null;
    moveFocus(target, keep);
  };

  const summary = showTimeline
    ? t.journalWritten(notes.length)
    : journalSummary(notes, by, month, now, {
        written: t.journalWritten,
        edited: t.journalEdited,
        streak: t.journalStreak,
      });
  const allDays = useMemo(() => (showTimeline ? journalDays(notes, by) : []), [notes, showTimeline, by]);
  const calendarMonth = showTimeline ? timelineMonth : month;
  const calendarDay = showTimeline ? timelineDay : selectedDay;

  useEffect(() => {
    const scroll = shellScroll?.current;
    if (!showTimeline || !scroll) {
      return;
    }
    const follow = () => {
      const rows = timelineDays.current?.children;
      if (!rows) {
        return;
      }
      const { top: scrollTop, bottom } = scroll.getBoundingClientRect();
      const top = Math.max(scrollTop, timelineHeader.current?.getBoundingClientRect().bottom ?? scrollTop);
      const first = Array.from(rows).find((row) => {
        const rect = row.getBoundingClientRect();
        return rect.bottom > top && rect.top < bottom;
      });
      if (!first) {
        return;
      }
      const visible = startOfMonth(new Date(Number(first.getAttribute("data-timeline-day"))));
      if (visible.getTime() !== timelineMonth.getTime()) {
        setTimelineMonth(visible);
        setTimelineDay(null);
      }
    };
    scroll.addEventListener("scroll", follow, { passive: true });
    return () => scroll.removeEventListener("scroll", follow);
  }, [showTimeline, shellScroll, timelineMonth]);

  const changeMode = (timeline: boolean): void => {
    if (showTimeline === timeline) {
      return;
    }
    if (timeline) {
      setTimelineMonth(latestMonth(notes, by) ?? startOfMonth(now));
      setTimelineDay(null);
    }
    shellScroll?.current?.scrollTo?.({ top: 0 });
    setShowTimeline(timeline);
  };

  const browseTimeline = (date: Date, day: Date | null = null): void => {
    const target = startOfMonth(date);
    setTimelineMonth(target);
    setTimelineDay(day);
    const index = allDays.findIndex((entry) => (day ? entry.day.getTime() === day.getTime() : startOfMonth(entry.day).getTime() === target.getTime()));
    const row = timelineDays.current?.children[index];
    const scroll = shellScroll?.current;
    if (row && scroll) {
      const top = Math.max(scroll.getBoundingClientRect().top, timelineHeader.current?.getBoundingClientRect().bottom ?? -Infinity);
      scroll.scrollTo?.({ top: scroll.scrollTop + row.getBoundingClientRect().top - top });
    }
  };
  const pageMonth = showTimeline ? browseTimeline : showMonth;
  const plan = useMemo(
    () => timelinePlan({ notes, by, month, selectedDay, now, searching, panes, canCompose: composer !== null }),
    [notes, by, month, selectedDay, now, searching, panes, composer],
  );
  const timelineKey = `${month.getTime()}-${selectedDay?.getTime() ?? ""}-${by}`;
  const monthName = names.months[month.getMonth()] ?? "";

  const calendar = (header: "shown" | "hidden") => (
    <div className="rounded-lg border border-hairline bg-surface px-1 pt-1 pb-2">
      <MonthCalendar
        header={header}
        now={now}
        month={calendarMonth}
        selectedDay={calendarDay}
        onDaySelected={showTimeline ? (day) => browseTimeline(day, calendarDay?.getTime() === day.getTime() ? null : day) : toggleDay}
        onMonthChanged={pageMonth}
        pastMarks="plain"
        weekStart={weekStart}
        counts={(start, end) => journalCounts(notes, by, start, end)}
        describe={t.notesCountLower}
        formatDay={(day) => formatDate(day, dateFormat)}
        strings={{
          today: t.today,
          previousMonth: t.previousMonth,
          nextMonth: t.nextMonth,
          monthNames: names.months,
          // Sunday first, like Date.getDay(); the catalogue lists Monday first.
          weekdayInitials: [6, 0, 1, 2, 3, 4, 5].map((i) => (names.weekdaysShort[i] ?? "").charAt(0).toUpperCase()),
        }}
      />
    </div>
  );

  const timeline = (
    <div className="flex flex-col">
      <AnimatePresence initial={false}>
        {plan.writesToday ? (
          <PresenceRow key="composer">
            <div className="pt-2">{composer}</div>
          </PresenceRow>
        ) : null}
      </AnimatePresence>
      {plan.lookBackAt === "before" ? <OnThisDay notes={plan.lookBack} by={by} day={startOfDay(now)} now={now} /> : null}
      {plan.emptyMonth ? <EmptyMonth notes={notes} by={by} month={month} now={now} searching={searching} monthName={monthName} onJump={showMonth} /> : null}
      {plan.days.map((day) => (
        <DaySection
          key={day.day.getTime()}
          day={day.day}
          notes={day.notes}
          now={now}
          by={by}
          onClose={selectedDay ? () => moveFocus(month, null) : null}
          closeLabel={t.allOfMonth(monthName)}
        />
      ))}
      {plan.lookBackAt === "after" && selectedDay ? <OnThisDay notes={plan.lookBack} by={by} day={selectedDay} now={now} /> : null}
    </div>
  );

  const header = (
    <PageHeader
      subtitle={summary}
      subtitleRoll={roll}
      trailing={
        <div className="inline-flex rounded-lg border border-outline-variant p-1">
          <Button variant={showTimeline ? "ghost" : "secondary"} size="sm" aria-pressed={!showTimeline} onClick={() => changeMode(false)}>
            {t.layoutCalendar}
          </Button>
          <Button variant={showTimeline ? "secondary" : "ghost"} size="sm" aria-pressed={showTimeline} onClick={() => changeMode(true)}>
            {t.journalTimeline}
          </Button>
        </div>
      }
    />
  );

  const allDates = showTimeline ? (
    <div>
      {!searching && composer ? <div className="pt-2">{composer}</div> : null}
      {allDays.length === 0 ? (
        <div className="py-12">
          <EmptyState icon={searching ? SearchX : NotebookPen} message={searching ? t.noMatchingNotes : t.noNotesYet} />
        </div>
      ) : null}
      <div ref={timelineDays}>
        {allDays.map(({ day, notes }) => (
          <div key={day.getTime()} data-timeline-day={day.getTime()}>
            <DaySection day={day} notes={notes} now={now} by={by} />
          </div>
        ))}
      </div>
    </div>
  ) : null;

  if (panes === "two") {
    const lookBackDay = selectedDay ?? startOfDay(now);
    return (
      <div className="flex flex-col">
        {/* One height in both modes, so switching never nudges what sits below. */}
        <div ref={showTimeline ? timelineHeader : undefined} className={cn("min-h-16", showTimeline && "sticky top-0 z-10 bg-canvas")}>
          {header}
        </div>
        <div className="flex items-start gap-6 pt-2">
          {/* The month stays in view beside a long timeline. */}
          <div className={cn("sticky flex shrink-0 flex-col pb-6", showTimeline ? "top-[4.5rem]" : "top-2")} style={{ width: CALENDAR_PANE_WIDTH }}>
            {calendar("shown")}
            {!showTimeline && <OnThisDay notes={searching ? [] : onThisDay(notes, by, lookBackDay)} by={by} day={lookBackDay} now={now} />}
          </div>
          <div className="min-w-0 flex-1" style={{ maxWidth: TIMELINE_MAX_WIDTH }}>
            {allDates ?? (
              <RollSwitcher stateKey={timelineKey} direction={roll}>
                {timeline}
              </RollSwitcher>
            )}
          </div>
        </div>
      </div>
    );
  }

  const today = startOfDay(now);
  const showingToday = calendarMonth.getTime() === startOfMonth(today).getTime() && (calendarDay === null || calendarDay.getTime() === today.getTime());
  return (
    <div className="mx-auto flex w-full flex-col" style={{ maxWidth: TIMELINE_MAX_WIDTH }}>
      <div ref={showTimeline ? timelineHeader : undefined} className={cn(showTimeline && "sticky top-0 z-10 bg-canvas")}>
        {header}
        <MonthBar
          month={calendarMonth}
          label={`${names.months[calendarMonth.getMonth()]} ${calendarMonth.getFullYear()}`}
          open={calendarOpen}
          showingToday={showingToday}
          onToday={() => pageMonth(now)}
          onStep={(by) => pageMonth(nextMonth(calendarMonth, by))}
          onToggle={() => setCalendarOpen((open) => !open)}
        />
        <Reveal>{calendarOpen ? <div className={cn("pt-1", showTimeline && "max-h-[50dvh] overflow-y-auto")}>{calendar("hidden")}</div> : null}</Reveal>
      </div>
      {/* A new month or day trades the whole timeline at once rather than folding each day away. */}
      {allDates ?? (
        <RollSwitcher stateKey={timelineKey} direction={roll}>
          {timeline}
        </RollSwitcher>
      )}
    </div>
  );
}
