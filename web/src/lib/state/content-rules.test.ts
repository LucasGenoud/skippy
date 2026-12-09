import { describe, expect, it } from "vitest";
import { makeNote, type Attachment, type NoteKind } from "@/lib/models";
import { bookmarkOf } from "./bookmark";
import { rankSuggestions } from "./checklist-suggestions";
import {
  attachmentIdFromSrc,
  inlineImageIds,
  inlineImageToken,
  looseAttachments,
  mosaicImages,
  placeAsParagraph,
  plainInlineImages,
  remapInlineImages,
} from "./inline-images";
import { continueMarkdownList, taskCount, toggleTask, wrapMarkdownSelection, type TextValue } from "./markdown-editing";

// Ported from `app/test/bookmark_test.dart`, `inline_images_test.dart`,
// `checklist_suggestions_test.dart` and `markdown_editing_test.dart`.

const image = (id: string, mime = "image/png"): Attachment => ({ id, mime, filename: id, size: 0, url: null, ocrText: "" });

describe("bookmarks", () => {
  const of = (content: string, title = "", kind: NoteKind = "text") => bookmarkOf(makeNote({ id: "n", title, content, kind }));

  it("reads a note that is only a link as a bookmark", () => {
    expect(of("https://example.com/a?b=1")).toEqual({ url: "https://example.com/a?b=1", title: "", body: "" });
    expect(of("  \nwww.example.com  \n")?.url).toBe("https://www.example.com");
    expect(of("https://example.com", "", "markdown")).not.toBeNull();
    expect(of("https://example.com", "Read later")).not.toBeNull();
  });

  it("reads a title that is only a link as a bookmark, the text under it as its body", () => {
    expect(of("", "https://example.com/a")).toEqual({ url: "https://example.com/a", title: "", body: "" });
    expect(of("A page about examples.", "  www.example.com/a ")).toEqual({ url: "https://www.example.com/a", title: "", body: "A page about examples." });
    expect(of("", "https://example.com", "markdown")).not.toBeNull();
  });

  it("leads with the note's own title over a link in its body", () => {
    expect(of("https://example.com", "Read later")?.title).toBe("Read later");
  });

  it("keeps text under the link as its body", () => {
    expect(of("https://example.com\n\nA page about examples.")).toEqual({ url: "https://example.com", title: "", body: "A page about examples." });
  });

  it("leaves anything else an ordinary note", () => {
    expect(of("see https://example.com")).toBeNull();
    expect(of("https://example.com and more")).toBeNull();
    expect(of("https://a.com\nhttps://b.com")).toBeNull();
    expect(of("https://a.com", "from https://b.com")).toBeNull();
    expect(of("", "read https://example.com")).toBeNull();
    expect(of("see https://b.com", "https://a.com")).toBeNull();
    expect(of("", "https://example.com", "checklist")).toBeNull();
    expect(of("just words")).toBeNull();
    expect(of("")).toBeNull();
    expect(of("https://example.com", "", "checklist")).toBeNull();
    expect(bookmarkOf(makeNote({ id: "n", content: "https://example.com", attachments: [image("a")] }))).toBeNull();
  });
});

describe("inline images", () => {
  const id = "11111111-1111-4111-8111-111111111111";

  it("tokens name their attachment and survive odd alt text", () => {
    const token = inlineImageToken(id, "a [b]\nc");
    expect(token).toBe(`![a  b  c](attachment:${id})`);
    expect(inlineImageIds(`x ${token} y`)).toEqual(new Set([id]));
  });

  it("resolves only attachment targets, reads as alt text, and remaps ids", () => {
    expect(attachmentIdFromSrc(`attachment:${id}`)).toBe(id);
    expect(attachmentIdFromSrc("https://x.test/a.png")).toBeNull();
    expect(plainInlineImages(`a ![cat](attachment:${id}) b`)).toBe("a cat b");
    expect(remapInlineImages("![a](attachment:old) ![b](attachment:other)", { old: "new" })).toBe("![a](attachment:new) ![b](attachment:other)");
  });

  it("leaves out of the mosaic what a markdown note places inline", () => {
    const placed = image(id);
    const loose = image("loose", "image/jpeg");
    const file = image("file", "application/pdf");
    const content = `${inlineImageToken(id)} ${inlineImageToken(file.id)}`;
    expect(looseAttachments("markdown", content, [placed, loose, file])).toEqual([loose, file]);
    expect(mosaicImages("markdown", content, [placed, loose, file])).toEqual([loose]);
    expect(mosaicImages("text", content, [placed, loose, file])).toEqual([placed, loose]);
  });

  it("places a picture as a paragraph of its own", () => {
    expect(placeAsParagraph("ab", 1, "T")).toEqual({ text: "a\n\nT\n\nb", caret: 6 });
    expect(placeAsParagraph("a\n\n\nb", 2, "T").text).toBe("a\n\nT\n\nb");
    expect(placeAsParagraph("", 0, "T").text).toBe("T\n\n");
    expect(placeAsParagraph("ab", -1, "T").text).toBe("ab\n\nT\n\n");
  });
});

