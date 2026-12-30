import { describe, expect, it } from "vitest";
import { makeNote, type Label, type Note } from "@/lib/models/note";
import { filedCollectionId, generalCollectionId } from "@/lib/models/workspace";
import { positionAfterAll, positionBeforeAll } from "./sparse-position";
import { reconcileList, reconcileNotes } from "./snapshot-reuse";
import { notesFittingLabel, notesOfDeletedCollection, notesWithoutLabel, notesWithoutStage } from "./taxonomy-edits";

const note = (id: string, fields: Partial<Note> = {}): Note => makeNote({ id, workspaceId: "w", ...fields });
const record = (...notes: Note[]): Record<string, Note> => Object.fromEntries(notes.map((n) => [n.id, n]));

describe("taxonomy edits", () => {
  it("takes a deleted label off the notes carrying it and leaves the rest alone", () => {
    const tagged = note("a", { labelIds: ["l1", "l2"] });
    const other = note("b", { labelIds: ["l2"] });
    const out = notesWithoutLabel(record(tagged, other), "l1");
    expect(out.a?.labelIds).toEqual(["l2"]);
    expect(out.b).toBe(other);
  });

  it("returns the same record when nothing changed", () => {
    const notes = record(note("a"));
    expect(notesWithoutLabel(notes, "missing")).toBe(notes);
    expect(notesWithoutStage(notes, "missing")).toBe(notes);
  });

  it("drops a narrowed label from notes filed in other collections", () => {
    const label: Label = { id: "l", workspaceId: "w", name: "L", color: null, icon: null, position: 1, collectionId: "c1" };
    const inside = note("a", { collectionId: "c1", labelIds: ["l"] });
    const outside = note("b", { collectionId: "c2", labelIds: ["l"] });
    const out = notesFittingLabel(record(inside, outside), label);
    expect(out.a).toBe(inside);
    expect(out.b?.labelIds).toEqual([]);
  });

  it("unassigns a deleted column's cards", () => {
    expect(notesWithoutStage(record(note("a", { stageId: "s" })), "s").a?.stageId).toBeNull();
  });

  it("trashes a deleted collection's notes, off their column and its labels", () => {
    const out = notesOfDeletedCollection(record(note("a", { collectionId: "c", stageId: "s", labelIds: ["gone", "kept"] })), "c", new Set(["gone"]), null);
    expect(out.a).toMatchObject({ trashed: true, stageId: null, labelIds: ["kept"] });
  });
});

describe("snapshot reuse", () => {
  it("keeps unchanged notes and order by identity", () => {
    const a = note("a", { position: 1 });
    const b = note("b", { position: 2 });
    const previous = { notes: record(a, b), order: ["a", "b"] };
    const same = reconcileNotes(previous, [{ ...b }, { ...a }]);
    expect(same.notes).toBe(previous.notes);
    expect(same.order).toBe(previous.order);

    const changed = reconcileNotes(previous, [a, { ...b, title: "new" }]);
    expect(changed.notes.a).toBe(a);
    expect(changed.notes.b?.title).toBe("new");
  });

  it("keeps an unchanged list's instance", () => {
    const list = [{ id: "x", v: 1 }];
    expect(reconcileList(list, [{ id: "x", v: 1 }])).toBe(list);
    expect(reconcileList(list, [{ id: "x", v: 2 }])).not.toBe(list);
  });
});

describe("sparse positions", () => {
  it("places past either end, from zero when empty", () => {
    expect(positionAfterAll([])).toBe(1024);
    expect(positionAfterAll([1024, 4096])).toBe(5120);
    expect(positionBeforeAll([])).toBe(-1024);
    expect(positionBeforeAll([-2048, 1024])).toBe(-3072);
  });
});

describe("filedCollectionId", () => {
  it("files a note from before collections in General", () => {
    expect(filedCollectionId({ collectionId: null, workspaceId: "w" })).toBe(generalCollectionId("w"));
    expect(filedCollectionId({ collectionId: "c", workspaceId: "w" })).toBe("c");
  });
});
