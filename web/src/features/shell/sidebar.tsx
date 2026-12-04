"use client";

import { useEffect, useLayoutEffect, useRef, useState, type ReactNode } from "react";
import { motion, useReducedMotion } from "motion/react";
import {
  Archive,
  Bell,
  Bookmark,
  FilledBookmark,
  FilledFolder,
  FilledPencil,
  FilledTag,
  Folder,
  Pencil,
  Tag,
  Trash2,
  type LucideIcon,
} from "@/lib/theme/material-icons";
import { cn } from "cn";
import { SectionLabel } from "@/components/common/section-label";
import { Separator } from "@/components/ui/separator";
import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip";
import { useT, type Messages } from "@/lib/i18n";
import {
  isWorkspaceWide,
  useActiveCollection,
  useCollections,
  useLabels,
  useNotesController,
  useSavedViews,
  useUi,
  useUiController,
  type Destination,
} from "@/lib/store";
import { NOTE_DROP_EVENT, type NoteDropDetail } from "@/features/notes/masonry";
import { labelColor, labelIconFor } from "@/lib/theme/label-style";
import { DURATION, EASE, prefersReducedMotion } from "@/lib/theme/motion";
import { useOpenDestination } from "./shell-actions";
import { useShellDialogs } from "./shell-dialogs";
import { WorkspaceMenu } from "./workspace-menu";

/** Docked widths, open and as an icon rail (`AppSidebar`). */
export const SIDEBAR_OPEN_PX = 268;
export const SIDEBAR_RAIL_PX = 72;

export type SidebarPlacement = "docked" | "drawer";

/**
 * The sidebar's contents: the workspace switcher, the open workspace's
 * collections, labels and smart views, and the library (reminders, archive,
 * trash). [onNavigate] closes the phone drawer once a row is chosen.
 */
export function SidebarContent({ compact, placement, onNavigate }: { compact: boolean; placement: SidebarPlacement; onNavigate?: () => void }) {
  const t = useT();
  const destination = useUi((s) => s.destination);
  const done = (): void => onNavigate?.();
  // A dialog or page opened from the phone drawer waits for the drawer to
  // finish closing, so the two surfaces never animate through each other.
  const after = (show: () => void): void => {
    if (placement !== "drawer") {
      show();
      return;
    }
    done();
    window.setTimeout(show, prefersReducedMotion() ? 0 : DURATION.slow);
  };

  return (
    <nav aria-label={t.mainMenu} className="flex flex-col py-3">
      <div className="px-3 pb-4">
        <WorkspaceMenu compact={compact} beforeAction={placement === "drawer" ? after : undefined} />
      </div>
      <Collections compact={compact} destination={destination} done={done} after={after} />
      <SectionRule />
      <Labels compact={compact} destination={destination} done={done} after={after} />
      <SectionRule />
      <SmartViews compact={compact} destination={destination} done={done} after={after} />
      <SectionRule />
      <LibraryRows compact={compact} destination={destination} done={done} after={after} />
    </nav>
  );
}

interface SectionProps {
  readonly compact: boolean;
  readonly destination: Destination;
  readonly done: () => void;
  /** Runs [show] once the phone drawer is out of the way. */
  readonly after: (show: () => void) => void;
}

function Collections({ compact, destination, done, after }: SectionProps) {
  const t = useT();
  const collections = useCollections();
  const active = useActiveCollection();
  const notes = useNotesController();
  const ui = useUiController();
  const dialogs = useShellDialogs();
  const open = useOpenDestination();

  const scoped = !isWorkspaceWide(destination);
  return (
    <WashSection selected={active && scoped ? active.id : null} rows={collections.map((c) => c.id).join(",")}>
      <SectionHeader label={t.collections} compact={compact} />
      {collections.map((c) => (
        <SidebarRow
          key={c.id}
          rowKey={c.id}
          icon={labelIconFor(c.icon, active?.id === c.id && scoped)}
          fallbackIcon={active?.id === c.id && scoped ? FilledFolder : Folder}
          hasCustomIcon={c.icon !== null}
          iconColor={c.color}
          label={c.name}
          compact={compact}
          selected={active?.id === c.id && scoped}
          onNoteDrop={(ids) => {
            for (const id of ids) {
              if (notes.noteById(id)?.workspaceId === c.workspaceId) {
                notes.restoreToCollection(id, c.id);
              }
            }
            ui.clearSelection();
          }}
          onClick={() => {
            open("notes", c.id);
            done();
          }}
        />
      ))}
      <SidebarRow
        icon={Pencil}
        label={t.manageCollections}
        compact={compact}
        tone="action"
        onClick={() => {
          after(() => dialogs.open({ type: "collections" }));
        }}
      />
    </WashSection>
  );
}

