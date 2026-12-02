"use client";

import { useCurrentLocale, type Locale } from "@/lib/i18n";

// The few words the web editor needs that the Flutter ARB files do not carry
// (accessible names for controls Flutter draws without one). Kept per locale
// here until they join `app_en.arb`; everything else comes from `useT()`.

const WORDS = {
  en: {
    dragToReorder: "Drag to reorder",
    suggestions: "Suggestions",
    checkOff: "Check off",
    formatting: "Formatting",
    drawingSheet: "Drawing",
    count: "Count",
    habit: "Habit",
    back: "Back",
    recordHint: "Speak, then press Stop to save the recording as a note.",
  },
  fr: {
    dragToReorder: "Glisser pour réordonner",
    suggestions: "Suggestions",
    checkOff: "Cocher",
    formatting: "Mise en forme",
    drawingSheet: "Dessin",
    count: "Compteur",
    habit: "Habitude",
    back: "Retour",
    recordHint: "Parlez, puis appuyez sur Arrêter pour enregistrer la note.",
  },
} satisfies Record<Locale, Record<string, string>>;

export type EditorWords = (typeof WORDS)["en"];

export function useEditorWords(): EditorWords {
  return WORDS[useCurrentLocale()];
}
