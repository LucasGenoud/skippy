import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { setLocaleForTests } from "@/lib/i18n";
import { fr } from "@/lib/i18n/generated/fr";
import { FakeApi } from "@/tests/fake-api";
import { DEFAULT_PALETTE, paletteFill } from "@/lib/theme/palette";
import { DEFAULT_AI_SWITCHES, NO_WORKSPACE_AI } from "@/lib/models/workspace";
import { DATE_FORMATS, GRID_DENSITIES } from "./settings-options";
import { editedLabel, formatDate, reminderLabel } from "./settings-format";
import { firstWeekday, offersKind, paletteLabel, resolveNoteColor, semanticSearchIn, transcribesAudioIn } from "./settings-state";
import { SettingsStore } from "./settings-store";

// The settings Flutter's `settings_store.dart` gained since the first port:
// language, note kinds on offer, transcription, read-only chat, soft palette
// fills and words in the shown language.

let api: FakeApi;
let settings: SettingsStore;
const settleSave = (): Promise<void> => vi.advanceTimersByTimeAsync(700).then(() => undefined);

beforeEach(() => {
  vi.useFakeTimers();
  api = new FakeApi();
  settings = new SettingsStore(api);
});

afterEach(() => {
  settings.dispose();
  setLocaleForTests("en");
  vi.useRealTimers();
});

describe("new settings", () => {
  it("default to the browser's language, text notes, transcribing, and a writing chat", async () => {
    await settings.load();
    expect(settings.state).toMatchObject({ language: "system", defaultNoteKind: "text", hiddenNoteKinds: [], transcribeAudio: true, chatReadOnly: false });
  });

  it("save and load back", async () => {
    await settings.load();
    settings.setLanguage("french");
    settings.setDefaultNoteKind("checklist");
    settings.setKindOffered("drawing", false);
    settings.setTranscribeAudio(false);
    settings.setChatReadOnly(true);
    await settleSave();
    expect(api.settings).toMatchObject({
      language: "french",
      default_note_kind: "checklist",
      hidden_note_kinds: ["drawing"],
      transcribe_audio: false,
      chat_read_only: true,
    });
    const reloaded = new SettingsStore(api);
    await reloaded.load();
    expect(reloaded.state).toMatchObject({
      language: "french",
      defaultNoteKind: "checklist",
      hiddenNoteKinds: ["drawing"],
      transcribeAudio: false,
      chatReadOnly: true,
    });
    reloaded.dispose();
  });

  it("never hides text or defaults to audio, and hiding the default falls back to text", async () => {
    await settings.load();
    settings.setKindOffered("text", false);
    settings.setDefaultNoteKind("audio");
    expect(offersKind(settings.state, "text")).toBe(true);
    expect(settings.state.defaultNoteKind).toBe("text");
    settings.setDefaultNoteKind("tracker");
    settings.setKindOffered("tracker", false);
    expect(settings.state.defaultNoteKind).toBe("text");
    expect(offersKind(settings.state, "tracker")).toBe(false);
    settings.setKindOffered("tracker", true);
    expect(offersKind(settings.state, "tracker")).toBe(true);
  });

  it("remember whether checklists open with their checked items shown", async () => {
    await settings.load();
    expect(settings.state.showCheckedItems).toBe(false);
    settings.setShowCheckedItems(true);
    await settleSave();
    expect(api.settings).toMatchObject({ show_checked_items: true });
    const reloaded = new SettingsStore(api);
    await reloaded.load();
    expect(reloaded.state.showCheckedItems).toBe(true);
    reloaded.dispose();
  });

  it("reads a stored document defensively", async () => {
    api.settings = { language: "klingon", default_note_kind: "markdown", hidden_note_kinds: ["text", "markdown", "nonsense"] };
    await settings.load();
    expect(settings.state.language).toBe("system");
    expect(settings.state.hiddenNoteKinds).toEqual(["markdown"]);
    expect(settings.state.defaultNoteKind).toBe("text");
  });

  it("keeps the task that lays out new transcripts", async () => {
    await settings.load();
    expect(settings.state.llmTranscriptTask).toBe("");
    settings.setLlmTranscriptTask("grammar");
    await settleSave();
    expect(api.settings).toMatchObject({ llm_transcript_task: "grammar" });
    const reloaded = new SettingsStore(api);
    await reloaded.load();
    expect(reloaded.state.llmTranscriptTask).toBe("grammar");
    reloaded.dispose();
  });

  it("transcribes new recordings only where the server can and the person wants it", async () => {
    await settings.load();
    expect(transcribesAudioIn(settings.state, NO_WORKSPACE_AI)).toBe(false);
    api.capabilities = { ...api.capabilities, audioTranscription: true };
    await settings.load();
    expect(transcribesAudioIn(settings.state, NO_WORKSPACE_AI)).toBe(true);
    settings.setTranscribeAudio(false);
    expect(transcribesAudioIn(settings.state, NO_WORKSPACE_AI)).toBe(false);
  });

  it("keeps each service's keys, and uses it in the workspaces that have it", async () => {
    api.capabilities = { ...api.capabilities, semanticSearch: false };
    await settings.load();
    settings.setServiceValues({ embed_url: " http://mine/v1 " });
    settings.setServiceValues({ ocr_url: "http://ocr" });
    await settleSave();
    expect(api.settings).toMatchObject({ embed_url: "http://mine/v1", ocr_url: "http://ocr" });

    expect(semanticSearchIn(settings.state, NO_WORKSPACE_AI)).toBe(false);
    const ready = { ...NO_WORKSPACE_AI, services: { ...NO_WORKSPACE_AI.services, search: true } };
    expect(semanticSearchIn(settings.state, ready)).toBe(true);
    expect(semanticSearchIn(settings.state, { ...ready, switches: { ...DEFAULT_AI_SWITCHES, search: false } })).toBe(false);
  });

  it("starts the week on Sunday where the month is written first", () => {
    expect(firstWeekday({ dateFormat: "monthFirst" })).toBe(0);
    expect(firstWeekday({ dateFormat: "numericUS" })).toBe(0);
    expect(firstWeekday({ dateFormat: "dayFirst" })).toBe(1);
  });
});

