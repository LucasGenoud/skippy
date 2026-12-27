"use client";

import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { Plus } from "@/lib/theme/material-icons";
import { AnimatePresence, motion, useReducedMotion } from "motion/react";

import { NotesSkeleton } from "@/components/common/notes-skeleton";
import { SectionLabel } from "@/components/common/section-label";
import { ViewSwap } from "@/components/common/view-swap";
import { Button } from "@/components/ui/button";
import { useShellScrollRoot } from "@/features/shell";
import { useElementWidth } from "@/hooks/use-element-size";
import { useWide, WIDE_MIN_WIDTH } from "@/hooks/use-media-query";
import { showsQuickAdd } from "@/features/shell/view-rules";
import { useT } from "@/lib/i18n";
import type { Note } from "@/lib/models/note";
import {
  GRID_DENSITIES,
  GRID_WIDTHS,
  useActiveCollection,
  useActiveLayout,
  useActiveSort,
  useComposeLabelIds,
  useElsewhere,
  useHighlightQuery,
  useNotesController,
  useNotesLoading,
  useNotesSelector,
  useSelectedIds,
  useSemanticActive,
  useSettings,
  useUi,
  useUiController,
  useViewSelection,
  useVisibleNoteIds,
} from "@/lib/store";
import { TRANSITION } from "@/lib/theme/motion";

import { moveCardFocus } from "./card/card-focus";
import { rangeSelection } from "./card/card-rules";
import { JournalView } from "./journal/journal-view";
import { gridMetrics } from "./masonry/layout";
import { Masonry } from "./masonry/masonry";
import { MasonryHandoff } from "./masonry/handoff";
import { CardEnvironmentContext, NoteCard, type CardEnvironment } from "./card/note-card";
import { PresenceRow } from "@/components/common/motion-kit";
import { QuickAddBar } from "./quick-add/quick-add-bar";
import { ElsewhereBar, ElsewhereHeading } from "./elsewhere";
import { CollectionSettingsDialog } from "@/features/workspace/collection-settings-dialog";

const GRID_SPACING = 8;

/** Two id lists hold the same notes in the same order. */
const sameNotes = (a: readonly Note[], b: readonly Note[]): boolean => a.length === b.length && a.every((n, i) => n === b[i]);

/**
 * The notes of the current destination (`home_screen.dart` `_notesGrid`):
 * quick add, the pinned and other sections as an animated masonry or a list,
 * or a calendar collection's journal; skeletons while loading. The shell
 * scrolls it and draws its headers, empty states and the offline banner.
 */
