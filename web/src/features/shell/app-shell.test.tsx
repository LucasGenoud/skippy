import { act, cleanup, fireEvent, render, screen, waitFor, within } from "@testing-library/react";
import { afterEach, beforeAll, beforeEach, expect, it, vi } from "vitest";
import { BoardView } from "@/features/board";
import { JournalView } from "@/features/notes/journal/journal-view";
import { NoteActionsMenu } from "@/features/notes/menu/note-actions-menu";
import { ApiError } from "@/lib/api/errors";
import { generalCollection } from "@/lib/models/workspace";
import { MemoryKeyValueStore } from "@/lib/state/local-cache";
import { SessionProvider } from "@/lib/store/hooks";
import { Session } from "@/lib/store/session";
import { FakeApi } from "@/tests/fake-api";
import { NoteCard } from "@/features/notes/card/note-card";
import { AppShell } from "./index";

// The shell's own rules, end to end over a real session: the keyboard
// shortcuts, sidebar navigation, empty states, and the selection bar.

// The avatar menu reads the auth store, which this test does not build.
vi.mock("./top-bar-controls", async (importOriginal) => ({
  ...(await importOriginal<typeof import("./top-bar-controls")>()),
  UserMenu: () => <button type="button">Account menu</button>,
}));

beforeAll(() => {
  class Observer {
    observe(): void {}
    unobserve(): void {}
    disconnect(): void {}
  }
  Object.assign(globalThis, { ResizeObserver: Observer });
});

let api: FakeApi;
let session: Session;

beforeEach(async () => {
  Element.prototype.scrollIntoView ??= () => undefined;
  window.history.replaceState(null, "", "/");
  api = new FakeApi();
  api.seedNote({ id: "a", title: "Alpha", position: 1 });
  api.labels.set("l1", { id: "l1", workspaceId: "w-default", name: "Work", color: null, icon: null, position: 0 });
  session = new Session({ api, userId: "u-me", cache: new MemoryKeyValueStore(), accountOrigin: "existing", restoredSession: false, offlineGraceMs: 20 });
  await session.notes.load();
});

afterEach(() => {
  cleanup();
  session.dispose();
});

function renderShell(view = <div data-testid="view" />) {
  return render(
    <SessionProvider session={session}>
      <AppShell>{view}</AppShell>
    </SessionProvider>,
  );
}

const key = (k: string, init: KeyboardEventInit = {}): void => {
  act(() => {
    window.dispatchEvent(new KeyboardEvent("keydown", { key: k, bubbles: true, cancelable: true, ...init }));
  });
};

it("focuses search with / and Cmd K, and Escape clears the search", () => {
  renderShell();
  const box = screen.getByRole("searchbox");
  key("/");
  expect(document.activeElement).toBe(box);

  fireEvent.change(box, { target: { value: "alp" } });
  expect(session.ui.state.query).toBe("alp");
  // Printable keys type while the field has focus.
  fireEvent.keyDown(box, { key: "c" });
  expect(session.notes.state.order).toEqual(["a"]);

  fireEvent.keyDown(box, { key: "Escape" });
  expect(session.ui.state.query).toBe("");

  (document.activeElement as HTMLElement).blur();
  key("k", { metaKey: true });
  expect(document.activeElement).toBe(box);
});

it("keeps the phone account button available when it receives focus", () => {
  vi.stubGlobal("matchMedia", (media: string) => ({
    media,
    matches: false,
    addEventListener: () => undefined,
    removeEventListener: () => undefined,
  }));
  try {
    renderShell();
    const account = screen.getByRole("button", { name: "Account menu" });
    act(() => account.focus());
    expect(document.activeElement).toBe(account);
    expect(screen.queryByRole("button", { name: "Search filters" })).toBeNull();
    act(() => screen.getByRole("searchbox").focus());
    expect(screen.getByRole("button", { name: "Search filters" })).toBeTruthy();
  } finally {
    vi.unstubAllGlobals();
  }
});

