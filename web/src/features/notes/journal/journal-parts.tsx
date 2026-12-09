"use client";

import { startOfMonth } from "date-fns";

import { CalendarDays, ChevronDown, ChevronLeft, ChevronRight, History, NotebookPen, SearchX, X } from "@/lib/theme/material-icons";
import { AnimatePresence, motion } from "motion/react";
import { cn } from "cn";
import { EmptyState } from "@/components/common/empty-state";
import { IconButton } from "@/components/common/icon-button";
import { Reveal } from "@/components/common/reveal";
import { RollingText } from "@/components/common/roll-switcher";
import { Button } from "@/components/ui/button";
import { ReminderGroup, ReminderGroupHeader } from "@/features/reminders/reminder-tiles";
import { calendarNames, useT } from "@/lib/i18n";
import { noteProse, type Note } from "@/lib/models/note";
import { openNote } from "@/features/editor/lib/morph";
import { journalTime, latestMonth, type JournalDate } from "@/lib/state/journal";
import { formatClock, formatDate, useSettings } from "@/lib/store";
import { PresenceRow } from "@/components/common/motion-kit";
import { NoteCard } from "../card/note-card";
import { dayHeading, lookBackTitle } from "./journal-rules";

/** The gutter an entry's time sits in, left of its card. */
const TIME_GUTTER = 52;
/** Drops the time level with the first line of text in the card beside it. */
const TIME_TOP_INSET = 14;

/** A phone's month line: step between months, or open the month to pick a day. */
export function MonthBar({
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
        <ChevronDown
          aria-hidden
          className={cn("size-5 shrink-0 text-on-surface-variant transition-transform duration-240 ease-emphasized", open && "rotate-180")}
        />
      </button>
      <IconButton
        label={t.today}
        icon={<CalendarDays />}
        tabIndex={showingToday ? -1 : undefined}
        aria-hidden={showingToday || undefined}
        disabled={showingToday}
        className={cn("transition-opacity duration-150 ease-standard", showingToday && "pointer-events-none opacity-0")}
        onClick={onToday}
      />
      <IconButton label={t.previousMonth} icon={<ChevronLeft />} onClick={() => onStep(-1)} />
      <IconButton label={t.nextMonth} icon={<ChevronRight />} onClick={() => onStep(1)} />
    </div>
  );
}

/** One day's entries, each a card with its time beside it. */
export function DaySection({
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
  onClose?: (() => void) | null;
  closeLabel?: string;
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
export function OnThisDay({ notes, by, day, now }: { notes: readonly Note[]; by: JournalDate; day: Date; now: Date }) {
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

export function EmptyMonth({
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
    : month.getTime() === startOfMonth(now).getTime()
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
