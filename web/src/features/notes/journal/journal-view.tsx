"use client";

import { useEffect, useMemo, useState, type ReactNode } from "react";
import { ChevronDown, ChevronLeft, ChevronRight, History, NotebookPen, SearchX, X } from "@/lib/theme/material-icons";
import { AnimatePresence, motion } from "motion/react";
import { cn } from "cn";

import { EmptyState } from "@/components/common/empty-state";
import { IconButton } from "@/components/common/icon-button";
import { MonthCalendar } from "@/components/common/month-calendar";
import { PageHeader } from "@/components/common/page-header";
import { Reveal } from "@/components/common/reveal";
import { RollingText, RollSwitcher } from "@/components/common/roll-switcher";
import { Button } from "@/components/ui/button";
import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip";
import { ReminderGroup, ReminderGroupHeader } from "@/features/reminders/reminder-tiles";
import { calendarNames, useT } from "@/lib/i18n";
import { noteProse, type Note } from "@/lib/models/note";
import { openNote } from "@/features/editor/lib/morph";
import { journalCounts, journalTime, latestMonth, onThisDay, type JournalDate } from "@/lib/state/journal";
import { dayOf } from "@/lib/state/reminder-agenda";
import { firstWeekday, formatClock, formatDate, useSettings } from "@/lib/store";
import type { RollDirection } from "@/lib/theme/motion";

import { PresenceRow } from "../motion-kit";
import { NoteCard } from "../note-card";
import { dayHeading, journalSummary, lookBackTitle, monthOf, nextMonth, timelinePlan, type JournalPanes } from "./journal-rules";

// The calendar layout (`widgets/journal/journal_view.dart`): a collection's
// notes filed on the days they were written (or last edited), a month at a
// time, like a journal.
//
//   wide                                  narrow
//   +------------+--------------------+   +-----------------------+
//   | November   | [composer]         |   | 12 notes  [Created|..]|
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
/** The gutter an entry's time sits in, left of its card. */
const TIME_GUTTER = 52;
/** Drops the time level with the first line of text in the card beside it. */
const TIME_TOP_INSET = 14;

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
  const [by, setBy] = useState<JournalDate>("created");
  const [now, setNow] = useState(() => new Date());
  const [month, setMonth] = useState(() => monthOf(now));
  const [selectedDay, setSelectedDay] = useState<Date | null>(null);
  const [calendarOpen, setCalendarOpen] = useState(false);
  const [roll, setRoll] = useState<RollDirection>("up");
  const panes: JournalPanes = width >= JOURNAL_TWO_PANE_FROM ? "two" : "one";
  const searching = query.trim() !== "";
  const names = calendarNames(t);

  // "Today" moves along at midnight while the view sits open.
  useEffect(() => {
    const next = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1);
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
  const toggleDay = (day: Date): void => moveFocus(monthOf(day), selectedDay?.getTime() === day.getTime() ? null : day);
  const showMonth = (shown: Date): void => {
    const target = monthOf(shown);
    const keep = selectedDay && monthOf(selectedDay).getTime() === target.getTime() ? selectedDay : null;
    moveFocus(target, keep);
  };

  const summary = journalSummary(notes, by, month, now, { written: t.journalWritten, edited: t.journalEdited, streak: t.journalStreak });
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
        month={month}
        selectedDay={selectedDay}
        onDaySelected={toggleDay}
        onMonthChanged={showMonth}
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
      {plan.lookBackAt === "before" ? <OnThisDay notes={plan.lookBack} by={by} day={dayOf(now)} now={now} /> : null}
      {plan.emptyMonth ? (
        <EmptyMonth notes={notes} by={by} month={month} now={now} searching={searching} monthName={monthName} onJump={showMonth} />
      ) : null}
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

  const header = <PageHeader subtitle={summary} subtitleRoll={roll} trailing={<BasisToggle by={by} onChange={setBy} />} />;

  if (panes === "two") {
    const lookBackDay = selectedDay ?? dayOf(now);
    return (
      <div className="flex flex-col">
        {header}
        <div className="flex items-start gap-6 pt-2">
          {/* The month stays in view beside a long timeline. */}
          <div className="sticky top-2 flex shrink-0 flex-col pb-6" style={{ width: CALENDAR_PANE_WIDTH }}>
            {calendar("shown")}
            <OnThisDay notes={searching ? [] : onThisDay(notes, by, lookBackDay)} by={by} day={lookBackDay} now={now} />
          </div>
          <div className="min-w-0 flex-1" style={{ maxWidth: TIMELINE_MAX_WIDTH }}>
            <RollSwitcher stateKey={timelineKey} direction={roll}>
              {timeline}
            </RollSwitcher>
          </div>
        </div>
      </div>
    );
  }

  const today = dayOf(now);
  const showingToday = month.getTime() === monthOf(today).getTime() && (selectedDay === null || selectedDay.getTime() === today.getTime());
  return (
    <div className="mx-auto flex w-full flex-col" style={{ maxWidth: TIMELINE_MAX_WIDTH }}>
      {header}
      <MonthBar
        month={month}
        label={`${monthName} ${month.getFullYear()}`}
        open={calendarOpen}
        showingToday={showingToday}
        onToday={() => showMonth(now)}
        onStep={(by) => showMonth(nextMonth(month, by))}
        onToggle={() => setCalendarOpen((open) => !open)}
      />
      <Reveal>{calendarOpen ? <div className="pt-1">{calendar("hidden")}</div> : null}</Reveal>
      {/* A new month or day trades the whole timeline at once rather than folding each day away. */}
      <RollSwitcher stateKey={timelineKey} direction={roll}>
        {timeline}
      </RollSwitcher>
    </div>
  );
}

