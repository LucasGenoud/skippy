"use client";

import { useEffect, useRef, useState } from "react";
import { AnimatePresence, motion, useReducedMotion, type Transition } from "motion/react";
import { LoaderCircle, Search, SlidersHorizontal, Sparkles, X } from "@/lib/theme/material-icons";
import { cn } from "cn";
import { IconButton } from "@/components/common/icon-button";
import { useT } from "@/lib/i18n";
import { useSemanticSearch, useSession, useSettings, useUi, useUiController } from "@/lib/store";
import { DURATION, EASE, POP, TRANSITION, transitionFor } from "@/lib/theme/motion";
import { querySegments } from "./search-rules";
import { useShellDialogs } from "./shell-dialogs";

const BLUR_SETTLE_MS = 120;

/** Share of the swap the new icons wait: both sets sit in the same spots, so the old must be nearly gone. */
const SWAP_ENTER_DELAY = 0.35;

const SWAP_ENTER = {
  duration: (DURATION.base * (1 - SWAP_ENTER_DELAY)) / 1000,
  delay: (DURATION.base * SWAP_ENTER_DELAY) / 1000,
  ease: [...EASE.standard],
} satisfies Transition;

/**
 * The search box: the query as typed, with its `label:`/`is:` operators
 * tinted behind the text so filters read apart from words; clear, the filter
 * sheet, and the semantic toggle (a spinner while ranking). The field stays a
 * plain input, so caret, selection and autocorrect behave normally.
 *
 * "compact" is the phone bar, where the shortcuts beside the field give way
 * to the search controls once it is focused or holds a query.
 */
