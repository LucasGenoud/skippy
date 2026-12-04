"use client";

import { memo, useRef, useState, type PointerEvent as ReactPointerEvent } from "react";
import { Eraser } from "@/lib/theme/material-icons";
import { cn } from "cn";

import { IconButton } from "@/components/common/icon-button";
import { showAppSnack } from "@/components/common/snack";
import { TooltipProvider } from "@/components/ui/tooltip";
import { useT } from "@/lib/i18n";
import { DRAWING_MIN_HEIGHT, DRAWING_WIDTH, type Drawing, MAX_DRAWING_CHARS, simplifyStroke, type Point, type Stroke } from "@/lib/state/drawing";
import { rgbHex, strokeColor, strokePath } from "./drawing-path";

// A drawing note's sheet (`drawing_canvas.dart`): a pen in three sizes, the
// theme's ink or five colours, and an eraser that takes whole strokes. The
// sheet is recorded DRAWING_WIDTH units wide and scaled to the editor, so a
// sketch looks the same wherever it is shown, and it grows as the drawing
// nears its bottom. The stroke being drawn is written straight into its path
// element, so a pen movement never renders the editor.

const PEN_WIDTHS = [4, 8, 16] as const;
const PEN_COLORS = [0xe5484d, 0xf76b15, 0x30a46c, 0x0090ff, 0x8e4ec6] as const;
/** Samples closer than this (drawing units) add nothing a stroke can show. */
const MIN_SAMPLE_GAP = 2;
const ERASER_RADIUS = 14;
/** Room kept below the lowest stroke, so there is always paper to go on. */
const ROOM_BELOW = 250;
const GROW_STEP = 500;

type Tool = "pen" | "eraser";

function sheetHeightFor(drawing: Drawing, current: number): number {
  const needed = drawing.contentHeight + ROOM_BELOW;
  let height = Math.max(DRAWING_MIN_HEIGHT, current);
  while (height < needed) {
    height += GROW_STEP;
  }
  return height;
}

