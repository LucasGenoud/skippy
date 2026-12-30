import { act, cleanup, fireEvent, render, screen } from "@testing-library/react";
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import type { Attachment } from "@/lib/models/note";
import { MemoryKeyValueStore } from "@/lib/state/local-cache";
import { Tracker } from "@/lib/state/tracker";
import { SessionProvider } from "@/lib/store";
import { Session } from "@/lib/store/session";
import { FakeApi } from "@/tests/fake-api";

import { NoteCard } from "./note-card";
import { QuickAddBar } from "../quick-add/quick-add-bar";
import { AudioPlayer } from "../audio-player";

// What the newer card faces show and do: a tracker counts without opening, a
// card's pictures stop at four and count the rest, a lone link reads as a
// bookmark; and which kinds the collapsed quick-add bar offers.

const navigate = vi.hoisted(() => vi.fn());
vi.mock("@/lib/router", async (importOriginal) => ({ ...(await importOriginal<typeof import("@/lib/router")>()), navigate }));

const image = (i: number): Attachment => ({ id: `a${i}`, mime: "image/png", filename: `p${i}.png`, size: 10, url: `/files/a${i}`, ocrText: "" });

let api: FakeApi;
let session: Session;

beforeEach(async () => {
  navigate.mockReset();
  api = new FakeApi();
  api.seedNote({ id: "count", title: "Glasses of water", kind: "tracker", content: new Tracker("count").encode() });
  api.seedNote({ id: "pics", title: "Holiday", attachments: [1, 2, 3, 4, 5, 6].map(image) });
  api.seedNote({ id: "link", title: "", content: "https://example.com/article" });
  api.seedNote({ id: "md", title: "Recipe", kind: "markdown", content: "Step one\n\n![the dough](attachment:a1)", attachments: [image(1), image(2)] });
  session = new Session({ api, userId: "u-me", cache: new MemoryKeyValueStore(), accountOrigin: "existing", restoredSession: false, offlineGraceMs: 20 });
  await session.notes.load();
});

afterEach(() => {
  cleanup();
  session.dispose();
});

const inSession = (children: React.ReactNode) => <SessionProvider session={session}>{children}</SessionProvider>;

