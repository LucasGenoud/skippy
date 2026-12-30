// Shared motion tokens (`util/motion.dart`), so every animation feels like one
// system. Durations stay short (nothing over SLOW = 250ms but the decorative
// celebration and the looping pulse, which nothing waits on) and easing is
// never linear. Transitions ease with `emphasized` or `standard`; the other
// curves each have one job: `pop` for a small glyph landing, `accelerate` for
// leaving, `swell` for a loop's rise and fall, `flourish` for the checkbox
// tick.
//
// CSS: the same values live in globals.css as --motion-fast/base/slow/pulse
// and the Tailwind easings ease-emphasized / ease-standard / ease-back (pop) /
// ease-accelerate / ease-swell / ease-flourish, so `duration-150 ease-standard`
// in a class is the FAST/standard pair here.

import { cubicBezier, type Transition, type Variants } from "motion/react";

/** Durations in milliseconds. */
export const DURATION = {
  /** Small state flips: hover, press, toggles, a check landing. */
  fast: 150,
  /** The workhorse: reflows, morphs, most transitions, overlay entrances. */
  base: 240,
  /** The ceiling, for larger entrances (view changes, staggered grids). */
  slow: 250,
  /** The one exception: the all-done burst, which nothing waits on. */
  celebration: 1100,
  /**
   * Something just dismissed that must get out of the way at once (the
   * composer closing on a click elsewhere). Not zero, so an exit still runs.
   */
  immediate: 1,
  /**
   * One cycle of a looping indicator: a loading shimmer, a pulse while
   * something works, the recording ripple, typing dots, the sync spinner.
   */
  pulse: 1400,
} as const;

type Bezier = readonly [number, number, number, number];

/** Cubic-bezier control points, usable as a `motion` `ease`. */
export const EASE = {
  /** Material 3 emphasized: enter/exit, anything that grows or morphs. */
  emphasized: [0.2, 0, 0, 1],
  /** easeOutCubic: hovers, fades, moves in place. */
  standard: [0.215, 0.61, 0.355, 1],
  /**
   * easeOutBack (`Motion.pop`): a small glyph landing with a slight
   * overshoot, a pin, a swatch's check, a chosen icon. Never for a surface or
   * a reflow.
   */
  back: [0.175, 0.885, 0.32, 1.275],
  /** Same curve as `back`, under Flutter's name. */
  pop: [0.175, 0.885, 0.32, 1.275],
  /** easeIn: leaving, the counterpart of `standard` for an exit that should not linger. */
  accelerate: [0.42, 0, 1, 1],
  /** easeInOutCubic: the rise and fall inside a loop, so a pulse turns softly. */
  swell: [0.645, 0.045, 0.355, 1],
  /**
   * `standard` played backwards: how a Flutter route, menu or dialog with
   * `reverseCurve: standard` closes (it starts slow and gets out of the way).
   * For exits that mirror an entrance; `ease-exit` in classes.
   */
  exit: [0.645, 0, 0.785, 0.39],
} as const satisfies Record<string, Bezier>;

const FLOURISH_PERIOD = 0.4;

/**
 * `Motion.flourish` (Flutter's elasticOut, period 0.4): the checkbox tick's
 * springy settle, the one place a bounce is wanted. Not a bezier, so classes
 * use `ease-flourish` (a CSS `linear()` in globals.css) and `motion` this.
 */
export function flourish(t: number): number {
  if (t <= 0 || t >= 1) {
    return t <= 0 ? 0 : 1;
  }
  const shift = FLOURISH_PERIOD / 4;
  return 2 ** (-10 * t) * Math.sin(((t - shift) * 2 * Math.PI) / FLOURISH_PERIOD) + 1;
}

/** A CSS `cubic-bezier()` for an easing. */
export function cssEase(ease: Bezier): string {
  return `cubic-bezier(${ease.join(", ")})`;
}

/** The copy under the pointer while a note is dragged: the slot it would land in shows through. */
export const DRAG_COPY_OPACITY = 0.7;

const MS_PER_S = 1000;
const seconds = (ms: number): number => ms / MS_PER_S;

