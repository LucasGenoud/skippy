"use client";

import { useState } from "react";
import { DropletOff, Ellipsis, type LucideIcon } from "@/lib/theme/material-icons";
import { AnimatePresence, motion } from "motion/react";

import { Input } from "@/components/ui/input";
import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip";
import { ACCENT_PRESETS } from "@/lib/theme/accent";
import { hexToRgb, isDarkColor } from "@/lib/theme/color";
import { GLYPHS, glyphFor, glyphName } from "@/lib/theme/glyphs";
import { DEFAULT_LABEL_ICON, labelColor } from "@/lib/theme/label-style";
import { DURATION, TRANSITION } from "@/lib/theme/motion";
import { normalizeHex } from "@/lib/theme/palette";

import { GLYPH_STRINGS, GlyphBrowser, GlyphCell, type GlyphStrings } from "./glyph-browser";
import { SectionLabel } from "./section-label";
import { Swatch, SwatchCheck } from "./swatch";

/**
 * A label's (or smart view's, or collection's) colour row: a "default" slot
 * and the accent presets. The check takes white or ink to suit the fill.
 */
export function GlyphColorRow({ value, onChange }: { value: string | null; onChange: (hex: string | null) => void }) {
  const current = labelColor(value);
  return (
    <div role="radiogroup" aria-label="Color" className="flex flex-wrap gap-2.5">
      <Swatch label="Default" size="sm" ring="strong" selected={current === null} fill="var(--surface-container-highest)" onSelect={() => onChange(null)}>
        {current === null ? <SwatchCheck className="size-4 text-on-surface-variant" /> : <DropletOff aria-hidden className="size-4 text-on-surface-variant" />}
      </Swatch>
      {ACCENT_PRESETS.map(({ hex, name }) => {
        const rgb = hexToRgb(hex);
        const selected = current === hex;
        return (
          <Swatch key={hex} label={name} size="sm" ring="strong" selected={selected} fill={hex} onSelect={() => onChange(hex)}>
            {selected ? <SwatchCheck className="size-4" color={rgb && isDarkColor(rgb) ? "#FFFFFF" : "#1B1A16"} /> : null}
          </Swatch>
        );
      })}
    </div>
  );
}

/** The inline grid: two rows of eight, "All icons" included. */
const INLINE_ROWS = 2;
const INLINE_COLUMNS = 8;
const CELL_PX = 40;
const CELL_GAP_PX = 8;
/** Less the default slot and "All icons". */
const COMMON = GLYPHS.slice(0, INLINE_ROWS * INLINE_COLUMNS - 2).map((glyph) => glyph.key);

/**
 * The curated icons, two rows of them inline (`IconGrid`): a leading
 * "default" slot (no custom icon), the most common picks, and a last cell that
 * opens the whole set to search and browse.
 *
 *   [def] [*] [flag] [heart] ... [work]
 *   [home] ...            [picked] [All]
 *
 * An icon picked from the full set takes the slot before "All", popping in
 * there rather than shifting the row, so the choice stays in sight. Cells flex
 * up to 40px; the grid never grows wider than eight of them.
 */
