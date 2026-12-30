"use client";

import { useEffect, useRef, useState, type ComponentProps, type ReactNode } from "react";
import { AnimatePresence, motion, useReducedMotion } from "motion/react";
import { cn } from "cn";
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
import { MenuLabel } from "@/components/common/menu-label";
import { setToastBottomClearance } from "@/components/ui/sonner";
import { RollingCount } from "@/components/common/rolling-count";
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";
import { Popover, PopoverAnchor, PopoverContent, PopoverTrigger } from "@/components/ui/popover";
import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip";
import { NoteLabelPicker } from "@/features/editor/label-picker";
import { AssigneeChoices } from "@/features/notes/assignee";
import { MoveToStageChoices, moveToStageTitle } from "@/features/board/move-to-stage-dialog";
import { useT } from "@/lib/i18n";
import { useBoard, useUi, useUiController, useVisibleNoteIds } from "@/lib/store";
import { TRANSITION, transitionFor } from "@/lib/theme/motion";
import { useTitledBar } from "./responsive";
import { allSelected } from "./selection-rules";
import { BulkColorChoices, BulkShareForm, MoveToCollectionChoices, MoveToWorkspaceChoices, useShareTitle } from "./bulk-dialogs";
import { useBoardOpen, useSelectionModel } from "./selection-model";

// The desktop's selection controls (`SelectionPill` in Flutter): a dark bar
// floating over the bottom of the notes while any are selected, so the
// actions sit next to the cards rather than across the window in the top bar.
//
//   [x] [3 of 12 ✓✓] | [column] [label] [colour] [pin] [archive] [⋮] | [trash]
//
// The accent chip is the count and the select-all toggle at once. It is the
// pill's one coloured element, the same accent as the selected cards' ring.
//
// A picker a button opens hangs over that button, as the "more" menu does,
// rather than in the middle of the window.

/** How far the pill rises into place, and sinks away. */
const RISE_PX = 16;

/** The pill's height and a gap: what a toast shown meanwhile rises over. */
const TOAST_CLEARANCE_PX = 76;

/** Shows the pill while notes are selected on a wide window. */
export function SelectionPillHost() {
  const titled = useTitledBar();
  const selecting = useUi((s) => s.selectedIds.length > 0) && titled;
  const reduced = useReducedMotion();
  useEffect(() => {
    if (!selecting) {
      return;
    }
    setToastBottomClearance(TOAST_CLEARANCE_PX);
    return () => setToastBottomClearance(0);
  }, [selecting]);
  return (
    // A container: a notes area too narrow for the captions drops them (PillButton).
    <div className="@container pointer-events-none absolute inset-x-0 bottom-[calc(1rem+env(safe-area-inset-bottom))] z-20 flex justify-center px-4">
      <AnimatePresence>
        {selecting ? (
          <motion.div
            key="pill"
            className="pointer-events-auto"
            initial={{ opacity: 0, y: RISE_PX }}
            animate={{ opacity: 1, y: 0, transition: transitionFor(TRANSITION.base, reduced) }}
            exit={{ opacity: 0, y: RISE_PX, transition: transitionFor(TRANSITION.leave, reduced) }}
          >
            <SelectionPill />
          </motion.div>
        ) : null}
      </AnimatePresence>
    </div>
  );
}

function SelectionPill() {
  const board = useBoardOpen();
  return board ? <BoardPill /> : <GridPill />;
}

function GridPill() {
  const { pinned, others } = useVisibleNoteIds();
  return <Pill visible={[...pinned, ...others]} />;
}

function BoardPill() {
  const board = useBoard();
  return <Pill visible={board.columns.flatMap((c) => c.notes.map((n) => n.id))} />;
}

/** A picker opened from the "more" menu, hung over its button. */
type MorePanel = "share" | "assign" | "collection" | "workspace";

interface MenuAction {
  readonly key: string;
  readonly icon: ReactNode;
  readonly label: string;
  /** The word under its icon when it stands alone in the pill. */
  readonly caption: string;
  run(): void;
  /** Opens this picker over the button instead of running [run]. */
  readonly panel?: MorePanel;
}