/** `motion` transitions for the common cases. */
export const TRANSITION = {
  fast: { duration: seconds(DURATION.fast), ease: [...EASE.standard] },
  base: { duration: seconds(DURATION.base), ease: [...EASE.emphasized] },
  slow: { duration: seconds(DURATION.slow), ease: [...EASE.emphasized] },
  pop: { duration: seconds(DURATION.fast), ease: [...EASE.back] },
  /** An exit that should not linger: FAST on the accelerate curve. */
  leave: { duration: seconds(DURATION.fast), ease: [...EASE.accelerate] },
  /** One loop of a pulse; add `repeat: Infinity, repeatType: "reverse"`. */
  pulse: { duration: seconds(DURATION.pulse) / 2, ease: [...EASE.swell] },
  /**
   * For motion that can be retargeted mid-flight (a dragged card settling):
   * critically damped, perceived as BASE long. A tween restarted midway jumps
   * in speed; a spring keeps the speed it has.
   */
  spring: { type: "spring", visualDuration: seconds(DURATION.base), bounce: 0 },
} as const satisfies Record<string, Transition>;

/**
 * A row that folds open and shut, so what sits below glides. Spread onto a
 * `motion` element inside AnimatePresence, with its own `transition`.
 */
export const FOLD = {
  initial: { opacity: 0, height: 0 },
  animate: { opacity: 1, height: "auto" },
  exit: { opacity: 0, height: 0 },
} as const;

/** A small control that scales in and out where it stands. Used like FOLD. */
export const POP = {
  initial: { opacity: 0, scale: 0.6 },
  animate: { opacity: 1, scale: 1 },
  exit: { opacity: 0, scale: 0.6 },
} as const;

/**
 * Overlays open with BASE/emphasized and close over FAST on `standard` played
 * backwards (`Motion.menu`'s reverseCurve), as Flutter reverses them.
 */
const OVERLAY = {
  open: TRANSITION.base,
  close: { duration: seconds(DURATION.fast), ease: [...EASE.exit] },
} as const satisfies Record<string, Transition>;

const NO_MOTION: Transition = { duration: 0 };
const REDUCED_QUERY = "(prefers-reduced-motion: reduce)";

/** Whether the OS asks for reduced motion. False where there is no window. */
export function prefersReducedMotion(): boolean {
  if (typeof window === "undefined" || typeof window.matchMedia !== "function") {
    return false;
  }
  return window.matchMedia(REDUCED_QUERY).matches;
}

/**
 * The transition to use, or an instant one under reduced motion. Pass the
 * value of motion's `useReducedMotion()` from a component; omit it to read the
 * media query now.
 */
export function transitionFor(transition: Transition, reduced: boolean | null = prefersReducedMotion()): Transition {
  return reduced ? NO_MOTION : transition;
}

/** How far a full page travels as it arrives or leaves (`MaterialPageRoute`). */
const PAGE_SHIFT_PX = 24;

/**
 * A full page pushed over another (settings, workspace pages, chat, a phone
 * settings page over its index; `util/page_slide.dart`): it arrives 24px from
 * the right while fading in (BASE, emphasized), and leaves the same way over
 * FAST, standard reversed. Only the page moves; the
 * one beneath stays put. Use as `motion` variants with `initial="enter"`,
 * `animate="shown"` and `exit="leave"`.
 */
const PAGE = {
  enter: { opacity: 0, x: PAGE_SHIFT_PX },
  shown: { opacity: 1, x: 0, transition: TRANSITION.base },
  leave: { opacity: 0, x: PAGE_SHIFT_PX, transition: OVERLAY.close },
} as const satisfies Variants;

const STILL_PAGE = {
  enter: { opacity: 0, x: 0 },
  shown: { opacity: 1, x: 0, transition: NO_MOTION },
  leave: { opacity: 0, x: 0, transition: NO_MOTION },
} as const satisfies Variants;

/** [PAGE] or, under reduced motion, a page that appears and leaves at once. */
export function pageVariants(reduced: boolean | null): Variants {
  return reduced ? STILL_PAGE : PAGE;
}

/** How far a view's notes rise when they replace another view's (`Motion.viewSlide`). */
const VIEW_SHIFT_PX = 12;

/**
 * Share of its entrance an incoming view waits before showing, so it arrives
 * as the outgoing one is nearly gone (`_viewEnterDelay`).
 */
const VIEW_ENTER_DELAY = 0.35;

/**
 * One set of notes replacing another (a view, collection or workspace switch,
 * or the grid, a board and the agenda trading places), a fade through
 * (`Motion.viewSwap`): the old set fades out where it is over FAST, and the new
 * one, hidden for the first 35% of BASE, fades in as it rises 12px into place
 * on the emphasized curve. Sliding the old set away while the new one rose
 * dragged two grids through each other. Use as `motion` variants with
 * `initial="enter"`, `animate="shown"` and `exit="leave"`, or use ViewSwap.
 */
