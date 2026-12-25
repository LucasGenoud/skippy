import { L10n } from "@/lib/i18n";
import { switchesAllow, type NoteCollection, type Workspace } from "@/lib/models/workspace";
import type { ChatScope } from "./chat-conversation";

// Which notes a chat turn reads, and how the screen says so (`state/chat_reach.dart`).
// Reading everywhere is the server's unscoped turn: it runs on the AI of the
// account's own default workspace, files new notes there, and skips
// workspaces whose owner switched chat off.

export type ChatReach = "collection" | "workspace" | "all";

export interface ChatPlaces {
  readonly workspaces: readonly Workspace[];
  readonly workspace: Workspace | null;
  readonly collection: NoteCollection | null;
}

/** The choices that mean something here, narrowest first. */
export function reachesIn(places: ChatPlaces): ChatReach[] {
  const reaches: ChatReach[] = [];
  // One collection is the whole workspace.
  if (places.collection && (places.workspace?.collections.length ?? 0) > 1) {
    reaches.push("collection");
  }
  reaches.push("workspace");
  if (places.workspaces.length > 1) {
    reaches.push("all");
  }
  return reaches;
}

/** The reach a turn really has: a choice that no longer applies falls back to the workspace. */
export const effectiveReach = (chosen: ChatReach, places: ChatPlaces): ChatReach => (reachesIn(places).includes(chosen) ? chosen : "workspace");

/** The workspace whose AI answers, and where new notes go. */
export const homeOf = (reach: ChatReach, places: ChatPlaces): Workspace | null =>
  reach === "all" ? (places.workspaces.find((w) => w.isDefault) ?? null) : places.workspace;

/** What to call [reach]: "Work › Recipes", "Work", "All workspaces". */
export function placeName(reach: ChatReach, places: ChatPlaces): string {
  const workspace = places.workspace?.name ?? L10n.current.chatThisWorkspace;
  switch (reach) {
    case "collection":
      return `${workspace} › ${places.collection?.name ?? ""}`;
    case "workspace":
      return workspace;
    case "all":
      return L10n.current.allWorkspaces;
  }
}

/** Where a note the chat writes lands. */
export function newNotesPlace(reach: ChatReach, places: ChatPlaces): string {
  if (reach === "all") {
    return homeOf(reach, places)?.name ?? "";
  }
  return placeName(places.collection ? "collection" : "workspace", places);
}

/** Workspaces reading everywhere leaves out, because their owner turned chat off. */
export const closedToChat = (workspaces: readonly Workspace[]): string[] => workspaces.filter((w) => !switchesAllow(w.ai.switches, "chat")).map((w) => w.name);

export function scopeOf(reach: ChatReach, places: ChatPlaces, readOnly: boolean): ChatScope {
  const everywhere = reach === "all";
  return {
    workspaceId: everywhere ? null : (places.workspace?.id ?? null),
    collectionId: everywhere ? null : (places.collection?.id ?? null),
    collectionOnly: reach === "collection",
    readOnly,
  };
}
