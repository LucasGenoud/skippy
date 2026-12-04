"use client";

import { useState, type ReactNode } from "react";
import { useDraggable } from "@dnd-kit/core";
import {
  AlarmClock,
  Archive,
  BellOff,
  CalendarClock,
  Clock,
  EllipsisVertical,
  ListTodo,
  MapPin,
  MapPinOff,
  Navigation,
  Repeat,
} from "@/lib/theme/material-icons";
import { AnimatePresence, motion, useReducedMotion } from "motion/react";
import { cn } from "cn";

import { IconButton } from "@/components/common/icon-button";
import { MenuLabel } from "@/components/common/menu-label";
import { ReminderPicker, type PlaceOptions, type ReminderValue } from "@/components/common/reminder-picker";
import { REPEAT_LABELS } from "@/components/common/reminder-format";
import { Checkbox } from "@/components/ui/checkbox";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuSeparator, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";
import { useBrightness } from "@/features/board/use-viewport";
import { useT } from "@/lib/i18n";
import { openNote } from "@/features/editor/lib/morph";
import { noteDisplayTitle } from "@/lib/state/display-title";
import { locationReminderLabel } from "@/lib/models/saved-location";
import {
  REMINDER_SNOOZES,
  occurrenceKey,
  occurrenceTitle,
  placeName,
  snoozeAfter,
  type PlaceReminder,
  type ReminderOccurrence,
} from "@/lib/state/reminder-agenda";
import { formatClock, reminderLabel, resolveNoteColor, useNote, useNotesController, usePlaceReminder, useSettings, useSettingsController } from "@/lib/store";
import { DURATION, TRANSITION, transitionFor } from "@/lib/theme/motion";
import { displayFill } from "@/lib/theme/palette";

import { completeReminderItem, removePlaceReminder, removeReminder, rescheduleReminder, setNotePlaceReminder, setNoteTimeReminder } from "./reminder-editing";

// The rows of the Reminders view (`reminder_tiles.dart`):
//
//   [leading]  Title that may wrap                    09:00  [...]
//              (icon) meta   (icon) meta
//
// A checklist row's reminder is ticked off right here; a note's opens the
// note. With a pointer, a stored reminder can be carried onto a calendar day.

/** How a row writes its time: under a day header "09:00", elsewhere "Yesterday 09:00". */
export type ReminderTimeStyle = "clock" | "dayAndClock";

export const REMINDER_DRAG_TYPE = "reminder";

/** A rounded surface holding a run of rows; rows that leave fold away. */
export function ReminderGroup({ children }: { children: ReactNode }) {
  return (
    <div className="overflow-hidden rounded-lg border border-hairline bg-surface shadow-card">
      <AnimatePresence initial={false}>{children}</AnimatePresence>
    </div>
  );
}

/** A group's title line: "Today  Wednesday, 7 Oct ........ 3". */
export function ReminderGroupHeader({
  title,
  subtitle,
  count,
  highlighted = false,
  trailing,
}: {
  title: string;
  subtitle?: string;
  count?: number | null;
  highlighted?: boolean;
  trailing?: ReactNode;
}) {
  return (
    <div className="flex min-h-9 items-baseline gap-2 px-2 pt-4 pb-2">
      <h3 className={cn("text-sm font-semibold", highlighted ? "text-primary" : "text-on-surface")}>{title}</h3>
      <span className="min-w-0 flex-1 truncate text-xs text-on-surface-variant">{subtitle}</span>
      {count !== null && count !== undefined ? <span className="text-xs text-on-surface-variant tabular-nums">{count}</span> : null}
      {trailing ? <span className="flex items-center self-center">{trailing}</span> : null}
    </div>
  );
}

function Meta({ icon: Icon, children }: { icon: typeof Clock; children: ReactNode }) {
  return (
    <span className="inline-flex min-w-0 items-center gap-1 text-xs text-on-surface-variant">
      <Icon className="size-3.5 shrink-0" />
      <span className="truncate">{children}</span>
    </span>
  );
}

/** A square in the note's own colour, so a row is recognisable as the card it came from. */
function NoteBadge({ noteId, icon: Icon = AlarmClock }: { noteId: string; icon?: typeof Clock }) {
  const note = useNote(noteId);
  const brightness = useBrightness();
  const stored = useSettings((s) => (note ? resolveNoteColor(s, note.color, brightness) : null));
  const fill = note && stored ? displayFill(note.color, stored, brightness) : stored;
  return (
    <span
      className="grid size-8 place-items-center rounded-md border border-hairline bg-surface-container-highest text-on-surface-variant"
      style={fill ? { background: fill } : undefined}
    >
      <Icon className="size-4" />
    </span>
  );
}

