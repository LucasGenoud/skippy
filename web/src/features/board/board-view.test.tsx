import { act, cleanup, fireEvent, render, screen, waitFor, within } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, onTestFinished, vi } from "vitest";

import { MemoryKeyValueStore } from "@/lib/state/local-cache";
import { SessionProvider } from "@/lib/store/hooks";
import { Session } from "@/lib/store/session";
import { FakeApi } from "@/tests/fake-api";

import { BoardView } from "./board-view";
import { MoveToStageDialog } from "./move-to-stage-dialog";
import { StageEditorDialog, stageNameError } from "./stage-editor";

const COLLECTION = "w-default-general";

let api: FakeApi;
let session: Session;

beforeEach(() => {
  api = new FakeApi();
  session = new Session({ api, userId: "u-me", cache: new MemoryKeyValueStore(), accountOrigin: "existing", restoredSession: false, offlineGraceMs: 20 });
});

afterEach(() => {
  cleanup();
  session.dispose();
});

function seedStage(id: string, name: string, position: number): void {
  api.stages.set(id, { id, workspaceId: api.defaultWorkspaceId, collectionId: COLLECTION, name, color: null, position });
}

async function renderWith(node: React.ReactNode) {
  await act(async () => {
    await session.notes.load();
  });
  return render(<SessionProvider session={session}>{node}</SessionProvider>);
}

describe("stageNameError", () => {
  const stages = [{ id: "s1", workspaceId: "w", collectionId: null, name: "Doing", color: null, position: 1 }];

  it("asks for a name and refuses a clash, case-insensitively", () => {
    expect(stageNameError("  ", stages, null)).toBe("Name a column");
    expect(stageNameError("doing", stages, null)).toBe("That column already exists");
    expect(stageNameError("doing", stages, "s1")).toBeNull();
    expect(stageNameError("Done", stages, null)).toBeNull();
  });
});