it("fades the phone bar's icons out before the search ones show", async () => {
  vi.stubGlobal("matchMedia", (media: string) => ({
    media,
    matches: false,
    addEventListener: () => undefined,
    removeEventListener: () => undefined,
  }));
  try {
    renderShell();
    const box = screen.getByRole("searchbox");
    const slot = box.parentElement!.parentElement!.lastElementChild!;
    const opacities = (): number[] => [...slot.children].map((child) => Number((child as HTMLElement).style.opacity || 1));

    act(() => box.focus());
    const overlaps: number[] = [];
    await waitFor(
      () => {
        if (slot.children.length > 1) {
          overlaps.push(Math.min(...opacities()));
        }
        expect(slot.children.length).toBe(1);
      },
      { interval: 8 },
    );

    expect(overlaps.length).toBeGreaterThan(3);
    expect(Math.max(...overlaps)).toBeLessThan(0.25);
  } finally {
    vi.unstubAllGlobals();
  }
});

it("Escape leaves selection mode before it clears the search", () => {
  renderShell();
  act(() => {
    session.ui.setQuery("alpha");
    session.ui.setSelected("a", true);
  });
  key("Escape");
  expect(session.ui.state.selectedIds).toEqual([]);
  expect(session.ui.state.query).toBe("alpha");
  key("Escape");
  expect(session.ui.state.query).toBe("");
});

it("copies the selected notes as one plain-text block", async () => {
  api.seedNote({ id: "b", title: "Beta", content: "Second note", position: 2 });
  api.seedNote({ id: "empty", title: "", content: "", position: 3 });
  await session.notes.refresh();
  const writeText = vi.fn().mockResolvedValue(undefined);
  const clipboard = Object.getOwnPropertyDescriptor(navigator, "clipboard");
  Object.defineProperty(navigator, "clipboard", { configurable: true, value: { writeText } });
  try {
    renderShell();
    act(() => {
      session.ui.setSelected("a", true);
      session.ui.setSelected("empty", true);
      session.ui.setSelected("b", true);
    });
    openSelectionMenu();
    fireEvent.click(screen.getByRole("menuitem", { name: "Copy to clipboard" }));
    expect(writeText).toHaveBeenCalledWith("Alpha\n\nBeta\n\nSecond note");
  } finally {
    if (clipboard) {
      Object.defineProperty(navigator, "clipboard", clipboard);
    } else {
      Reflect.deleteProperty(navigator, "clipboard");
    }
  }
});

it("shares owned notes and retries only the remaining notes after a failure", async () => {
  api.seedNote({ id: "b", title: "Beta", position: 2 });
  api.seedNote({ id: "shared", title: "Shared", owner: { id: "other", name: "Other" }, position: 3 });
  await session.notes.refresh();
  const add = api.addCollaborator.bind(api);
  const collaborate = vi.spyOn(api, "addCollaborator").mockImplementationOnce(add).mockRejectedValueOnce(new ApiError(403, '{"error":"Sharing denied"}'));
  renderShell();
  act(() => {
    session.ui.setSelected("a", true);
    session.ui.setSelected("shared", true);
    session.ui.setSelected("b", true);
  });
  openSelectionMenu();
  fireEvent.click(screen.getByRole("menuitem", { name: "Share" }));
  expect(await screen.findByRole("dialog", { name: "Share 2 notes" })).toBeTruthy();
  expect(screen.getByText(/1 shared note is excluded/)).toBeTruthy();
  fireEvent.change(screen.getByRole("textbox", { name: "Add person by email" }), {
    target: { value: "reader@example.test" },
  });
  fireEvent.click(screen.getByRole("button", { name: "Share" }));
  expect(await screen.findByText("Sharing denied")).toBeTruthy();
  expect(screen.getByText("1 note shared")).toBeTruthy();

  fireEvent.click(screen.getByRole("button", { name: "Share" }));
  await waitFor(() => expect(api.notes.get("b")?.collaborators).toHaveLength(1));
  expect(api.notes.get("a")?.collaborators).toHaveLength(1);
  expect(api.notes.get("shared")?.collaborators).toHaveLength(0);
  expect(collaborate.mock.calls.map(([id]) => id)).toEqual(["a", "b", "b"]);
});

it("starts a note of the pressed kind and opens its editor", () => {
  renderShell();
  key("l");
  const ids = Object.keys(session.notes.state.drafts);
  expect(ids).toHaveLength(1);
  expect(session.notes.noteById(ids[0]!)?.kind).toBe("checklist");
  expect(window.location.pathname).toBe(`/n/${ids[0]}`);
});

