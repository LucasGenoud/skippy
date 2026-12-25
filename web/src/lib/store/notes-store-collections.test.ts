import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { freeTextRewriteTask, generalCollection, makeWorkspace, type Label } from "@/lib/models";
import { FakeApi } from "@/tests/fake-api";
import { settle, testStore } from "@/tests/helpers";
import type { NotesStore } from "./notes-store";
import { activeSortOf, collectionLabelsOf, elsewhereOf, sectionsOf } from "./selectors";
import type { UiController } from "./ui-store";

// Labels limited to a collection (`notes_store_labels.dart`), the local
// pruning that mirrors the server on moves, narrowing and collection
// deletes, and the smaller store changes since: upload dedupe, free-text
// rewrites, transcribing again.

const WS = "w-default";
const GENERAL = `${WS}-general`;
const READING = "reading";

const label = (id: string, name: string, collectionId: string | null, position: number): Label => ({
  id,
  workspaceId: WS,
  name,
  color: null,
  icon: null,
  position,
  collectionId,
});

let api: FakeApi;
let store: NotesStore;
let ui: UiController;

beforeEach(async () => {
  vi.useFakeTimers();
  api = new FakeApi();
  api.workspaces.set(
    WS,
    makeWorkspace({
      id: WS,
      name: "My notes",
      isDefault: true,
      owner: { id: "u-me", name: "Me" },
      collections: [generalCollection(WS), { ...generalCollection(WS), id: READING, name: "Reading", position: 1024 }],
    }),
  );
  api.labels.set("urgent", label("urgent", "Urgent", null, 1));
  api.labels.set("fiction", label("fiction", "Fiction", READING, 2));
  api.seedNote({ id: "book", collectionId: READING, title: "Dune", labelIds: ["urgent", "fiction"] });
  api.seedNote({ id: "todo", collectionId: GENERAL, title: "Call", labelIds: ["urgent"] });
  ({ store, ui } = testStore(api));
  await store.load();
});

afterEach(() => {
  store.dispose();
  vi.useRealTimers();
});

describe("labels limited to a collection", () => {
  it("offers the open collection's labels, and a note those of its own", () => {
    expect(store.labels.map((l) => l.id)).toEqual(["urgent"]);
    store.selectCollection(READING);
    expect(store.labels.map((l) => l.id)).toEqual(["urgent", "fiction"]);
    expect(collectionLabelsOf(store.state, ui.state).map((l) => l.id)).toEqual(["urgent", "fiction"]);
    expect(store.labelsForNote(store.noteById("todo")!).map((l) => l.id)).toEqual(["urgent"]);
    expect(store.labelsInWorkspace(WS).map((l) => l.id)).toEqual(["urgent", "fiction"]);
    expect(store.labelById("fiction")?.name).toBe("Fiction");
  });

  it("leaves a label view whose label the newly opened collection does not offer", () => {
    store.selectCollection(READING);
    ui.selectDestination({ label: "fiction" });
    store.selectCollection(GENERAL);
    expect(ui.state.destination).toBe("notes");
  });

  it("creates a label limited to a collection only when there is more than one", async () => {
    store.selectCollection(READING);
    expect(store.newLabelScope()).toBe(READING);
    const poetry = store.createLabel("Poetry", { collectionId: store.newLabelScope() });
    expect(poetry.collectionId).toBe(READING);
    await settle();
    expect(api.labels.get(poetry.id)?.collectionId).toBe(READING);
  });

  it("narrowing a label takes it off notes filed elsewhere, at once and on the server", async () => {
    expect(store.notesLosingLabel("urgent", READING)).toBe(1);
    store.setLabelCollection("urgent", READING);
    expect(store.noteById("todo")?.labelIds).toEqual([]);
    expect(store.noteById("book")?.labelIds).toContain("urgent");
    await settle();
    expect(api.labels.get("urgent")?.collectionId).toBe(READING);
    expect(api.notes.get("todo")?.labelIds).toEqual([]);
    store.setLabelCollection("urgent", null);
    await settle();
    expect(api.labels.get("urgent")?.collectionId).toBeNull();
  });

  it("a rename keeps the label's scope", async () => {
    store.updateLabel("fiction", { name: "Novels" });
    expect(store.labelById("fiction")?.collectionId).toBe(READING);
    await settle();
    expect(api.labels.get("fiction")).toMatchObject({ name: "Novels", collectionId: READING });
  });

  it("moving a note drops the labels limited to the collection it left", async () => {
    store.moveToCollection("book", GENERAL);
    expect(store.noteById("book")?.labelIds).toEqual(["urgent"]);
    await settle();
    expect(api.notes.get("book")?.labelIds).toEqual(["urgent"]);
  });

  it("deleting a collection takes its labels with it", async () => {
    store.deleteCollection(READING);
    expect(store.labelById("fiction")).toBeNull();
    expect(store.noteById("book")).toMatchObject({ trashed: true, labelIds: ["urgent"] });
    await settle();
    expect(api.labels.has("fiction")).toBe(false);
  });

  it("a workspace move keeps only labels that fit where the note lands", async () => {
    const other = makeWorkspace({ id: "w-other", name: "Other", owner: { id: "u-me", name: "Me" }, collections: [generalCollection("w-other")] });
    api.workspaces.set("w-other", other);
    api.labels.set("there", { ...label("there", "There", null, 3), workspaceId: "w-other" });
    await store.refresh();
    store.moveNoteToWorkspace("book", "w-other");
    expect(store.noteById("book")).toMatchObject({ workspaceId: "w-other", labelIds: [] });
  });
});