export function SearchField({
  variant,
  idleControls,
  leading,
}: {
  variant: "wide" | "compact";
  /** The phone pill's drawer button, inside its left edge. */
  leading?: React.ReactNode;
  /** The phone bar's controls while not searching (chat, avatar). */
  idleControls?: React.ReactNode;
}) {
  const t = useT();
  const ui = useUiController();
  const session = useSession();
  const dialogs = useShellDialogs();
  const query = useUi((s) => s.query);
  const focusRequest = useUi((s) => s.searchFocusRequest);
  const semanticOffered = useUi((s) => s.semantic.refusedIn === null || s.semantic.refusedIn !== s.activeWorkspaceId);
  const semanticBusy = useUi((s) => s.semantic.busy);
  const ranking = useSettings((s) => s.semanticRanking);
  const capable = useSemanticSearch();
  const input = useRef<HTMLInputElement>(null);
  const backdrop = useRef<HTMLDivElement>(null);
  const [focused, setFocused] = useState(false);
  const blurTimer = useRef<number | null>(null);
  const reduced = useReducedMotion();
  const fade = transitionFor(TRANSITION.fast, reduced);
  const swapIn = transitionFor(SWAP_ENTER, reduced);

  // Each request (the "/" key, Cmd K, the filter sheet closing) takes focus.
  useEffect(() => {
    if (focusRequest === 0) {
      return;
    }
    const el = input.current;
    if (!el) {
      return;
    }
    el.focus();
    el.setSelectionRange(el.value.length, el.value.length);
  }, [focusRequest]);

  const syncScroll = (): void => {
    if (backdrop.current && input.current) {
      backdrop.current.scrollLeft = input.current.scrollLeft;
    }
  };

  const semantic = capable && semanticOffered;
  const searching = query !== "";
  const showSearchControls = variant === "wide" || focused || searching;

  const controls = (
    // On the phone bar, each icon is centred where the chat or avatar button was.
    <span className={cn("flex shrink-0 items-center", variant === "compact" && "gap-2.5 pr-2.5")}>
      <AnimatePresence initial={false}>
        {searching ? (
          <motion.span key="clear" {...POP} transition={fade}>
            <IconButton
              size="sm"
              label={t.clearSearch}
              icon={<X />}
              onClick={() => {
                ui.clearQuery();
                input.current?.focus();
              }}
            />
          </motion.span>
        ) : null}
      </AnimatePresence>
      <IconButton size="sm" label={t.searchFilters} icon={<SlidersHorizontal />} onClick={() => dialogs.open({ type: "filters" })} />
      {semantic ? (
        <span className="grid size-8 place-items-center">
          <AnimatePresence initial={false}>
            {semanticBusy ? (
              <motion.span
                key="busy"
                role="status"
                aria-label={t.searchByMeaning}
                className="flex [grid-area:1/1] items-center justify-center"
                {...POP}
                transition={fade}
              >
                <LoaderCircle className="size-[18px] animate-spin-pulse text-primary" />
              </motion.span>
            ) : (
              <motion.span key="toggle" className="flex [grid-area:1/1]" {...POP} transition={fade}>
                <IconButton
                  size="sm"
                  label={ranking ? t.semanticOn : t.searchByMeaning}
                  active={ranking}
                  icon={<Sparkles />}
                  onClick={() => session.toggleSemanticRanking()}
                />
              </motion.span>
            )}
          </AnimatePresence>
        </span>
      ) : null}
    </span>
  );

  // Only the input starts search mode. Focus within the pill keeps its
  // current controls mounted long enough for them to receive a click.
  const onFocus = (event: React.FocusEvent<HTMLDivElement>): void => {
    if (blurTimer.current !== null) {
      window.clearTimeout(blurTimer.current);
      blurTimer.current = null;
    }
    if (event.target === input.current) {
      setFocused(true);
    }
  };
  const onBlur = (event: React.FocusEvent<HTMLDivElement>): void => {
    if (event.currentTarget.contains(event.relatedTarget as Node | null)) {
      return;
    }
    blurTimer.current = window.setTimeout(() => {
      blurTimer.current = null;
      setFocused(false);
    }, BLUR_SETTLE_MS);
  };

  return (
    <div
      onFocus={onFocus}
      onBlur={onBlur}
      className={cn(
        "flex min-w-0 flex-1 items-center rounded-md border transition-[background-color,border-color,box-shadow] duration-150 ease-standard",
        variant === "wide" ? "h-9" : "h-11",
        focused ? "border-outline-variant bg-surface shadow-raised dark:bg-surface-container-highest" : "border-transparent bg-surface-container-high",
      )}
    >
      {variant === "wide" ? <Search aria-hidden className="ml-3 size-4 shrink-0 text-on-surface-variant" /> : <span className="shrink-0 pl-1">{leading}</span>}
      <div className="relative mx-2 min-w-0 flex-1 self-stretch">
        <div
          ref={backdrop}
          aria-hidden
          className="pointer-events-none absolute inset-0 flex items-center overflow-hidden text-sm whitespace-pre text-transparent"
        >
          {querySegments(query).map((seg, i) => (
            <span key={i} className={cn(seg.kind === "filter" && "rounded-xs bg-secondary-container", seg.kind === "excluded" && "rounded-xs bg-excluded")}>
              {seg.text}
            </span>
          ))}
        </div>
        <input
          ref={input}
          type="search"
          role="searchbox"
          aria-label={t.searchYourNotes}
          enterKeyHint="search"
          autoComplete="off"
          spellCheck={false}
          placeholder={variant === "wide" ? t.settingsSearch : t.searchYourNotes}
          value={query}
          onChange={(e) => ui.setQuery(e.target.value)}
          onScroll={syncScroll}
          onSelect={syncScroll}
          className="relative h-full w-full bg-transparent text-sm text-on-surface outline-none placeholder:text-on-surface-variant [&::-webkit-search-cancel-button]:hidden"
        />
      </div>
      <span className="inline-grid shrink-0 pr-1">
        <AnimatePresence initial={false} mode="popLayout">
          {showSearchControls ? (
            <motion.span
              key="search"
              className="[grid-area:1/1] flex items-center"
              initial={{ opacity: 0 }}
              animate={{ opacity: 1, transition: swapIn }}
              exit={{ opacity: 0, transition: fade }}
            >
              {controls}
            </motion.span>
          ) : (
            <motion.span
              key="idle"
              className="[grid-area:1/1] flex items-center"
              initial={{ opacity: 0 }}
              animate={{ opacity: 1, transition: swapIn }}
              exit={{ opacity: 0, transition: fade }}
            >
              {idleControls}
            </motion.span>
          )}
        </AnimatePresence>
      </span>
    </div>
  );
}