it("moves a grid card filed on a board to a column from its menu", async () => {
  const workspace = api.workspaces.get(api.defaultWorkspaceId)!;
  const board = { ...generalCollection(workspace.id), id: "project", name: "Project", layout: "board" as const };
  api.workspaces.set(workspace.id, { ...workspace, collections: [...workspace.collections, board] });
  api.stages.set("stage", { id: "stage", workspaceId: workspace.id, collectionId: board.id, position: 1, name: "Review", color: null });
  api.seedNote({ id: "a", title: "Alpha", collectionId: board.id });
  await session.notes.refresh();
  renderShell(<NoteActionsMenu noteId="a" placement="collection" />);

  fireEvent.click(screen.getByRole("button", { name: "More note options" }));
  // The row says where the note is now.
  const move = await screen.findByRole("button", { name: /Move to…/ });
  expect(move.textContent).toContain("Project");
  fireEvent.click(move);
  fireEvent.click(await screen.findByRole("tab", { name: "Column" }));
  fireEvent.click(await screen.findByText("Review"));
  expect(session.notes.noteById("a")?.stageId).toBe("stage");
});

it("labels a card from its menu, with the current labels shown", async () => {
  api.seedNote({ id: "a", title: "Alpha", labelIds: ["l1"] });
  await session.notes.refresh();
  renderShell(<NoteActionsMenu noteId="a" placement="collection" />);

  fireEvent.click(screen.getByRole("button", { name: "More note options" }));
  const labels = await screen.findByRole("button", { name: /^Labels/ });
  expect(labels.textContent).toContain("Work");
  fireEvent.click(labels);
  const search = await screen.findByPlaceholderText("Enter label name");
  await waitFor(() => expect(document.activeElement).toBe(search));
  fireEvent.click(within(screen.getByRole("listbox")).getByText("Work"));
  expect(session.notes.noteById("a")?.labelIds).toEqual([]);
});

it("opens the shortcut reference with ?", async () => {
  renderShell();
  key("?", { shiftKey: true });
  expect(await screen.findByText("Keyboard shortcuts")).toBeTruthy();
});

it("opens a label from the sidebar and toggles back to the notes", () => {
  renderShell();
  fireEvent.click(screen.getByRole("button", { name: "Work" }));
  expect(session.ui.state.destination).toEqual({ label: "l1" });
  fireEvent.click(screen.getByRole("button", { name: "Work" }));
  expect(session.ui.state.destination).toBe("notes");
});