describe("checklist suggestions", () => {
  const history = ["Milk", "Almond milk", "Eggs", "Bread", "Mint"];

  it("ranks prefix, then substring, then near matches", () => {
    expect(rankSuggestions(history, "mi")).toEqual(["Milk", "Mint", "Almond milk"]);
    expect(rankSuggestions(history, "mlik")).toContain("Milk");
    expect(rankSuggestions(history, "egs")).toEqual(["Eggs"]);
    expect(rankSuggestions(history, "breadd")).toEqual(["Bread"]);
    expect(rankSuggestions(history, "almnd")).toEqual(["Almond milk"]);
    expect(rankSuggestions(["Mint", "Mind map"], "mint")).toEqual(["Mint", "Mind map"]);
    expect(rankSuggestions(["Call the plumber about the sink"], "call the plubmer abuot")).toEqual(["Call the plumber about the sink"]);
  });

  it("does not guess at short or distant queries, and skips rows already listed", () => {
    expect(rankSuggestions(history, "ml")).toEqual([]);
    expect(rankSuggestions(history, "xyzw")).toEqual([]);
    expect(rankSuggestions(history, "mlik", ["milk"])).not.toContain("Milk");
  });
});

describe("markdown editing", () => {
  /** [text] with the caret where `|` is. */
  const at = (text: string): TextValue => {
    const caret = text.indexOf("|");
    return { text: text.replace("|", ""), selectionStart: caret, selectionEnd: caret };
  };
  const enter = (text: string): string => {
    const before = at(text);
    const offset = before.selectionStart;
    const typed = { text: `${before.text.slice(0, offset)}\n${before.text.slice(offset)}`, selectionStart: offset + 1, selectionEnd: offset + 1 };
    const after = continueMarkdownList(before, typed);
    return `${after.text.slice(0, after.selectionStart)}|${after.text.slice(after.selectionStart)}`;
  };

  it("continues lists, tasks and quotes on Enter, and ends them on an empty item", () => {
    expect(enter("- milk|")).toBe("- milk\n- |");
    expect(enter("  * eggs|")).toBe("  * eggs\n  * |");
    expect(enter("1. one|")).toBe("1. one\n2. |");
    expect(enter("9) nine|")).toBe("9) nine\n10) |");
    expect(enter("- [x] done|")).toBe("- [x] done\n- [ ] |");
    expect(enter("> said|")).toBe("> said\n> |");
    expect(enter("- milk\n- |")).toBe("- milk\n|");
    expect(enter("- [ ] |")).toBe("|");
    expect(enter("- milk| eggs")).toBe("- milk\n- | eggs");
    expect(enter("hello|")).toBe("hello\n|");
    expect(enter("```\n- not a list|")).toBe("```\n- not a list\n|");
  });

  it("wraps a selection in a typed marker and keeps it selected", () => {
    const before = { text: "very urgent", selectionStart: 5, selectionEnd: 11 };
    const once = wrapMarkdownSelection(before, { text: "very *", selectionStart: 6, selectionEnd: 6 });
    expect(once.text).toBe("very *urgent*");
    expect(once.text.slice(once.selectionStart, once.selectionEnd)).toBe("urgent");
    const twice = wrapMarkdownSelection(once, { text: "very ***", selectionStart: 7, selectionEnd: 7 });
    expect(twice.text).toBe("very **urgent**");
    expect(wrapMarkdownSelection(before, { text: "very x", selectionStart: 6, selectionEnd: 6 }).text).toBe("very x");
  });

  it("ticks tasks by their position in the preview, skipping code", () => {
    const source = "## Trip\n- [ ] flights\n```\n- [ ] code\n```\n* [x] hotel";
    expect(taskCount(source)).toBe(2);
    expect(toggleTask(source, 0)).toBe("## Trip\n- [x] flights\n```\n- [ ] code\n```\n* [x] hotel");
    expect(toggleTask(source, 1)).toBe("## Trip\n- [ ] flights\n```\n- [ ] code\n```\n* [ ] hotel");
    expect(toggleTask(source, 5)).toBe(source);
  });
});
