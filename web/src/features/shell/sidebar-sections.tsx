"use client";

import {
  Archive,
  Bell,
  Bookmark,
  FilledBookmark,
  FilledFolder,
  FilledTag,
  Folder,
  Layers,
  LayoutTemplate,
  Pencil,
  Tag,
  Trash2,
  type LucideIcon,
} from "@/lib/theme/material-icons";
import { Separator } from "@/components/ui/separator";
import { useT, type Messages } from "@/lib/i18n";
import {
  isWorkspaceWide,
  useActiveCollection,
  useCollections,
  useLabels,
  useNotesController,
  useSavedViews,
  useUiController,
  type Destination,
} from "@/lib/store";
import { labelIconFor } from "@/lib/theme/label-style";
import { useOpenDestination } from "./shell-actions";
import { useShellDialogs } from "./shell-dialogs";
import { SectionHeader, SidebarRow, WashSection } from "./sidebar-row";

interface SectionProps {
  readonly compact: boolean;
  readonly destination: Destination;
  readonly done: () => void;
  /** Runs [show] once the phone drawer is out of the way. */
  readonly after: (show: () => void) => void;
}

export function Collections({ compact, destination, done, after }: SectionProps) {
  const t = useT();
  const collections = useCollections();
  const active = useActiveCollection();
  const notes = useNotesController();
  const ui = useUiController();
  const dialogs = useShellDialogs();
  const open = useOpenDestination();

  const scoped = !isWorkspaceWide(destination);
  return (
    <WashSection selected={destination === "all" ? "all" : active && scoped ? active.id : null} rows={["all", ...collections.map((c) => c.id)].join(",")}>
      <SectionHeader label={t.collections} compact={compact} />
      {/* With a single collection it would only repeat that collection. */}
      {collections.length > 1 || destination === "all" ? (
        <SidebarRow
          rowKey="all"
          icon={Layers}
          label={t.allNotes}
          compact={compact}
          selected={destination === "all"}
          onClick={() => {
            open("all");
            done();
          }}
        />
      ) : null}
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
              const note = notes.noteById(id);
              // A template serves every collection, so it is filed in none by hand.
              if (note?.workspaceId === c.workspaceId && !note.isTemplate) {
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

export function Labels({ compact, destination, done, after }: SectionProps) {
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

export function SmartViews({ compact, destination, done, after }: SectionProps) {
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

const LIBRARY: readonly { destination: "reminders" | "templates" | "archive" | "trash"; icon: LucideIcon; label: (t: Messages) => string }[] = [
  { destination: "reminders", icon: Bell, label: (t) => t.settingsReminders },
  { destination: "templates", icon: LayoutTemplate, label: (t) => t.templates },
  { destination: "archive", icon: Archive, label: (t) => t.archive },
  { destination: "trash", icon: Trash2, label: (t) => t.trash },
];

export function LibraryRows({ compact, destination, done }: SectionProps) {
  const t = useT();
  const open = useOpenDestination();
  const notes = useNotesController();
  const ui = useUiController();
  // Filing into Archive or Trash, as the Flutter drawer does; Reminders and Templates take no drops.
  const fileInto = (target: "archive" | "trash", ids: readonly string[]): void => {
    for (const id of ids) {
      const note = notes.noteById(id);
      if (!note || note.trashed) {
        continue;
      }
      if (target === "archive") {
        if (!note.isTemplate) {
          notes.setArchived(id, true);
        }
      } else if (notes.canTrash(id)) {
        notes.moveToTrash(id);
      }
    }
    ui.clearSelection();
  };
  return (
    <WashSection selected={LIBRARY.find((entry) => entry.destination === destination)?.destination ?? null} rows="library">
      <SectionHeader label={t.library} compact={compact} />
      {LIBRARY.map((entry) => (
        <SidebarRow
          key={entry.destination}
          rowKey={entry.destination}
          icon={entry.icon}
          label={entry.label(t)}
          compact={compact}
          selected={destination === entry.destination}
          onNoteDrop={
            entry.destination === "archive" || entry.destination === "trash" ? (ids) => fileInto(entry.destination as "archive" | "trash", ids) : undefined
          }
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
export function SectionRule() {
  return <Separator className="mx-3 my-4 w-auto bg-hairline" />;
}