function Labels({ compact, destination, done, after }: SectionProps) {
  const t = useT();
  const labels = useLabels();
  const notes = useNotesController();
  const dialogs = useShellDialogs();
  const open = useOpenDestination();
  const current = typeof destination !== "string" && "label" in destination ? destination.label : null;

  return (
    <WashSection selected={current} rows={labels.map((l) => l.id).join(",")}>
      <SectionHeader label={t.labels} compact={compact} />
      {labels.map((label) => (
        <SidebarRow
          key={label.id}
          rowKey={label.id}
          icon={labelIconFor(label.icon, current === label.id)}
          fallbackIcon={current === label.id ? FilledTag : Tag}
          iconColor={label.color}
          hasCustomIcon={label.icon !== null}
          label={label.name}
          compact={compact}
          selected={current === label.id}
          onNoteDrop={(ids) => {
            for (const id of ids) {
              const note = notes.noteById(id);
              if (note && !note.trashed && note.workspaceId === notes.activeWorkspaceId) {
                notes.addLabelToNote(id, label.id);
              }
            }
          }}
          onClick={() => {
            open(current === label.id ? "notes" : { label: label.id });
            done();
          }}
        />
      ))}
      <SidebarRow
        icon={Pencil}
        label={labels.length === 0 ? t.createLabels : t.manageLabels}
        compact={compact}
        tone="action"
        onClick={() => {
          after(() => dialogs.open({ type: "labels" }));
        }}
      />
    </WashSection>
  );
}

function SmartViews({ compact, destination, done, after }: SectionProps) {
  const t = useT();
  const views = useSavedViews();
  const dialogs = useShellDialogs();
  const open = useOpenDestination();
  const current = typeof destination !== "string" && "smartView" in destination ? destination.smartView : null;

  return (
    <WashSection selected={current} rows={views.map((v) => v.id).join(",")}>
      <SectionHeader label={t.smartViews} compact={compact} />
      {views.map((view) => (
        <SidebarRow
          key={view.id}
          rowKey={view.id}
          icon={view.icon === null ? (current === view.id ? FilledBookmark : Bookmark) : labelIconFor(view.icon, current === view.id)}
          iconColor={view.color}
          hasCustomIcon
          label={view.name}
          compact={compact}
          selected={current === view.id}
          onClick={() => {
            open(current === view.id ? "notes" : { smartView: view.id });
            done();
          }}
        />
      ))}
      <SidebarRow
        icon={Pencil}
        label={views.length === 0 ? t.createSmartView : t.manageSmartViews}
        compact={compact}
        tone="action"
        onClick={() => {
          after(() => dialogs.open(views.length === 0 ? { type: "savedView", savedViewId: null } : { type: "smartViews" }));
        }}
      />
    </WashSection>
  );
}

const LIBRARY: readonly { destination: "reminders" | "archive" | "trash"; icon: LucideIcon; label: (t: Messages) => string }[] = [
  { destination: "reminders", icon: Bell, label: (t) => t.settingsReminders },
  { destination: "archive", icon: Archive, label: (t) => t.archive },
  { destination: "trash", icon: Trash2, label: (t) => t.trash },
];

function LibraryRows({ compact, destination, done }: SectionProps) {
  const t = useT();
  const open = useOpenDestination();
  const notes = useNotesController();
  const ui = useUiController();
  // Filing into Archive or Trash, as the Flutter drawer does; Reminders takes no drops.
  const fileInto = (target: "archive" | "trash", ids: readonly string[]): void => {
    for (const id of ids) {
      if (notes.noteById(id)?.trashed ?? true) {
        continue;
      }
      if (target === "archive") {
        notes.setArchived(id, true);
      } else if (notes.canTrash(id)) {
        notes.moveToTrash(id);
      }
    }
    ui.clearSelection();
  };
  return (
    <WashSection selected={typeof destination === "string" && destination !== "notes" ? destination : null} rows="library">
      <SectionHeader label={t.library} compact={compact} />
      {LIBRARY.map((entry) => (
        <SidebarRow
          key={entry.destination}
          rowKey={entry.destination}
          icon={entry.icon}
          label={entry.label(t)}
          compact={compact}
          selected={destination === entry.destination}
          onNoteDrop={entry.destination === "reminders" ? undefined : (ids) => fileInto(entry.destination as "archive" | "trash", ids)}
          dropTone={entry.destination === "trash" ? "danger" : "default"}
          onClick={() => {
            open(entry.destination);
            done();
          }}
        />
      ))}
    </WashSection>
  );
}

