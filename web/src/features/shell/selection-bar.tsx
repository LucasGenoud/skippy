"use client";

import type { ReactNode } from "react";
import { motion, useReducedMotion } from "motion/react";
import {
  Archive,
  ArchiveRestore,
  CheckCheck,
  Columns3,
  Copy,
  EllipsisVertical,
  FolderInput,
  Palette,
  Pin,
  PinOff,
  SquareDashed,
  Tag,
  Trash2,
  Undo2,
  UserPlus,
  X,
  ArrowRightLeft,
} from "@/lib/theme/material-icons";
import { IconButton } from "@/components/common/icon-button";
import { MenuLabel } from "@/components/common/menu-label";
import { RollingCount } from "@/components/common/rolling-count";
import { showAppSnack } from "@/components/common/snack";
import { Button } from "@/components/ui/button";
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";
import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip";
import { NoteLabelPicker } from "@/features/editor/label-picker";
import { copyNotesText } from "@/features/notes/note-actions";
import { useT } from "@/lib/i18n";
import type { Note } from "@/lib/models/note";
import { useActiveLayout, useBoard, useNotesController, useNotesSelector, useSelectedIds, useUi, useUiController, useVisibleNoteIds } from "@/lib/store";
import { EASE, DURATION } from "@/lib/theme/motion";
import { allSelected, pinsSelection, selectionOffer, trashMessage, trashPlan } from "./selection-rules";
import { useShellDialogs } from "./shell-dialogs";

function notesEqual(a: readonly Note[], b: readonly Note[]): boolean {
  return a.length === b.length && a.every((n, i) => n === b[i]);
}

/**
 * The top bar while notes are selected (`_SelectionBar`): the count, select
 * all, and what the open view lets you do to them. Controls drop in from
 * above, staggered left to right, once per stint in selection mode.
 */
export function SelectionBar({ variant }: { variant: "wide" | "compact" }) {
  const layout = useActiveLayout();
  const destination = useUi((s) => s.destination);
  const board = destination === "notes" && layout === "board";
  return board ? <BoardSelection variant={variant} /> : <GridSelection variant={variant} />;
}

function GridSelection({ variant }: { variant: "wide" | "compact" }) {
  const { pinned, others } = useVisibleNoteIds();
  return <Bar variant={variant} visible={[...pinned, ...others]} board={false} />;
}

function BoardSelection({ variant }: { variant: "wide" | "compact" }) {
  const board = useBoard();
  const visible = board.columns.flatMap((c) => c.notes.map((n) => n.id));
  return <Bar variant={variant} visible={visible} board />;
}

