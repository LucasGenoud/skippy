// The store layer in one import: hooks, controllers' types, and selectors.
export * from "./hooks";
export type { NotesState, NotesData, SyncStatus, EditPace, FinalizeMode, EditingStart, NotesStore } from "./notes-store";
export type { SettingsStore } from "./settings-store";
export type { ThemeMode, AppFont, AppDateFormat, GridDensity, GridWidth, BoardExit } from "./settings-options";
export { APP_FONTS, DATE_FORMATS, GRID_DENSITIES, GRID_WIDTHS } from "./settings-options";
export type { SettingsState } from "./settings-state";
export {
  DEFAULT_ACCENT,
  SETTINGS_DOCUMENT_MAX_BYTES,
  semanticSearchIn,
  serverHas,
  serviceRunsIn,
  llmConfigured,
  isManaged,
  notifyConfigured,
  configuredNotifyChannels,
  boardExitsFor,
  resolveNoteColor,
  paletteLabel,
  transcribesAudioIn,
  offersKind,
  firstWeekday,
  savedLocationById,
  locationReminderForNote,
} from "./settings-state";
export { formatClock, formatDate, reminderLabel, editedLabel } from "./settings-format";
export { DEFAULT_PALETTE, paletteFill, type PaletteEntry } from "@/lib/theme/palette";
export type { UiState, SemanticState, Destination, UiController } from "./ui-store";
export { selectionForDestination, isWorkspaceWide } from "./ui-store";
export type { AuthState, AuthStatus, AuthStore } from "./auth-store";
export type { Session } from "./session";
export type { LinkPreviewCache } from "./link-preview-cache";
export * from "./selectors";
