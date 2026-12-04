"use client";

import { useEffect, useLayoutEffect, useRef, useState, type PointerEvent as ReactPointerEvent } from "react";
import { MapPinFilled, Minus, Plus } from "@/lib/theme/material-icons";
import { IconButton } from "@/components/common/icon-button";
import { useT } from "@/lib/i18n";
import { cn } from "@/lib/utils";
import { clampZoom, metersPerPixel, MAP_INITIAL_ZOOM, MAP_TILE_SIZE, pixelToPoint, pointToPixel, sameSpot, type MapPoint } from "./map-math";

// Where a saved place is, and the handle for moving it (`LocationMapPicker`).
// The pin sits in the middle and the map moves under it: panning, wheel or
// button zoom and tapping all end at the same answer, the map's centre.
// Coordinates are reported when a gesture finishes, not on every frame.
//
// OpenStreetMap's standard tiles: no key, no account, attribution in the
// corner. Offline, the pin and the circle still draw over a plain ground.

const TILE_URL = "https://tile.openstreetmap.org";
const ATTRIBUTION = "© OpenStreetMap contributors";
const DEFAULT_HEIGHT = 220;
/** A press that moves less than this is a tap, which recentres on the spot. */
const TAP_SLOP_PX = 4;

export function LocationMapPicker({
  latitude,
  longitude,
  radiusMeters,
  onMoved,
  height = DEFAULT_HEIGHT,
}: {
  latitude: number;
  longitude: number;
  /** Drawn as a circle round the pin, so "150 m" is a size on the ground. */
  radiusMeters: number;
  onMoved: (point: MapPoint) => void;
  height?: number;
}) {
  const t = useT();
  const root = useRef<HTMLDivElement>(null);
  const [width, setWidth] = useState(0);
  const [center, setCenter] = useState<MapPoint>({ latitude, longitude });
  const [zoom, setZoom] = useState(MAP_INITIAL_ZOOM);
  const drag = useRef<{ id: number; startX: number; startY: number; from: { x: number; y: number }; moved: boolean } | null>(null);
  const [dragging, setDragging] = useState(false);
  const centerRef = useRef(center);
  useLayoutEffect(() => {
    centerRef.current = center;
  }, [center]);

  useLayoutEffect(() => {
    const element = root.current;
    if (!element) {
      return;
    }
    setWidth(element.clientWidth);
    const observer = new ResizeObserver(() => setWidth(element.clientWidth));
    observer.observe(element);
    return () => observer.disconnect();
  }, []);

  // Typed coordinates move the map; a gesture already moved it itself.
  useEffect(() => {
    const incoming = { latitude, longitude };
    if (!sameSpot(incoming, centerRef.current)) {
      setCenter(incoming);
    }
  }, [latitude, longitude]);

  const report = (point: MapPoint): void => {
    if (!sameSpot(point, { latitude, longitude })) {
      onMoved(point);
    }
  };

  // The wheel zooms the map, not the dialog behind it, so it must not be passive.
  useEffect(() => {
    const element = root.current;
    if (!element) {
      return;
    }
    const onWheel = (event: WheelEvent): void => {
      event.preventDefault();
      setZoom((z) => clampZoom(z + (event.deltaY < 0 ? 1 : -1)));
    };
    element.addEventListener("wheel", onWheel, { passive: false });
    return () => element.removeEventListener("wheel", onWheel);
  }, []);

  const onPointerDown = (event: ReactPointerEvent<HTMLDivElement>): void => {
    if (event.button !== 0 || (event.target as HTMLElement).closest("button")) {
      return;
    }
    event.currentTarget.setPointerCapture(event.pointerId);
    drag.current = { id: event.pointerId, startX: event.clientX, startY: event.clientY, from: pointToPixel(center, zoom), moved: false };
  };

  const onPointerMove = (event: ReactPointerEvent<HTMLDivElement>): void => {
    const d = drag.current;
    if (!d || d.id !== event.pointerId) {
      return;
    }
    const dx = event.clientX - d.startX;
    const dy = event.clientY - d.startY;
    if (!d.moved && Math.hypot(dx, dy) < TAP_SLOP_PX) {
      return;
    }
    if (!d.moved) {
      d.moved = true;
      setDragging(true);
    }
    setCenter(pixelToPoint({ x: d.from.x - dx, y: d.from.y - dy }, zoom));
  };

  const onPointerUp = (event: ReactPointerEvent<HTMLDivElement>): void => {
    const d = drag.current;
    if (!d || d.id !== event.pointerId) {
      return;
    }
    drag.current = null;
    setDragging(false);
    if (d.moved) {
      report(centerRef.current);
      return;
    }
    // A tap is a coarse "over there": the map moves to it, under the pin.
    const box = event.currentTarget.getBoundingClientRect();
    const tapped = pixelToPoint({ x: d.from.x + event.clientX - box.left - box.width / 2, y: d.from.y + event.clientY - box.top - box.height / 2 }, zoom);
    setCenter(tapped);
    report(tapped);
  };

  const middle = pointToPixel(center, zoom);
  const left = middle.x - width / 2;
  const top = middle.y - height / 2;
  const tiles = 2 ** zoom;
  const visible: { key: string; x: number; y: number; url: string }[] = [];
  if (width > 0) {
    for (let ty = Math.floor(top / MAP_TILE_SIZE); ty <= Math.floor((top + height) / MAP_TILE_SIZE); ty++) {
      if (ty < 0 || ty >= tiles) {
        continue;
      }
      for (let tx = Math.floor(left / MAP_TILE_SIZE); tx <= Math.floor((left + width) / MAP_TILE_SIZE); tx++) {
        const wrapped = ((tx % tiles) + tiles) % tiles;
        visible.push({
          key: `${zoom}/${tx}/${ty}`,
          x: tx * MAP_TILE_SIZE - left,
          y: ty * MAP_TILE_SIZE - top,
          url: `${TILE_URL}/${zoom}/${wrapped}/${ty}.png`,
        });
      }
    }
  }
  const circle = (2 * radiusMeters) / metersPerPixel(center.latitude, zoom);

  return (
    <div
      ref={root}
      aria-label={t.placeDragHint}
      role="group"
      onPointerDown={onPointerDown}
      onPointerMove={onPointerMove}
      onPointerUp={onPointerUp}
      onPointerCancel={() => {
        drag.current = null;
        setDragging(false);
      }}
      className={cn("relative touch-none overflow-hidden rounded-md bg-surface-container-highest select-none", dragging ? "cursor-grabbing" : "cursor-grab")}
      style={{ height }}
    >
      {visible.map((tile) => (
        // eslint-disable-next-line @next/next/no-img-element -- map tiles, positioned by hand
        <img
          key={tile.key}
          src={tile.url}
          alt=""
          draggable={false}
          referrerPolicy="strict-origin-when-cross-origin"
          onError={(event) => (event.currentTarget.style.visibility = "hidden")}
          className="pointer-events-none absolute max-w-none"
          style={{ left: tile.x, top: tile.y, width: MAP_TILE_SIZE, height: MAP_TILE_SIZE }}
        />
      ))}
      <span
        aria-hidden
        className="pointer-events-none absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 rounded-full border-2 border-primary bg-primary/16"
        style={{ width: circle, height: circle }}
      />
      {/* The pin's tip is what sits on the spot, so it rides above the centre. */}
      <MapPinFilled
        aria-hidden
        className="pointer-events-none absolute top-1/2 left-1/2 size-9 -translate-x-1/2 -translate-y-full text-primary drop-shadow-[0_0_2px_rgba(0,0,0,0.4)]"
      />
      <div className="absolute top-2 right-2 flex flex-col gap-1.5">
        <IconButton
          label={t.mapZoomIn}
          size="sm"
          icon={<Plus />}
          onClick={() => setZoom((z) => clampZoom(z + 1))}
          className="rounded-full bg-surface/90 text-on-surface shadow-card hover:bg-surface"
        />
        <IconButton
          label={t.mapZoomOut}
          size="sm"
          icon={<Minus />}
          onClick={() => setZoom((z) => clampZoom(z - 1))}
          className="rounded-full bg-surface/90 text-on-surface shadow-card hover:bg-surface"
        />
      </div>
      <div className="pointer-events-none absolute inset-x-0 bottom-0 bg-surface/72 px-2 py-0.5 text-right text-2xs text-on-surface-variant">{ATTRIBUTION}</div>
    </div>
  );
}
