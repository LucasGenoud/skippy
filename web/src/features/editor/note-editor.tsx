"use client";

import { useCallback, useEffect, useLayoutEffect, useRef, useState } from "react";
import { animate, motion, useReducedMotion, type PanInfo } from "motion/react";
import { Dialog as DialogPrimitive } from "radix-ui";
import { cn } from "cn";

import { useOverlayPresence } from "@/components/common/overlay-presence";
import { FadingPattern } from "@/features/notes/motion-kit";
import { useT } from "@/lib/i18n";
import { isChecklist } from "@/lib/models/note";
import type { NotesStore, SettingsStore } from "@/lib/store";
import { locationReminderForNote, useNote, useNotesController, useNotesLoading, useSettings, useSettingsController } from "@/lib/store";
import { DURATION, EASE } from "@/lib/theme/motion";
import { noteBackground } from "@/lib/theme/palette";
import { prunedRows } from "./checklist/checklist-view";
import { EditorBody, type EditorBodyHandle } from "./editor-body";
import { WIDE_QUERY, useBrightness, useMediaQuery } from "./lib/hooks";
import { morphSurface, returningSource, takeNoteSource, type Box, type NoteSource } from "./lib/morph";

// The note editor's surface (`openNoteEditor`, `EditorMorph`): a centred
// dialog on wide screens, the whole screen on phones, growing out of the
// card that opened it and shrinking back into it. Escape, the close button,
// a tap outside and the browser's back button all close it through one path;
// the draft is flushed (and an empty one discarded) as it unmounts.
//
//   Esc / close / outside      browser back (route already left)
//            |                            |
//            +------> playClose() <-------+   one morph, shared promise
//                         |
//          route still here? -- yes --> onClose() navigates; the route
//                         |              leaving then finds the morph done
//                         no
//                         v
//                  safeToRemove()  -> unmount -> finalize the draft once

const MS = 1000;
const EDGE_DISMISS_DISTANCE = 72;
const EDGE_DISMISS_VELOCITY = 700;
const MIN_DRAG_SCALE = 0.6;

/** The floating panel's corner (`rounded-xl`); a panel filling the window has none. */
const PANEL_RADIUS_PX = 12;

/**
 * Whether the last wide editor was left filling the window, so the next note
 * opens the way it was last chosen. Kept for the session only (`_lastExpanded`).
 */
let lastExpanded = false;

// Finalizing waits a tick, so a remount of the same note (React's strict
// double mount, a re-key) does not discard a draft that is still open.
const pendingFinalizes = new WeakMap<NotesStore, Map<string, ReturnType<typeof setTimeout>>>();

function pendingFor(notes: NotesStore): Map<string, ReturnType<typeof setTimeout>> {
  let pending = pendingFinalizes.get(notes);
  if (!pending) {
    pending = new Map();
    pendingFinalizes.set(notes, pending);
  }
  return pending;
}

/** What closing the editor does to its note (`_finalize`). */
export function finalizeEditing(notes: NotesStore, settings: SettingsStore, noteId: string): void {
  const note = notes.noteById(noteId);
  if (note && isChecklist(note)) {
    // Rows that are only whitespace go before the final save.
    const pruned = prunedRows(note.items);
    if (pruned) {
      notes.updateNoteContent(noteId, { items: pruned });
    }
  }
  // A place reminder keeps even a wordless note.
  notes.finalizeNote(noteId, locationReminderForNote(settings.state, noteId) ? "keepEmpty" : "discardIfEmpty");
  notes.endEditing(noteId);
}

function useEditingLifecycle(notes: NotesStore, settings: SettingsStore, noteId: string, exists: boolean): void {
  useEffect(() => {
    if (!exists) {
      return;
    }
    const pendingFinalize = pendingFor(notes);
    const pending = pendingFinalize.get(noteId);
    if (pending !== undefined) {
      clearTimeout(pending);
      pendingFinalize.delete(noteId);
    } else {
      notes.beginEditing(noteId, notes.isDraft(noteId) ? "new" : "existing");
    }
    return () => {
      pendingFinalize.set(
        noteId,
        setTimeout(() => {
          pendingFinalize.delete(noteId);
          finalizeEditing(notes, settings, noteId);
        }, 0),
      );
    };
  }, [notes, settings, noteId, exists]);
}

