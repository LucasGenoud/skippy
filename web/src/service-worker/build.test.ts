import { describe, expect, it } from "vitest";
// @ts-expect-error a plain build script, without types
import { isShellFile } from "../../scripts/build-service-worker.mjs";

describe("isShellFile", () => {
  it("saves what the app needs to open and change screens", () => {
    for (const file of [
      "_next/static/chunks/app/page-1.js",
      "_next/static/css/a.css",
      "fonts/Inter/Inter-Regular.ttf",
      "fonts/MaterialIcons/MaterialIcons.woff",
      "logo.svg",
      "manifest.webmanifest",
    ]) {
      expect(isShellFile(file), file).toBe(true);
    }
  });

  it("leaves out pages, optional fonts and demo pictures", () => {
    for (const file of [
      "index.html",
      "404.html",
      "index.txt",
      "fonts/Inter/OFL.txt",
      "fonts/Lora/Lora-Regular.ttf",
      "demo/photo.webp",
      "sw.js",
      "_next/static/chunks/polyfills-1.js",
    ]) {
      expect(isShellFile(file), file).toBe(false);
    }
  });
});
