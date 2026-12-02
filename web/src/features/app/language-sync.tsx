"use client";

import { useEffect } from "react";
import { applyLanguage } from "@/lib/i18n";
import { useSettings } from "@/lib/store/hooks";

// Shows the interface in the signed-in user's `language` setting, the
// browser's language for "system". Waits for the settings document: until it
// loads, the language this browser showed last (applied at startup) stays,
// so a French interface never flips to English and back.
export function LanguageSync() {
  const loaded = useSettings((s) => s.loaded);
  const language = useSettings((s) => s.language);
  useEffect(() => {
    if (loaded) {
      void applyLanguage(language);
    }
  }, [loaded, language]);
  return null;
}
