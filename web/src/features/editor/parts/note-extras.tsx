"use client";

import { useState } from "react";
import { CalendarDays, MapPin, X } from "@/lib/theme/material-icons";
import { AnimatePresence, motion, useReducedMotion } from "motion/react";
import { cn } from "cn";

import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover";
import { REMINDER_POPOVER_CLASS, ReminderPicker, type PlaceOptions, type ReminderValue } from "@/components/common/reminder-picker";
import { locationReminderLabel, type SavedLocation } from "@/lib/models";
import type { Label } from "@/lib/models/note";
import { LabelIcon, labelStyle } from "@/lib/theme/label-style";
import { TRANSITION, transitionFor } from "@/lib/theme/motion";
import { LinkPreviewCard } from "@/features/notes/link-preview-card";
import { useT } from "@/lib/i18n";
import { NoteLabelPicker } from "../label-picker";
import { firstWeekday, useSettings } from "@/lib/store";

// What sits under the note's text: reminder and label chips, and previews of
// the links it holds (`_metaChips`, `_linkPreviews` in editor_screen.dart).

const CHIP = "inline-flex h-7 max-w-full min-w-0 items-center gap-1.5 rounded-md border text-xs font-medium transition-colors duration-150 ease-standard";

function ChipRemove({ label, onRemove }: { label: string; onRemove(): void }) {
  return (
    <button
      type="button"
      aria-label={label}
      onClick={onRemove}
      className="-mr-1 inline-flex size-5 items-center justify-center rounded-xs opacity-70 outline-none hover:bg-on-surface/10 hover:opacity-100 focus-visible:ring-[3px] focus-visible:ring-ring/50"
    >
      <X aria-hidden className="size-3.5" />
    </button>
  );
}

const REMINDER_CHIP = cn(CHIP, "border-outline-variant bg-on-surface/6 pr-2 pl-2 text-on-surface-variant");

/** A reminder's chip content: opens the picker, with a button that clears it. */
function ReminderChip({
  icon: Icon,
  text,
  struck = false,
  reminder,
  readOnly,
  use24h,
  onReminder,
  placeOptions,
  onRemove,
}: {
  icon: typeof CalendarDays;
  text: string;
  struck?: boolean;
  reminder: ReminderValue | null;
  readOnly: boolean;
  use24h: boolean;
  onReminder(value: ReminderValue | null): void;
  placeOptions: PlaceOptions;
  onRemove(): void;
}) {
  const t = useT();
  const weekStart = useSettings(firstWeekday);
  const [open, setOpen] = useState(false);
  return (
    <>
      <Popover open={open} onOpenChange={setOpen}>
        <PopoverTrigger asChild disabled={readOnly}>
          <button type="button" className="inline-flex min-w-0 items-center gap-1.5 outline-none">
            <Icon aria-hidden className="size-3.5 shrink-0" />
            <span className={cn("truncate", struck && "line-through")}>{text}</span>
          </button>
        </PopoverTrigger>
        <PopoverContent className={REMINDER_POPOVER_CLASS} align="start">
          <ReminderPicker
            title={t.setReminder}
            value={reminder}
            use24h={use24h}
            weekStartsOn={weekStart}
            {...placeOptions}
            onChange={(value) => {
              onReminder(value);
              setOpen(false);
            }}
            onPlace={(choice) => {
              placeOptions.onPlace(choice);
              setOpen(false);
            }}
          />
        </PopoverContent>
      </Popover>
      {readOnly ? null : <ChipRemove label={t.removeReminder} onRemove={onRemove} />}
    </>
  );
}

export function MetaChips({
  noteId,
  reminder,
  reminderText,
  labels,
  readOnly,
  use24h,
  onReminder,
  placeOptions,
  placeLocation,
  onRemovePlace,
  onRemoveLabel,
}: {
  noteId: string;
  reminder: ReminderValue | null;
  reminderText: string;
  labels: readonly Label[];
  readOnly: boolean;
  use24h: boolean;
  onReminder(value: ReminderValue | null): void;
  placeOptions: PlaceOptions;
  /** The place the note's place reminder watches; no chip without one. */
  placeLocation: SavedLocation | null;
  onRemovePlace(): void;
  onRemoveLabel(labelId: string): void;
}) {
  const t = useT();
  const place = placeOptions.place;
  const [openedAt] = useState(Date.now);
  const picker = { reminder, readOnly, use24h, onReminder, placeOptions };
  const reduced = useReducedMotion();
  const transition = transitionFor(TRANSITION.fast, reduced);
  const chipMotion = { initial: { opacity: 0, scale: 0.9 }, animate: { opacity: 1, scale: 1 }, exit: { opacity: 0, scale: 0.9 }, transition };
  return (
    <div className="flex flex-wrap gap-2 pt-3">
      <AnimatePresence initial={false} mode="popLayout">
        {reminder ? (
          <motion.span key="reminder" layout {...chipMotion} className={REMINDER_CHIP}>
            <ReminderChip icon={CalendarDays} text={reminderText} struck={reminder.at.getTime() < openedAt} onRemove={() => onReminder(null)} {...picker} />
          </motion.span>
        ) : null}
        {place && placeLocation ? (
          <motion.span key="place" layout {...chipMotion} className={REMINDER_CHIP}>
            <ReminderChip icon={MapPin} text={`${locationReminderLabel(place)} · ${placeLocation.name}`} onRemove={onRemovePlace} {...picker} />
          </motion.span>
        ) : null}
        {labels.map((label) => (
          <motion.span key={label.id} layout {...chipMotion} className={cn(CHIP, label.icon ? "pl-2" : "pl-2.5", "pr-2")} style={labelStyle(label.color)}>
            {readOnly ? (
              <span className="inline-flex min-w-0 items-center gap-1.5">
                <LabelIcon iconKey={label.icon} aria-hidden className="size-3.5 shrink-0 text-(--label-tint)" />
                <span className="truncate">{label.name}</span>
              </span>
            ) : (
              <NoteLabelPicker noteIds={[noteId]}>
                <button type="button" className="inline-flex min-w-0 items-center gap-1.5 outline-none">
                  <LabelIcon iconKey={label.icon} aria-hidden className="size-3.5 shrink-0 text-(--label-tint)" />
                  <span className="truncate">{label.name}</span>
                </button>
              </NoteLabelPicker>
            )}
            {readOnly ? null : <ChipRemove label={t.removeThing(label.name)} onRemove={() => onRemoveLabel(label.id)} />}
          </motion.span>
        ))}
      </AnimatePresence>
    </div>
  );
}

export function LinkPreviews({
  noteId,
  urls,
  summarizing,
  onSummarize,
  onStopSummarize,
}: {
  noteId: string;
  urls: readonly string[];
  summarizing: ReadonlySet<string>;
  onSummarize: ((url: string) => void) | null;
  onStopSummarize(url: string): void;
}) {
  return (
    <div className="mt-3 flex flex-col overflow-hidden rounded-md border border-outline-variant [&>*+*]:border-t [&>*+*]:border-hairline">
      {urls.map((url) => (
        <LinkPreviewCard
          key={url}
          noteId={noteId}
          url={url}
          variant="editor"
          onSummarize={onSummarize ?? undefined}
          onStopSummarize={onStopSummarize}
          summarizing={summarizing.has(url)}
        />
      ))}
    </div>
  );
}
