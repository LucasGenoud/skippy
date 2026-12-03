"use client";

import { Component, createRef, type ReactNode } from "react";
import { animate } from "motion/react";
import { DURATION, EASE } from "@/lib/theme/motion";

interface Props {
  readonly transfers: ReadonlySet<string>;
  readonly reduced: boolean;
  readonly children: ReactNode;
}

interface Departure {
  id: string;
  box: DOMRect;
  face: HTMLElement;
}

/** Take the outgoing geometry before React moves or deletes the cards. */
export class MasonryHandoff extends Component<Props, object, Departure[]> {
  private readonly root = createRef<HTMLDivElement>();
  private readonly exits = new Set<HTMLElement>();

  private card(id: string): HTMLElement | null {
    return this.root.current?.querySelector<HTMLElement>(`[data-note-card="${CSS.escape(id)}"]`) ?? null;
  }

  getSnapshotBeforeUpdate(previous: Props): Departure[] {
    if (this.props.reduced || previous.transfers === this.props.transfers) {
      return [];
    }
    const cards: Departure[] = [];
    for (const id of this.props.transfers) {
      const card = this.card(id);
      const box = card?.getBoundingClientRect();
      if (card && box && box.width > 0 && box.height > 0 && box.bottom > 0 && box.top < window.innerHeight) {
        const face = card.cloneNode(true) as HTMLElement;
        face.removeAttribute("data-note-card");
        for (const element of face.querySelectorAll("[id]")) {
          element.removeAttribute("id");
        }
        cards.push({ id, box, face });
      }
    }
    return cards;
  }

  componentDidUpdate(_previous: Props, _state: object, departures: Departure[]): void {
    for (const { id, box, face } of departures) {
      const target = this.card(id);
      if (target) {
        const next = target.getBoundingClientRect();
        if (next.width > 0 && next.height > 0) {
          animate(target, {
            transform: [`translate(${box.left - next.left}px, ${box.top - next.top}px)`, "none"],
          }, { duration: DURATION.slow / 1000, ease: [...EASE.emphasized] });
        }
      } else {
        face.inert = true;
        face.setAttribute("aria-hidden", "true");
        Object.assign(face.style, {
          position: "fixed", pointerEvents: "none", zIndex: "8",
          left: `${box.left}px`, top: `${box.top}px`, width: `${box.width}px`, height: `${box.height}px`,
        });
        this.exits.add(face);
        document.body.append(face);
        void animate(face, { opacity: [1, 0], scale: [1, 0.95] }, { duration: DURATION.fast / 1000, ease: [...EASE.standard] }).then(() => {
          this.exits.delete(face);
          face.remove();
        });
      }
    }
  }

  componentWillUnmount(): void {
    for (const face of this.exits) {
      face.remove();
    }
  }

  render(): ReactNode {
    return <div ref={this.root}>{this.props.children}</div>;
  }
}
