"use client";

import { memo, useState } from "react";
import { ImageOff } from "@/lib/theme/material-icons";
import { cn } from "cn";

import type { Attachment } from "@/lib/models/note";
import { readStored, writeStored } from "@/lib/browser/storage";

// A note's image attachment (`util/note_image.dart`, `util/attachment_image.dart`).
//
// File URLs are signed and rotate every hour, but attachment bytes never
// change. Keying the <img> on the URL would refetch every picture in the grid
// at each rollover, so the first URL an attachment was shown with stays its
// source until it stops working; only then is the fresh one used.
//
// The box grows to the picture's own aspect ratio (known once it loads, and
// remembered), capped at [maxHeight]; taller pictures crop from the bottom.

/** A neutral height while the aspect ratio is unknown. */
const ESTIMATED_HEIGHT = 160;

interface Known {
  url: string;
  aspect: number | null;
}

const known = new Map<string, Known>();

// Aspect ratios outlive the page, so a reload lays a picture out at its real
// height at once instead of growing the card when the bytes arrive.
const ASPECT_STORE_KEY = "skippy.imageAspects";
const ASPECT_STORE_CAP = 400;
let storedAspects: Map<string, number> | null = null;

function aspects(): Map<string, number> {
  if (storedAspects) {
    return storedAspects;
  }
  if (typeof window === "undefined") {
    return new Map();
  }
  storedAspects = new Map();
  // Without storage (private window, blocked site data) heights are learnt again.
  try {
    const raw = readStored(ASPECT_STORE_KEY);
    const parsed: unknown = raw ? JSON.parse(raw) : null;
    if (parsed && typeof parsed === "object") {
      for (const [id, value] of Object.entries(parsed)) {
        if (typeof value === "number" && value > 0) {
          storedAspects.set(id, value);
        }
      }
    }
  } catch {
    // A corrupt entry: start over.
  }
  return storedAspects;
}

function rememberAspect(id: string, aspect: number): void {
  const map = aspects();
  if (map.get(id) === aspect) {
    return;
  }
  map.delete(id);
  map.set(id, aspect);
  while (map.size > ASPECT_STORE_CAP) {
    const oldest = map.keys().next().value;
    if (oldest === undefined) {
      break;
    }
    map.delete(oldest);
  }
  writeStored(ASPECT_STORE_KEY, JSON.stringify(Object.fromEntries(map)));
}

/** The picture's width over height, once any view of it has loaded; null before. */
export function knownAspect(attachmentId: string): number | null {
  return known.get(attachmentId)?.aspect ?? aspects().get(attachmentId) ?? null;
}

/** Records a picture's shape seen elsewhere (the editor's tile), for every later view of it. */
export function learnAspect(attachmentId: string, aspect: number): void {
  const entry = known.get(attachmentId);
  if (entry) {
    entry.aspect = aspect;
  }
  rememberAspect(attachmentId, aspect);
}

function sourceFor(attachment: Attachment, url: string): Known {
  const entry = known.get(attachment.id);
  if (entry) {
    return entry;
  }
  const fresh = { url, aspect: aspects().get(attachment.id) ?? null };
  known.set(attachment.id, fresh);
  return fresh;
}

export const NoteImage = memo(function NoteImage({
  attachment,
  url,
  maxHeight,
  fill = false,
  alignment = "top",
  onAspect,
  className,
}: {
  attachment: Attachment;
  /** The current signed URL. */
  url: string;
  /** For a box sized by the picture's own shape. */
  maxHeight?: number;
  /** Fills a box its parent sizes (a mosaic tile) instead of sizing one. */
  fill?: boolean;
  /** Where a cropped picture keeps its subject: a lone tall one its top. */
  alignment?: "top" | "center";
  /** The picture's shape, once it loads. */
  onAspect?(aspect: number): void;
  className?: string;
}) {
  const entry = sourceFor(attachment, url);
  const [src, setSrc] = useState(entry.url);
  const [aspect, setAspect] = useState(entry.aspect);
  const [loaded, setLoaded] = useState(false);
  const [failed, setFailed] = useState(false);

  if (failed) {
    return (
      <div className={cn("flex items-center justify-center bg-surface-container-highest text-on-surface-variant", fill ? "size-full" : "h-20", className)}>
        <ImageOff aria-hidden className="size-5" />
      </div>
    );
  }

  const box = fill ? undefined : aspect ? { aspectRatio: aspect, maxHeight } : { height: Math.min(ESTIMATED_HEIGHT, maxHeight ?? ESTIMATED_HEIGHT) };
  return (
    <div className={cn("overflow-hidden bg-on-surface/6", fill ? "size-full" : "w-full", className)} style={box}>
      <img
        src={src}
        alt={attachment.filename}
        loading="lazy"
        decoding="async"
        draggable={false}
        className={cn(
          "picture-edge size-full object-cover transition-opacity duration-240 ease-standard",
          alignment === "top" ? "object-top" : "object-center",
          loaded ? "opacity-100" : "opacity-0",
        )}
        onLoad={(event) => {
          const image = event.currentTarget;
          if (image.naturalWidth > 0 && image.naturalHeight > 0) {
            const ratio = image.naturalWidth / image.naturalHeight;
            entry.aspect = ratio;
            rememberAspect(attachment.id, ratio);
            setAspect(ratio);
            onAspect?.(ratio);
          }
          setLoaded(true);
        }}
        onError={() => {
          // The remembered URL has expired: switch to the current one once.
          if (src !== url) {
            entry.url = url;
            setSrc(url);
            return;
          }
          setFailed(true);
        }}
      />
    </div>
  );
});
