import { act, cleanup, fireEvent, render, screen, within } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { TooltipProvider } from "@/components/ui/tooltip";
import { MemoryKeyValueStore } from "@/lib/state/local-cache";
import { Tracker } from "@/lib/state/tracker";
import { SessionProvider } from "@/lib/store/hooks";
import { Session } from "@/lib/store/session";
import { FakeApi } from "@/tests/fake-api";
import { NoteEditor } from "../note-editor";
import { BodyField } from "../parts/body-field";
import { ImageViewer } from "../parts/image-viewer";
import { NO_NOTE_ACTIONS, NoteActionsButton, type NoteActionsProps } from "../parts/note-actions-button";
import { TrackerEditor } from "../tracker/tracker-editor";

// The parts ported from the Flutter editor: what the first frame leaves out,
// inline pictures, full screen, the note menu, markdown aids and the tracker.

let api: FakeApi;
let session: Session;

const LONG_LIST = Array.from({ length: 60 }, (_, i) => ({ id: `r${i}`, text: `Row ${i}`, done: false, depth: 0 }));
const LONG_MD = Array.from({ length: 200 }, (_, i) => `Para ${i}`).join("\n\n");
const PICTURE = { id: "a1", mime: "image/png", filename: "cat.png", size: 10, url: "/files/a1", ocrText: "" };

beforeEach(async () => {
  vi.useFakeTimers();
  window.matchMedia ??= ((query: string) => ({
    matches: query.includes("min-width"),
    media: query,
    addEventListener: () => undefined,
    removeEventListener: () => undefined,
  })) as unknown as typeof window.matchMedia;
  Element.prototype.scrollIntoView ??= () => undefined;
  globalThis.ResizeObserver ??= class {
    observe(): void {}
    unobserve(): void {}
    disconnect(): void {}
  } as unknown as typeof ResizeObserver;
  api = new FakeApi();
  api.seedNote({ id: "long", kind: "checklist", title: "Long", items: LONG_LIST });
  api.seedNote({ id: "md", kind: "markdown", title: "Doc", content: LONG_MD });
  api.seedNote({ id: "pic", kind: "markdown", title: "Pic", content: "Look:\n\n![cat](attachment:a1)", attachments: [PICTURE] });
  api.seedNote({ id: "t", title: "Hello", content: "Body" });
  session = new Session({ api, userId: "u-me", cache: new MemoryKeyValueStore(), accountOrigin: "existing", restoredSession: false, offlineGraceMs: 20 });
  await session.notes.load();
});

afterEach(async () => {
  cleanup();
  session.dispose();
  await vi.advanceTimersByTimeAsync(1000);
  vi.useRealTimers();
});

function open(noteId: string) {
  render(
    <SessionProvider session={session}>
      <TooltipProvider>
        <NoteEditor noteId={noteId} onClose={vi.fn()} />
      </TooltipProvider>
    </SessionProvider>,
  );
}

async function settle(): Promise<void> {
  await act(() => vi.advanceTimersByTimeAsync(1000));
}

describe("the editor's first frame", () => {
  it("builds one screen of a long checklist, then the rest", async () => {
    open("long");
    const first = screen.getAllByLabelText("List item").length;
    expect(first).toBeLessThan(LONG_LIST.length);
    expect(screen.queryByDisplayValue("Row 59")).toBeNull();
    await settle();
    expect(screen.getByDisplayValue("Row 59")).toBeTruthy();
  });

  it("renders the start of a long markdown note, then all of it", async () => {
    open("md");
    const text = (): string => screen.getByRole("dialog").textContent ?? "";
    expect(text()).toContain("Para 0");
    expect(text()).not.toContain("Para 199");
    await settle();
    expect(text()).toContain("Para 199");
  });

  it("builds the note's actions after the frame that opens it", async () => {
    open("t");
    expect(screen.queryByLabelText("Note actions")).toBeNull();
    await settle();
    expect(screen.getByLabelText("Note actions")).toBeTruthy();
  });
});

