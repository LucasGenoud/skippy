"use client";

import { memo } from "react";

import { DRAWING_WIDTH, type Drawing, type Rect, type Stroke } from "@/lib/state/drawing";

// A drawing at card size (`DrawingPreview` in `drawing/drawing_painter.dart`).
// The whole width of the sheet is always shown, at the same scale and place
// as in the editor, so a new stroke never zooms or recentres the card; only
// the blank sheet above and below the strokes is cropped, and a tall sketch
// is cut at MAX_PREVIEW_ASPECT.

/** The tallest a card's preview grows, as a share of its width. */
const MAX_PREVIEW_ASPECT = 1.25;
/** The shortest, so a single line still reads as a drawing. */
const MIN_PREVIEW_ASPECT = 0.3;
/** Margin kept above and below the strokes, in drawing units. */
const PREVIEW_MARGIN = 40;

/** The slice of the sheet a card shows: full width, from just above the top stroke to just below the lowest. */
export function previewFrame(content: Rect): { top: number; height: number } {
  const top = Math.max(0, content.top - PREVIEW_MARGIN);
  const height = Math.min(DRAWING_WIDTH * MAX_PREVIEW_ASPECT, Math.max(DRAWING_WIDTH * MIN_PREVIEW_ASPECT, content.bottom + PREVIEW_MARGIN - top));
  return { top, height };
}

/**
 * One stroke as SVG path data, in drawing units (`paintStroke`): the line runs
 * through the midpoints between samples with each sample as a control point,
 * which smooths the corners a pen's sampling rate leaves.
 */
export function strokePath(stroke: Stroke): string {
  const points = stroke.points;
  const first = points[0];
  if (!first) {
    return "";
  }
  let d = `M${first.x} ${first.y}`;
  for (let i = 1; i < points.length - 1; i++) {
    const p = points[i]!;
    const q = points[i + 1]!;
    d += `Q${p.x} ${p.y} ${(p.x + q.x) / 2} ${(p.y + q.y) / 2}`;
  }
  const last = points[points.length - 1]!;
  return `${d}L${last.x} ${last.y}`;
}

/** A stroke's colour: its own, or the theme's ink (`currentColor`). */
const colorOf = (stroke: Stroke): string => (stroke.color === null ? "currentColor" : `#${stroke.color.toString(16).padStart(6, "0")}`);

export const DrawingPreview = memo(function DrawingPreview({ drawing }: { drawing: Drawing }) {
  const view = previewFrame(drawing.bounds);
  return (
    <svg
      aria-hidden
      viewBox={`0 ${view.top} ${DRAWING_WIDTH} ${view.height}`}
      preserveAspectRatio="xMidYMin slice"
      className="block w-full text-on-surface"
      style={{ aspectRatio: `${DRAWING_WIDTH} / ${view.height}` }}
    >
      {drawing.strokes.map((stroke, i) =>
        stroke.points.length === 1 ? (
          <circle key={i} cx={stroke.points[0]!.x} cy={stroke.points[0]!.y} r={stroke.width / 2} fill={colorOf(stroke)} />
        ) : (
          <path key={i} d={strokePath(stroke)} fill="none" stroke={colorOf(stroke)} strokeWidth={stroke.width} strokeLinecap="round" strokeLinejoin="round" />
        ),
      )}
    </svg>
  );
});
