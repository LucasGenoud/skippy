"use client";

import { Check, Folder } from "@/lib/theme/material-icons";
import { AnimatePresence, motion } from "motion/react";
import { cn } from "cn";
import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip";
import { useT } from "@/lib/i18n";
import { LabelIcon } from "@/lib/theme/label-style";
import { TRANSITION } from "@/lib/theme/motion";
import { type CardTag } from "./card-tags";

/** The archive's quiet corner glyph naming the card's collection. */
export function CollectionMarker({ tag }: { tag: CardTag }) {
  return (
    <Tooltip>
      <TooltipTrigger asChild>
        <span
          data-morph-exclude
          className="absolute top-1.5 right-[38px] inline-flex size-7 items-center justify-center rounded-md bg-surface/75"
          aria-label={tag.name}
        >
          {tag.icon ? (
            <LabelIcon
              iconKey={tag.icon}
              aria-hidden
              className={cn("size-[15px]", !tag.color && "text-on-surface-variant")}
              style={tag.color ? { color: tag.color } : undefined}
            />
          ) : (
            <Folder aria-hidden className={cn("size-[15px]", !tag.color && "text-on-surface-variant")} style={tag.color ? { color: tag.color } : undefined} />
          )}
        </span>
      </TooltipTrigger>
      <TooltipContent>{tag.name}</TooltipContent>
    </Tooltip>
  );
}

/**
 * The badge for entering or extending a selection, on the card's top-left
 * corner, half over the canvas. Hidden until the pointer is over the card.
 */
export function SelectionBadge({ selected, visible, built, onToggle }: { selected: boolean; visible: boolean; built: boolean; onToggle: () => void }) {
  const t = useT();
  if (!built) {
    return null;
  }
  return (
    <motion.button
      type="button"
      role="checkbox"
      aria-checked={selected}
      aria-label={selected ? t.deselectNote : t.selectNote}
      title={selected ? t.deselectNote : t.selectNote}
      initial={false}
      animate={{ opacity: visible ? 1 : 0 }}
      transition={TRANSITION.fast}
      style={{ pointerEvents: visible ? "auto" : "none" }}
      tabIndex={visible ? 0 : -1}
      onClick={(event) => {
        event.stopPropagation();
        onToggle();
      }}
      onPointerDown={(event) => event.stopPropagation()}
      className={cn(
        "absolute -top-[5px] -left-[5px] z-10 inline-flex size-5 items-center justify-center rounded-check border shadow-card transition-colors duration-150 ease-standard outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50",
        selected ? "border-primary-container bg-primary-container text-on-primary-container" : "border-primary bg-surface",
      )}
    >
      <AnimatePresence initial={false}>
        {selected ? (
          <motion.span key="check" className="inline-flex" initial={{ scale: 0 }} animate={{ scale: 1 }} exit={{ scale: 0 }} transition={TRANSITION.pop}>
            <Check aria-hidden className="size-[13px]" strokeWidth={3} />
          </motion.span>
        ) : null}
      </AnimatePresence>
    </motion.button>
  );
}
