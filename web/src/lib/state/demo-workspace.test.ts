import { afterEach, describe, expect, it, vi } from "vitest";
import { NOTE_KINDS } from "@/lib/models";
import { FakeApi } from "@/tests/fake-api";
import { testStore } from "@/tests/helpers";
import { DEMO_PHOTOS, DEMO_WORKSPACE_NAME, demoWorkspace, loadDemoPhotos } from "./demo-workspace";
import { findNoteLinks } from "./note-links";

// Ported from `app/test/demo_workspace_test.dart`. The store tests run on
// real timers: the demo's bulk write awaits several requests in a row.

const now = new Date(2026, 10, 29, 12);
const jpeg = (): Response => new Response(new Uint8Array([0xff, 0xd8, 0xff]), { status: 200 });

/** Polls until the store has nothing left to write. */
async function quiet(isBusy: () => boolean): Promise<void> {
  for (let calm = 0, i = 0; calm < 10 && i < 400; i++) {
    await new Promise((resolve) => setTimeout(resolve, 5));
    calm = isBusy() ? 0 : calm + 1;
  }
}

afterEach(() => {
  vi.unstubAllGlobals();
});

describe("demo workspace", () => {
  it("shows every note kind but audio, every layout, and nesting", () => {
    const demo = demoWorkspace(now);
    expect(new Set(demo.notes.map((n) => n.kind))).toEqual(new Set(NOTE_KINDS.filter((k) => k !== "audio")));
    expect(new Set(demo.collections.map((c) => c.layout))).toEqual(new Set(["masonry", "board", "calendar", "list"]));
    expect(demo.notes.flatMap((n) => n.items).map((i) => i.depth ?? 0)).toContain(1);
  });

  it("links only to demo notes, and sets reminders ahead", () => {
    const demo = demoWorkspace(now);
    const ids = new Set(demo.notes.map((n) => n.id));
    const links = demo.notes.flatMap((n) => findNoteLinks(n.content));
    expect(links.length).toBeGreaterThan(0);
    for (const link of links) {
      expect(ids.has(link.noteId)).toBe(true);
    }
    for (const n of demo.notes) {
      for (const at of [n.reminderAt, ...n.itemReminders.map((r) => r.at)]) {
        if (at !== null) {
          expect(at.getTime()).toBeGreaterThan(now.getTime());
        }
      }
    }
  });

  it("fetches its photos from public/demo, leaving out one that fails", async () => {
    const fetcher = vi.fn(async (url: string) => (url.endsWith("tram.jpg") ? new Response(null, { status: 404 }) : jpeg()));
    const photos = await loadDemoPhotos(fetcher as unknown as typeof fetch);
    expect(fetcher).toHaveBeenCalledWith("/demo/sunset.jpg");
    expect(photos.map((p) => p.filename)).toEqual(["sunset.jpg", "tiles.jpg", "nata.jpg"]);
  });

  it("is added to a new account that asked for it, and opened", async () => {
    vi.stubGlobal(
      "fetch",
      vi.fn(async () => jpeg()),
    );
    const api = new FakeApi();
    const { store, ui } = testStore(api, { accountOrigin: "justCreated", starterContent: "demo" });
    await store.load();
    await quiet(() => store.hasPendingWork || ui.state.activeWorkspaceId === "w-default");
    const demo = [...api.workspaces.values()].find((w) => w.name === DEMO_WORKSPACE_NAME);
    expect(demo).toBeDefined();
    const notes = [...api.notes.values()].filter((n) => n.workspaceId === demo?.id);
    expect(notes).toHaveLength(demoWorkspace(now).notes.length);
    expect(notes.flatMap((n) => n.attachments)).toHaveLength(DEMO_PHOTOS.length);
    expect(ui.state.activeWorkspaceId).toBe(demo?.id);
    // The starter notes still welcome the account in its own workspace.
    expect([...api.notes.values()].filter((n) => n.workspaceId === "w-default")).toHaveLength(3);
    store.dispose();
  });

  it("is left out for a new account that did not ask", async () => {
    const api = new FakeApi();
    const { store } = testStore(api, { accountOrigin: "justCreated" });
    await store.load();
    await quiet(() => store.hasPendingWork);
    expect([...api.workspaces.values()].map((w) => w.name)).not.toContain(DEMO_WORKSPACE_NAME);
    expect(api.notes.size).toBe(3);
    store.dispose();
  });
});
