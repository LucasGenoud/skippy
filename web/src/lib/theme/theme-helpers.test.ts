import { afterEach, describe, expect, it, vi } from "vitest";

import { applyTheme, DEFAULT_ACCENT } from "./accent";
import { appFont, loadFont } from "./fonts";
import { readFileSync } from "node:fs";
import path from "node:path";

import { GLYPH_CATEGORIES, GLYPHS, glyphMatches, glyphName } from "./glyphs";
import { labelIconFor, labelStyle, DEFAULT_LABEL_ICON, LABEL_ICONS } from "./label-style";
import { cssEase, EASE, transitionFor, TRANSITION } from "./motion";
import { DEFAULT_PALETTE, displayFill, noteBackground, noteColor, paletteEntryFromJson } from "./palette";
import { NOTE_PATTERNS, notePatternFromWire, patternStyle, motifGlyph, isMotif } from "./patterns";

describe("palette", () => {
  it("resolves a key per brightness, with legacy keys from the defaults", () => {
    expect(noteColor("red", "light")).toBe("#F4B9B3");
    expect(noteColor("red", "dark")).toBe("#3D2423");
    const custom = [{ key: "mint", name: "Mint", light: "#AAFFCC", dark: "#113322" }];
    expect(noteColor("mint", "dark", custom)).toBe("#113322");
    expect(noteColor("blue", "light", custom)).toBe("#B0CBF0");
  });

  it("softens only a stock colour, never one the user picked", () => {
    const picked = [{ key: "red", name: "Red", light: "#FF0000", dark: "#550000" }];
    expect(noteColor("red", "light", picked)).toBe("#FF0000");
    expect(displayFill("red", "#f28b82", "light")).toBe("#F4B9B3");
  });

  it("draws default and unknown keys on the surface", () => {
    expect(noteColor("default", "light")).toBeNull();
    expect(noteColor("ultraviolet", "light")).toBeNull();
    expect(noteBackground(null, "dark")).toBe("var(--surface)");
  });

  it("reads settings entries like PaletteEntry.fromJson", () => {
    expect(paletteEntryFromJson({ key: "k", name: " ", light: "#abcdef", dark: "#000000" })).toEqual({
      key: "k",
      name: "k",
      light: "#ABCDEF",
      dark: "#000000",
    });
    expect(paletteEntryFromJson({ key: "k", light: "#abc", dark: "#000000" })).toBeNull();
    expect(DEFAULT_PALETTE).toHaveLength(7);
  });
});

describe("label style", () => {
  it("keeps the chip neutral and carries the colour for its icon", () => {
    const tinted = labelStyle("#1a73e8") as Record<string, string>;
    expect(tinted.color).toBe("var(--on-surface)");
    expect(tinted["--label-tint"]).toBe("#1A73E8");
    expect((labelStyle(null) as Record<string, string>)["--label-tint"]).toBe("var(--on-surface-variant)");
    expect((labelStyle("bad") as Record<string, string>)["--label-tint"]).toBe("var(--on-surface-variant)");
  });

  it("maps every curated key and defaults the rest", () => {
    expect(Object.keys(LABEL_ICONS)).toHaveLength(GLYPHS.length);
    expect(labelIconFor("nope")).toBe(DEFAULT_LABEL_ICON);
    expect(labelIconFor(null)).toBe(DEFAULT_LABEL_ICON);
  });
});

