import { animate, cubicBezier } from "motion/react";
import { navigate } from "@/lib/router";
import { DURATION, EASE } from "@/lib/theme/motion";

export interface Box {
  readonly left: number;
  readonly top: number;
  readonly width: number;
  readonly height: number;
}

export interface NoteSource {
  element: HTMLElement;
  box: Box;
  face: HTMLElement | null;
  radius: number;
  cardId?: string;
  focused?: HTMLElement;
}

let pending: { id: string; source: NoteSource } | null = null;

function snapshot(element: HTMLElement): HTMLElement {
  const clone = element.cloneNode(true) as HTMLElement;
  clone.removeAttribute("id");
  for (const node of clone.querySelectorAll("[id]")) {
    node.removeAttribute("id");
  }
  for (const control of clone.querySelectorAll("[data-morph-exclude]")) {
    control.remove();
  }
  for (const node of clone.querySelectorAll("img")) {
    node.loading = "eager";
  }
  clone.style.visibility = "";
  return clone;
}

/** Capture the actual origin before the route can fold its menu or move its grid. */
export function openNote(id: string, element: HTMLElement): void {
  pending = null;
  const rect = element.getBoundingClientRect();
  if (rect.width > 0 && rect.height > 0) {
    const radius = Number.parseFloat(getComputedStyle(element).borderTopLeftRadius) || 0;
    const focused = document.activeElement;
    const cardId = element.hasAttribute("data-card-focus") ? id : undefined;
    pending = {
      id,
      source: {
        element,
        box: rect,
        face: cardId ? snapshot(element) : null,
        radius,
        cardId,
        focused: focused instanceof HTMLElement && element.contains(focused) ? focused : undefined,
      },
    };
  }
  navigate({ name: "note", noteId: id });
}

export function takeNoteSource(id: string): NoteSource | null {
  const source = pending?.id === id ? pending.source : null;
  pending = null;
  return source;
}

export function returningSource(source: NoteSource | null): NoteSource | null {
  if (!source) {
    return null;
  }
  const element = source.element.isConnected
    ? source.element
    : source.cardId
      ? document.querySelector<HTMLElement>(`[data-card-focus="${CSS.escape(source.cardId)}"]`)
      : null;
  if (!element) {
    return null;
  }
  const rect = element.getBoundingClientRect();
  if (rect.width === 0 || rect.height === 0 || rect.bottom <= 0 || rect.top >= window.innerHeight) {
    return null;
  }
  return { ...source, element, box: rect, face: source.cardId ? snapshot(element) : null };
}

const mix = (a: number, b: number, t: number): number => a + (b - a) * t;
const easeFade = cubicBezier(...EASE.standard);
const easeOpen = cubicBezier(...EASE.emphasized);
const fade = (t: number, from: number, to: number): number => easeFade(Math.min(1, Math.max(0, (t - from) / (to - from))));

interface Frame {
  box: Box;
  radius: number;
}

interface SurfaceRun {
  stop(): void;
  done: Promise<void>;
  frame: Frame;
}

export function morphSurface(
  panel: HTMLElement,
  layer: HTMLElement,
  target: Box,
  from: Frame,
  to: Frame,
  source: NoteSource | null,
  direction: "open" | "close" | "resize",
  openingScrim?: HTMLElement | null,
): SurfaceRun {
  const closing = direction === "close";
  const child = source?.face;
  const easeGeometry = closing ? easeFade : easeOpen;
  if (child && source) {
    Object.assign(child.style, { width: `${source.box.width}px`, height: `${source.box.height}px`, margin: "0", boxShadow: "none" });
    layer.replaceChildren(child);
  }
  layer.style.backgroundColor = panel.style.background;
  const duration = DURATION.slow;
  const run: SurfaceRun = { frame: from, done: Promise.resolve(), stop: () => {} };

  const paint = (elapsed: number): void => {
    const t = easeGeometry(elapsed);
    const box = {
      left: mix(from.box.left, to.box.left, t),
      top: mix(from.box.top, to.box.top, t),
      width: mix(from.box.width, to.box.width, t),
      height: mix(from.box.height, to.box.height, t),
    };
    const radius = mix(from.radius, to.radius, t);
    run.frame = { box, radius };
    const share = closing ? 1 - elapsed : elapsed;
    const editorAlpha = direction === "resize" ? 1 : fade(share, 0.34, 0.82);
    Object.assign(layer.style, {
      display: "block",
      left: `${box.left}px`,
      top: `${box.top}px`,
      width: `${box.width}px`,
      height: `${box.height}px`,
      borderRadius: `${radius}px`,
    });
    if (child) {
      child.style.opacity = String(1 - fade(share, 0.18, 0.65));
    }
    if (direction !== "resize") {
      // Give the note face time to settle before bringing in its controls.
      panel.style.setProperty("--editor-chrome-opacity", String(fade(share, 0.72, 1)));
    }
    if (openingScrim) {
      openingScrim.style.opacity = String(fade(elapsed, 0.06, 0.9));
    }
    panel.style.transform = `translate(${box.left - target.left}px, ${box.top - target.top}px)`;
    panel.style.clipPath = `inset(0 ${Math.max(0, target.width - box.width)}px ${Math.max(0, target.height - box.height)}px 0 round ${radius}px)`;
    panel.style.opacity = String(editorAlpha);
  };

  paint(0);
  const animation = animate(0, 1, {
    duration: duration / 1000,
    ease: "linear",
    onUpdate: paint,
  });
  const reset = (): void => {
    layer.style.display = "none";
    layer.replaceChildren();
    panel.style.transform = "";
    panel.style.clipPath = "";
    panel.style.opacity = "";
    panel.style.removeProperty("--editor-chrome-opacity");
  };
  run.stop = () => {
    animation.stop();
    reset();
  };
  run.done = animation.then(() => {
    if (closing) {
      // Hold the last frame until the route releases the dialog.
      paint(1);
    } else {
      reset();
    }
  });
  return run;
}