function Bar({ variant, visible, board }: { variant: "wide" | "compact"; visible: readonly string[]; board: boolean }) {
  const t = useT();
  const ui = useUiController();
  const notes = useNotesController();
  const dialogs = useShellDialogs();
  const selectedIds = useSelectedIds();
  const destination = useUi((s) => s.destination);
  const selected = useNotesSelector((s) => selectedIds.map((id) => s.notes[id]).filter((n): n is Note => n !== undefined), notesEqual, [selectedIds.join("|")]);
  const offer = selectionOffer(destination);
  const everything = allSelected(visible, selectedIds);
  const pins = pinsSelection(selected);
  const none = selectedIds.length === 0;
  const inTrash = destination === "trash";
  const ids = [...selectedIds];

  const done = (): void => ui.clearSelection();

  const setPinned = (): void => {
    for (const note of selected) {
      if (note.pinned !== pins) {
        notes.togglePin(note.id);
      }
    }
  };

  const setArchived = (archived: boolean): void => {
    for (const note of selected) {
      if (note.archived !== archived) {
        notes.setArchived(note.id, archived);
      }
    }
    done();
  };

  const trash = (): void => {
    const plan = trashPlan(selected, (id) => notes.canTrash(id));
    for (const note of plan.trash) {
      notes.moveToTrash(note.id);
    }
    done();
    const message = trashMessage(plan.trash.length, plan.skipped, t);
    if (!message) {
      return;
    }
    const moved = plan.trash.map((n) => n.id);
    showAppSnack(message.text, {
      icon: message.kind === "danger" ? Trash2 : undefined,
      kind: message.kind,
      undo: moved.length > 0 ? () => moved.forEach((id) => notes.restoreFromTrash(id)) : undefined,
    });
  };

  // A note whose collection is gone needs a new home picked before it can come back.
  const restore = (): void => {
    const homeless: Note[] = [];
    for (const note of selected.filter((n) => n.trashed)) {
      const workspace = notes.workspaceById(note.workspaceId);
      const exists = workspace?.collections.some((c) => c.id === note.collectionId) ?? false;
      if (exists) {
        notes.restoreFromTrash(note.id);
      } else {
        homeless.push(note);
      }
    }
    done();
    const first = homeless[0];
    if (first) {
      dialogs.open({
        type: "restorePicker",
        noteIds: homeless.filter((n) => n.workspaceId === first.workspaceId).map((n) => n.id),
        workspaceId: first.workspaceId,
      });
    }
  };

  const openThenClear = (open: () => void): void => {
    open();
    done();
  };

  const labelButton = inTrash ? null : (
    <NoteLabelPicker noteIds={ids}>
      {/* A plain button: the picker's trigger needs a DOM element, which a tooltip root is not. */}
      <Button variant="ghost" size="icon" aria-label={t.labelSelected} title={t.addLabel} disabled={none}>
        <Tag />
      </Button>
    </NoteLabelPicker>
  );

  const actions: { key: string; node: ReactNode }[] = [];
  const overflow: { key: string; icon: ReactNode; label: string; run(): void }[] = [];

  if (board) {
    const item = {
      key: "stage",
      icon: <Columns3 />,
      label: t.moveToColumn,
      run: () => openThenClear(() => dialogs.open({ type: "moveToStage", noteIds: ids })),
    };
    if (variant === "wide") {
      actions.push({ key: item.key, node: <IconButton label={t.moveSelectedToColumn} icon={item.icon} disabled={none} onClick={item.run} /> });
    } else {
      overflow.push(item);
    }
  }
  if (labelButton) {
    actions.push({ key: "label", node: labelButton });
  }
  const copy = { key: "copy", icon: <Copy />, label: t.copyToClipboard, run: () => void copyNotesText(selected) };
  if (variant === "wide") {
    actions.push({ key: copy.key, node: <IconButton label={t.copySelected} icon={copy.icon} disabled={none} onClick={copy.run} /> });
  } else {
    overflow.push(copy);
  }
  if (!inTrash) {
    const share = { key: "share", icon: <UserPlus />, label: t.share, run: () => dialogs.open({ type: "bulkShare", noteIds: ids }) };
    const color = { key: "color", icon: <Palette />, label: t.changeColor, run: () => dialogs.open({ type: "bulkColor", noteIds: ids }) };
    const pin = { key: "pin", icon: pins ? <Pin /> : <PinOff />, label: pins ? t.pinNotes : t.unpinNotes, run: setPinned };
    const collection = {
      key: "collection",
      icon: <FolderInput />,
      label: t.moveToCollection,
      run: () => openThenClear(() => dialogs.open({ type: "moveToCollection", noteIds: ids })),
    };
    const workspace = {
      key: "workspace",
      icon: <ArrowRightLeft />,
      label: t.moveToWorkspace,
      run: () => openThenClear(() => dialogs.open({ type: "moveToWorkspace", noteIds: ids })),
    };
    if (variant === "wide") {
      actions.push({ key: share.key, node: <IconButton label={t.shareSelected} icon={share.icon} disabled={none} onClick={share.run} /> });
      actions.push({ key: "color", node: <IconButton label={t.colorSelected} icon={color.icon} disabled={none} onClick={color.run} /> });
      actions.push({ key: "pin", node: <IconButton label={pins ? t.pinSelected : t.unpinSelected} icon={pin.icon} disabled={none} onClick={pin.run} /> });
      overflow.push(collection, workspace);
    } else {
      overflow.push(share, pin, color, collection, workspace);
    }
  }
  if (offer.archive) {
    const archiving = offer.archive === "archive";
    actions.push({
      key: "archive",
      node: (
        <IconButton
          label={archiving ? t.archiveSelected : t.unarchiveSelected}
          icon={archiving ? <Archive /> : <ArchiveRestore />}
          disabled={none}
          onClick={() => setArchived(archiving)}
        />
      ),
    });
  }
  if (offer.restore) {
    actions.push({ key: "restore", node: <IconButton label={t.restoreSelected} icon={<Undo2 />} disabled={none} onClick={restore} /> });
  }
  if (offer.trash) {
    actions.push({ key: "trash", node: <IconButton label={t.trashSelected} icon={<Trash2 className="text-error" />} disabled={none} onClick={trash} /> });
  }
  if (overflow.length > 0) {
    actions.push({
      key: "more",
      node: (
        <DropdownMenu>
          <Tooltip>
            <TooltipTrigger asChild>
              <DropdownMenuTrigger asChild disabled={none}>
                <button
                  type="button"
                  aria-label={t.moreSelectionActions}
                  className="inline-flex size-9 items-center justify-center rounded-md text-on-surface-variant transition-colors duration-150 ease-standard outline-none hover:bg-hover focus-visible:ring-[3px] focus-visible:ring-ring/50 disabled:opacity-50 data-[state=open]:bg-hover"
                >
                  <EllipsisVertical className="size-5" />
                </button>
              </DropdownMenuTrigger>
            </TooltipTrigger>
            <TooltipContent>{t.moreSelectionActions}</TooltipContent>
          </Tooltip>
          <DropdownMenuContent align="end">
            {overflow.map((item) => (
              <DropdownMenuItem key={item.key} onSelect={item.run}>
                {item.icon}
                <MenuLabel label={item.label} />
              </DropdownMenuItem>
            ))}
          </DropdownMenuContent>
        </DropdownMenu>
      ),
    });
  }

  const all = [
    {
      key: "all",
      node: (
        <IconButton
          label={everything ? t.deselectAll : t.selectAll}
          icon={everything ? <SquareDashed /> : <CheckCheck />}
          onClick={() => ui.toggleSelectAll(visible)}
        />
      ),
    },
    ...actions,
  ];

  return (
    <div className="flex h-full min-w-0 flex-1 items-center gap-1">
      <DropIn index={0} count={all.length + 1}>
        <IconButton label={t.cancelSelection} icon={<X />} onClick={done} />
      </DropIn>
      <motion.span
        className="min-w-0 flex-1 truncate pl-1 text-base font-semibold text-on-surface"
        initial={{ opacity: 0 }}
        animate={{ opacity: 1 }}
        transition={{ duration: DURATION.base / 1000, ease: EASE.standard }}
        aria-live="polite"
      >
        {selectedIds.length === 0 ? t.selectNotes : <CountLabel count={selectedIds.length} text={t.selectedCount(selectedIds.length)} />}
      </motion.span>
      {all.map((action, i) => (
        <DropIn key={action.key} index={i + 1} count={all.length + 1}>
          {action.node}
        </DropIn>
      ))}
    </div>
  );
}

/** [text] with its number rolling as it changes ("3 selected", "3 sélectionnées"). */
function CountLabel({ count, text }: { count: number; text: string }) {
  const at = text.indexOf(String(count));
  if (at < 0) {
    return <>{text}</>;
  }
  return (
    <>
      {text.slice(0, at)}
      <RollingCount count={count} />
      {text.slice(at + String(count).length)}
    </>
  );
}

/** One control dropping in from above, a beat after the one before it; the last lands within BASE. */
function DropIn({ index, count, children }: { index: number; count: number; children: ReactNode }) {
  const reduced = useReducedMotion();
  const step = count <= 1 ? 0 : 0.5 / (count - 1);
  const total = DURATION.base / 1000;
  return (
    <motion.span
      className="inline-flex shrink-0"
      initial={reduced ? false : { opacity: 0, y: -16 }}
      animate={{ opacity: 1, y: 0 }}
      exit={reduced ? undefined : { opacity: 0, y: -16 }}
      transition={{ duration: total * 0.5, delay: total * step * index, ease: EASE.emphasized }}
    >
      {children}
    </motion.span>
  );
}
