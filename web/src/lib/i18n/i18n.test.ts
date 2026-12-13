import { afterEach, describe, expect, it } from "vitest";
import { en } from "./generated/en";
import { fr } from "./generated/fr";
import { calendarNames, L10n, loadLocale, resolveLocale, setLocaleForTests, switchLocale } from "./index";
import { plural, select } from "./plural";

describe("generated catalogues", () => {
  it("carry the same keys in every language", () => {
    expect(Object.keys(fr).sort()).toEqual(Object.keys(en).sort());
  });

  it("fill placeholders in declaration order", () => {
    expect(en.exportDone(1, "Markdown")).toBe("Exported 1 note as Markdown");
    expect(en.exportDone(3, "JSON")).toBe("Exported 3 notes as JSON");
    expect(en.enterValueBetween(1, 9)).toBe("Enter a value from 1 to 9");
  });

  it("pick select cases with an other fallback", () => {
    expect(en.syncStatusName("offline")).toBe("offline");
    expect(en.syncStatusName("mystery")).toBe("mystery");
    expect(en.patternName("dots")).toBe("Dots");
  });

  it("agree the task count with its number", () => {
    expect(en.tasksDone(1, 1)).toBe("1 of 1 task done");
    expect(en.tasksDone(2, 5)).toBe("2 of 5 tasks done");
    expect(fr.tasksDone(0, 3)).toBe("0 tâche faite sur 3");
    expect(fr.tasksDone(1, 1)).toBe("1 tâche faite sur 1");
    expect(fr.tasksDone(2, 5)).toBe("2 tâches faites sur 5");
  });

  it("keep apostrophes literal", () => {
    expect(en.passwordsDontMatch).toBe("Passwords don't match");
  });
});

describe("plural", () => {
  it("prefers an exact case, then the locale category, then other", () => {
    const cases = { "=0": "none", "=1": "one exactly", one: "one-ish", other: "many" };
    expect(plural("en", 0, cases)).toBe("none");
    expect(plural("en", 1, cases)).toBe("one exactly");
    expect(plural("en", 5, cases)).toBe("many");
    expect(plural("en", 5, { other: "x" })).toBe("x");
    expect(select("a", { other: "fallback" })).toBe("fallback");
  });
});

describe("L10n", () => {
  afterEach(() => setLocaleForTests("en"));

  it("resolves tags to a supported locale", () => {
    expect(resolveLocale("fr-CH")).toBe("fr");
    expect(resolveLocale("de")).toBe("en");
    expect(resolveLocale(null)).toBe("en");
  });

  it("switches what L10n.current answers and notifies", async () => {
    let calls = 0;
    const stop = L10n.subscribe(() => calls++);
    await loadLocale("fr");
    await switchLocale("fr");
    stop();
    expect(L10n.locale).toBe("fr");
    expect(L10n.current.settingsAccount).toBe(fr.settingsAccount);
    expect(calls).toBe(1);
    expect(calendarNames().weekdaysShort).toHaveLength(7);
  });
});
