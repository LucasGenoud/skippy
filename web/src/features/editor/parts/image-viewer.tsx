"use client";

import { useEffect, useRef, useState, type PointerEvent } from "react";
import { ChevronLeft, ChevronRight, CircleAlert, Copy, Download, ImageOff, X } from "@/lib/theme/material-icons";
import { AnimatePresence, motion, useReducedMotion, type Variants } from "motion/react";
import { Dialog as DialogPrimitive } from "radix-ui";
import { cn } from "cn";

import { IconButton } from "@/components/common/icon-button";
import { showAppSnack } from "@/components/common/snack";
import { useT } from "@/lib/i18n";
import type { Attachment } from "@/lib/models/note";
import { DURATION, EASE } from "@/lib/theme/motion";
import { canCopyImages, copyImageUrl, isSvg } from "../lib/image-clipboard";
import { downloadUrl } from "./download";

// A note's pictures full size (`image_viewer.dart`): black, the picture fitted,
// "2 / 5" in the corner, copy, download and close. With several pictures the
// arrows, keys and a sideways swipe step through them. Wheel, pinch and
// keyboard zoom keep the current page under the pointer.

const MS = 1000;
/** A swipe further than this share of the width, or flung, turns the page. */
const SWIPE_SHARE = 0.2;
const SWIPE_VELOCITY = 500;
const ON_DARK = "text-white hover:bg-white/15 hover:text-white disabled:text-white/40";

export interface ImageViewerProps {
  images: readonly Attachment[];
  /** The picture shown first, or null while closed. */
  index: number | null;
  urlOf(attachment: Attachment): string;
  onClose(): void;
}

export function ImageViewer({ images, index, urlOf, onClose }: ImageViewerProps) {
  const open = index !== null && images.length > 0;
  return (
    <DialogPrimitive.Root open={open} onOpenChange={(next) => !next && onClose()}>
      <DialogPrimitive.Portal>
        <DialogPrimitive.Overlay className="fixed inset-0 z-50 bg-black data-[state=closed]:animate-out data-[state=closed]:fade-out-0 data-[state=closed]:duration-150 data-[state=open]:animate-in data-[state=open]:fade-in-0 data-[state=open]:duration-240" />
        <DialogPrimitive.Content
          aria-describedby={undefined}
          className="fixed inset-0 z-50 flex flex-col outline-none data-[state=closed]:animate-out data-[state=closed]:fade-out-0 data-[state=closed]:duration-150 data-[state=open]:animate-in data-[state=open]:fade-in-0 data-[state=open]:duration-240"
        >
          {open ? <Pages images={images} initial={Math.min(index, images.length - 1)} urlOf={urlOf} /> : null}
        </DialogPrimitive.Content>
      </DialogPrimitive.Portal>
    </DialogPrimitive.Root>
  );
}

