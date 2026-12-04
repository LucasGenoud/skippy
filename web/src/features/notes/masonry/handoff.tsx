"use client";

import { Component, createContext, createRef, type ReactNode } from "react";
import { animate } from "motion/react";
import { DURATION, EASE } from "@/lib/theme/motion";

// Lets a card that leaves one grid and joins another fly between them
// instead of fading out of one and into the other: a note pinned rises from
// Others into Pinned (`MasonryHandoff` in masonry.dart).
//
//   before commit   departures recorded with their rects on screen
//   commit(s)       the arriving tile claims its rect as it mounts, starts
//                   there and springs to its slot; its grid may mount it a
//                   commit later, still before paint
//   next frame      an unclaimed departure (deleted, or landing off screen)
//                   fades out where it stood

interface Props {
  readonly transfers: ReadonlySet<string>;
  readonly reduced: boolean;
  readonly children: ReactNode;
}

interface Departure {
  box: DOMRect;
  face: HTMLElement;
}

/** What a grid's tiles ask for as they mount: where their card was a moment ago. */
export interface CardHandoff {
  claim(id: string): DOMRect | null;
}

export const CardHandoffContext = createContext<CardHandoff | null>(null);

/** Takes the outgoing geometry before React moves or deletes the cards. */
export class MasonryHandoff extends Component<Props, object, readonly string[]> {
  private readonly root = createRef<HTMLDivElement>();
  private readonly exits = new Set<HTMLElement>();
  private readonly pending = new Map<string, Departure>();
  private frame = 0;
  private readonly registry: CardHandoff = {
    claim: (id) => {
      const departure = this.pending.get(id);
      this.pending.delete(id);
      return departure?.box ?? null;
    },
  };

  private card(id: string): HTMLElement | null {
    return this.root.current?.querySelector<HTMLElement>(`[data-note-card="${CSS.escape(id)}"]`) ?? null;
  }

  // Recorded here rather than in componentDidUpdate: a tile mounted in this
  // commit claims in its layout effect, which runs before the parent's.
  getSnapshotBeforeUpdate(previous: Props): readonly string[] {
    if (this.props.reduced || previous.transfers === this.props.transfers) {
      return [];
    }
    const ids: string[] = [];
    for (const id of this.props.transfers) {
      const card = this.card(id);
      const box = card?.getBoundingClientRect();
      if (!card || !box || box.width <= 0 || box.height <= 0 || box.bottom <= 0 || box.top >= window.innerHeight) {
        continue;
      }
      const face = card.cloneNode(true) as HTMLElement;
      face.removeAttribute("data-note-card");
      for (const element of face.querySelectorAll("[id]")) {
        element.removeAttribute("id");
      }
      this.pending.set(id, { box, face });
      ids.push(id);
    }
    return ids;
  }

  componentDidUpdate(_previous: Props, _state: object, departed: readonly string[]): void {
    if (departed.length === 0) {
      return;
    }
    // A grid mounts arrivals in a commit of its own before paint; this runs after it.
    cancelAnimationFrame(this.frame);
    this.frame = requestAnimationFrame(() => this.fadeUnclaimed());
  }

  componentWillUnmount(): void {
    cancelAnimationFrame(this.frame);
    this.pending.clear();
    for (const face of this.exits) {
      face.remove();
    }
  }

  private fadeUnclaimed(): void {
    for (const { box, face } of this.pending.values()) {
      face.inert = true;
      face.setAttribute("aria-hidden", "true");
      Object.assign(face.style, {
        position: "fixed",
        pointerEvents: "none",
        zIndex: "8",
        left: `${box.left}px`,
        top: `${box.top}px`,
        width: `${box.width}px`,
        height: `${box.height}px`,
      });
      this.exits.add(face);
      document.body.append(face);
      void animate(face, { opacity: [1, 0], scale: [1, 0.95] }, { duration: DURATION.fast / 1000, ease: [...EASE.standard] }).then(() => {
        this.exits.delete(face);
        face.remove();
      });
    }
    this.pending.clear();
  }

  render(): ReactNode {
    return (
      <CardHandoffContext.Provider value={this.registry}>
        <div ref={this.root}>{this.props.children}</div>
      </CardHandoffContext.Provider>
    );
  }
}