/** The box a checklist row's reminder is ticked off with; the tick lands before the row leaves. */
function CompleteBox({ reminder }: { reminder: ReminderOccurrence }) {
  const t = useT();
  const notes = useNotesController();
  const reduced = useReducedMotion();
  const [checked, setChecked] = useState(false);
  const enabled = !reminder.projected;
  return (
    <Checkbox
      aria-label={t.markDone}
      checked={checked}
      disabled={!enabled}
      className="relative z-[1] size-5"
      onClick={(event) => event.stopPropagation()}
      onCheckedChange={(value) => {
        if (value !== true || checked) {
          return;
        }
        setChecked(true);
        window.setTimeout(() => completeReminderItem(notes, reminder), reduced ? 0 : DURATION.base);
      }}
    />
  );
}

export function ReminderTile({
  reminder,
  now,
  timeStyle = "clock",
  draggable,
}: {
  reminder: ReminderOccurrence;
  now: Date;
  timeStyle?: ReminderTimeStyle;
  draggable: boolean;
}) {
  const t = useT();
  const notes = useNotesController();
  const reduced = useReducedMotion();
  const [editing, setEditing] = useState(false);
  const use24h = useSettings((s) => s.use24hTime);
  const dateFormat = useSettings((s) => s.dateFormat);
  const key = occurrenceKey(reminder);
  const { attributes, listeners, setNodeRef, isDragging } = useDraggable({
    id: key,
    data: { type: REMINDER_DRAG_TYPE, occurrence: reminder },
    disabled: !draggable || reminder.projected,
  });
  const past = reminder.at.getTime() < now.getTime();
  const time = timeStyle === "clock" ? formatClock(reminder.at, use24h) : reminderLabel(reminder.at, { use24hTime: use24h, dateFormat }, now);
  const title = occurrenceTitle(reminder);
  const open = (element: HTMLElement): void => openNote(reminder.note.id, element);

  return (
    <motion.div
      initial={{ height: 0, opacity: 0 }}
      animate={{ height: "auto", opacity: 1 }}
      exit={{ height: 0, opacity: 0 }}
      transition={transitionFor(TRANSITION.base, reduced)}
      className="overflow-hidden"
    >
      <div
        ref={setNodeRef}
        {...attributes}
        {...listeners}
        // The title button is the keyboard path; the whole row is the pointer's.
        tabIndex={-1}
        role={undefined}
        // The editor grows out of this row and shrinks back into it.
        data-note-card={reminder.note.id}
        onClick={(event) => open(event.currentTarget)}
        className={cn(
          "group/tile relative flex min-h-14 cursor-pointer items-center gap-2 py-2 pr-1 pl-2 transition-[background-color,opacity] duration-150 ease-standard hover:bg-hover active:bg-pressed",
          isDragging && "opacity-40",
        )}
      >
        <span className="relative z-[1] grid size-10 shrink-0 place-items-center" onClick={(event) => reminder.item && event.stopPropagation()}>
          {reminder.item ? <CompleteBox key={key} reminder={reminder} /> : <NoteBadge noteId={reminder.note.id} />}
        </span>
        <span className="flex min-w-0 flex-1 flex-col gap-0.5">
          <button
            type="button"
            onClick={(event) => {
              event.stopPropagation();
              const row = event.currentTarget.closest<HTMLElement>("[data-note-card]");
              if (row) {
                open(row);
              }
            }}
            className={cn(
              "line-clamp-2 rounded-xs text-left text-sm outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50",
              past ? "text-on-surface-variant" : "text-on-surface",
            )}
          >
            {title}
          </button>
          {reminder.item || reminder.repeat || reminder.note.archived ? (
            <span className="flex flex-wrap gap-x-3 gap-y-0.5">
              {reminder.item ? <Meta icon={ListTodo}>{noteDisplayTitle(reminder.note)}</Meta> : null}
              {reminder.repeat ? <Meta icon={Repeat}>{REPEAT_LABELS[reminder.repeat]}</Meta> : null}
              {reminder.note.archived ? <Meta icon={Archive}>{t.statsArchived}</Meta> : null}
            </span>
          ) : null}
        </span>
        <span
          className={cn(
            "shrink-0 text-sm font-medium tabular-nums",
            past ? "text-on-surface-variant" : "text-on-surface",
            past && reminder.repeat === null && "line-through",
          )}
        >
          {time}
        </span>
        <span className="relative z-[1]" onClick={(event) => event.stopPropagation()}>
          <TileMenu reminder={reminder} onEdit={() => setEditing(true)} onRemove={() => removeReminder(notes, reminder)} />
        </span>
      </div>
      <EditReminderDialog reminder={reminder} open={editing} onOpenChange={setEditing} />
    </motion.div>
  );
}

