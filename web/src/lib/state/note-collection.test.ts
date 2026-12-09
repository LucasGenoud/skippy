import { describe, expect, it } from "vitest";
import { makeNote, type Note } from "@/lib/models/note";
import { selectNotes } from "./note-collection";

const note = (id: string, position: number, reminderAt: Date | null = null): Note => makeNote({ id, workspaceId: "w", position, reminderAt });

describe("selectNotes", () => {
  it("reminder sort puts the soonest first, the rest in custom order", () => {
    const notes = [note("none-a", 1), note("later", 2, new Date(2026, 0, 3)), note("none-b", 3), note("sooner", 4, new Date(2026, 0, 2))];
    const { others } = selectNotes({ notes, labels: [], selection: { view: "notes" }, query: "", sortMode: "reminder", currentUserId: "me" });
    expect(others.map((n) => n.id)).toEqual(["sooner", "later", "none-a", "none-b"]);
  });
});