describe("inline pictures", () => {
  it("draws a markdown note's own picture where its text places it, not in the mosaic", async () => {
    open("pic");
    await settle();
    const images = document.querySelectorAll("img");
    expect(images).toHaveLength(1);
    expect(images[0]!.getAttribute("src")).toBe(session.notes.fileUrl(PICTURE));
  });
});

describe("full screen", () => {
  it("fills the window and is remembered for the next note", async () => {
    open("t");
    await settle();
    fireEvent.click(screen.getByLabelText("Full screen"));
    expect(screen.getByRole("dialog").className).toContain("h-dvh");
    cleanup();

    open("t");
    await settle();
    expect(screen.getByRole("dialog").className).toContain("h-dvh");
    fireEvent.click(screen.getByLabelText("Exit full screen"));
    expect(screen.getByRole("dialog").className).toContain("max-w-[600px]");
  });
});

describe("duplicating from the editor", () => {
  it("makes a copy and moves the editor onto it", async () => {
    open("t");
    await settle();
    fireEvent.click(screen.getByLabelText("Note actions"));
    await settle();
    fireEvent.click(screen.getByText("Duplicate"));
    const copies = session.notes.state.notes;
    const copy = Object.values(copies).find((n) => n.id !== "t" && n.content === "Body");
    expect(copy).toBeTruthy();
    expect(window.location.pathname).toContain(copy!.id);
  });
});

function actions(overrides: Partial<NoteActionsProps>): NoteActionsProps {
  return {
    ...NO_NOTE_ACTIONS,
    kind: "text",
    title: "Note",
    isOwner: true,
    archived: false,
    rewriting: false,
    gridSpan: 1,
    ...overrides,
  };
}

describe("NoteActionsButton", () => {
  function show(props: NoteActionsProps) {
    render(
      <TooltipProvider>
        <NoteActionsButton {...props} />
      </TooltipProvider>,
    );
    fireEvent.click(screen.getByLabelText("Note actions"));
  }

  it("offers to transcribe an audio note again", () => {
    const onTranscribe = vi.fn();
    show(actions({ kind: "audio", onTranscribe }));
    fireEvent.click(screen.getByText("Transcribe again"));
    expect(onTranscribe).toHaveBeenCalledOnce();
  });

  it("leaves out what the note cannot do", () => {
    show(actions({ kind: "audio" }));
    expect(screen.queryByText("Transcribe again")).toBeNull();
    expect(screen.queryByText("Duplicate")).toBeNull();
  });

  it("rewrites an audio note's transcript with AI", () => {
    const onRewrite = vi.fn();
    const task = { id: "fix", name: "Fix spelling", prompt: "" };
    show(actions({ kind: "audio", onRewrite, rewriteTasks: [task] }));
    fireEvent.click(screen.getByText("Fix spelling"));
    expect(onRewrite).toHaveBeenCalledWith(task);
  });

  it("asks for a free-text rewrite through Custom…", () => {
    const onCustomRewrite = vi.fn();
    show(actions({ onRewrite: vi.fn(), onCustomRewrite, rewriteTasks: [{ id: "fix", name: "Fix spelling", prompt: "" }] }));
    fireEvent.click(screen.getByText("Custom…"));
    expect(onCustomRewrite).toHaveBeenCalledOnce();
  });
});

describe("markdown aids", () => {
  function field(text: string) {
    const onTextChange = vi.fn();
    render(<BodyField initialText={text} markdown readOnly={false} onTextChange={onTextChange} />);
    const area = screen.getByRole("textbox") as HTMLTextAreaElement;
    area.focus();
    area.setSelectionRange(text.length, text.length);
    return { area, onTextChange };
  }

  it("continues a list on Enter", () => {
    const { area, onTextChange } = field("- milk");
    const event = new InputEvent("beforeinput", { inputType: "insertParagraph", cancelable: true, bubbles: true });
    area.dispatchEvent(event);
    expect(event.defaultPrevented).toBe(true);
    expect(area.value).toBe("- milk\n- ");
    expect(onTextChange).toHaveBeenLastCalledWith("- milk\n- ");
  });

  it("leaves plain typing to the browser", () => {
    const { area } = field("milk");
    const event = new InputEvent("beforeinput", { inputType: "insertText", data: "s", cancelable: true, bubbles: true });
    area.dispatchEvent(event);
    expect(event.defaultPrevented).toBe(false);
  });
});

