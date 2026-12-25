"use client";

import { useState } from "react";
import { ChevronRight, Folder, Plus } from "@/lib/theme/material-icons";
import { AnimatePresence, motion, useReducedMotion } from "motion/react";
import { Reveal } from "@/components/common/reveal";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Separator } from "@/components/ui/separator";
import { useT } from "@/lib/i18n";
import { TRANSITION, transitionFor } from "@/lib/theme/motion";
import { useCollections, useNotesController } from "@/lib/store";
import { SPLIT_QUERY, useMediaQuery } from "@/hooks/use-media-query";
import { layoutLabel } from "@/features/workspace/collection-labels";
import { CollectionPane } from "@/features/workspace/collection-pane";
import { cn } from "cn";
import { GlyphBadge, ManageRow } from "@/components/common/form-bits";
import { ConfirmDialog } from "./confirm-dialog";
import { Grip } from "./labels-dialog";
import { useShellDialogs } from "./shell-dialogs";
import { SortableRows } from "./sortable-rows";

/**
 * The open workspace's collections: add, reorder, and open one's settings
 * (`ManageCollectionsDialog`). Adding is in the accent, so it reads as an
 * action rather than one more row (eebff2f). Settings open on top, as the
 * labels list does. A wide window keeps the list beside the open collection
 * instead (`_CollectionsSplit`), so editing one never stacks a second dialog.
 */
export function CollectionsDialog({ open, onOpenChange }: { open: boolean; onOpenChange(open: boolean): void }) {
  const wide = useMediaQuery(SPLIT_QUERY);
  return wide ? <CollectionsSplit open={open} onOpenChange={onOpenChange} /> : <CollectionsList open={open} onOpenChange={onOpenChange} />;
}

function CollectionsList({ open, onOpenChange }: { open: boolean; onOpenChange(open: boolean): void }) {
  const t = useT();
  const collections = useCollections();
  const notes = useNotesController();
  const dialogs = useShellDialogs();
  const workspaceId = notes.activeWorkspaceId;

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="flex max-h-[min(640px,calc(100dvh-2rem))] flex-col">
        <DialogHeader>
          <DialogTitle>{t.manageCollections}</DialogTitle>
          <DialogDescription className="sr-only">{t.sharedWithWorkspace}</DialogDescription>
        </DialogHeader>
        <div className="-mx-2 flex min-h-0 flex-1 flex-col overflow-y-auto px-2">
          {workspaceId !== null ? (
            <Button variant="ghost" className="justify-start text-primary hover:text-primary" onClick={() => dialogs.open({ type: "collection", workspaceId })}>
              <Plus />
              {t.newCollection}
            </Button>
          ) : null}
          <Separator className="my-1.5" />
          <SortableRows items={collections} idOf={(c) => c.id} onMove={(id, index) => notes.moveCollection(id, index)} entrance="staggered">
            {(collection, handle) => (
              <ManageRow
                dragging={handle.dragging}
                grip={<Grip handleProps={handle.handleProps} />}
                leading={<GlyphBadge icon={collection.icon} color={collection.color} fallback={Folder} />}
                title={collection.name}
                subtitle={layoutLabel(collection.layout, t)}
                subtitleFont="sans"
                onOpen={() => dialogs.open({ type: "collection", workspaceId: collection.workspaceId, collectionId: collection.id })}
                trailing={<ChevronRight aria-hidden className="mr-1.5 size-4 shrink-0 text-on-surface-variant" />}
              />
            )}
          </SortableRows>
        </div>
        <DialogFooter>
          <Button variant="ghost" onClick={() => onOpenChange(false)}>
            {t.done}
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}

