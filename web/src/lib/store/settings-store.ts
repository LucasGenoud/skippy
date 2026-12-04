import { createStore, type StoreApi } from "zustand/vanilla";
import type { Api } from "@/lib/api/client";
import {
  DEFAULT_REWRITE_TASKS,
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
  type SavedLocation,
  type NoteRewriteTask,
  type UrlSummaryLength,
} from "@/lib/models";
import { appLanguageFromWire, L10n, type AppLanguage } from "@/lib/i18n";
import { NOTE_KINDS, type NoteKind } from "@/lib/models/note";
import { DEFAULT_PALETTE, type PaletteEntry } from "@/lib/theme/palette";
import { asArray, asObject, type JsonObject } from "@/lib/util/json";
import {
  APP_FONTS,
  type AppDateFormat,
  type AppFont,
  type BoardExit,
  DATE_FORMATS,
  GRID_DENSITIES,
  GRID_WIDTHS,
  type GridDensity,
  type GridWidth,
  type ThemeMode,
} from "./settings-options";
import {
  DEFAULT_ACCENT,
  DEFAULT_SETTINGS,
  type SettingsState,
  locationReminderForNote,
  normalizeHex,
  parsePaletteEntry,
  savedLocationById,
} from "./settings-state";

// Per-user preferences, synced to the server as an opaque JSON document so
// they follow the user across devices. Ported from `state/settings_store.dart`:
// defaults, load, `toJson`, every mutation, the managed overlay with
// `_ownManagedValues`, and the retrying debounced save.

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
    const llmRewriteTasks = Array.isArray(rawTasks) ? rawTasks.map(parseRewriteTask).filter((t): t is NoteRewriteTask => t !== null) : DEFAULT_REWRITE_TASKS;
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
    const defaultNoteKind: NoteKind = wantedKind === undefined || wantedKind === "audio" || hiddenNoteKinds.includes(wantedKind) ? "text" : wantedKind;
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
