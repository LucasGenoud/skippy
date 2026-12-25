"use client";

import { useState, type ReactNode } from "react";
import {
  ArrowUpDown,
  AutoBrightness,
  CircleAlert,
  CloudCheck,
  CloudOff,
  LogOut,
  Moon,
  RoundedCloudCheck,
  RoundedCloudOff,
  RoundedError,
  RoundedSync,
  Settings,
  Share,
  Sun,
  type LucideIcon,
} from "@/lib/theme/material-icons";
import { AnimatePresence, motion, useReducedMotion } from "motion/react";
import { cn } from "cn";
import { IconButton } from "@/components/common/icon-button";
import { UserAvatar } from "@/components/common/user-avatar";
import { MenuLabel } from "@/components/common/menu-label";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuLabel,
  DropdownMenuRadioGroup,
  DropdownMenuRadioItem,
  DropdownMenuSeparator,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip";
import { useT, type Messages } from "@/lib/i18n";
import { navigate } from "@/lib/router";
import { SORT_MODES, type SortMode } from "@/lib/state/note-collection";
import {
  useActiveCollection,
  useActiveLayout,
  useActiveWorkspace,
  useActiveSort,
  useAuth,
  useAuthController,
  useAvatarUrl,
  useLabel,
  useNotesSelector,
  useSession,
  useSettings,
  useSettingsController,
  useUiController,
  useViewSelection,
  type SyncStatus,
  type ThemeMode,
} from "@/lib/store";
import { TRANSITION, transitionFor } from "@/lib/theme/motion";
import { isWorkspaceOwnedBy } from "@/lib/models/workspace";
import { useShellDialogs } from "./shell-dialogs";
import { accountLabel, syncMenuLabel } from "./sync-rules";
import { viewLink } from "./view-rules";
import { ViewLinkDialog, type PublicLinkTarget } from "@/features/editor/public-link-dialog";

/** A sort mode's name (`_sortModes`). */
function sortLabel(mode: SortMode, t: Messages): string {
  switch (mode) {
    case "custom":
      return t.sortCustom;
    case "edited":
      return t.sortEdited;
    case "newest":
      return t.sortNewest;
    case "oldest":
      return t.sortOldest;
    case "reminder":
      return t.sortReminder;
  }
}

const THEME: Record<ThemeMode, { icon: LucideIcon; label: (t: Messages) => string }> = {
  system: { icon: AutoBrightness, label: (t) => t.settingsThemeAuto },
  light: { icon: Sun, label: (t) => t.settingsThemeLight },
  dark: { icon: Moon, label: (t) => t.settingsThemeDark },
};

/** Sorting and the grid/list switch apply to a collection's own grid only; All notes keeps its own order. */
function useGridControls(): { collectionId: string | null; layout: string; grid: boolean } {
  const collection = useActiveCollection();
  const layout = useActiveLayout();
  const view = useViewSelection().view;
  const grid = collection !== null && layout !== "board" && view !== "reminders";
  return { collectionId: view === "all" ? null : (collection?.id ?? null), layout, grid };
}

/** Sort override for the open collection; anything but custom order stops drag reordering. */
export function SortMenu() {
  const t = useT();
  const ui = useUiController();
  const sort = useActiveSort();
  const { collectionId } = useGridControls();
  if (collectionId === null) {
    return null;
  }
  return (
    <DropdownMenu>
      <Tooltip>
        <TooltipTrigger asChild>
          <DropdownMenuTrigger asChild>
            <button
              type="button"
              aria-label={t.sortBy}
              className={cn(
                "inline-flex size-9 items-center justify-center rounded-md text-on-surface-variant transition-colors duration-150 ease-standard outline-none hover:bg-hover focus-visible:ring-[3px] focus-visible:ring-ring/50 data-[state=open]:bg-hover",
                sort !== "custom" && "text-primary",
              )}
            >
              <ArrowUpDown className="size-5" />
            </button>
          </DropdownMenuTrigger>
        </TooltipTrigger>
        <TooltipContent>
          {t.sortBy}: {sortLabel(sort, t)}
        </TooltipContent>
      </Tooltip>
      <DropdownMenuContent align="end">
        <DropdownMenuLabel>{t.sortBy}</DropdownMenuLabel>
        <SortItems collectionId={collectionId} sort={sort} onPick={(mode) => ui.setSortOverride(collectionId, mode)} />
      </DropdownMenuContent>
    </DropdownMenu>
  );
}

