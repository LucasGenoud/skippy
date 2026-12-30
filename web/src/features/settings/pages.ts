"use client";

import { Bell, Bot, Info, Link2, Mic, Package, Palette, ScanSearch, Sparkles, User, type LucideIcon } from "@/lib/theme/material-icons";
import { L10n, useT, type Messages } from "@/lib/i18n";
import { navigate, SETTINGS_PAGES, settingsParent, type SettingsPageId } from "@/lib/router";
import { mediaMatches, SPLIT_QUERY } from "@/hooks/use-media-query";
import { GRID_DENSITIES, llmConfigured, notifyConfigured, useAuth, useSettings, type SettingsState } from "@/lib/store";
import { CLIENT_VERSION } from "./kit/version";

// The settings pages (`SettingsPage` in settings_pages.dart): grouped by what
// someone comes looking for, each with an icon and a one-line summary of where
// things stand. A page may hold a few of its own, one level down and no
// further. Workspace settings live on each workspace's own page.

/** The pages the index lists: every one that no other page opens. */
export const INDEX_PAGES = SETTINGS_PAGES.filter((p) => settingsParent(p.id) === null);
export type IndexPageId = Exclude<SettingsPageId, `ai-${string}`>;

/** Beside the index a page swaps in place; on a phone it is a step deeper. */
export function openSettingsPage(page: SettingsPageId): void {
  navigate({ name: "settings", page }, { replace: mediaMatches(SPLIT_QUERY) });
}

export const PAGE_ICONS: Record<SettingsPageId, LucideIcon> = {
  account: User,
  appearance: Palette,
  reminders: Bell,
  ai: Sparkles,
  "ai-provider": Sparkles,
  "ai-search": ScanSearch,
  "ai-transcription": Mic,
  "ai-assistants": Bot,
  sharing: Link2,
  data: Package,
  about: Info,
};

export const pageTitle = (page: SettingsPageId, t: Messages): string => SETTINGS_PAGES.find((p) => p.id === page)?.title(t) ?? t.settings;

/** The summary for every page but Account, from the settings state. */
export function settingsSummary(page: Exclude<IndexPageId, "account">, s: SettingsState, t: Messages = L10n.current): string {
  switch (page) {
    case "appearance": {
      const theme = { system: t.settingsThemeAutomatic, light: t.settingsThemeLight, dark: t.settingsThemeDark }[s.themeMode];
      const density = GRID_DENSITIES.find((d) => d.id === s.gridDensity)?.label ?? "";
      return t.settingsAppearanceSummary(theme, density);
    }
    case "reminders": {
      // The web schedules nothing on the device.
      const parts: string[] = [];
      if (notifyConfigured(s) && s.reminderNotificationsEnabled) {
        parts.push(t.settingsPush);
      }
      if (s.savedLocations.length > 0) {
        parts.push(t.settingsPlacesCount(s.savedLocations.length));
      }
      return parts.length === 0 ? t.settingsRemindersNowhere : parts.join(" · ");
    }
    case "ai":
      return llmConfigured(s) ? t.settingsAiProvider(s.llmModel) : t.settingsAiNoProvider;
    case "sharing":
      return t.settingsSharingSummary;
    case "data":
      return t.settingsDataSummary;
    case "about":
      return t.settingsVersion(CLIENT_VERSION);
  }
}

/** One line on where [page] stands, shown under its name in the index. */
export function usePageSummary(page: IndexPageId): string {
  const t = useT();
  const email = useAuth((s) => s.user?.email ?? null);
  const settings = useSettings((s) => s);
  return page === "account" ? (email ?? t.settingsAccountSummary) : settingsSummary(page, settings, t);
}