describe("BoardView", () => {
  it("raises a restored card into an empty column", async () => {
    seedStage("s1", "Doing", 1000);
    api.seedNote({ id: "n1", title: "Restored card", collectionId: COLLECTION, stageId: "s1", archived: true });
    const { container } = await renderWith(<BoardView />);

    act(() => session.notes.setArchived("n1", false));

    const card = container.querySelector('[data-board-card="n1"]') as HTMLElement;
    expect(card.parentElement?.style.transform).toBe("translateY(10px)");
  });

  it.each(["archive", "trash"] as const)("removes the dragged card after it is dropped on %s", async (exit) => {
    api.seedNote({ id: "n1", title: "File this card", collectionId: COLLECTION });
    api.seedNote({ id: "n2", title: "Keep on board", collectionId: COLLECTION });
    session.settings.setBoardExitColumn(COLLECTION, exit, true);
    const { container } = await renderWith(<BoardView />);
    const card = container.querySelector('[data-board-card="n1"]')!;
    const target = screen.getByText(exit === "archive" ? "Archive" : "Trash");
    vi.spyOn(card, "getBoundingClientRect").mockReturnValue(new DOMRect(20, 100, 300, 80));
    vi.spyOn(target, "getBoundingClientRect").mockReturnValue(new DOMRect(20, 10, 80, 30));

    fireEvent.mouseDown(within(card as HTMLElement).getByText("File this card"), { button: 0, clientX: 50, clientY: 130 });
    fireEvent.mouseMove(document, { clientX: 50, clientY: 110 });
    fireEvent.mouseMove(document, { clientX: 50, clientY: 20 });
    expect(screen.getAllByText("File this card")).toHaveLength(2);
    await act(async () => {
      fireEvent.mouseUp(document, { clientX: 50, clientY: 20 });
      fireEvent.click(target);
    });

    expect(session.notes.noteById("n1")?.[exit === "archive" ? "archived" : "trashed"]).toBe(true);
    expect(screen.queryByText("File this card")).toBeNull();
    expect(screen.getByText("Keep on board")).toBeTruthy();
    const icon = target.querySelector("span")!;
    await waitFor(() => expect(icon.style.transform).toMatch(/scale\(0\./));
  });

  it("carries a copy as wide as the card, so its title wraps the same", async () => {
    seedStage("s1", "Doing", 1000);
    api.seedNote({ id: "n1", title: "Carry this card", collectionId: COLLECTION });
    const { container } = await renderWith(<BoardView />);
    const card = container.querySelector<HTMLElement>('[data-board-card="n1"]')!;
    Object.defineProperty(card, "offsetWidth", { value: 282 });
    vi.spyOn(card, "getBoundingClientRect").mockReturnValue(new DOMRect(20, 100, 282, 80));

    fireEvent.mouseDown(within(card).getByText("Carry this card"), { button: 0, clientX: 50, clientY: 130 });
    fireEvent.mouseMove(document, { clientX: 50, clientY: 110 });

    const copy = container.querySelector<HTMLElement>("[data-drag-copy]")!;
    expect(copy.style.width).toBe("282px");
    fireEvent.mouseUp(document, { clientX: 50, clientY: 110 });
  });

  it("lays an emptied column's hint over its leaving cards, not below them", async () => {
    seedStage("s1", "Doing", 1000);
    api.seedNote({ id: "n1", title: "Last card", collectionId: COLLECTION, stageId: "s1" });
    await renderWith(<BoardView />);
    const doing = screen.getByRole("region", { name: "Doing" });

    act(() => session.notes.setArchived("n1", true));

    // The card is still fading out, so a hint in the flow would start under it.
    expect(within(doing).getByText("Last card")).toBeTruthy();
    expect(doing.querySelector("[data-empty-column]")!.classList.contains("absolute")).toBe(true);
  });

  it("hands a card dropped on a sidebar collection to that collection", async () => {
    seedStage("s1", "Doing", 1000);
    api.seedNote({ id: "n1", title: "Move this card", collectionId: COLLECTION, stageId: "s1" });
    const { container } = await renderWith(<BoardView />);
    const card = container.querySelector('[data-board-card="n1"]')!;
    vi.spyOn(card, "getBoundingClientRect").mockReturnValue(new DOMRect(300, 100, 300, 80));
    // Stands in for a sidebar collection row, outside the board's DndContext.
    const row = document.createElement("div");
    row.setAttribute("data-note-drop", "");
    const received: string[][] = [];
    row.addEventListener("skippy:note-drop", (event) => received.push([...(event as CustomEvent<{ noteIds: string[] }>).detail.noteIds]));
    document.body.append(row);
    document.elementsFromPoint = (x: number) => (x < 100 ? [row] : []);
    onTestFinished(() => {
      Reflect.deleteProperty(document, "elementsFromPoint");
      row.remove();
    });

    fireEvent.mouseDown(within(card as HTMLElement).getByText("Move this card"), { button: 0, clientX: 350, clientY: 130 });
    fireEvent.mouseMove(document, { clientX: 340, clientY: 130 });
    fireEvent.mouseMove(document, { clientX: 50, clientY: 130 });
    expect(row.hasAttribute("data-drop-hover")).toBe(true);
    await act(async () => {
      fireEvent.mouseUp(document, { clientX: 50, clientY: 130 });
      fireEvent.click(row);
    });

    expect(received).toEqual([["n1"]]);
    expect(row.hasAttribute("data-drop-hover")).toBe(false);
    expect(session.notes.noteById("n1")?.stageId).toBe("s1");
  });

  it("finds the sidebar row under the pointer after the board scrolls sideways", async () => {
    seedStage("s1", "Doing", 1000);
    api.seedNote({ id: "n1", title: "Move this card", collectionId: COLLECTION, stageId: "s1" });
    const { container } = await renderWith(<BoardView />);
    const card = container.querySelector('[data-board-card="n1"]')!;
    vi.spyOn(card, "getBoundingClientRect").mockReturnValue(new DOMRect(300, 100, 300, 80));
    const scroller = card.closest<HTMLElement>('[class*="overflow-x"]')!;
    scroller.style.overflowX = "auto";
    const row = document.createElement("div");
    row.setAttribute("data-note-drop", "");
    const received: string[][] = [];
    row.addEventListener("skippy:note-drop", (event) => received.push([...(event as CustomEvent<{ noteIds: string[] }>).detail.noteIds]));
    document.body.append(row);
    document.elementsFromPoint = (x: number) => (x >= 0 && x < 100 ? [row] : []);
    onTestFinished(() => {
      Reflect.deleteProperty(document, "elementsFromPoint");
      row.remove();
    });

    fireEvent.mouseDown(within(card as HTMLElement).getByText("Move this card"), { button: 0, clientX: 350, clientY: 130 });
    fireEvent.mouseMove(document, { clientX: 340, clientY: 130 });
    // Auto-scroll, or a board already scrolled, shifts dnd-kit's delta but not the pointer.
    scroller.scrollLeft = 120;
    fireEvent.scroll(scroller);
    fireEvent.mouseMove(document, { clientX: 50, clientY: 130 });
    expect(row.hasAttribute("data-drop-hover")).toBe(true);
    await act(async () => {
      fireEvent.mouseUp(document, { clientX: 50, clientY: 130 });
      fireEvent.click(row);
    });

    expect(received).toEqual([["n1"]]);
  });

  it("invites setting up a board that has no columns", async () => {
    api.seedNote({ id: "n1", title: "Loose", collectionId: COLLECTION });
    await renderWith(<BoardView />);
    expect(screen.getByText("Add columns to build a board for this workspace")).toBeTruthy();
    expect(screen.getByRole("button", { name: /Add a column/ })).toBeTruthy();
  });

  it("files cards into their stage columns, Unassigned first", async () => {
    seedStage("s1", "Doing", 1000);
    seedStage("s2", "Done", 2000);
    api.seedNote({ id: "n1", title: "Write tests", collectionId: COLLECTION, stageId: "s1", stagePosition: 1000 });
    api.seedNote({ id: "n2", title: "Loose idea", collectionId: COLLECTION });
    await renderWith(<BoardView />);

    const doing = screen.getByRole("region", { name: "Doing" });
    expect(within(doing).getByText("Write tests")).toBeTruthy();
    const unassigned = screen.getByRole("region", { name: "Unassigned" });
    expect(within(unassigned).getByText("Loose idea")).toBeTruthy();
    expect(within(screen.getByRole("region", { name: "Done" })).getByText("Drop notes here")).toBeTruthy();
    // The phone layout's strip names every column (jsdom has no wide viewport).
    const tabs = screen.getAllByRole("tab").map((t) => t.textContent);
    expect(tabs[0]).toContain("Unassigned");
    expect(tabs[1]).toContain("Doing");
  });

  it("tells an empty Unassigned apart from an empty stage column", async () => {
    seedStage("s1", "Doing", 1000);
    await renderWith(<BoardView />);
    const unassigned = screen.getByRole("region", { name: "Unassigned" });
    const doing = screen.getByRole("region", { name: "Doing" });
    expect(within(unassigned).getByText("Notes you have not placed yet appear here")).toBeTruthy();
    expect(within(doing).getByText("Drop notes here")).toBeTruthy();
    // Each carries its icon above the line.
    expect(unassigned.querySelector("[data-empty-column] svg")).not.toBeNull();
    expect(doing.querySelector("[data-empty-column] svg")).not.toBeNull();
  });

  it("moves focus to the next board tab with the right arrow", async () => {
    seedStage("s1", "Doing", 1000);
    await renderWith(<BoardView />);
    const unassigned = screen.getByRole("tab", { name: /Unassigned/ });
    const doing = screen.getByRole("tab", { name: /Doing/ });
    const pager = screen.getByRole("region", { name: "Unassigned" }).parentElement!.parentElement!;
    const scrollTo = vi.fn(({ left }: ScrollToOptions) => {
      fireEvent.scroll(pager, { target: { scrollLeft: left } });
    });
    Object.defineProperty(pager, "clientWidth", { value: 400 });
    Object.defineProperty(pager, "scrollTo", { value: scrollTo });
    unassigned.focus();
    fireEvent.keyDown(unassigned, { key: "ArrowRight" });
    expect(document.activeElement).toBe(doing);
    expect(scrollTo).toHaveBeenCalledOnce();
    expect(doing.getAttribute("aria-selected")).toBe("true");
    expect(unassigned.tabIndex).toBe(-1);
    const panel = screen.getByRole("tabpanel", { name: /Doing/ });
    expect(doing.getAttribute("aria-controls")).toBe(panel.id);
    expect(panel.hasAttribute("inert")).toBe(false);
    expect(screen.getByRole("tabpanel", { name: /Unassigned/ }).hasAttribute("inert")).toBe(true);
  });

  it("composes a note straight into a column", async () => {
    seedStage("s1", "Doing", 1000);
    await renderWith(<BoardView />);
    const doing = screen.getByRole("region", { name: "Doing" });
    fireEvent.click(within(doing).getByRole("button", { name: /Add note/ }));
    const drafts = Object.keys(session.notes.state.drafts);
    expect(drafts).toHaveLength(1);
    expect(session.notes.noteById(drafts[0]!)?.stageId).toBe("s1");
  });
});

describe("StageEditorDialog", () => {
  it("refuses a duplicate name, then adds the column", async () => {
    seedStage("s1", "Doing", 1000);
    await renderWith(<StageEditorDialog stageId={null} open onOpenChange={() => {}} />);
    const name = screen.getByLabelText("Name");
    fireEvent.change(name, { target: { value: "doing" } });
    fireEvent.click(screen.getByRole("button", { name: "Add" }));
    expect(screen.getByText("That column already exists")).toBeTruthy();

    fireEvent.change(name, { target: { value: "Review" } });
    fireEvent.click(screen.getByRole("button", { name: "Add" }));
    expect(session.notes.stages.map((s) => s.name)).toEqual(["Doing", "Review"]);
  });
});

describe("MoveToStageDialog", () => {
  it("marks the current column and moves the note", async () => {
    seedStage("s1", "Doing", 1000);
    api.seedNote({ id: "n1", title: "Card", collectionId: COLLECTION });
    let open = true;
    await renderWith(<MoveToStageDialog noteIds={["n1"]} open onOpenChange={(v) => (open = v)} />);
    expect(screen.getByRole("option", { name: "Unassigned" }).getAttribute("aria-selected")).toBe("true");
    fireEvent.click(screen.getByRole("option", { name: "Doing" }));
    expect(open).toBe(false);
    expect(session.notes.noteById("n1")?.stageId).toBe("s1");
  });
});
