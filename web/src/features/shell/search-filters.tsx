"use client";

import { useRef } from "react";
import { BookmarkPlus } from "@/lib/theme/material-icons";
import { cn } from "cn";
import { Button } from "@/components/ui/button";
import { useT } from "@/lib/i18n";
import { useUi, useUiController } from "@/lib/store";
import { AdaptiveSurface } from "./adaptive-surface";
import { SearchFilterChips } from "./search-filter-chips";
import { useShellDialogs } from "./shell-dialogs";

/**
 * The search box's cheat sheet: every operator, tapped on and off
 * (`SearchFiltersSheet`). It edits the live query and stays open, since a
 * search usually takes more than one filter. A tap cycles a chip through
 * match, exclude, clear; the chip's text is the token it adds, which is what
 * teaches the syntax. The footer saves the search as a smart view.
 */
export function SearchFiltersSurface({ open, onOpenChange }: { open: boolean; onOpenChange(open: boolean): void }) {
  const t = useT();
  const ui = useUiController();
  const dialogs = useShellDialogs();
  const query = useUi((s) => s.query);
  const saving = useRef(false);
  const trimmed = query.trim();

  const close = (next: boolean): void => {
    onOpenChange(next);
    if (!next && !saving.current && ui.state.query.trim() !== "") {
      // Back to the box they were building, caret at the end.
      ui.requestSearchFocus();
    }
  };

  const save = (): void => {
    saving.current = true;
    onOpenChange(false);
    dialogs.open({ type: "savedView", savedViewId: null, initialQuery: trimmed, afterSave: "open" });
  };

  return (
    <AdaptiveSurface
      open={open}
      onOpenChange={close}
      title={t.searchFilters}
      description={t.searchFiltersHint}
      className="sm:max-w-[480px]"
      footer={
        <div className="flex w-full min-w-0 items-center gap-3">
          <span className={cn("min-w-0 flex-1 truncate text-xs text-on-surface-variant", trimmed !== "" && "font-mono")}>
            {trimmed === "" ? t.buildSearchToSave : trimmed}
          </span>
          <Button variant="secondary" size="sm" disabled={trimmed === ""} onClick={save}>
            <BookmarkPlus />
            {t.saveAsSmartView}
          </Button>
        </div>
      }
    >
      <SearchFilterChips query={query} onChange={(next) => ui.setQuery(next)} />
    </AdaptiveSurface>
  );
}
