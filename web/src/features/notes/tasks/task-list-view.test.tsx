import { act, cleanup, fireEvent, render, screen, waitFor, within } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

import type { ChecklistItem, Note } from "@/lib/models";
import { MemoryKeyValueStore } from "@/lib/state/local-cache";
import { SessionProvider, useNotesSelector } from "@/lib/store/hooks";
import { Session } from "@/lib/store/session";
import { FakeApi } from "@/tests/fake-api";

import { TaskListView } from "./task-list-view";

// Ported from `app/test/task_list_view_test.dart`. Only Date is faked, so
// animations and the store's timers run normally.
const NOW = new Date(2026, 11, 6, 12, 0);

let api: FakeApi;
let session: Session;

const item = (id: string, text: string, extra: Partial<ChecklistItem> = {}): ChecklistItem => ({ id, text, done: false, depth: 0, ...extra });

beforeEach(() => {
  vi.useFakeTimers({ toFake: ["Date"] });
  vi.setSystemTime(NOW);
  api = new FakeApi();
  session = new Session({ api, userId: "u-me", cache: new MemoryKeyValueStore(), accountOrigin: "existing", restoredSession: false, offlineGraceMs: 20 });
  api.seedNote({ id: "groceries", kind: "checklist", title: "Groceries", position: 2, items: [item("milk", "Milk"), item("eggs", "Eggs", { done: true })] });
  api.seedNote({
    id: "admin",
    kind: "checklist",
    title: "Admin",
    position: 1,
    items: [item("passport", "Renew passport")],
    itemReminders: { passport: { itemId: "passport", at: new Date(2026, 11, 5, 9), repeat: null } },
  });
  api.seedNote({ id: "memo", title: "Memo" });
});

afterEach(() => {
  cleanup();
  session.dispose();
  vi.useRealTimers();
});

/** The view over every note the store holds, in custom order, as the notes view hands them over. */
function AllNotes() {
  const notes = useNotesSelector((s) =>
    Object.values(s.notes)
      .filter((n): n is Note => n !== null && n !== undefined)
      .sort((a, b) => a.position - b.position),
  );
  return <TaskListView notes={notes} composes />;
}

async function renderView() {
  await act(async () => {
    await session.notes.load();
  });
  return render(
    <SessionProvider session={session}>
      <AllNotes />
    </SessionProvider>,
  );
}

const section = (id: string): HTMLElement => document.querySelector(`[data-task-section="${id}"]`) as HTMLElement;

describe("TaskListView", () => {
  it("shows each list as a section of open tasks", async () => {
    await renderView();

    expect(within(section("groceries")).getByText("Groceries")).toBeTruthy();
    expect(screen.getByText("Milk")).toBeTruthy();
    expect(screen.queryByText("Eggs")).toBeNull();
    expect(screen.getByText("2 open · 1 overdue")).toBeTruthy();
    expect(screen.getByText("1 other note isn't a list")).toBeTruthy();

    fireEvent.click(screen.getByText("1 done"));
    await waitFor(() => expect(screen.getByText("Eggs")).toBeTruthy());
  });

  it("checking a task folds it under done", async () => {
    await renderView();

    fireEvent.click(within(section("groceries")).getByRole("checkbox", { name: "Milk" }));

    expect(session.notes.noteById("groceries")?.items[0]?.done).toBe(true);
    await waitFor(() => expect(screen.queryByText("Milk")).toBeNull());
    expect(screen.getByText("2 done")).toBeTruthy();
  });

  it("overdue filter sorts by date and names each list", async () => {
    await renderView();

    fireEvent.click(screen.getByRole("radio", { name: "Overdue" }));

    await waitFor(() => expect(screen.queryByText("Milk")).toBeNull());
    expect(screen.getByText("Renew passport")).toBeTruthy();
    expect(document.querySelector("[data-task-section]")).toBeNull();
    // By due date the list name rides on the task.
    expect(within(document.querySelector("[data-task-list]") as HTMLElement).getAllByText("Admin").length).toBeGreaterThan(0);
  });

  it("the composer adds a task to the first list with something left", async () => {
    await renderView();
    expect(screen.getByRole("button", { name: "Add to list" }).textContent).toContain("Admin");

    const field = screen.getByRole("textbox", { name: "Add a task" });
    fireEvent.change(field, { target: { value: "Bread" } });
    fireEvent.keyDown(field, { key: "Enter" });

    expect(session.notes.noteById("admin")?.items.at(-1)?.text).toBe("Bread");
    await waitFor(() => expect(within(section("admin")).getByText("Bread")).toBeTruthy());
  });
});
