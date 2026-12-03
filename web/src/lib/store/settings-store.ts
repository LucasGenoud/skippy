import { createStore, type StoreApi } from "zustand/vanilla";
import type { Api } from "@/lib/api/client";
import {
  channelConfiguredIn,
  DEFAULT_REWRITE_TASKS,
  NOTIFY_CHANNELS,
  NOTIFY_FIELD_KEYS,
  isValidLocation,
  LOCATION_REMINDER_CAP,
  locationReminderToJson,
  parseLocationReminder,
  parseRewriteTask,
  parseSavedLocation,
  savedLocationToJson,
  type LocationReminder,
  type LocationTrigger,
  type ManagedSetting,
  type SavedLocation,
  type NoteRewriteTask,
  type UrlSummaryLength,
} from "@/lib/models";
import { appLanguageFromWire, calendarNames, L10n, type AppLanguage } from "@/lib/i18n";
import { NOTE_KINDS, type NoteKind } from "@/lib/models/note";
import { DEFAULT_PALETTE, noteColor, type PaletteEntry } from "@/lib/theme/palette";
import { hexToRgb, rgbToHex } from "@/lib/theme/color";
import { asArray, asObject, type JsonObject } from "@/lib/util/json";

// Per-user preferences, synced to the server as an opaque JSON document so
// they follow the user across devices. Ported from `state/settings_store.dart`:
// defaults, load, `toJson`, every mutation, the managed overlay with
// `_ownManagedValues`, and the retrying debounced save.

export type ThemeMode = "system" | "light" | "dark";

export const APP_FONTS = [
  {
    id: "system",
    get label(): string {
      return L10n.current.fontSystemDefault;
    },
    family: null,
  },
  { id: "inter", label: "Inter", family: "Inter" },
  { id: "nunito", label: "Nunito", family: "Nunito" },
  { id: "lora", label: "Lora", family: "Lora" },
  { id: "jetBrainsMono", label: "JetBrains Mono", family: "JetBrainsMono" },
] as const;
export type AppFont = (typeof APP_FONTS)[number]["id"];

/** July's short name in the shown language, for the date format examples. */
const julyShort = (): string => calendarNames().monthsShort[6] ?? "Jul";

// Labels and examples are getters so they follow the shown language.
export const DATE_FORMATS = [
  {
    id: "monthFirst",
    get label(): string {
      return L10n.current.dateFormatMonthFirst;
    },
    get example(): string {
      return `${julyShort()} 15, 2026`;
    },
  },
  {
    id: "dayFirst",
    get label(): string {
      return L10n.current.dateFormatDayFirst;
    },
    get example(): string {
      return `15 ${julyShort()} 2026`;
    },
  },
  {
    id: "numericUS",
    get label(): string {
      return L10n.current.dateFormatNumericUs;
    },
    example: "07/15/2026",
  },
  {
    id: "numericEU",
    get label(): string {
      return L10n.current.dateFormatNumericEu;
    },
    example: "15.07.2026",
  },
  {
    id: "iso",
    get label(): string {
      return L10n.current.dateFormatIso;
    },
    example: "2026-07-15",
  },
] as const;
export type AppDateFormat = (typeof DATE_FORMATS)[number]["id"];

/** How tightly the grid packs cards: the ideal card width and a column cap. */
export const GRID_DENSITIES = [
  {
    id: "compact",
    get label(): string {
      return L10n.current.gridCompact;
    },
    get blurb(): string {
      return L10n.current.gridCompactHint;
    },
    targetWidth: 200,
    maxColumns: 8,
  },
  {
    id: "comfortable",
    get label(): string {
      return L10n.current.gridComfortable;
    },
    get blurb(): string {
      return L10n.current.gridComfortableHint;
    },
    targetWidth: 250,
    maxColumns: 6,
  },
  {
    id: "spacious",
    get label(): string {
      return L10n.current.gridSpacious;
    },
    get blurb(): string {
      return L10n.current.gridSpaciousHint;
    },
    targetWidth: 320,
    maxColumns: 5,
  },
] as const;
export type GridDensity = (typeof GRID_DENSITIES)[number]["id"];

