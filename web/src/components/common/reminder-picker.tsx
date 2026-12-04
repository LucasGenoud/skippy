"use client";

import { useLayoutEffect, useRef, useState, type ReactNode } from "react";
import { ArrowLeft, CalendarDays, Clock, LooksOne, MapPin, Repeat, Smartphone, Trash2 } from "@/lib/theme/material-icons";
import { AnimatePresence, motion, useReducedMotion } from "motion/react";

import { Button } from "@/components/ui/button";
import { Calendar } from "@/components/ui/calendar";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { RadioGroup, RadioGroupItem } from "@/components/ui/radio-group";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { Segmented } from "@/features/settings/kit/segmented";
import { useT } from "@/lib/i18n";
import { LOCATION_TRIGGERS, type LocationReminder, type LocationTrigger, type SavedLocation } from "@/lib/models";
import { TRANSITION, transitionFor } from "@/lib/theme/motion";

import { formatMediumWhen, REPEAT_LABELS, reminderPresets, type ReminderRepeat, type ReminderValue } from "./reminder-format";

export type { ReminderRepeat, ReminderValue } from "./reminder-format";

/** The popover a picker sits in: it scrolls rather than running off a short window. */
export const REMINDER_POPOVER_CLASS = "w-[360px] max-h-(--radix-popover-content-available-height) overflow-y-auto";

type View = "quick" | "custom";

/** A note is reminded at a time or at a place, never both. */
type Kind = "time" | "place";

/** What the place pane saves. */
export interface PlaceChoice {
  readonly locationId: string;
  readonly trigger: LocationTrigger;
  readonly repeats: boolean;
}

/** The place pane's inputs, as a caller passes them through. */
export interface PlaceOptions {
  readonly places: readonly SavedLocation[];
  readonly place: LocationReminder | null;
  readonly onPlace: (choice: PlaceChoice) => void;
}

const NO_REPEAT = "none";
const MAX_YEARS_AHEAD = 5;
const pad = (n: number): string => String(n).padStart(2, "0");

function startOfDay(date: Date): Date {
  return new Date(date.getFullYear(), date.getMonth(), date.getDate());
}

// Grows and shrinks with its content instead of jumping when the view swaps.
function MeasuredHeight({ children }: { children: ReactNode }) {
  const inner = useRef<HTMLDivElement>(null);
  const [height, setHeight] = useState<number | "auto">("auto");
  const reduced = useReducedMotion();

  useLayoutEffect(() => {
    const element = inner.current;
    if (!element || typeof ResizeObserver === "undefined") {
      return;
    }
    const observer = new ResizeObserver(() => setHeight(element.offsetHeight));
    observer.observe(element);
    return () => observer.disconnect();
  }, []);

  return (
    // The inset keeps focus rings at the edges from being clipped.
    <motion.div animate={{ height }} transition={transitionFor(TRANSITION.base, reduced)} className="-m-1 overflow-hidden">
      <div ref={inner} className="p-1">
        {children}
      </div>
    </motion.div>
  );
}

/**
 * Everything a reminder can be, on one surface (`ReminderPicker`): quick
 * presets, a custom date and time, how it repeats, a saved place, and
 * removing it. A preset applies at once; the custom view and the place pane
 * apply on their save button. Callers place it in a Popover or Dialog and
 * close it from `onChange` / `onPlace`. The place pane shows only when the
 * caller passes saved places and `onPlace`.
 */
