"use client";

import type { ReactNode } from "react";
import { useDndContext, useDroppable } from "@dnd-kit/core";

import { MonthCalendar } from "@/components/common/month-calendar";
import { useT } from "@/lib/i18n";
import { dayOf, remindersByDay, type ReminderOccurrence } from "@/lib/state/reminder-agenda";
import { firstWeekday, formatDate, useSettings } from "@/lib/store";

import { REMINDER_DRAG_TYPE } from "./reminder-tiles";

// The shared month calendar marked with reminders (`reminder_calendar.dart`).
// With a pointer, a reminder dragged from a list can be dropped on a day to
// move it there, keeping its time.

export const dayDroppableId = (day: Date): string => `day:${day.getTime()}`;

export function ReminderCalendar({
  scheduled,
  now,
  selectedDay,
  onDaySelected,
}: {
  scheduled: readonly ReminderOccurrence[];
  now: Date;
  selectedDay: Date | null;
  onDaySelected: (day: Date) => void;
}) {
  const t = useT();
  const dateFormat = useSettings((s) => s.dateFormat);
  const weekStart = useSettings(firstWeekday);

  const counts = (start: Date, end: Date): ReadonlyMap<number, number> => {
    const byDay = new Map<number, number>();
    for (const [day, reminders] of remindersByDay(scheduled, start, end)) {
      byDay.set(day, reminders.length);
    }
    return byDay;
  };

  return (
    <MonthCalendar
      now={now}
      selectedDay={selectedDay}
      onDaySelected={onDaySelected}
      weekStart={weekStart}
      counts={counts}
      describe={t.remindersCountLower}
      formatDay={(day) => formatDate(day, dateFormat)}
      wrapDay={(day, cell) => <DayDropTarget day={day} cell={cell} />}
    />
  );
}

/** A day that takes a carried reminder, tinted while one hovers it and the drop would move it. */
function DayDropTarget({ day, cell }: { day: Date; cell: (highlighted: boolean) => ReactNode }) {
  const { active } = useDndContext();
  const carried = active?.data.current?.type === REMINDER_DRAG_TYPE ? (active.data.current.occurrence as ReminderOccurrence | undefined) : undefined;
  const accepts = carried !== undefined && dayOf(carried.at).getTime() !== day.getTime();
  const { setNodeRef, isOver } = useDroppable({ id: dayDroppableId(day), data: { type: "day", day }, disabled: !accepts });
  return (
    <div ref={setNodeRef} className="size-full">
      {cell(isOver && accepts)}
    </div>
  );
}
