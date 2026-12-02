import { L10n } from "@/lib/i18n";
import type { ChecklistItem } from "@/lib/models/note";
import { noteLinkToken } from "./note-links";

// The notes a just-created account opens on. Ported from
// `state/starter_notes.dart`. The words are in the app's language when the
// account is made; they are ordinary notes from then on.

/** Whether the signed-in account existed before this session. */
export type AccountOrigin = "existing" | "justCreated";

/**
 * Whether a just-created account gets only the starter notes, or also a
 * workspace filled with examples of every feature (`state/demo-workspace`).
 */
export type StarterContent = "welcome" | "demo";

export const starterWelcomeTitle = (): string => L10n.current.starterWelcomeTitle;
export const starterChecklistTitle = (): string => L10n.current.starterChecklistTitle;
export const starterGuideTitle = (): string => L10n.current.starterGuideTitle;
export const starterGuideBody = (): string => L10n.current.starterGuideBody;

/** Links to the other two starter notes, so `[[` is shown working. */
export function starterWelcomeBody(checklistId: string, guideId: string): string {
  const checklist = noteLinkToken(checklistId, starterChecklistTitle());
  const guide = noteLinkToken(guideId, starterGuideTitle());
  return L10n.current.starterWelcomeBody(checklist, guide);
}

/** [newId] supplies each row's id. */
export function starterChecklistItems(newId: () => string): ChecklistItem[] {
  const l10n = L10n.current;
  return [
    { id: newId(), text: l10n.starterItemTick, done: false, depth: 0 },
    { id: newId(), text: l10n.starterItemPlan, done: false, depth: 0 },
    { id: newId(), text: l10n.starterItemTrain, done: false, depth: 1 },
    { id: newId(), text: l10n.starterItemStay, done: false, depth: 1 },
  ];
}
