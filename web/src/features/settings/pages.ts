"use client";

import { Bell, Info, Link2, Package, Palette, Sparkles, User, type LucideIcon } from "@/lib/theme/material-icons";
import { L10n, useT, type Messages } from "@/lib/i18n";
import { SETTINGS_PAGES, type SettingsPageId } from "@/lib/router";
import { GRID_DENSITIES, llmConfigured, notifyConfigured, useAuth, useSettings, type SettingsState } from "@/lib/store";
import { CLIENT_VERSION } from "./kit/version";

// The settings pages (`SettingsPage` in settings_pages.dart): grouped by what
// someone comes looking for, each with an icon and a one-line summary of where
// things stand. Workspace settings live on each workspace's own page.

export const PAGE_ICONS: Record<SettingsPageId, LucideIcon> = {
  account: User,
  appearance: Palette,
  reminders: Bell,
  ai: Sparkles,
  sharing: Link2,
  data: Package,
  about: Info,
};

export const pageTitle = (page: SettingsPageId): string => SETTINGS_PAGES.find((p) => p.id === page)?.title ?? L10n.current.settings;

/** The summary for every page but Account, from the settings state. */
export function settingsSummary(page: Exclude<SettingsPageId, "account">, s: SettingsState, t: Messages = L10n.current): string {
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
export function usePageSummary(page: SettingsPageId): string {
  const t = useT();
  const email = useAuth((s) => s.user?.email ?? null);
  const settings = useSettings((s) => s);
  return page === "account" ? (email ?? t.settingsAccountSummary) : settingsSummary(page, settings, t);
}
