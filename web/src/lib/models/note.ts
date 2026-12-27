import { L10n } from "@/lib/i18n";
import { asArray, asObject, bool, clamp, num, optNum, optStr, parseDate, str, strings, type JsonObject } from "@/lib/util/json";

import { attachmentToJson, isAudioAttachment, parseAttachment, type Attachment } from "./attachment";
import { reminderAtToWire, reminderRepeatFromWire, type ReminderRepeat } from "./reminder-repeat";
import { parseUserRef, userRefToJson, type UserRef } from "./user";

export * from "./attachment";
export * from "./label";
export * from "./rewrite-task";
export * from "./stage";
export * from "./user";

// Domain types for notes and their parts, with the wire parsers and
// serializers. Ported from `app/lib/models/note.dart`; the wire semantics
// (omitted vs null, clamps, fallbacks) are kept exactly.

/**
 * `drawing` keeps its strokes and `tracker` its day log in `content`, encoded
 * by `state/drawing` and `state/tracker` (see [holdsData]).
 */
export const NOTE_KINDS = ["text", "checklist", "markdown", "audio", "drawing", "tracker"] as const;
export type NoteKind = (typeof NOTE_KINDS)[number];

/** Unknown kinds read as text, as in Dart. */
export function noteKindFromWire(value: unknown): NoteKind {
  return NOTE_KINDS.find((k) => k === value) ?? "text";
}

/**
 * Whether a kind's `content` is data it encodes rather than text, so it is
 * never searched, exported, rewritten or converted as words.
 */
export const holdsData = (kind: NoteKind): boolean => kind === "drawing" || kind === "tracker";

const PATTERN_IDS = [
  "none",
  "dots",
  "grid",
  "lines",
  "diagonal",
  "checks",
  "airplanes",
  "cars",
  "notes",
  "ideas",
  "hearts",
  "stars",
  "coffee",
  "leaves",
  "weather",
  "music",
  "paws",
  "space",
  "sea",
  "food",
] as const;
export type NotePattern = (typeof PATTERN_IDS)[number];

/** The texture drawn under a note, chosen beside its colour. `label` is in the shown language. */
export const NOTE_PATTERNS: readonly { readonly id: NotePattern; readonly label: string }[] = PATTERN_IDS.map((id) => ({
  id,
  get label() {
    return L10n.current.patternName(id);
  },
}));

/** An unknown value, from a newer client, draws plain rather than failing. */
export function notePatternFromWire(value: unknown): NotePattern {
  return NOTE_PATTERNS.find((p) => p.id === value)?.id ?? "none";
}

/** Deepest a checklist row may be nested (three levels). Mirrors the backend. */
export const MAX_ITEM_DEPTH = 2;

export interface ChecklistItem {
  readonly id: string;
  readonly text: string;
  readonly done: boolean;
  /** Nesting level, 0 for a top-level task. */
  readonly depth: number;
}

export function parseChecklistItem(json: unknown): ChecklistItem {
  const map = asObject(json) ?? {};
  return {
    id: str(map.id),
    text: str(map.text),
    done: bool(map.done),
    // Absent for a row written before subtasks existed, which is what it was.
    depth: clamp(Math.trunc(num(map.depth)), 0, MAX_ITEM_DEPTH),
  };
}

export function checklistItemToJson(item: ChecklistItem): JsonObject {
  const json: JsonObject = { id: item.id, text: item.text, done: item.done };
  // Omitted at the top level, matching the server.
  if (item.depth > 0) {
    json.depth = item.depth;
  }
  return json;
}

export function itemsToJson(items: readonly ChecklistItem[]): JsonObject[] {
  return items.map(checklistItemToJson);
}

/** A reminder on one checklist item. Lives beside the items, never inside. */
export interface ItemReminder {
  readonly itemId: string;
  readonly at: Date;
  readonly repeat: ReminderRepeat | null;
}

export function parseItemReminder(json: unknown): ItemReminder | null {
  const map = asObject(json);
  if (!map) {
    return null;
  }
  const itemId = str(map.item_id).trim();
  const at = parseDate(map.reminder_at);
  if (!itemId || !at) {
    return null;
  }
  return { itemId, at, repeat: reminderRepeatFromWire(map.reminder_repeat) };
}

export function itemReminderToJson(reminder: ItemReminder): JsonObject {
  return {
    item_id: reminder.itemId,
    reminder_at: reminderAtToWire(reminder.at, reminder.repeat),
    reminder_repeat: reminder.repeat,
  };
}

function parseItemReminders(json: unknown): Record<string, ItemReminder> {
  const parsed: Record<string, ItemReminder> = {};
  for (const entry of asArray(json)) {
    const reminder = parseItemReminder(entry);
    if (reminder) {
      parsed[reminder.itemId] = reminder;
    }
  }
  return parsed;
}

export function itemRemindersToJson(reminders: Readonly<Record<string, ItemReminder>>): JsonObject[] {
  return Object.values(reminders).map(itemReminderToJson);
}

