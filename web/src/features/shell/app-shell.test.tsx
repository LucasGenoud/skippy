import { act, cleanup, fireEvent, render, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeAll, beforeEach, expect, it, vi } from "vitest";
import { BoardView } from "@/features/board";
import { JournalView } from "@/features/notes/journal/journal-view";
import { MemoryKeyValueStore } from "@/lib/state/local-cache";
import { SessionProvider } from "@/lib/store/hooks";
import { Session } from "@/lib/store/session";
import { FakeApi } from "@/tests/fake-api";
import { AppShell } from "./index";

// The shell's own rules, end to end over a real session: the keyboard
// shortcuts, sidebar navigation, empty states, and the selection bar.

// The avatar menu reads the auth store, which this test does not build.
vi.mock("./top-bar-controls", async (importOriginal) => ({
  ...(await importOriginal<typeof import("./top-bar-controls")>()),
  UserMenu: () => <span data-testid="user-menu" />,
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

it("starts a note of the pressed kind and opens its editor", () => {
  renderShell();
  key("l");
  const ids = Object.keys(session.notes.state.drafts);
  expect(ids).toHaveLength(1);
  expect(session.notes.noteById(ids[0]!)?.kind).toBe("checklist");
  expect(window.location.pathname).toBe(`/n/${ids[0]}`);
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
  renderShell(<JournalView notes={[older, current]} query="" composer={null} width={900} />);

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
  vi.spyOn(past!, "getBoundingClientRect").mockReturnValue(new DOMRect(0, 0, 400, 100));
  fireEvent.scroll(scroll);
  expect(screen.getByText(previous.toLocaleDateString("en-US", { month: "long", year: "numeric" }))).toBeTruthy();
  scrollTo.mockClear();
  fireEvent.click(screen.getByRole("button", { name: "Next month" }));
  expect(scrollTo).toHaveBeenCalledWith({ top: -80 });
});

it("builds a smart view with the search filter chips", async () => {
  renderShell();
  fireEvent.click(screen.getByRole("button", { name: "Create a smart view" }));
  await screen.findByRole("dialog", { name: "New smart view" });
  fireEvent.change(screen.getByRole("textbox", { name: "Name" }), { target: { value: "Work notes" } });
  const query = screen.getByRole("textbox", { name: "Search" });
  fireEvent.change(query, { target: { value: "project" } });
  fireEvent.click(screen.getByRole("button", { name: "Search filters" }));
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

it("trashes the selection from the selection bar and leaves selection mode", async () => {
  renderShell();
  act(() => session.ui.setSelected("a", true));
  expect(await screen.findByText("selected")).toBeTruthy();
  fireEvent.click(screen.getByRole("button", { name: "Move selected notes to Trash" }));
  expect(session.notes.noteById("a")?.trashed).toBe(true);
  expect(session.ui.state.selectedIds).toEqual([]);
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

it("offers only the editor kinds beside a wide quick-add bar", async () => {
  const width = Object.getOwnPropertyDescriptor(Element.prototype, "clientWidth");
  Object.defineProperty(Element.prototype, "clientWidth", { configurable: true, get: () => 1200 });
  try {
    renderShell();
    fireEvent.click(screen.getByRole("button", { name: "Other kinds of note" }));
    expect(await screen.findByRole("button", { name: "Tracker" })).toBeTruthy();
    expect(screen.getByRole("button", { name: "Drawing" })).toBeTruthy();
    expect(screen.queryByRole("button", { name: "Checklist" })).toBeNull();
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