function TileMenu({ reminder, onEdit, onRemove }: { reminder: ReminderOccurrence; onEdit(): void; onRemove(): void }) {
  const t = useT();
  const notes = useNotesController();
  // Snoozing a repeating reminder would move the whole series.
  const snoozes = reminder.projected || reminder.repeat !== null ? [] : REMINDER_SNOOZES;
  return (
    <DropdownMenu>
      <DropdownMenuTrigger asChild>
        <IconButton
          label={t.reminderOptions}
          size="sm"
          icon={<EllipsisVertical />}
          className="text-on-surface-variant opacity-0 transition-opacity duration-150 ease-standard group-hover/tile:opacity-100 focus-visible:opacity-100 data-[state=open]:opacity-100 [@media(hover:none)]:opacity-100"
        />
      </DropdownMenuTrigger>
      <DropdownMenuContent align="end" className="min-w-52">
        <DropdownMenuItem onSelect={onEdit}>
          <CalendarClock />
          <MenuLabel label={t.editReminder} />
        </DropdownMenuItem>
        {snoozes.map((snooze) => (
          <DropdownMenuItem key={snooze.id} onSelect={() => rescheduleReminder(notes, reminder, snoozeAfter(snooze.id, new Date()))}>
            <Clock />
            <MenuLabel label={snooze.label} />
          </DropdownMenuItem>
        ))}
        {reminder.projected ? null : (
          <>
            <DropdownMenuSeparator />
            <DropdownMenuItem variant="destructive" onSelect={onRemove}>
              <BellOff />
              <MenuLabel label={t.removeReminder} tone="destructive" />
            </DropdownMenuItem>
          </>
        )}
      </DropdownMenuContent>
    </DropdownMenu>
  );
}

/** The stored reminder behind [reminder] (a forecast turn edits its series). */
function useStoredValue(reminder: ReminderOccurrence): ReminderValue | null {
  const note = useNote(reminder.note.id);
  if (!note) {
    return null;
  }
  const item = reminder.item;
  const stored = item ? note.itemReminders[item.id] : note.reminderAt ? { at: note.reminderAt, repeat: note.reminderRepeat } : undefined;
  if (!stored) {
    return null;
  }
  return stored.repeat ? { at: stored.at, repeat: stored.repeat } : { at: stored.at };
}

export function EditReminderDialog({ reminder, open, onOpenChange }: { reminder: ReminderOccurrence; open: boolean; onOpenChange(open: boolean): void }) {
  const notes = useNotesController();
  const value = useStoredValue(reminder);
  const item = reminder.item;
  if (!item) {
    return <NoteReminderDialog noteId={reminder.note.id} title={occurrenceTitle(reminder)} open={open} onOpenChange={onOpenChange} />;
  }
  const apply = (next: ReminderValue | null): void => {
    onOpenChange(false);
    notes.setItemReminder(reminder.note.id, item.id, next?.at ?? null, next?.repeat ?? null);
  };
  return <ReminderDialog title={occurrenceTitle(reminder)} open={open} onOpenChange={onOpenChange} value={value} onChange={apply} />;
}

/** A note's own reminder, at a time or at a place (`editNoteReminder`). */
function NoteReminderDialog({ noteId, title, open, onOpenChange }: { noteId: string; title: string; open: boolean; onOpenChange(open: boolean): void }) {
  const notes = useNotesController();
  const settings = useSettingsController();
  const note = useNote(noteId);
  const places = useSettings((s) => s.savedLocations);
  const { reminder: place } = usePlaceReminder(noteId);
  const value: ReminderValue | null = note?.reminderAt
    ? note.reminderRepeat
      ? { at: note.reminderAt, repeat: note.reminderRepeat }
      : { at: note.reminderAt }
    : null;
  const placeOptions: PlaceOptions = {
    places,
    place,
    onPlace: (choice) => {
      onOpenChange(false);
      setNotePlaceReminder(notes, settings, noteId, choice);
    },
  };
  const apply = (next: ReminderValue | null): void => {
    onOpenChange(false);
    setNoteTimeReminder(notes, settings, noteId, next);
  };
  return <ReminderDialog title={title} open={open} onOpenChange={onOpenChange} value={value} onChange={apply} placeOptions={placeOptions} />;
}