/** The rule between two sections: one height for every gap, inset like a row's highlight. */
function SectionRule() {
  return <Separator className="mx-3 my-4 w-auto bg-hairline" />;
}

/** How a section's wash sits: where, whether it shows, and whether it got there by sliding. */
interface Wash {
  readonly top: number;
  readonly height: number;
  readonly shown: boolean;
  readonly slides: boolean;
}

/** [next] for a section whose selected row measured [row], given the wash it had. */
export function nextWash(was: Wash | null, row: { top: number; height: number } | null): Wash | null {
  if (row === null) {
    return was === null || !was.shown ? was : { ...was, shown: false, slides: false };
  }
  // Slide only from a row that was showing; appearing fresh, it lands.
  const next = { top: row.top, height: row.height, shown: true, slides: was?.shown ?? false };
  if (was && was.top === next.top && was.height === next.height && was.shown) {
    return was;
  }
  return next;
}

/**
 * A sidebar section with its own selection wash (`_SlidingHighlight`): a new
 * selection inside the section slides the wash from the old row to the new
 * one, and a section losing its selection fades its wash where it stands.
 * Rows are found by `data-row-key` after layout.
 */
function WashSection({
  selected,
  rows,
  children,
}: {
  selected: string | null;
  /** The section's row keys, in order: a change moves the wash. */ rows: string;
  children: ReactNode;
}) {
  const root = useRef<HTMLElement | null>(null);
  const [wash, setWash] = useState<Wash | null>(null);
  const reduced = useReducedMotion();

  // After the rows change too, so a row added above the selection moves the wash.
  useLayoutEffect(() => {
    const element = root.current;
    if (!element) {
      return;
    }
    const row = selected === null ? undefined : Array.from(element.querySelectorAll<HTMLElement>("[data-row-key]")).find((n) => n.dataset.rowKey === selected);
    const measured = row ? { top: row.offsetTop, height: row.offsetHeight } : null;
    setWash((was) => nextWash(was, measured));
  }, [selected, rows]);

  const slide = wash?.slides && !reduced ? { duration: DURATION.base / 1000, ease: EASE.emphasized } : { duration: 0 };
  return (
    <section ref={root} className="relative">
      {wash ? (
        <motion.span
          aria-hidden
          data-sidebar-selection={wash.shown ? "" : undefined}
          className="pointer-events-none absolute inset-x-3 top-0 rounded-sm bg-secondary-container"
          initial={{ y: wash.top, height: wash.height, opacity: 0 }}
          animate={{ y: wash.top, height: wash.height, opacity: wash.shown ? 1 : 0 }}
          transition={{ y: slide, height: slide, opacity: reduced ? { duration: 0 } : { duration: DURATION.fast / 1000, ease: EASE.standard } }}
        />
      ) : null}
      {children}
    </section>
  );
}

function SectionHeader({ label, compact }: { label: string; compact: boolean }) {
  return (
    <div
      aria-hidden={compact || undefined}
      className={cn("flex h-7 items-center px-7 transition-opacity duration-250 ease-standard", compact ? "opacity-0" : "opacity-100")}
    >
      <SectionLabel className="truncate px-0">{label}</SectionLabel>
    </div>
  );
}

/**
 * One sidebar entry. Its section draws the selection wash under it; a rail
 * shows only the icon, with the name in a tooltip.
 */