describe("TrackerEditor", () => {
  const today = new Date(2026, 10, 26);

  it("counts up from a tap", () => {
    const onChange = vi.fn();
    render(
      <TooltipProvider>
        <TrackerEditor tracker={Tracker.empty} today={today} onChange={onChange} />
      </TooltipProvider>,
    );
    fireEvent.click(screen.getByLabelText("Add one"));
    expect((onChange.mock.calls[0]![0] as Tracker).on(today)).toBe(1);
  });

  it("ticks a day off the habit calendar", () => {
    const onChange = vi.fn();
    render(
      <SessionProvider session={session}>
        <TooltipProvider>
          <TrackerEditor tracker={Tracker.empty.withStyle("habit")} today={today} onChange={onChange} />
        </TooltipProvider>
      </SessionProvider>,
    );
    const days = screen.getAllByRole("checkbox");
    const day = days.find((d) => (d.getAttribute("aria-label") ?? "").includes("November 26"))!;
    fireEvent.click(day);
    const next = onChange.mock.calls[0]![0] as Tracker;
    expect(next.on(today)).toBe(1);
    expect(within(document.body).getByText("Mark today done")).toBeTruthy();
  });

  it("is read-only without a handler", () => {
    render(
      <TooltipProvider>
        <TrackerEditor tracker={Tracker.empty} today={today} onChange={null} />
      </TooltipProvider>,
    );
    expect((screen.getByLabelText("Add one") as HTMLButtonElement).disabled).toBe(true);
  });
});

it("pinches to zoom and pans with the remaining finger without turning the page", () => {
  const next = { ...PICTURE, id: "a2", filename: "next.png" };
  render(
    <TooltipProvider>
      <ImageViewer images={[PICTURE, next]} index={0} onClose={vi.fn()} urlOf={(image) => image.url ?? ""} />
    </TooltipProvider>,
  );
  const photo = screen.getByRole("img", { name: "cat.png" });
  const viewport = photo.parentElement!;
  Object.defineProperties(viewport, {
    clientWidth: { value: 400 },
    clientHeight: { value: 400 },
    setPointerCapture: { value: vi.fn() },
  });
  Object.defineProperties(photo, { offsetWidth: { value: 400 }, offsetHeight: { value: 400 } });
  vi.spyOn(viewport, "getBoundingClientRect").mockReturnValue(new DOMRect(0, 0, 400, 400));

  const touch = (type: string, pointerId: number, clientX: number): void => {
    const event = new MouseEvent(type, { bubbles: true, button: 0, clientX, clientY: 200 });
    Object.defineProperties(event, {
      pointerId: { value: pointerId },
      pointerType: { value: "touch" },
    });
    fireEvent(viewport, event);
  };

  touch("pointerdown", 1, 150);
  touch("pointerdown", 2, 250);
  touch("pointermove", 2, 350);
  expect(photo.style.transform).toMatch(/^translate\(50px(?:, 0px)?\) scale\(2\)$/);
  touch("pointerup", 2, 350);
  touch("pointermove", 1, 175);
  touch("pointerup", 1, 175);
  expect(photo.style.transform).toMatch(/^translate\(75px(?:, 0px)?\) scale\(2\)$/);
  expect(screen.queryByRole("img", { name: "next.png" })).toBeNull();
});

it("lets the label picker opened inside the editor take typing", async () => {
  open("t");
  await settle();
  fireEvent.click(screen.getByLabelText("Labels"));
  await settle();
  const search = screen.getByPlaceholderText("Enter label name");
  expect(document.activeElement).toBe(search);
});
