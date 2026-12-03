"use client"

import { useRef, useState, type ReactNode, type RefObject } from "react"
import { LayoutGrid, Search, SearchX, X, type LucideIcon } from "@/lib/theme/material-icons"
import { AnimatePresence, motion, useReducedMotion } from "motion/react"
import { cn } from "cn"

import { Dialog, DialogContent, DialogDescription, DialogTitle } from "@/components/ui/dialog"
import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip"
import { GLYPH_CATEGORIES, GLYPHS, glyphMatches, glyphName, type Glyph, type GlyphCategory } from "@/lib/theme/glyphs"
import { labelColor } from "@/lib/theme/label-style"
import { DURATION, TRANSITION, transitionFor } from "@/lib/theme/motion"

import { SectionLabel } from "./section-label"

/** The interface text of the glyph picker and browser, English by default. */
export interface GlyphStrings {
  color: string
  icon: string
  customHex: string
  defaultIcon: string
  allIcons: string
  chooseIcon: string
  iconsCount: (count: number) => string
  searchIcons: string
  clear: string
  all: string
  noIconsMatch: (query: string) => string
  /** A category's name; English names come from GLYPH_CATEGORIES. */
  category: (id: GlyphCategory) => string
}

export const GLYPH_STRINGS: GlyphStrings = {
  color: "Color",
  icon: "Icon",
  customHex: "Custom hex",
  defaultIcon: "Default",
  allIcons: "All icons",
  chooseIcon: "Choose an icon",
  iconsCount: (count) => `${count} icons`,
  searchIcons: "Search icons",
  clear: "Clear",
  all: "All",
  noIconsMatch: (query) => `No icons match "${query}"`,
  category: (id) => GLYPH_CATEGORIES.find((c) => c.id === id)?.label ?? id,
}

/** Phones keep the icons in view until someone asks to type. */
const FINE_POINTER = "(pointer: fine)"

/**
 * One icon to pick (`_GlyphCell`): a square with a quiet edge that, chosen,
 * fills with the tint at 18% and rings in it while the glyph takes it, all
 * over FAST rather than snapping. The ring is an inset shadow, so thickening
 * it never nudges the glyph. Its name is the tooltip and accessible label.
 */
export function GlyphCell({
  icon: Icon,
  name,
  selected,
  tint,
  onSelect,
}: {
  icon: LucideIcon
  name: string
  selected: boolean
  /** A CSS colour: the label's hex, or a token such as var(--on-surface-variant). */
  tint: string
  onSelect: () => void
}) {
  return (
    <Tooltip delayDuration={DURATION.slow}>
      <TooltipTrigger asChild>
        <button
          type="button"
          role="radio"
          aria-checked={selected}
          aria-label={name}
          onClick={onSelect}
          className="inline-flex aspect-square w-full items-center justify-center rounded-md transition-[background-color,box-shadow,color] duration-150 ease-standard outline-none hover:bg-hover focus-visible:ring-[3px] focus-visible:ring-ring/50"
          style={
            selected
              ? { color: tint, boxShadow: `inset 0 0 0 2px ${tint}`, backgroundColor: `color-mix(in srgb, ${tint} 18%, transparent)` }
              : { color: "var(--on-surface)", boxShadow: "inset 0 0 0 1px var(--outline-variant)" }
          }
        >
          <Icon aria-hidden className="size-5" />
        </button>
      </TooltipTrigger>
      <TooltipContent>{name}</TooltipContent>
    </Tooltip>
  )
}

/**
 * Every curated icon, to search by name and browse by category
 * (`IconBrowser`). A wide window gets a dialog with the categories in a rail
 * beside the grid; a phone a sheet three quarters high, the categories in a
 * strip that scrolls under the thumb.
 *
 *   wide                                 narrow
 *   +----------+-------------------+    | [Search icons        ] |
 *   | All      | [Search icons   ] |    | [All][Essentials][...] |
 *   | Essent.. | Essentials        |    | [] [] [] [] [] [] []   |
 *   | Work     | [] [] [] [] [] [] |    | [] [] [] [] [] [] []   |
 *   +----------+-------------------+
 *
 * Picking an icon calls `onPick`; the caller closes the browser.
 */
