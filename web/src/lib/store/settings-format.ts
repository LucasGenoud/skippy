import { calendarNames, L10n } from "@/lib/i18n";
import type { AppDateFormat } from "./settings-options";
import type { SettingsState } from "./settings-state";

// Dates and times written the way the person's settings ask.

const pad2 = (v: number): string => String(v).padStart(2, "0");

/** "18:30" or "6:30 PM". */
export function formatClock(t: Date, use24hTime: boolean): string {
  const m = pad2(t.getMinutes());
  if (use24hTime) {
    return `${pad2(t.getHours())}:${m}`;
  }
  const h = t.getHours() % 12 === 0 ? 12 : t.getHours() % 12;
  return `${h}:${m} ${t.getHours() < 12 ? "AM" : "PM"}`;
}

export function formatDate(d: Date, format: AppDateFormat, withYear = true): string {
  const dd = pad2(d.getDate());
  const mm = pad2(d.getMonth() + 1);
  const month = calendarNames().monthsShort[d.getMonth()] ?? "";
  switch (format) {
    case "monthFirst":
      return `${month} ${d.getDate()}${withYear ? `, ${d.getFullYear()}` : ""}`;
    case "dayFirst":
      return `${d.getDate()} ${month}${withYear ? ` ${d.getFullYear()}` : ""}`;
    case "numericUS":
      return `${mm}/${dd}/${d.getFullYear()}`;
    case "numericEU":
      return `${dd}.${mm}.${d.getFullYear()}`;
    case "iso":
      return `${d.getFullYear()}-${mm}-${dd}`;
  }
}

const MS_PER_DAY = 86_400_000;

/** "Today 9:00 AM", "Tomorrow 18:30", "Jul 24, 2026, 9:00 AM". */
export function reminderLabel(t: Date, s: Pick<SettingsState, "use24hTime" | "dateFormat">, now: Date = new Date()): string {
  const day = new Date(t.getFullYear(), t.getMonth(), t.getDate()).getTime();
  const today = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime();
  const delta = Math.round((day - today) / MS_PER_DAY);
  const clock = formatClock(t, s.use24hTime);
  const l10n = L10n.current;
  if (delta === 0) {
    return l10n.whenToday(clock);
  }
  if (delta === 1) {
    return l10n.whenTomorrow(clock);
  }
  if (delta === -1) {
    return l10n.whenYesterday(clock);
  }
  return `${formatDate(t, s.dateFormat, t.getFullYear() !== now.getFullYear())}, ${clock}`;
}

/** Relative stamp for "Edited …". */
export function editedLabel(t: Date, s: Pick<SettingsState, "use24hTime" | "dateFormat">, now: Date = new Date()): string {
  const diffMs = now.getTime() - t.getTime();
  const minutes = Math.floor(diffMs / 60_000);
  if (diffMs < 60_000) {
    return L10n.current.editedJustNow;
  }
  if (minutes < 60) {
    return L10n.current.editedMinutesAgo(minutes);
  }
  if (diffMs < MS_PER_DAY && now.getDate() === t.getDate()) {
    return formatClock(t, s.use24hTime);
  }
  return formatDate(t, s.dateFormat, t.getFullYear() !== now.getFullYear());
}
