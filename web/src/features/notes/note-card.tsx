"use client";

import { createContext, memo, useContext, useEffect, useRef, useState, type CSSProperties, type KeyboardEvent, type MouseEvent } from "react";
import { Check, Folder } from "@/lib/theme/material-icons";
import { AnimatePresence, motion } from "motion/react";
import { cn } from "cn";

import { LabelChip, LabelMarker, LabelOverflowMarker } from "@/components/common/label-chip";
import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip";
import { useT } from "@/lib/i18n";
import { generalCollectionId } from "@/lib/models/workspace";
import type { Note } from "@/lib/models/note";
import { openNote } from "@/features/editor/lib/morph";
import { highlightQueryOf, useNav, useNotesController, useSettings, useUiController } from "@/lib/store";
import { LabelIcon } from "@/lib/theme/label-style";
import { TRANSITION } from "@/lib/theme/motion";
import { noteColor } from "@/lib/theme/palette";
import type { NotePatternId } from "@/lib/theme/patterns";

import { CardActions } from "./card-actions";
import { cardClickIntent, type CardClick } from "./card-rules";
import { CARD_FOCUS_ATTR, focusAfterLeaving } from "./card-focus";
import { toggleArchive, trashNote } from "./note-actions";
import { NoteContextMenu } from "./note-actions-menu";
import { cardTags, tagEqual, tagOf, tagsEqual, type CardTag } from "./card-tags";
import { Spinner } from "./link-summary-indicator";
import { LINK_PREVIEW_HEIGHT } from "./link-preview-card";
import { FadingPattern, useFollowHeight } from "./motion-kit";
import { cardPreviewUrls, NoteCardContent } from "./note-card-content";
import { PinIcon } from "./pin-icon";
import { observeSize, useTouchPrimary } from "./platform";
import { SwipeToArchive } from "./swipe-to-archive";

/** Keys a focused card answers to (shown in its tooltips). */
export const CARD_KEYS = { pin: "p", archive: "e" } as const;

export interface NoteCardProps {
  noteId: string;
  variant: "grid" | "list" | "board";
  /** A board's drag listeners and attributes, spread on the card. */
  dragHandleProps?: Record<string, unknown>;
}

/**
 * What a grid around the cards supplies once for all of them, so each card
 * keeps one store subscription: the words to highlight, how a click selects
 * (range selection needs the grid's order), and the swipe's raise signal.
 */
export interface CardEnvironment {
  readonly query: string;
  onSelect(id: string, intent: Exclude<CardClick, "open">): void;
  onSwipeActive?(id: string, active: boolean): void;
}

export const CardEnvironmentContext = createContext<CardEnvironment | null>(null);

interface CardModel {
  readonly note: Note | null;
  readonly selected: boolean;
  readonly selectionMode: boolean;
  readonly rewriting: boolean;
  readonly labels: readonly CardTag[];
  /** The archive view marks each card with its collection. */
  readonly collection: CardTag | null;
  readonly query: string;
}

function modelsEqual(a: CardModel, b: CardModel): boolean {
  return (
    a.note === b.note &&
    a.selected === b.selected &&
    a.selectionMode === b.selectionMode &&
    a.rewriting === b.rewriting &&
    a.query === b.query &&
    tagsEqual(a.labels, b.labels) &&
    tagEqual(a.collection, b.collection)
  );
}

/** The footer slot's height and offset from the card's bottom. */
const FOOTER_HEIGHT = 40;

/**
 * A note in the grid, list or board (`widgets/note_card.dart`). Clicking opens
 * the editor; the hover row, pin and selection badge are pointer affordances
 * built the first time they show.
 */