function ReminderDialog({
  title,
  open,
  onOpenChange,
  value,
  onChange,
  placeOptions,
}: {
  title: string;
  open: boolean;
  onOpenChange(open: boolean): void;
  value: ReminderValue | null;
  onChange(value: ReminderValue | null): void;
  placeOptions?: PlaceOptions;
}) {
  const t = useT();
  const use24h = useSettings((s) => s.use24hTime);
  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent>
        <DialogHeader>
          <DialogTitle className="truncate">{title}</DialogTitle>
          <DialogDescription>{t.editReminder}</DialogDescription>
        </DialogHeader>
        {open ? <ReminderPicker value={value} onChange={onChange} use24h={use24h} {...placeOptions} /> : null}
      </DialogContent>
    </Dialog>
  );
}

/** A note reminded at a saved place (`PlaceReminderTile`). */
export function PlaceReminderTile({ reminder }: { reminder: PlaceReminder }) {
  const t = useT();
  const settings = useSettingsController();
  const reduced = useReducedMotion();
  const [editing, setEditing] = useState(false);
  const title = noteDisplayTitle(reminder.note);
  const open = (element: HTMLElement): void => openNote(reminder.note.id, element);

  return (
    <motion.div
      initial={{ height: 0, opacity: 0 }}
      animate={{ height: "auto", opacity: 1 }}
      exit={{ height: 0, opacity: 0 }}
      transition={transitionFor(TRANSITION.base, reduced)}
      className="overflow-hidden"
    >
      <div
        data-note-card={reminder.note.id}
        onClick={(event) => open(event.currentTarget)}
        className="group/tile relative flex min-h-14 cursor-pointer items-center gap-2 py-2 pr-1 pl-2 transition-colors duration-150 ease-standard hover:bg-hover active:bg-pressed"
      >
        <span className="grid size-10 shrink-0 place-items-center">
          <NoteBadge noteId={reminder.note.id} icon={MapPin} />
        </span>
        <span className="flex min-w-0 flex-1 flex-col gap-0.5">
          <button
            type="button"
            onClick={(event) => {
              event.stopPropagation();
              const row = event.currentTarget.closest<HTMLElement>("[data-note-card]");
              if (row) {
                open(row);
              }
            }}
            className="line-clamp-2 rounded-xs text-left text-sm text-on-surface outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50"
          >
            {title}
          </button>
          <span className="flex flex-wrap gap-x-3 gap-y-0.5">
            <Meta icon={MapPin}>{placeName(reminder)}</Meta>
            <Meta icon={reminder.reminder.repeats ? Repeat : Navigation}>{locationReminderLabel(reminder.reminder)}</Meta>
            {reminder.note.archived ? <Meta icon={Archive}>{t.statsArchived}</Meta> : null}
          </span>
        </span>
        <span className="relative z-[1]" onClick={(event) => event.stopPropagation()}>
          <DropdownMenu>
            <DropdownMenuTrigger asChild>
              <IconButton
                label={t.reminderOptions}
                size="sm"
                icon={<EllipsisVertical />}
                className="text-on-surface-variant opacity-0 transition-opacity duration-150 ease-standard group-hover/tile:opacity-100 focus-visible:opacity-100 data-[state=open]:opacity-100 [@media(hover:none)]:opacity-100"
              />
            </DropdownMenuTrigger>
            <DropdownMenuContent align="end" className="min-w-52">
              <DropdownMenuItem onSelect={() => setEditing(true)}>
                <CalendarClock />
                <MenuLabel label={t.editReminder} />
              </DropdownMenuItem>
              <DropdownMenuSeparator />
              <DropdownMenuItem variant="destructive" onSelect={() => removePlaceReminder(settings, reminder.reminder)}>
                <MapPinOff />
                <MenuLabel label={t.removeReminder} tone="destructive" />
              </DropdownMenuItem>
            </DropdownMenuContent>
          </DropdownMenu>
        </span>
      </div>
      <NoteReminderDialog noteId={reminder.note.id} title={title} open={editing} onOpenChange={setEditing} />
    </motion.div>
  );
}

/** What follows the pointer while a reminder is carried to another day. */
export function ReminderDragPreview({ reminder }: { reminder: ReminderOccurrence }) {
  return (
    <div className="flex max-w-60 cursor-grabbing items-center gap-2 rounded-md border border-outline-variant bg-surface px-3 py-2 shadow-raised">
      <AlarmClock className="size-4 shrink-0 text-primary" />
      <span className="truncate text-sm text-on-surface">{occurrenceTitle(reminder)}</span>
    </div>
  );
}