export function NotesView() {
  const t = useT();
  const notes = useNotesController();
  const ui = useUiController();
  const { pinned, others } = useVisibleNoteIds();
  const reduced = useReducedMotion();
  const [sections, setSections] = useState({ pinned, others, transfers: EMPTY_SET });
  let transfers = sections.transfers;
  if (sections.pinned !== pinned || sections.others !== others) {
    const priorPinned = new Set(sections.pinned);
    const priorOthers = new Set(sections.others);
    transfers = new Set([
      ...pinned.filter((id) => priorOthers.has(id)),
      ...others.filter((id) => priorPinned.has(id)),
      ...[...sections.pinned, ...sections.others].filter((id) => notes.noteById(id) === null),
    ]);
    setSections({ pinned, others, transfers });
  }
  const selection = useViewSelection();
  const layout = useActiveLayout();
  const sort = useActiveSort();
  const collection = useActiveCollection();
  const elsewhere = useElsewhere();
  const composeLabelIds = useComposeLabelIds();
  const highlight = useHighlightQuery();
  const query = useUi((s) => s.query);
  const workspaceId = useUi((s) => s.activeWorkspaceId);
  const semanticBusy = useUi((s) => s.semantic.busy && s.semantic.ids === null);
  const semanticActive = useSemanticActive();
  const loading = useNotesLoading();
  const shellScroll = useShellScrollRoot();
  const selectedIds = useSelectedIds();
  const density = useSettings((s) => GRID_DENSITIES.find((d) => d.id === s.gridDensity) ?? GRID_DENSITIES[1]);
  const gridWidth = useSettings((s) => GRID_WIDTHS.find((w) => w.id === s.gridWidth) ?? GRID_WIDTHS[1]);
  const scrollRef = useRef<HTMLDivElement | null>(null);
  const width = useElementWidth(scrollRef);
  const [raisedId, setRaisedId] = useState<string | null>(null);
  const [collectionDialog, setCollectionDialog] = useState(false);
  const anchor = useRef<string | null>(null);

  const searching = query.trim() !== "";
  const view = selection.view;
  // A new collection or workspace is another set of notes and swaps in; a
  // label or smart view inside it keeps one grid, so its cards glide.
  const collectionView = view === "notes" || view === "label" || view === "smart";
  const viewKey = `${collectionView ? "collection" : view}-${workspaceId ?? ""}-${collection?.id ?? ""}`;
  const journal = collectionView && layout === "calendar";

  // A new workspace or collection is another grid: it opens at its top. (The
  // shell handles a destination picked in the sidebar.)
  useEffect(() => {
    shellScroll?.current?.scrollTo?.({ top: 0 });
  }, [shellScroll, workspaceId, collection?.id]);

  const wide = useWide();
  const listLayout = layout === "list";
  const metrics = gridMetrics(width || WIDE_MIN_WIDTH, density, gridWidth.maxWidth, listLayout ? "list" : "masonry");
  const selectionMode = selectedIds.length > 0;
  const canReorder = !searching && sort === "custom" && (view === "notes" || view === "templates" || view === "archive");
  // Trash never reorders, but a card can still be dragged out of it onto a collection.
  const dragEnabled = canReorder || selectionMode || view === "trash";
  const selectedSet = useMemo(() => new Set(selectedIds), [selectedIds]);
  const visibleIds = useMemo(() => [...pinned, ...others], [pinned, others]);
  const shownIds = useMemo(() => [...visibleIds, ...elsewhere.flatMap((group) => group.ids)], [visibleIds, elsewhere]);

  const spanKey = useNotesSelector((s) => shownIds.map((id) => s.notes[id]?.gridSpan ?? 1).join(""), Object.is, [shownIds]);
  const spans = useMemo(() => new Map(shownIds.map((id, i) => [id, Number(spanKey[i] ?? 1)])), [shownIds, spanKey]);

  const visibleRef = useRef(shownIds);
  useEffect(() => {
    visibleRef.current = shownIds;
  }, [shownIds]);
  const environment = useMemo<CardEnvironment>(
    () => ({
      query: highlight,
      onSelect: (id, intent) => {
        if (intent === "range") {
          const next = rangeSelection(visibleRef.current, ui.state.selectedIds, anchor.current, id);
          for (const other of next) {
            ui.setSelected(other, true);
          }
          for (const other of ui.state.selectedIds) {
            if (!next.includes(other)) {
              ui.setSelected(other, false);
            }
          }
        } else {
          ui.toggleSelected(id);
        }
        anchor.current = id;
      },
      onSwipeActive: (id, active) => setRaisedId((current) => (active ? id : current === id ? null : current)),
    }),
    [highlight, ui],
  );

  const renderCard = useCallback((id: string) => <NoteCard noteId={id} variant={listLayout ? "list" : "grid"} />, [listLayout]);
  const onReorder = useCallback((ordered: string[]) => notes.reorder(ordered), [notes]);
  const onLongPress = useCallback(
    (id: string) => {
      ui.toggleSelected(id);
      anchor.current = id;
    },
    [ui],
  );

  const showQuickAdd = showsQuickAdd(selection, layout, searching, width, wide);
  const loadingGrid = loading || (semanticActive && semanticBusy);
  const showCards = !loadingGrid && !journal;

  const grid = (ids: readonly string[], section: string) => (
    <Masonry
      ids={ids}
      spans={spans}
      columns={metrics.columns}
      spacing={GRID_SPACING}
      entranceOffset={section === "others" ? pinned.length : 0}
      renderCard={renderCard}
      handoffIds={transfers}
      dragEnabled={dragEnabled}
      draggableIds={selectionMode ? selectedSet : null}
      groupIds={canReorder ? selectedSet : EMPTY_SET}
      canReorder={canReorder}
      onReorder={onReorder}
      onLongPress={onLongPress}
      raisedId={raisedId}
      scrollRoot={shellScroll}
      dragLabel={selectionMode && selectedIds.length > 1 ? t.moveCards(selectedIds.length) : undefined}
      key={section}
    />
  );

  const composer = collection ? (
    <QuickAddBar labelIds={composeLabelIds} />
  ) : (
    <div className="flex justify-center">
      <Button onClick={() => setCollectionDialog(true)}>
        <Plus />
        {t.createCollection}
      </Button>
    </div>
  );

  let body: React.ReactNode;
  if (loadingGrid) {
    body = (
      <motion.div key="loading" initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }} transition={TRANSITION.fast} className="pt-2">
        <NotesSkeleton columns={metrics.columns} />
      </motion.div>
    );
  } else if (journal) {
    body = (
      <div key="journal">
        <ElsewhereBar />
        <JournalNotes ids={visibleIds} query={query} composer={showQuickAdd ? composer : null} width={width - metrics.pad * 2} />
      </div>
    );
  } else {
    body = (
      <MasonryHandoff key="grid" transfers={transfers} reduced={Boolean(reduced)}>
        {/* The pinned section grows in and out, so the grid below glides rather than jumps. */}
        <AnimatePresence initial={false}>
          {pinned.length > 0 ? (
            <PresenceRow key="pinned">
              <SectionLabel className="block px-2 pt-3 pb-2">{t.pinned}</SectionLabel>
            </PresenceRow>
          ) : null}
        </AnimatePresence>
        {grid(pinned, "pinned")}
        <AnimatePresence initial={false}>
          {pinned.length > 0 && others.length > 0 ? (
            <PresenceRow key="others-label">
              <SectionLabel className="block px-2 pt-5 pb-2">{t.others}</SectionLabel>
            </PresenceRow>
          ) : null}
        </AnimatePresence>
        {grid(others, "others")}
        <AnimatePresence initial={false}>
          {elsewhere.length > 0 ? (
            <PresenceRow key="elsewhere">
              {visibleIds.length === 0 && collection ? (
                <p className="px-2 pt-3 pb-4 text-center text-sm text-on-surface-variant">{t.noMatchesIn(collection.name)}</p>
              ) : null}
              <SectionLabel className="block px-2 pt-5 pb-1">{t.inOtherCollections}</SectionLabel>
              {elsewhere.map((group) => (
                <section key={group.collection.id} aria-label={group.collection.name}>
                  <ElsewhereHeading collection={group.collection} />
                  {grid(group.ids, group.collection.id)}
                </section>
              ))}
            </PresenceRow>
          ) : null}
        </AnimatePresence>
      </MasonryHandoff>
    );
  }

  return (
    <CardEnvironmentContext.Provider value={environment}>
      {/* Arrow keys move focus between cards across both sections, Enter opens, Space selects. */}
      <div
        ref={scrollRef}
        className="w-full"
        data-card-grid
        onKeyDown={(event) => {
          if (moveCardFocus(event.nativeEvent, event.currentTarget)) {
            event.preventDefault();
          }
        }}
      >
        <div
          className="mx-auto pt-4"
          style={{ paddingLeft: metrics.pad, paddingRight: metrics.pad, maxWidth: journal ? undefined : metrics.maxWidth + metrics.pad * 2 }}
        >
          {showQuickAdd && !journal ? <div className="mx-auto w-full max-w-[600px] px-4 pt-4 pb-6">{composer}</div> : null}
          {/* The swap clips; its padding gives the selection badges that hang past a card's corner room. */}
          <ViewSwap viewKey={viewKey} entrance={showCards ? "cards" : "view"} className="-m-2 p-2">
            <AnimatePresence initial={showCards} mode="popLayout">
              {body}
            </AnimatePresence>
          </ViewSwap>
        </div>
      </div>
      {collectionDialog && workspaceId ? (
        <CollectionSettingsDialog workspaceId={workspaceId} open onOpenChange={(open) => !open && setCollectionDialog(false)} />
      ) : null}
    </CardEnvironmentContext.Provider>
  );
}

const EMPTY_SET: ReadonlySet<string> = new Set();

/** The journal over the view's notes, in the order the view keeps them. */
function JournalNotes({ ids, query, composer, width }: { ids: readonly string[]; query: string; composer: React.ReactNode | null; width: number }) {
  const notes = useNotesSelector(
    (s) => ids.map((id) => (id in s.editingCards ? s.editingCards[id] : s.notes[id])).filter((n): n is Note => n !== undefined && n !== null),
    sameNotes,
    [ids],
  );
  return <JournalView notes={notes} query={query} composer={composer} width={width} />;
}
