"use client";

import { useEffect, useRef, useState } from "react";
import { AnimatePresence, motion, useReducedMotion } from "motion/react";
import { Brush, CheckSquare, LayoutTemplate, MarkdownMark, Mic, PenLine, Plus, Target, type LucideIcon } from "@/lib/theme/material-icons";
import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip";
import { useT, type Messages } from "@/lib/i18n";
import type { NoteKind, NotePurpose } from "@/lib/models/note";
import { composeLabelIdsOf, composePurposeOf, useHasTemplates, useSettings, useUi, useUiController, type SettingsState } from "@/lib/store";
import { DURATION, EASE, TRANSITION, transitionFor } from "@/lib/theme/motion";
import { useNewNote } from "./shell-actions";
import { useShellDialogs } from "./shell-dialogs";

// The note-creation button (`NewNoteFabs`). One button at rest, so nothing
// covers the grid; tapping it unfolds the kinds of note above it:
//
//         [ tpl  Template  ]   once there are some
//         [ mic  Audio     ]
//         [ tgt  Tracker   ]
//         [ brs  Drawing   ]
//         [ doc  Markdown  ]
//         [ box  Checklist ]
//         [ pen  Note      ]
//                       [+]
//
// It offers every kind, even beside the quick-add bar, so one button always
// starts any note. On the Templates page it writes templates instead.

/** How far into the unfold each kind starts after the one below it. */
const STAGGER_S = 0.035;

type FabKind = NoteKind | "audio-recording" | "template";

interface KindEntry {
  readonly kind: FabKind;
  readonly icon: LucideIcon;
  readonly label: (t: Messages) => string;
  /** The setting that hides it; text is always offered. */
  readonly offeredAs: NoteKind | null;
}

/** Every kind the button can unfold, top to bottom. */
const KINDS: readonly KindEntry[] = [
  { kind: "template", icon: LayoutTemplate, label: (t) => t.template, offeredAs: null },
  { kind: "audio-recording", icon: Mic, label: (t) => t.kindAudio, offeredAs: "audio" },
  { kind: "tracker", icon: Target, label: (t) => t.kindTrackerShort, offeredAs: "tracker" },
  { kind: "drawing", icon: Brush, label: (t) => t.kindDrawing, offeredAs: "drawing" },
  { kind: "markdown", icon: MarkdownMark, label: (t) => t.kindMarkdown, offeredAs: "markdown" },
  { kind: "checklist", icon: CheckSquare, label: (t) => t.kindChecklist, offeredAs: "checklist" },
  { kind: "text", icon: PenLine, label: (t) => t.shareTargetNote, offeredAs: null },
];

/** The kinds the button unfolds under these settings, top to bottom. */
export function fabKinds(settings: Pick<SettingsState, "hiddenNoteKinds">, purpose: NotePurpose, hasTemplates: boolean): readonly FabKind[] {
  return KINDS.filter((k) => {
    if (k.kind === "template") {
      return purpose === "note" && hasTemplates;
    }
    if (k.kind === "audio-recording" && purpose === "template") {
      return false;
    }
    return k.offeredAs === null || !settings.hiddenNoteKinds.includes(k.offeredAs);
  }).map((k) => k.kind);
}

