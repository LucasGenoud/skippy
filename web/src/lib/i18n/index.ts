import { useSyncExternalStore } from "react";
import { en } from "./generated/en";
import type { Messages } from "./generated/messages";

// The interface's languages, ported from `app/lib/l10n/l10n.dart`. The words
// come from the Flutter ARB files through `scripts/sync-l10n.mjs`; English is
// bundled, every other language is loaded on first use.
//
//   React:      const t = useT();  t.settingsAccount  t.notesCount(3)
//   elsewhere:  L10n.current.settingsAccount   (Dart's `L10n.current`)

export type { Messages } from "./generated/messages";

/** The settings document's `language` value (Dart's `AppLanguage.name`). */
export type AppLanguage = "system" | "english" | "french";
export const APP_LANGUAGES: readonly AppLanguage[] = ["system", "english", "french"];

/** A language the interface is written in. */
export type Locale = "en" | "fr";
export const FALLBACK_LOCALE: Locale = "en";

const LANGUAGE_LOCALES: Record<Exclude<AppLanguage, "system">, Locale> = { english: "en", french: "fr" };

/** Each language named in itself, so a wrong pick can still be undone. */
export const LANGUAGE_ENDONYMS: Record<Exclude<AppLanguage, "system">, string> = {
  english: "English",
  french: "Français",
};

export function appLanguageFromWire(value: unknown): AppLanguage {
  return APP_LANGUAGES.find((l) => l === value) ?? "system";
}

/** The supported locale closest to a BCP 47 tag, English when none is. */
export function resolveLocale(tag: string | null | undefined): Locale {
  const code = (tag ?? "").toLowerCase().split(/[-_]/)[0];
  return code === "fr" ? "fr" : FALLBACK_LOCALE;
}

/** The browser's preferred supported language. */
export function browserLocale(): Locale {
  if (typeof navigator === "undefined") {
    return FALLBACK_LOCALE;
  }
  for (const tag of navigator.languages ?? [navigator.language]) {
    const code = tag.toLowerCase().split(/[-_]/)[0];
    if (code === "fr" || code === "en") {
      return code;
    }
  }
  return FALLBACK_LOCALE;
}

/** The locale [language] shows, the browser's for `system`. */
export function localeFor(language: AppLanguage): Locale {
  return language === "system" ? browserLocale() : LANGUAGE_LOCALES[language];
}

const catalogues: Partial<Record<Locale, Messages>> = { en };
const loading: Partial<Record<Locale, Promise<Messages>>> = {};

function importLocale(locale: Locale): Promise<Messages> {
  switch (locale) {
    case "fr":
      return import("./generated/fr").then((m) => m.fr);
    case "en":
      return Promise.resolve(en);
  }
}

/** Fetches [locale]'s strings once; resolves at once when already loaded. */
export function loadLocale(locale: Locale): Promise<Messages> {
  const ready = catalogues[locale];
  if (ready) {
    return Promise.resolve(ready);
  }
  let pending = loading[locale];
  if (!pending) {
    pending = importLocale(locale).then((messages) => {
      catalogues[locale] = messages;
      return messages;
    });
    pending.catch(() => {
      delete loading[locale];
    });
    loading[locale] = pending;
  }
  return pending;
}

let currentLocale: Locale = FALLBACK_LOCALE;
let currentMessages: Messages = en;
let wantedLocale: Locale = FALLBACK_LOCALE;
const listeners = new Set<() => void>();

function show(locale: Locale, messages: Messages): void {
  if (locale === currentLocale && messages === currentMessages) {
    return;
  }
  currentLocale = locale;
  currentMessages = messages;
  if (typeof document !== "undefined") {
    document.documentElement.lang = locale;
  }
  remember(locale);
  for (const listener of listeners) {
    listener();
  }
}

/**
 * Switches the interface to [locale]. The current strings stay until the
 * new ones arrive; a later call wins over an earlier one still loading.
 */
export async function switchLocale(locale: Locale): Promise<void> {
  wantedLocale = locale;
  const ready = catalogues[locale];
  if (ready) {
    show(locale, ready);
    return;
  }
  try {
    const messages = await loadLocale(locale);
    if (wantedLocale === locale) {
      show(locale, messages);
    }
  } catch {
    // Offline before the catalogue was cached: stay on what is shown.
  }
}

/** Switches to the language a settings value names. */
export function applyLanguage(language: AppLanguage): Promise<void> {
  return switchLocale(localeFor(language));
}

const REMEMBERED_KEY = "skippy.locale";

/** Kept per browser so the next load opens in the same language. */
function remember(locale: Locale): void {
  try {
    localStorage.setItem(REMEMBERED_KEY, locale);
  } catch {
    // Storage blocked: the next load starts from the browser's language.
  }
}

/** The language this browser showed last, else the browser's own. */
export function startupLocale(): Locale {
  try {
    const stored = localStorage.getItem(REMEMBERED_KEY);
    if (stored === "en" || stored === "fr") {
      return stored;
    }
  } catch {
    // Fall through to the browser's language.
  }
  return browserLocale();
}

/** Strings for code with no React context: stores, formatters, models. */
export const L10n = {
  /** The strings of the language the app is showing. */
  get current(): Messages {
    return currentMessages;
  },
  /** That language's code. */
  get locale(): Locale {
    return currentLocale;
  },
  subscribe(listener: () => void): () => void {
    listeners.add(listener);
    return () => listeners.delete(listener);
  },
};

const currentT = (): Messages => currentMessages;
const currentL = (): Locale => currentLocale;

/** This screen's strings; re-renders when the language changes. */
export function useT(): Messages {
  return useSyncExternalStore(L10n.subscribe, currentT, currentT);
}

/** The shown language's code (for `Intl` formatting and `lang`). */
export function useCurrentLocale(): Locale {
  return useSyncExternalStore(L10n.subscribe, currentL, currentL);
}

/** Calendar names, stored in each catalogue as one comma-separated string. */
export interface CalendarNames {
  /** January first. */
  readonly months: readonly string[];
  readonly monthsShort: readonly string[];
  /** Monday first, as Dart's `DateTime.weekday` counts. */
  readonly weekdays: readonly string[];
  readonly weekdaysShort: readonly string[];
}

const calendarCache = new WeakMap<Messages, CalendarNames>();

export function calendarNames(messages: Messages = currentMessages): CalendarNames {
  let names = calendarCache.get(messages);
  if (!names) {
    names = {
      months: messages.monthsLong.split(","),
      monthsShort: messages.monthsShort.split(","),
      weekdays: messages.weekdaysLong.split(","),
      weekdaysShort: messages.weekdaysShort.split(","),
    };
    calendarCache.set(messages, names);
  }
  return names;
}

/** Test seam: show [locale] now, loading it synchronously when bundled. */
export function setLocaleForTests(locale: Locale, messages: Messages = catalogues[locale] ?? en): void {
  catalogues[locale] = messages;
  wantedLocale = locale;
  show(locale, messages);
}