it("shows every month in the timeline, ordered by creation date", async () => {
  const now = new Date();
  const current = api.seedNote({ id: "today", title: "This month", createdAt: now });
  const older = api.seedNote({
    id: "previous",
    title: "Previous entry",
    createdAt: new Date(now.getFullYear(), now.getMonth() - 1, 1),
    updatedAt: new Date(now.getTime() + 1000),
  });
  await session.notes.load();
  const { rerender } = renderShell(<JournalView notes={[older, current]} query="" composer={null} width={900} />);

  const scroll = screen.getByRole("main");
  const scrollTo = vi.fn();
  Object.defineProperty(scroll, "scrollTo", { value: scrollTo });
  expect(screen.queryByText("Previous entry")).toBeNull();
  expect(screen.queryByRole("button", { name: "Edited" })).toBeNull();
  fireEvent.click(screen.getByRole("button", { name: "Timeline" }));
  const first = screen.getByText("This month");
  const second = screen.getByText("Previous entry");
  expect(first.compareDocumentPosition(second) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
  expect(screen.getByRole("button", { name: "Timeline", pressed: true }).dataset.variant).toBe("secondary");
  expect(screen.getByRole("button", { name: "Previous month" })).toBeTruthy();

  const [recent, past] = document.querySelectorAll<HTMLElement>("[data-timeline-day]");
  const previous = new Date(now.getFullYear(), now.getMonth() - 1, 1);
  vi.spyOn(scroll, "getBoundingClientRect").mockReturnValue(new DOMRect(0, 0, 900, 600));
  vi.spyOn(recent!, "getBoundingClientRect").mockReturnValue(new DOMRect(0, -80, 400, 70));
  const pastRect = vi.spyOn(past!, "getBoundingClientRect").mockReturnValue(new DOMRect(0, 0, 400, 100));
  fireEvent.scroll(scroll);
  expect(screen.getByText(previous.toLocaleDateString("en-US", { month: "long", year: "numeric" }))).toBeTruthy();
  scrollTo.mockClear();
  fireEvent.click(screen.getByRole("button", { name: "Next month" }));
  expect(scrollTo).toHaveBeenCalledWith({ top: -80 });

  pastRect.mockReturnValue(new DOMRect());
  rerender(
    <SessionProvider session={session}>
      <AppShell>
        <JournalView notes={[older, current]} query="" composer={null} width={390} />
      </AppShell>
    </SessionProvider>,
  );
  const [, phonePast] = document.querySelectorAll<HTMLElement>("[data-timeline-day]");
  expect(phonePast).not.toBe(past);
  const monthBar = screen.getByRole("button", { name: "Show calendar" });
  expect(monthBar.textContent).toContain(now.toLocaleDateString("en-US", { month: "long", year: "numeric" }));
  vi.spyOn(phonePast!, "getBoundingClientRect").mockReturnValue(new DOMRect(0, 90, 390, 100));
  fireEvent.scroll(scroll);
  expect(monthBar.textContent).toContain(previous.toLocaleDateString("en-US", { month: "long", year: "numeric" }));
});

it("builds a smart view with the search filter chips", async () => {
  renderShell();
  fireEvent.click(screen.getByRole("button", { name: "Create a smart view" }));
  await screen.findByRole("dialog", { name: "New smart view" });
  fireEvent.change(screen.getByRole("textbox", { name: "Name" }), { target: { value: "Work notes" } });
  const query = screen.getByRole("textbox", { name: "Search" });
  fireEvent.change(query, { target: { value: "project" } });
  fireEvent.click(screen.getByRole("button", { name: "is:pinned" }));
  expect((query as HTMLInputElement).value).toBe("project is:pinned");
  expect(session.ui.state.query).toBe("");
  fireEvent.click(screen.getByRole("button", { name: "Save" }));
  await screen.findByRole("button", { name: "Work notes" });
});

it("gives each sidebar section its own selection wash", () => {
  renderShell();
  const washes = () => Array.from(document.querySelectorAll("[data-sidebar-selection]"));
  const sectionOf = (name: string) => screen.getByRole("button", { name }).closest("section");
  fireEvent.click(screen.getByRole("button", { name: "Archive" }));
  // Archive is workspace-wide, so only the library marks a row.
  expect(washes()).toHaveLength(1);
  expect(washes()[0]?.parentElement).toBe(sectionOf("Archive"));
  fireEvent.click(screen.getByRole("button", { name: "Work" }));
  // A label filters the open collection: both sections mark their row, the library's wash fades.
  expect(washes().map((w) => w.parentElement)).toEqual([sectionOf("General"), sectionOf("Work")]);
});

it("shows the archive's empty state with a way back", () => {
  renderShell();
  fireEvent.click(screen.getByRole("button", { name: "Archive" }));
  expect(screen.getByText("Your archived notes appear here")).toBeTruthy();
  fireEvent.click(screen.getByRole("button", { name: "Browse notes" }));
  expect(session.ui.state.destination).toBe("notes");
});

function Cards({ ids }: { ids: string[] }) {
  return (
    <>
      {ids.map((id) => (
        <NoteCard key={id} noteId={id} variant="grid" />
      ))}
    </>
  );
}

/** Opens the selection pill's "more" menu. */
function openSelectionMenu(): void {
  fireEvent.keyDown(screen.getByRole("button", { name: "More selected-note actions" }), { key: "Enter" });
}

it("trashes the selection from the selection pill and leaves selection mode", async () => {
  renderShell();
  act(() => session.ui.setSelected("a", true));
  expect(await screen.findByRole("toolbar", { name: "1 selected" })).toBeTruthy();
  fireEvent.click(screen.getByRole("button", { name: "Move selected notes to Trash" }));
  expect(session.notes.noteById("a")?.trashed).toBe(true);
  expect(session.ui.state.selectedIds).toEqual([]);
});

it("opens the pill's pickers over their buttons, not as centred dialogs", async () => {
  await api.createWorkspace("w-elsewhere", "Elsewhere");
  await session.notes.refresh();
  renderShell();
  act(() => session.ui.setSelected("a", true));
  await screen.findByRole("toolbar", { name: "1 selected" });

  fireEvent.click(screen.getByRole("button", { name: "Change selected note colors" }));
  const colors = await screen.findByRole("dialog", { name: "Background" });
  expect(colors.getAttribute("data-slot")).toBe("popover-content");
  expect(colors.getAttribute("data-side")).toBe("top");
  fireEvent.keyDown(colors, { key: "Escape" });
  await waitFor(() => expect(screen.queryByRole("dialog", { name: "Background" })).toBeNull());

  openSelectionMenu();
  fireEvent.click(screen.getByRole("menuitem", { name: "Move to workspace" }));
  const workspaces = await screen.findByRole("dialog", { name: "Move to workspace" });
  expect(workspaces.getAttribute("data-slot")).toBe("popover-content");
  fireEvent.click(within(workspaces).getByRole("option", { name: /Elsewhere/ }));
  expect(session.notes.noteById("a")?.workspaceId).toBe("w-elsewhere");
  expect(session.ui.state.selectedIds).toEqual([]);
});

it("keeps the wide top bar searching while the pill holds the selection", async () => {
  renderShell();
  act(() => session.ui.setSelected("a", true));
  await screen.findByRole("toolbar", { name: "1 selected" });
  expect(screen.getByLabelText("Search your notes")).toBeTruthy();
  expect(screen.queryByRole("button", { name: "Select all" })).toBeNull();
});

it("selects every note in view from the count chip, then lets them all go", async () => {
  api.seedNote({ id: "b", title: "Beta", position: 2 });
  await session.notes.refresh();
  renderShell();
  act(() => session.ui.setSelected("a", true));
  const chip = await screen.findByRole("button", { name: "1 of 2, Select all" });
  fireEvent.click(chip);
  expect([...session.ui.state.selectedIds].sort()).toEqual(["a", "b"]);
  fireEvent.click(screen.getByRole("button", { name: "2 of 2, Deselect all" }));
  expect(session.ui.state.selectedIds).toEqual([]);
});

it("right-click on a selected card acts on the whole selection", async () => {
  api.seedNote({ id: "b", title: "Beta", position: 2 });
  api.seedNote({ id: "c", title: "Gamma", position: 3 });
  await session.notes.refresh();
  renderShell(<Cards ids={["a", "b", "c"]} />);
  act(() => {
    session.ui.setSelected("a", true);
    session.ui.setSelected("b", true);
  });
  fireEvent.contextMenu(document.querySelector('[data-note-card="b"]')!);
  expect(await screen.findByText("2 selected")).toBeTruthy();
  fireEvent.click(screen.getByRole("button", { name: "Out of the way, kept" }));
  expect(session.notes.noteById("a")?.archived).toBe(true);
  expect(session.notes.noteById("b")?.archived).toBe(true);
  expect(session.notes.noteById("c")?.archived).toBe(false);
  expect(session.ui.state.selectedIds).toEqual([]);
});

it("right-click on a card outside the selection acts on that card alone", async () => {
  api.seedNote({ id: "b", title: "Beta", position: 2 });
  api.seedNote({ id: "c", title: "Gamma", position: 3 });
  await session.notes.refresh();
  renderShell(<Cards ids={["a", "b", "c"]} />);
  act(() => {
    session.ui.setSelected("a", true);
    session.ui.setSelected("b", true);
  });
  fireEvent.contextMenu(document.querySelector('[data-note-card="c"]')!);
  fireEvent.click(await screen.findByRole("button", { name: "Out of the way, kept" }));
  expect(session.notes.noteById("c")?.archived).toBe(true);
  expect(session.notes.noteById("a")?.archived).toBe(false);
  expect([...session.ui.state.selectedIds].sort()).toEqual(["a", "b"]);
});

it("ignores shortcuts while a note is open", async () => {
  renderShell();
  act(() => {
    window.history.pushState(null, "", "/n/a");
    window.dispatchEvent(new PopStateEvent("popstate"));
  });
  key("c");
  expect(Object.keys(session.notes.state.drafts)).toHaveLength(0);
  act(() => {
    window.history.pushState(null, "", "/");
    window.dispatchEvent(new PopStateEvent("popstate"));
  });
  await waitFor(() => undefined);
});

it("opens the shortcut reference from outside the shell through a host", async () => {
  const { ShortcutHelpHost, openShortcutHelp } = await import("./shortcut-help");
  render(<ShortcutHelpHost />);
  expect(screen.queryByText("Keyboard shortcuts")).toBeNull();
  act(() => openShortcutHelp());
  expect(await screen.findByText("Keyboard shortcuts")).toBeTruthy();
});

it("opens Manage collections on the first click", () => {
  renderShell();
  fireEvent.click(screen.getByRole("button", { name: "Manage collections" }));
  expect(screen.getByRole("heading", { name: "Manage collections" })).toBeTruthy();
  expect(screen.getByRole("button", { name: "New collection" })).toBeTruthy();
});

it("offers every kind beside a wide quick-add bar", async () => {
  const width = Object.getOwnPropertyDescriptor(Element.prototype, "clientWidth");
  Object.defineProperty(Element.prototype, "clientWidth", { configurable: true, get: () => 1200 });
  try {
    renderShell();
    // The bar has its own "New note" kind button; the corner one is the one that unfolds.
    const corner = screen.getAllByRole("button", { name: "New note" }).find((button) => button.hasAttribute("aria-expanded"))!;
    fireEvent.click(corner);
    expect(await screen.findByRole("button", { name: "Tracker" })).toBeTruthy();
    expect(screen.getByRole("button", { name: "Drawing" })).toBeTruthy();
    expect(screen.getByRole("button", { name: "Checklist" })).toBeTruthy();
    expect(screen.getByRole("button", { name: "Markdown" })).toBeTruthy();
  } finally {
    if (width) {
      Object.defineProperty(Element.prototype, "clientWidth", width);
    }
  }
});

it("keeps every kind on the button without a quick-add bar, and hides the ones turned off", async () => {
  act(() => session.settings.setKindOffered("drawing", false));
  renderShell();
  fireEvent.click(screen.getByRole("button", { name: "New note" }));
  expect(await screen.findByRole("button", { name: "Checklist" })).toBeTruthy();
  expect(screen.getByRole("button", { name: "Tracker" })).toBeTruthy();
  expect(screen.queryByRole("button", { name: "Drawing" })).toBeNull();
});

it("leaves a calendar collection's empty days to its journal", async () => {
  const general = session.notes.activeCollection!;
  await act(async () => {
    session.notes.saveCollection({ ...general, layout: "calendar" });
    session.ui.showDestination("archive");
  });
  renderShell();
  act(() => session.notes.moveToTrash("a"));
  act(() => session.ui.showDestination("notes"));
  expect(screen.queryByText("Notes you add appear here")).toBeNull();
});

it.each([
  ["Work", "No notes with this label yet"],
  ["Reviews", "No notes match this smart view"],
])("keeps the board in charge of the empty %s filter", async (filter, gridMessage) => {
  const collection = session.notes.activeCollection!;
  api.stages.set("doing", { id: "doing", workspaceId: api.defaultWorkspaceId, collectionId: collection.id, name: "Doing", color: null, position: 1000 });
  await session.notes.load();
  session.ui.setLayoutOverride(collection.id, "board");
  session.notes.addSavedView({ name: "Reviews", query: "review" });
  renderShell(<BoardView />);

  expect(screen.getByText("Alpha")).toBeTruthy();
  fireEvent.click(screen.getByRole("button", { name: filter }));
  await waitFor(() => expect(screen.queryByText("Alpha")).toBeNull());
  expect(screen.getByRole("region", { name: "Doing" })).toBeTruthy();
  expect(screen.queryByText(gridMessage)).toBeNull();
  expect(screen.getByRole("main").classList.contains("overflow-y-hidden")).toBe(true);
});

it("opens the collection's settings with Cmd G", async () => {
  renderShell();
  key("g", { metaKey: true });
  expect(await screen.findByRole("dialog")).toBeTruthy();
});