function Pill({ visible }: { visible: readonly string[] }) {
  const t = useT();
  const ui = useUiController();
  const model = useSelectionModel();
  const { ids, offer, pins, inTrash, board } = model;
  const everything = allSelected(visible, ids);
  const [panel, setPanel] = useState<MorePanel | null>(null);
  const shareTitle = useShareTitle(ids);
  // The picker a menu item asked for, opened only once the menu has closed:
  // opening it alongside the closing menu lets the menu's dismissal take it
  // down too, and its focus return pull focus off the picker.
  const pendingPanel = useRef<MorePanel | null>(null);
  const finish = (): void => {
    setPanel(null);
    model.done();
  };

  // The rarer actions; one alone is shown inline rather than behind a menu.
  const more: MenuAction[] = [{ key: "copy", icon: <Copy />, label: t.copyToClipboard, caption: t.copy, run: model.copy }];
  if (offer.asNotes) {
    more.push(
      { key: "share", icon: <UserPlus />, label: t.share, caption: t.share, run: model.share, panel: "share" },
      ...(model.assign
        ? [{ key: "assign", icon: <UserCircle />, label: t.assign, caption: t.assign, run: model.assign, panel: "assign" } satisfies MenuAction]
        : []),
      { key: "collection", icon: <FolderInput />, label: t.moveToCollection, caption: t.moveToCollection, run: model.moveToCollection, panel: "collection" },
    );
  }
  if (!inTrash) {
    more.push({
      key: "workspace",
      icon: <ArrowRightLeft />,
      label: t.moveToWorkspace,
      caption: t.moveToWorkspace,
      run: model.moveToWorkspace,
      panel: "workspace",
    });
  }
  const [onlyMore] = more;

  return (
    <div
      role="toolbar"
      aria-label={t.selectedCount(ids.length)}
      className={cn(
        "flex items-center gap-1 rounded-xl p-1.5 shadow-raised @max-[37.5rem]:gap-0.5 @max-[37.5rem]:rounded-lg @max-[37.5rem]:p-1",
        "bg-inverse-surface text-inverse-on-surface",
        // Dark mode keeps the pill dark: an inverted light bar would glare over the canvas.
        "dark:border dark:border-outline/50 dark:bg-surface-container-highest dark:text-on-surface",
      )}
    >
      <PillButton label={t.cancelSelection} caption={t.cancel} onClick={model.done}>
        <X />
      </PillButton>
      <CountChip count={ids.length} total={visible.length} everything={everything} onToggle={() => ui.toggleSelectAll(visible)} />
      <Divider />
      {board ? (
        <PillPicker label={t.moveSelectedToColumn} caption={t.column} icon={<Columns3 />} title={moveToStageTitle(ids)}>
          {(close) => (
            <MoveToStageChoices
              noteIds={ids}
              onDone={() => {
                close();
                model.done();
              }}
            />
          )}
        </PillPicker>
      ) : null}
      {inTrash ? null : (
        <NoteLabelPicker noteIds={[...ids]}>
          <PillButton label={t.labelSelected} caption={t.labels}>
            <Tag />
          </PillButton>
        </NoteLabelPicker>
      )}
      {inTrash ? null : (
        <>
          <PillPicker label={t.colorSelected} caption={t.color} icon={<Palette />} title={t.noteBackground} body="wide">
            {() => <BulkColorChoices noteIds={ids} />}
          </PillPicker>
          <PillButton label={pins ? t.pinSelected : t.unpinSelected} caption={pins ? t.pin : t.unpin} onClick={model.setPinned}>
            <Swap id={pins ? "pin" : "unpin"}>{pins ? <Pin /> : <PinOff />}</Swap>
          </PillButton>
        </>
      )}
      {offer.archive ? (
        <PillButton
          label={offer.archive === "archive" ? t.archiveSelected : t.unarchiveSelected}
          caption={offer.archive === "archive" ? t.archiveAction : t.unarchive}
          onClick={() => model.setArchived(offer.archive === "archive")}
        >
          {offer.archive === "archive" ? <Archive /> : <ArchiveRestore />}
        </PillButton>
      ) : null}
      {offer.restore ? (
        <PillButton label={t.restoreSelected} caption={t.restore} onClick={model.restore}>
          <Undo2 />
        </PillButton>
      ) : null}
      {more.length === 1 && onlyMore ? (
        <PillButton label={onlyMore.label} caption={onlyMore.caption} onClick={onlyMore.run}>
          {onlyMore.icon}
        </PillButton>
      ) : (
        <Popover open={panel !== null} onOpenChange={(open) => (open ? undefined : setPanel(null))}>
          <DropdownMenu>
            <PopoverAnchor asChild>
              <DropdownMenuTrigger asChild>
                <PillButton label={t.moreSelectionActions} caption={t.more}>
                  <EllipsisVertical />
                </PillButton>
              </DropdownMenuTrigger>
            </PopoverAnchor>
            <DropdownMenuContent
              side="top"
              align="end"
              sideOffset={8}
              onCloseAutoFocus={(event) => {
                const next = pendingPanel.current;
                if (next) {
                  event.preventDefault();
                  pendingPanel.current = null;
                  setPanel(next);
                }
              }}
            >
              {more.map((item) => (
                <DropdownMenuItem
                  key={item.key}
                  onSelect={() => {
                    if (!item.panel) {
                      item.run();
                      return;
                    }
                    pendingPanel.current = item.panel;
                  }}
                >
                  {item.icon}
                  <MenuLabel label={item.label} />
                </DropdownMenuItem>
              ))}
            </DropdownMenuContent>
          </DropdownMenu>
          {panel === "share" ? (
            <PanelContent title={shareTitle} body="wide">
              <BulkShareForm noteIds={ids} onDone={() => setPanel(null)} />
            </PanelContent>
          ) : panel === "assign" ? (
            <PanelContent title={t.assignTo}>
              <AssigneeChoices noteIds={ids} onDone={() => setPanel(null)} />
            </PanelContent>
          ) : panel === "collection" ? (
            <PanelContent title={t.moveToCollection}>
              <MoveToCollectionChoices noteIds={ids} onDone={finish} />
            </PanelContent>
          ) : panel === "workspace" ? (
            <PanelContent title={t.moveToWorkspace}>
              <MoveToWorkspaceChoices noteIds={ids} onDone={finish} />
            </PanelContent>
          ) : null}
        </Popover>
      )}
      {offer.trash ? (
        <>
          <Divider />
          <PillButton label={t.trashSelected} caption={t.trash} onClick={model.trash} tone="danger">
            <Trash2 />
          </PillButton>
        </>
      ) : null}
    </div>
  );
}

