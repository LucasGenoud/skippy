import { describe, expect, it } from "vitest";
import type { ChecklistItem } from "@/lib/models/note";
import { canDiff, diffVersions, type DiffEntry, type VersionContent } from "./version-diff";

const text = (content: string, title = ""): VersionContent => ({ kind: "text", title, content, items: [] });
const list = (...items: [string, boolean?][]): VersionContent => ({
  kind: "checklist",
  title: "",
  content: "",
  items: items.map(([t, done], i) => ({ id: `${i}`, text: t, done: done ?? false, depth: 0 }) as ChecklistItem),
});

const MARKS = { same: " ", added: "+", removed: "-" } as const;

/** "+ eggs, [12]": the tone, then the line with its reworded words bracketed. */
const show = (entries: DiffEntry[]): string[] =>
  entries.map((e) => (e.type === "gap" ? `@${e.count}` : `${MARKS[e.tone]} ${e.spans.map((s) => (s.changed ? `[${s.text}]` : s.text)).join("")}`));

describe("diffVersions", () => {
  it("marks added and removed lines, and the words that changed in one", () => {
    expect(show(diffVersions(text("milk\neggs, 6\nsalt"), text("milk\neggs, 12\nsalt\nbread")))).toEqual([
      "  milk",
      "- eggs, [6]",
      "+ eggs, [12]",
      "  salt",
      "+ bread",
    ]);
  });

  it("treats lines with little in common as two lines", () => {
    expect(show(diffVersions(text("call the bank"), text("water plants")))).toEqual(["- call the bank", "+ water plants"]);
  });

  it("folds long unchanged stretches down to a line of context", () => {
    expect(show(diffVersions(text("a\nb\nc\nd\ne"), text("a\nb\nc\nd\ne\nf")))).toEqual(["@4", "  e", "+ f"]);
    expect(show(diffVersions(text("one\nb\nc\nd\ntwo"), text("b\nc\nd")))).toEqual(["- one", "  b", "  c", "  d", "- two"]);
  });

  it("shows a ticked item as its old and new state", () => {
    const entries = diffVersions(list(["milk"], ["eggs"]), list(["milk", true], ["eggs"]));
    expect(show(entries)).toEqual(["- milk", "+ milk", "  eggs"]);
    expect(entries[1]).toMatchObject({ line: { done: true } });
  });

  it("covers the title and a note that was emptied", () => {
    expect(show(diffVersions(text("x", "Trip"), text("x", "Trip plan")))).toEqual(["- Trip", "+ Trip[ plan]", "  x"]);
    expect(show(diffVersions(text("gone"), text("")))).toEqual(["- gone"]);
  });

  it("is empty when nothing in the text changed", () => {
    expect(diffVersions(text("a", "t"), text("a", "t"))).toEqual([]);
  });

  it("gives up on matching a huge rewrite rather than stalling", () => {
    const many = (prefix: string) => text(Array.from({ length: 2000 }, (_, i) => `${prefix}${i}`).join("\n"));
    expect(diffVersions(many("a"), many("b"))).toHaveLength(4000);
  });

  it("never reads a drawing's data as text", () => {
    expect(canDiff(text("a"), { ...text("{}"), kind: "drawing" })).toBe(false);
    expect(canDiff(text("a"), list())).toBe(true);
  });
});
