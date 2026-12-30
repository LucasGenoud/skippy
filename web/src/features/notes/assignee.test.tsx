import { act, cleanup, fireEvent, render, screen } from "@testing-library/react";
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { generalCollection, makeWorkspace, noteToJson, parseNote } from "@/lib/models";
import { MemoryKeyValueStore } from "@/lib/state/local-cache";
import { noteAvailability } from "@/lib/state/note-availability";
import { peopleOn } from "@/lib/state/assignees";
import { SessionProvider } from "@/lib/store";
import { Session } from "@/lib/store/session";
import { FakeApi } from "@/tests/fake-api";
import { settle } from "@/tests/helpers";

import { AssigneeChoices } from "./assignee";
import { NoteCard } from "./card/note-card";

// Giving a note to someone: who is offered, what the card shows, and when
// the assignment lets go (`assignee_test.dart`).

const ME = { id: "u-me", name: "Ada" };
const BOB = { id: "u-bob", name: "Bob" };
const ZOE = { id: "u-zoe", name: "Zoe" };

let api: FakeApi;
let session: Session;

beforeEach(async () => {
  vi.useFakeTimers();
  api = new FakeApi();
  const workspace = (id: string, members: (typeof ME)[]) =>
    makeWorkspace({ id, name: id, isDefault: id === "w-default", owner: ME, members, collections: [generalCollection(id)] });
  api.workspaces.set("w-default", workspace("w-default", [ZOE, BOB]));
  api.workspaces.set("w-solo", workspace("w-solo", []));
  api.seedNote({ id: "n1", title: "Groceries", workspaceId: "w-default", owner: ME });
  api.seedNote({ id: "alone", title: "Mine", workspaceId: "w-solo", owner: ME });
  session = new Session({ api, userId: "u-me", cache: new MemoryKeyValueStore(), accountOrigin: "existing", restoredSession: false, offlineGraceMs: 20 });
  await session.notes.load();
});

afterEach(() => {
  cleanup();
  session.dispose();
  vi.useRealTimers();
});

const assignee = (): string | null => session.notes.noteById("n1")?.assignee?.id ?? null;

it("assigns from the picker, shows the face on the card, and tells the server", async () => {
  render(
    <SessionProvider session={session}>
      <NoteCard noteId="n1" variant="grid" />
      <AssigneeChoices noteIds={["n1"]} onDone={() => {}} />
    </SessionProvider>,
  );
  const offered = screen.getAllByRole("option").map((o) => o.textContent);
  expect(offered.slice(0, 3)).toEqual(["AAda (you)", "BBob", "ZZoe"]);
  expect(offered[3]).toContain("No one");
  expect(screen.queryByRole("img", { name: "Assigned to Bob" })).toBeNull();

  fireEvent.click(screen.getByRole("option", { name: /Bob/ }));
  expect(assignee()).toBe("u-bob");
  expect(screen.getByRole("img", { name: "Assigned to Bob" })).toBeTruthy();
  await act(() => settle());
  expect(api.notes.get("n1")?.assignee?.id).toBe("u-bob");

  fireEvent.click(screen.getByRole("option", { name: "No one" }));
  await act(() => settle());
  expect(api.notes.get("n1")?.assignee).toBeNull();
});

it("offers assigning only where someone else can open the note", () => {
  const can = (id: string): boolean => noteAvailability(session.notes, session.notes.noteById(id)).canAssign;
  expect(can("n1")).toBe(true);
  expect(can("alone")).toBe(false);
  const note = session.notes.noteById("n1")!;
  expect(peopleOn(note, session.notes.workspaceById("w-default"), "u-me").map((p) => p.name)).toEqual(["Ada", "Bob", "Zoe"]);
});

it("lets go when the person can no longer open the note", () => {
  session.notes.assignNote("n1", BOB);
  session.notes.removeWorkspaceMember("w-default", "u-bob");
  expect(assignee()).toBeNull();

  session.notes.assignNote("n1", ZOE);
  session.notes.moveNoteToWorkspace("n1", "w-solo");
  expect(assignee()).toBeNull();
});

it("keeps the assignee in the offline cache", () => {
  session.notes.assignNote("n1", BOB);
  expect(parseNote(noteToJson(session.notes.noteById("n1")!)).assignee?.name).toBe("Bob");
});
