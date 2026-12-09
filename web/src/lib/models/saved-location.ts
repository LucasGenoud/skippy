import { L10n } from "@/lib/i18n";
import { asObject, optNum, str } from "@/lib/util/json";

// Saved places and the reminders that use them, ported from
// app/lib/models/saved_location.dart. Both live in the personal settings
// document, never on the note: collaborators must not learn someone's home.

export const PLACE_RADIUS_MIN = 50;
export const PLACE_RADIUS_MAX = 5000;
export const PLACE_RADIUS_DEFAULT = 150;

/** iOS monitors at most 20 regions for one app. */
export const LOCATION_REMINDER_CAP = 20;

export interface SavedLocation {
  readonly id: string;
  readonly name: string;
  readonly latitude: number;
  readonly longitude: number;
  readonly radiusMeters: number;
}

export function isValidLocation(l: SavedLocation): boolean {
  return (
    l.id !== "" &&
    l.name.trim() !== "" &&
    l.latitude >= -90 &&
    l.latitude <= 90 &&
    l.longitude >= -180 &&
    l.longitude <= 180 &&
    l.radiusMeters >= PLACE_RADIUS_MIN &&
    l.radiusMeters <= PLACE_RADIUS_MAX
  );
}

export function parseSavedLocation(json: unknown): SavedLocation | null {
  const map = asObject(json);
  if (!map) {
    return null;
  }
  const location: SavedLocation = {
    id: str(map.id).trim(),
    name: str(map.name).trim(),
    latitude: optNum(map.latitude) ?? Number.NaN,
    longitude: optNum(map.longitude) ?? Number.NaN,
    radiusMeters: optNum(map.radius_meters) ?? PLACE_RADIUS_DEFAULT,
  };
  return isValidLocation(location) ? location : null;
}

export function savedLocationToJson(l: SavedLocation): Record<string, unknown> {
  return { id: l.id, name: l.name, latitude: l.latitude, longitude: l.longitude, radius_meters: l.radiusMeters };
}

export const LOCATION_TRIGGERS = ["arrive", "leave"] as const;
export type LocationTrigger = (typeof LOCATION_TRIGGERS)[number];

/**
 * One personal place reminder on a note. A one-shot one comes off once it
 * has fired; a repeating one fires on every later crossing.
 */
export interface LocationReminder {
  readonly noteId: string;
  readonly locationId: string;
  readonly trigger: LocationTrigger;
  readonly repeats: boolean;
}

/** The reminder in words, for a chip: "Every time I arrive". */
export function locationReminderLabel(r: Pick<LocationReminder, "trigger" | "repeats">): string {
  return r.repeats ? L10n.current.placeTriggerEvery(r.trigger) : L10n.current.placeTrigger(r.trigger);
}

export function parseLocationReminder(json: unknown): LocationReminder | null {
  const map = asObject(json);
  if (!map) {
    return null;
  }
  const noteId = str(map.note_id).trim();
  const locationId = str(map.location_id).trim();
  const trigger = LOCATION_TRIGGERS.find((t) => t === map.trigger);
  if (noteId === "" || locationId === "" || !trigger) {
    return null;
  }
  // Reminders saved before repeating existed are one-shot.
  return { noteId, locationId, trigger, repeats: map.repeats === true };
}

export function locationReminderToJson(r: LocationReminder): Record<string, unknown> {
  return { note_id: r.noteId, location_id: r.locationId, trigger: r.trigger, repeats: r.repeats };
}
