import { useEffect, useRef, type ReactNode } from "react";
import { ArrowLeft, Eye, Maximize2, Minimize2, Pencil, RotateCcw, Search, Trash2, X } from "@/lib/theme/material-icons";
import { AnimatePresence, motion, useReducedMotion } from "motion/react";
import { cn } from "cn";

import { TooltipProvider } from "@/components/ui/tooltip";
import { IconButton } from "@/components/common/icon-button";
import { CrossFade } from "@/components/common/reveal";
import { RollingText } from "@/components/common/roll-switcher";
import { useT } from "@/lib/i18n";
import { TRANSITION, transitionFor } from "@/lib/theme/motion";
import { PinIcon } from "@/features/notes/pin-icon";
import { useAfterFrames } from "../lib/deferred";

// The editor's top bar (`_buildAppBar` in editor_screen.dart). Find-in-note
// swaps every action for its own field; a trashed note offers restore and
// delete; a live one pin and the note's actions. On a wide window a button
// lets the editor fill it. The bar's two halves cross-fade when the mode
// changes. The actions are built a frame after the editor opens, so the frame
// that starts the morph does not pay for them.

interface TopBarProps {
  wide: boolean;
  onClose(): void;
  trashed: boolean;
  pinned: boolean;
  finding: boolean;
  findQuery: string;
  matchCount: number;
  onFindQuery(query: string): void;
  onFindStep(step: 1 | -1): void;
  onCloseFind(): void;
  /** Markdown's mode, or null for other kinds. */
  preview: boolean | null;
  onTogglePreview(): void;
  onTogglePin(): void;
  onRestore(): void;
  onDeleteForever(): void;
  /** Whether the wide editor fills the window; null where it always does. */
  fullScreen: boolean | null;
  onToggleFullScreen(): void;
  /** The assignee button, where the note can be assigned. */
  assignee: ReactNode;
  /** The note's actions button. */
  actions: ReactNode;
}

function FindField(props: TopBarProps) {
  const t = useT();
  const input = useRef<HTMLInputElement>(null);
  useEffect(() => {
    input.current?.focus();
  }, []);
  const hasQuery = props.findQuery.trim() !== "";
  return (
    <div className="flex min-w-0 flex-1 items-center gap-1">
      <Search aria-hidden className="size-5 shrink-0 text-on-surface-variant" />
      <input
        ref={input}
        value={props.findQuery}
        onChange={(e) => props.onFindQuery(e.target.value)}
        onKeyDown={(e) => {
          if (e.key === "Enter") {
            e.preventDefault();
            props.onFindStep(e.shiftKey ? -1 : 1);
          }
        }}
        placeholder={t.findInNote}
        aria-label={t.findInNote}
        data-find-field=""
        className="h-9 min-w-0 flex-1 bg-transparent px-1 text-sm text-on-surface outline-none placeholder:text-on-surface-variant/70"
      />
      {hasQuery ? (
        <span className="shrink-0 text-xs text-on-surface-variant tabular-nums" aria-live="polite">
          <RollingText value={props.matchCount} label={t.matchesFound(props.matchCount)} />
        </span>
      ) : null}
      <IconButton size="sm" label={t.closeSearch} icon={<X />} onClick={props.onCloseFind} />
    </div>
  );
}

export function TopBar(props: TopBarProps) {
  const t = useT();
  const reduced = useReducedMotion();
  const built = useAfterFrames(1);
  return (
    <TooltipProvider>
      <header className={cn("flex h-14 shrink-0 items-center gap-1 px-2", !props.wide && "border-b border-hairline")}>
        <IconButton label={props.wide ? t.close : t.back} icon={props.wide ? <X /> : <ArrowLeft />} onClick={props.onClose} />
        <div className="grid min-w-0 flex-1 grid-cols-1">
          <CrossFade stateKey={props.finding} className="col-start-1 row-start-1 min-w-0 justify-self-stretch">
            {props.finding ? <FindField {...props} /> : <span />}
          </CrossFade>
        </div>
        {/* Find and the note's actions trade one slot: the actions fade out over the field, not off a cliff. */}
        <AnimatePresence initial={false} mode="popLayout">
          {props.finding || !built ? null : (
            <motion.div
              key="actions"
              className="flex items-center gap-0.5"
              initial={{ opacity: 0 }}
              animate={{ opacity: 1 }}
              exit={{ opacity: 0, pointerEvents: "none" }}
              transition={transitionFor(TRANSITION.fast, reduced)}
            >
              {props.preview !== null && !props.trashed ? (
                <CrossFade stateKey={props.preview}>
                  <IconButton label={props.preview ? t.editMarkdown : t.preview} icon={props.preview ? <Pencil /> : <Eye />} onClick={props.onTogglePreview} />
                </CrossFade>
              ) : null}
              {props.trashed ? (
                <>
                  <IconButton label={t.restore} icon={<RotateCcw />} onClick={props.onRestore} />
                  <IconButton label={t.deleteForever} icon={<Trash2 />} onClick={props.onDeleteForever} />
                </>
              ) : (
                <IconButton label={props.pinned ? t.unpin : t.pin} icon={<PinIcon pinned={props.pinned} />} active={props.pinned} onClick={props.onTogglePin} />
              )}
              {props.assignee}
              {props.fullScreen !== null ? (
                <CrossFade stateKey={props.fullScreen}>
                  <IconButton
                    label={props.fullScreen ? t.exitFullScreen : t.fullScreen}
                    icon={props.fullScreen ? <Minimize2 /> : <Maximize2 />}
                    onClick={props.onToggleFullScreen}
                  />
                </CrossFade>
              ) : null}
              {props.actions}
            </motion.div>
          )}
        </AnimatePresence>
      </header>
    </TooltipProvider>
  );
}