export function HomeFabs() {
  const t = useT();
  const hidden = useSettings((s) => s.hiddenNoteKinds);
  const purpose = useUi(composePurposeOf);
  const hasTemplates = useHasTemplates();
  const offered = fabKinds({ hiddenNoteKinds: hidden }, purpose, hasTemplates);
  const kinds = KINDS.filter((k) => offered.includes(k.kind));
  const [open, setOpen] = useState(false);
  const root = useRef<HTMLDivElement>(null);
  const reduced = useReducedMotion();
  const newNote = useNewNote();
  const dialogs = useShellDialogs();
  const ui = useUiController();

  // A tap anywhere else folds the menu.
  useEffect(() => {
    if (!open) {
      return;
    }
    const onDown = (event: PointerEvent): void => {
      if (root.current && !root.current.contains(event.target as Node)) {
        setOpen(false);
      }
    };
    const onKey = (event: KeyboardEvent): void => {
      if (event.key === "Escape") {
        setOpen(false);
      }
    };
    document.addEventListener("pointerdown", onDown);
    document.addEventListener("keydown", onKey);
    return () => {
      document.removeEventListener("pointerdown", onDown);
      document.removeEventListener("keydown", onKey);
    };
  }, [open]);

  const pick = (kind: FabKind, source: HTMLElement): void => {
    setOpen(false);
    if (kind === "audio-recording") {
      dialogs.open({ type: "recording", labelIds: composeLabelIdsOf(ui.state) });
      return;
    }
    if (kind === "template") {
      dialogs.open({ type: "templates" });
      return;
    }
    newNote(kind, source);
  };

  // Up and Down walk the unfolded kinds and the button, as in a menu.
  const onArrow = (event: React.KeyboardEvent<HTMLDivElement>): void => {
    if (!open || (event.key !== "ArrowUp" && event.key !== "ArrowDown")) {
      return;
    }
    const buttons = Array.from(root.current?.querySelectorAll("button") ?? []);
    const at = buttons.indexOf(document.activeElement as HTMLButtonElement);
    const step = event.key === "ArrowUp" ? -1 : 1;
    const next = buttons[at < 0 ? buttons.length - 1 : (at + step + buttons.length) % buttons.length];
    next?.focus();
    event.preventDefault();
  };

  if (kinds.length === 0) {
    return null;
  }
  const tip = open ? t.close : purpose === "template" ? t.newTemplate : t.newNote;

  return (
    <div ref={root} onKeyDown={onArrow} className="pointer-events-none flex flex-col items-end gap-2">
      {/* A short window (a phone on its side) sets the kinds side by side. */}
      <div className="flex flex-col items-end gap-2 [@media(max-height:560px)]:grid [@media(max-height:560px)]:grid-cols-2 [@media(max-height:560px)]:justify-items-end">
        <AnimatePresence>
          {open
            ? kinds.map((entry, i) => {
                const fromButton = kinds.length - 1 - i;
                return (
                  <motion.button
                    key={entry.kind}
                    type="button"
                    onClick={(event) => pick(entry.kind, event.currentTarget)}
                    className="pointer-events-auto inline-flex h-12 items-center gap-3 rounded-md border border-outline-variant bg-surface px-4 text-sm font-semibold text-on-surface shadow-raised outline-none transition-colors duration-150 ease-standard hover:bg-[color-mix(in_srgb,var(--surface),var(--on-surface)_6%)] focus-visible:ring-[3px] focus-visible:ring-ring/50"
                    initial={reduced ? { opacity: 0 } : { opacity: 0, y: 12 }}
                    animate={{
                      opacity: 1,
                      y: 0,
                      transition: { duration: DURATION.base / 1000, ease: EASE.emphasized, delay: reduced ? 0 : fromButton * STAGGER_S },
                    }}
                    exit={{
                      opacity: 0,
                      y: reduced ? 0 : 12,
                      transition: { duration: DURATION.fast / 1000, ease: EASE.standard, delay: reduced ? 0 : i * STAGGER_S * 0.5 },
                    }}
                  >
                    <entry.icon aria-hidden className="size-[18px] text-on-surface-variant" />
                    {entry.label(t)}
                  </motion.button>
                );
              })
            : null}
        </AnimatePresence>
      </div>
      <Tooltip>
        <TooltipTrigger asChild>
          <motion.button
            type="button"
            aria-label={tip}
            aria-expanded={open}
            onClick={() => setOpen((v) => !v)}
            whileHover={reduced ? undefined : { scale: 1.06 }}
            transition={transitionFor(TRANSITION.fast, reduced)}
            className="pointer-events-auto mt-1 inline-flex size-14 items-center justify-center rounded-md bg-primary-container text-on-primary-container shadow-raised outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50"
          >
            <motion.span animate={{ rotate: open ? 45 : 0 }} transition={transitionFor(TRANSITION.base, reduced)} className="inline-flex">
              <Plus className="size-7" />
            </motion.span>
          </motion.button>
        </TooltipTrigger>
        <TooltipContent side="left">{tip}</TooltipContent>
      </Tooltip>
    </div>
  );
}
