"use client";

import { memo, useEffect, useMemo, useRef, useState, type PointerEvent as ReactPointerEvent } from "react";
import { Pause, Play } from "@/lib/theme/material-icons";
import { AnimatePresence, motion } from "motion/react";
import { cn } from "cn";

import { useT } from "@/lib/i18n";
import { useNote, useNotesController } from "@/lib/store";
import { TRANSITION } from "@/lib/theme/motion";
import { useElementWidth } from "@/hooks/use-element-size";
import { loadPeaks, resamplePeaks, type ClipShape } from "@/lib/util/audio-peaks";

// Match Flutter web's one-time seek past the end of an unindexed recording.
const PAST_RECORDING_END = 1e101;

// The speed chip steps through these and wraps.
const PLAYBACK_RATES = [1, 1.5, 2] as const;

/** The clip's decoded shape, "unavailable" when the browser cannot decode it. */
type Shape = ClipShape | "unavailable" | null;

export interface AudioPlayerProps {
  noteId: string;
  attachmentId: string;
  /**
   * "card": compact, and the clip is only fetched once play is pressed, so a
   * grid of audio notes downloads nothing until asked.
   * "editor": preloads so the length shows at once.
   */
  variant: "card" | "editor";
}

/** "m:ss". */
export function formatClock(seconds: number): string {
  const total = Number.isFinite(seconds) && seconds > 0 ? Math.round(seconds) : 0;
  return `${Math.floor(total / 60)}:${String(total % 60).padStart(2, "0")}`;
}

/** Firefox reports Infinity for MediaRecorder WebM clips; `seekable` carries the real end. */
function durationOf(audio: HTMLAudioElement): number {
  let duration = audio.duration;
  if (!Number.isFinite(duration) || duration <= 0) {
    const ranges = audio.seekable;
    if (ranges.length > 0) {
      duration = ranges.end(ranges.length - 1);
    }
  }
  return Number.isFinite(duration) && duration > 0 ? duration : 0;
}

/**
 * The inline player: play/pause, a seekable waveform and elapsed / total time
 * (`audio_player_view.dart`, `audio_player_web.dart`). Backed by a detached
 * HTMLAudioElement.
 */