/** Created or edited: which date files a note. */
function BasisToggle({ by, onChange }: { by: JournalDate; onChange: (by: JournalDate) => void }) {
  const t = useT();
  const segments: { value: JournalDate; label: string; hint: string }[] = [
    { value: "created", label: t.journalCreated, hint: t.journalCreatedHint },
    { value: "edited", label: t.journalEditedLabel, hint: t.journalEditedHint },
  ];
  return (
    <div role="radiogroup" className="relative inline-grid grid-cols-2 rounded-md border border-outline-variant bg-surface p-0.5">
      {/* The highlight slides between the segments, inset from the border. */}
      <span
        aria-hidden
        className="absolute top-0.5 bottom-0.5 left-0.5 w-[calc(50%-2px)] rounded-sm bg-secondary-container transition-transform duration-240 ease-emphasized motion-reduce:transition-none"
        style={{ transform: by === "created" ? "translateX(0)" : "translateX(100%)" }}
      />
      {segments.map((segment) => (
        <Tooltip key={segment.value}>
          <TooltipTrigger asChild>
            <button
              type="button"
              role="radio"
              aria-checked={by === segment.value}
              onClick={() => onChange(segment.value)}
              className={cn(
                "relative h-7 rounded-sm px-3 text-[13px] font-medium transition-colors duration-150 ease-standard outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50",
                by === segment.value ? "text-on-secondary-container" : "text-on-surface-variant hover:text-on-surface",
              )}
            >
              {segment.label}
            </button>
          </TooltipTrigger>
          <TooltipContent>{segment.hint}</TooltipContent>
        </Tooltip>
      ))}
    </div>
  );
}

/** A phone's month line: step between months, or open the month to pick a day. */
function MonthBar({
  month,
  label,
  open,
  showingToday,
  onToday,
  onStep,
  onToggle,
}: {
  month: Date;
  label: string;
  open: boolean;
  showingToday: boolean;
  onToday: () => void;
  onStep: (by: number) => void;
  onToggle: () => void;
}) {
  const t = useT();
  return (
    <div className="flex items-center gap-1 pt-2">
      <button
        type="button"
        aria-expanded={open}
        aria-label={open ? t.hideCalendar : t.showCalendar}
        onClick={onToggle}
        className="flex min-w-0 flex-1 items-center gap-1 rounded-md px-2 py-2 text-left transition-colors duration-150 ease-standard outline-none hover:bg-hover active:bg-pressed focus-visible:ring-[3px] focus-visible:ring-ring/50"
      >
        <RollingText value={month} label={label} className="min-w-0 text-base font-semibold" />
        <ChevronDown aria-hidden className={cn("size-5 shrink-0 text-on-surface-variant transition-transform duration-240 ease-emphasized", open && "rotate-180")} />
      </button>
      <Button
        variant="ghost"
        size="sm"
        tabIndex={showingToday ? -1 : undefined}
        aria-hidden={showingToday || undefined}
        className={cn("transition-opacity duration-150 ease-standard", showingToday && "pointer-events-none opacity-0")}
        onClick={onToday}
      >
        {t.today}
      </Button>
      <IconButton label={t.previousMonth} icon={<ChevronLeft />} onClick={() => onStep(-1)} />
      <IconButton label={t.nextMonth} icon={<ChevronRight />} onClick={() => onStep(1)} />
    </div>
  );
}

