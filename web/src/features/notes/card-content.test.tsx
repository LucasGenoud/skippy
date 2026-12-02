import { act, cleanup, fireEvent, render, screen } from "@testing-library/react";
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import type { Attachment } from "@/lib/models/note";
import { MemoryKeyValueStore } from "@/lib/state/local-cache";
import { Tracker } from "@/lib/state/tracker";
import { SessionProvider } from "@/lib/store";
import { Session } from "@/lib/store/session";
import { FakeApi } from "@/tests/fake-api";

import { NoteCard } from "./note-card";
import { QuickAddBar } from "./quick-add-bar";

// What the newer card faces show and do: a tracker counts without opening, a
// card's pictures stop at four and count the rest, a lone link reads as a
// bookmark; and which kinds the collapsed quick-add bar offers.

const navigate = vi.hoisted(() => vi.fn());
vi.mock("@/lib/router", async (importOriginal) => ({ ...(await importOriginal<typeof import("@/lib/router")>()), navigate }));

const image = (i: number): Attachment => ({ id: `a${i}`, mime: "image/png", filename: `p${i}.png`, size: 10, url: `/files/a${i}`, ocrText: "" });

let api: FakeApi;
let session: Session;

beforeEach(async () => {
  navigate.mockReset();
  api = new FakeApi();
  api.seedNote({ id: "count", title: "Glasses of water", kind: "tracker", content: new Tracker("count").encode() });
  api.seedNote({ id: "pics", title: "Holiday", attachments: [1, 2, 3, 4, 5, 6].map(image) });
  api.seedNote({ id: "link", title: "", content: "https://example.com/article" });
  api.seedNote({ id: "md", title: "Recipe", kind: "markdown", content: "Step one\n\n![the dough](attachment:a1)", attachments: [image(1), image(2)] });
  session = new Session({ api, userId: "u-me", cache: new MemoryKeyValueStore(), accountOrigin: "existing", restoredSession: false, offlineGraceMs: 20 });
  await session.notes.load();
});

afterEach(() => {
  cleanup();
  session.dispose();
});

const inSession = (children: React.ReactNode) => <SessionProvider session={session}>{children}</SessionProvider>;

it("counts one on a tracker card without opening the note", () => {
  render(inSession(<NoteCard noteId="count" variant="grid" />));
  fireEvent.click(screen.getByRole("button", { name: "Add one" }));
  expect(Tracker.parse(session.notes.noteById("count")!.content).total).toBe(1);
  expect(navigate).not.toHaveBeenCalled();
});

it("shows four of six pictures, the last counting the other two", () => {
  render(inSession(<NoteCard noteId="pics" variant="grid" />));
  expect(screen.getAllByRole("img", { hidden: true }).filter((el) => el.tagName === "IMG")).toHaveLength(4);
  expect(screen.getByText("+2")).toBeTruthy();
});

it("shows a note that is only a link as a bookmark", () => {
  render(inSession(<NoteCard noteId="link" variant="grid" />));
  const open = screen.getByRole("link", { name: "Open link" });
  expect(open.getAttribute("href")).toBe("https://example.com/article");
});

it("offers in the bar only the kinds left shown, and opens on the default kind", async () => {
  session.settings.setDefaultNoteKind("checklist");
  session.settings.setKindOffered("markdown", false);
  render(inSession(<QuickAddBar labelIds={[]} />));
  expect(screen.queryByRole("button", { name: "New checklist" })).toBeNull();
  expect(screen.queryByRole("button", { name: "New markdown note" })).toBeNull();
  expect(screen.getByRole("button", { name: "New note" })).toBeTruthy();

  await act(async () => {
    fireEvent.click(screen.getByText("Take a note…"));
  });
  expect(screen.getByRole("textbox", { name: "New list item" })).toBeTruthy();
});

it("draws a markdown card's placed picture in its text, and only the rest in the grid", async () => {
  render(inSession(<NoteCard noteId="md" variant="grid" />));
  // The markdown renderer loads lazily.
  await screen.findByAltText("the dough");
  const pictures = screen.getAllByRole("img", { hidden: true }).filter((el) => el.tagName === "IMG");
  expect(pictures).toHaveLength(2);
  expect(screen.getByAltText("the dough").getAttribute("src")).toBe(session.notes.fileUrl(image(1)));
});
