"use client";

import { createContext, useContext, useMemo, useSyncExternalStore, type ReactNode } from "react";
import type { Api } from "@/lib/api/client";
import { type Label, type Note, type Stage } from "@/lib/models/note";
import type { NoteCollection, SavedView, Workspace, WorkspaceAi } from "@/lib/models/workspace";
import { NO_WORKSPACE_AI } from "@/lib/models/workspace";
import type { Board } from "@/lib/state/board-layout";
import { availabilityEqual, noteAvailability, type NoteAvailability } from "@/lib/state/note-availability";
import type { SortMode, ViewSelection } from "@/lib/state/note-collection";
import { placeReminders, type PlaceReminder, type ReminderOccurrence } from "@/lib/state/reminder-agenda";
import type { SyncIssue } from "@/lib/state/sync-issue";
import { listEqual } from "@/lib/util/list";
import { computeWorkspaceStats, type WorkspaceStats } from "@/lib/util/workspace-stats";
import type { AuthState, AuthStore } from "./auth-store";
import type { LinkPreviewCache } from "./link-preview-cache";
import type { NotesState, NotesStore } from "./notes-store";
import {
  activeCollectionOf,
  activeLayoutOf,
  activeSortOf,
  activeWorkspaceOf,
  boardOf,
  boardsEqual,
  collectionLabelsOf,
  composeLabelIdsOf,
  effectiveQueryOf,
  elsewhereEqual,
  elsewhereOf,
  highlightQueryOf,
  labelsOf,
  occurrencesEqual,
  templatesOf,
  reminderNotesOf,
  remindersOf,
  sectionIds,
  sectionIdsEqual,
  sectionsOf,
  semanticActiveOf,
  stagesOfCollection,
  viewSelectionOf,
  workspaceOf,
  type ElsewhereGroup,
  type SectionIds,
} from "./selectors";
import type { Session } from "./session";
import type { LocationReminder, SavedLocation } from "@/lib/models/saved-location";
import type { SettingsStore } from "./settings-store";
import { locationReminderForNote, savedLocationById, semanticSearchIn, type SettingsState } from "./settings-state";
import type { UiController, UiState } from "./ui-store";
import { useStorePairSelector, useStoreSelector } from "./use-store";

// React access to the stores: providers, controller hooks (for actions and
// imperative queries), and narrow selector hooks that re-render only when
// their slice changes.

const AuthContext = createContext<AuthStore | null>(null);
const SessionContext = createContext<Session | null>(null);

export function AuthProvider({ auth, children }: { auth: AuthStore; children: ReactNode }) {
  return <AuthContext.Provider value={auth}>{children}</AuthContext.Provider>;
}

export function SessionProvider({ session, children }: { session: Session; children: ReactNode }) {
  return <SessionContext.Provider value={session}>{children}</SessionContext.Provider>;
}

// -- controllers ----------------------------------------------------------------

export function useAuthController(): AuthStore {
  const auth = useContext(AuthContext);
  if (!auth) {
    throw new Error("useAuthController outside AuthProvider");
  }
  return auth;
}

export function useSession(): Session {
  const session = useContext(SessionContext);
  if (!session) {
    throw new Error("useSession outside SessionProvider (signed-in screens only)");
  }
  return session;
}

/** The session if one exists (signed in), else null. */
export function useOptionalSession(): Session | null {
  return useContext(SessionContext);
}

export const useNotesController = (): NotesStore => useSession().notes;
export const useSettingsController = (): SettingsStore => useSession().settings;
export const useUiController = (): UiController => useSession().ui;
export const useLinkPreviews = (): LinkPreviewCache => useSession().linkPreviews;
export const useApi = (): Api => useSession().api;

/**
 * A loadable URL for [userId]'s profile picture at [version] (the `avatar` on
 * `UserRef`/`AuthUser`), or null while it loads, when there is none, or when
 * [version] is null. Feed it to `UserAvatar`'s `src`.
 */
export function useAvatarUrl(userId: string | null | undefined, version: number | null | undefined): string | null {
  const avatars = useSession().avatars;
  const read = (): string | null => (userId && version != null ? (avatars.url(userId, version) ?? null) : null);
  return useSyncExternalStore(avatars.subscribe, read, read);
}

// -- generic selectors ----------------------------------------------------------

export function useAuth<R>(selector: (s: AuthState) => R, isEqual?: (a: R, b: R) => boolean): R {
  return useStoreSelector(useAuthController().store, selector, isEqual);
}

export function useNotesSelector<R>(selector: (s: NotesState) => R, isEqual?: (a: R, b: R) => boolean, deps: readonly unknown[] = []): R {
  return useStoreSelector(useNotesController().store, selector, isEqual, deps);
}

export function useSettings<R>(selector: (s: SettingsState) => R, isEqual?: (a: R, b: R) => boolean): R {
  return useStoreSelector(useSettingsController().store, selector, isEqual);
}

