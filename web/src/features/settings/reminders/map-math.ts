// Web Mercator, as OpenStreetMap's tiles are cut: a point's pixel position in
// a world 256 px wide at zoom 0, doubling with each zoom level.

export interface MapPoint {
  readonly latitude: number;
  readonly longitude: number;
}

export const MAP_TILE_SIZE = 256;
export const MAP_MIN_ZOOM = 2;
export const MAP_MAX_ZOOM = 19;
export const MAP_INITIAL_ZOOM = 15;

/** Mercator stops short of the poles; past this the map is undefined. */
const MAX_LATITUDE = 85.05112878;
/** Ground metres per pixel at the equator, zoom 0. */
const EQUATOR_METERS_PER_PIXEL = 156_543.03392;

/** Two points closer than this (about 10 cm) are the same spot. */
const SAME_SPOT_EPSILON = 0.000001;

export function clampZoom(zoom: number): number {
  return Math.min(Math.max(zoom, MAP_MIN_ZOOM), MAP_MAX_ZOOM);
}

export function pointToPixel(point: MapPoint, zoom: number): { x: number; y: number } {
  const world = MAP_TILE_SIZE * 2 ** zoom;
  const lat = (Math.max(-MAX_LATITUDE, Math.min(MAX_LATITUDE, point.latitude)) * Math.PI) / 180;
  return {
    x: ((point.longitude + 180) / 360) * world,
    y: ((1 - Math.log(Math.tan(lat) + 1 / Math.cos(lat)) / Math.PI) / 2) * world,
  };
}

/** The point under pixel [p]; longitude wraps round, latitude stops at the map's edge. */
export function pixelToPoint(p: { x: number; y: number }, zoom: number): MapPoint {
  const world = MAP_TILE_SIZE * 2 ** zoom;
  const y = Math.min(Math.max(p.y, 0), world);
  const n = Math.PI - (2 * Math.PI * y) / world;
  // (p.x / world) * 360 is the longitude plus 180, taken round the globe.
  const longitude = (((((p.x / world) * 360) % 360) + 360) % 360) - 180;
  return { latitude: (Math.atan(Math.sinh(n)) * 180) / Math.PI, longitude };
}

export function metersPerPixel(latitude: number, zoom: number): number {
  return (EQUATOR_METERS_PER_PIXEL * Math.cos((latitude * Math.PI) / 180)) / 2 ** zoom;
}

export function sameSpot(a: MapPoint, b: MapPoint): boolean {
  return Math.abs(a.latitude - b.latitude) < SAME_SPOT_EPSILON && Math.abs(a.longitude - b.longitude) < SAME_SPOT_EPSILON;
}
