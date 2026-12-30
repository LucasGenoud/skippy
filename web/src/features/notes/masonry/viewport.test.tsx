import { act, cleanup, render, screen } from "@testing-library/react";
import { useRef } from "react";
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { useViewportBounds } from "./viewport";

const VIEWPORT = 800;
let gridTop = 3000;
let observed: { callback: () => void; elements: Element[] }[] = [];

beforeEach(() => {
  gridTop = 3000;
  observed = [];
  vi.stubGlobal(
    "ResizeObserver",
    class {
      private readonly record: { callback: () => void; elements: Element[] };
      constructor(callback: () => void) {
        this.record = { callback, elements: [] };
        observed.push(this.record);
      }
      observe(element: Element) {
        this.record.elements.push(element);
      }
      disconnect() {
        this.record.elements = [];
      }
    },
  );
  vi.stubGlobal("requestAnimationFrame", (callback: FrameRequestCallback) => {
    callback(0);
    return 1;
  });
  vi.stubGlobal("innerHeight", VIEWPORT);
  vi.spyOn(HTMLElement.prototype, "getBoundingClientRect").mockImplementation(() => ({ top: gridTop }) as DOMRect);
});

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

function Grid() {
  const ref = useRef<HTMLDivElement>(null);
  const bounds = useViewportBounds(ref, null, 500);
  return <div ref={ref}>{bounds ? `screen starts at ${bounds.viewport.top}` : "unmeasured"}</div>;
}

it("follows the screen when what is above the grid shrinks", () => {
  render(
    <main>
      <Grid />
    </main>,
  );
  expect(screen.getByText("screen starts at -3000")).toBeTruthy();

  // The pinned grid above folds: no scroll, and this grid keeps its height.
  gridTop = 100;
  const page = document.querySelector("main")!;
  act(() => observed.filter((o) => o.elements.includes(page)).forEach((o) => o.callback()));
  expect(screen.getByText("screen starts at -100")).toBeTruthy();
});
