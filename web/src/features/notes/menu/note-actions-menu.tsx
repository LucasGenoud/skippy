"use client";

import { useState, type ReactNode } from "react";
import { Slot } from "radix-ui";
import { RotateCcw } from "@/lib/theme/material-icons";
import { showAppSnack } from "@/components/common/snack";
import {
  AlertDialog,
  AlertDialogAction,
  AlertDialogCancel,
  AlertDialogContent,
  AlertDialogDescription,
  AlertDialogFooter,
  AlertDialogHeader,
  AlertDialogTitle,
} from "@/components/ui/alert-dialog";
import { isNoteEmpty } from "@/lib/models/note";
import { navigate } from "@/lib/router";
import { useIsRewriting, useNote, useNoteAvailability, useNotesController, useUiController, useWorkspace } from "@/lib/store";
import { useT } from "@/lib/i18n";
import { ShareDialog } from "@/features/editor/share-dialog";
import { MoveNoteDialog, type NoteMoveTarget } from "@/features/editor/parts/move-note-dialog";
import { NoteActionsAtPoint, NoteActionsButton, NO_NOTE_ACTIONS, type NoteActionsProps } from "@/features/editor/parts/note-actions-button";
import { RewriteInstructionDialog } from "@/features/editor/parts/rewrite-instruction-dialog";
import { useSelectionModel } from "@/features/shell/selection-model";
import { useOptionalShellDialogs } from "@/features/shell/shell-dialogs";
import { copyNoteText, duplicateNote, rewriteWithAi, saveNoteAsTemplate, toggleArchive, trashNote } from "../note-actions";
import { AssigneeSurface } from "../assignee";
import { useNoteHints } from "./note-hints";

// A card's note menu: the editor's menu (`NoteActionsButton`), wired to the
// stored note rather than an open draft. The "more" button and a right-click
// both open it, so the card, its context menu and the editor offer the same
// actions in the same places (`note_card/actions.dart`, `note_availability`).

type Dialog = "share" | "deleteForever" | "rewrite" | "assign" | null;
type Placement = "board" | "collection";