/** How wide the centred grid may grow. */
export const GRID_WIDTHS = [
  {
    id: "narrow",
    get label(): string {
      return L10n.current.gridNarrow;
    },
    maxWidth: 1100,
  },
  {
    id: "medium",
    get label(): string {
      return L10n.current.gridMedium;
    },
    maxWidth: 1400,
  },
  {
    id: "wide",
    get label(): string {
      return L10n.current.gridWide;
    },
    maxWidth: 1800,
  },
  {
    id: "full",
    get label(): string {
      return L10n.current.gridFull;
    },
    maxWidth: Number.POSITIVE_INFINITY,
  },
] as const;
export type GridWidth = (typeof GRID_WIDTHS)[number]["id"];

/** Board exit columns a user may show per collection. */
export type BoardExit = "archive" | "trash";

export { DEFAULT_PALETTE, paletteFill, type PaletteEntry } from "@/lib/theme/palette";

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
function normalizeHex(hex: string | null | undefined): string | null {
  const rgb = hexToRgb(hex);
  return rgb ? rgbToHex(rgb).toUpperCase() : null;
}

function parsePaletteEntry(json: unknown): PaletteEntry | null {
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

  // Server capabilities (from /api/capabilities, not persisted).
  readonly semanticSearchCapable: boolean;
  readonly audioTranscriptionCapable: boolean;
  readonly imageOcrCapable: boolean;
  readonly passwordResetCapable: boolean;
  readonly serverVersion: string | null;

  readonly semanticSearchEnabled: boolean;
  /** The live "rank by meaning" toggle in search. */
  readonly semanticRanking: boolean;

  // LLM provider (used by the server for workspaces this user owns).
  readonly llmBaseUrl: string;
  readonly llmApiKey: string;
  readonly llmModel: string;
  readonly llmPrompt: string;
  readonly autoSummarizeLinks: boolean;
  readonly linkSummaryLength: UrlSummaryLength;
  readonly llmRewriteTasks: readonly NoteRewriteTask[];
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
  semanticSearchEnabled: true,
  semanticRanking: false,
  llmBaseUrl: "",
  llmApiKey: "",
  llmModel: "",
  llmPrompt: "",
  autoSummarizeLinks: false,
  linkSummaryLength: "short",
  llmRewriteTasks: DEFAULT_REWRITE_TASKS,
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

export const semanticSearchAvailable = (s: SettingsState): boolean => s.semanticSearchCapable && s.semanticSearchEnabled;
export const llmConfigured = (s: SettingsState): boolean => s.llmBaseUrl !== "" && s.llmModel !== "";
export const isManaged = (s: SettingsState, key: string): boolean => key in s.managed;
export const notifyConfigured = (s: SettingsState): boolean => NOTIFY_CHANNELS.some((c) => channelConfiguredIn(c, s.notifyValues));
export const configuredNotifyChannels = (s: SettingsState): string[] =>
  NOTIFY_CHANNELS.filter((c) => channelConfiguredIn(c, s.notifyValues)).map((c) => c.label);
export const boardExitsFor = (s: SettingsState, collectionId: string | null | undefined): readonly BoardExit[] =>
  collectionId ? (s.boardExitColumns[collectionId] ?? []) : [];

/** A new recording is transcribed: the server can, and the person has not turned it off. */
export const transcribesAudio = (s: SettingsState): boolean => s.audioTranscriptionCapable && s.transcribeAudio;
/** Whether the new-note buttons and shortcuts offer [kind]. */
export const offersKind = (s: SettingsState, kind: NoteKind): boolean => !s.hiddenNoteKinds.includes(kind);

export const savedLocationById = (s: SettingsState, id: string | null | undefined): SavedLocation | null =>
  s.savedLocations.find((l) => l.id === id) ?? null;
export const locationReminderForNote = (s: SettingsState, noteId: string | null | undefined): LocationReminder | null =>
  s.locationReminders.find((r) => r.noteId === noteId) ?? null;

/** Sunday (0) where the month is written first, else Monday (1), as `Date.getDay()` counts. */
export const firstWeekday = (s: Pick<SettingsState, "dateFormat">): 0 | 1 =>
  s.dateFormat === "monthFirst" || s.dateFormat === "numericUS" ? 0 : 1;

/** Resolved fill for a note colour key in [scheme], soft stock fills applied; null means the plain surface. */
export function resolveNoteColor(s: SettingsState, key: string, scheme: "light" | "dark"): string | null {
  return noteColor(key, scheme, s.palette);
}
const pad2 = (v: number): string => String(v).padStart(2, "0");

/** "18:30" or "6:30 PM". */
export function formatClock(t: Date, use24hTime: boolean): string {
  const m = pad2(t.getMinutes());
  if (use24hTime) {
    return `${pad2(t.getHours())}:${m}`;
  }
  const h = t.getHours() % 12 === 0 ? 12 : t.getHours() % 12;
  return `${h}:${m} ${t.getHours() < 12 ? "AM" : "PM"}`;
}

export function formatDate(d: Date, format: AppDateFormat, withYear = true): string {
  const dd = pad2(d.getDate());
  const mm = pad2(d.getMonth() + 1);
  const month = calendarNames().monthsShort[d.getMonth()] ?? "";
  switch (format) {
    case "monthFirst":
      return `${month} ${d.getDate()}${withYear ? `, ${d.getFullYear()}` : ""}`;
    case "dayFirst":
      return `${d.getDate()} ${month}${withYear ? ` ${d.getFullYear()}` : ""}`;
    case "numericUS":
      return `${mm}/${dd}/${d.getFullYear()}`;
    case "numericEU":
      return `${dd}.${mm}.${d.getFullYear()}`;
    case "iso":
      return `${d.getFullYear()}-${mm}-${dd}`;
  }
}

const MS_PER_DAY = 86_400_000;

/** "Today 9:00 AM", "Tomorrow 18:30", "Jul 24, 2026, 9:00 AM". */
export function reminderLabel(t: Date, s: Pick<SettingsState, "use24hTime" | "dateFormat">, now: Date = new Date()): string {
  const day = new Date(t.getFullYear(), t.getMonth(), t.getDate()).getTime();
  const today = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime();
  const delta = Math.round((day - today) / MS_PER_DAY);
  const clock = formatClock(t, s.use24hTime);
  const l10n = L10n.current;
  if (delta === 0) {
    return l10n.whenToday(clock);
  }
  if (delta === 1) {
    return l10n.whenTomorrow(clock);
  }
  if (delta === -1) {
    return l10n.whenYesterday(clock);
  }
  return `${formatDate(t, s.dateFormat, t.getFullYear() !== now.getFullYear())}, ${clock}`;
}

/** Relative stamp for "Edited …". */
export function editedLabel(t: Date, s: Pick<SettingsState, "use24hTime" | "dateFormat">, now: Date = new Date()): string {
  const diffMs = now.getTime() - t.getTime();
  const minutes = Math.floor(diffMs / 60_000);
  if (diffMs < 60_000) {
    return L10n.current.editedJustNow;
  }
  if (minutes < 60) {
    return L10n.current.editedMinutesAgo(minutes);
  }
  if (diffMs < MS_PER_DAY && now.getDate() === t.getDate()) {
    return formatClock(t, s.use24hTime);
  }
  return formatDate(t, s.dateFormat, t.getFullYear() !== now.getFullYear());
}

const SAVE_DEBOUNCE_MS = 600;
const SAVE_RETRY_BASE_MS = 5_000;
const SAVE_RETRY_MAX_MS = 60_000;
const MAX_RETRY_SHIFT = 4;

function oneOf<T extends string>(value: unknown, options: readonly { id: T }[], fallback: T): T {
  return options.find((o) => o.id === value)?.id ?? fallback;
}

export class SettingsStore {
  readonly store: StoreApi<SettingsState>;
  private saveTimer: ReturnType<typeof setTimeout> | null = null;
  private savePending = false;
  private saveAttempt = 0;
  private disposed = false;
  private customCounter = 0;
  /** What the user's own document held for each manageable key, before the overlay. */
  private ownManagedValues: Record<string, string> = {};

  constructor(private readonly api: Api) {
    this.store = createStore<SettingsState>(() => DEFAULT_SETTINGS);
  }

  get state(): SettingsState {
    return this.store.getState();
  }

  /** Everything observable, serialized, to skip notifying a no-op refetch. */
  private fingerprint(s: SettingsState): string {
    return JSON.stringify({
      doc: this.toJson(s),
      caps: [s.semanticSearchCapable, s.audioTranscriptionCapable, s.imageOcrCapable, s.passwordResetCapable, s.serverVersion],
      managed: s.managed,
      overlay: [s.llmBaseUrl, s.llmApiKey, s.llmModel, s.notifyValues],
    });
  }

  /** Re-pull capabilities, managed keys and (unless a save is pending) the document. */
  async load(): Promise<void> {
    if (this.disposed) {
      return;
    }
    const wasLoaded = this.state.loaded;
    const before = this.fingerprint(this.state);
    // Each read is independent; an unreachable server leaves its part as it was.
    const caps = await this.api.fetchCapabilities().catch(() => null);
    const managed = await this.api.fetchManagedSettings().catch(() => null);
    // Never clobber local edits that have not reached the server.
    const doc = this.savePending ? null : await this.api.fetchSettings().catch(() => null);
    if (this.disposed) {
      return;
    }
    let next: SettingsState = { ...this.state };
    if (caps) {
      next = {
        ...next,
        semanticSearchCapable: caps.semanticSearch,
        audioTranscriptionCapable: caps.audioTranscription,
        imageOcrCapable: caps.imageOcr,
        passwordResetCapable: caps.passwordReset,
        serverVersion: caps.serverVersion,
      };
    }
    if (managed) {
      next = { ...next, managed };
    }
    if (doc && !this.savePending) {
      next = this.applyJson(next, doc);
    }
    // Managed values win over whatever the user's document carried.
    next = { ...this.applyManaged(next), loaded: true };
    if (!wasLoaded || this.fingerprint(next) !== before) {
      this.store.setState(next, true);
    }
  }

  /** Overlay managed values so the UI shows what the server will use. Secrets blank. */
  private applyManaged(s: SettingsState): SettingsState {
    const text = (key: string): string | null => {
      const m = s.managed[key];
      if (!m) {
        return null;
      }
      return m.secret ? "" : typeof m.value === "string" ? m.value : "";
    };
    const notifyValues = { ...s.notifyValues };
    for (const key of NOTIFY_FIELD_KEYS) {
      const value = text(key);
      if (value !== null) {
        notifyValues[key] = value;
      }
    }
    return {
      ...s,
      llmBaseUrl: text("llm_base_url") ?? s.llmBaseUrl,
      llmApiKey: text("llm_api_key") ?? s.llmApiKey,
      llmModel: text("llm_model") ?? s.llmModel,
      notifyValues,
    };
  }

  private applyJson(s: SettingsState, json: JsonObject): SettingsState {
    const theme: ThemeMode = json.theme === "light" || json.theme === "dark" ? json.theme : "system";
    const rawExits = asObject(json.board_exit_columns) ?? {};
    const boardExitColumns: Record<string, BoardExit[]> = {};
    for (const [key, value] of Object.entries(rawExits)) {
      if (Array.isArray(value)) {
        boardExitColumns[key] = value.filter((v): v is BoardExit => v === "archive" || v === "trash");
      }
    }
    const trimmed = (key: string): string => (typeof json[key] === "string" ? (json[key] as string).trim() : "");
    const rawTasks = json.llm_rewrite_tasks;
    const llmRewriteTasks = Array.isArray(rawTasks)
      ? rawTasks.map(parseRewriteTask).filter((t): t is NoteRewriteTask => t !== null)
      : DEFAULT_REWRITE_TASKS;
    const notifyValues: Record<string, string> = {};
    for (const key of NOTIFY_FIELD_KEYS) {
      notifyValues[key] = trimmed(key);
    }
    const llmBaseUrl = trimmed("llm_base_url");
    const llmApiKey = trimmed("llm_api_key");
    const llmModel = trimmed("llm_model");
    // Snapshotted here, not in applyManaged, which also runs when this is skipped.
    this.ownManagedValues = { llm_base_url: llmBaseUrl, llm_api_key: llmApiKey, llm_model: llmModel, ...notifyValues };
    const parsedPalette = asArray(json.palette)
      .map(parsePaletteEntry)
      .filter((e): e is PaletteEntry => e !== null);
    const summary = json.link_summary_length;
    const hiddenNoteKinds = NOTE_KINDS.filter((k) => k !== "text" && asArray(json.hidden_note_kinds).includes(k));
    const wantedKind = NOTE_KINDS.find((k) => k === json.default_note_kind);
    const defaultNoteKind: NoteKind =
      wantedKind === undefined || wantedKind === "audio" || hiddenNoteKinds.includes(wantedKind) ? "text" : wantedKind;
    const savedLocations = asArray(json.saved_locations)
      .map(parseSavedLocation)
      .filter((l): l is SavedLocation => l !== null);
    const placeIds = new Set(savedLocations.map((l) => l.id));
    return {
      ...s,
      themeMode: theme,
      accentColor: normalizeHex(typeof json.accent === "string" ? json.accent : null) ?? DEFAULT_ACCENT,
      font: oneOf(json.font, APP_FONTS, "system"),
      language: appLanguageFromWire(json.language),
      defaultNoteKind,
      hiddenNoteKinds,
      transcribeAudio: json.transcribe_audio !== false,
      chatReadOnly: json.chat_read_only === true,
      dateFormat: oneOf(json.date_format, DATE_FORMATS, "dayFirst"),
      use24hTime: json.time_format !== "12h",
      defaultListMode: json.default_view === "list",
      gridDensity: oneOf(json.grid_density, GRID_DENSITIES, "comfortable"),
      gridWidth: oneOf(json.grid_width, GRID_WIDTHS, "medium"),
      boardExitColumns,
      // Feature toggles default on when absent.
      semanticSearchEnabled: json.semantic_search !== false,
      semanticRanking: json.semantic_ranking === true,
      llmBaseUrl,
      llmApiKey,
      llmModel,
      llmPrompt: trimmed("llm_prompt"),
      autoSummarizeLinks: json.auto_summarize_links === true,
      linkSummaryLength: summary === "medium" || summary === "long" ? summary : "short",
      llmRewriteTasks,
      llmChatCreateEnabled: json.llm_chat_create !== false,
      llmChatEditEnabled: json.llm_chat_edit !== false,
      llmChatOrganizeEnabled: json.llm_chat_organize !== false,
      notifyValues,
      reminderNotificationsEnabled: json.reminder_notifications !== false,
      deviceNotificationsEnabled: json.device_notifications === true,
      savedLocations,
      // A reminder for a place that is gone cannot fire.
      locationReminders: asArray(json.location_reminders)
        .map(parseLocationReminder)
        .filter((r): r is LocationReminder => r !== null && placeIds.has(r.locationId)),
      palette: parsedPalette.length > 0 ? parsedPalette : s.palette,
    };
  }

  /** The settings document as it will be saved. Managed keys carry the user's own values. */
  toJson(s: SettingsState = this.state): JsonObject {
    const doc: JsonObject = {
      theme: s.themeMode,
      accent: s.accentColor.toUpperCase(),
      font: s.font,
      language: s.language,
      date_format: s.dateFormat,
      time_format: s.use24hTime ? "24h" : "12h",
      default_view: s.defaultListMode ? "list" : "grid",
      grid_density: s.gridDensity,
      grid_width: s.gridWidth,
      default_note_kind: s.defaultNoteKind,
      hidden_note_kinds: [...s.hiddenNoteKinds],
      board_exit_columns: Object.fromEntries(Object.entries(s.boardExitColumns).map(([k, v]) => [k, [...v]])),
      semantic_search: s.semanticSearchEnabled,
      semantic_ranking: s.semanticRanking,
      transcribe_audio: s.transcribeAudio,
      llm_base_url: s.llmBaseUrl,
      llm_api_key: s.llmApiKey,
      llm_model: s.llmModel,
      llm_prompt: s.llmPrompt,
      auto_summarize_links: s.autoSummarizeLinks,
      link_summary_length: s.linkSummaryLength,
      llm_rewrite_tasks: s.llmRewriteTasks.map((t) => ({ id: t.id, name: t.name, prompt: t.prompt })),
      llm_chat_create: s.llmChatCreateEnabled,
      llm_chat_edit: s.llmChatEditEnabled,
      llm_chat_organize: s.llmChatOrganizeEnabled,
      chat_read_only: s.chatReadOnly,
    };
    // Every notify key appears, or a save from here would erase it.
    for (const key of NOTIFY_FIELD_KEYS) {
      doc[key] = s.notifyValues[key] ?? "";
    }
    Object.assign(doc, {
      reminder_notifications: s.reminderNotificationsEnabled,
      device_notifications: s.deviceNotificationsEnabled,
      saved_locations: s.savedLocations.map(savedLocationToJson),
      location_reminders: s.locationReminders.map(locationReminderToJson),
      palette: s.palette.map((e) => ({ key: e.key, name: e.name, light: e.light.toUpperCase(), dark: e.dark.toUpperCase() })),
    });
    // Managed keys belong to the server; persist what the user configured.
    for (const key of Object.keys(s.managed)) {
      if (key in this.ownManagedValues) {
        doc[key] = this.ownManagedValues[key] ?? "";
      }
    }
    return doc;
  }

  /** Size of the document as it would be saved, against SETTINGS_DOCUMENT_MAX_BYTES. */
  documentBytes(): number {
    return new TextEncoder().encode(JSON.stringify(this.toJson())).length;
  }

  private mutate(change: (s: SettingsState) => Partial<SettingsState>): void {
    if (this.disposed) {
      return;
    }
    this.store.setState(change(this.state));
    this.savePending = true;
    this.saveAttempt = 0;
    this.scheduleSave(SAVE_DEBOUNCE_MS);
  }

  /** Write the document, and keep trying until it lands. */
  private scheduleSave(delayMs: number): void {
    if (this.saveTimer !== null) {
      clearTimeout(this.saveTimer);
    }
    this.saveTimer = setTimeout(async () => {
      this.saveTimer = null;
      if (this.disposed) {
        return;
      }
      try {
        await this.api.putSettings(this.toJson());
        if (this.disposed) {
          return;
        }
        this.savePending = false;
        this.saveAttempt = 0;
      } catch {
        if (this.disposed) {
          return;
        }
        this.saveAttempt++;
        this.scheduleSave(Math.min(SAVE_RETRY_BASE_MS * 2 ** Math.min(Math.max(this.saveAttempt - 1, 0), MAX_RETRY_SHIFT), SAVE_RETRY_MAX_MS));
      }
    }, delayMs);
  }

  /** Whether a local edit has not reached the server yet. */
  get hasPendingSave(): boolean {
    return this.savePending;
  }

  setThemeMode(mode: ThemeMode): void {
    this.mutate(() => ({ themeMode: mode }));
  }

  /** system -> light -> dark -> system. */
  cycleThemeMode(): void {
    this.mutate((s) => ({ themeMode: s.themeMode === "system" ? "light" : s.themeMode === "light" ? "dark" : "system" }));
  }

  setAccentColor(hex: string): void {
    const color = normalizeHex(hex);
    if (color) {
      this.mutate(() => ({ accentColor: color }));
    }
  }

  setFont(font: AppFont): void {
    this.mutate(() => ({ font }));
  }

  setLanguage(language: AppLanguage): void {
    this.mutate(() => ({ language }));
  }

  /** Audio is never a default: it needs a recording first. */
  setDefaultNoteKind(kind: NoteKind): void {
    if (kind === "audio") {
      return;
    }
    this.mutate(() => ({ defaultNoteKind: kind }));
  }

  /** Shows or hides [kind] among the new-note buttons. Hiding the default makes text the default. */
  setKindOffered(kind: NoteKind, offered: boolean): void {
    if (kind === "text") {
      return;
    }
    this.mutate((s) => {
      const hidden = s.hiddenNoteKinds.filter((k) => k !== kind);
      if (!offered) {
        hidden.push(kind);
      }
      const defaultNoteKind = !offered && s.defaultNoteKind === kind ? "text" : s.defaultNoteKind;
      return { hiddenNoteKinds: hidden, defaultNoteKind };
    });
  }

  setTranscribeAudio(value: boolean): void {
    this.mutate(() => ({ transcribeAudio: value }));
  }

  setChatReadOnly(value: boolean): void {
    this.mutate(() => ({ chatReadOnly: value }));
  }

  setDateFormat(dateFormat: AppDateFormat): void {
    this.mutate(() => ({ dateFormat }));
  }

  setUse24hTime(use24hTime: boolean): void {
    this.mutate(() => ({ use24hTime }));
  }

  setDefaultListMode(defaultListMode: boolean): void {
    this.mutate(() => ({ defaultListMode }));
  }

  setGridDensity(gridDensity: GridDensity): void {
    this.mutate(() => ({ gridDensity }));
  }

  setGridWidth(gridWidth: GridWidth): void {
    this.mutate(() => ({ gridWidth }));
  }

  /** Show or hide an exit column on [collectionId]'s board, for this user. */
  setBoardExitColumn(collectionId: string | null, exit: BoardExit, visible: boolean): void {
    if (collectionId === null) {
      return;
    }
    this.mutate((s) => {
      const next = new Set(s.boardExitColumns[collectionId] ?? []);
      if (visible) {
        next.add(exit);
      } else {
        next.delete(exit);
      }
      const columns: Record<string, readonly BoardExit[]> = { ...s.boardExitColumns };
      if (next.size === 0) {
        delete columns[collectionId];
      } else {
        columns[collectionId] = [...next];
      }
      return { boardExitColumns: columns };
    });
  }

  setSemanticSearchEnabled(value: boolean): void {
    this.mutate(() => ({ semanticSearchEnabled: value }));
  }

  setSemanticRanking(value: boolean): void {
    this.mutate(() => ({ semanticRanking: value }));
  }

  setLlmConfig(config: { baseUrl: string; apiKey: string; model: string }): void {
    this.mutate(() => ({ llmBaseUrl: config.baseUrl.trim(), llmApiKey: config.apiKey.trim(), llmModel: config.model.trim() }));
  }

  setLinkSummarySettings(options: { automatically: boolean; length: UrlSummaryLength }): void {
    this.mutate(() => ({ autoSummarizeLinks: options.automatically, linkSummaryLength: options.length }));
  }

  setLlmRewriteTasks(tasks: readonly NoteRewriteTask[]): void {
    this.mutate(() => ({ llmRewriteTasks: [...tasks] }));
  }

  setLlmBehavior(options: { prompt: string; create: boolean; edit: boolean; organize: boolean }): void {
    this.mutate(() => ({
      llmPrompt: options.prompt.trim(),
      llmChatCreateEnabled: options.create,
      llmChatEditEnabled: options.edit,
      llmChatOrganizeEnabled: options.organize,
    }));
  }

  /** Replace every connector value (missing keys become empty). */
  setNotifyValues(values: Readonly<Record<string, string>>): void {
    this.mutate(() => {
      const next: Record<string, string> = {};
      for (const key of NOTIFY_FIELD_KEYS) {
        next[key] = (values[key] ?? "").trim();
      }
      return { notifyValues: next };
    });
  }

  setReminderNotificationsEnabled(value: boolean): void {
    this.mutate(() => ({ reminderNotificationsEnabled: value }));
  }

  setDeviceNotificationsEnabled(value: boolean): void {
    this.mutate(() => ({ deviceNotificationsEnabled: value }));
  }

  addPaletteColor(name: string, light: string, dark: string): void {
    const l = normalizeHex(light);
    const d = normalizeHex(dark);
    if (!l || !d) {
      return;
    }
    const key = `custom-${Date.now()}-${this.customCounter++}`;
    this.mutate((s) => ({ palette: [...s.palette, { key, name: name.trim() || L10n.current.colorCustom, light: l, dark: d }] }));
  }

  updatePaletteColor(key: string, changes: { name?: string; light?: string; dark?: string }): void {
    this.mutate((s) => ({
      palette: s.palette.map((e) =>
        e.key === key
          ? {
              ...e,
              name: changes.name ?? e.name,
              light: normalizeHex(changes.light) ?? e.light,
              dark: normalizeHex(changes.dark) ?? e.dark,
            }
          : e,
      ),
    }));
  }

  removePaletteColor(key: string): void {
    this.mutate((s) => ({ palette: s.palette.filter((e) => e.key !== key) }));
  }

  resetPalette(): void {
    this.mutate(() => ({ palette: DEFAULT_PALETTE }));
  }

  // -- saved places and personal place reminders -----------------------------

  addSavedLocation(place: Omit<SavedLocation, "id">): SavedLocation {
    const location: SavedLocation = { ...place, id: `location-${Date.now()}-${this.customCounter++}`, name: place.name.trim() };
    if (!isValidLocation(location)) {
      throw new RangeError("Invalid saved location");
    }
    this.mutate((s) => ({ savedLocations: [...s.savedLocations, location] }));
    return location;
  }

  updateSavedLocation(id: string, place: Omit<SavedLocation, "id">): void {
    if (!savedLocationById(this.state, id)) {
      return;
    }
    const updated: SavedLocation = { ...place, id, name: place.name.trim() };
    if (!isValidLocation(updated)) {
      throw new RangeError("Invalid saved location");
    }
    this.mutate((s) => ({ savedLocations: s.savedLocations.map((l) => (l.id === id ? updated : l)) }));
  }

  /** Removes the place and every reminder that used it. */
  removeSavedLocation(id: string): void {
    this.mutate((s) => ({
      savedLocations: s.savedLocations.filter((l) => l.id !== id),
      locationReminders: s.locationReminders.filter((r) => r.locationId !== id),
    }));
  }

  /** False when the place is unknown or the cap is reached, so the caller can explain. */
  setLocationReminder(noteId: string, locationId: string, trigger: LocationTrigger, repeats = false): boolean {
    if (!savedLocationById(this.state, locationId)) {
      return false;
    }
    const replacing = locationReminderForNote(this.state, noteId) !== null;
    if (!replacing && this.state.locationReminders.length >= LOCATION_REMINDER_CAP) {
      return false;
    }
    this.mutate((s) => ({
      locationReminders: [...s.locationReminders.filter((r) => r.noteId !== noteId), { noteId, locationId, trigger, repeats }],
    }));
    return true;
  }

  removeLocationReminder(noteId: string): void {
    this.removeLocationReminders(new Set([noteId]));
  }

  /** Drop the location reminders of [noteIds], keeping the document tidy. */
  removeLocationReminders(noteIds: ReadonlySet<string>): void {
    if (!this.state.locationReminders.some((r) => noteIds.has(r.noteId))) {
      return;
    }
    this.mutate((s) => ({ locationReminders: s.locationReminders.filter((r) => !noteIds.has(r.noteId)) }));
  }

  dispose(): void {
    this.disposed = true;
    if (this.saveTimer !== null) {
      clearTimeout(this.saveTimer);
    }
  }
}