export function GlyphBrowser({
  open,
  onOpenChange,
  selected,
  tint,
  onPick,
  strings,
}: {
  open: boolean
  onOpenChange: (open: boolean) => void
  selected: string | null
  /** "#RRGGBB" the selected cell takes; null uses the muted text colour. */
  tint: string | null
  onPick: (key: string) => void
  strings?: Partial<GlyphStrings>
}) {
  const text = { ...GLYPH_STRINGS, ...strings }
  const search = useRef<HTMLInputElement>(null)
  const [query, setQuery] = useState("")
  // Null browses every category at once.
  const [category, setCategory] = useState<GlyphCategory | null>(null)
  const color = labelColor(tint) ?? "var(--on-surface-variant)"
  const trimmed = query.trim()

  // Choosing a category browses it; a leftover search would hide it.
  const choose = (next: GlyphCategory | null): void => {
    setCategory(next)
    setQuery("")
  }
  const shownCategory = trimmed ? undefined : category

  return (
    <Dialog
      open={open}
      onOpenChange={(next) => {
        onOpenChange(next)
        if (!next) {
          setQuery("")
          setCategory(null)
        }
      }}
    >
      <DialogContent
        onOpenAutoFocus={(event) => {
          event.preventDefault()
          if (window.matchMedia(FINE_POINTER).matches) {
            search.current?.focus()
          }
        }}
        className="flex h-[min(560px,80dvh)] flex-col gap-0 overflow-hidden p-0 sm:max-w-[640px] max-sm:top-auto max-sm:h-[75dvh] max-sm:rounded-t-xl max-sm:pt-0"
      >
        <div className="flex flex-col gap-1 p-modal pr-12 pb-2">
          <DialogTitle>{text.chooseIcon}</DialogTitle>
          <DialogDescription>{text.iconsCount(GLYPHS.length)}</DialogDescription>
        </div>
        <div className="flex min-h-0 flex-1">
          <nav aria-label={text.icon} className="w-[188px] shrink-0 overflow-y-auto py-modal pl-3 max-sm:hidden">
            <CategoryRow icon={LayoutGrid} label={text.all} selected={shownCategory === null} onSelect={() => choose(null)} />
            {GLYPH_CATEGORIES.map((c) => (
              <CategoryRow key={c.id} icon={c.icon} label={text.category(c.id)} selected={shownCategory === c.id} onSelect={() => choose(c.id)} />
            ))}
          </nav>
          <div className="flex min-w-0 flex-1 flex-col">
            <div className="px-modal pt-0 pb-2 sm:pt-modal sm:pl-4">
              <SearchField inputRef={search} value={query} onChange={setQuery} placeholder={text.searchIcons} clearLabel={text.clear} />
            </div>
            <div className="flex h-10 shrink-0 items-center gap-2 overflow-x-auto px-modal sm:hidden">
              <CategoryChip label={text.all} selected={shownCategory === null} onSelect={() => choose(null)} />
              {GLYPH_CATEGORIES.map((c) => (
                <CategoryChip key={c.id} label={text.category(c.id)} selected={shownCategory === c.id} onSelect={() => choose(c.id)} />
              ))}
            </div>
            <Results
              query={trimmed}
              category={category}
              selected={selected}
              tint={color}
              onPick={onPick}
              text={text}
            />
          </div>
        </div>
      </DialogContent>
    </Dialog>
  )
}

/** The grid under the search, cross-fading over FAST when what it shows changes. */
function Results({
  query,
  category,
  selected,
  tint,
  onPick,
  text,
}: {
  query: string
  category: GlyphCategory | null
  selected: string | null
  tint: string
  onPick: (key: string) => void
  text: GlyphStrings
}) {
  const reduced = useReducedMotion()
  let key: string
  let body: ReactNode
  if (query) {
    const found = GLYPHS.filter((glyph) => glyphMatches(glyph, query))
    key = found.length ? "search" : `none-${query}`
    body = found.length ? (
      <Grid glyphs={found} selected={selected} tint={tint} onPick={onPick} />
    ) : (
      <div className="flex flex-col items-center gap-3 p-12 text-center text-sm text-on-surface-variant">
        <SearchX aria-hidden className="size-8" />
        {text.noIconsMatch(query)}
      </div>
    )
  } else {
    key = category ?? "all"
    const categories = category ? GLYPH_CATEGORIES.filter((c) => c.id === category) : GLYPH_CATEGORIES
    body = categories.map((c) => (
      <section key={c.id}>
        {category === null ? <SectionLabel className="px-1 pt-3 pb-2">{text.category(c.id)}</SectionLabel> : null}
        <Grid glyphs={GLYPHS.filter((glyph) => glyph.category === c.id)} selected={selected} tint={tint} onPick={onPick} />
      </section>
    ))
  }

  return (
    <div className="grid min-h-0 flex-1">
      <AnimatePresence initial={false}>
        <motion.div
          key={key}
          className="col-start-1 row-start-1 min-h-0 overflow-y-auto px-modal pt-1 pb-modal sm:pl-4"
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          exit={{ opacity: 0 }}
          transition={transitionFor(TRANSITION.fast, reduced)}
        >
          {body}
        </motion.div>
      </AnimatePresence>
    </div>
  )
}

