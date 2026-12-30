import { act, cleanup, fireEvent, render, screen } from "@testing-library/react";
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { generalCollection, makeNote, makeWorkspace, noteToJson, parseNote, type Note } from "@/lib/models";
import { linkCandidates } from "@/lib/state/note-links";
import { MemoryKeyValueStore } from "@/lib/state/local-cache";
import { noteAvailability } from "@/lib/state/note-availability";
import { Tracker } from "@/lib/state/tracker";
import { sectionsOf, SessionProvider, templatesOf, type Destination } from "@/lib/store";
import { Session } from "@/lib/store/session";
import { computeWorkspaceStats } from "@/lib/util/workspace-stats";
import { FakeApi } from "@/tests/fake-api";
import { settle } from "@/tests/helpers";

import { NoteCard } from "./card/note-card";
import { TemplatePicker } from "./template-picker";

// Templates: where they show, and what a note started from one carries
// (`templates_test.dart`).

const HOME = "w-default";
const TRIPS = "trips";
const general = generalCollection(HOME);

let api: FakeApi;
let session: Session;

beforeEach(async () => {
  vi.useFakeTimers();
  api = new FakeApi();
  const me = { id: api.account.id, name: api.account.name };
  api.workspaces.set(
    HOME,
    makeWorkspace({ id: HOME, name: "Home", isDefault: true, owner: me, collections: [general, { ...general, id: TRIPS, name: "Trips", position: 9 }] }),
  );
  const label = { name: "L", workspaceId: HOME, color: null, icon: null, position: 0 };
  api.labels.set("everywhere", { ...label, id: "everywhere", name: "Everywhere", collectionId: null });
  api.labels.set("trips-only", { ...label, id: "trips-only", name: "Trips only", collectionId: TRIPS });
  api.notes.set(
    "t1",
    makeNote({
      id: "t1",
      workspaceId: HOME,
      collectionId: TRIPS,
      kind: "checklist",
      isTemplate: true,
      title: "Packing",
      color: "teal",
      items: [
        { id: "a", text: "Clothes", done: true, depth: 0 },
        { id: "b", text: "Socks", done: false, depth: 1 },
      ],
      labelIds: ["everywhere", "trips-only"],
      owner: me,
    }),
  );
  api.notes.set("n1", makeNote({ id: "n1", workspaceId: HOME, collectionId: general.id, title: "Rome", owner: me }));
  session = new Session({
    api,
    userId: api.account.id,
    cache: new MemoryKeyValueStore(),
    accountOrigin: "existing",
    restoredSession: false,
    offlineGraceMs: 20,
  });
  await session.notes.load();
  await settle();
});

afterEach(() => {
  cleanup();
  session.dispose();
  vi.useRealTimers();
});

const noteOf = (id: string): Note => session.notes.noteById(id)!;

function shown(destination: Destination, query = ""): string[] {
  const ui = session.ui;
  ui.selectDestination(destination);
  ui.setQuery(query);
  const { pinned, others } = sectionsOf(session.notes.store.getState(), ui.state, api.account.id, false);
  return [...pinned, ...others].map((n) => n.id);
}

it("templates show on their own page and nowhere else", () => {
  expect(shown("templates")).toEqual(["t1"]);
  expect(shown("all")).toEqual(["n1"]);
  expect(shown("all", "packing")).toEqual([]);
  session.notes.selectCollection(TRIPS);
  expect(shown("notes")).toEqual([]);
  expect(shown({ label: "everywhere" })).toEqual([]);
  expect(session.notes.notesForExport.map((n) => n.id)).toEqual(["n1"]);
  const all = session.notes.notesInWorkspace(HOME);
  expect(linkCandidates(all, "Pack")).toEqual([]);
  expect(computeWorkspaceStats({ notes: all, labels: [], stages: [], now: new Date() }).activeNotes).toBe(1);
});

it("a trashed template waits in Trash and comes back as one", () => {
  session.notes.moveToTrash("t1");
  expect(shown("templates")).toEqual([]);
  expect(shown("trash")).toEqual(["t1"]);
  session.notes.restoreFromTrash("t1");
  expect(shown("templates")).toEqual(["t1"]);
});

it("a note starts from a template in the open collection", async () => {
  session.notes.selectCollection(general.id);
  const note = session.notes.startFromTemplate("t1")!;
  expect(note).toMatchObject({ isTemplate: false, title: "Packing", color: "teal", collectionId: general.id });
  expect(note.items.map((i) => [i.text, i.done, i.depth])).toEqual([
    ["Clothes", false, 0],
    ["Socks", false, 1],
  ]);
  // A label limited to another collection has no place here.
  expect(note.labelIds).toEqual(["everywhere"]);
  await settle();
  expect(api.notes.get(note.id)?.isTemplate).toBe(false);
});

it("saving a note as a template leaves the note alone", async () => {
  const template = session.notes.saveAsTemplate("n1")!;
  expect(template).toMatchObject({ isTemplate: true, title: "Rome" });
  expect(noteOf("n1").isTemplate).toBe(false);
  expect(templatesOf(session.notes.store.getState(), HOME)).toHaveLength(2);
  await settle();
  expect(api.notes.get(template.id)?.isTemplate).toBe(true);
  expect(parseNote(noteToJson(template)).isTemplate).toBe(true);
});

it("a tracker template starts from nothing logged", () => {
  const draft = session.notes.createDraft({ kind: "tracker" });
  session.notes.updateNoteContent(draft.id, { content: new Tracker("habit").toggle(new Date(2026, 11, 1)).encode() });
  const tracker = Tracker.parse(session.notes.saveAsTemplate(draft.id)!.content);
  expect(tracker.style).toBe("habit");
  expect(tracker.total).toBe(0);
});

it("deleting a collection keeps its templates", () => {
  session.notes.deleteCollection(TRIPS);
  expect(noteOf("t1")).toMatchObject({ trashed: false, collectionId: general.id, labelIds: ["everywhere"] });
});

it("a template takes nothing that belongs to a note", () => {
  const can = noteAvailability(session.notes, noteOf("t1"));
  expect(can).toMatchObject({
    canUseAsNote: false,
    canArchive: false,
    canAssign: false,
    canMoveToCollection: false,
    canSaveAsTemplate: false,
    canStartNote: true,
    canTrash: true,
  });
});

it("the picker starts a note from the template picked", () => {
  const close = vi.fn();
  render(
    <SessionProvider session={session}>
      <TemplatePicker open onOpenChange={close} />
    </SessionProvider>,
  );
  fireEvent.click(screen.getByRole("button", { name: "Packing" }));
  expect(close).toHaveBeenCalledWith(false);
  expect(Object.values(session.notes.store.getState().notes).filter((n) => n.title === "Packing" && !n.isTemplate)).toHaveLength(1);
});

it("a template's card uses it instead of archiving or reminding", () => {
  const { container } = render(
    <SessionProvider session={session}>
      <NoteCard noteId="t1" variant="grid" />
    </SessionProvider>,
  );
  act(() => {
    fireEvent.pointerEnter(container.querySelector("[data-note-card]")!, { pointerType: "mouse" });
  });
  expect(screen.getByRole("button", { name: "Use template" })).toBeTruthy();
  expect(screen.queryByRole("button", { name: "Archive note" })).toBeNull();
  expect(screen.queryByRole("button", { name: "Add reminder" })).toBeNull();
});