export function useUi<R>(selector: (s: UiState) => R, isEqual?: (a: R, b: R) => boolean): R {
  return useStoreSelector(useUiController().store, selector, isEqual);
}

/** A selector over notes and ui together (most navigation-aware reads). */
export function useNav<R>(selector: (notes: NotesState, ui: UiState) => R, isEqual?: (a: R, b: R) => boolean, deps: readonly unknown[] = []): R {
  const session = useSession();
  return useStorePairSelector(session.notes.store, session.ui.store, selector, isEqual, deps);
}

// -- notes ----------------------------------------------------------------------

/** One note by id (the stored copy); null when absent. */
export function useNote(id: string | null | undefined): Note | null {
  return useNotesSelector((s) => (id ? (s.notes[id] ?? null) : null), Object.is, [id]);
}

/** The stored notes with [ids], in that order; ids that vanished are skipped. */
export function useNotesByIds(ids: readonly string[]): Note[] {
  return useNotesSelector((s) => ids.map((id) => s.notes[id]).filter((n): n is Note => n !== undefined), listEqual, [ids.join("|")]);
}

/** Whether the open workspace is searched by meaning, for someone who left that on. */
export function useSemanticSearch(): boolean {
  const ai = useAiIn(useUi((s) => s.activeWorkspaceId));
  return useSettings((s) => semanticSearchIn(s, ai));
}

/** The same, with the search box's own "rank by meaning" on. */
export function useRankByMeaning(): boolean {
  const available = useSemanticSearch();
  return useSettings((s) => s.semanticRanking) && available;
}

/** Pinned and other note ids for the current destination, search, sort and ranking. */
export function useVisibleNoteIds(): SectionIds {
  const session = useSession();
  const ranking = useRankByMeaning();
  return useStorePairSelector(
    session.notes.store,
    session.ui.store,
    (notes, ui) => sectionIds(sectionsOf(notes, ui, session.userId, ranking)),
    sectionIdsEqual,
    [ranking],
  );
}

/** What the search also finds in the workspace's other collections. */
export function useElsewhere(): readonly ElsewhereGroup[] {
  const session = useSession();
  const ranking = useRankByMeaning();
  return useStorePairSelector(session.notes.store, session.ui.store, (notes, ui) => elsewhereOf(notes, ui, session.userId, ranking), elsewhereEqual, [ranking]);
}

/** The active collection's board for the current search. */
export function useBoard(showAllUnassigned = false): Board {
  const { userId } = useSession();
  const ranking = useRankByMeaning();
  return useNav((notes, ui) => boardOf(notes, ui, userId, ranking, showAllUnassigned), boardsEqual, [ranking, showAllUnassigned]);
}

/** Stored reminders in the open workspace matching the search, soonest first. */
export function useReminderOccurrences(): ReminderOccurrence[] {
  const { userId } = useSession();
  return useNav((notes, ui) => remindersOf(notes, ui, userId), occurrencesEqual);
}

/** Notes reminded at a saved place, among those the Reminders view draws from. */
export function usePlaceReminders(): PlaceReminder[] {
  const { userId } = useSession();
  const visible = useNav((notes, ui) => reminderNotesOf(notes, ui, userId), listEqual);
  const reminders = useSettings((s) => s.locationReminders);
  const places = useSettings((s) => s.savedLocations);
  return useMemo(() => placeReminders(visible, reminders, places), [visible, reminders, places]);
}

/** The note's personal place reminder, and the place it watches. */
export function usePlaceReminder(id: string | null | undefined): { reminder: LocationReminder | null; location: SavedLocation | null } {
  const store = useSettingsController().store;
  const reminder = useStoreSelector(store, (s) => locationReminderForNote(s, id), Object.is, [id]);
  const location = useStoreSelector(store, (s) => savedLocationById(s, reminder?.locationId), Object.is, [reminder]);
  return { reminder, location };
}

export function useIsDraft(id: string): boolean {
  return useNotesSelector((s) => id in s.drafts, Object.is, [id]);
}

export function useIsRewriting(id: string): boolean {
  return useNotesSelector((s) => id in s.rewriting, Object.is, [id]);
}

/** Ids of notes linking to [id], most recently edited first. */
export function useBacklinkIds(id: string): readonly string[] {
  const notes = useNotesController();
  return useNotesSelector(() => notes.backlinks(id).map((n) => n.id), listEqual, [id]);
}

/** Which actions [id] offers; a null id is the editor's unsaved draft. */
export function useNoteAvailability(id: string | null): NoteAvailability {
  const notes = useNotesController();
  return useNotesSelector(() => noteAvailability(notes, id === null ? null : notes.noteById(id)), availabilityEqual, [id]);
}

// -- taxonomy and workspaces ------------------------------------------------------

export function useWorkspaces(): readonly Workspace[] {
  return useNotesSelector((s) => s.workspaces);
}

export function useWorkspace(id: string | null | undefined): Workspace | null {
  return useNotesSelector((s) => workspaceOf(s, id), Object.is, [id]);
}

