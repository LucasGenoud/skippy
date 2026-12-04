"use client";

import { useState, type ReactNode } from "react";
import { cn } from "cn";

/** The default diameter: Flutter's 20px radius. */
const DEFAULT_SIZE = 40;

/** The initial takes this share of the circle. */
const INITIAL_SCALE = 0.4;

const TONES = {
  /** Yourself, and a workspace's owner: the accent fill. */
  accent: "bg-primary-container text-on-primary-container",
  /** Other people (members, collaborators): the accent wash. */
  wash: "bg-secondary-container text-on-secondary-container",
} as const;

/**
 * A person's round picture (`UserAvatar`), or their initial on the circle when
 * they have none or it has not arrived. The picture fades in over the initial
 * over BASE rather than replacing it in one frame; one already in the browser
 * cache shows at once, so scrolling back to it never flickers.
 *
 * `src` is the caller's versioned URL for the picture (null when the user has
 * none): the component fetches nothing itself, and a new version is a new
 * `src`, so an old picture is never shown for a new one.
 */
export function UserAvatar({
  name,
  src,
  size = DEFAULT_SIZE,
  tone = "accent",
  fallback,
  className,
}: {
  /** The person's name: the initial and the picture's alt text. */
  name: string;
  src?: string | null;
  /** Diameter in px. */
  size?: number;
  tone?: keyof typeof TONES;
  /** Replaces the initial, e.g. an icon for someone without a name. */
  fallback?: ReactNode;
  className?: string;
}) {
  const initial = name.trim().charAt(0).toUpperCase() || "?";
  return (
    <span
      className={cn("relative inline-flex shrink-0 items-center justify-center overflow-hidden rounded-full font-medium select-none", TONES[tone], className)}
      style={{ width: size, height: size, fontSize: Math.round(size * INITIAL_SCALE) }}
    >
      <span aria-hidden={src ? true : undefined}>{fallback ?? initial}</span>
      {src ? <AvatarPicture key={src} src={src} alt={name} /> : null}
    </span>
  );
}

type Arrival = "waiting" | "instant" | "faded" | "failed";

/** The picture over the initial; keyed by `src`, so each version starts afresh. */
function AvatarPicture({ src, alt }: { src: string; alt: string }) {
  const [arrival, setArrival] = useState<Arrival>("waiting");
  if (arrival === "failed") {
    return null;
  }

  return (
    // eslint-disable-next-line @next/next/no-img-element -- a signed, versioned URL the optimizer cannot cache.
    <img
      src={src}
      alt={alt}
      decoding="async"
      draggable={false}
      ref={(img) => {
        // Already decoded (the browser cache): show it without a fade.
        if (img?.complete && img.naturalWidth > 0 && arrival === "waiting") {
          setArrival("instant");
        }
      }}
      onLoad={() => setArrival((current) => (current === "waiting" ? "faded" : current))}
      onError={() => setArrival("failed")}
      className={cn(
        "absolute inset-0 size-full object-cover",
        arrival === "waiting" ? "opacity-0" : "opacity-100",
        arrival === "faded" && "transition-opacity duration-240 ease-standard",
      )}
    />
  );
}
