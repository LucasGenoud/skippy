"use client";

import { CalendarDays, Clock, FilePlus2, ListChecks, MarkdownMark, Mic, PenLine, SunMoon, Target, type LucideIcon } from "@/lib/theme/material-icons";
import { Checkbox } from "@/components/ui/checkbox";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { useTouchPrimary, useWide } from "@/hooks/use-media-query";
import { useT, type Messages } from "@/lib/i18n";
import type { NoteKind } from "@/lib/models/note";
import { DATE_FORMATS, formatClock, formatDate, offersKind, useSettings, useSettingsController, type AppDateFormat, type ThemeMode } from "@/lib/store";
import { Hint, SettingsRow, SettingsSection } from "@/components/common/settings-rows";
import { Segmented } from "@/components/common/segmented";
import { AccentColorRow } from "./accent-color";
import { FontSelect } from "./font-select";
import { GridLayoutSection } from "./grid-layout";
import { PaletteSection } from "./palette-section";

const THEME_OPTIONS: readonly { value: ThemeMode; label: (t: Messages) => string }[] = [
  { value: "system", label: (t) => t.settingsThemeAuto },
  { value: "light", label: (t) => t.settingsThemeLight },
  { value: "dark", label: (t) => t.settingsThemeDark },
];

const CLOCK_OPTIONS = [
  { value: "12", label: "12h" },
  { value: "24", label: "24h" },
] as const;

/** The kinds a person may leave out of the new-note buttons; text is always offered. */
const OFFERABLE_KINDS: readonly { kind: NoteKind; icon: LucideIcon; label: (t: Messages) => string }[] = [
  { kind: "checklist", icon: ListChecks, label: (t) => t.kindChecklist },
  { kind: "markdown", icon: MarkdownMark, label: (t) => t.kindMarkdown },
  { kind: "audio", icon: Mic, label: (t) => t.kindAudio },
  { kind: "drawing", icon: PenLine, label: (t) => t.kindDrawing },
  { kind: "tracker", icon: Target, label: (t) => t.kindTracker },
];

/** The kinds a new note may start as, among those on offer: text always first. */
function startKinds(offered: (kind: NoteKind) => boolean): NoteKind[] {
  return (["text", "checklist", "markdown"] as const).filter((k) => k === "text" || offered(k));
}

export function AppearancePage() {
  const t = useT();
  const settings = useSettingsController();
  const dateFormat = useSettings((s) => s.dateFormat);
  const use24h = useSettings((s) => s.use24hTime);
  const now = new Date();

  return (
    <>
      <SettingsSection title={t.settingsTheme}>
        <ThemeRow />
        <AccentColorRow />
        <FontSelect />
      </SettingsSection>
      <SettingsSection title={t.settingsNotesGrid}>
        <GridLayoutSection />
        <StartKindRow />
      </SettingsSection>
      <SettingsSection title={t.settingsNewNoteTypes}>
        <NoteTypesSection />
      </SettingsSection>
      <SettingsSection title={t.settingsNoteColors}>
        <PaletteSection />
      </SettingsSection>
      <SettingsSection title={t.settingsDateTime}>
        <div className="flex items-center gap-4 px-3 py-2.5">
          <CalendarDays aria-hidden className="size-5 shrink-0 text-on-surface-variant" />
          <span className="flex min-w-0 flex-1 flex-col">
            <label htmlFor="settings-date-format" className="text-sm text-on-surface">
              {t.settingsDateFormat}
            </label>
            <span className="text-xs text-on-surface-variant">{t.settingsDateToday(formatDate(now, dateFormat))}</span>
          </span>
          <Select value={dateFormat} onValueChange={(v) => settings.setDateFormat(v as AppDateFormat)}>
            <SelectTrigger id="settings-date-format" className="w-44 sm:w-56">
              <SelectValue />
            </SelectTrigger>
            <SelectContent>
              {DATE_FORMATS.map((f) => (
                <SelectItem key={f.id} value={f.id}>
                  {f.label} ({f.example})
                </SelectItem>
              ))}
            </SelectContent>
          </Select>
        </div>
        <SettingsRow
          icon={Clock}
          title={t.settingsTimeFormat}
          subtitle={t.settingsTimeNow(formatClock(now, use24h))}
          trailing={
            <Segmented label={t.settingsTimeFormat} value={use24h ? "24" : "12"} onChange={(v) => settings.setUse24hTime(v === "24")} options={CLOCK_OPTIONS} />
          }
        />
      </SettingsSection>
    </>
  );
}