/** Audio transcription state, server-owned. */
type TranscriptStatus = "none" | "pending" | "done" | "failed" | (string & {});

/** What a note being written is for. */
export type NotePurpose = "note" | "template";

export interface Note {
  readonly id: string;
  /** The workspace holding this note; empty only for a pre-workspace cache. */
  readonly workspaceId: string;
  readonly collectionId: string | null;
  readonly kind: NoteKind;
  readonly title: string;
  readonly content: string;
  readonly items: readonly ChecklistItem[];
  readonly color: string;
  readonly pattern: NotePattern;
  readonly pinned: boolean;
  readonly archived: boolean;
  readonly trashed: boolean;
  /**
   * A template: something to start notes from. It lives on the Templates page
   * and nowhere a note does. Fixed at creation; both ways are a copy.
   */
  readonly isTemplate: boolean;
  readonly position: number;
  /** 1..3 grid columns. */
  readonly gridSpan: number;
  /** The board column, or null for unassigned. At most one. */
  readonly stageId: string | null;
  /** Order within the column; separate from [position]. */
  readonly stagePosition: number;
  readonly reminderAt: Date | null;
  readonly reminderRepeat: ReminderRepeat | null;
  /** Reminders on checklist items, keyed by item id. Read-only on the wire. */
  readonly itemReminders: Readonly<Record<string, ItemReminder>>;
  readonly transcriptStatus: TranscriptStatus;
  /** True only while the server is generating automatic link summaries. */
  readonly summarizingLinks: boolean;
  readonly createdAt: Date;
  readonly updatedAt: Date;
  /** A set, kept as an array in insertion order. */
  readonly labelIds: readonly string[];
  readonly owner: UserRef | null;
  readonly collaborators: readonly UserRef[];
  /** Who the note is given to, or null. Always someone who can open it. */
  readonly assignee: UserRef | null;
  readonly attachments: readonly Attachment[];
}

const EMPTY_REMINDERS: Readonly<Record<string, ItemReminder>> = Object.freeze({});

/** A note with every field defaulted the way the Dart constructor does. */
export function makeNote(fields: Partial<Note> & { id: string }): Note {
  const now = new Date();
  return {
    workspaceId: "",
    collectionId: null,
    kind: "text",
    title: "",
    content: "",
    items: [],
    color: "default",
    pattern: "none",
    pinned: false,
    archived: false,
    trashed: false,
    isTemplate: false,
    position: 0,
    gridSpan: 1,
    stageId: null,
    stagePosition: 0,
    reminderAt: null,
    reminderRepeat: null,
    itemReminders: EMPTY_REMINDERS,
    transcriptStatus: "none",
    summarizingLinks: false,
    createdAt: now,
    updatedAt: now,
    labelIds: [],
    owner: null,
    collaborators: [],
    assignee: null,
    attachments: [],
    ...fields,
  };
}

// The server's `updated_at` keeps microseconds, which a JS Date cannot. The
// conflict check (`if_unmodified_since`) compares at microsecond precision, so
// the exact wire string is remembered per parsed note.
const wireStamps = new WeakMap<Note, string>();

/** The `updated_at` exactly as the server wrote it, for conflict checks. */
export function noteServerStamp(note: Note): string {
  return wireStamps.get(note) ?? note.updatedAt.toISOString();
}

export function parseNote(json: unknown): Note {
  const map = asObject(json) ?? {};
  const position = optNum(map.position);
  const updatedRaw = str(map.updated_at);
  const note: Note = {
    id: str(map.id),
    workspaceId: str(map.workspace_id),
    collectionId: optStr(map.collection_id),
    kind: noteKindFromWire(map.kind),
    title: str(map.title),
    content: str(map.content),
    items: asArray(map.items).map(parseChecklistItem),
    color: str(map.color, "default"),
    pattern: notePatternFromWire(map.pattern),
    pinned: bool(map.pinned),
    archived: bool(map.archived),
    trashed: bool(map.trashed),
    isTemplate: bool(map.is_template),
    position: position ?? 0,
    gridSpan: clamp(Math.trunc(num(map.grid_span, 1)), 1, 3),
    stageId: optStr(map.stage_id),
    // Absent for a cache written before boards existed.
    stagePosition: optNum(map.stage_position) ?? position ?? 0,
    reminderAt: parseDate(map.reminder_at),
    reminderRepeat: reminderRepeatFromWire(map.reminder_repeat),
    itemReminders: parseItemReminders(map.item_reminders),
    transcriptStatus: str(map.transcript_status, "none"),
    summarizingLinks: bool(map.summarizing_links),
    createdAt: parseDate(map.created_at) ?? new Date(),
    updatedAt: parseDate(updatedRaw) ?? new Date(),
    labelIds: [...new Set(strings(map.label_ids))],
    owner: map.owner == null ? null : parseUserRef(map.owner),
    collaborators: asArray(map.collaborators).map(parseUserRef),
    assignee: map.assignee == null ? null : parseUserRef(map.assignee),
    attachments: asArray(map.attachments).map(parseAttachment),
  };
  if (updatedRaw && parseDate(updatedRaw)) {
    wireStamps.set(note, updatedRaw);
  }
  return note;
}

