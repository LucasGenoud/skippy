"use client";

import { useEffect, useLayoutEffect, useRef, useState, type ReactNode } from "react";
import { motion, useReducedMotion } from "motion/react";
import { FilledPencil, type LucideIcon } from "@/lib/theme/material-icons";
import { cn } from "cn";
import { SectionLabel } from "@/components/common/section-label";
import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip";
import { NOTE_DROP_EVENT, type NoteDropDetail } from "@/features/notes/masonry/drop";
import { labelColor } from "@/lib/theme/label-style";
import { DURATION, EASE } from "@/lib/theme/motion";

/** How a section's wash sits: where, whether it shows, and whether it got there by sliding. */
interface Wash {
  readonly top: number;
  readonly height: number;
  readonly shown: boolean;
  readonly slides: boolean;
}

/** [next] for a section whose selected row measured [row], given the wash it had. */
export function nextWash(was: Wash | null, row: { top: number; height: number } | null): Wash | null {
  if (row === null) {
    return was === null || !was.shown ? was : { ...was, shown: false, slides: false };
  }
  // Slide only from a row that was showing; appearing fresh, it lands.
  const next = { top: row.top, height: row.height, shown: true, slides: was?.shown ?? false };
  if (was && was.top === next.top && was.height === next.height && was.shown) {
    return was;
  }
  return next;
}

/**
 * A sidebar section with its own selection wash (`_SlidingHighlight`): a new
 * selection inside the section slides the wash from the old row to the new
 * one, and a section losing its selection fades its wash where it stands.
 * Rows are found by `data-row-key` after layout.
 */
export function WashSection({
  selected,
  rows,
  children,
}: {
  selected: string | null;
  /** The section's row keys, in order: a change moves the wash. */ rows: string;
  children: ReactNode;
}) {
  const root = useRef<HTMLElement | null>(null);
  const [wash, setWash] = useState<Wash | null>(null);
  const reduced = useReducedMotion();

  // After the rows change too, so a row added above the selection moves the wash.
  useLayoutEffect(() => {
    const element = root.current;
    if (!element) {
      return;
    }
    const row = selected === null ? undefined : Array.from(element.querySelectorAll<HTMLElement>("[data-row-key]")).find((n) => n.dataset.rowKey === selected);
    const measured = row ? { top: row.offsetTop, height: row.offsetHeight } : null;
    setWash((was) => nextWash(was, measured));
  }, [selected, rows]);

  const slide = wash?.slides && !reduced ? { duration: DURATION.base / 1000, ease: EASE.emphasized } : { duration: 0 };
  return (
    <section ref={root} className="relative">
      {wash ? (
        <motion.span
          aria-hidden
          data-sidebar-selection={wash.shown ? "" : undefined}
          className="pointer-events-none absolute inset-x-3 top-0 rounded-sm bg-secondary-container"
          initial={{ y: wash.top, height: wash.height, opacity: 0 }}
          animate={{ y: wash.top, height: wash.height, opacity: wash.shown ? 1 : 0 }}
          transition={{ y: slide, height: slide, opacity: reduced ? { duration: 0 } : { duration: DURATION.fast / 1000, ease: EASE.standard } }}
        />
      ) : null}
      {children}
    </section>
  );
}

export function SectionHeader({ label, compact }: { label: string; compact: boolean }) {
  return (
    <div
      aria-hidden={compact || undefined}
      className={cn("flex h-7 items-center px-7 transition-opacity duration-250 ease-standard", compact ? "opacity-0" : "opacity-100")}
    >
      <SectionLabel className="truncate px-0">{label}</SectionLabel>
    </div>
  );
}

/**
 * One sidebar entry. Its section draws the selection wash under it; a rail
 * shows only the icon, with the name in a tooltip.
 */