/**
 * The theme choice: beside its title where there is room, under it on a
 * phone, where three segments would push a longer language (French "Thème |
 * Auto Clair Sombre") past the screen's edge.
 */
function ThemeRow() {
  const t = useT();
  const settings = useSettingsController();
  const themeMode = useSettings((s) => s.themeMode);
  const wide = useWide();
  const choice = (
    <Segmented
      label={t.settingsTheme}
      value={themeMode}
      onChange={(v) => settings.setThemeMode(v)}
      options={THEME_OPTIONS.map((o) => ({ value: o.value, label: o.label(t) }))}
    />
  );
  if (wide) {
    return <SettingsRow icon={SunMoon} title={t.settingsTheme} trailing={choice} />;
  }
  return (
    <>
      <SettingsRow icon={SunMoon} title={t.settingsTheme} />
      <div className="px-3 pb-2 pl-12">{choice}</div>
    </>
  );
}

/**
 * What a new note from the composer or the N shortcut starts as. A touch
 * screen picks a kind from the new-note button every time, so it is not
 * offered there, nor when text is the only kind left.
 */
function StartKindRow() {
  const t = useT();
  const settings = useSettingsController();
  const touch = useTouchPrimary();
  const kind = useSettings((s) => s.defaultNoteKind);
  const kinds = useSettings(
    (s) => startKinds((k) => offersKind(s, k)),
    (a, b) => a.length === b.length && a.every((k, i) => k === b[i]),
  );
  if (touch || kinds.length < 2) {
    return null;
  }
  const names: Partial<Record<NoteKind, string>> = { text: t.settingsKindText, checklist: t.settingsKindList, markdown: t.kindMarkdown };
  return (
    <SettingsRow
      icon={FilePlus2}
      title={t.settingsNewNotesStartAs}
      subtitle={t.settingsNewNotesStartAsHint}
      trailing={
        <Segmented
          label={t.settingsNewNotesStartAs}
          value={kinds.includes(kind) ? kind : "text"}
          onChange={(v) => settings.setDefaultNoteKind(v)}
          options={kinds.map((k) => ({ value: k, label: names[k] ?? k }))}
        />
      }
    />
  );
}

/** Which kinds the new-note buttons offer; notes already written are not affected. */
function NoteTypesSection() {
  const t = useT();
  const settings = useSettingsController();
  const hidden = useSettings((s) => s.hiddenNoteKinds);
  return (
    <>
      <Hint>{t.settingsNewNoteTypesHint}</Hint>
      {OFFERABLE_KINDS.map(({ kind, icon: Icon, label }) => {
        const id = `settings-kind-${kind}`;
        return (
          <label
            key={kind}
            htmlFor={id}
            className="flex min-h-12 cursor-pointer items-center gap-4 rounded-md px-3 py-2 transition-colors duration-150 ease-standard hover:bg-hover"
          >
            <Icon aria-hidden className="size-5 shrink-0 text-on-surface-variant" />
            <span className="flex-1 text-sm text-on-surface">{label(t)}</span>
            <Checkbox id={id} checked={!hidden.includes(kind)} onCheckedChange={(v) => settings.setKindOffered(kind, v === true)} />
          </label>
        );
      })}
    </>
  );
}