function SortItems({ sort, onPick }: { collectionId: string; sort: SortMode; onPick(mode: SortMode): void }) {
  const t = useT();
  return (
    <DropdownMenuRadioGroup value={sort} onValueChange={(v) => onPick(v as SortMode)}>
      {SORT_MODES.map((mode) => (
        <DropdownMenuRadioItem key={mode} value={mode}>
          {sortLabel(mode, t)}
        </DropdownMenuRadioItem>
      ))}
    </DropdownMenuRadioGroup>
  );
}

/** The link "Share this view" would publish for the open view, or null when it is private. */
function useViewLink(): PublicLinkTarget | null {
  const selection = useViewSelection();
  const workspace = useActiveWorkspace();
  const collection = useActiveCollection();
  const label = useLabel(selection.labelId);
  const { userId } = useSession();
  return viewLink(selection, {
    workspace: workspace ? { id: workspace.id, name: workspace.name, owned: isWorkspaceOwnedBy(workspace, userId) } : null,
    collection: collection ? { id: collection.id, name: collection.name } : null,
    label: label ? { id: label.id, name: label.name } : null,
  });
}

/**
 * Opens the public-link dialog for the open view. The target is taken when
 * the dialog opens, so it stays put while the dialog is up.
 */
function useShareView(): { share: (() => void) | null; dialog: ReactNode } {
  const link = useViewLink();
  const [target, setTarget] = useState<PublicLinkTarget | null>(null);
  const dialog = target ? <ViewLinkDialog target={target} open onOpenChange={(open) => !open && setTarget(null)} /> : null;
  return { share: link ? () => setTarget(link) : null, dialog };
}

/** "Share this view" (`HomeTopBar`): publishes the open collection, board or label. */
export function ShareViewButton() {
  const t = useT();
  const { share, dialog } = useShareView();
  const reduced = useReducedMotion();
  return (
    <>
      <AnimatePresence initial={false}>
        {share ? (
          <motion.span
            key="share-view"
            className="inline-flex"
            initial={{ opacity: 0, scale: 0.6 }}
            animate={{ opacity: 1, scale: 1 }}
            exit={{ opacity: 0, scale: 0.6 }}
            transition={transitionFor(TRANSITION.fast, reduced)}
          >
            <IconButton label={t.shareThisView} icon={<Share />} onClick={share} />
          </motion.span>
        ) : null}
      </AnimatePresence>
      {dialog}
    </>
  );
}

/** Shows the current theme; a tap cycles to the next (matches Settings, Appearance). */
export function ThemeToggle() {
  const t = useT();
  const mode = useSettings((s) => s.themeMode);
  const settings = useSettingsController();
  const reduced = useReducedMotion();
  const { icon: Icon, label } = THEME[mode];
  return (
    <IconButton
      label={t.themeTapToChange(label(t))}
      onClick={() => settings.cycleThemeMode()}
      icon={
        <span className="inline-grid">
          <AnimatePresence initial={false}>
            <motion.span
              key={mode}
              className="[grid-area:1/1]"
              initial={{ opacity: 0, rotate: -50 }}
              animate={{ opacity: 1, rotate: 0 }}
              exit={{ opacity: 0, rotate: 50 }}
              transition={transitionFor(TRANSITION.base, reduced)}
            >
              <Icon className="size-5" />
            </motion.span>
          </AnimatePresence>
        </span>
      }
    />
  );
}

/**
 * The avatar and its menu: who is signed in, how sync stands, settings and
 * sign-out. On a phone it also holds share, sort and theme, which the bar
 * has no room for (`_UserAvatarMenu`).
 */
