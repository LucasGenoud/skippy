import { act, cleanup, render } from "@testing-library/react";
import { useLayoutEffect } from "react";
import { afterEach, beforeEach, expect, it } from "vitest";

import { Masonry } from "./masonry";
import { MARGIN_BATCH } from "./masonry-layout";

// Scrolling down a long grid: how many cards does each frame build? Cards
// near the screen are built ahead, a few a frame, so no single frame of a
// scroll pays for a whole row of cards (`_cardsToBuild` in masonry.dart).

type Callback = (entries: ResizeObserverEntry[]) => void;

const CARDS = 200;
const VIEWPORT = 800;
const STEP = Number(process.env.STEP ?? 120);
const FRAMES = 80;

let frames: FrameRequestCallback[] = [];
let scrollTop = 0;
let mounts = 0;

beforeEach(() => {
  frames = [];
  scrollTop = 0;
  mounts = 0;
  class Observer {
    private readonly record: { callback: Callback; elements: Element[]; reported: Set<Element> };
    constructor(callback: Callback) {
      this.record = { callback, elements: [], reported: new Set() };
      observers.push(this.record);
    }
    observe(element: Element): void {
      this.record.elements.push(element);
    }
    unobserve(element: Element): void {
      this.record.elements = this.record.elements.filter((e) => e !== element);
    }
    disconnect(): void {
      this.record.elements = [];
    }
  }
  observers = [];
  // Only the grid asks where it is: scrolled up by [scrollTop].
  HTMLElement.prototype.getBoundingClientRect = () =>
    ({ top: -scrollTop, bottom: 10000 - scrollTop, left: 0, right: 1000, width: 1000, height: 10000, x: 0, y: -scrollTop, toJSON: () => null }) as DOMRect;
  Object.assign(globalThis, { ResizeObserver: Observer });
  Object.assign(window, {
    innerHeight: VIEWPORT,
    requestAnimationFrame: (callback: FrameRequestCallback) => frames.push(callback),
    cancelAnimationFrame: () => undefined,
  });
});

let observers: { callback: Callback; elements: Element[]; reported: Set<Element> }[] = [];

const original = HTMLElement.prototype.getBoundingClientRect;
afterEach(() => {
  cleanup();
  HTMLElement.prototype.getBoundingClientRect = original;
});

function heightOf(id: string): number {
  const n = Number(id.slice(1));
  return 80 + ((n * 37) % 220);
}

function Probe({ id }: { id: string }) {
  useLayoutEffect(() => {
    mounts++;
  }, []);
  return <div data-probe={id}>{id}</div>;
}

/** Runs one frame: the queued callbacks, then the size reports of new cards. */
function runFrame(): void {
  const queued = frames;
  frames = [];
  act(() => {
    for (const callback of queued) {
      callback(performance.now());
    }
  });
  for (const record of observers) {
    const fresh = record.elements.filter((e) => !record.reported.has(e) && e.querySelectorAll("[data-probe]").length === 1);
    if (fresh.length === 0) {
      continue;
    }
    act(() => {
      record.callback(
        fresh.map((element) => {
          record.reported.add(element);
          const height = heightOf(element.querySelector("[data-probe]")!.getAttribute("data-probe")!);
          return {
            target: element,
            borderBoxSize: [{ inlineSize: 240, blockSize: height }],
            contentRect: { width: 240, height },
          } as unknown as ResizeObserverEntry;
        }),
      );
    });
  }
}

it("builds at most a few cards a frame while scrolling down", () => {
  const ids = Array.from({ length: CARDS }, (_, i) => `n${i}`);
  render(
    <Masonry
      ids={ids}
      spans={new Map()}
      columns={4}
      spacing={8}
      renderCard={(id) => <Probe id={id} />}
      dragEnabled={false}
      draggableIds={null}
      groupIds={new Set()}
      canReorder={false}
      onReorder={() => undefined}
      onLongPress={() => undefined}
      raisedId={null}
    />,
  );

  // Let the opening grid settle: its first screen and margin.
  for (let i = 0; i < 40; i++) {
    runFrame();
  }

  const perFrame: number[] = [];
  for (let i = 0; i < FRAMES; i++) {
    const before = mounts;
    scrollTop += STEP;
    act(() => {
      document.dispatchEvent(new Event("scroll"));
    });
    runFrame();
    perFrame.push(mounts - before);
  }
  const worst = Math.max(...perFrame);
  const total = perFrame.reduce((a, b) => a + b, 0);
  process.stdout.write(
    `[grid-perf] scroll ${FRAMES}x${STEP}px: ${total} cards built, at most ${worst} in one frame, ${perFrame.filter((n) => n > MARGIN_BATCH).length} frames over ${MARGIN_BATCH}\n`,
  );
  expect(worst).toBeLessThanOrEqual(MARGIN_BATCH);
});
