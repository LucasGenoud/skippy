import type { ServiceFeature, WorkspaceAi } from "@/lib/models/workspace";
import {
  channelConfiguredIn,
  DEFAULT_REWRITE_TASKS,
  NOTIFY_CHANNELS,
  type LocationReminder,
  type ManagedSetting,
  type SavedLocation,
  type NoteRewriteTask,
  type UrlSummaryLength,
} from "@/lib/models";
import { L10n, type AppLanguage } from "@/lib/i18n";
import { type NoteKind } from "@/lib/models/note";
import { DEFAULT_PALETTE, noteColor, type PaletteEntry } from "@/lib/theme/palette";
import { hexToRgb, rgbToHex } from "@/lib/theme/color";
import { asObject } from "@/lib/util/json";
import type { AppDateFormat, AppFont, BoardExit, GridDensity, GridWidth, ThemeMode } from "./settings-options";

// The settings document's shape, its defaults, and the facts derived from it
// (selectors take the state, so components subscribe to just their answer).

/** Localize a stock name while preserving names edited by the user. */
export function paletteLabel(entry: PaletteEntry): string {
  const stock = DEFAULT_PALETTE.some((item) => item.key === entry.key && item.name === entry.name);
  return stock ? L10n.current.colorName(entry.key) : entry.name;
}

/** The default accent (`kDefaultAccent` in theme.dart). */
export const DEFAULT_ACCENT = "#FBBC04";

/** The backend caps the settings document at 16 KB. */
export const SETTINGS_DOCUMENT_MAX_BYTES = 16 * 1024;

/** `#RRGGBB` in upper case, or null when absent or malformed. */
export function normalizeHex(hex: string | null | undefined): string | null {
  const rgb = hexToRgb(hex);
  return rgb ? rgbToHex(rgb).toUpperCase() : null;
}

export function parsePaletteEntry(json: unknown): PaletteEntry | null {
  const map = asObject(json);
  if (!map) {
    return null;
  }
  const key = typeof map.key === "string" ? map.key : "";
  const light = normalizeHex(typeof map.light === "string" ? map.light : null);
  const dark = normalizeHex(typeof map.dark === "string" ? map.dark : null);
  if (!key || !light || !dark) {
    return null;
  }
  const name = typeof map.name === "string" && map.name.trim() ? map.name.trim() : key;
  return { key, name, light, dark };
}

export interface SettingsState {
  readonly loaded: boolean;
  readonly themeMode: ThemeMode;
  readonly accentColor: string;
  readonly font: AppFont;
  readonly dateFormat: AppDateFormat;
  readonly use24hTime: boolean;
  readonly defaultListMode: boolean;
  readonly gridDensity: GridDensity;
  readonly gridWidth: GridWidth;
  /** Personal board exits, by collection id. */
  readonly boardExitColumns: Readonly<Record<string, readonly BoardExit[]>>;
  readonly palette: readonly PaletteEntry[];
  /** The interface language, the browser's by default. */
  readonly language: AppLanguage;
  /** The kind a new note starts as (composer, `n` shortcut). Never audio. */
  readonly defaultNoteKind: NoteKind;
  /**
   * Kinds left out of the new-note buttons and shortcuts. Stored as the
   * hidden ones, so a kind added later shows up until someone hides it. Text
   * is never hidden. Replaced, never changed in place.
   */
  readonly hiddenNoteKinds: readonly NoteKind[];
  /** Whether a new recording is transcribed without asking (`transcribe_audio`). */
  readonly transcribeAudio: boolean;
  /** The chat screen's own switch: answer only, never change notes. Personal. */
  readonly chatReadOnly: boolean;

  // Services this server provides to every workspace (from /api/capabilities,
  // not persisted). An account can bring its own instead ([serviceValues]), so
  // what a workspace really has is on its [WorkspaceAi].
  readonly semanticSearchCapable: boolean;
  readonly audioTranscriptionCapable: boolean;
  readonly imageOcrCapable: boolean;
  readonly passwordResetCapable: boolean;
  readonly serverVersion: string | null;

  /** The account's own services, by settings-document key. */
  readonly serviceValues: Readonly<Record<string, string>>;

  readonly semanticSearchEnabled: boolean;
  /** The live "rank by meaning" toggle in search. */
  readonly semanticRanking: boolean;
  /** Whether a checklist opens with its checked items shown: the last choice made in any. */
  readonly showCheckedItems: boolean;

  // LLM provider (used by the server for workspaces this user owns).
  readonly llmBaseUrl: string;
  readonly llmApiKey: string;
  readonly llmModel: string;
  readonly llmPrompt: string;
  readonly autoSummarizeLinks: boolean;
  readonly linkSummaryLength: UrlSummaryLength;
  readonly llmRewriteTasks: readonly NoteRewriteTask[];
  /** The rewrite task the server runs on each new transcript in the
   *  workspaces this person owns; empty leaves transcripts as heard. */
  readonly llmTranscriptTask: string;
  readonly llmChatCreateEnabled: boolean;
  readonly llmChatEditEnabled: boolean;
  readonly llmChatOrganizeEnabled: boolean;