export function SidebarRow({
  rowKey,
  icon: Icon,
  fallbackIcon,
  hasCustomIcon = false,
  iconColor,
  label,
  compact,
  selected = false,
  tone = "default",
  onClick,
  onNoteDrop,
  dropTone = "default",
}: {
  /** Finds the row for its section's wash. */
  rowKey?: string;
  icon: LucideIcon;
  /** Shown when the entity has no icon of its own. */
  fallbackIcon?: LucideIcon;
  hasCustomIcon?: boolean;
  iconColor?: string | null;
  label: string;
  compact: boolean;
  selected?: boolean;
  /** "action" rows (create, manage) read quieter than destinations. */
  tone?: "default" | "action";
  onClick(): void;
  /** Makes the row a target for cards dragged out of the grid. */
  onNoteDrop?: (noteIds: readonly string[]) => void;
  /** Trash highlights a hovered drop in the error colour. */
  dropTone?: "default" | "danger";
}) {
  const dropRef = useNoteDropTarget(onNoteDrop);
  const Glyph = tone === "action" && selected ? FilledPencil : hasCustomIcon || !fallbackIcon ? Icon : fallbackIcon;
  const tint = labelColor(iconColor);
  const row: ReactNode = (
    <div
      ref={dropRef}
      data-note-drop={onNoteDrop ? "" : undefined}
      data-row-key={rowKey}
      className={cn(
        // 34px rows for a pointer, a 44px target for a finger (`_SidebarItem`),
        // 2px apart. The drop fill and its border fade rather than snap.
        "group/row relative mx-3 my-0.5 flex h-8.5 items-center rounded-sm ring-[1.5px] ring-transparent transition-[background-color,box-shadow,color] duration-150 ease-standard [@media(hover:none)_and_(pointer:coarse)]:h-11",
        !selected && "hover:bg-hover",
        dropTone === "danger"
          ? "data-[drop-hover]:bg-error-container data-[drop-hover]:ring-error"
          : "data-[drop-hover]:bg-primary-container data-[drop-hover]:ring-primary",
      )}
    >
      <button
        type="button"
        onClick={onClick}
        aria-current={selected ? "page" : undefined}
        aria-label={compact ? label : undefined}
        className={cn(
          "relative flex h-full min-w-0 flex-1 items-center gap-1 rounded-sm text-left text-sm outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50",
          tone === "action" ? "text-on-surface-variant/72" : selected ? "font-medium text-on-secondary-container" : "text-on-surface",
          dropTone === "danger" ? "group-data-[drop-hover]/row:text-on-error-container" : "group-data-[drop-hover]/row:text-on-primary-container",
        )}
      >
        {/* The icon keeps a 48px column, the collapsed rail's width, open or not. */}
        <span className="flex w-12 shrink-0 justify-center">
          <Glyph
            aria-hidden
            className={cn(
              "size-5 transition-colors duration-150 ease-standard",
              tone === "action" ? "text-on-surface-variant/72" : tint ? undefined : selected ? "text-on-secondary-container" : "text-on-surface-variant",
              // A drop target keeps its highlight legible over a label's own colour.
              dropTone === "danger" ? "group-data-[drop-hover]/row:text-on-error-container!" : "group-data-[drop-hover]/row:text-on-primary-container!",
            )}
            style={tint && tone !== "action" ? { color: tint } : undefined}
          />
        </span>
        <span className={cn("truncate pr-2 transition-opacity duration-150 ease-standard", compact ? "opacity-0" : "opacity-100")}>{label}</span>
      </button>
    </div>
  );

  if (!compact) {
    return row;
  }
  return (
    <Tooltip>
      <TooltipTrigger asChild>{row}</TooltipTrigger>
      <TooltipContent side="right">{label}</TooltipContent>
    </Tooltip>
  );
}

/** Listens for the grid's `skippy:note-drop` on the row while [onDrop] is set. */
function useNoteDropTarget(onDrop: ((noteIds: readonly string[]) => void) | undefined) {
  const latest = useRef(onDrop);
  useEffect(() => {
    latest.current = onDrop;
  });
  const [node, setNode] = useState<HTMLDivElement | null>(null);
  const enabled = onDrop !== undefined;
  useEffect(() => {
    if (!node || !enabled) {
      return;
    }
    const listener = (event: Event): void => {
      const detail = (event as CustomEvent<NoteDropDetail>).detail;
      latest.current?.(detail.noteIds);
    };
    node.addEventListener(NOTE_DROP_EVENT, listener);
    return () => node.removeEventListener(NOTE_DROP_EVENT, listener);
  }, [node, enabled]);
  return setNode;
}