function Grid({
  glyphs,
  selected,
  tint,
  onPick,
}: {
  glyphs: readonly Glyph[]
  selected: string | null
  tint: string
  onPick: (key: string) => void
}) {
  return (
    <div role="radiogroup" className="grid grid-cols-[repeat(auto-fill,minmax(40px,1fr))] gap-2">
      {glyphs.map((glyph) => (
        <GlyphCell
          key={glyph.key}
          icon={glyph.icon}
          name={glyphName(glyph.key)}
          selected={glyph.key === selected}
          tint={tint}
          onSelect={() => onPick(glyph.key)}
        />
      ))}
    </div>
  )
}

function SearchField({
  inputRef,
  value,
  onChange,
  placeholder,
  clearLabel,
}: {
  inputRef: RefObject<HTMLInputElement | null>
  value: string
  onChange: (value: string) => void
  placeholder: string
  clearLabel: string
}) {
  return (
    <div className="relative">
      <Search aria-hidden className="pointer-events-none absolute top-1/2 left-3 size-5 -translate-y-1/2 text-on-surface-variant" />
      <input
        ref={inputRef}
        type="search"
        value={value}
        placeholder={placeholder}
        onChange={(event) => onChange(event.target.value)}
        className="h-9 w-full rounded-md border border-input bg-surface pr-10 pl-10 text-sm text-on-surface transition-[border-color,box-shadow] duration-150 ease-standard outline-none placeholder:text-on-surface-variant/70 hover:border-outline focus-visible:border-primary focus-visible:ring-[3px] focus-visible:ring-ring/25 [&::-webkit-search-cancel-button]:hidden"
      />
      {value ? (
        <button
          type="button"
          aria-label={clearLabel}
          onClick={() => {
            onChange("")
            inputRef.current?.focus()
          }}
          className="absolute top-1/2 right-1 inline-flex size-7 -translate-y-1/2 animate-in items-center justify-center rounded-md text-on-surface-variant duration-150 ease-pop zoom-in-0 hover:bg-hover active:bg-pressed"
        >
          <X aria-hidden className="size-5" />
        </button>
      ) : null}
    </div>
  )
}

/** The wide browser's category rows: the accent wash fades in under the chosen one. */
function CategoryRow({ icon: Icon, label, selected, onSelect }: { icon: LucideIcon; label: string; selected: boolean; onSelect: () => void }) {
  return (
    <button
      type="button"
      aria-pressed={selected}
      onClick={onSelect}
      className={cn(
        "mb-row flex w-full items-center gap-3 rounded-md p-2 text-left text-sm transition-colors duration-150 ease-standard outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50",
        selected ? "bg-secondary-container text-on-secondary-container" : "text-on-surface hover:bg-hover active:bg-pressed",
      )}
    >
      <Icon aria-hidden className={cn("size-5 shrink-0 transition-colors duration-150 ease-standard", selected ? "text-on-secondary-container" : "text-on-surface-variant")} />
      <span className="truncate">{label}</span>
    </button>
  )
}

/** A phone's category chip: outlined, or filled with the accent wash once chosen. */
function CategoryChip({ label, selected, onSelect }: { label: string; selected: boolean; onSelect: () => void }) {
  return (
    <button
      type="button"
      aria-pressed={selected}
      onClick={onSelect}
      className={cn(
        "shrink-0 rounded-md border px-3 py-inline text-sm font-medium whitespace-nowrap transition-colors duration-150 ease-standard outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50",
        selected
          ? "border-secondary-container bg-secondary-container text-on-secondary-container"
          : "border-outline-variant text-on-surface-variant hover:bg-hover",
      )}
    >
      {label}
    </button>
  )
}
