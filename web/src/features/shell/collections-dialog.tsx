"use client";

import { ChevronRight, Folder, Plus } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Separator } from "@/components/ui/separator";
import { useT, type Messages } from "@/lib/i18n";
import { useCollections, useNotesController } from "@/lib/store";
import { GlyphBadge, ManageRow } from "./form-bits";
import { Grip } from "./labels-dialog";
import { useShellDialogs } from "./shell-dialogs";
import { SortableRows } from "./sortable-rows";

/** A stored layout's name; unknown layouts read as masonry, as they render (`_Layout.label`). */
export function collectionLayoutName(layout: string, t: Messages): string {
  switch (layout) {
    case "list":
      return t.layoutList;
    case "board":
      return t.layoutBoard;
    case "calendar":
      return t.layoutCalendar;
    default:
      return t.layoutMasonry;
  }
}

/**
 * The open workspace's collections: add, reorder, and open one's settings
 * (`ManageCollectionsDialog`). Adding is in the accent, so it reads as an
 * action rather than one more row (eebff2f). Settings open on top, as the
 * labels list does.
 */
export function CollectionsDialog({ open, onOpenChange }: { open: boolean; onOpenChange(open: boolean): void }) {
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
                subtitle={collectionLayoutName(collection.layout, t)}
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
