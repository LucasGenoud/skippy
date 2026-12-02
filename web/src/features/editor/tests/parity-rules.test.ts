import { describe, expect, it } from "vitest";
import { strokePath } from "../drawing/drawing-path";
import { markdownHead } from "../lib/markdown-head";
import { applyMarkdownAction, toggleTaskLine } from "../lib/markdown-format";

describe("toggleTaskLine", () => {
  it("turns a line or a bullet into a task and a task back into text", () => {
    expect(toggleTaskLine("milk")).toBe("- [ ] milk");
    expect(toggleTaskLine("- milk")).toBe("- [ ] milk");
    expect(toggleTaskLine("- [x] milk")).toBe("milk");
  });

  it("is the toolbar's task action, applied to every selected line", () => {
    const edit = applyMarkdownAction({ text: "a\nb", start: 0, end: 3 }, "task");
    expect(edit.text).toBe("- [ ] a\n- [ ] b");
  });
});

describe("markdownHead", () => {
  const paragraphs = Array.from({ length: 30 }, (_, i) => `Para ${i}`).join("\n\n");

  it("keeps a short note whole", () => {
    expect(markdownHead("# a\n\nb", 10)).toBe("# a\n\nb");
  });

  it("cuts a long note at a blank line past the budget", () => {
    const head = markdownHead(paragraphs, 10);
    expect(head.startsWith("Para 0")).toBe(true);
    expect(head).toContain("Para 5");
    expect(head).not.toContain("Para 29");
    expect(head.endsWith("\n")).toBe(false);
  });

  it("never cuts inside a code fence or a list", () => {
    const fenced = ["intro", "", "```", "a", "", "b", "```", "", "after", "", "tail"].join("\n");
    const head = markdownHead(fenced, 2);
    expect(head).toBe(["intro", "", "```", "a", "", "b", "```"].join("\n"));
    const list = ["- a", "", "- b", "", "end", "", "more"].join("\n");
    expect(markdownHead(list, 1)).toBe(["- a", "", "- b"].join("\n"));
  });
});

describe("strokePath", () => {
  it("draws a single sample as a dot and a stroke through its midpoints", () => {
    expect(strokePath([])).toBe("");
    expect(strokePath([{ x: 1, y: 2 }])).toBe("M1 2h0.01");
    expect(
      strokePath([
        { x: 0, y: 0 },
        { x: 10, y: 0 },
        { x: 10, y: 10 },
      ]),
    ).toBe("M0 0Q10 0 10 5L10 10");
  });
});