export function DrawingCanvas({ drawing, onChange }: { drawing: Drawing; onChange: ((drawing: Drawing) => void) | null }) {
  const t = useT();
  const [tool, setTool] = useState<Tool>("pen");
  const [width, setWidth] = useState<number>(PEN_WIDTHS[1]);
  const [color, setColor] = useState<number | null>(null);
  const [erasing, setErasing] = useState<Drawing | null>(null);
  const [sheet, setSheet] = useState(() => sheetHeightFor(drawing, 0));
  const live = useRef<SVGPathElement>(null);
  const gesture = useRef<{ origin: DOMRect; points: Point[]; last: Point } | null>(null);
  const shown = erasing ?? drawing;
  const height = sheetHeightFor(shown, sheet);
  if (height !== sheet) {
    setSheet(height);
  }
  const readOnly = onChange === null;

  const toDrawing = (event: ReactPointerEvent, origin: DOMRect): Point => {
    const scale = origin.width / DRAWING_WIDTH;
    return { x: (event.clientX - origin.left) / scale, y: (event.clientY - origin.top) / scale };
  };

  const erase = (from: Point, to: Point): void => {
    setErasing((current) => {
      const base = current ?? drawing;
      const next = base.eraseAlong(from, to, ERASER_RADIUS);
      return next === base ? current : next;
    });
  };

  const onDown = (event: ReactPointerEvent<HTMLDivElement>): void => {
    if (readOnly || event.button !== 0) {
      return;
    }
    event.preventDefault();
    event.currentTarget.setPointerCapture(event.pointerId);
    // One read per stroke: where the sheet is, to map the pointer onto it.
    const origin = event.currentTarget.getBoundingClientRect();
    const point = toDrawing(event, origin);
    gesture.current = { origin, points: [point], last: point };
    if (tool === "eraser") {
      setErasing(drawing);
      erase(point, point);
      return;
    }
    live.current?.setAttribute("d", strokePath([point]));
  };

  const onMove = (event: ReactPointerEvent<HTMLDivElement>): void => {
    const current = gesture.current;
    if (!current) {
      return;
    }
    const point = toDrawing(event, current.origin);
    if (tool === "eraser") {
      erase(current.last, point);
      current.last = point;
      return;
    }
    if (Math.hypot(point.x - current.last.x, point.y - current.last.y) < MIN_SAMPLE_GAP) {
      return;
    }
    current.points.push(point);
    current.last = point;
    live.current?.setAttribute("d", strokePath(current.points));
  };

  const onEnd = (): void => {
    const current = gesture.current;
    gesture.current = null;
    if (!current || !onChange) {
      return;
    }
    if (tool === "eraser") {
      const erased = erasing;
      setErasing(null);
      if (erased && erased !== drawing) {
        onChange(erased);
      }
      return;
    }
    live.current?.setAttribute("d", "");
    const points = simplifyStroke(current.points);
    if (points.length === 0) {
      return;
    }
    const next = drawing.add({ color, width, points });
    if (next.encode().length > MAX_DRAWING_CHARS) {
      showAppSnack(t.drawingFull);
      return;
    }
    onChange(next);
  };

  const ink = color === null ? "var(--color-on-surface)" : rgbHex(color);
  return (
    <div className="flex flex-col gap-2">
      {readOnly ? null : (
        <TooltipProvider>
          <div className="flex">
            <div className="flex max-w-full items-center overflow-x-auto rounded-lg bg-toolbar-tray p-1 [scrollbar-width:none]">
              {PEN_WIDTHS.map((w, i) => (
                <IconButton
                  key={w}
                  label={t.penSize(i + 1)}
                  active={tool === "pen" && width === w}
                  className="rounded-sm aria-pressed:shadow-[inset_0_0_0_1px_var(--primary)]"
                  onClick={() => {
                    setTool("pen");
                    setWidth(w);
                  }}
                  icon={<span className="rounded-full" style={{ width: 4 + w / 2, height: 4 + w / 2, background: ink }} />}
                />
              ))}
              <span aria-hidden className="mx-1 h-4 w-px shrink-0 bg-hairline" />
              <IconButton
                label={t.eraser}
                active={tool === "eraser"}
                className="shrink-0 rounded-sm [&_svg]:size-5"
                icon={<Eraser />}
                onClick={() => setTool("eraser")}
              />
              <span aria-hidden className="mx-1 h-4 w-px shrink-0 bg-hairline" />
              <IconButton
                label={t.ink}
                active={tool === "pen" && color === null}
                className="rounded-sm aria-pressed:shadow-[inset_0_0_0_1px_var(--primary)]"
                onClick={() => {
                  setTool("pen");
                  setColor(null);
                }}
                icon={<span className="size-[18px] rounded-full bg-on-surface" />}
              />
              {PEN_COLORS.map((c) => (
                <IconButton
                  key={c}
                  label={t.color}
                  active={tool === "pen" && color === c}
                  className="rounded-sm aria-pressed:shadow-[inset_0_0_0_1px_var(--primary)]"
                  onClick={() => {
                    setTool("pen");
                    setColor(c);
                  }}
                  icon={<span className="size-[18px] rounded-full" style={{ background: rgbHex(c) }} />}
                />
              ))}
            </div>
          </div>
        </TooltipProvider>
      )}
      <div
        role="img"
        aria-label={t.kindDrawing}
        className={cn(
          "relative w-full touch-none overflow-hidden rounded-md border border-hairline text-on-surface select-none",
          !readOnly && (tool === "pen" ? "cursor-crosshair" : "cursor-cell"),
        )}
        onPointerDown={onDown}
        onPointerMove={onMove}
        onPointerUp={onEnd}
        onPointerCancel={onEnd}
      >
        {/* Padding in percent of the width keeps the sheet's shape without measuring it, and animates as it grows. */}
        <div aria-hidden className="transition-[padding] duration-240 ease-standard" style={{ paddingBottom: `${(height / DRAWING_WIDTH) * 100}%` }} />
        <svg
          viewBox={`0 0 ${DRAWING_WIDTH} ${height}`}
          preserveAspectRatio="xMinYMin slice"
          className="absolute inset-0 size-full"
          fill="none"
          strokeLinecap="round"
          strokeLinejoin="round"
        >
          <Strokes strokes={shown.strokes} />
          <path ref={live} stroke={color === null ? "currentColor" : rgbHex(color)} strokeWidth={width} />
        </svg>
      </div>
    </div>
  );
}

/** The finished strokes, drawn again only when the drawing changes. */
const Strokes = memo(function Strokes({ strokes }: { strokes: readonly Stroke[] }) {
  return (
    <>
      {strokes.map((stroke, i) => (
        <path key={i} d={strokePath(stroke.points)} stroke={strokeColor(stroke)} strokeWidth={stroke.width} />
      ))}
    </>
  );
});
