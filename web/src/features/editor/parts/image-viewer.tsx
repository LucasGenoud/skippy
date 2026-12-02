"use client";

import { useEffect, useState } from "react";
import { ChevronLeft, ChevronRight, CircleAlert, Copy, Download, ImageOff, X } from "lucide-react";
import { AnimatePresence, motion, useReducedMotion, type PanInfo, type Variants } from "motion/react";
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
// arrows, the arrow keys and a sideways swipe step through them; a click
// zooms the one shown to its natural size.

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
  const [zoomed, setZoomed] = useState(false);
  const shown = Math.min(index, images.length - 1);
  const current = images[shown];
  const several = images.length > 1;

  const step = (delta: number): void => {
    const target = shown + delta;
    if (target < 0 || target >= images.length) {
      return;
    }
    setZoomed(false);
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

  const onDragEnd = (_: unknown, info: PanInfo): void => {
    const width = window.innerWidth;
    if (info.offset.x < -width * SWIPE_SHARE || info.velocity.x < -SWIPE_VELOCITY) {
      step(1);
    } else if (info.offset.x > width * SWIPE_SHARE || info.velocity.x > SWIPE_VELOCITY) {
      step(-1);
    }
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
        {canCopyImages() && !isSvg(current.mime, current.filename) ? <IconButton label={t.copyImage} icon={<Copy />} className={ON_DARK} onClick={() => void copy()} /> : null}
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
            drag={several && !zoomed ? "x" : false}
            dragSnapToOrigin
            dragElastic={0.2}
            onDragEnd={onDragEnd}
            className={cn("absolute inset-0 px-3 pb-3", zoomed ? "overflow-auto" : "flex items-center justify-center")}
          >
            <Picture url={url} name={name} zoomed={zoomed} onToggleZoom={() => setZoomed((z) => !z)} />
          </motion.div>
        </AnimatePresence>
        {several ? (
          <>
            <IconButton label={t.previousImage} icon={<ChevronLeft />} size="lg" disabled={shown === 0} className={cn("absolute top-1/2 left-2 -translate-y-1/2 bg-black/40", ON_DARK)} onClick={() => step(-1)} />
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

function Picture({ url, name, zoomed, onToggleZoom }: { url: string; name: string; zoomed: boolean; onToggleZoom(): void }) {
  const [loaded, setLoaded] = useState(false);
  const [broken, setBroken] = useState(false);
  if (broken) {
    return <ImageOff aria-hidden className="size-10 text-white" />;
  }
  return (
    // eslint-disable-next-line @next/next/no-img-element
    <img
      src={url}
      alt={name}
      draggable={false}
      onLoad={() => setLoaded(true)}
      onError={() => setBroken(true)}
      onClick={onToggleZoom}
      className={cn(
        "transition-opacity duration-240 ease-standard select-none",
        loaded ? "opacity-100" : "opacity-0",
        zoomed ? "max-w-none cursor-zoom-out" : "max-h-full max-w-full cursor-zoom-in object-contain",
      )}
    />
  );
}
