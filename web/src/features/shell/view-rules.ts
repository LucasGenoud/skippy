import { WIDE_MIN_WIDTH } from "@/hooks/use-media-query";
import { L10n, type Messages } from "@/lib/i18n";
import type { ViewSelection } from "@/lib/state/note-collection";

// What the open view is called and what it says when it is empty
// (`_viewTitle` and `_emptyState` in `home_screen.dart`).

interface ViewNames {
  readonly collection: string | null;
  readonly label: string | null;
  readonly smartView: string | null;
}

export function viewTitle(selection: ViewSelection, names: ViewNames, t: Messages = L10n.current): string {
  switch (selection.view) {
    case "notes":
    case "board":
      return names.collection ?? t.collections;
    case "all":
      return t.allNotes;
    case "reminders":
      return t.settingsReminders;
    case "templates":
      return t.templates;
    case "archive":
      return t.archive;
    case "trash":
      return t.trash;
    case "label":
      return names.label ?? "";
    case "smart":
      return names.smartView ?? t.smartView;
  }
}

export type EmptyIcon = "search" | "notes" | "board" | "reminders" | "templates" | "archive" | "trash" | "label" | "smart";

interface EmptyCopy {
  readonly icon: EmptyIcon;
  readonly message: string;
  /** A smart view is a query: the way out is to go look at the notes, not write one. */
  readonly action: "browse" | "create" | "createTemplate" | null;
  readonly mark: "icon" | "logo";
}

/** The empty state of [selection]; [searching] when the box holds a query. */
export function emptyCopy(selection: ViewSelection, searching: boolean, t: Messages = L10n.current): EmptyCopy {
  if (searching) {
    return { icon: "search", message: t.noMatchingNotes, action: null, mark: "icon" };
  }
  switch (selection.view) {
    case "notes":
    case "all":
      return { icon: "notes", message: t.emptyNotes, action: "create", mark: "logo" };
    case "board":
      return { icon: "board", message: t.emptyNotes, action: "create", mark: "icon" };
    case "reminders":
      return { icon: "reminders", message: t.emptyReminders, action: "create", mark: "icon" };
    case "templates":
      return { icon: "templates", message: t.emptyTemplates, action: "createTemplate", mark: "icon" };
    case "archive":
      return { icon: "archive", message: t.emptyArchive, action: "browse", mark: "icon" };
    case "trash":
      return { icon: "trash", message: t.emptyTrashView, action: "browse", mark: "icon" };
    case "label":
      return { icon: "label", message: t.emptyLabel, action: "create", mark: "icon" };
    case "smart":
      return { icon: "smart", message: t.emptySmartView, action: "browse", mark: "icon" };
  }
}

/**
 * Whether the view opens with the quick-add bar (`_showsQuickAdd`): a wide
 * grid you compose into (all notes, or a label), or a journal on a wide
 * window. Never while searching, never on a board. [width] is the content
 * area's.
 */
export function showsQuickAdd(selection: ViewSelection, layout: string | null, searching: boolean, width: number, wideWindow: boolean): boolean {
  if (searching) {
    return false;
  }
  const collectionView = selection.view === "notes" || selection.view === "label" || selection.view === "smart" || selection.view === "board";
  const shared = collectionView ? layout : null;
  if (shared === "board") {
    return false;
  }
  if (shared === "calendar") {
    return wideWindow;
  }
  return width >= WIDE_MIN_WIDTH && (selection.view === "notes" || selection.view === "label");
}

/** What "Share this view" publishes: the request, its name and what a reader can see. */
interface ViewLink {
  readonly request: {
    readonly target: "notes" | "board" | "label";
    readonly workspaceId?: string;
    readonly collectionId?: string | null;
    readonly labelId?: string;
  };
  readonly title: string;
  readonly scope: string;
}

interface ViewLinkContext {
  readonly workspace: { readonly id: string; readonly name: string; readonly owned: boolean } | null;
  readonly collection: { readonly id: string; readonly name: string } | null;
  readonly label: { readonly id: string; readonly name: string } | null;
}

/**
 * The link "Share this view" would publish, or null when the view is not
 * publishable (`_shareViewTarget`). Archive, trash, reminders, templates and
 * smart views stay private, and only the workspace's owner may publish its views.
 */
export function viewLink(selection: ViewSelection, { workspace, collection, label }: ViewLinkContext, t: Messages = L10n.current): ViewLink | null {
  if (!workspace?.owned) {
    return null;
  }
  const where = collection?.name ?? workspace.name;
  switch (selection.view) {
    case "notes":
      return {
        request: { target: "notes", workspaceId: workspace.id, collectionId: collection?.id ?? null },
        title: where,
        scope: t.publicScopeNotes(where),
      };
    case "board":
      return {
        request: { target: "board", workspaceId: workspace.id, collectionId: collection?.id ?? null },
        title: t.boardOf(where),
        scope: t.publicScopeBoard(where),
      };
    case "label":
      return label
        ? {
            request: { target: "label", labelId: label.id, collectionId: collection?.id ?? null },
            title: label.name,
            scope: t.publicScopeLabel(label.name),
          }
        : null;
    default:
      return null;
  }
}