describe("palette", () => {
  it("draws stock colours softer, and a picked colour as picked", async () => {
    await settings.load();
    const red = DEFAULT_PALETTE[0]!;
    expect(paletteFill(red, "light")).toBe("#F4B9B3");
    expect(paletteFill(red, "dark")).toBe("#3D2423");
    expect(resolveNoteColor(settings.state, "red", "light")).toBe("#F4B9B3");
    settings.updatePaletteColor("red", { light: "#FF0000" });
    expect(resolveNoteColor(settings.state, "red", "light")).toBe("#FF0000");
    expect(settings.state.palette[0]?.light).toBe("#FF0000");
  });

  it("names stock colours in the shown language, renamed ones as written", () => {
    const red = DEFAULT_PALETTE[0]!;
    expect(paletteLabel(red)).toBe("Red");
    expect(paletteLabel({ ...red, name: "Tomato" })).toBe("Tomato");
    setLocaleForTests("fr", fr);
    expect(paletteLabel(red)).toBe(fr.colorName("red"));
  });
});

describe("words in the shown language", () => {
  it("label formats, densities, dates and times", () => {
    const now = new Date(2026, 6, 15, 12);
    setLocaleForTests("fr", fr);
    expect(DATE_FORMATS[0].label).toBe(fr.dateFormatMonthFirst);
    expect(GRID_DENSITIES[0].label).toBe(fr.gridCompact);
    expect(formatDate(now, "dayFirst")).toBe(`15 ${fr.monthsShort.split(",")[6]} 2026`);
    expect(reminderLabel(new Date(2026, 6, 15, 9), { use24hTime: true, dateFormat: "dayFirst" }, now)).toBe(fr.whenToday("09:00"));
    expect(editedLabel(new Date(now.getTime() - 5 * 60_000), { use24hTime: true, dateFormat: "dayFirst" }, now)).toBe(fr.editedMinutesAgo(5));
    setLocaleForTests("en");
    expect(DATE_FORMATS[0].example).toBe("Jul 15, 2026");
  });
});
