import { act, cleanup, render } from "@testing-library/react";
import { afterEach, expect, it, vi } from "vitest";
import type { Attachment } from "@/lib/models/note";

import { CardMosaic } from "./card-mosaic";

// Firefox resolves a `cqw` height against the viewport until the mosaic's
// container is first laid out, then corrects it. A transition live at mount
// animates that correction: a wide picture opens 280px tall and shrinks.

const wide: Attachment = { id: "wide", mime: "image/png", filename: "wide.png", size: 10, url: "/files/wide", ocrText: "" };

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
});

const moving = (root: HTMLElement): Element[] => [...root.querySelectorAll("[class*='transition-[left,top,width,height,opacity]']")];

it("holds its motion until it has been laid out once", () => {
  const frames: FrameRequestCallback[] = [];
  vi.spyOn(window, "requestAnimationFrame").mockImplementation((callback) => frames.push(callback));
  const runFrame = (): void => {
    act(() => {
      for (const callback of frames.splice(0)) {
        callback(performance.now());
      }
    });
  };

  const { container } = render(<CardMosaic images={[wide]} urlFor={(image) => image.url ?? ""} />);
  expect(moving(container)).toHaveLength(0);

  // The first frame lays the container out; motion starts on the one after.
  runFrame();
  expect(moving(container)).toHaveLength(0);
  runFrame();
  expect(moving(container)).toHaveLength(2);
});