export function UserMenu({ variant }: { variant: "wide" | "compact" }) {
  const t = useT();
  const auth = useAuthController();
  const user = useAuth((s) => s.user);
  const activeUrl = useAuth((s) => s.activeUrl);
  const settings = useSettingsController();
  const mode = useSettings((s) => s.themeMode);
  const ui = useUiController();
  const sort = useActiveSort();
  const dialogs = useShellDialogs();
  const { share, dialog } = useShareView();
  const { collectionId } = useGridControls();
  const status = useNotesSelector((s) => s.syncStatus);
  const pending = useNotesSelector((s) => s.pendingChanges);
  const issues = useNotesSelector((s) => s.syncIssues.length);
  const cacheFailure = useNotesSelector((s) => s.cacheFailure !== null);
  const avatar = useAvatarUrl(user?.id, user?.avatar);
  const name = user?.name ?? "";
  const facts = { status, pending, issues, cacheFailure };
  const syncLabel = syncMenuLabel(facts, t);
  const trouble = issues > 0 || cacheFailure;
  const theme = THEME[mode];

  return (
    <>
      <DropdownMenu>
        <DropdownMenuTrigger
          aria-label={accountLabel(name, facts, t)}
          className="inline-flex size-12 shrink-0 items-center justify-center rounded-full outline-none focus-visible:ring-[3px] focus-visible:ring-ring/50"
        >
          <span className="relative inline-flex">
            <UserAvatar name={name} src={avatar} size={36} tone="accent" className="font-semibold" />
            <SyncBadge status={status} />
          </span>
        </DropdownMenuTrigger>
        <DropdownMenuContent align="end" className="w-64">
          <div className="flex items-center gap-3 px-2.5 py-2">
            <UserAvatar name={name} src={avatar} size={36} tone="accent" className="font-semibold" />
            <span className="flex min-w-0 flex-col">
              <span className="truncate text-sm font-semibold text-on-surface">{name}</span>
              <span className="truncate text-2xs text-on-surface-variant">{user?.email ?? activeUrl}</span>
            </span>
          </div>
          <DropdownMenuSeparator />
          <DropdownMenuItem onSelect={() => dialogs.open({ type: "sync" })}>
            {trouble ? <CircleAlert className="text-error!" /> : status === "offline" ? <CloudOff /> : <CloudCheck />}
            <MenuLabel label={syncLabel} hint={!trouble && pending > 0 ? t.pendingChanges(pending) : undefined} />
          </DropdownMenuItem>
          <DropdownMenuItem onSelect={() => navigate({ name: "settings", page: null })}>
            <Settings />
            <MenuLabel label={t.settings} hint={t.settingsMenuHint} />
          </DropdownMenuItem>
          {variant === "compact" ? (
            <>
              {share ? (
                <DropdownMenuItem onSelect={share}>
                  <Share />
                  <MenuLabel label={t.shareThisView} hint={t.asPublicLink} />
                </DropdownMenuItem>
              ) : null}
              <DropdownMenuItem onSelect={() => settings.cycleThemeMode()}>
                <theme.icon />
                <MenuLabel label={t.themeIs(theme.label(t))} />
              </DropdownMenuItem>
              {collectionId !== null ? (
                <>
                  <DropdownMenuSeparator />
                  <DropdownMenuLabel>{t.sortBy}</DropdownMenuLabel>
                  <SortItems collectionId={collectionId} sort={sort} onPick={(m) => ui.setSortOverride(collectionId, m)} />
                </>
              ) : null}
            </>
          ) : null}
          <DropdownMenuSeparator />
          <DropdownMenuItem variant="destructive" onSelect={() => auth.signOut()}>
            <LogOut />
            {t.signOut}
          </DropdownMenuItem>
        </DropdownMenuContent>
      </DropdownMenu>
      {dialog}
    </>
  );
}

const SYNC_BADGES = {
  offline: { icon: RoundedCloudOff, color: "text-error", hint: "offlineWillSyncShort" },
  failed: { icon: RoundedError, color: "text-error", hint: "changesNeedAttentionShort" },
  connecting: { icon: RoundedSync, color: "text-primary", hint: "connecting" },
  syncing: { icon: RoundedSync, color: "text-primary", hint: "syncing" },
  synced: { icon: RoundedCloudCheck, color: "text-[#34A853]", hint: "allChangesSaved" },
} as const;

function SyncBadge({ status }: { status: SyncStatus }) {
  const t = useT();
  const { icon: Icon, color, hint } = SYNC_BADGES[status];
  const spinning = status === "syncing" || status === "connecting";
  return (
    <span aria-hidden title={t[hint]} className={cn("absolute -right-0.5 -bottom-0.5 inline-flex drop-shadow-[0_0_2px_#0004]", color)}>
      <Icon className={cn("size-[13px]", spinning && "motion-safe:animate-spin-pulse")} />
    </span>
  );
}