  /** Keys the server pinned via env vars; a present key is locked in the UI. */
  readonly managed: Readonly<Record<string, ManagedSetting>>;

  /** Notification connector values, keyed by `NOTIFY_FIELD_KEYS`. */
  readonly notifyValues: Readonly<Record<string, string>>;
  readonly reminderNotificationsEnabled: boolean;
  readonly deviceNotificationsEnabled: boolean;

  /** Personal places; a phone watches them, every client edits them. */
  readonly savedLocations: readonly SavedLocation[];
  readonly locationReminders: readonly LocationReminder[];
}

export const DEFAULT_SETTINGS: SettingsState = {
  loaded: false,
  themeMode: "system",
  accentColor: DEFAULT_ACCENT,
  font: "system",
  dateFormat: "dayFirst",
  use24hTime: true,
  defaultListMode: false,
  gridDensity: "comfortable",
  gridWidth: "medium",
  boardExitColumns: {},
  palette: DEFAULT_PALETTE,
  language: "system",
  defaultNoteKind: "text",
  hiddenNoteKinds: [],
  transcribeAudio: true,
  chatReadOnly: false,
  semanticSearchCapable: false,
  audioTranscriptionCapable: false,
  imageOcrCapable: false,
  passwordResetCapable: false,
  serverVersion: null,
  serviceValues: {},
  semanticSearchEnabled: true,
  semanticRanking: false,
  showCheckedItems: false,
  llmBaseUrl: "",
  llmApiKey: "",
  llmModel: "",
  llmPrompt: "",
  autoSummarizeLinks: false,
  linkSummaryLength: "short",
  llmRewriteTasks: DEFAULT_REWRITE_TASKS,
  llmTranscriptTask: "",
  llmChatCreateEnabled: true,
  llmChatEditEnabled: true,
  llmChatOrganizeEnabled: true,
  managed: {},
  notifyValues: {},
  reminderNotificationsEnabled: true,
  deviceNotificationsEnabled: false,
  savedLocations: [],
  locationReminders: [],
};

// Derived facts, as functions of the state so selectors can use them.

/** Whether this server provides [service] to workspaces whose owner brings none. */
export const serverHas = (s: SettingsState, service: ServiceFeature): boolean =>
  ({ search: s.semanticSearchCapable, transcription: s.audioTranscriptionCapable, imageText: s.imageOcrCapable })[service];
/** Whether [service] runs in a workspace with [ai]. A server older than per-account services only reports what it provides itself. */
export const serviceRunsIn = (s: SettingsState, ai: WorkspaceAi, service: ServiceFeature): boolean =>
  ai.switches[service] && (ai.services[service] || serverHas(s, service));
export const semanticSearchIn = (s: SettingsState, ai: WorkspaceAi): boolean => s.semanticSearchEnabled && serviceRunsIn(s, ai, "search");
export const llmConfigured = (s: SettingsState): boolean => s.llmBaseUrl !== "" && s.llmModel !== "";
export const isManaged = (s: SettingsState, key: string): boolean => key in s.managed;
export const notifyConfigured = (s: SettingsState): boolean => NOTIFY_CHANNELS.some((c) => channelConfiguredIn(c, s.notifyValues));
export const configuredNotifyChannels = (s: SettingsState): string[] =>
  NOTIFY_CHANNELS.filter((c) => channelConfiguredIn(c, s.notifyValues)).map((c) => c.label);
export const boardExitsFor = (s: SettingsState, collectionId: string | null | undefined): readonly BoardExit[] =>
  collectionId ? (s.boardExitColumns[collectionId] ?? []) : [];

/** A new recording is transcribed: the workspace can, and the person has not turned it off. */
export const transcribesAudioIn = (s: SettingsState, ai: WorkspaceAi): boolean => s.transcribeAudio && serviceRunsIn(s, ai, "transcription");
/** Whether the new-note buttons and shortcuts offer [kind]. */
export const offersKind = (s: SettingsState, kind: NoteKind): boolean => !s.hiddenNoteKinds.includes(kind);

export const savedLocationById = (s: SettingsState, id: string | null | undefined): SavedLocation | null => s.savedLocations.find((l) => l.id === id) ?? null;
export const locationReminderForNote = (s: SettingsState, noteId: string | null | undefined): LocationReminder | null =>
  s.locationReminders.find((r) => r.noteId === noteId) ?? null;

/** Sunday (0) where the month is written first, else Monday (1), as `Date.getDay()` counts. */
export const firstWeekday = (s: Pick<SettingsState, "dateFormat">): 0 | 1 => (s.dateFormat === "monthFirst" || s.dateFormat === "numericUS" ? 0 : 1);

/** Resolved fill for a note colour key in [scheme], soft stock fills applied; null means the plain surface. */
export function resolveNoteColor(s: SettingsState, key: string, scheme: "light" | "dark"): string | null {
  return noteColor(key, scheme, s.palette);
}