describe("glyphs", () => {
  // The keys are stored with labels, so the two clients must agree on them
  // exactly, in Flutter's order (the inline picker shows the first ones).
  it("carries Flutter's kGlyphs keys and categories, in order", () => {
    const dart = readFileSync(path.resolve(import.meta.dirname, "../../../../app/lib/util/label_style.dart"), "utf8");
    const list = dart.slice(dart.indexOf("const List<Glyph> kGlyphs"), dart.indexOf("final Map<String, IconData> kLabelIcons"));
    const entries = [...list.matchAll(/Glyph\(\s*'([^']+)',\s*Icons\.\w+,\s*Icons\.\w+,\s*GlyphCategory\.(\w+)/g)];
    expect(entries.length).toBeGreaterThan(0);
    expect(GLYPHS.map((g) => [g.key, g.category])).toEqual(entries.map((m) => [m[1], m[2]]));
    const enumBody = dart.slice(dart.indexOf("enum GlyphCategory {"), dart.indexOf("final String label;"));
    const categories = [...enumBody.matchAll(/^\s+(\w+)\('/gm)].map((m) => m[1]);
    expect(GLYPH_CATEGORIES.map((c) => c.id)).toEqual(categories);
  });

  it("finds a glyph by the start of every word", () => {
    const rate = GLYPHS.find((g) => g.key === "heart_rate");
    expect(rate && glyphName(rate.key)).toBe("Heart rate");
    expect(rate && glyphMatches(rate, "hea ra")).toBe(true);
    expect(rate && glyphMatches(rate, "eart")).toBe(false);
  });
});

describe("patterns", () => {
  it("covers every NotePattern wire value", () => {
    expect(NOTE_PATTERNS.map((p) => p.id)).toHaveLength(20);
    expect(notePatternFromWire("grid")).toBe("grid");
    expect(notePatternFromWire("future")).toBe("none");
  });

  it("memoizes one mask per pattern and none for plain", () => {
    expect(patternStyle("none")).toBeNull();
    for (const { id } of NOTE_PATTERNS.slice(1)) {
      const style = patternStyle(id);
      expect(style?.maskImage, id).toMatch(/^url\("data:image\/svg\+xml,/);
      expect(patternStyle(id)).toBe(style);
    }
  });

  it("draws motifs lighter and gives each a picker glyph", () => {
    expect(isMotif("hearts")).toBe(true);
    expect(patternStyle("hearts")?.opacity).toBe(0.8);
    expect(patternStyle("dots")?.opacity).toBeUndefined();
    expect(motifGlyph("sea")?.length).toBeGreaterThan(0);
    expect(motifGlyph("dots")).toBeNull();
  });
});

describe("motion", () => {
  it("ports the Dart tokens", () => {
    expect(cssEase(EASE.emphasized)).toBe("cubic-bezier(0.2, 0, 0, 1)");
    expect(TRANSITION.base).toEqual({ duration: 0.24, ease: [0.2, 0, 0, 1] });
    expect(transitionFor(TRANSITION.base, true)).toEqual({ duration: 0 });
    expect(transitionFor(TRANSITION.fast, false)).toBe(TRANSITION.fast);
  });
});

describe("fonts", () => {
  afterEach(() => {
    document.documentElement.removeAttribute("style");
    vi.unstubAllGlobals();
  });

  it("reads unknown ids as the system font", () => {
    expect(appFont("comic").id).toBe("system");
    expect(appFont("jetBrainsMono").family).toBe("JetBrainsMono");
  });

  it("switches --font-app only once the family has loaded", async () => {
    const load = vi.fn(() => Promise.resolve([{} as FontFace]));
    Object.defineProperty(document, "fonts", { value: { load }, configurable: true });
    await expect(loadFont("lora")).resolves.toBe(true);
    expect(load).toHaveBeenCalledTimes(4);
    expect(document.documentElement.style.getPropertyValue("--font-app")).toContain('"Lora"');
  });

  it("keeps the current face when a family fails to load", async () => {
    Object.defineProperty(document, "fonts", { value: { load: () => Promise.reject(new Error("x")) }, configurable: true });
    await expect(loadFont("nunito")).resolves.toBe(false);
    expect(document.documentElement.style.getPropertyValue("--font-app")).toBe("");
  });
});

describe("applyTheme", () => {
  it("injects a non-default accent and toggles dark", () => {
    applyTheme("#1a73e8", "dark");
    const style = document.getElementById("skippy-theme");
    expect(style?.textContent).toContain("html.dark {");
    expect(style?.textContent).toContain("--primary-container: #1A73E8;");
    expect(document.documentElement.classList.contains("dark")).toBe(true);

    applyTheme(DEFAULT_ACCENT, "light");
    expect(style?.textContent).toBe("");
    expect(document.documentElement.classList.contains("dark")).toBe(false);
  });

  it("follows the system setting", () => {
    vi.stubGlobal("matchMedia", (query: string) => ({
      matches: query.includes("dark"),
      addEventListener: () => {},
      removeEventListener: () => {},
    }));
    applyTheme(DEFAULT_ACCENT, "system");
    expect(document.documentElement.classList.contains("dark")).toBe(true);
    applyTheme(DEFAULT_ACCENT, "light");
  });
});
