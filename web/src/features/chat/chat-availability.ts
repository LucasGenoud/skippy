import { L10n } from "@/lib/i18n";
import { switchesAllow, type WorkspaceAi } from "@/lib/models/workspace";

// Whether notes chat can run over a workspace (`HomeTopBar._chatAvailable`):
// it needs the server's retrieval, and the workspace to allow chat on a
// provider from its owner. The reason decides what the screen says instead.

export type ChatAvailability =
  /** Settings have not loaded yet: say nothing either way. */
  | "unknown"
  | "ready"
  /** The server has no semantic search to retrieve notes with. */
  | "noSearch"
  /** The workspace's owner switched AI or chat off. */
  | "switchedOff"
  /** Chat is on, but the owner has no AI provider. */
  | "noProvider";

export function chatAvailability(input: { settingsLoaded: boolean; semanticSearchCapable: boolean; ai: WorkspaceAi }): ChatAvailability {
  if (!input.settingsLoaded) {
    return "unknown";
  }
  if (!input.semanticSearchCapable) {
    return "noSearch";
  }
  if (!switchesAllow(input.ai.switches, "chat")) {
    return "switchedOff";
  }
  return input.ai.providerReady ? "ready" : "noProvider";
}

/** What to tell someone, by whether they own the workspace and can fix it. */
export function unavailableMessage(availability: ChatAvailability, role: "owner" | "member"): string | null {
  switch (availability) {
    case "noSearch":
      return L10n.current.chatNoSearch;
    case "switchedOff":
      return role === "owner" ? L10n.current.chatOffOwner : L10n.current.chatOffMember;
    case "noProvider":
      return role === "owner" ? L10n.current.chatNoProviderOwner : L10n.current.chatNoProviderMember;
    default:
      return null;
  }
}
