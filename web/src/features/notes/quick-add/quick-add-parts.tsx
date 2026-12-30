"use client";

import { useEffect, useState, type ReactNode } from "react";
import { BellPlus, CalendarDays, FileText, MapPin, Plus, X } from "@/lib/theme/material-icons";
import { AnimatePresence, motion } from "motion/react";
import { cn } from "cn";
import { IconButton } from "@/components/common/icon-button";
import { repeatLabel } from "@/lib/models/reminder-repeat";
import { REMINDER_POPOVER_CLASS, ReminderPicker, type PlaceChoice } from "@/components/common/reminder-picker";
import { GrowingTextarea } from "@/features/editor/parts/growing-textarea";
import { locationReminderLabel } from "@/lib/models/saved-location";
import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover";
import { useT } from "@/lib/i18n";
import { firstWeekday, reminderLabel, useLabels, useNotesController, useSettings } from "@/lib/store";
import { LabelIcon, labelStyle } from "@/lib/theme/label-style";
import { TRANSITION } from "@/lib/theme/motion";
import type { Draft } from "./draft";

export function AutoGrowArea({
  ref,
  value,
  placeholder,
  monospace,
  onChange,
}: {
  ref: React.Ref<HTMLTextAreaElement>;
  value: string;
  placeholder: string;
  monospace: boolean;
  onChange: (value: string) => void;
}) {
  const t = useT();
  return (
    <GrowingTextarea
      ref={ref}
      value={value}
      placeholder={placeholder}
      aria-label={t.shareTargetNote}
      onChange={(event) => onChange(event.target.value)}
      className="placeholder:text-on-surface-variant"
      boxClassName={cn("min-h-12 py-2", monospace ? "font-mono text-sm leading-[1.4]" : "text-base leading-[1.4]")}
    />
  );
}

/** Images and files picked while composing, removable until the note is saved. */
export function PendingFiles({ files, onRemove }: { files: readonly File[]; onRemove: (file: File) => void }) {
  const t = useT();
  const [urls] = useState(() => new Map<File, string>());
  useEffect(() => () => urls.forEach((url) => URL.revokeObjectURL(url)), [urls]);
  if (files.length === 0) {
    return null;
  }
  const urlFor = (file: File): string => {
    let url = urls.get(file);
    if (!url) {
      url = URL.createObjectURL(file);
      urls.set(file, url);
    }
    return url;
  };
  return (
    <div className="flex flex-wrap gap-2 pt-2.5">
      <AnimatePresence initial={false}>
        {files.map((file, i) => (
          <motion.div
            key={`${file.name}-${i}`}
            initial={{ opacity: 0, scale: 0.9 }}
            animate={{ opacity: 1, scale: 1 }}
            exit={{ opacity: 0, scale: 0.9 }}
            transition={TRANSITION.fast}
            className="relative"
          >
            {file.type.startsWith("image/") ? (
              <>
                <img src={urlFor(file)} alt={file.name} className="size-[72px] rounded-md object-cover" />
                <button
                  type="button"
                  aria-label={t.removeThing(file.name)}
                  onClick={() => onRemove(file)}
                  className="absolute top-0.5 right-0.5 inline-flex size-5 items-center justify-center rounded-md bg-black/55 text-white outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50"
                >
                  <X aria-hidden className="size-3.5" />
                </button>
              </>
            ) : (
              <span className="inline-flex h-7 max-w-56 items-center gap-1.5 rounded-md border border-outline-variant pr-1 pl-2 text-xs">
                <FileText aria-hidden className="size-4 shrink-0 text-on-surface-variant" />
                <span className="truncate">{file.name}</span>
                <button
                  type="button"
                  aria-label={t.removeThing(file.name)}
                  onClick={() => onRemove(file)}
                  className="inline-flex size-5 items-center justify-center rounded-xs transition-colors duration-150 ease-standard outline-none hover:bg-hover active:bg-pressed focus-visible:ring-[3px] focus-visible:ring-ring/50"
                >
                  <X aria-hidden className="size-3.5" />
                </button>
              </span>
            )}
          </motion.div>
        ))}
      </AnimatePresence>
    </div>
  );
}