/** A pill button whose picker hangs over it; [children] gets a function that closes it. */
function PillPicker({
  label,
  caption,
  icon,
  title,
  body = "list",
  children,
}: {
  label: string;
  caption: string;
  icon: ReactNode;
  title: string;
  body?: PanelBody;
  children(close: () => void): ReactNode;
}) {
  const [open, setOpen] = useState(false);
  return (
    <Popover open={open} onOpenChange={setOpen}>
      <PopoverTrigger asChild>
        <PillButton label={label} caption={caption}>
          {icon}
        </PillButton>
      </PopoverTrigger>
      {open ? (
        <PanelContent title={title} body={body}>
          {children(() => setOpen(false))}
        </PanelContent>
      ) : null}
    </Popover>
  );
}

/**
 * What a picker holds: rows, whose own padding lines their text up with the
 * title, or a wide grid (the colour swatches) set on the title's edge.
 */
type PanelBody = "list" | "wide";

/** A picker's surface over the pill: its title, then its choices. */
function PanelContent({ title, body = "list", children }: { title: string; body?: PanelBody; children: ReactNode }) {
  return (
    <PopoverContent
      side="top"
      align="center"
      sideOffset={8}
      collisionPadding={8}
      aria-label={title}
      tabIndex={-1}
      className={cn("flex flex-col p-0", body === "wide" ? "w-[25rem]" : "w-80")}
      // A form's field takes focus. Otherwise the surface does, not its first
      // choice, whose tooltip would pop open with it; Tab walks into them.
      onOpenAutoFocus={(event) => {
        event.preventDefault();
        const surface = event.currentTarget as HTMLElement;
        (surface.querySelector<HTMLInputElement>("input:not([disabled])") ?? surface).focus();
      }}
    >
      <p className="truncate px-3 pt-3 pb-1 text-base font-semibold text-on-surface">{title}</p>
      <div
        className={cn(
          "max-h-[min(26rem,calc(var(--radix-popover-content-available-height)-3rem))] overflow-y-auto",
          body === "wide" ? "px-3 pb-3" : "px-1.5 pb-1.5",
        )}
      >
        {children}
      </div>
    </PopoverContent>
  );
}

/**
 * "3 of 12" in the accent, which is also select all: picking it takes in every
 * note in view, and once all are in, lets them all go.
 */
