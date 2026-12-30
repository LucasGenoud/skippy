// The selectable typefaces (`util/app_fonts.dart`). Ids are the Dart enum
// names the settings document stores under "font".
//
// globals.css declares every family with @font-face (font-display: swap), and
// a browser downloads a face only once text uses it, so nobody pays for a
// family they never picked. loadFont() fetches all four weights first and only
// then switches --font-app, so text reflows once, into the finished face.

import { APP_FONTS, type AppFont } from "@/lib/store/settings-options";

type FontOption = (typeof APP_FONTS)[number];

// One file per weight the interface draws in.
const WEIGHTS = [400, 500, 600, 700] as const;
const SYSTEM_STACK = "var(--font-system)";
const FONT_VARIABLE = "--font-app";

const loading = new Map<AppFont, Promise<boolean>>();
// The most recent request; a slower earlier load must not overwrite it.
let latest: AppFont | null = null;

/** The font for a stored id; unknown ids read as the system font. */
export function appFont(id: string | null | undefined): FontOption {
  return APP_FONTS.find((font) => font.id === id) ?? APP_FONTS[0];
}

/** The CSS font-family value for a font. */
export function fontStack(font: FontOption): string {
  return font.family ? `"${font.family}", ${SYSTEM_STACK}` : SYSTEM_STACK;
}

function fetchFamily(family: string): Promise<boolean> {
  const loads = WEIGHTS.map((weight) => document.fonts.load(`${weight} 1em "${family}"`));
  return Promise.all(loads).then(
    (faces) => faces.every((list) => list.length > 0),
    () => false,
  );
}

/**
 * Loads a family's weights once (later calls share the first attempt) and
 * then sets --font-app on <html>. A family that fails to load leaves the
 * current face in place. Resolves to whether the font is now applied.
 */
export async function loadFont(id: string | null | undefined): Promise<boolean> {
  if (typeof document === "undefined") {
    return false;
  }

  const font = appFont(id);
  const root = document.documentElement;
  latest = font.id;
  if (!font.family) {
    root.style.setProperty(FONT_VARIABLE, SYSTEM_STACK);
    return true;
  }

  let pending = loading.get(font.id);
  if (!pending) {
    pending = fetchFamily(font.family);
    loading.set(font.id, pending);
  }
  const ready = await pending;
  if (!ready) {
    loading.delete(font.id);
    return false;
  }
  if (latest !== font.id) {
    return false;
  }
  root.style.setProperty(FONT_VARIABLE, fontStack(font));
  return true;
}
