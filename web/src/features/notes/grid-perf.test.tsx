import { act, cleanup, render } from "@testing-library/react";
import { afterEach, beforeEach, expect, it } from "vitest";
import { MemoryKeyValueStore } from "@/lib/state/local-cache";
import { SessionProvider } from "@/lib/store";
import { Session } from "@/lib/store/session";
import { FakeApi } from "@/tests/fake-api";

import { NoteCard } from "./card/note-card";

// What mounting a card costs the browser. A card that reads layout while it
// mounts (offsetHeight, getBoundingClientRect, getComputedStyle) forces a
// synchronous style and layout pass in the middle of a scroll frame; the
// grid mounts cards as they near the viewport, so every such read is a
// dropped frame waiting to happen on a slow machine.

let api: FakeApi;
let session: Session;

const CARDS = 60;

function seed(): void {
  for (let i = 0; i < CARDS; i++) {
    const id = `n${i}`;
    switch (i % 5) {
      case 0:
        api.seedNote({ id, title: `Text ${i}`, content: "A line of text\nwith https://example.com/a link", labelIds: ["l1"] });
        break;
      case 1:
        api.seedNote({
          id,
          title: `List ${i}`,
          kind: "checklist",
          items: [
            { id: `${id}a`, text: "milk", done: false, depth: 0 },
            { id: `${id}b`, text: "eggs", done: false, depth: 1 },
            { id: `${id}c`, text: "bread", done: true, depth: 0 },
          ],
        });
        break;
      case 2:
        api.seedNote({ id, title: `Markdown ${i}`, kind: "markdown", content: "# Heading\n\n- one\n- two\n\n```js\nconst a = 1;\n```" });
        break;
      case 3:
        api.seedNote({ id, kind: "tracker", title: `Tracker ${i}`, content: "" });
        break;
      default:
        api.seedNote({ id, title: `Plain ${i}`, content: "Some words to read." });
    }
  }
}

beforeEach(async () => {
  // Cards observe their size; jsdom has no observer of its own.
  Object.assign(globalThis, {
    ResizeObserver: class {
      observe(): void {}
      unobserve(): void {}
      disconnect(): void {}
    },
  });
  api = new FakeApi();
  api.labels.set("l1", { id: "l1", name: "Errands", color: null, icon: null, workspaceId: "w-default", collectionId: null, position: 0 });
  seed();
  session = new Session({ api, userId: "u-me", cache: new MemoryKeyValueStore(), accountOrigin: "existing", restoredSession: false, offlineGraceMs: 20 });
  await session.notes.load();
});

afterEach(() => {
  cleanup();
  session.dispose();
});

/** Counts the calls that make the browser lay out synchronously, while [run] runs. */
function countLayoutReads(run: () => void): number {
  let reads = 0;
  const restore: (() => void)[] = [];
  const wrapGetter = (proto: object, key: string): void => {
    const descriptor = Object.getOwnPropertyDescriptor(proto, key);
    if (!descriptor?.get) {
      return;
    }
    const get = descriptor.get;
    Object.defineProperty(proto, key, {
      ...descriptor,
      get(this: unknown) {
        reads++;
        return get.call(this);
      },
    });
    restore.push(() => Object.defineProperty(proto, key, descriptor));
  };
  const wrapMethod = <T extends object>(target: T, key: keyof T & string): void => {
    const original = target[key] as unknown as (...args: unknown[]) => unknown;
    (target as Record<string, unknown>)[key] = function (this: unknown, ...args: unknown[]) {
      reads++;
      return original.apply(this, args);
    };
    restore.push(() => {
      (target as Record<string, unknown>)[key] = original;
    });
  };
  for (const key of ["offsetHeight", "offsetWidth", "offsetTop", "offsetLeft", "clientHeight", "clientWidth", "scrollHeight"]) {
    wrapGetter(HTMLElement.prototype, key);
    wrapGetter(Element.prototype, key);
  }
  wrapMethod(Element.prototype, "getBoundingClientRect");
  wrapMethod(window, "getComputedStyle");
  try {
    run();
  } finally {
    restore.forEach((undo) => undo());
  }
  return reads;
}

function Cards() {
  return (
    <SessionProvider session={session}>
      {Array.from({ length: CARDS }, (_, i) => (
        <NoteCard key={i} noteId={`n${i}`} variant="grid" />
      ))}
    </SessionProvider>
  );
}

it("mounts cards without reading layout", () => {
  let reads = 0;
  const started = performance.now();
  reads = countLayoutReads(() => {
    act(() => {
      render(<Cards />);
    });
  });
  const elapsed = performance.now() - started;
  // Printed for the perf report; the assertion is the regression guard.
  process.stdout.write(`[grid-perf] ${CARDS} cards: ${reads} layout reads, ${elapsed.toFixed(1)} ms\n`);
  expect(reads).toBe(0);
});
