"use client";

import { useState } from "react";
import { MapPinPlus, Place, Trash2 } from "@/lib/theme/material-icons";
import { IconButton } from "@/components/common/icon-button";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { useT } from "@/lib/i18n";
import { PLACE_RADIUS_DEFAULT, PLACE_RADIUS_MAX, PLACE_RADIUS_MIN, type SavedLocation } from "@/lib/models";
import { useSettings, useSettingsController } from "@/lib/store";
import { Field, FormDialog } from "@/components/common/form-dialog";
import { Hint } from "@/components/common/settings-rows";
import { useDialog } from "@/hooks/use-dialog";
import { LocationMapPicker } from "./location-map-picker";
import type { MapPoint } from "./map-math";

// Personal places for place reminders (`saved_locations_section.dart`). A
// phone watches them; any client can name and move them.

/** Where a new place starts: the pin is always what gets saved, moving it is the edit. */
const FALLBACK: MapPoint = { latitude: 46.948, longitude: 7.4474 };
const COORDINATE_DIGITS = 6;
const LIST_DIGITS = 5;

const LATITUDE_RANGE = [-90, 90] as const;
const LONGITUDE_RANGE = [-180, 180] as const;

export function SavedPlacesSection() {
  const t = useT();
  const settings = useSettingsController();
  const places = useSettings((s) => s.savedLocations);
  const editor = useDialog<SavedLocation | "new">();

  return (
    <>
      <Hint>{t.placesHint}</Hint>
      <ul className="flex flex-col gap-0.5">
        {places.map((place) => (
          <li key={place.id} className="flex min-h-14 items-center gap-1 rounded-md pr-1 transition-colors duration-150 ease-standard hover:bg-hover">
            <button
              type="button"
              onClick={() => editor.show(place)}
              className="flex min-w-0 flex-1 items-center gap-4 rounded-md px-3 py-2.5 text-left outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50"
            >
              <Place aria-hidden className="size-5 shrink-0 text-on-surface-variant" />
              <span className="flex min-w-0 flex-col">
                <span className="truncate text-sm text-on-surface">{place.name}</span>
                <span className="text-xs text-on-surface-variant">
                  {`${place.latitude.toFixed(LIST_DIGITS)}, ${place.longitude.toFixed(LIST_DIGITS)} · ${t.placeRadius(Math.round(place.radiusMeters))}`}
                </span>
              </span>
            </button>
            <IconButton size="sm" label={t.deleteThing(place.name)} icon={<Trash2 />} onClick={() => settings.removeSavedLocation(place.id)} />
          </li>
        ))}
      </ul>
      <div className="px-1 pt-1">
        <Button variant="ghost" size="sm" onClick={() => editor.show("new")}>
          <MapPinPlus aria-hidden />
          {t.placeAdd}
        </Button>
      </div>
      {/* Only a phone watches a place. */}
      <Hint>{t.placesMobileOnly}</Hint>
      {editor.value ? (
        <SavedPlaceDialog key={editor.key} place={editor.value === "new" ? null : editor.value} open={editor.open} onOpenChange={editor.onOpenChange} />
      ) : null}
    </>
  );
}

/** [raw] as a number within [min, max], or null. */
function parsedIn(raw: string, min: number, max: number): number | null {
  const trimmed = raw.trim();
  const value = trimmed === "" ? Number.NaN : Number(trimmed);
  return Number.isFinite(value) && value >= min && value <= max ? value : null;
}