function SidebarRow({
  rowKey,
  icon: Icon,
  fallbackIcon,
  hasCustomIcon = false,
  iconColor,
  label,
  compact,
  selected = false,
  tone = "default",
  onClick,
  onNoteDrop,
  dropTone = "default",
}: {
  /** Finds the row for its section's wash. */
  rowKey?: string;
  icon: LucideIcon;
  /** Shown when the entity has no icon of its own. */
  fallbackIcon?: LucideIcon;
  hasCustomIcon?: boolean;
  iconColor?: string | null;
  label: string;
  compact: boolean;
  selected?: boolean;
  /** "action" rows (create, manage) read quieter than destinations. */
  tone?: "default" | "action";
  onClick(): void;
  /** Makes the row a target for cards dragged out of the grid. */
  onNoteDrop?: (noteIds: readonly string[]) => void;
  /** Trash highlights a hovered drop in the error colour. */
  dropTone?: "default" | "danger";
}) {
  const dropRef = useNoteDropTarget(onNoteDrop);
  const Glyph = tone === "action" && selected ? FilledPencil : hasCustomIcon || !fallbackIcon ? Icon : fallbackIcon;
  const tint = labelColor(iconColor);
  const row: ReactNode = (
    <div
      ref={dropRef}
      data-note-drop={onNoteDrop ? "" : undefined}
      data-row-key={rowKey}
      className={cn(
        // 34px rows for a pointer, a 44px target for a finger (`_SidebarItem`),
        // 2px apart. The drop fill and its border fade rather than snap.
        "group/row relative mx-3 my-0.5 flex h-8.5 items-center rounded-sm ring-[1.5px] ring-transparent transition-[background-color,box-shadow,color] duration-150 ease-standard [@media(hover:none)_and_(pointer:coarse)]:h-11",
        !selected && "hover:bg-hover",
        dropTone === "danger"
          ? "data-[drop-hover]:bg-error-container data-[drop-hover]:ring-error"
          : "data-[drop-hover]:bg-primary-container data-[drop-hover]:ring-primary",
      )}
    >
      <button
        type="button"
        onClick={onClick}
        aria-current={selected ? "page" : undefined}
        aria-label={compact ? label : undefined}
        className={cn(
          "relative flex h-full min-w-0 flex-1 items-center gap-1 rounded-sm text-left text-sm outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50",
          tone === "action" ? "text-on-surface-variant/72" : selected ? "font-medium text-on-secondary-container" : "text-on-surface",
          dropTone === "danger" ? "group-data-[drop-hover]/row:text-on-error-container" : "group-data-[drop-hover]/row:text-on-primary-container",
        )}
      >
        {/* The icon keeps a 48px column, the collapsed rail's width, open or not. */}
        <span className="flex w-12 shrink-0 justify-center">
          <Glyph
            aria-hidden
            className={cn(
              "size-5 transition-colors duration-150 ease-standard",
              tone === "action" ? "text-on-surface-variant/72" : tint ? undefined : selected ? "text-on-secondary-container" : "text-on-surface-variant",
              // A drop target keeps its highlight legible over a label's own colour.
              dropTone === "danger" ? "group-data-[drop-hover]/row:text-on-error-container!" : "group-data-[drop-hover]/row:text-on-primary-container!",
            )}
            style={tint && tone !== "action" ? { color: tint } : undefined}
          />
        </span>
        <span className={cn("truncate pr-2 transition-opacity duration-150 ease-standard", compact ? "opacity-0" : "opacity-100")}>{label}</span>
      </button>
    </div>
  );

  if (!compact) {
    return row;
  }
  return (
    <Tooltip>
      <TooltipTrigger asChild>{row}</TooltipTrigger>
      <TooltipContent side="right">{label}</TooltipContent>
    </Tooltip>
  );
}

/** Listens for the grid's `skippy:note-drop` on the row while [onDrop] is set. */
function useNoteDropTarget(onDrop: ((noteIds: readonly string[]) => void) | undefined) {
  const latest = useRef(onDrop);
  useEffect(() => {
    latest.current = onDrop;
  });
  const [node, setNode] = useState<HTMLDivElement | null>(null);
  const enabled = onDrop !== undefined;
  useEffect(() => {
    if (!node || !enabled) {
      return;
    }
    const listener = (event: Event): void => {
      const detail = (event as CustomEvent<NoteDropDetail>).detail;
      latest.current?.(detail.noteIds);
    };
    node.addEventListener(NOTE_DROP_EVENT, listener);
    return () => node.removeEventListener(NOTE_DROP_EVENT, listener);
  }, [node, enabled]);
  return setNode;
}
