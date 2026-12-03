import { describe, expect, it } from "vitest";

import { findUrls } from "./linkify";

describe("findUrls", () => {
  it("splits a markdown link whose label is its own URL", () => {
    const text = "[https://github.com/a/b](https://github.com/a/b)";
    const urls = findUrls(text);
    expect(urls.map((u) => u.url)).toEqual(["https://github.com/a/b", "https://github.com/a/b"]);
    expect(urls.map((u) => text.slice(u.start, u.end))).toEqual(["https://github.com/a/b", "https://github.com/a/b"]);
  });

  it("stops at the end of a markdown link target", () => {
    expect(findUrls("Kept : [site](https://github.com/x/kept) and more").map((u) => u.url)).toEqual([
      "https://github.com/x/kept",
    ]);
  });

  it("keeps balanced brackets inside the URL", () => {
    expect(findUrls("https://en.wikipedia.org/wiki/Dart_(language)").map((u) => u.url)).toEqual([
      "https://en.wikipedia.org/wiki/Dart_(language)",
    ]);
  });
});
