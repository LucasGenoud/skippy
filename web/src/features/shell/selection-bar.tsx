"use client";

import type { ReactNode } from "react";
import { motion, useReducedMotion } from "motion/react";
import {
  Archive,
  ArchiveRestore,
  ArrowRightLeft,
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
  UserCircle,
  UserPlus,
  X,
} from "@/lib/theme/material-icons";
import { IconButton } from "@/components/common/icon-button";
import { MenuLabel } from "@/components/common/menu-label";
import { RollingCount } from "@/components/common/rolling-count";
import { Button } from "@/components/ui/button";
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";
import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip";
import { NoteLabelPicker } from "@/features/editor/label-picker";
import { useT } from "@/lib/i18n";
import { useBoard, useUiController, useVisibleNoteIds } from "@/lib/store";
import { EASE, DURATION } from "@/lib/theme/motion";
import { allSelected } from "./selection-rules";
import { useBoardOpen, useSelectionModel } from "./selection-model";

/**
 * The phone's top bar while notes are selected (`_SelectionBar`): the count,
 * select all, archive or restore, trash, and the rest in a menu. Controls drop
 * in from above, staggered left to right, once per stint in selection mode. A
 * wide window leaves the top bar alone and floats [SelectionPill] over the
 * notes instead.
 */
export function SelectionBar() {
  const board = useBoardOpen();
  return board ? <BoardSelection /> : <GridSelection />;
}

function GridSelection() {
  const { pinned, others } = useVisibleNoteIds();
  return <Bar visible={[...pinned, ...others]} />;
}

function BoardSelection() {
  const board = useBoard();
  return <Bar visible={board.columns.flatMap((c) => c.notes.map((n) => n.id))} />;
}

function Bar({ visible }: { visible: readonly string[] }) {
  const t = useT();
  const ui = useUiController();
  const model = useSelectionModel();
  const { ids: selectedIds, offer, pins, inTrash, board } = model;
  const everything = allSelected(visible, selectedIds);
  const none = selectedIds.length === 0;

  const actions: { key: string; node: ReactNode }[] = [];
  const overflow: { key: string; icon: ReactNode; label: string; run(): void }[] = [];

  if (board) {
    overflow.push({ key: "stage", icon: <Columns3 />, label: t.moveToColumn, run: model.moveToStage });
  }
  if (!inTrash) {
    actions.push({
      key: "label",
      node: (
        <NoteLabelPicker noteIds={[...selectedIds]}>
          {/* A plain button: the picker's trigger needs a DOM element, which a tooltip root is not. */}
          <Button variant="ghost" size="icon" aria-label={t.labelSelected} title={t.addLabel} disabled={none}>
            <Tag />
          </Button>
        </NoteLabelPicker>
      ),
    });
  }
  overflow.push({ key: "copy", icon: <Copy />, label: t.copyToClipboard, run: model.copy });
  if (!inTrash) {
    if (offer.asNotes) {
      overflow.push({ key: "share", icon: <UserPlus />, label: t.share, run: model.share });
    }
    overflow.push(
      { key: "pin", icon: pins ? <Pin /> : <PinOff />, label: pins ? t.pinNotes : t.unpinNotes, run: model.setPinned },
      { key: "color", icon: <Palette />, label: t.changeColor, run: model.color },
    );
    if (offer.asNotes) {
      overflow.push({ key: "collection", icon: <FolderInput />, label: t.moveToCollection, run: model.moveToCollection });
    }
    overflow.push({ key: "workspace", icon: <ArrowRightLeft />, label: t.moveToWorkspace, run: model.moveToWorkspace });
  }
  if (model.assign) {
    overflow.splice(overflow.findIndex((a) => a.key === "share") + 1, 0, { key: "assign", icon: <UserCircle />, label: t.assign, run: model.assign });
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
          onClick={() => model.setArchived(archiving)}
        />
      ),
    });
  }
  if (offer.restore) {
    actions.push({ key: "restore", node: <IconButton label={t.restoreSelected} icon={<Undo2 />} disabled={none} onClick={model.restore} /> });
  }
  if (offer.trash) {
    actions.push({ key: "trash", node: <IconButton label={t.trashSelected} icon={<Trash2 className="text-error" />} disabled={none} onClick={model.trash} /> });
  }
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
        <IconButton label={t.cancelSelection} icon={<X />} onClick={model.done} />
      </DropIn>
      <motion.span
        className="min-w-0 flex-1 truncate pl-1 text-base font-semibold text-on-surface"
        initial={{ opacity: 0 }}
        animate={{ opacity: 1 }}
        transition={{ duration: DURATION.base / 1000, ease: EASE.standard }}
        aria-live="polite"
      >
        {none ? t.selectNotes : <CountLabel count={selectedIds.length} text={t.selectedCount(selectedIds.length)} />}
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