/** The props for [noteId]'s menu, and the dialogs its actions open. */
function useCardNoteActions(noteId: string, placement: Placement): { props: NoteActionsProps | null; dialogs: ReactNode } {
  const t = useT();
  const notes = useNotesController();
  const note = useNote(noteId);
  const can = useNoteAvailability(noteId);
  const rewriting = useIsRewriting(noteId);
  const workspace = useWorkspace(note?.workspaceId);
  const shell = useOptionalShellDialogs();
  const [dialog, setDialog] = useState<Dialog>(null);
  const [moveTab, setMoveTab] = useState<NoteMoveTarget | null>(null);

  const collections = workspace?.collections ?? [];
  const filedOnBoard = collections.some((c) => c.id === note?.collectionId && c.layout === "board");
  const moveTargets: NoteMoveTarget[] = [];
  if (can.canMoveToStage && (placement === "board" || filedOnBoard)) {
    moveTargets.push("stage");
  }
  if (can.canMoveToCollection && collections.length > 0) {
    moveTargets.push("collection");
  }
  if (can.canMoveToWorkspace) {
    moveTargets.push("workspace");
  }
  const hints = useNoteHints(noteId, moveTargets);

  if (!note) {
    return { props: null, dialogs: null };
  }

  const restore = (collectionId?: string): void => {
    notes.restoreFromTrash(note.id, collectionId);
    showAppSnack(t.noteRestored, { icon: RotateCcw, undo: () => notes.moveToTrash(note.id) });
  };
  const collectionLive = collections.some((c) => c.id === note.collectionId);
  const restorable = collectionLive || collections.length === 0;

  const share = (): void => {
    if (isNoteEmpty(note)) {
      showAppSnack(t.addContentBeforeSharing);
      return;
    }
    setDialog("share");
  };

  const props: NoteActionsProps = {
    ...NO_NOTE_ACTIONS,
    kind: note.kind,
    title: note.title,
    isOwner: can.isOwner,
    archived: note.archived,
    rewriting,
    gridSpan: note.gridSpan,
    onCopy: can.canCopy ? () => void copyNoteText(note) : null,
    onHistory: can.canShowHistory ? () => navigate({ name: "history", noteId: note.id }) : null,
  };
  if (note.trashed) {
    Object.assign(props, {
      onRestore: restorable ? () => restore() : null,
      restoreTo: restorable ? null : collections.map((c) => ({ id: c.id, name: c.name, icon: c.icon })),
      onRestoreTo: restorable ? null : (id: string) => restore(id),
      onDeleteForever: () => setDialog("deleteForever"),
    } satisfies Partial<NoteActionsProps>);
  } else {
    Object.assign(props, {
      rewriteTasks: can.canRewrite ? can.rewriteTasks : [],
      moveTargets,
      labelsHint: hints.labels,
      placeHint: hints.place,
      labelsNoteIds: can.canEdit ? [note.id] : null,
      onManageLabels: shell ? () => shell.open({ type: "labels" }) : null,
      assigneeHint: note.assignee?.name ?? null,
      onAssign: can.canAssign ? () => setDialog("assign") : null,
      onShare: can.canUseAsNote ? share : null,
      onArchive: can.canArchive ? () => toggleArchive(notes, notes.noteById(note.id) ?? note) : null,
      onDelete: can.canTrash ? () => trashNote(notes, note.id) : null,
      onMove: moveTargets.length > 0 ? setMoveTab : null,
      onDuplicate: can.canDuplicate ? () => void duplicateNote(notes, note.id) : null,
      onSaveAsTemplate: can.canSaveAsTemplate ? () => saveNoteAsTemplate(notes, note.id) : null,
      onConvert: can.canEdit ? (kind) => notes.convertKind(note.id, kind) : null,
      onRewrite: can.canRewrite ? (task) => void rewriteWithAi(notes, note.id, task) : null,
      onCustomRewrite: can.canRewrite ? () => setDialog("rewrite") : null,
      onGridSpan: can.canSetGridSpan ? (span) => notes.setGridSpan(note.id, span) : null,
    } satisfies Partial<NoteActionsProps>);
  }

  const dialogs = (
    <>
      <RewriteInstructionDialog
        open={dialog === "rewrite"}
        onOpenChange={(open) => !open && setDialog(null)}
        onRewrite={(task) => void rewriteWithAi(notes, note.id, task)}
      />
      {dialog === "share" ? <ShareDialog noteId={note.id} open onOpenChange={(open) => !open && setDialog(null)} /> : null}
      <AssigneeSurface noteIds={[note.id]} open={dialog === "assign"} onOpenChange={(open) => !open && setDialog(null)} />
      <MoveNoteDialog noteId={note.id} targets={moveTargets} initial={moveTab} onOpenChange={(open) => !open && setMoveTab(null)} />
      <DeleteForeverDialog open={dialog === "deleteForever"} onClose={() => setDialog(null)} onConfirm={() => notes.deleteForever(note.id)} />
    </>
  );
  return { props, dialogs };
}

/** The card's "more" button. */
export function NoteActionsMenu({ noteId, placement, onOpenChange }: { noteId: string; placement: Placement; onOpenChange?(open: boolean): void }) {
  const { props, dialogs } = useCardNoteActions(noteId, placement);
  if (!props) {
    return null;
  }
  return (
    // Clicks inside the menu or its dialogs must not open the card beneath.
    <span className="contents" onClick={(event) => event.stopPropagation()}>
      <NoteActionsButton {...props} trigger="card" onOpenChange={onOpenChange} />
      {dialogs}
    </span>
  );
}

/**
 * Right-click on a card opens the same menu at the pointer. Its rows (and their
 * store subscriptions) are only built once it first opens, so a grid of cards
 * pays for one listener each. Touch keeps its long press for selection, so the
 * menu is off there.
 *
 * On a card that is part of a selection of several, the menu acts on all of
 * them; on any other card it acts on that card alone and leaves the selection
 * as it is.
 */