export const AudioPlayer = memo(function AudioPlayer({ noteId, attachmentId, variant }: AudioPlayerProps) {
  const t = useT();
  const notes = useNotesController();
  const note = useNote(noteId);
  const attachment = note?.attachments.find((a) => a.id === attachmentId) ?? null;
  const audioRef = useRef<HTMLAudioElement | null>(null);
  const [playing, setPlaying] = useState(false);
  const [position, setPosition] = useState(0);
  const [duration, setDuration] = useState(0);
  const [failure, setFailure] = useState<{ attachmentId: string; message: string } | null>(null);
  const [rate, setRate] = useState<(typeof PLAYBACK_RATES)[number]>(PLAYBACK_RATES[0]);
  // The card fetches nothing until played; the editor at once.
  const [armed, setArmed] = useState(variant === "editor");
  const [shape, setShape] = useState<{ attachmentId: string; shape: Shape }>({ attachmentId, shape: null });
  const url = attachment ? notes.fileUrl(attachment) : null;
  const hasUrl = url !== null;

  const reportFailure = (audio: HTMLAudioElement, error: unknown): void => {
    if (audioRef.current !== audio || (error instanceof Error && error.name === "AbortError")) {
      return;
    }
    setPlaying(false);
    setFailure({ attachmentId, message: error instanceof Error ? error.message : "" });
  };

  const ensureAudio = (): HTMLAudioElement | null => {
    if (audioRef.current || !url) {
      return audioRef.current;
    }
    const audio = new Audio();
    audio.preload = "auto";
    audio.playbackRate = rate;
    let triedDuration = false;
    let resumeAt: number | null = null;
    const restorePosition = (): void => {
      if (resumeAt !== null) {
        const position = resumeAt;
        resumeAt = null;
        audio.currentTime = position;
        setPosition(position);
      }
    };
    // Listeners before src: a cached clip can load its metadata quickly enough to miss them.
    const update = (): void => {
      if (audioRef.current !== audio) {
        return;
      }
      const duration = durationOf(audio);
      if (duration > 0) {
        restorePosition();
        setDuration(duration);
      } else if (!triedDuration && audio.duration === Infinity && audio.readyState >= audio.HAVE_METADATA) {
        triedDuration = true;
        resumeAt = audio.currentTime;
        audio.currentTime = PAST_RECORDING_END;
      }
    };
    for (const event of ["loadedmetadata", "durationchange", "progress", "canplay", "canplaythrough"]) {
      audio.addEventListener(event, update);
    }
    audio.addEventListener("seeked", () => {
      if (audioRef.current === audio && resumeAt !== null) {
        update();
        restorePosition();
      }
    });
    audio.addEventListener("emptied", () => {
      triedDuration = false;
      resumeAt = null;
    });
    audio.addEventListener("timeupdate", () => {
      if (audioRef.current === audio && resumeAt === null) {
        setPosition(audio.currentTime);
      }
    });
    audio.addEventListener("pause", () => setPlaying(false));
    audio.addEventListener("play", () => setPlaying(true));
    audio.addEventListener("error", () => reportFailure(audio, new Error(audio.error?.message)));
    audio.addEventListener("ended", () => {
      setPlaying(false);
      setPosition(0);
    });
    audioRef.current = audio;
    audio.src = url;
    audio.load();
    setArmed(true);
    return audio;
  };

  useEffect(() => {
    if (variant === "editor" && hasUrl) {
      ensureAudio();
    }
    return () => {
      const audio = audioRef.current;
      audioRef.current = null;
      if (audio) {
        audio.pause();
        audio.removeAttribute("src");
        audio.load();
      }
    };
    // The element is built once per clip, after the note's URL is known; a
    // rotated signed URL needs no reload.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [attachmentId, variant, hasUrl]);

  // Decode the clip's loudness once it is wanted. A clip the browser cannot
  // decode keeps the drawn shape.
  useEffect(() => {
    if (!armed || !url) {
      return;
    }
    let live = true;
    loadPeaks(attachmentId, url).then(
      (clip) => live && setShape({ attachmentId, shape: clip }),
      () => live && setShape({ attachmentId, shape: "unavailable" }),
    );
    return () => {
      live = false;
    };
    // A rotated signed URL is the same clip.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [attachmentId, armed, hasUrl]);

  // While playing, follow the clock every frame so the playhead sweeps rather
  // than stepping at each timeupdate.
  useEffect(() => {
    if (!playing) {
      return;
    }
    let frame = requestAnimationFrame(function tick() {
      const audio = audioRef.current;
      if (audio && !audio.seeking) {
        setPosition(audio.currentTime);
      }
      frame = requestAnimationFrame(tick);
    });
    return () => cancelAnimationFrame(frame);
  }, [playing]);

  const toggle = (): void => {
    const audio = ensureAudio();
    if (!audio) {
      return;
    }
    if (audio.paused) {
      setFailure(null);
      if (audio.error && url) {
        audio.src = url;
      }
      void audio.play().catch((error: unknown) => reportFailure(audio, error));
      setPlaying(true);
    } else {
      audio.pause();
    }
  };

  const seek = (seconds: number): void => {
    const audio = ensureAudio();
    if (!audio) {
      return;
    }
    audio.currentTime = seconds;
    setPosition(seconds);
  };

  const cycleRate = (): void => {
    const index = PLAYBACK_RATES.findIndex((option) => option === rate);
    const next = PLAYBACK_RATES[(index + 1) % PLAYBACK_RATES.length] ?? PLAYBACK_RATES[0];
    setRate(next);
    if (audioRef.current) {
      audioRef.current.playbackRate = next;
    }
  };

  const compact = variant === "card";
  const clip = shape.attachmentId === attachmentId ? shape.shape : null;
  // A MediaRecorder WebM may report no length until the seek trick lands; the decoded clip knows it.
  const length = duration > 0 ? duration : clip && clip !== "unavailable" ? clip.duration : 0;
  const started = playing || position > 0;
  return (
    <div
      className={cn("flex flex-wrap items-center rounded-2xl bg-on-surface/6", compact ? "gap-2 py-1 pr-2 pl-1" : "gap-3 py-1.5 pr-2 pl-1.5")}
      onClick={(event) => event.stopPropagation()}
      // Playing and seeking never start a card drag or open the note.
      onPointerDown={(event) => event.stopPropagation()}
      onMouseDown={(event) => event.stopPropagation()}
      onTouchStart={(event) => event.stopPropagation()}
    >
      <button
        type="button"
        aria-label={playing ? t.audioPause : t.audioPlay}
        disabled={!url}
        onClick={toggle}
        className={cn(
          "inline-flex shrink-0 items-center justify-center rounded-full bg-primary-container text-on-primary-container transition-[filter,scale] duration-150 ease-standard outline-none hover:brightness-95 active:scale-92 focus-visible:ring-[3px] focus-visible:ring-ring/50 disabled:opacity-50",
          compact ? "size-8" : "size-10",
        )}
      >
        <AnimatePresence initial={false} mode="popLayout">
          <motion.span
            key={playing ? "pause" : "play"}
            className="inline-flex"
            initial={{ scale: 0.6, opacity: 0 }}
            animate={{ scale: 1, opacity: 1 }}
            exit={{ scale: 0.6, opacity: 0 }}
            transition={TRANSITION.fast}
          >
            {playing ? (
              <Pause aria-hidden className={cn("fill-current", compact ? "size-4" : "size-5")} />
            ) : (
              // The triangle's weight sits left of its box; nudge it to look centred.
              <Play aria-hidden className={cn("translate-x-px fill-current", compact ? "size-4" : "size-5")} />
            )}
          </motion.span>
        </AnimatePresence>
      </button>
      <AudioWaveform clip={clip} position={position} duration={length} onSeek={length > 0 ? seek : undefined} height={compact ? 26 : 32} />
      <span
        className={cn("shrink-0 text-xs tabular-nums transition-colors duration-150 ease-standard", started ? "text-on-surface" : "text-on-surface-variant")}
      >
        {formatClock(started ? position : length)}
      </span>
      <button
        type="button"
        aria-label={t.playbackSpeed}
        onClick={cycleRate}
        className={cn(
          "inline-flex h-6 min-w-9 shrink-0 items-center justify-center rounded-full px-1.5 text-2xs font-medium tabular-nums transition-colors duration-150 ease-standard outline-none hover:bg-on-surface/8 focus-visible:ring-[3px] focus-visible:ring-ring/50",
          rate === 1 ? "text-on-surface-variant" : "bg-on-surface/8 text-on-surface",
        )}
      >
        {rate}×
      </button>
      {failure?.attachmentId === attachmentId && (
        <span role="alert" className="w-full px-1 pb-0.5 text-xs text-error">
          {failure.message ? t.audioFailed(failure.message) : t.somethingWentWrong}
        </span>
      )}
    </div>
  );
});

const BAR_WIDTH = 2;
const BAR_GAP = 2;
// The quietest bar still shows as a dot.
const MIN_SCALE = 0.12;
// When the clip's shape arrives, the bars rise left to right over this long.
const RISE_SPREAD_MS = 200;

/** A smooth stand-in for a clip that is loading or that this browser cannot decode. */
function drawnShape(count: number): number[] {
  return Array.from({ length: count }, (_, i) => {
    const x = i / Math.max(1, count - 1);
    return Math.min(1, Math.max(0, (Math.sin(x * 19) + Math.sin(x * 43 + 1.7) * 0.45 + Math.sin(x * 7 + 0.8) * 0.3 + 1.75) / 3.5));
  });
}

/**
 * The clip's real loudness as thin bars; the played part fills with the
 * accent, and hovering previews where a click would land. The fills are
 * clipped, so they sweep rather than flipping bar by bar.
 */
function AudioWaveform({
  clip,
  position,
  duration,
  onSeek,
  height,
}: {
  clip: Shape;
  position: number;
  duration: number;
  onSeek?: (seconds: number) => void;
  height: number;
}) {
  const t = useT();
  const ref = useRef<HTMLDivElement | null>(null);
  const width = useElementWidth(ref);
  const [hover, setHover] = useState<number | null>(null);

  const progress = duration > 0 ? Math.min(1, Math.max(0, position / duration)) : 0;
  const count = Math.max(1, Math.floor((width + BAR_GAP) / (BAR_WIDTH + BAR_GAP)));
  const loading = clip === null;
  const scales = useMemo(() => {
    if (loading) {
      return Array.from({ length: count }, () => MIN_SCALE);
    }
    const peaks = clip === "unavailable" ? drawnShape(count) : resamplePeaks(clip.peaks, count);
    return peaks.map((peak) => MIN_SCALE + (1 - MIN_SCALE) * peak);
  }, [clip, count, loading]);

  // Built once per shape, so a playhead moving every frame only changes the clips.
  const row = useMemo(
    () => (
      <div className="absolute inset-0 flex items-center justify-between">
        {scales.map((scale, i) => (
          <span
            key={i}
            className="h-full shrink-0 rounded-full bg-current transition-transform duration-250 ease-emphasized"
            style={{ width: BAR_WIDTH, transform: `scaleY(${scale})`, transitionDelay: `${Math.round((i / count) * RISE_SPREAD_MS)}ms` }}
          />
        ))}
      </div>
    ),
    [scales, count],
  );

  const fractionAt = (clientX: number, element: HTMLElement): number | null => {
    const rect = element.getBoundingClientRect();
    return rect.width > 0 ? Math.min(1, Math.max(0, (clientX - rect.left) / rect.width)) : null;
  };

  const seekAt = (event: ReactPointerEvent<HTMLDivElement>): void => {
    const fraction = fractionAt(event.clientX, event.currentTarget);
    if (onSeek && fraction !== null) {
      onSeek(duration * fraction);
    }
  };

  const ahead = hover !== null && hover > progress;

  return (
    <div
      ref={ref}
      role="slider"
      aria-label={t.audioPosition}
      aria-disabled={!onSeek}
      aria-valuemin={0}
      aria-valuemax={Math.round(duration)}
      aria-valuenow={Math.round(position)}
      aria-valuetext={duration > 0 ? t.secondsOf(Math.round(position), Math.round(duration)) : t.audioLoading}
      tabIndex={onSeek ? 0 : -1}
      className={cn(
        "relative min-w-11 flex-1 touch-pan-y rounded-sm outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50",
        onSeek && "cursor-pointer",
      )}
      style={{ height }}
      onPointerDown={(event) => {
        if (!onSeek || event.button !== 0) {
          return;
        }
        event.currentTarget.setPointerCapture(event.pointerId);
        if (event.pointerType !== "touch") {
          seekAt(event);
        }
      }}
      onPointerMove={(event) => {
        if (event.pointerType === "touch") {
          return;
        }
        if (event.currentTarget.hasPointerCapture(event.pointerId)) {
          seekAt(event);
        }
        if (onSeek) {
          setHover(fractionAt(event.clientX, event.currentTarget));
        }
      }}
      onPointerLeave={() => setHover(null)}
      onPointerUp={(event) => {
        // A vertical scroll cancels the touch before it can seek.
        if (event.pointerType === "touch" && event.currentTarget.hasPointerCapture(event.pointerId)) {
          seekAt(event);
        }
      }}
      onKeyDown={(event) => {
        if (!onSeek) {
          return;
        }
        let target: number;
        switch (event.key) {
          case "ArrowRight":
          case "ArrowUp":
            target = position + 5;
            break;
          case "ArrowLeft":
          case "ArrowDown":
            target = position - 5;
            break;
          case "Home":
            target = 0;
            break;
          case "End":
            target = duration;
            break;
          default:
            return;
        }
        event.preventDefault();
        event.stopPropagation();
        onSeek(Math.min(duration, Math.max(0, target)));
      }}
    >
      <div className={cn("absolute inset-0 text-on-surface/18", loading && "animate-skeleton")}>{row}</div>
      <div
        aria-hidden
        className={cn("absolute inset-0 text-primary/40 transition-opacity duration-150 ease-standard", ahead ? "opacity-100" : "opacity-0")}
        style={{ clipPath: `inset(0 ${100 - (hover ?? progress) * 100}% 0 ${progress * 100}%)` }}
      >
        {row}
      </div>
      <div aria-hidden className="absolute inset-0 text-primary" style={{ clipPath: `inset(0 ${100 - progress * 100}% 0 0)` }}>
        {row}
      </div>
    </div>
  );
}