function CountChip({ count, total, everything, onToggle }: { count: number; total: number; everything: boolean; onToggle(): void }) {
  const t = useT();
  const label = everything ? t.deselectAll : t.selectAll;
  const text = t.selectedOfTotal(count, total);
  const at = text.indexOf(String(count));
  return (
    <Tooltip>
      <TooltipTrigger asChild>
        <button
          type="button"
          aria-label={`${text}, ${label}`}
          onClick={onToggle}
          className={cn(
            "mx-1 inline-flex h-10 shrink-0 items-center gap-2 rounded-md pr-2.5 pl-3.5 @max-[37.5rem]:h-7 @max-[37.5rem]:gap-1.5 @max-[37.5rem]:rounded-sm @max-[37.5rem]:pr-1.5 @max-[37.5rem]:pl-2.5 @max-[37.5rem]:text-sm bg-primary-container text-base font-semibold text-on-primary-container tabular-nums outline-none",
            "transition-[filter] duration-150 ease-standard hover:brightness-95 active:brightness-90 focus-visible:ring-[3px] focus-visible:ring-ring/50",
          )}
        >
          <span aria-live="polite">
            {at < 0 ? (
              text
            ) : (
              <>
                {text.slice(0, at)}
                <RollingCount count={count} />
                <span className="font-normal opacity-75">{text.slice(at + String(count).length)}</span>
              </>
            )}
          </span>
          <Swap id={everything ? "none" : "all"}>{everything ? <SquareDashed className="size-[18px]" /> : <CheckCheck className="size-[18px]" />}</Swap>
        </button>
      </TooltipTrigger>
      <TooltipContent side="top">{label}</TooltipContent>
    </Tooltip>
  );
}

/**
 * A button on the dark pill: its icon over a short caption, while the full
 * action is its accessible name and tooltip. Its props reach the button itself, so a
 * popover or menu trigger can wrap it with `asChild`.
 */
function PillButton({
  label,
  caption,
  tone,
  children,
  ...props
}: Omit<ComponentProps<"button">, "aria-label"> & { label: string; caption: string; tone?: "danger" }) {
  return (
    <Tooltip>
      <TooltipTrigger asChild>
        <button
          type="button"
          aria-label={label}
          {...props}
          className={cn(
            "inline-flex h-13 min-w-14 shrink-0 flex-col items-center justify-center gap-1 rounded-md px-2 outline-none [&_svg:not([class*='size-'])]:size-5",
            // In a notes area under 37.5rem (600px) the captions go and the buttons turn square.
            "@max-[37.5rem]:size-8 @max-[37.5rem]:min-w-8 @max-[37.5rem]:rounded-sm @max-[37.5rem]:px-0 @max-[37.5rem]:[&_svg:not([class*='size-'])]:size-[18px]",
            "transition-colors duration-150 ease-standard focus-visible:ring-[3px] focus-visible:ring-ring/50",
            "hover:bg-inverse-on-surface/12 active:bg-inverse-on-surface/20 data-[state=open]:bg-inverse-on-surface/12",
            "dark:hover:bg-hover dark:active:bg-pressed dark:data-[state=open]:bg-hover",
            tone === "danger" ? "text-error-container dark:text-error" : "text-inverse-on-surface/80 dark:text-on-surface-variant",
          )}
        >
          {children}
          <span aria-hidden className="text-2xs leading-none font-medium whitespace-nowrap @max-[37.5rem]:hidden">
            {caption}
          </span>
        </button>
      </TooltipTrigger>
      <TooltipContent side="top">{label}</TooltipContent>
    </Tooltip>
  );
}

function Divider() {
  return <span aria-hidden className="mx-1 h-9 w-px shrink-0 @max-[37.5rem]:h-5 bg-inverse-on-surface/20 dark:bg-outline-variant" />;
}

/** An icon that pops between two states of one control. */
function Swap({ id, children }: { id: string; children: ReactNode }) {
  const reduced = useReducedMotion();
  return (
    <span className="relative inline-flex">
      <AnimatePresence initial={false} mode="popLayout">
        <motion.span
          key={id}
          className="inline-flex"
          initial={{ opacity: 0, scale: 0.6 }}
          animate={{ opacity: 1, scale: 1 }}
          exit={{ opacity: 0, scale: 0.6 }}
          transition={transitionFor(TRANSITION.fast, reduced)}
        >
          {children}
        </motion.span>
      </AnimatePresence>
    </span>
  );
}
