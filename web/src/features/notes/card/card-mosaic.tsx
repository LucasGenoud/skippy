"use client";

import { memo, useEffect, useState, type CSSProperties } from "react";
import { cn } from "cn";

import { RollingText } from "@/components/common/roll-switcher";
import type { Attachment } from "@/lib/models/note";
import { useT } from "@/lib/i18n";
import { DURATION } from "@/lib/theme/motion";

import { CARD_MOSAIC_TILES, cardMosaicFrame, type MosaicTileBox } from "./mosaic-layout";
import { knownAspect, NoteImage } from "./note-image";

// A note's pictures on its card (`_ImageGrid` in `note_card/content.dart`):
// up to four in a grid, the last counting any left out. Tiles that stay glide
// to their new boxes, new ones fade in where they land, removed ones fade out
// where they were, and the height follows. What is there at first shows at once.
//
// Motion waits until the mosaic has been laid out once. Firefox resolves the
// `cqw` heights against the viewport until the container has a size, then
// corrects them; a transition live by then animated a wide picture from 280px
// down to its real height every time a card mounted.

interface Leaving {
  readonly image: Attachment;
  readonly box: MosaicTileBox;
}

const TILE_MOTION = "transition-[left,top,width,height,opacity] duration-240 ease-emphasized motion-reduce:transition-none";

/** False until the frame after the first layout, when moving the tiles starts to show. */
function useLaidOut(): boolean {
  const [laidOut, setLaidOut] = useState(false);
  useEffect(() => {
    // One frame lays the container out, the next may move what is in it.
    let frame = requestAnimationFrame(() => {
      frame = requestAnimationFrame(() => setLaidOut(true));
    });
    return () => cancelAnimationFrame(frame);
  }, []);
  return laidOut;
}

export const CardMosaic = memo(function CardMosaic({
  images,
  urlFor,
  className,
  style,
}: {
  images: readonly Attachment[];
  urlFor: (image: Attachment) => string;
  className?: string;
  style?: CSSProperties;
}) {
  const t = useT();
  const shown = images.slice(0, CARD_MOSAIC_TILES);
  const hidden = images.length - shown.length;
  const single = shown.length === 1;
  const lead = shown[0];
  const [leadAspect, setLeadAspect] = useState<number | null>(() => (lead ? knownAspect(lead.id) : null));
  const frame = cardMosaicFrame(shown.length, single ? leadAspect : null);
  const tileMotion = useLaidOut() && TILE_MOTION;

  // Tiles present at the first build show at once; later ones fade in.
  const [firstIds] = useState<ReadonlySet<string>>(() => new Set(shown.map((image) => image.id)));

  // A removed tile fades where it last stood.
  const [previous, setPrevious] = useState<{ ids: string; tiles: readonly { image: Attachment; box: MosaicTileBox }[] }>(() => ({
    ids: shown.map((i) => i.id).join(),
    tiles: shown.map((image, i) => ({ image, box: frame.tiles[i]! })),
  }));
  const [leaving, setLeaving] = useState<readonly Leaving[]>([]);
  const ids = shown.map((i) => i.id).join();
  if (ids !== previous.ids) {
    const kept = new Set(shown.map((i) => i.id));
    const gone = previous.tiles.filter((tile) => !kept.has(tile.image.id));
    setPrevious({ ids, tiles: shown.map((image, i) => ({ image, box: frame.tiles[i]! })) });
    if (gone.length > 0) {
      setLeaving((current) => [...current.filter((l) => !kept.has(l.image.id)), ...gone]);
    }
  }
  useEffect(() => {
    if (leaving.length === 0) {
      return;
    }
    const timer = setTimeout(() => setLeaving([]), DURATION.fast);
    return () => clearTimeout(timer);
  }, [leaving]);

  return (
    // A pixel wider each side: the card clips the outer pictures' side edges, which would double its own border.
    <div role="img" aria-label={t.imagesCount(images.length)} className={cn("@container -mx-px w-[calc(100%+2px)] overflow-hidden", className)} style={style}>
      <div className={cn("relative w-full", tileMotion)} style={{ height: frame.height }}>
        {leaving.map(({ image, box }) => (
          <div
            key={`gone-${image.id}`}
            aria-hidden
            className="pointer-events-none absolute opacity-0 transition-opacity duration-150 ease-standard"
            style={box}
          >
            <NoteImage attachment={image} url={urlFor(image)} fill alignment="center" />
          </div>
        ))}
        {shown.map((image, i) => {
          const box = frame.tiles[i]!;
          const last = i === shown.length - 1;
          const count = last ? hidden : 0;
          return (
            <div key={image.id} className={cn("absolute overflow-hidden", tileMotion, !firstIds.has(image.id) && "starting:opacity-0")} style={box}>
              <NoteImage
                attachment={image}
                url={urlFor(image)}
                fill
                // A lone tall picture keeps its top, where the subject of a screenshot usually is.
                alignment={single ? "top" : "center"}
                onAspect={i === 0 ? setLeadAspect : undefined}
              />
              {/* The count fades in and out with the pictures behind it. */}
              <div
                aria-hidden={count === 0}
                className={cn(
                  "pointer-events-none absolute inset-0 flex items-center justify-center bg-black/45 transition-opacity duration-150 ease-standard",
                  count > 0 ? "opacity-100" : "opacity-0",
                )}
              >
                {last ? <RollingText value={count} label={count > 0 ? `+${count}` : ""} className="text-base font-semibold text-white tabular-nums" /> : null}
                {count > 0 ? <span className="sr-only">{t.moreCount(count)}</span> : null}
              </div>
            </div>
          );
        })}
      </div>
    </div>
  );
});