/** The reminder and labels the note will be born with, each removable. */
export function MetaChips({
  draft,
  use24h,
  onClearReminder,
  onClearPlace,
  onRemoveLabel,
}: {
  draft: Draft;
  use24h: boolean;
  onClearReminder: () => void;
  onClearPlace: () => void;
  onRemoveLabel: (id: string) => void;
}) {
  const t = useT();
  const labels = useLabels();
  const places = useSettings((s) => s.savedLocations);
  const dateFormat = useSettings((s) => s.dateFormat);
  const location = places.find((l) => l.id === draft.place?.locationId) ?? null;
  const chosen = labels.filter((l) => draft.labelIds.includes(l.id)).sort((a, b) => a.name.toLowerCase().localeCompare(b.name.toLowerCase()));
  if (!draft.reminder && !(draft.place && location) && chosen.length === 0) {
    return null;
  }
  return (
    <div className="flex flex-wrap gap-2 pt-2.5">
      {draft.reminder ? (
        <span className="inline-flex h-7 items-center gap-1.5 rounded-md bg-on-surface/8 pr-1 pl-2 text-xs">
          <CalendarDays aria-hidden className="size-4 text-on-surface-variant" />
          {reminderLabel(draft.reminder.at, { use24hTime: use24h, dateFormat })}
          {draft.reminder.repeat ? ` · ${repeatLabel(draft.reminder.repeat)}` : ""}
          <button
            type="button"
            aria-label={t.removeReminder}
            onClick={onClearReminder}
            className="inline-flex size-5 items-center justify-center rounded-xs transition-colors duration-150 ease-standard outline-none hover:bg-hover active:bg-pressed focus-visible:ring-[3px] focus-visible:ring-ring/50"
          >
            <X aria-hidden className="size-3.5" />
          </button>
        </span>
      ) : null}
      {draft.place && location ? (
        <span className="inline-flex h-7 items-center gap-1.5 rounded-md bg-on-surface/8 pr-1 pl-2 text-xs">
          <MapPin aria-hidden className="size-4 text-on-surface-variant" />
          {`${locationReminderLabel(draft.place)} · ${location.name}`}
          <button
            type="button"
            aria-label={t.removeReminder}
            onClick={onClearPlace}
            className="inline-flex size-5 items-center justify-center rounded-xs transition-colors duration-150 ease-standard outline-none hover:bg-hover active:bg-pressed focus-visible:ring-[3px] focus-visible:ring-ring/50"
          >
            <X aria-hidden className="size-3.5" />
          </button>
        </span>
      ) : null}
      {chosen.map((label) => (
        <span key={label.id} className="inline-flex h-7 items-center gap-1.5 rounded-md border pr-1 pl-2 text-xs" style={labelStyle(label.color)}>
          <LabelIcon iconKey={label.icon} aria-hidden className="size-3.5 text-(--label-tint)" />
          {label.name}
          <button
            type="button"
            aria-label={t.removeThing(label.name)}
            onClick={() => onRemoveLabel(label.id)}
            className="inline-flex size-5 items-center justify-center rounded-xs transition-colors duration-150 ease-standard outline-none hover:bg-hover active:bg-pressed focus-visible:ring-[3px] focus-visible:ring-ring/50"
          >
            <X aria-hidden className="size-3.5" />
          </button>
        </span>
      ))}
    </div>
  );
}

export function ReminderButton({
  value,
  place,
  use24h,
  onChange,
  onPlace,
  onOpenChange,
}: {
  value: Draft["reminder"];
  place: PlaceChoice | null;
  use24h: boolean;
  onChange: (value: Draft["reminder"]) => void;
  onPlace: (place: PlaceChoice) => void;
  onOpenChange: (open: boolean) => void;
}) {
  const t = useT();
  const places = useSettings((s) => s.savedLocations);
  const weekStart = useSettings(firstWeekday);
  const [open, setOpen] = useState(false);
  const set = (next: boolean): void => {
    setOpen(next);
    onOpenChange(next);
  };
  return (
    <Popover open={open} onOpenChange={set}>
      <PopoverTrigger asChild>
        <IconButton label={t.remindMe} size="sm" icon={<BellPlus />} />
      </PopoverTrigger>
      <PopoverContent className={REMINDER_POPOVER_CLASS}>
        <ReminderPicker
          title={t.setReminder}
          value={value}
          use24h={use24h}
          weekStartsOn={weekStart}
          places={places}
          // Shaped like a saved one so the picker opens on it; nothing reads the note id.
          place={place ? { noteId: "", ...place } : null}
          onChange={(next) => {
            onChange(next);
            set(false);
          }}
          onPlace={(next) => {
            onPlace(next);
            set(false);
          }}
        />
      </PopoverContent>
    </Popover>
  );
}

