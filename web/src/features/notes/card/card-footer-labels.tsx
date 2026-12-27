"use client";

import { useEffect, useRef, useState } from "react";
import { cn } from "cn";
import { LabelChip, LabelMarker, LabelOverflowMarker } from "@/components/common/label-chip";
import { type CardTag } from "./card-tags";
import { ASSIGNEE_PX } from "../assignee";
import { observeSize } from "@/lib/browser/observe-size";

/** The assignee's face at the row's end, and the gap before it. */
const ASSIGNEE_ROOM = ASSIGNEE_PX + 8;

/** The footer slot's height. */
export const FOOTER_HEIGHT = 40;

/** The card's side padding (`px-4`). */
const CARD_INSET = 16;
const MARKER_WIDTH = 24;
const MARKER_GAP = 6;
/** Chip padding plus edge, and the icon's room when it has one. */
const CHIP_CHROME = 22;
const CHIP_ICON = 14;

let measureContext: CanvasRenderingContext2D | null | undefined;

function textWidth(text: string, font: string): number {
  if (measureContext === undefined) {
    measureContext = typeof document === "undefined" ? null : document.createElement("canvas").getContext("2d");
  }
  if (!measureContext) {
    return text.length * 6.5;
  }
  measureContext.font = font;
  return measureContext.measureText(text).width;
}

/**
 * At rest the reserved desktop footer shows the labels; the hover row takes
 * their place without moving the card. Too many for the width become markers.
 */
export function FooterLabels({
  labels,
  visible,
  bottom,
  end,
}: {
  labels: readonly CardTag[];
  visible: boolean;
  bottom: number;
  /** What the assignee's face, if any, takes from the row. */
  end: "free" | "assignee";
}) {
  const ref = useRef<HTMLDivElement | null>(null);
  const [width, setWidth] = useState(0);
  const [font, setFont] = useState("500 11px sans-serif");
  useEffect(() => {
    const element = ref.current;
    if (!element) {
      return;
    }
    // Read in the observer's callback, after layout, never while the card mounts.
    return observeSize(element, ({ width: w }) => {
      setFont(`500 11px ${getComputedStyle(element).fontFamily}`);
      setWidth(w);
    });
  }, []);

  const full = labels.reduce((sum, tag, i) => sum + textWidth(tag.name, font) + CHIP_CHROME + (tag.icon ? CHIP_ICON : 0) + (i > 0 ? MARKER_GAP : 0), 1);
  const compact = width > 0 && full > width;
  const slots = Math.floor((width + MARKER_GAP) / (MARKER_WIDTH + MARKER_GAP));
  const overflow = compact && slots > 0 && labels.length > slots;
  const shown = compact ? Math.max(0, Math.min(labels.length, slots - (overflow ? 1 : 0))) : labels.length;

  return (
    <div
      ref={ref}
      aria-hidden={!visible}
      className={cn(
        "pointer-events-none absolute left-4 flex items-center gap-1.5 overflow-hidden transition-opacity duration-150 ease-standard",
        visible ? "opacity-100" : "opacity-0",
      )}
      style={{ bottom, height: FOOTER_HEIGHT, right: CARD_INSET + (end === "assignee" ? ASSIGNEE_ROOM : 0) }}
    >
      {compact
        ? labels.slice(0, shown).map((tag) => <LabelMarker key={tag.id} name={tag.name} color={tag.color} icon={tag.icon} />)
        : labels.map((tag) => <LabelChip key={tag.id} name={tag.name} color={tag.color} icon={tag.icon} className="shrink-0" />)}
      {overflow ? <LabelOverflowMarker count={labels.length - shown} /> : null}
    </div>
  );
}