export function NoteEditor({ noteId, onClose }: { noteId: string; onClose(): void }) {
  const t = useT();
  const notes = useNotesController();
  const settingsStore = useSettingsController();
  const note = useNote(noteId);
  const palette = useSettings((s) => s.palette);
  const brightness = useBrightness();
  const wide = useMediaQuery(WIDE_QUERY);
  const reduced = useReducedMotion();
  const panel = useRef<HTMLDivElement>(null);
  // The dialog's portal mounts its content a render late, so the opening waits
  // for the panel itself rather than running once against a missing node.
  const [panelNode, setPanelNode] = useState<HTMLDivElement | null>(null);
  const attachPanel = useCallback((node: HTMLDivElement | null) => {
    panel.current = node;
    setPanelNode(node);
  }, []);
  const surface = useRef<HTMLDivElement>(null);
  const source = useRef<NoteSource | null>(null);
  const revealSource = useRef<(() => void) | null>(null);
  const morph = useRef<ReturnType<typeof morphSurface> | null>(null);
  const gesture = useRef<Box | null>(null);
  const springBack = useRef<{ stop(): void } | null>(null);
  const opening = useRef(false);
  const wasCovered = useRef(false);
  const previousFocus = useRef<HTMLElement | null>(null);
  const restoreFocus = useRef<HTMLElement | null>(null);
  const scrim = useRef<HTMLDivElement>(null);
  const body = useRef<EditorBodyHandle>(null);
  const [closing, setClosing] = useState(false);
  const closingRun = useRef<Promise<void> | null>(null);
  const presence = useOverlayPresence();
  const presenceRef = useRef(presence);
  useLayoutEffect(() => {
    presenceRef.current = presence;
  }, [presence]);
  const exists = note !== null;
  const loading = useNotesLoading();
  const [opened, setOpened] = useState(false);
  const [expanded, setExpanded] = useState(lastExpanded);
  const expandedFrom = useRef<Box | null>(null);
  const filling = wide && expanded;
  const radius = wide && !filling ? PANEL_RADIUS_PX : 0;

  useEditingLifecycle(notes, settingsStore, noteId, exists);

  // A note that is not here once the notes have loaded (a reload on an unsaved
  // draft), or that vanished underneath us (deleted elsewhere, or we left it),
  // closes the editor.
  useEffect(() => {
    if (!exists && !loading && !closing && !presence.covered) {
      onClose();
    }
  }, [exists, loading, closing, onClose, presence.covered]);

  useLayoutEffect(
    () => () => {
      revealSource.current?.();
      morph.current?.stop();
      springBack.current?.stop();
    },
    [],
  );

  useLayoutEffect(() => {
    let frame: number | undefined;
    if (wasCovered.current && !presence.covered && presence.present) {
      frame = requestAnimationFrame(() => {
        if (document.activeElement === document.body) {
          panel.current?.focus({ preventScroll: true });
        }
      });
    }
    wasCovered.current = presence.covered;
    return () => {
      if (frame !== undefined) {
        cancelAnimationFrame(frame);
      }
    };
  }, [presence.covered, presence.present]);

  useLayoutEffect(() => {
    const el = panel.current;
    const layer = surface.current;
    if (opened || !exists || !el || !layer) {
      return;
    }
    setOpened(true);
    source.current = takeNoteSource(noteId);
    const scrimEl = scrim.current;
    const origin = source.current;
    if (scrimEl && (!origin || reduced)) {
      animate(scrimEl, { opacity: [0, 1] }, { duration: reduced ? 0 : DURATION.base / MS, ease: [...EASE.standard] });
    }
    if (reduced) {
      body.current?.opened();
      return;
    }
    const target = el.getBoundingClientRect();
    opening.current = true;
    const done = (): void => {
      opening.current = false;
      if (!closingRun.current) {
        body.current?.opened();
      }
    };
    if (!origin) {
      void animate(el, { opacity: [0, 1], scale: [0.96, 1] }, { duration: DURATION.base / MS, ease: [...EASE.emphasized] }).then(done);
      return;
    }
    const visibility = origin.element.style.visibility;
    origin.element.style.visibility = "hidden";
    revealSource.current = () => {
      origin.element.style.visibility = visibility;
    };
    const run = morphSurface(el, layer, target, origin, { box: target, radius }, origin, "open", scrimEl);
    morph.current = run;
    void run.done.then(() => {
      morph.current = null;
      done();
    });
    // It belongs to the first rendered note, even if its size changes later.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [exists, panelNode]);

  useEffect(() => {
    lastExpanded = expanded;
  }, [expanded]);

  const toggleExpanded = (): void => {
    const el = panel.current;
    expandedFrom.current = el && !reduced ? (morph.current?.frame.box ?? el.getBoundingClientRect()) : null;
    setExpanded((value) => !value);
  };

  useLayoutEffect(() => {
    const el = panel.current;
    const layer = surface.current;
    const old = expandedFrom.current;
    expandedFrom.current = null;
    if (!el || !layer || !old || closingRun.current) {
      return;
    }
    const previous = morph.current?.frame.radius ?? (expanded ? PANEL_RADIUS_PX : 0);
    morph.current?.stop();
    const target = el.getBoundingClientRect();
    const run = morphSurface(el, layer, target, { box: old, radius: previous }, { box: target, radius }, null, "resize");
    morph.current = run;
    void run.done.then(() => {
      morph.current = null;
    });
  }, [expanded, radius]);

  const closeMorph = async (): Promise<void> => {
    const el = panel.current;
    const layer = surface.current;
    if (!el || !layer || reduced) {
      return;
    }
    const running = morph.current;
    const from = running?.frame ?? { box: el.getBoundingClientRect(), radius: gesture.current ? 20 : radius };
    running?.stop();
    morph.current = null;
    springBack.current?.stop();
    gesture.current = null;
    el.style.transform = "";
    const target = el.getBoundingClientRect();
    // Release the existing card's editing snapshot so the return can use its updated face.
    if (source.current && !notes.isDraft(noteId)) {
      notes.endEditing(noteId);
      await new Promise<void>((resolve) => requestAnimationFrame(() => resolve()));
    }
    const destination = returningSource(source.current);
    const duration = (destination ? DURATION.slow : DURATION.fast) / MS;
    if (scrim.current) {
      animate(scrim.current, { opacity: 0 }, { duration, ease: [...EASE.standard] });
    }
    if (!destination) {
      await animate(el, { opacity: 0, scale: 0.96 }, { duration, ease: [...EASE.standard] });
      return;
    }
    if (destination.element !== source.current?.element) {
      revealSource.current?.();
      const visibility = destination.element.style.visibility;
      destination.element.style.visibility = "hidden";
      revealSource.current = () => {
        destination.element.style.visibility = visibility;
      };
    }
    restoreFocus.current = destination.focused?.isConnected ? destination.focused : destination.element;
    const run = morphSurface(el, layer, target, from, destination, destination, "close");
    morph.current = run;
    await run.done;
  };

  // The close morph, played once however many ways ask for it.
  const playClose = (): Promise<void> => {
    if (closingRun.current) {
      return closingRun.current;
    }
    setClosing(true);
    if (document.activeElement instanceof HTMLElement) {
      document.activeElement.blur();
    }
    closingRun.current = closeMorph();
    return closingRun.current;
  };

  // Esc, the close button, a tap outside: shrink into the card, then leave the route.
  const requestClose = (): void => {
    if (closingRun.current || presence.covered) {
      return;
    }
    void playClose().then(() => {
      if (presenceRef.current.present) {
        onClose();
      } else {
        presenceRef.current.safeToRemove();
      }
    });
  };

  // The route left first (the browser's back): the same morph, then release.
  useEffect(() => {
    if (presence.present) {
      return;
    }
    void playClose().then(() => presence.safeToRemove());
    // playClose reads refs; the route leaving is the only trigger.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [presence]);

  const moveEdge = (_event: PointerEvent, info: PanInfo): void => {
    const el = panel.current;
    if (!el || opening.current || closingRun.current) {
      return;
    }
    springBack.current?.stop();
    gesture.current ??= el.getBoundingClientRect();
    if (reduced) {
      return;
    }
    const x = Math.max(0, info.offset.x);
    const y = info.offset.y;
    const progress = Math.min(1, Math.hypot(x, y) / gesture.current.width);
    const scale = 1 - (1 - MIN_DRAG_SCALE) * progress;
    el.style.transform = `translate(${x + ((1 - scale) * gesture.current.width) / 2}px, ${y + ((1 - scale) * gesture.current.height) / 2}px) scale(${scale})`;
    el.style.borderRadius = `${20 * Math.min(1, progress * 4)}px`;
    if (scrim.current) {
      scrim.current.style.opacity = String(1 - progress);
    }
  };

  const endEdge = (event: PointerEvent, info: PanInfo): void => {
    const el = panel.current;
    if (!el || !gesture.current) {
      return;
    }
    if (
      event.type !== "pointercancel" &&
      (info.velocity.x >= EDGE_DISMISS_VELOCITY || (info.offset.x >= EDGE_DISMISS_DISTANCE && info.velocity.x > -EDGE_DISMISS_VELOCITY))
    ) {
      requestClose();
      return;
    }
    gesture.current = null;
    if (reduced) {
      return;
    }
    springBack.current = animate(el, { transform: "translate(0px, 0px) scale(1)", borderRadius: "0px" }, { type: "spring", stiffness: 320, damping: 32 });
    if (scrim.current) {
      animate(scrim.current, { opacity: 1 }, { duration: DURATION.fast / MS });
    }
  };

  if (!note) {
    return null;
  }

  return (
    <DialogPrimitive.Root open onOpenChange={(open) => !open && !opening.current && requestClose()}>
      <DialogPrimitive.Portal>
        <DialogPrimitive.Overlay ref={scrim} className={cn("fixed inset-0 z-50 bg-scrim-editor", presence.covered && "pointer-events-none")} />
        <div className={cn("pointer-events-none fixed inset-0 z-50 flex", wide && !filling ? "items-center justify-center p-4" : "")}>
          <div ref={surface} aria-hidden inert className="pointer-events-none fixed hidden overflow-hidden" />
          <DialogPrimitive.Content
            ref={attachPanel}
            aria-describedby={undefined}
            inert={presence.covered || undefined}
            // Focus the panel, not its first button: that would pop the Close tooltip on open.
            // A new note's body takes focus itself once the open animation ends.
            onOpenAutoFocus={(event) => {
              event.preventDefault();
              const active = document.activeElement;
              if (active instanceof HTMLElement && active !== document.body) {
                previousFocus.current = active;
              }
              panel.current?.focus({ preventScroll: true });
            }}
            onCloseAutoFocus={(event) => {
              const origin = source.current;
              const target = [restoreFocus.current, origin?.focused, origin?.element, previousFocus.current].find(
                (element) => element?.isConnected && !element.closest("[inert]"),
              );
              if (target) {
                event.preventDefault();
                target.focus({ preventScroll: true });
              }
            }}
            onEscapeKeyDown={(event) => {
              if (presence.covered || body.current?.escape()) {
                event.preventDefault();
              }
            }}
            onPointerDownOutside={(event) => {
              // A toast's Undo is not a tap on the page behind.
              const target = event.target as HTMLElement | null;
              if (opening.current || presence.covered || target?.closest("[data-sonner-toaster]")) {
                event.preventDefault();
              }
            }}
            onKeyDownCapture={(event) => {
              if (body.current?.shortcut(event.nativeEvent)) {
                event.preventDefault();
                event.stopPropagation();
              }
            }}
            style={{ background: noteBackground(note.color, brightness, palette), transformOrigin: "0 0" }}
            className={cn(
              "relative flex flex-col overflow-hidden text-on-surface outline-none transition-[background-color] duration-240 ease-standard",
              // A closing editor is on its way out: clicks reach nothing in it.
              closing || presence.covered ? "pointer-events-none" : "pointer-events-auto",
              wide && !filling ? "max-h-[85dvh] w-full max-w-[600px] rounded-xl shadow-dialog" : "h-dvh w-full",
            )}
          >
            <DialogPrimitive.Title className="sr-only">{note.title.trim() || t.untitledNote}</DialogPrimitive.Title>
            <FadingPattern pattern={note.pattern} />
            <div className="relative flex min-h-0 flex-1 flex-col">
              <EditorBody
                noteId={noteId}
                wide={wide}
                fullScreen={wide ? expanded : null}
                onToggleFullScreen={toggleExpanded}
                onClose={requestClose}
                handleRef={body}
                edgeGesture={
                  !wide ? <motion.div aria-hidden className="absolute inset-y-0 left-0 z-10 w-6 touch-pan-y" onPan={moveEdge} onPanEnd={endEdge} /> : null
                }
              />
            </div>
          </DialogPrimitive.Content>
        </div>
      </DialogPrimitive.Portal>
    </DialogPrimitive.Root>
  );
}
