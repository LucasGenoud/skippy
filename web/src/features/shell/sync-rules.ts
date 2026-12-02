import { L10n, type Messages } from "@/lib/i18n";
import type { SyncStatus } from "@/lib/store";

// The sync indicator's words (`SyncPill._describe`, the avatar menu, the sync
// sheet), decided in one place.

export type PillState = "synced" | "syncing" | "connecting" | "offline" | "error";

/** The design system's pill state for the store's status. */
export function pillState(status: SyncStatus): PillState {
  return status === "failed" ? "error" : status;
}

export interface SyncFacts {
  readonly status: SyncStatus;
  readonly pending: number;
  readonly issues: number;
  readonly cacheFailure: boolean;
}

export function issuesLabel(count: number, t: Messages = L10n.current): string {
  return t.changesNeedAttention(count);
}

/** The sheet's headline. */
export function syncSummary(facts: SyncFacts, t: Messages = L10n.current): { text: string; tone: "normal" | "error" } {
  if (facts.issues > 0) {
    return { text: issuesLabel(facts.issues, t), tone: "error" };
  }
  if (facts.cacheFailure) {
    return { text: t.offlineCopyFailed, tone: "error" };
  }
  if (facts.status === "offline") {
    return { text: t.offlineWillSync, tone: "normal" };
  }
  if (facts.pending === 0) {
    return { text: t.allChangesSaved, tone: "normal" };
  }
  return { text: t.pendingChanges(facts.pending), tone: "normal" };
}

/** The avatar menu's sync row. */
export function syncMenuLabel(facts: SyncFacts, t: Messages = L10n.current): string {
  if (facts.cacheFailure) {
    return t.offlineStorageAttention;
  }
  if (facts.issues > 0) {
    return issuesLabel(facts.issues, t);
  }
  return t.syncStatusLine(t.syncStatusName(facts.status));
}

/** The avatar's accessible name: who, and how sync stands. */
export function accountLabel(name: string, facts: SyncFacts, t: Messages = L10n.current): string {
  const who = name === "" ? t.settingsAccount : name;
  const how = facts.cacheFailure ? t.offlineStorageAttentionLower : facts.issues > 0 ? issuesLabel(facts.issues, t) : t.syncStatusName(facts.status);
  return `${who}, ${how}`;
}
