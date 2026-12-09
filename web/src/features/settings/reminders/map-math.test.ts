import { describe, expect, it } from "vitest";
import { clampZoom, metersPerPixel, MAP_MAX_ZOOM, MAP_MIN_ZOOM, pixelToPoint, pointToPixel, sameSpot } from "./map-math";

describe("map math", () => {
  it("puts null island in the middle of the world", () => {
    expect(pointToPixel({ latitude: 0, longitude: 0 }, 0)).toEqual({ x: 128, y: 128 });
  });

  it("round-trips a point through its pixel", () => {
    const bern = { latitude: 46.948, longitude: 7.4474 };
    expect(sameSpot(pixelToPoint(pointToPixel(bern, 15), 15), bern)).toBe(true);
  });

  it("wraps longitude past the date line", () => {
    const east = pixelToPoint({ x: 256 + 64, y: 128 }, 0);
    expect(east.longitude).toBeCloseTo(-90);
  });

  it("shrinks ground per pixel as it zooms in and towards the poles", () => {
    expect(metersPerPixel(0, 0)).toBeCloseTo(156_543.03392);
    expect(metersPerPixel(0, 1)).toBeCloseTo(metersPerPixel(0, 0) / 2);
    expect(metersPerPixel(60, 0)).toBeCloseTo(metersPerPixel(0, 0) / 2);
  });

  it("keeps zoom within the tiles that exist", () => {
    expect(clampZoom(0)).toBe(MAP_MIN_ZOOM);
    expect(clampZoom(30)).toBe(MAP_MAX_ZOOM);
  });
});