export function NoteContextMenu({
  noteId,
  placement,
  disabled,
  onOpenChange,
  children,
}: {
  noteId: string;
  placement: Placement;
  disabled?: boolean;
  onOpenChange?(open: boolean): void;
  children: ReactNode;
}) {
  const ui = useUiController();
  const [at, setAt] = useState<{ x: number; y: number } | null>(null);
  const [scope, setScope] = useState<"note" | "selection" | null>(null);
  const close = (): void => {
    setAt(null);
    onOpenChange?.(false);
  };
  return (
    <>
      <Slot.Root
        onContextMenu={(event: React.MouseEvent) => {
          if (disabled || event.defaultPrevented) {
            return;
          }
          event.preventDefault();
          const selected = ui.state.selectedIds;
          setScope(selected.length > 1 && selected.includes(noteId) ? "selection" : "note");
          setAt({ x: event.clientX, y: event.clientY });
          onOpenChange?.(true);
        }}
      >
        {children}
      </Slot.Root>
      {scope === "note" ? <PointMenu noteId={noteId} placement={placement} at={at} onClose={close} /> : null}
      {scope === "selection" ? <SelectionPointMenu at={at} onClose={close} /> : null}
    </>
  );
}

/** The note menu for a whole selection: what applies to many notes at once. */
function SelectionPointMenu({ at, onClose }: { at: { x: number; y: number } | null; onClose(): void }) {
  const t = useT();
  const model = useSelectionModel();
  const { ids, offer, inTrash, board } = model;
  const archiving = offer.archive === "archive";
  const moveTargets: NoteMoveTarget[] = !offer.asNotes
    ? inTrash
      ? []
      : ["workspace"]
    : board
      ? ["stage", "collection", "workspace"]
      : ["collection", "workspace"];
  const moves: Record<NoteMoveTarget, () => void> = { stage: model.moveToStage, collection: model.moveToCollection, workspace: model.moveToWorkspace };
  const props: NoteActionsProps = {
    ...NO_NOTE_ACTIONS,
    kind: "text",
    title: t.selectedCount(ids.length),
    // Trash checks each note: the ones that are not the user's to trash are skipped and counted.
    isOwner: true,
    archived: offer.archive === "unarchive",
    rewriting: false,
    gridSpan: 1,
    moveTargets,
    moveRows: "each",
    labelsNoteIds: inTrash ? null : ids,
    onCopy: model.copy,
    onAssign: model.assign,
    onShare: inTrash ? null : model.share,
    onArchive: offer.archive ? () => model.setArchived(archiving) : null,
    onDelete: offer.trash ? model.trash : null,
    onRestore: offer.restore ? model.restore : null,
    onMove: moveTargets.length > 0 ? (target) => moves[target]() : null,
  };
  return (
    <span className="contents" onClick={(event) => event.stopPropagation()}>
      <NoteActionsAtPoint {...props} at={at} onClose={onClose} />
    </span>
  );
}

function PointMenu({ noteId, placement, at, onClose }: { noteId: string; placement: Placement; at: { x: number; y: number } | null; onClose(): void }) {
  const { props, dialogs } = useCardNoteActions(noteId, placement);
  if (!props) {
    return null;
  }
  return (
    <span className="contents" onClick={(event) => event.stopPropagation()}>
      <NoteActionsAtPoint {...props} at={at} onClose={onClose} />
      {dialogs}
    </span>
  );
}

function DeleteForeverDialog({ open, onClose, onConfirm }: { open: boolean; onClose(): void; onConfirm(): void }) {
  const t = useT();
  return (
    <AlertDialog open={open} onOpenChange={(next) => !next && onClose()}>
      <AlertDialogContent onClick={(event) => event.stopPropagation()}>
        <AlertDialogHeader>
          <AlertDialogTitle>{t.deleteForeverTitle}</AlertDialogTitle>
          <AlertDialogDescription>{t.deleteForeverBody}</AlertDialogDescription>
        </AlertDialogHeader>
        <AlertDialogFooter>
          <AlertDialogCancel>{t.cancel}</AlertDialogCancel>
          <AlertDialogAction onClick={onConfirm}>{t.deleteForever}</AlertDialogAction>
        </AlertDialogFooter>
      </AlertDialogContent>
    </AlertDialog>
  );
}
