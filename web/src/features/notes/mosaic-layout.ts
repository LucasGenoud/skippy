// Where a card's pictures sit (`mosaicLayout` with `MosaicStyle.card` in
// `widgets/image_mosaic.dart`), written as CSS lengths against the mosaic's
// own width (`cqw`), so the first frame is laid out by the browser with no
// width read from script:
//
//   1          2           3            4+
//   +------+   +---+---+   +-------+    +---+---+
//   |      |   |   |   |   |       |    |   |   |
//   |      |   |   |   |   +---+---+    +---+---+
//   +------+   +---+---+   |   |   |    |   |+N |
//                          +---+---+    +---+---+

/** The most pictures a card shows; the last tile counts the rest (`kCardMosaicTiles`). */
export const CARD_MOSAIC_TILES = 4;

/** Hairline gaps, so the pictures read as one block on the note. */
const GAP = 2;
const MAX_HEIGHT = 280;
/** A lone picture whose shape is not known yet. */
const SINGLE_ESTIMATE = 160;
/** A banner-shaped picture still gets a tile worth tapping. */
const MIN_SINGLE_HEIGHT = 48;

/** One tile's box, as CSS lengths. */
export interface MosaicTileBox {
  readonly left: string;
  readonly top: string;
  readonly width: string;
  readonly height: string;
}

export interface MosaicFrame {
  readonly tiles: readonly MosaicTileBox[];
  readonly height: string;
}

const px = (n: number): string => `${Math.round(n * 100) / 100}px`;
/** Half the width less half a gap: one of two side-by-side tiles. */
const HALF = `calc(50cqw - ${px(GAP / 2)})`;
/** Where the right-hand column starts. */
const RIGHT = `calc(50cqw + ${px(GAP / 2)})`;

// Three pictures: a wide one (half as tall as the card is wide) over two at
// 4:3. Past the height cap both scale down together; at that width the gap is
// negligible, so the shares are fixed: top / (top + bottom) = 0.5 / 0.875.
const THREE_TOP_SHARE = 0.5 / 0.875;
const THREE_TOP_CAP = (MAX_HEIGHT - GAP) * THREE_TOP_SHARE;
const THREE_BOTTOM_CAP = MAX_HEIGHT - GAP - THREE_TOP_CAP;

/**
 * The card mosaic for [count] pictures (at most [CARD_MOSAIC_TILES] drawn).
 * [leadAspect] (width / height) shapes a lone picture, up to the height cap.
 */
export function cardMosaicFrame(count: number, leadAspect: number | null): MosaicFrame {
  const shown = Math.min(count, CARD_MOSAIC_TILES);
  if (shown <= 0) {
    return { tiles: [], height: "0px" };
  }

  if (shown === 1) {
    const height =
      leadAspect && leadAspect > 0
        ? `clamp(${px(MIN_SINGLE_HEIGHT)}, calc(100cqw / ${Math.round(leadAspect * 10000) / 10000}), ${px(MAX_HEIGHT)})`
        : px(SINGLE_ESTIMATE);
    return { tiles: [{ left: "0px", top: "0px", width: "100cqw", height }], height };
  }

  if (shown === 2) {
    // Two portrait tiles, 4:5.
    const height = `min(calc((50cqw - ${px(GAP / 2)}) * 1.25), ${px(MAX_HEIGHT)})`;
    return {
      tiles: [
        { left: "0px", top: "0px", width: HALF, height },
        { left: RIGHT, top: "0px", width: HALF, height },
      ],
      height,
    };
  }

  if (shown === 3) {
    const top = `min(50cqw, ${px(THREE_TOP_CAP)})`;
    const bottom = `min(calc((50cqw - ${px(GAP / 2)}) * 0.75), ${px(THREE_BOTTOM_CAP)})`;
    const lower = `calc(${top} + ${px(GAP)})`;
    return {
      tiles: [
        { left: "0px", top: "0px", width: "100cqw", height: top },
        { left: "0px", top: lower, width: HALF, height: bottom },
        { left: RIGHT, top: lower, width: HALF, height: bottom },
      ],
      height: `calc(${top} + ${px(GAP)} + ${bottom})`,
    };
  }

  const side = `min(calc(50cqw - ${px(GAP / 2)}), ${px((MAX_HEIGHT - GAP) / 2)})`;
  const lower = `calc(${side} + ${px(GAP)})`;
  return {
    tiles: [
      { left: "0px", top: "0px", width: HALF, height: side },
      { left: RIGHT, top: "0px", width: HALF, height: side },
      { left: "0px", top: lower, width: HALF, height: side },
      { left: RIGHT, top: lower, width: HALF, height: side },
    ],
    height: `calc(${side} + ${px(GAP)} + ${side})`,
  };
}