/** Create (null) or edit one saved place. */
function SavedPlaceDialog({ place, open, onOpenChange }: { place: SavedLocation | null; open: boolean; onOpenChange: (open: boolean) => void }) {
  const t = useT();
  const settings = useSettingsController();
  const [name, setName] = useState(place?.name ?? "");
  const [latitude, setLatitude] = useState((place?.latitude ?? FALLBACK.latitude).toFixed(COORDINATE_DIGITS));
  const [longitude, setLongitude] = useState((place?.longitude ?? FALLBACK.longitude).toFixed(COORDINATE_DIGITS));
  const [radius, setRadius] = useState(String(Math.round(place?.radiusMeters ?? PLACE_RADIUS_DEFAULT)));
  const [submitted, setSubmitted] = useState(false);

  const lat = parsedIn(latitude, ...LATITUDE_RANGE);
  const lng = parsedIn(longitude, ...LONGITUDE_RANGE);
  const meters = parsedIn(radius, PLACE_RADIUS_MIN, PLACE_RADIUS_MAX);

  // The map shows the last values that parsed: halfway through typing "46.9"
  // the field reads 46, and a map that jumps there and back is unusable.
  const [shown, setShown] = useState<{ point: MapPoint; radius: number }>({
    point: { latitude: lat ?? FALLBACK.latitude, longitude: lng ?? FALLBACK.longitude },
    radius: meters ?? PLACE_RADIUS_DEFAULT,
  });
  const nextShown = { latitude: lat ?? shown.point.latitude, longitude: lng ?? shown.point.longitude };
  if (nextShown.latitude !== shown.point.latitude || nextShown.longitude !== shown.point.longitude || (meters ?? shown.radius) !== shown.radius) {
    setShown({ point: nextShown, radius: meters ?? shown.radius });
  }

  const nameError = submitted && name.trim() === "" ? t.enterName : null;
  const latError = submitted && lat === null ? t.enterValueBetween(...LATITUDE_RANGE) : null;
  const lngError = submitted && lng === null ? t.enterValueBetween(...LONGITUDE_RANGE) : null;
  const radiusError = submitted && meters === null ? t.placeRadiusInvalid : null;

  // Panning is the same edit as typing coordinates, so it writes the same fields.
  const moved = (point: MapPoint): void => {
    setLatitude(point.latitude.toFixed(COORDINATE_DIGITS));
    setLongitude(point.longitude.toFixed(COORDINATE_DIGITS));
  };

  function save() {
    setSubmitted(true);
    if (name.trim() === "" || lat === null || lng === null || meters === null) {
      return;
    }
    const value = { name: name.trim(), latitude: lat, longitude: lng, radiusMeters: meters };
    if (place) {
      settings.updateSavedLocation(place.id, value);
    } else {
      settings.addSavedLocation(value);
    }
    onOpenChange(false);
  }

  return (
    <FormDialog
      open={open}
      onOpenChange={onOpenChange}
      title={place ? t.placeEdit : t.placeAdd}
      onSubmit={save}
      footer={
        <>
          <Button variant="ghost" onClick={() => onOpenChange(false)}>
            {t.cancel}
          </Button>
          <Button onClick={save}>{t.save}</Button>
        </>
      }
    >
      <div className="flex flex-col gap-4">
        <Field label={t.paletteName} htmlFor="place-name" error={nameError}>
          <Input
            id="place-name"
            autoFocus={place === null}
            value={name}
            placeholder={t.placeNameExample}
            aria-invalid={nameError !== null}
            onChange={(e) => setName(e.target.value)}
          />
        </Field>
        <div className="flex flex-col gap-1.5">
          <LocationMapPicker latitude={shown.point.latitude} longitude={shown.point.longitude} radiusMeters={shown.radius} onMoved={moved} />
          <p className="text-xs text-on-surface-variant">{t.placeDragHint}</p>
        </div>
        <div className="grid grid-cols-2 gap-4">
          <Field label={t.latitude} htmlFor="place-latitude" error={latError}>
            <Input id="place-latitude" inputMode="decimal" value={latitude} aria-invalid={latError !== null} onChange={(e) => setLatitude(e.target.value)} />
          </Field>
          <Field label={t.longitude} htmlFor="place-longitude" error={lngError}>
            <Input id="place-longitude" inputMode="decimal" value={longitude} aria-invalid={lngError !== null} onChange={(e) => setLongitude(e.target.value)} />
          </Field>
        </div>
        <Field label={t.placeRadiusLabel} htmlFor="place-radius" helper={t.placeRadiusHint} error={radiusError}>
          <Input id="place-radius" inputMode="numeric" value={radius} aria-invalid={radiusError !== null} onChange={(e) => setRadius(e.target.value)} />
        </Field>
      </div>
    </FormDialog>
  );
}
