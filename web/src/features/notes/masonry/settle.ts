import type { DropAnimationFunction } from "@dnd-kit/core";
import { animate, cubicBezier } from "motion/react";
import { DURATION, EASE, cssEase } from "@/lib/theme/motion";

// A card let go flies home and settles from the lifted copy's look (a little
// larger, translucent, shadowed) into the card, so the copy hands over to the
// card in the same place and at the same size (`_DropSettle` in
// masonry_tiles.dart). dnd-kit's own drop animation aims at where the card was
// at the instant of the drop and keeps the lift, so a card still gliding to
// its slot, or the lift itself, jumped as the copy vanished.
//
//   release   copy at the pointer, scaled and faded; card hidden in its slot
//   flight    copy eases toward the card's live box, unscaling as it goes
//   landing   copy and card coincide; the card shows and the copy goes

const settleEase = cubicBezier(...EASE.emphasized);
const SETTLE_S = DURATION.base / 1000;

export const settleDrop: DropAnimationFunction = ({ active, dragOverlay }) => {
  const overlay = dragOverlay.node;
  const face = overlay.firstElementChild instanceof HTMLElement ? overlay.firstElementChild : null;
  const card = active.node;
  const from = overlay.getBoundingClientRect();
  const start = new DOMMatrix(getComputedStyle(overlay).transform);
  const hidden = card.style.opacity;
  card.style.opacity = "0";

  if (face) {
    face.style.transition = `box-shadow ${DURATION.base}ms ${cssEase(EASE.emphasized)}`;
    face.style.boxShadow = "none";
    void animate(face, { scale: 1, opacity: 1 }, { duration: SETTLE_S, ease: [...EASE.emphasized] });
  }

  return new Promise((resolve) => {
    const began = performance.now();
    const step = (now: number): void => {
      const progress = Math.min(1, (now - began) / DURATION.base);
      // Re-read each frame: the card may still be gliding into its slot.
      if (card.isConnected) {
        const to = card.getBoundingClientRect();
        const eased = settleEase(progress);
        const x = start.e + (to.left - from.left) * eased;
        const y = start.f + (to.top - from.top) * eased;
        overlay.style.transform = `translate3d(${x}px, ${y}px, 0)`;
      }
      if (progress < 1) {
        requestAnimationFrame(step);
        return;
      }
      card.style.opacity = hidden;
      resolve();
    };
    requestAnimationFrame(step);
  });
};