describe("searching beyond the open collection", () => {
  const elsewhere = (): string[][] => elsewhereOf(store.state, ui.state, "u-me", false).map((g) => [g.collection.id, ...g.ids]);
  const shown = (): string[] => {
    const { pinned, others } = sectionsOf(store.state, ui.state, "u-me", false);
    return [...pinned, ...others].map((n) => n.id).sort();
  };

  it("groups what the other collections hold, only while something is typed", () => {
    store.selectCollection(GENERAL);
    expect(elsewhere()).toEqual([]);
    ui.setQuery("dune");
    expect(shown()).toEqual([]);
    expect(elsewhere()).toEqual([[READING, "book"]]);
  });

  it("keeps a label's filter on what it finds elsewhere", () => {
    store.selectCollection(GENERAL);
    ui.selectDestination({ label: "urgent" });
    ui.setQuery("dune");
    expect(elsewhere()).toEqual([[READING, "book"]]);
  });

  it("shows every collection in All notes and carries a search there", () => {
    store.selectCollection(GENERAL);
    ui.selectDestination("all");
    expect(shown()).toEqual(["book", "todo"]);
    expect(activeSortOf(store.state, ui.state)).toBe("edited");

    ui.selectDestination("notes");
    ui.searchAllNotes("dune");
    expect(ui.state.destination).toBe("all");
    expect(shown()).toEqual(["book"]);
    expect(elsewhere()).toEqual([]);
  });
});

describe("saving a collection", () => {
  const live = (id: string) => store.workspaceById(WS)!.collections.find((c) => c.id === id)!;

  it("keeps a temporary sort through renames and reorders", () => {
    store.selectCollection(READING);
    ui.setSortOverride(READING, "oldest");
    const opened = live(READING);
    expect(store.editCollection(opened, { ...opened, name: "Books" })).toBe(true);
    expect(activeSortOf(store.state, ui.state)).toBe("oldest");
    store.moveCollection(READING, 0);
    expect(activeSortOf(store.state, ui.state)).toBe("oldest");
  });

  it("lands an edit on the latest copy, keeping what changed meanwhile", async () => {
    const opened = live(READING);
    // While the editor is open, the list is reordered and the colour changes.
    store.moveCollection(READING, 0);
    store.saveCollection({ ...live(READING), color: "#E53935" });
    const moved = live(READING);

    expect(store.editCollection(opened, { ...opened, name: "Books" })).toBe(true);
    expect(live(READING)).toMatchObject({ name: "Books", color: "#E53935", position: moved.position });
    expect(store.workspaceById(WS)!.collections.map((c) => c.id)).toEqual([READING, GENERAL]);
    await settle();
    expect(api.workspaces.get(WS)!.collections.find((c) => c.id === READING)?.name).toBe("Books");
  });

  it("writes nothing for a collection deleted while it was being edited", async () => {
    const opened = live(READING);
    store.deleteCollection(READING);
    await settle();
    api.log.length = 0;
    expect(store.editCollection(opened, { ...opened, name: "Books" })).toBe(false);
    expect(store.workspaceById(WS)!.collections.some((c) => c.id === READING)).toBe(false);
    await settle();
    expect(api.log.filter((op) => op.startsWith("putCollection"))).toEqual([]);
  });
});

describe("files, audio and AI", () => {
  it("does not append an upload a refetch already brought in", async () => {
    api.seedNote({ id: "pic", title: "Picture", attachments: [{ id: "att-3", mime: "image/png", filename: "a.png", size: 3, url: null, ocrText: "" }] });
    await store.refresh();
    const attachment = await store.uploadFile("pic", new Uint8Array([1, 2, 3]), "image/png", "a.png");
    expect(attachment.id).toBe("att-3");
    expect(store.noteById("pic")?.attachments.map((a) => a.id)).toEqual(["att-3"]);
  });

  it("transcribing again shows the note as transcribing at once, then asks the server", async () => {
    api.seedNote({ id: "clip", kind: "audio", transcriptStatus: "failed" });
    await store.refresh();
    store.retranscribe("clip");
    expect(store.noteById("clip")?.transcriptStatus).toBe("pending");
    await settle();
    expect(api.log).toContain("transcribe:clip");
  });

  it("rewrites with a free-text instruction", async () => {
    await store.rewriteNote("todo", freeTextRewriteTask("Translate to French"));
    expect(api.lastRewriteTask).toEqual({ id: "", name: "Translate to French", prompt: "Translate to French" });
    expect(store.noteById("todo")?.content).toContain("Translate to French");
  });
});