it("shows a rejected audio playback and clears the error on retry", async () => {
  api.seedNote({
    id: "audio",
    kind: "audio",
    attachments: [{ ...image(1), mime: "audio/webm", filename: "clip.webm" }],
  });
  await session.notes.refresh();
  const load = vi.spyOn(HTMLMediaElement.prototype, "load").mockImplementation(() => {});
  const pause = vi.spyOn(HTMLMediaElement.prototype, "pause").mockImplementation(() => {});
  const play = vi
    .spyOn(HTMLMediaElement.prototype, "play")
    .mockRejectedValueOnce(new Error("Recording unavailable"))
    .mockImplementation(async function (this: HTMLMediaElement) {
      this.dispatchEvent(new Event("play"));
    });
  try {
    render(inSession(<AudioPlayer noteId="audio" attachmentId="a1" variant="card" />));
    expect(load).not.toHaveBeenCalled();
    fireEvent.click(screen.getByRole("button", { name: "Play" }));
    expect(await screen.findByText(/Couldn't play this recording/)).toBeTruthy();
    await act(async () => fireEvent.click(screen.getByRole("button", { name: "Play" })));
    expect(screen.queryByText(/Couldn't play this recording/)).toBeNull();
    expect(screen.getByRole("button", { name: "Pause" })).toBeTruthy();
  } finally {
    cleanup();
    play.mockRestore();
    pause.mockRestore();
    load.mockRestore();
  }
});

it("finds the end of a recording with infinite duration and restores its position", async () => {
  api.seedNote({
    id: "recording",
    kind: "audio",
    attachments: [{ ...image(1), mime: "audio/webm", filename: "clip.webm" }],
  });
  await session.notes.refresh();
  const load = vi.spyOn(HTMLMediaElement.prototype, "load").mockImplementation(() => {});
  const pause = vi.spyOn(HTMLMediaElement.prototype, "pause").mockImplementation(() => {});
  try {
    render(inSession(<AudioPlayer noteId="recording" attachmentId="a1" variant="editor" />));
    const audio = load.mock.contexts[0];
    if (!(audio instanceof HTMLMediaElement)) {
      throw new Error("The player did not load an audio element");
    }
    let duration = Infinity;
    vi.spyOn(audio, "duration", "get").mockImplementation(() => duration);
    vi.spyOn(audio, "readyState", "get").mockReturnValue(HTMLMediaElement.HAVE_METADATA);
    audio.currentTime = 2;
    fireEvent(audio, new Event("loadedmetadata"));
    expect(audio.currentTime).toBeGreaterThan(37);

    duration = 37;
    fireEvent(audio, new Event("durationchange"));
    expect(audio.currentTime).toBe(2);
    const waveform = screen.getByRole("slider");
    expect(waveform.getAttribute("aria-valuemax")).toBe("37");
    fireEvent.keyDown(waveform, { key: "ArrowUp" });
    expect(audio.currentTime).toBe(7);
    fireEvent.keyDown(waveform, { key: "End" });
    expect(audio.currentTime).toBe(37);
    fireEvent.keyDown(waveform, { key: "ArrowDown" });
    expect(audio.currentTime).toBe(32);
    fireEvent.keyDown(waveform, { key: "Home" });
    expect(audio.currentTime).toBe(0);
    waveform.setPointerCapture = vi.fn();
    waveform.hasPointerCapture = () => true;
    waveform.getBoundingClientRect = () => new DOMRect(0, 0, 100, 28);
    const touch = { pointerType: "touch", pointerId: 1, clientX: 50 };
    fireEvent.pointerDown(waveform, touch);
    expect(audio.currentTime).toBe(0);
    fireEvent.pointerCancel(waveform, touch);
    expect(audio.currentTime).toBe(0);
    fireEvent.pointerDown(waveform, touch);
    fireEvent.pointerUp(waveform, touch);
    expect(audio.currentTime).toBe(18.5);
  } finally {
    cleanup();
    pause.mockRestore();
    load.mockRestore();
  }
});

it("counts one on a tracker card without opening the note", () => {
  render(inSession(<NoteCard noteId="count" variant="grid" />));
  fireEvent.click(screen.getByRole("button", { name: "Add one" }));
  expect(Tracker.parse(session.notes.noteById("count")!.content).total).toBe(1);
  expect(navigate).not.toHaveBeenCalled();
});

it("shows four of six pictures, the last counting the other two", () => {
  render(inSession(<NoteCard noteId="pics" variant="grid" />));
  expect(screen.getAllByRole("img", { hidden: true }).filter((el) => el.tagName === "IMG")).toHaveLength(4);
  expect(screen.getByText("+2")).toBeTruthy();
});

it("shows a note that is only a link as a bookmark", () => {
  render(inSession(<NoteCard noteId="link" variant="grid" />));
  const open = screen.getByRole("link", { name: "Open link" });
  expect(open.getAttribute("href")).toBe("https://example.com/article");
});

it("offers in the bar only the kinds left shown, and opens on the default kind", async () => {
  session.settings.setDefaultNoteKind("checklist");
  session.settings.setKindOffered("markdown", false);
  render(inSession(<QuickAddBar labelIds={[]} />));
  expect(screen.queryByRole("button", { name: "New checklist" })).toBeNull();
  expect(screen.queryByRole("button", { name: "New markdown note" })).toBeNull();
  expect(screen.getByRole("button", { name: "New note" })).toBeTruthy();

  await act(async () => {
    fireEvent.click(screen.getByText("Take a note…"));
  });
  expect(screen.getByRole("textbox", { name: "New list item" })).toBeTruthy();
});

it("keeps the quick-add sizing copy in sync as the draft grows and shrinks", async () => {
  render(inSession(<QuickAddBar labelIds={[]} />));
  await act(async () => fireEvent.click(screen.getByText("Take a note…")));
  const draft = screen.getByRole("textbox", { name: "Note" });
  for (const value of ["First\nSecond\nThird", "First", ""]) {
    fireEvent.change(draft, { target: { value } });
    expect(draft.parentElement?.getAttribute("data-grow")).toBe(value);
  }
});

it("formats a markdown quick note from its toolbar", async () => {
  render(inSession(<QuickAddBar labelIds={[]} />));
  await act(async () => fireEvent.click(screen.getByRole("button", { name: "New markdown note" })));
  const draft = screen.getByRole<HTMLTextAreaElement>("textbox", { name: "Note" });
  fireEvent.change(draft, { target: { value: "make it bold" } });
  draft.setSelectionRange(8, 12);

  fireEvent.click(screen.getByRole("button", { name: "Bold" }));

  expect(draft.value).toBe("make it **bold**");
  expect(draft.parentElement?.getAttribute("data-grow")).toBe("make it **bold**");
  expect(draft.value.slice(draft.selectionStart, draft.selectionEnd)).toBe("bold");
});

it("shows no formatting toolbar on a plain quick note", async () => {
  render(inSession(<QuickAddBar labelIds={[]} />));
  await act(async () => fireEvent.click(screen.getByText("Take a note…")));
  expect(screen.queryByRole("toolbar", { name: "Formatting" })).toBeNull();
});

it("draws a markdown card's placed picture in its text, and only the rest in the grid", async () => {
  render(inSession(<NoteCard noteId="md" variant="grid" />));
  // The markdown renderer loads lazily.
  await screen.findByAltText("the dough");
  const pictures = screen.getAllByRole("img", { hidden: true }).filter((el) => el.tagName === "IMG");
  expect(pictures).toHaveLength(2);
  expect(screen.getByAltText("the dough").getAttribute("src")).toBe(session.notes.fileUrl(image(1)));
});

it("steps the playback speed through 1x, 1.5x and 2x", async () => {
  api.seedNote({ id: "memo", kind: "audio", attachments: [{ ...image(1), mime: "audio/webm", filename: "clip.webm" }] });
  await session.notes.refresh();
  const load = vi.spyOn(HTMLMediaElement.prototype, "load").mockImplementation(() => {});
  const pause = vi.spyOn(HTMLMediaElement.prototype, "pause").mockImplementation(() => {});
  try {
    render(inSession(<AudioPlayer noteId="memo" attachmentId="a1" variant="editor" />));
    const audio = load.mock.contexts[0];
    if (!(audio instanceof HTMLMediaElement)) {
      throw new Error("The player did not load an audio element");
    }
    const speed = screen.getByRole("button", { name: "Playback speed" });

    fireEvent.click(speed);
    expect(audio.playbackRate).toBe(1.5);
    expect(speed.textContent).toBe("1.5×");
    fireEvent.click(speed);
    expect(audio.playbackRate).toBe(2);
    fireEvent.click(speed);
    expect(audio.playbackRate).toBe(1);
  } finally {
    cleanup();
    pause.mockRestore();
    load.mockRestore();
  }
});

it("writes a card's reminder in the chosen date and time format", async () => {
  api.seedNote({ id: "rent", title: "Pay rent", reminderAt: new Date(2031, 4, 3, 18, 30) });
  await session.notes.refresh();
  session.settings.setDateFormat("numericEU");
  session.settings.setUse24hTime(true);
  render(inSession(<NoteCard noteId="rent" variant="grid" />));
  expect(screen.getByText("03.05.2031, 18:30")).toBeTruthy();
});