export function useActiveWorkspace(): Workspace | null {
  return useNav(activeWorkspaceOf);
}

export function useActiveCollection(): NoteCollection | null {
  return useNav(activeCollectionOf);
}

export function useCollections(): readonly NoteCollection[] {
  return useNav((notes, ui) => activeWorkspaceOf(notes, ui)?.collections ?? EMPTY);
}

/**
 * With no argument, the labels the open collection offers (the sidebar, search
 * filters, quick add). With [workspaceId], every label of that workspace,
 * whatever collection it is limited to (label management).
 */
export function useLabels(workspaceId?: string | null): readonly Label[] {
  return useNav((notes, ui) => (workspaceId === undefined ? collectionLabelsOf(notes, ui) : labelsOf(notes, workspaceId)), listEqual, [workspaceId]);
}

/** Labels note [id] may carry where it is filed (the label picker). */
export function useLabelsForNote(id: string | null): readonly Label[] {
  const notes = useNotesController();
  return useNotesSelector(
    () => {
      const note = id === null ? null : notes.noteById(id);
      return note ? notes.labelsForNote(note) : EMPTY;
    },
    listEqual,
    [id],
  );
}

export function useLabel(id: string | null | undefined): Label | null {
  return useNotesSelector((s) => s.labels.find((l) => l.id === id) ?? null, Object.is, [id]);
}

/** Columns of the active collection, left to right. */
export function useStages(): readonly Stage[] {
  return useNav((notes, ui) => stagesOfCollection(notes, ui.activeWorkspaceId, activeCollectionOf(notes, ui)?.id ?? null), listEqual);
}

/** Column choices for one note (its own collection's columns). */
export function useStagesForNote(id: string | null): readonly Stage[] {
  const notes = useNotesController();
  return useNotesSelector(() => notes.stagesForNote(id === null ? null : notes.noteById(id)), listEqual, [id]);
}

export function useSavedViews(): readonly SavedView[] {
  return useNav((notes, ui) => activeWorkspaceOf(notes, ui)?.savedViews ?? EMPTY);
}

/** The AI in workspace [id] (none for a workspace this user is not in). */
export function useAiIn(workspaceId: string | null | undefined): WorkspaceAi {
  return useNotesSelector((s) => workspaceOf(s, workspaceId)?.ai ?? NO_WORKSPACE_AI, Object.is, [workspaceId]);
}

// -- sync -------------------------------------------------------------------------

export function useSyncIssues(): readonly SyncIssue[] {
  return useNotesSelector((s) => s.syncIssues);
}

/** The first load is still running with nothing cached to show. */
export function useNotesLoading(): boolean {
  return useNotesSelector((s) => s.loading);
}

// -- navigation -------------------------------------------------------------------

/** The view the destination resolves to (notes become board for a board collection). */
export function useViewSelection(): ViewSelection {
  return useNav(viewSelectionOf, (a, b) => a.view === b.view && a.labelId === b.labelId && a.savedViewId === b.savedViewId);
}

/** The active collection's layout: local override, else shared. */
export function useActiveLayout(): string {
  return useNav(activeLayoutOf);
}

export function useActiveSort(): SortMode {
  return useNav(activeSortOf);
}

/** The query that filters the view (smart view or label prefix plus the box). */
export function useEffectiveQuery(): string {
  return useNav(effectiveQueryOf);
}

/** The free words to highlight in cards. */
export function useHighlightQuery(): string {
  return useNav(highlightQueryOf);
}

/** Whether semantic ranking is shaping the current view. */
export function useSemanticActive(): boolean {
  const ranking = useRankByMeaning();
  return useNav((notes, ui) => semanticActiveOf(notes, ui, ranking), Object.is, [ranking]);
}

/** Labels a note composed now should carry (the open label view's), else none. */
export function useComposeLabelIds(): readonly string[] {
  return useUi(composeLabelIdsOf, listEqual);
}

/** The open workspace's templates, as their page orders them. */
export function useTemplates(): readonly Note[] {
  return useNav((n, u) => templatesOf(n, u.activeWorkspaceId), listEqual);
}

/** Whether there is a template to start a note from. */
export function useHasTemplates(): boolean {
  return useNav((n, u) => templatesOf(n, u.activeWorkspaceId).length > 0);
}

/** Everything a workspace holds, counted (the stats screen). Recomputed as notes change. */
export function useWorkspaceStats(workspaceId: string): WorkspaceStats {
  const notes = useNotesController();
  return useNotesSelector(
    () =>
      computeWorkspaceStats({
        notes: notes.notesInWorkspace(workspaceId),
        labels: notes.labelsInWorkspace(workspaceId),
        stages: notes.stagesInWorkspace(workspaceId),
        now: new Date(),
      }),
    Object.is,
    [workspaceId],
  );
}

export function useSelectedIds(): readonly string[] {
  return useUi((s) => s.selectedIds);
}

const EMPTY: readonly never[] = [];
