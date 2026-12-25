import { describe, expect, it } from "vitest";
import { parseTints, plainTints, tintSelection } from "./text-color";

// Mirrors app/test/text_color_test.dart.
describe("tintSelection", () => {
  const paint = (text: string, start: number, end: number) => tintSelection({ text, start, end }, "text", "red");

  it("wraps the selected words and keeps them selected", () => {
    expect(paint("make red here", 5, 8)).toEqual({ text: "make [red](color:red) here", start: 6, end: 9 });
  });

  it("puts a placeholder in when nothing is selected", () => {
    expect(paint("", 0, 0)).toEqual({ text: "[text](color:red)", start: 1, end: 5 });
  });

  it("changes, combines and removes the colours of a stretch", () => {
    const red = "[hi](color:red)";
    expect(tintSelection({ text: red, start: 1, end: 3 }, "text", "blue").text).toBe("[hi](color:blue)");
    const both = tintSelection({ text: red, start: 1, end: 3 }, "background", "yellow");
    expect(both.text).toBe("[hi](color:red,highlight:yellow)");
    expect(tintSelection(both, "text", null).text).toBe("[hi](highlight:yellow)");
    expect(tintSelection({ text: red, start: 2, end: 2 }, "text", null)).toEqual({ text: "hi", start: 0, end: 2 });
  });

  it("colours each line behind its markers", () => {
    const text = "# Plan\n\n- [ ] milk\n1. eggs";
    expect(paint(text, 0, text.length).text).toBe("# [Plan](color:red)\n\n- [ ] [milk](color:red)\n1. [eggs](color:red)");
  });

  it("goes around links, pictures and table cells", () => {
    const text = "see [docs](https://x.test) and [[id|Note]] | end";
    expect(paint(text, 0, text.length).text).toBe("[see](color:red) [docs](https://x.test) [and](color:red) [[id|Note]] | [end](color:red)");
  });

  it("leaves text alone when there is no colour to remove", () => {
    expect(tintSelection({ text: "plain", start: 0, end: 5 }, "text", null).text).toBe("plain");
  });
});

it("reads only its own targets", () => {
  expect(parseTints("color:red,highlight:yellow")).toEqual({ text: "red", background: "yellow" });
  expect(parseTints("https://x.test")).toBeNull();
  expect(parseTints("color:mauve")).toBeNull();
});

it("reduces a coloured stretch to its words", () => {
  expect(plainTints("a [**b**](color:red) [c](https://x.test)")).toBe("a **b** [c](https://x.test)");
});