export function ReminderPicker({
  value,
  onChange,
  now: nowProp,
  use24h,
  title,
  places = [],
  place = null,
  onPlace,
}: {
  value: ReminderValue | null;
  /** A time, or null for "Remove reminder", which removes a place reminder too. */
  onChange: (value: ReminderValue | null) => void;
  /** The moment presets count from. Defaults to when the picker opened. */
  now?: Date;
  use24h?: boolean;
  /** Heads it where the surface around it has no title of its own (a popover). */
  title?: string;
  places?: readonly SavedLocation[];
  /** The note's place reminder, if it has one. */
  place?: LocationReminder | null;
  onPlace?: (choice: PlaceChoice) => void;
}) {
  const t = useT();
  const reduced = useReducedMotion();
  const [opened] = useState(() => nowProp ?? new Date());
  const now = nowProp ?? opened;
  const offersPlace = places.length > 0 && onPlace !== undefined;
  const [kind, setKind] = useState<Kind>(place && offersPlace ? "place" : "time");
  const [locationId, setLocationId] = useState<string | null>(() =>
    places.some((l) => l.id === place?.locationId) ? place!.locationId : (places[0]?.id ?? null),
  );
  const [trigger, setTrigger] = useState<LocationTrigger>(place?.trigger ?? "arrive");
  const [repeats, setRepeats] = useState(place?.repeats ?? false);
  const [view, setView] = useState<View>("quick");
  const [repeat, setRepeat] = useState<ReminderRepeat | undefined>(value?.repeat);
  const [custom, setCustom] = useState<Date>(() => (value && value.at.getTime() > now.getTime() ? value.at : now));

  const choose = (at: Date): void => onChange(repeat ? { at, repeat } : { at });
  const swap = transitionFor(TRANSITION.fast, reduced);
  const lastDay = new Date(now.getFullYear() + MAX_YEARS_AHEAD, now.getMonth(), now.getDate());

  const quick = (
    <div className="flex flex-col gap-3">
      <div className="text-sm font-medium text-on-surface">{t.quickAdd}</div>
      <div className="grid grid-cols-1 gap-2 sm:grid-cols-2">
        {reminderPresets(now).map((preset) => (
          <button
            key={preset.id}
            type="button"
            onClick={() => choose(preset.at)}
            className="flex flex-col items-start gap-0.5 rounded-md border border-outline-variant bg-surface px-3 py-2.5 text-left transition-colors duration-150 ease-standard outline-none hover:bg-hover active:bg-pressed focus-visible:ring-[3px] focus-visible:ring-ring/50"
          >
            <span className="text-sm text-on-surface">{preset.label}</span>
            <span className="text-xs text-on-surface-variant">{formatMediumWhen(preset.at, use24h)}</span>
          </button>
        ))}
      </div>
      <Button variant="outline" onClick={() => setView("custom")}>
        <CalendarDays />
        {t.customDateTime}
      </Button>
    </div>
  );

  const customView = (
    <div className="flex flex-col gap-3">
      <Button variant="ghost" size="sm" className="self-start" onClick={() => setView("quick")}>
        <ArrowLeft />
        {t.quickReminderOptions}
      </Button>
      <div className="flex items-center gap-3">
        <Label htmlFor="reminder-time" className="text-on-surface-variant">
          {t.remindMeAt}
        </Label>
        <Input
          id="reminder-time"
          type="time"
          className="w-32"
          value={`${pad(custom.getHours())}:${pad(custom.getMinutes())}`}
          onChange={(event) => {
            const [hours, minutes] = event.target.value.split(":").map(Number);
            if (hours === undefined || minutes === undefined || Number.isNaN(hours) || Number.isNaN(minutes)) {
              return;
            }
            setCustom(new Date(custom.getFullYear(), custom.getMonth(), custom.getDate(), hours, minutes));
          }}
        />
      </div>
      <Calendar
        mode="single"
        selected={custom}
        defaultMonth={custom}
        required
        disabled={{ before: startOfDay(now), after: lastDay }}
        onSelect={(date: Date | undefined) => {
          if (date) {
            setCustom(new Date(date.getFullYear(), date.getMonth(), date.getDate(), custom.getHours(), custom.getMinutes()));
          }
        }}
        className="self-center p-0"
      />
      <Button onClick={() => choose(custom)}>{t.saveReminder}</Button>
    </div>
  );

  const placePane = (
    <div className="flex flex-col gap-3">
      <Segmented
        label={t.atAPlace}
        value={trigger}
        onChange={setTrigger}
        options={LOCATION_TRIGGERS.map((value) => ({ value, label: t.placeTrigger(value) }))}
      />
      <div className="flex flex-col gap-1">
        <Segmented
          label={t.repeat}
          value={repeats ? "every" : "once"}
          onChange={(next) => setRepeats(next === "every")}
          options={[
            { value: "once", label: t.once, icon: <LooksOne /> },
            { value: "every", label: t.everyTime, icon: <Repeat /> },
          ]}
        />
        <p className="text-xs text-on-surface-variant">{repeats ? t.placeRepeatsHint : t.placeOnceHint}</p>
      </div>
      <RadioGroup value={locationId ?? ""} onValueChange={setLocationId} className="gap-0" aria-label={t.atAPlace}>
        {places.map((location) => (
          <label
            key={location.id}
            className="flex cursor-pointer items-center gap-3 rounded-md px-2 py-2 transition-colors duration-150 ease-standard hover:bg-hover"
          >
            <RadioGroupItem value={location.id} />
            <span className="flex min-w-0 flex-col">
              <span className="truncate text-sm text-on-surface">{location.name}</span>
              <span className="text-xs text-on-surface-variant">{t.placeRadius(Math.round(location.radiusMeters))}</span>
            </span>
          </label>
        ))}
      </RadioGroup>
      {/* Set here, delivered there: only a phone watches a place. */}
      <p className="flex items-start gap-2 text-xs text-on-surface-variant">
        <Smartphone aria-hidden className="size-4 shrink-0" />
        {t.placeWatchedOnPhone}
      </p>
      <Button
        disabled={locationId === null}
        onClick={() => {
          if (locationId !== null) {
            onPlace?.({ locationId, trigger, repeats });
          }
        }}
      >
        <MapPin />
        {t.saveLocationReminder}
      </Button>
    </div>
  );

  const currentPlace = place ? places.find((l) => l.id === place.locationId) : undefined;
  const placeKind = place ? `${place.trigger}${place.repeats ? "Every" : ""}` : "";
  // Describes the note rather than speaking for the reader.
  const current = place
    ? currentPlace
      ? t.currentlyPlaceAt(placeKind, currentPlace.name)
      : t.currentlyPlace(placeKind)
    : value
      ? t.currentlyAt(formatMediumWhen(value.at, use24h))
      : null;

  const timePane = (
    <div className="flex flex-col gap-4">
      <div className="flex flex-col gap-1.5">
        <Label className="text-xs text-on-surface-variant">{t.repeat}</Label>
        <Select value={repeat ?? NO_REPEAT} onValueChange={(next) => setRepeat(next === NO_REPEAT ? undefined : (next as ReminderRepeat))}>
          <SelectTrigger className="w-full">
            <SelectValue />
          </SelectTrigger>
          <SelectContent position="popper">
            <SelectItem value={NO_REPEAT}>{t.doesNotRepeat}</SelectItem>
            {(Object.keys(REPEAT_LABELS) as ReminderRepeat[]).map((key) => (
              <SelectItem key={key} value={key}>
                {REPEAT_LABELS[key]}
              </SelectItem>
            ))}
          </SelectContent>
        </Select>
      </div>
      <AnimatePresence mode="wait" initial={false}>
        <motion.div key={view} initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }} transition={swap}>
          {view === "quick" ? quick : customView}
        </motion.div>
      </AnimatePresence>
    </div>
  );

  return (
    <div className="flex flex-col gap-4">
      {title || current ? (
        <div className="flex flex-col gap-0.5">
          {title ? <p className="text-base font-semibold text-on-surface">{title}</p> : null}
          {current ? <p className="text-xs text-on-surface-variant">{current}</p> : null}
        </div>
      ) : null}
      {offersPlace ? (
        <Segmented
          label={t.setReminder}
          value={kind}
          onChange={setKind}
          options={[
            { value: "time", label: t.atATime, icon: <Clock /> },
            { value: "place", label: t.atAPlace, icon: <MapPin /> },
          ]}
        />
      ) : null}
      <MeasuredHeight>
        <AnimatePresence mode="wait" initial={false}>
          <motion.div key={kind} initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }} transition={swap}>
            {kind === "place" ? placePane : timePane}
          </motion.div>
        </AnimatePresence>
      </MeasuredHeight>
      {value || place ? (
        <Button variant="ghost" className="self-start text-error hover:text-error" onClick={() => onChange(null)}>
          <Trash2 />
          {t.removeReminder}
        </Button>
      ) : null}
    </div>
  );
}