export function IconGrid({
  value,
  onChange,
  tint,
  defaultIcon: DefaultIcon = DEFAULT_LABEL_ICON,
  strings,
}: {
  value: string | null;
  onChange: (key: string | null) => void;
  /** "#RRGGBB" the selected cell takes; null uses the muted text colour. */
  tint?: string | null;
  defaultIcon?: LucideIcon;
  strings?: Partial<GlyphStrings>;
}) {
  const text = { ...GLYPH_STRINGS, ...strings };
  const color = labelColor(tint) ?? "var(--on-surface-variant)";
  const [browsing, setBrowsing] = useState(false);
  const known = glyphFor(value) !== undefined;
  const lastKey = known && value !== null && !COMMON.includes(value) ? value : (COMMON.at(-1) ?? "star");
  const last = glyphFor(lastKey);

  return (
    <>
      <div
        role="radiogroup"
        aria-label={text.icon}
        className="grid gap-2"
        style={{
          gridTemplateColumns: `repeat(${INLINE_COLUMNS}, minmax(0, 1fr))`,
          maxWidth: INLINE_COLUMNS * CELL_PX + (INLINE_COLUMNS - 1) * CELL_GAP_PX,
        }}
      >
        <GlyphCell icon={DefaultIcon} name={text.defaultIcon} selected={!known} tint={color} onSelect={() => onChange(null)} />
        {COMMON.slice(0, -1).map((key) => {
          const glyph = glyphFor(key);
          return glyph ? (
            <GlyphCell key={key} icon={glyph.icon} name={glyphName(key)} selected={value === key} tint={color} onSelect={() => onChange(key)} />
          ) : null;
        })}
        <div className="grid">
          <AnimatePresence initial={false}>
            {last ? (
              <motion.div
                key={lastKey}
                className="col-start-1 row-start-1"
                initial={{ opacity: 0, scale: 0 }}
                animate={{ opacity: 1, scale: 1, transition: TRANSITION.pop }}
                exit={{ opacity: 0, scale: 0, transition: TRANSITION.fast }}
              >
                <GlyphCell icon={last.icon} name={glyphName(lastKey)} selected={value === lastKey} tint={color} onSelect={() => onChange(lastKey)} />
              </motion.div>
            ) : null}
          </AnimatePresence>
        </div>
        <MoreCell label={text.allIcons} onSelect={() => setBrowsing(true)} />
      </div>
      <GlyphBrowser
        open={browsing}
        onOpenChange={setBrowsing}
        selected={value}
        tint={tint ?? null}
        strings={strings}
        onPick={(key) => {
          setBrowsing(false);
          onChange(key);
        }}
      />
    </>
  );
}

/** Opens the full set: filled and borderless, a way to more icons rather than one more icon. */
function MoreCell({ label, onSelect }: { label: string; onSelect: () => void }) {
  return (
    <Tooltip delayDuration={DURATION.slow}>
      <TooltipTrigger asChild>
        <button
          type="button"
          aria-label={label}
          onClick={onSelect}
          className="inline-flex aspect-square w-full items-center justify-center rounded-md bg-surface-container-highest text-on-surface-variant transition-colors duration-150 ease-standard outline-none hover:bg-[color-mix(in_srgb,var(--surface-container-highest),var(--on-surface)_6%)] active:bg-[color-mix(in_srgb,var(--surface-container-highest),var(--on-surface)_10%)] focus-visible:ring-[3px] focus-visible:ring-ring/50"
        >
          <Ellipsis aria-hidden className="size-5" />
        </button>
      </TooltipTrigger>
      <TooltipContent>{label}</TooltipContent>
    </Tooltip>
  );
}

/**
 * Colour, an optional custom hex, and icon: the glyph vocabulary labels,
 * smart views and collections share, so the three never drift apart.
 */
export function GlyphPicker({
  color,
  onColorChange,
  icon,
  onIconChange,
  defaultIcon,
  customHex = "shown",
  strings,
}: {
  color: string | null;
  onColorChange: (hex: string | null) => void;
  icon: string | null;
  onIconChange: (key: string | null) => void;
  defaultIcon?: LucideIcon;
  customHex?: "shown" | "hidden";
  /** Interface text, English by default; pass the translations. */
  strings?: Partial<GlyphStrings>;
}) {
  const text = { ...GLYPH_STRINGS, ...strings };
  const [draft, setDraft] = useState(color ?? "");
  const [lastColor, setLastColor] = useState(color);
  if (color !== lastColor) {
    setLastColor(color);
    setDraft(color ?? "");
  }

  return (
    <div className="flex flex-col gap-5">
      <div className="flex flex-col gap-2.5">
        <SectionLabel className="px-0">{text.color}</SectionLabel>
        <GlyphColorRow value={color} onChange={onColorChange} />
        {customHex === "shown" ? (
          <Input
            aria-label={text.customHex}
            placeholder="#RRGGBB"
            value={draft}
            className="w-36 font-mono text-xs"
            onChange={(event) => {
              const text = event.target.value;
              setDraft(text);
              const parsed = normalizeHex(text);
              if (parsed) {
                onColorChange(parsed);
              } else if (!text.trim()) {
                onColorChange(null);
              }
            }}
          />
        ) : null}
      </div>
      <div className="flex flex-col gap-2.5">
        <SectionLabel className="px-0">{text.icon}</SectionLabel>
        <IconGrid value={icon} onChange={onIconChange} tint={color} defaultIcon={defaultIcon} strings={strings} />
      </div>
    </div>
  );
}