/** The wide manager: the collections on the left, the open one on the right. */
function CollectionsSplit({ open, onOpenChange }: { open: boolean; onOpenChange(open: boolean): void }) {
  const t = useT();
  const reduced = useReducedMotion();
  const collections = useCollections();
  const notes = useNotesController();
  const workspaceId = notes.activeWorkspaceId;
  // The open collection; null while a new one is drafted.
  const [selectedId, setSelectedId] = useState<string | null>(() => notes.activeCollection?.id ?? collections[0]?.id ?? null);
  // Where to go back to when a draft is abandoned.
  const [beforeDraft, setBeforeDraft] = useState<string | null>(null);
  const selected = collections.find((c) => c.id === selectedId) ?? null;
  // A collection deleted elsewhere leaves a draft rather than an empty pane.
  const drafting = selected === null;

  // Unsaved edits in the open pane, and what to do once the person agrees to drop them.
  const [dirty, setDirty] = useState(false);
  const [pendingLeave, setPendingLeave] = useState<(() => void) | null>(null);
  const leave = (action: () => void) => (dirty ? setPendingLeave(() => action) : action());

  const startDraft = () =>
    leave(() => {
      setBeforeDraft(selectedId);
      setSelectedId(null);
    });
  const close = () => leave(() => onOpenChange(false));

  return (
    <Dialog open={open} onOpenChange={(next) => (next ? onOpenChange(true) : close())}>
      <DialogContent
        className="flex h-[min(620px,85dvh)] w-[820px] max-w-[calc(100vw-2rem)] flex-row gap-0 overflow-hidden p-0 sm:max-w-[calc(100vw-2rem)]"
        showCloseButton={false}
      >
        <DialogTitle className="sr-only">{t.manageCollections}</DialogTitle>
        <DialogDescription className="sr-only">{t.sharedWithWorkspace}</DialogDescription>
        <div className="flex w-[260px] shrink-0 flex-col border-r border-hairline">
          <div className="flex items-center gap-2 pt-6 pr-4 pb-3 pl-6">
            <h2 className="min-w-0 flex-1 truncate text-lg font-semibold text-on-surface">{t.collections}</h2>
            <Button variant="ghost" size="sm" className="text-primary hover:text-primary" aria-label={t.newCollection} disabled={drafting} onClick={startDraft}>
              <Plus />
              {t.newShort}
            </Button>
          </div>
          <div className="min-h-0 flex-1 overflow-y-auto px-2 pb-2">
            <SortableRows items={collections} idOf={(c) => c.id} onMove={(id, index) => notes.moveCollection(id, index)}>
              {(collection, handle) => {
                const on = !drafting && collection.id === selectedId;
                return (
                  <div
                    className={cn(
                      "flex min-h-11 items-center gap-1 rounded-md transition-[background-color,box-shadow] duration-150 ease-standard",
                      on ? "bg-secondary-container" : "hover:bg-hover",
                      handle.dragging && "bg-surface shadow-raised",
                    )}
                  >
                    <Grip handleProps={handle.handleProps} />
                    <button
                      type="button"
                      aria-current={on || undefined}
                      onClick={() => (collection.id === selectedId ? undefined : leave(() => setSelectedId(collection.id)))}
                      className="flex min-w-0 flex-1 items-center gap-3 rounded-md py-1.5 pr-2 text-left outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50"
                    >
                      <GlyphBadge icon={collection.icon} color={collection.color} fallback={Folder} />
                      <span className={cn("truncate text-sm", on ? "text-on-secondary-container" : "text-on-surface")}>{collection.name}</span>
                    </button>
                  </div>
                );
              }}
            </SortableRows>
            {/* The collection being drafted takes its place at the end, where it will land. */}
            <Reveal>
              {drafting ? (
                <div className="flex min-h-11 items-center gap-3 rounded-md bg-secondary-container pl-8 text-sm text-on-surface-variant">
                  <Plus aria-hidden className="size-4" />
                  <span className="truncate">{t.newCollection}</span>
                </div>
              ) : null}
            </Reveal>
          </div>
        </div>
        <div className="min-w-0 flex-1">
          {workspaceId !== null ? (
            <AnimatePresence initial={false} mode="popLayout">
              <motion.div
                key={selected?.id ?? "draft"}
                className="h-full"
                initial={{ opacity: 0 }}
                animate={{ opacity: 1 }}
                exit={{ opacity: 0 }}
                transition={transitionFor(TRANSITION.fast, reduced)}
              >
                <CollectionPane
                  workspaceId={workspaceId}
                  collection={selected}
                  onCreated={setSelectedId}
                  onCancelDraft={collections.length === 0 ? undefined : () => setSelectedId(beforeDraft ?? collections[0]?.id ?? null)}
                  onDeleted={() => setSelectedId(collections.find((c) => c.id !== selectedId)?.id ?? null)}
                  onDone={close}
                  onDirtyChange={setDirty}
                />
              </motion.div>
            </AnimatePresence>
          ) : null}
        </div>
        <ConfirmDialog
          open={pendingLeave !== null}
          onOpenChange={(next) => (next ? undefined : setPendingLeave(null))}
          title={t.discardChangesTitle}
          description={t.discardChangesBody(selected?.name ?? "")}
          confirmLabel={t.discard}
          tone="destructive"
          onConfirm={() => {
            const action = pendingLeave;
            setPendingLeave(null);
            setDirty(false);
            action?.();
          }}
        />
      </DialogContent>
    </Dialog>
  );
}
