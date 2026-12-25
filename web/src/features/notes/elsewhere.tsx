"use client";

import { AnimatePresence } from "motion/react";
import { ChevronRight, Folder, Search } from "@/lib/theme/material-icons";

import { PresenceRow } from "@/components/common/motion-kit";
import { Button } from "@/components/ui/button";
import { useT } from "@/lib/i18n";
import type { NoteCollection } from "@/lib/models/workspace";
import { useEffectiveQuery, useElsewhere, useNotesController, useUiController } from "@/lib/store";
import { LabelIcon } from "@/lib/theme/label-style";

// A search looks in the open collection first. These say what it found in the
// others: a heading per collection under the grid, or one line over a board or
// a calendar, which have no room for another collection's cards.

const ICON = "size-4 shrink-0 text-on-surface-variant";

/** Names the collection its matches are in; opens it with the search kept. */
export function ElsewhereHeading({ collection }: { collection: NoteCollection }) {
  const notes = useNotesController();
  const ui = useUiController();
  const open = (): void => {
    const query = ui.state.query;
    notes.selectCollection(collection.id);
    ui.setQuery(query);
  };
  return (
    <button
      type="button"
      onClick={open}
      className="mb-1 inline-flex max-w-full items-center gap-1.5 rounded-md px-2 py-1.5 text-sm font-medium text-on-surface transition-colors duration-150 ease-standard outline-none hover:bg-hover active:bg-pressed focus-visible:ring-[3px] focus-visible:ring-ring/50"
    >
      {collection.icon ? (
        <LabelIcon iconKey={collection.icon} aria-hidden className={ICON} style={collection.color ? { color: collection.color } : undefined} />
      ) : (
        <Folder aria-hidden className={ICON} style={collection.color ? { color: collection.color } : undefined} />
      )}
      <span className="truncate">{collection.name}</span>
      <ChevronRight aria-hidden className="size-4 shrink-0 text-on-surface-variant" />
    </button>
  );
}

/** "3 matches in other collections", with a way to see them. */
export function ElsewhereBar() {
  const t = useT();
  const ui = useUiController();
  const query = useEffectiveQuery();
  const count = useElsewhere().reduce((sum, group) => sum + group.ids.length, 0);
  return (
    <AnimatePresence initial={false}>
      {count > 0 ? (
        <PresenceRow key="elsewhere">
          <div role="status" className="my-2 flex items-center gap-3 rounded-lg border border-hairline bg-surface py-1.5 pr-1.5 pl-3 text-sm text-on-surface">
            <Search aria-hidden className="size-4 shrink-0 text-on-surface-variant" />
            <span className="min-w-0 flex-1 truncate">{t.matchesElsewhere(count)}</span>
            <Button variant="ghost" size="sm" onClick={() => ui.searchAllNotes(query)}>
              {t.showMatches}
            </Button>
          </div>
        </PresenceRow>
      ) : null}
    </AnimatePresence>
  );
}