/** Full serialization for the offline cache. `summarizing_links` is left out. */
export function noteToJson(note: Note): JsonObject {
  return {
    id: note.id,
    workspace_id: note.workspaceId,
    collection_id: note.collectionId,
    kind: note.kind,
    title: note.title,
    content: note.content,
    items: itemsToJson(note.items),
    color: note.color,
    pattern: note.pattern,
    pinned: note.pinned,
    archived: note.archived,
    trashed: note.trashed,
    ...(note.isTemplate ? { is_template: true } : {}),
    position: note.position,
    grid_span: note.gridSpan,
    stage_id: note.stageId,
    stage_position: note.stagePosition,
    reminder_at: note.reminderAt?.toISOString() ?? null,
    reminder_repeat: note.reminderRepeat,
    item_reminders: itemRemindersToJson(note.itemReminders),
    transcript_status: note.transcriptStatus,
    created_at: note.createdAt.toISOString(),
    updated_at: noteServerStamp(note),
    label_ids: [...note.labelIds],
    owner: note.owner ? userRefToJson(note.owner) : null,
    collaborators: note.collaborators.map(userRefToJson),
    assignee: note.assignee ? userRefToJson(note.assignee) : null,
    attachments: note.attachments.map(attachmentToJson),
  };
}

// Derived facts, ported from the Dart getters.

/** Whether this is a note someone still has: not in Trash, not a template. */
export const isLiveNote = (note: Note): boolean => !note.trashed && !note.isTemplate;

export const isChecklist = (note: Note): boolean => note.kind === "checklist";
/**
 * The part of `content` that reads as words: none of it for a kind that
 * [holdsData], which search, exports and previews must never show.
 */
export const noteProse = (note: Pick<Note, "kind" | "content">): string => (holdsData(note.kind) ? "" : note.content);
export const isTranscribing = (note: Note): boolean => note.transcriptStatus === "pending";
export const transcriptFailed = (note: Note): boolean => note.transcriptStatus === "failed";

/** The recorded clip of an audio note, if it has one. */
export function audioClip(note: Note): Attachment | null {
  return note.attachments.find(isAudioAttachment) ?? null;
}

/** Whether the note has no user-authored content. */
export function isNoteEmpty(note: Note): boolean {
  return note.title.trim() === "" && note.content.trim() === "" && note.items.every((i) => i.text.trim() === "") && note.attachments.length === 0;
}

/** Its own reminder, or one of its items'. */
export function hasReminder(note: Note): boolean {
  return note.reminderAt !== null || Object.keys(note.itemReminders).length > 0;
}

/** Whether closing the editor may silently remove it (store adds sharing). */
export function noteCanAutoDiscard(note: Note): boolean {
  return isNoteEmpty(note) && !hasReminder(note) && note.collaborators.length === 0;
}

export const isNoteShared = (note: Note): boolean => note.collaborators.length > 0;

/** Null owner means a local note, which is the caller's. */
export function isNoteOwnedBy(note: Note, userId: string | null | undefined): boolean {
  return note.owner === null || note.owner.id === userId;
}

/** The soonest reminder of either kind. */
export function nextReminderAt(note: Note): Date | null {
  let soonest = note.reminderAt;
  for (const reminder of Object.values(note.itemReminders)) {
    if (soonest === null || reminder.at.getTime() < soonest.getTime()) {
      soonest = reminder.at;
    }
  }
  return soonest;
}

/** Item reminders in list order. */
export function orderedItemReminders(note: Note): ItemReminder[] {
  const out: ItemReminder[] = [];
  for (const item of note.items) {
    const reminder = note.itemReminders[item.id];
    if (reminder) {
      out.push(reminder);
    }
  }
  return out;
}

/** A past state of a note's content. */
export interface NoteVersion {
  readonly id: string;
  readonly noteId: string;
  readonly kind: NoteKind;
  readonly title: string;
  readonly content: string;
  readonly items: readonly ChecklistItem[];
  /** Null for the original/legacy snapshot. */
  readonly editedBy: UserRef | null;
  readonly createdAt: Date;
}

export function parseNoteVersion(json: unknown): NoteVersion {
  const map = asObject(json) ?? {};
  return {
    id: str(map.id),
    noteId: str(map.note_id),
    kind: noteKindFromWire(map.kind),
    title: str(map.title),
    content: str(map.content),
    items: asArray(map.items).map(parseChecklistItem),
    editedBy: map.edited_by == null ? null : parseUserRef(map.edited_by),
    createdAt: parseDate(map.created_at) ?? new Date(),
  };
}
