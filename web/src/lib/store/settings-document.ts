import {
  DEFAULT_REWRITE_TASKS,
  NOTIFY_FIELD_KEYS,
  locationReminderToJson,
  parseLocationReminder,
  parseRewriteTask,
  parseSavedLocation,
  savedLocationToJson,
  type LocationReminder,
  type NoteRewriteTask,
  type SavedLocation,
} from "@/lib/models";
import { appLanguageFromWire } from "@/lib/i18n";
import { SERVICE_SETTINGS_KEYS } from "@/lib/models/account-service";
import { NOTE_KINDS, type NoteKind } from "@/lib/models/note";
import type { PaletteEntry } from "@/lib/theme/palette";
import { asArray, asObject, type JsonObject } from "@/lib/util/json";
import { APP_FONTS, DATE_FORMATS, GRID_DENSITIES, GRID_WIDTHS, type BoardExit, type ThemeMode } from "./settings-options";
import { DEFAULT_ACCENT, normalizeHex, parsePaletteEntry, type SettingsState } from "./settings-state";

function oneOf<T extends string>(value: unknown, options: readonly { id: T }[], fallback: T): T {
  return options.find((o) => o.id === value)?.id ?? fallback;
}

/** Overlay managed values so the UI shows what the server will use. Secrets blank. */
export function applyManaged(s: SettingsState): SettingsState {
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

export function readSettingsDoc(s: SettingsState, json: JsonObject): SettingsState {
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
  const serviceValues = Object.fromEntries(SERVICE_SETTINGS_KEYS.map((key) => [key, trimmed(key)]));
  const llmBaseUrl = trimmed("llm_base_url");
  const llmApiKey = trimmed("llm_api_key");
  const llmModel = trimmed("llm_model");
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
    showCheckedItems: json.show_checked_items === true,
    serviceValues,
    llmBaseUrl,
    llmApiKey,
    llmModel,
    llmPrompt: trimmed("llm_prompt"),
    autoSummarizeLinks: json.auto_summarize_links === true,
    linkSummaryLength: summary === "medium" || summary === "long" ? summary : "short",
    llmRewriteTasks,
    llmTranscriptTask: trimmed("llm_transcript_task"),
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
export function writeSettingsDoc(s: SettingsState, ownManagedValues: Readonly<Record<string, string>>): JsonObject {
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
    show_checked_items: s.showCheckedItems,
    transcribe_audio: s.transcribeAudio,
    llm_base_url: s.llmBaseUrl,
    llm_api_key: s.llmApiKey,
    llm_model: s.llmModel,
    llm_prompt: s.llmPrompt,
    auto_summarize_links: s.autoSummarizeLinks,
    link_summary_length: s.linkSummaryLength,
    llm_rewrite_tasks: s.llmRewriteTasks.map((t) => ({ id: t.id, name: t.name, prompt: t.prompt })),
    llm_transcript_task: s.llmTranscriptTask,
    llm_chat_create: s.llmChatCreateEnabled,
    llm_chat_edit: s.llmChatEditEnabled,
    llm_chat_organize: s.llmChatOrganizeEnabled,
    chat_read_only: s.chatReadOnly,
  };
  for (const key of SERVICE_SETTINGS_KEYS) {
    doc[key] = s.serviceValues[key] ?? "";
  }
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
    if (key in ownManagedValues) {
      doc[key] = ownManagedValues[key] ?? "";
    }
  }
  return doc;
}