/** Labels for a note that does not exist yet: toggles on a local set, plus creating one. */
export function DraftLabelPicker({
  selected,
  onChange,
  onOpenChange,
  children,
}: {
  selected: readonly string[];
  onChange: (ids: readonly string[]) => void;
  onOpenChange: (open: boolean) => void;
  children: ReactNode;
}) {
  const t = useT();
  const notes = useNotesController();
  const labels = useLabels();
  const [query, setQuery] = useState("");
  const trimmed = query.trim();
  const shown = labels.filter((l) => l.name.toLowerCase().includes(trimmed.toLowerCase()));
  const exact = labels.some((l) => l.name.toLowerCase() === trimmed.toLowerCase());
  const toggle = (id: string): void => onChange(selected.includes(id) ? selected.filter((s) => s !== id) : [...selected, id]);
  return (
    <Popover onOpenChange={onOpenChange}>
      <PopoverTrigger asChild>{children}</PopoverTrigger>
      <PopoverContent className="w-64 p-1">
        <input
          value={query}
          placeholder={t.findOrCreateLabel}
          aria-label={t.findOrCreateLabel}
          onChange={(event) => setQuery(event.target.value)}
          onKeyDown={(event) => {
            if (event.key === "Enter" && trimmed && !exact) {
              const label = notes.createLabel(trimmed);
              toggle(label.id);
              setQuery("");
            }
          }}
          className="mb-1 h-8 w-full rounded-sm bg-transparent px-2 text-sm outline-none placeholder:text-on-surface-variant"
        />
        <div className="max-h-64 overflow-y-auto">
          {shown.map((label) => {
            const on = selected.includes(label.id);
            return (
              <button
                key={label.id}
                type="button"
                role="menuitemcheckbox"
                aria-checked={on}
                onClick={() => toggle(label.id)}
                className="flex h-8 w-full items-center gap-2 rounded-sm px-2 text-left text-sm outline-none hover:bg-hover active:bg-pressed focus-visible:bg-hover"
              >
                <LabelIcon iconKey={label.icon} aria-hidden className="size-4 shrink-0" style={label.color ? { color: label.color } : undefined} />
                <span className="flex-1 truncate">{label.name}</span>
                <span
                  className={cn(
                    "inline-flex size-4 items-center justify-center rounded-check border-2 transition-colors duration-150 ease-standard",
                    on ? "border-primary-container bg-primary-container text-on-primary-container" : "border-outline",
                  )}
                >
                  {on ? (
                    <svg viewBox="0 0 16 16" aria-hidden className="size-3">
                      <path d="M3.5 8.5l3 3 6-7" fill="none" stroke="currentColor" strokeWidth={2} strokeLinecap="round" strokeLinejoin="round" />
                    </svg>
                  ) : null}
                </span>
              </button>
            );
          })}
          {trimmed && !exact ? (
            <button
              type="button"
              onClick={() => {
                const label = notes.createLabel(trimmed);
                toggle(label.id);
                setQuery("");
              }}
              className="flex h-8 w-full items-center gap-2 rounded-sm px-2 text-left text-sm outline-none hover:bg-hover active:bg-pressed focus-visible:bg-hover"
            >
              <Plus aria-hidden className="size-4" />
              <span className="truncate">{t.createQuoted(trimmed)}</span>
            </button>
          ) : null}
          {labels.length === 0 && !trimmed ? <p className="px-2 py-1.5 text-xs text-on-surface-variant">{t.typeToCreateLabel}</p> : null}
        </div>
      </PopoverContent>
    </Popover>
  );
}
