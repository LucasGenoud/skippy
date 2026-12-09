"use client";

import { useState, type KeyboardEvent, type RefObject } from "react";
import type { Note } from "@/lib/models";
import { noteLinkTitle, noteLinkToken } from "@/lib/state/note-links";
import { useNotesController } from "@/lib/store";
import type { BodyFieldHandle } from "../parts/body-field";

export interface NoteLinkPicker {
  /** What follows a `[[` being typed, or null when no link is being typed. */
  readonly query: string | null;
  readonly candidates: readonly Note[];
  readonly active: number;
  setActive(index: number): void;
  /** The body field reports what is typed after `[[` (null when it ends). */
  onQuery(query: string | null): void;
  /** Replaces the `[[query` being typed with a link to [target]. */
  pick(target: Note): void;
  /** Arrow keys move through the candidates, Enter or Tab picks; true when handled. */
  onKeyDown(event: KeyboardEvent<HTMLTextAreaElement>): boolean;
  dismiss(): void;
}

/** The `[[` note-link picker of a body field. */
export function useNoteLinkPicker(noteId: string, body: RefObject<BodyFieldHandle | null>, enabled: boolean): NoteLinkPicker {
  const notes = useNotesController();
  const [query, setQuery] = useState<string | null>(null);
  const [active, setActive] = useState(0);
  const candidates = query === null || !enabled ? [] : notes.linkTargets(query, noteId);

  const pick = (target: Note): void => {
    const field = body.current;
    if (query === null || !field) {
      return;
    }
    const caret = field.selection().start;
    const start = caret - query.length - "[[".length;
    const token = noteLinkToken(target.id, noteLinkTitle(target));
    const inserted = field.getText()[caret] === " " ? token : `${token} `;
    field.replaceRange(start, caret, inserted);
    setQuery(null);
  };

  return {
    query,
    candidates,
    active,
    setActive,
    onQuery: (next) => {
      setQuery(next);
      setActive(0);
    },
    pick,
    onKeyDown: (event) => {
      if (query === null || candidates.length === 0 || event.nativeEvent.isComposing) {
        return false;
      }
      if (event.key === "ArrowDown" || event.key === "ArrowUp") {
        const step = event.key === "ArrowDown" ? 1 : -1;
        setActive((i) => (i + step + candidates.length) % candidates.length);
        return true;
      }
      if (event.key === "Enter" || event.key === "Tab") {
        const target = candidates[Math.min(active, candidates.length - 1)];
        if (target) {
          pick(target);
          return true;
        }
      }
      return false;
    },
    dismiss: () => setQuery(null),
  };
}
