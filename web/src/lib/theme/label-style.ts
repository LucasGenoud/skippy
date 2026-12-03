// Label presentation (`util/label_style.dart`): icon lookup over the curated
// set in glyphs.ts, keyed by a stable string stored with the label, and colour
// resolution for chips.
// Never rename a key: labels that reference it would fall back to the default.

import { FilledTag, Tag, type LucideIcon, type LucideProps } from "@/lib/theme/material-icons";
import { createElement, type CSSProperties } from "react";

import { hexToRgb, rgbaHex } from "./color";
import { GLYPHS, glyphFor } from "./glyphs";

/** The glyph of a label with no icon of its own (`kDefaultLabelIcon`). */
export const DEFAULT_LABEL_ICON: LucideIcon = Tag;

/** Every glyph's icon by key, in picker order (`kLabelIcons`). See glyphs.ts. */
export const LABEL_ICONS: Readonly<Record<string, LucideIcon>> = Object.fromEntries(
  GLYPHS.map((glyph) => [glyph.key, glyph.icon]),
);

/** A label's icon for its key, or the default glyph. */
export function labelIconFor(key: string | null | undefined, filled = false): LucideIcon {
  const glyph = glyphFor(key);
  return filled ? (glyph?.filled ?? FilledTag) : (glyph?.icon ?? DEFAULT_LABEL_ICON);
}

/** A label's icon as an element: `<LabelIcon iconKey="star" className="size-4" />`. */
export function LabelIcon({ iconKey, ...props }: LucideProps & { iconKey: string | null | undefined }) {
  return createElement(labelIconFor(iconKey), props);
}

/** A label's colour as "#RRGGBB", or null when unset or malformed. */
export function labelColor(hex: string | null | undefined): string | null {
  return hexToRgb(hex) ? (hex as string).toUpperCase() : null;
}

// A neutral badge: a translucent surface over whatever the card's fill is, the
// quiet edge, and the text colour. The label's own colour rides in
// `--label-tint` for its icon or dot (`text-(--label-tint)`), so a row of
// chips reads calm and the colour still tells them apart.
const CHIP_FILL = "color-mix(in srgb, var(--surface) 70%, transparent)";
const CHIP_EDGE = "color-mix(in srgb, var(--outline-variant), var(--on-surface) 6%)";

/** Inline colours for a label chip or marker of the given hex (or none). */
export function labelStyle(hex: string | null | undefined): CSSProperties {
  const rgb = hexToRgb(hex);
  return {
    color: "var(--on-surface)",
    backgroundColor: CHIP_FILL,
    borderColor: CHIP_EDGE,
    "--label-tint": rgb ? rgbaHex(rgb, 1).slice(0, 7) : "var(--on-surface-variant)",
  } as CSSProperties;
}