/** One day's entries, each a card with its time beside it. */
function DaySection({
  day,
  notes,
  now,
  by,
  onClose,
  closeLabel,
}: {
  day: Date;
  notes: readonly Note[];
  now: Date;
  by: JournalDate;
  /** A way back to the month, for a picked day. */
  onClose: (() => void) | null;
  closeLabel: string;
}) {
  const t = useT();
  const dateFormat = useSettings((s) => s.dateFormat);
  const heading = dayHeading(day, now, {
    today: t.today,
    yesterday: t.yesterday,
    weekdays: calendarNames(t).weekdays,
    formatDate: (d, withYear) => formatDate(d, dateFormat, withYear),
  });
  return (
    <section className="flex flex-col">
      <ReminderGroupHeader
        title={heading.title}
        subtitle={heading.subtitle}
        count={onClose ? null : notes.length}
        highlighted={heading.isToday}
        trailing={
          onClose ? (
            <Button variant="ghost" size="sm" onClick={onClose}>
              <X aria-hidden />
              {closeLabel}
            </Button>
          ) : undefined
        }
      />
      {notes.length === 0 ? <p className="p-4 text-center text-sm text-on-surface-variant">{t.journalNothingThisDay}</p> : null}
      {/* Notes written or deleted while the day is open grow in and fold away rather than popping. */}
      <AnimatePresence initial={false}>
        {notes.map((note) => (
          <PresenceRow key={note.id}>
            <Entry at={journalTime(note, by)} noteId={note.id} />
          </PresenceRow>
        ))}
      </AnimatePresence>
    </section>
  );
}

/**
 * A card with the time it was written (or edited) in the gutter beside it.
 * The gap goes above the card, not below: the card's selection badge hangs
 * past its top corner, and the entry clips while it grows in.
 */
function Entry({ at, noteId }: { at: Date; noteId: string }) {
  const use24h = useSettings((s) => s.use24hTime);
  return (
    <div className="flex items-start pt-2">
      <span className="shrink-0 pl-2 text-xs font-medium text-on-surface-variant tabular-nums" style={{ width: TIME_GUTTER, paddingTop: TIME_TOP_INSET }}>
        {formatClock(at, use24h)}
      </span>
      <div className="min-w-0 flex-1">
        <NoteCard noteId={noteId} variant="list" />
      </div>
    </div>
  );
}

/** Notes from the same date in earlier years. */
function OnThisDay({ notes, by, day, now }: { notes: readonly Note[]; by: JournalDate; day: Date; now: Date }) {
  const t = useT();
  const dateFormat = useSettings((s) => s.dateFormat);
  return (
    <Reveal>
      {notes.length > 0 ? (
        <div>
          <ReminderGroupHeader title={t.onThisDay} subtitle={t.onThisDayHint(formatDate(day, dateFormat, false))} count={notes.length} />
          <ReminderGroup>
            {notes.map((note) => (
              <LookBackRow key={note.id} note={note} at={journalTime(note, by)} now={now} />
            ))}
          </ReminderGroup>
        </div>
      ) : null}
    </Reveal>
  );
}

/** A year-ago note: its year, its title, and how long ago that was. Opens the note. */
function LookBackRow({ note, at, now }: { note: Note; at: Date; now: Date }) {
  const t = useT();
  return (
    <motion.button
      type="button"
      initial={false}
      exit={{ opacity: 0, height: 0 }}
      onClick={(event) => openNote(note.id, event.currentTarget)}
      className="flex w-full items-center gap-2 px-3 py-3 text-left transition-colors duration-150 ease-standard outline-none hover:bg-hover active:bg-pressed focus-visible:bg-hover"
    >
      <span className="w-11 shrink-0 text-xs font-semibold text-primary tabular-nums">{at.getFullYear()}</span>
      <span className="min-w-0 flex-1 truncate text-sm">{lookBackTitle(note, noteProse(note), t.untitledNote)}</span>
      <span className="shrink-0 text-xs text-on-surface-variant">{t.yearsAgo(now.getFullYear() - at.getFullYear())}</span>
    </motion.button>
  );
}

function EmptyMonth({
  notes,
  by,
  month,
  now,
  searching,
  monthName,
  onJump,
}: {
  notes: readonly Note[];
  by: JournalDate;
  month: Date;
  now: Date;
  searching: boolean;
  monthName: string;
  onJump: (month: Date) => void;
}) {
  const t = useT();
  const names = calendarNames(t);
  const latest = latestMonth(notes, by);
  const jump = latest && latest.getTime() !== month.getTime() ? latest : null;
  const message = searching
    ? t.journalNoMatches(monthName)
    : month.getTime() === monthOf(now).getTime()
      ? t.journalNothingThisMonth
      : t.journalNothingIn(`${monthName} ${month.getFullYear()}`);
  return (
    <div className="py-12">
      <EmptyState
        icon={searching ? SearchX : NotebookPen}
        message={message}
        actionLabel={jump ? t.goTo(`${names.months[jump.getMonth()] ?? ""} ${jump.getFullYear()}`) : undefined}
        actionIcon={History}
        onAction={jump ? () => onJump(jump) : undefined}
      />
    </div>
  );
}