function Pages({ images, initial, urlOf }: { images: readonly Attachment[]; initial: number; urlOf(a: Attachment): string }) {
  const t = useT();
  const reduced = useReducedMotion();
  const [{ index, direction }, setPage] = useState({ index: initial, direction: 0 });
  const shown = Math.min(index, images.length - 1);
  const current = images[shown];
  const several = images.length > 1;

  const step = (delta: number): void => {
    const target = shown + delta;
    if (target < 0 || target >= images.length) {
      return;
    }
    setPage({ index: target, direction: delta });
  };

  useEffect(() => {
    const onKey = (event: KeyboardEvent): void => {
      if (event.key === "ArrowLeft") {
        step(-1);
      } else if (event.key === "ArrowRight") {
        step(1);
      }
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  });

  if (!current) {
    return null;
  }
  const url = urlOf(current);
  const name = current.filename || t.imageWord;
  const variants: Variants = {
    enter: (d: number) => ({ x: reduced || d === 0 ? 0 : `${d * 100}%`, opacity: reduced ? 0 : 1 }),
    shown: { x: 0, opacity: 1 },
    gone: (d: number) => ({ x: reduced || d === 0 ? 0 : `${-d * 100}%`, opacity: reduced ? 0 : 1 }),
  };

  const copy = async (): Promise<void> => {
    const copied = await copyImageUrl(url);
    showAppSnack(copied ? t.imageCopied : t.imageCopyFailed, { icon: copied ? Copy : CircleAlert, kind: copied ? "normal" : "danger" });
  };

  return (
    <>
      <DialogPrimitive.Title className="sr-only">{name}</DialogPrimitive.Title>
      <div className="flex items-center gap-1 p-2 pl-4">
        {several ? (
          <span className="text-sm font-medium text-white/70 tabular-nums" aria-label={t.imageOf(shown + 1, images.length)}>
            {shown + 1} / {images.length}
          </span>
        ) : null}
        <span className="flex-1" />
        {canCopyImages() && !isSvg(current.mime, current.filename) ? (
          <IconButton label={t.copyImage} icon={<Copy />} className={ON_DARK} onClick={() => void copy()} />
        ) : null}
        <IconButton label={t.downloadImage} icon={<Download />} className={ON_DARK} onClick={() => void downloadUrl(url, name)} />
        <DialogPrimitive.Close asChild>
          <IconButton label={t.closeImage} icon={<X />} className={ON_DARK} />
        </DialogPrimitive.Close>
      </div>
      <div className="relative min-h-0 flex-1 overflow-hidden">
        <AnimatePresence initial={false} custom={direction}>
          <motion.div
            key={current.id}
            custom={direction}
            variants={variants}
            initial="enter"
            animate="shown"
            exit="gone"
            transition={{ duration: reduced ? DURATION.fast / MS : DURATION.base / MS, ease: [...EASE.emphasized] }}
            className="absolute inset-0 px-3 pb-3"
          >
            <Picture url={url} name={name} onPage={several ? step : undefined} />
          </motion.div>
        </AnimatePresence>
        {several ? (
          <>
            <IconButton
              label={t.previousImage}
              icon={<ChevronLeft />}
              size="lg"
              disabled={shown === 0}
              className={cn("absolute top-1/2 left-2 -translate-y-1/2 bg-black/40", ON_DARK)}
              onClick={() => step(-1)}
            />
            <IconButton
              label={t.nextImage}
              icon={<ChevronRight />}
              size="lg"
              disabled={shown === images.length - 1}
              className={cn("absolute top-1/2 right-2 -translate-y-1/2 bg-black/40", ON_DARK)}
              onClick={() => step(1)}
            />
          </>
        ) : null}
      </div>
    </>
  );
}

interface Point {
  x: number;
  y: number;
}

interface View extends Point {
  scale: number;
}

const FIT: View = { scale: 1, x: 0, y: 0 };
const MAX_ZOOM = 5;
const ZOOM_STEP = 1.25;
const distance = (first: Point, second: Point): number => Math.hypot(first.x - second.x, first.y - second.y);
const midpoint = (first: Point, second: Point): Point => ({ x: (first.x + second.x) / 2, y: (first.y + second.y) / 2 });
const clamp = (value: number, min: number, max: number): number => Math.max(min, Math.min(max, value));

function Picture({ url, name, onPage }: { url: string; name: string; onPage?(step: number): void }) {
  const [loaded, setLoaded] = useState(false);
  const [broken, setBroken] = useState(false);
  const [view, setView] = useState(FIT);
  const current = useRef(FIT);
  const viewport = useRef<HTMLDivElement>(null);
  const image = useRef<HTMLImageElement>(null);
  const pointers = useRef(new Map<number, Point>());
  const swipe = useRef<{ start: Point; at: number } | null>(null);

  const update = (next: View): void => {
    const box = viewport.current;
    const picture = image.current;
    if (!box || !picture) {
      return;
    }
    const maxX = Math.max(0, (picture.offsetWidth * next.scale - box.clientWidth) / 2);
    const maxY = Math.max(0, (picture.offsetHeight * next.scale - box.clientHeight) / 2);
    current.current = { scale: next.scale, x: clamp(next.x, -maxX, maxX), y: clamp(next.y, -maxY, maxY) };
    setView(current.current);
  };

  const zoom = (factor: number, from: Point, to = from): void => {
    const box = viewport.current?.getBoundingClientRect();
    if (!box) {
      return;
    }
    const value = current.current;
    const scale = clamp(value.scale * factor, 1, MAX_ZOOM);
    const ratio = scale / value.scale;
    const x = box.left + box.width / 2;
    const y = box.top + box.height / 2;
    update({ scale, x: to.x - x - (from.x - x - value.x) * ratio, y: to.y - y - (from.y - y - value.y) * ratio });
  };

  useEffect(() => {
    const box = viewport.current;
    if (!box) {
      return;
    }
    const onWheel = (event: WheelEvent): void => {
      event.preventDefault();
      const unit = event.deltaMode === WheelEvent.DOM_DELTA_LINE ? 16 : 1;
      zoom(Math.exp((-event.deltaY * unit) / 300), { x: event.clientX, y: event.clientY });
    };
    box.addEventListener("wheel", onWheel, { passive: false });
    const observer = typeof ResizeObserver !== "undefined" ? new ResizeObserver(() => update(current.current)) : null;
    observer?.observe(box);
    return () => {
      box.removeEventListener("wheel", onWheel);
      observer?.disconnect();
    };
    // The gesture reads its current geometry and zoom from refs.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const down = (event: PointerEvent<HTMLDivElement>): void => {
    if (event.button !== 0 || pointers.current.size >= 2) {
      return;
    }
    const start = { x: event.clientX, y: event.clientY };
    pointers.current.set(event.pointerId, start);
    swipe.current = pointers.current.size === 1 && current.current.scale === 1 ? { start, at: event.timeStamp } : null;
    event.currentTarget.setPointerCapture(event.pointerId);
  };

  const move = (event: PointerEvent<HTMLDivElement>): void => {
    const old = pointers.current.get(event.pointerId);
    if (!old) {
      return;
    }
    const next = { x: event.clientX, y: event.clientY };
    const other = [...pointers.current.entries()].find(([id]) => id !== event.pointerId)?.[1];
    pointers.current.set(event.pointerId, next);
    if (other) {
      zoom(distance(next, other) / Math.max(1, distance(old, other)), midpoint(old, other), midpoint(next, other));
    } else if (current.current.scale > 1) {
      const before = current.current;
      update({ ...before, x: before.x + next.x - old.x, y: before.y + next.y - old.y });
    }
  };

  const up = (event: PointerEvent<HTMLDivElement>): void => {
    if (!pointers.current.delete(event.pointerId)) {
      return;
    }
    const start = swipe.current;
    swipe.current = null;
    if (event.type !== "pointerup" || !start || !onPage) {
      return;
    }
    const x = event.clientX - start.start.x;
    const y = event.clientY - start.start.y;
    const velocity = (Math.abs(x) * MS) / Math.max(1, event.timeStamp - start.at);
    if (Math.abs(x) > Math.abs(y) && (Math.abs(x) > event.currentTarget.clientWidth * SWIPE_SHARE || velocity > SWIPE_VELOCITY)) {
      onPage(x < 0 ? 1 : -1);
    }
  };

  return (
    <div
      ref={viewport}
      tabIndex={0}
      className={cn(
        "flex size-full touch-none items-center justify-center overflow-hidden outline-none focus-visible:ring-2 focus-visible:ring-white/60",
        view.scale > 1 && "cursor-grab active:cursor-grabbing",
      )}
      onPointerDown={down}
      onPointerMove={move}
      onPointerUp={up}
      onPointerCancel={up}
      onLostPointerCapture={up}
      onDoubleClick={(event) => (view.scale > 1 ? update(FIT) : zoom(2, { x: event.clientX, y: event.clientY }))}
      onKeyDown={(event) => {
        const rect = event.currentTarget.getBoundingClientRect();
        const center = { x: rect.left + rect.width / 2, y: rect.top + rect.height / 2 };
        if (event.key === "+" || event.key === "=") {
          zoom(ZOOM_STEP, center);
        } else if (event.key === "-") {
          zoom(1 / ZOOM_STEP, center);
        } else if (event.key === "0") {
          update(FIT);
        } else {
          return;
        }
        event.preventDefault();
      }}
    >
      {broken ? (
        <ImageOff aria-hidden className="size-10 text-white" />
      ) : (
        // eslint-disable-next-line @next/next/no-img-element
        <img
          ref={image}
          src={url}
          alt={name}
          draggable={false}
          onLoad={() => setLoaded(true)}
          onError={() => setBroken(true)}
          style={{ transform: `translate(${view.x}px, ${view.y}px) scale(${view.scale})` }}
          className={cn("max-h-full max-w-full object-contain transition-opacity duration-240 ease-standard select-none", loaded ? "opacity-100" : "opacity-0")}
        />
      )}
    </div>
  );
}
