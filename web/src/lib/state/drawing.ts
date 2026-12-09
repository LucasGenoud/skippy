// A drawing note's strokes, encoded into its `content`. Ported from
// `state/drawing.dart`.
//
// The wire shape is compact on purpose, since every stroke is stored again in
// each version: `{"v":1,"s":[{"c":16711680,"w":8,"p":[x0,y0,dx1,dy1,...]}]}`,
// with whole-unit coordinates after the first point stored as deltas.

/**
 * Width of the space strokes are recorded in. A drawing is scaled to whatever
 * width shows it, so a sketch made on a phone fills a desktop card the same way.
 */
export const DRAWING_WIDTH = 1000;

/** The shortest sheet a drawing starts as, in drawing units. */
export const DRAWING_MIN_HEIGHT = 750;

/**
 * The largest an encoded drawing may grow. Its content rides in the offline
 * cache, every version and every sync, so it is capped well below the quota.
 */
export const MAX_DRAWING_CHARS = 256 * 1024;

const FORMAT_VERSION = 1;
const PARSED_CAP = 64;

export interface Point {
  readonly x: number;
  readonly y: number;
}

export interface Rect {
  readonly left: number;
  readonly top: number;
  readonly right: number;
  readonly bottom: number;
}

const ZERO_RECT: Rect = { left: 0, top: 0, right: 0, bottom: 0 };

/**
 * One pen stroke. [color] is a 24-bit RGB value, or null for the ink colour,
 * which follows the theme so a sketch stays legible in dark mode.
 */
export interface Stroke {
  readonly color: number | null;
  readonly width: number;
  readonly points: readonly Point[];
}

const distance = (a: Point, b: Point): number => Math.hypot(a.x - b.x, a.y - b.y);

function segmentDistance(p: Point, a: Point, b: Point): number {
  const abx = b.x - a.x;
  const aby = b.y - a.y;
  const lengthSquared = abx * abx + aby * aby;
  if (lengthSquared === 0) {
    return distance(p, a);
  }
  const t = Math.min(1, Math.max(0, ((p.x - a.x) * abx + (p.y - a.y) * aby) / lengthSquared));
  return distance(p, { x: a.x + abx * t, y: a.y + aby * t });
}

/** Whether any part of [stroke] passes within [radius] of [point]. */
export function strokeTouches(stroke: Stroke, point: Point, radius: number): boolean {
  const reach = radius + stroke.width / 2;
  const first = stroke.points[0];
  if (stroke.points.length === 1 && first) {
    return distance(first, point) <= reach;
  }
  for (let i = 1; i < stroke.points.length; i++) {
    if (segmentDistance(point, stroke.points[i - 1]!, stroke.points[i]!) <= reach) {
      return true;
    }
  }
  return false;
}

export class Drawing {
  static readonly empty = new Drawing([]);
  private static readonly parsed = new Map<string, Drawing>();

  constructor(readonly strokes: readonly Stroke[] = []) {}

  get isEmpty(): boolean {
    return this.strokes.length === 0;
  }

  /** How far down the lowest stroke reaches, in drawing units. */
  get contentHeight(): number {
    let bottom = 0;
    for (const stroke of this.strokes) {
      for (const p of stroke.points) {
        bottom = Math.max(bottom, p.y + stroke.width / 2);
      }
    }
    return bottom;
  }

  /** The smallest box holding every stroke, edges included; zero when empty. */
  get bounds(): Rect {
    let box: Rect | null = null;
    for (const stroke of this.strokes) {
      const r = stroke.width / 2;
      for (const p of stroke.points) {
        box =
          box === null
            ? { left: p.x - r, top: p.y - r, right: p.x + r, bottom: p.y + r }
            : {
                left: Math.min(box.left, p.x - r),
                top: Math.min(box.top, p.y - r),
                right: Math.max(box.right, p.x + r),
                bottom: Math.max(box.bottom, p.y + r),
              };
      }
    }
    return box ?? ZERO_RECT;
  }

  add(stroke: Stroke): Drawing {
    return new Drawing([...this.strokes, stroke]);
  }

  /** Removes every stroke within [radius] of [point], or returns this same drawing. */
  eraseAt(point: Point, radius: number): Drawing {
    return this.eraseAlong(point, point, radius);
  }

