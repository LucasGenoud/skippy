import type { Point, Stroke } from "@/lib/state/drawing";

// A stroke as an SVG path (`drawing_painter.dart`): a curve through the
// midpoints of its samples, so a line drawn with a mouse reads as one smooth
// pen movement rather than a chain of segments. A single sample is a dot.

const round = (n: number): number => Math.round(n * 10) / 10;

export function strokePath(points: readonly Point[]): string {
  const first = points[0];
  if (!first) {
    return "";
  }
  if (points.length === 1) {
    // A zero-length segment draws as a dot under a round cap.
    return `M${round(first.x)} ${round(first.y)}h0.01`;
  }
  let d = `M${round(first.x)} ${round(first.y)}`;
  for (let i = 1; i < points.length - 1; i++) {
    const p = points[i]!;
    const next = points[i + 1]!;
    d += `Q${round(p.x)} ${round(p.y)} ${round((p.x + next.x) / 2)} ${round((p.y + next.y) / 2)}`;
  }
  const last = points[points.length - 1]!;
  return `${d}L${round(last.x)} ${round(last.y)}`;
}

/** The colour a stroke is drawn in: its own, or the theme's ink. */
export function strokeColor(stroke: Pick<Stroke, "color">): string {
  return stroke.color === null ? "currentColor" : rgbHex(stroke.color);
}

/** A 24-bit RGB value as `#rrggbb`. */
export function rgbHex(rgb: number): string {
  return `#${(rgb & 0xffffff).toString(16).padStart(6, "0")}`;
}