export const NoteCard = memo(function NoteCard({ noteId, variant, dragHandleProps }: NoteCardProps) {
  const env = useContext(CardEnvironmentContext);
  const notes = useNotesController();
  const ui = useUiController();
  const t = useT();
  const touch = useTouchPrimary();
  const palette = useSettings((s) => s.palette);
  const model = useNav<CardModel>(
    (n, u) => {
      const note = noteId in n.editingCards ? (n.editingCards[noteId] ?? null) : (n.notes[noteId] ?? null);
      let collection: CardTag | null = null;
      if (note && u.destination === "archive") {
        const workspace = n.workspaces.find((w) => w.id === note.workspaceId);
        const target = note.collectionId ?? generalCollectionId(note.workspaceId);
        const found = workspace?.collections.find((c) => c.id === target);
        collection = found ? tagOf(found) : null;
      }
      return {
        note,
        selected: u.selectedIds.includes(noteId),
        selectionMode: u.selectedIds.length > 0,
        rewriting: noteId in n.rewriting,
        labels: note ? cardTags(note.labelIds, n.labels) : [],
        collection,
        query: env ? env.query : highlightQueryOf(n, u),
      };
    },
    modelsEqual,
    [noteId, env],
  );
  const [hovered, setHovered] = useState(false);
  const [everHovered, setEverHovered] = useState(false);
  const [overlayOpen, setOverlayOpen] = useState(false);
  const surface = useRef<HTMLElement | null>(null);
  const body = useRef<HTMLDivElement | null>(null);
  // Content that grows or shrinks (a transcript, a picture's real height) resizes the card smoothly.
  useFollowHeight(surface, body, model.note !== null);

  const { note, selected, selectionMode, rewriting, labels, collection, query } = model;
  if (!note) {
    return null;
  }

  const actionsSlot = !note.trashed && !touch;
  const desktopActions = actionsSlot && !selectionMode;
  // Keep the row while a menu or picker it opened is up: those live in a portal.
  const actionsVisible = hovered || overlayOpen;
  const previewInset = cardPreviewUrls(note).length * (LINK_PREVIEW_HEIGHT + 1);
  const fillLight = noteColor(note.color, "light", palette);
  const fillDark = noteColor(note.color, "dark", palette);
  const title = note.title.trim() || t.untitledNoteLower;

  const select = (intent: Exclude<CardClick, "open">): void => {
    if (env) {
      env.onSelect(note.id, intent);
    } else {
      ui.toggleSelected(note.id);
    }
  };

  const onClick = (event: MouseEvent): void => {
    const intent = cardClickIntent(event, selectionMode);
    if (intent === "open") {
      openNote(note.id, event.currentTarget as HTMLElement);
      return;
    }
    event.preventDefault();
    select(intent);
  };

  const onKeyDown = (event: KeyboardEvent): void => {
    if (event.target !== event.currentTarget) {
      return;
    }
    if (cardShortcut(event)) {
      event.preventDefault();
      return;
    }
    if (event.key === "Enter") {
      event.preventDefault();
      if (selectionMode) {
        select("toggle");
      } else {
        openNote(note.id, event.currentTarget as HTMLElement);
      }
    } else if (event.key === " ") {
      event.preventDefault();
      select("toggle");
    }
  };

  // A focused card's own keys: P pins, E archives, Delete trashes. Focus
  // moves on to a neighbour when the card leaves the view.
  const cardShortcut = (event: KeyboardEvent): boolean => {
    if (event.altKey || event.ctrlKey || event.metaKey || note.trashed) {
      return false;
    }
    const card = event.currentTarget as HTMLElement;
    const key = event.key.toLowerCase();
    if (key === CARD_KEYS.pin) {
      notes.togglePin(note.id);
      return true;
    }
    if (key === CARD_KEYS.archive) {
      focusAfterLeaving(card);
      toggleArchive(notes, notes.noteById(note.id) ?? note);
      return true;
    }
    if ((event.key === "Delete" || event.key === "Backspace") && notes.canTrash(note.id)) {
      focusAfterLeaving(card);
      trashNote(notes, note.id);
      return true;
    }
    return false;
  };

  const style = {
    "--note-fill-l": fillLight ?? "var(--surface)",
    "--note-fill-d": fillDark ?? "var(--surface)",
    // A coloured card's edge is its own fill a step toward the text colour.
    "--note-edge-l": fillLight ? `color-mix(in srgb, ${fillLight}, var(--on-surface) 9%)` : "var(--outline-variant)",
    "--note-edge-d": fillDark ? `color-mix(in srgb, ${fillDark}, var(--on-surface) 10%)` : "var(--outline-variant)",
    "--note-edge-hover-l": `color-mix(in srgb, ${fillLight ?? "var(--outline-variant)"}, var(--on-surface) 16%)`,
    "--note-edge-hover-d": `color-mix(in srgb, ${fillDark ?? "var(--outline-variant)"}, var(--on-surface) 16%)`,
  } as CSSProperties;

  return (
    <SwipeToArchive
      available={touch && variant !== "board"}
      enabled={!note.trashed && !selectionMode}
      archived={note.archived}
      onArchive={() => toggleArchive(notes, notes.noteById(note.id) ?? note)}
      onActive={(active) => env?.onSwipeActive?.(note.id, active)}
    >
      <NoteContextMenu noteId={note.id} placement={variant === "board" ? "board" : "collection"} disabled={touch} onOpenChange={setOverlayOpen}>
        <div
          className="relative"
          data-note-card={note.id}
          onPointerEnter={(event) => {
            if (event.pointerType === "mouse" || event.pointerType === "pen") {
              setHovered(true);
              setEverHovered(true);
            }
          }}
          onPointerLeave={() => setHovered(false)}
        >
          <article
            ref={surface}
            {...{ [CARD_FOCUS_ATTR]: note.id }}
            role="button"
            tabIndex={0}
            aria-label={`${selectionMode ? (selected ? t.deselectNote : t.selectNote) : t.open} ${title}`}
            aria-pressed={selectionMode ? selected : undefined}
            {...dragHandleProps}
            onClick={(event) => {
              onClick(event);
              if (!event.defaultPrevented) {
                (dragHandleProps?.onClick as ((e: MouseEvent) => void) | undefined)?.(event);
              }
            }}
            onKeyDown={(event) => {
              // Enter opens and Space selects; a board's own keys get what is left.
              onKeyDown(event);
              if (!event.defaultPrevented) {
                (dragHandleProps?.onKeyDown as ((e: KeyboardEvent) => void) | undefined)?.(event);
              }
            }}
            style={style}
            className={cn(
              "relative cursor-pointer overflow-hidden rounded-lg border text-on-surface outline-none select-none [-webkit-touch-callout:none]",
              "bg-(--note-fill-l) dark:bg-(--note-fill-d)",
              "transition-[box-shadow,border-color,background-color] duration-150 ease-standard focus-visible:ring-[3px] focus-visible:ring-ring/50",
              selected
                ? "border-primary ring-1 ring-primary"
                : hovered
                  ? "border-(--note-edge-hover-l) dark:border-(--note-edge-hover-d)"
                  : "border-(--note-edge-l) dark:border-(--note-edge-d)",
              hovered ? "shadow-raised" : "shadow-card",
            )}
          >
            <FadingPattern pattern={note.pattern as NotePatternId} />
            <div ref={body} className="relative">
              <NoteCardContent note={note} query={query} reserveActions={actionsSlot} labels={labels} />
            </div>

            {collection ? <CollectionMarker tag={collection} /> : null}

            {!note.trashed ? (
              // A CSS fade: one fewer animated element for every card the grid builds.
              <div
                data-morph-exclude
                className={cn(
                  "absolute top-1 right-1 transition-opacity duration-150 ease-standard",
                  !rewriting && (hovered || note.pinned) ? "opacity-100" : "pointer-events-none opacity-0",
                )}
              >
                {everHovered || note.pinned ? (
                  <Tooltip>
                    <TooltipTrigger asChild>
                      <button
                        type="button"
                        aria-label={note.pinned ? t.unpinNote : t.pinNote}
                        aria-keyshortcuts="P"
                        className="inline-flex size-8 items-center justify-center rounded-md text-on-surface-variant transition-colors duration-150 ease-standard outline-none hover:bg-hover active:bg-pressed focus-visible:ring-[3px] focus-visible:ring-ring/50"
                        onClick={(event) => {
                          event.stopPropagation();
                          notes.togglePin(note.id);
                        }}
                        onPointerDown={(event) => event.stopPropagation()}
                      >
                        <PinIcon pinned={note.pinned} />
                      </button>
                    </TooltipTrigger>
                    <TooltipContent>{note.pinned ? t.unpinNote : t.pinNote}</TooltipContent>
                  </Tooltip>
                ) : null}
              </div>
            ) : null}

            <AnimatePresence initial={false}>
              {rewriting ? (
                <motion.span
                  key="rewriting"
                  data-morph-exclude
                  role="status"
                  aria-label={t.aiEditingNote}
                  className="absolute top-[11px] right-[11px]"
                  initial={{ opacity: 0 }}
                  animate={{ opacity: 1 }}
                  exit={{ opacity: 0 }}
                  transition={TRANSITION.fast}
                >
                  <Spinner className="size-[18px]" />
                </motion.span>
              ) : null}
            </AnimatePresence>

            {actionsSlot ? (
              <div data-morph-exclude className="absolute right-2 left-2" style={{ bottom: 4 + previewInset, height: FOOTER_HEIGHT }}>
                <AnimatePresence initial={false}>
                  {desktopActions && actionsVisible ? (
                    <motion.div
                      key="actions"
                      className="h-full"
                      initial={{ opacity: 0 }}
                      animate={{ opacity: 1 }}
                      exit={{ opacity: 0 }}
                      transition={TRANSITION.fast}
                    >
                      <CardActions note={note} placement={variant === "board" ? "board" : "collection"} onOverlayChange={setOverlayOpen} />
                    </motion.div>
                  ) : null}
                </AnimatePresence>
              </div>
            ) : null}

            {actionsSlot && labels.length > 0 ? <FooterLabels labels={labels} visible={!(desktopActions && actionsVisible)} bottom={8 + previewInset} /> : null}
          </article>

          {!touch ? (
            <SelectionBadge selected={selected} visible={selectionMode || hovered} built={everHovered || selectionMode} onToggle={() => select("toggle")} />
          ) : null}
        </div>
      </NoteContextMenu>
    </SwipeToArchive>
  );
});

/** The archive's quiet corner glyph naming the card's collection. */
function CollectionMarker({ tag }: { tag: CardTag }) {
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
function SelectionBadge({ selected, visible, built, onToggle }: { selected: boolean; visible: boolean; built: boolean; onToggle: () => void }) {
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
function FooterLabels({ labels, visible, bottom }: { labels: readonly CardTag[]; visible: boolean; bottom: number }) {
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
        "pointer-events-none absolute right-4 left-4 flex items-center gap-1.5 overflow-hidden transition-opacity duration-150 ease-standard",
        visible ? "opacity-100" : "opacity-0",
      )}
      style={{ bottom, height: FOOTER_HEIGHT }}
    >
      {compact
        ? labels.slice(0, shown).map((tag) => <LabelMarker key={tag.id} name={tag.name} color={tag.color} icon={tag.icon} />)
        : labels.map((tag) => <LabelChip key={tag.id} name={tag.name} color={tag.color} icon={tag.icon} className="shrink-0" />)}
      {overflow ? <LabelOverflowMarker count={labels.length - shown} /> : null}
    </div>
  );
}