  /**
   * Removes every stroke within [radius] of the path from [from] to [to]. A
   * pointer reports in jumps, and a fast swipe would otherwise skip over a
   * thin line.
   */
  eraseAlong(from: Point, to: Point, radius: number): Drawing {
    const steps = Math.max(1, Math.ceil(distance(from, to) / radius));
    const probes: Point[] = [];
    for (let i = 0; i <= steps; i++) {
      const t = i / steps;
      probes.push({ x: from.x + (to.x - from.x) * t, y: from.y + (to.y - from.y) * t });
    }
    const kept = this.strokes.filter((s) => !probes.some((p) => strokeTouches(s, p, radius)));
    return kept.length === this.strokes.length ? this : new Drawing(kept);
  }

  /** The note content: empty for no strokes, so a blank sheet is an empty note. */
  encode(): string {
    if (this.strokes.length === 0) {
      return "";
    }
    return JSON.stringify({ v: FORMAT_VERSION, s: this.strokes.map(encodeStroke) });
  }

  /**
   * Reads note content back into strokes; anything unreadable is an empty
   * drawing. The last few results are remembered, as cards decode the same
   * drawings on every paint.
   */
  static parse(content: string): Drawing {
    if (content.trim() === "") {
      return Drawing.empty;
    }
    const known = Drawing.parsed.get(content);
    if (known) {
      Drawing.parsed.delete(content);
      Drawing.parsed.set(content, known);
      return known;
    }
    const drawing = decode(content);
    Drawing.parsed.set(content, drawing);
    if (Drawing.parsed.size > PARSED_CAP) {
      const oldest = Drawing.parsed.keys().next().value;
      if (oldest !== undefined) {
        Drawing.parsed.delete(oldest);
      }
    }
    return drawing;
  }
}

function decode(content: string): Drawing {
  let json: unknown;
  try {
    json = JSON.parse(content);
  } catch {
    return Drawing.empty;
  }
  if (json === null || typeof json !== "object" || !Array.isArray((json as Record<string, unknown>).s)) {
    return Drawing.empty;
  }
  const strokes: Stroke[] = [];
  for (const raw of (json as { s: unknown[] }).s) {
    const stroke = decodeStroke(raw);
    if (stroke) {
      strokes.push(stroke);
    }
  }
  return new Drawing(strokes);
}

function encodeStroke(stroke: Stroke): Record<string, unknown> {
  const coords: number[] = [];
  let lastX = 0;
  let lastY = 0;
  for (const p of stroke.points) {
    const x = Math.round(p.x);
    const y = Math.round(p.y);
    coords.push(x - lastX, y - lastY);
    lastX = x;
    lastY = y;
  }
  const json: Record<string, unknown> = {};
  if (stroke.color !== null) {
    json.c = stroke.color;
  }
  json.w = Math.round(stroke.width);
  json.p = coords;
  return json;
}

function decodeStroke(raw: unknown): Stroke | null {
  if (raw === null || typeof raw !== "object" || Array.isArray(raw)) {
    return null;
  }
  const map = raw as Record<string, unknown>;
  const coords = map.p;
  const width = map.w;
  if (!Array.isArray(coords) || coords.length < 2 || typeof width !== "number") {
    return null;
  }
  const points: Point[] = [];
  let x = 0;
  let y = 0;
  for (let i = 0; i + 1 < coords.length; i += 2) {
    const dx: unknown = coords[i];
    const dy: unknown = coords[i + 1];
    if (typeof dx !== "number" || typeof dy !== "number") {
      return null;
    }
    x += dx;
    y += dy;
    points.push({ x, y });
  }
  const color = map.c;
  return { color: typeof color === "number" && Number.isInteger(color) ? color : null, width, points };
}

/**
 * [points] with the ones that add nothing to the line's shape dropped
 * (Ramer-Douglas-Peucker): a pen samples far more often than a stroke needs.
 */
export function simplifyStroke(points: readonly Point[], tolerance = 1): readonly Point[] {
  if (points.length < 3) {
    return points;
  }
  const keep = new Array<boolean>(points.length).fill(false);
  keep[0] = true;
  keep[points.length - 1] = true;

  // An explicit stack rather than recursion: a long stroke has thousands of samples.
  const spans: [number, number][] = [[0, points.length - 1]];
  while (spans.length > 0) {
    const [first, last] = spans.pop()!;
    let farthest = -1;
    let far = tolerance;
    for (let i = first + 1; i < last; i++) {
      const d = segmentDistance(points[i]!, points[first]!, points[last]!);
      if (d > far) {
        far = d;
        farthest = i;
      }
    }
    if (farthest < 0) {
      continue;
    }
    keep[farthest] = true;
    spans.push([first, farthest], [farthest, last]);
  }
  return points.filter((_, i) => keep[i]);
}
