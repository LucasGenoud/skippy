"use client";

import { createContext, memo, useContext, useRef, useState, type CSSProperties, type KeyboardEvent, type MouseEvent } from "react";
import { AnimatePresence, motion } from "motion/react";
import { cn } from "cn";
import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip";
import { useT } from "@/lib/i18n";
import { filedCollectionId } from "@/lib/models/workspace";
import { isLiveNote, type Note } from "@/lib/models/note";
import { openNote } from "@/features/editor/lib/morph";
import { highlightQueryOf, useNav, useNotesController, useSettings, useUiController } from "@/lib/store";
import { TRANSITION } from "@/lib/theme/motion";
import { noteColor } from "@/lib/theme/palette";
import type { NotePatternId } from "@/lib/theme/patterns";
import { AssigneeAvatar } from "../assignee";
import { CardActions } from "./card-actions";
import { cardClickIntent, type CardClick } from "./card-rules";
import { CARD_FOCUS_ATTR, focusAfterLeaving } from "./card-focus";
import { toggleArchive, trashNote } from "../note-actions";
import { NoteContextMenu } from "../menu/note-actions-menu";
import { cardTags, tagEqual, tagOf, tagsEqual, type CardTag } from "./card-tags";
import { Spinner } from "../link-summary-indicator";
import { LINK_PREVIEW_HEIGHT } from "../link-preview-card";
import { FadingPattern, useFollowHeight } from "@/components/common/motion-kit";
import { cardPreviewUrls, NoteCardContent } from "./note-card-content";
import { PinIcon } from "../pin-icon";
import { useTouchPrimary } from "@/hooks/use-media-query";
import { SwipeToArchive } from "./swipe-to-archive";
import { CollectionMarker, SelectionBadge } from "./card-badges";
import { FOOTER_HEIGHT, FooterLabels } from "./card-footer-labels";

/** Keys a focused card answers to (shown in its tooltips). */
const CARD_KEYS = { pin: "p", archive: "e" } as const;

interface NoteCardProps {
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
  /** Views across the workspace mark each card with its collection. */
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
      if (note && (u.destination === "archive" || u.destination === "all")) {
        const workspace = n.workspaces.find((w) => w.id === note.workspaceId);
        const target = filedCollectionId(note);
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
    if (key === CARD_KEYS.archive && !note.isTemplate) {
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
      enabled={isLiveNote(note) && !selectionMode}
      archived={note.archived}
      onArchive={() => toggleArchive(notes, notes.noteById(note.id) ?? note)}
      onActive={(active) => env?.onSwipeActive?.(note.id, active)}
    >
      <NoteContextMenu noteId={note.id} placement={variant === "board" ? "board" : "collection"} disabled={touch} onOpenChange={setOverlayOpen}>
        <div
          // While selecting, the cards left out step back so the picked ones stand out; hover brings one forward to pick.
          className={cn("relative transition-opacity duration-240 ease-standard", selectionMode && !selected && !hovered && "opacity-50")}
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

            {actionsSlot && labels.length > 0 ? (
              <FooterLabels labels={labels} visible={!(desktopActions && actionsVisible)} bottom={8 + previewInset} end={note.assignee ? "assignee" : "free"} />
            ) : null}

            {actionsSlot ? (
              <div
                className={cn(
                  "pointer-events-none absolute right-4 flex items-center transition-opacity duration-150 ease-standard",
                  desktopActions && actionsVisible ? "opacity-0" : "opacity-100",
                )}
                style={{ bottom: 8 + previewInset, height: FOOTER_HEIGHT }}
              >
                <AssigneeAvatar person={note.assignee} />
              </div>
            ) : null}
          </article>

          {!touch ? (
            <SelectionBadge selected={selected} visible={selected || hovered} built={everHovered || selected} onToggle={() => select("toggle")} />
          ) : null}
        </div>
      </NoteContextMenu>
    </SwipeToArchive>
  );
});