const emphasizedCurve = cubicBezier(...EASE.emphasized);

// Flutter derives the entering view's opacity from its eased progress, not
// from time: hidden until the rise is 35% done, then fading in with the rest.
const viewEnterOpacity = (x: number): number => Math.min(1, Math.max(0, (emphasizedCurve(x) - VIEW_ENTER_DELAY) / (1 - VIEW_ENTER_DELAY)));

const VIEW_SWAP = {
  enter: { opacity: 0, y: VIEW_SHIFT_PX },
  shown: {
    opacity: 1,
    y: 0,
    transition: {
      y: TRANSITION.base,
      opacity: { duration: seconds(DURATION.base), ease: viewEnterOpacity },
    },
  },
  leave: { opacity: 0, y: 0, transition: TRANSITION.fast },
} as const satisfies Variants;

const STILL_VIEW = {
  enter: { opacity: 0, y: 0 },
  shown: { opacity: 1, y: 0, transition: NO_MOTION },
  leave: { opacity: 0, y: 0, transition: NO_MOTION },
} as const satisfies Variants;

/** [VIEW_SWAP] or, under reduced motion, a view that appears and leaves at once. */
export function viewSwapVariants(reduced: boolean | null): Variants {
  return reduced ? STILL_VIEW : VIEW_SWAP;
}

/** Which way a roll turns: "up" moves on, "down" goes back (`RollDirection`). */
export type RollDirection = "up" | "down";

/** The emphasized curve played backwards, for a reversed Flutter animation. */
const EMPHASIZED_REVERSED: Bezier = [1, 0, 0.8, 1];

/** Share of a roll's exit its fade takes. */
const ROLL_OUT_FADE_SHARE = 0.6;

/** How far each half of a pane roll travels (`RollSwitcher.paneTravel`). */
export const ROLL_PANE_PX = 24;

/**
 * A slot whose content rolls vertically when it changes (`RollSwitcher`):
 * moving "up", the old content leaves upward and the new rises from below;
 * "down" mirrors both. Movement is BASE on the emphasized curve; the incoming
 * side fades in over the last 70% (standard), the outgoing side is gone by
 * the time the new one is half visible. Pass `{ direction, travel }` as the
 * variants' `custom`. Use RollSwitcher or RollingText rather than these.
 */
export function rollVariants(reduced: boolean | null): Variants {
  if (reduced) {
    return {
      enter: { opacity: 0, y: 0 },
      shown: { opacity: 1, y: 0, transition: NO_MOTION },
      leave: { opacity: 0, y: 0, transition: NO_MOTION },
    };
  }
  const base = seconds(DURATION.base);
  return {
    enter: ({ direction, travel }: RollCustom) => ({ opacity: 0, y: rollOffset(travel, direction === "up" ? 1 : -1) }),
    shown: {
      opacity: [0, 0, 1],
      y: 0,
      transition: {
        y: TRANSITION.base,
        opacity: { duration: base, times: [0, 0.3, 1], ease: [...EASE.standard] },
      },
    },
    // Flutter runs the outgoing side's animation in reverse: its emphasized
    // move plays back to front (the flipped curve) and its Interval(0.4, 1)
    // fade is spent in the first 60% of the exit, evenly.
    leave: ({ direction, travel }: RollCustom) => ({
      opacity: 0,
      y: rollOffset(travel, direction === "up" ? -1 : 1),
      transition: {
        y: { duration: base, ease: [...EMPHASIZED_REVERSED] },
        opacity: { duration: base * ROLL_OUT_FADE_SHARE, ease: (x: number) => x },
      },
    }),
  };
}

/** The `custom` value rollVariants reads: travel in px, or in em as "0.6em". */
export interface RollCustom {
  direction: RollDirection;
  travel: number | `${number}em`;
}

function rollOffset(travel: RollCustom["travel"], sign: 1 | -1): number | string {
  return typeof travel === "number" ? sign * travel : `${sign * Number.parseFloat(travel)}em`;
}

/**
 * The longest an exit may hold its slot before it is removed regardless: a
 * safety net for an overlay whose exit never reports back.
 */
export const EXIT_TIMEOUT_MS = 1000;
