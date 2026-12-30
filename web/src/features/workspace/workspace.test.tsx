import { act, cleanup, fireEvent, render, screen, within } from "@testing-library/react";
import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from "vitest";
import { MemoryKeyValueStore } from "@/lib/state/local-cache";
import { SessionProvider } from "@/lib/store/hooks";
import { Session } from "@/lib/store/session";
import { FakeApi } from "@/tests/fake-api";
import { makeWorkspace } from "@/lib/models";
import { CollectionsDialog } from "@/features/shell/collections-dialog";
import { DEFAULT_AI_SWITCHES, NO_WORKSPACE_AI } from "@/lib/models/workspace";
import { CollectionPane } from "./collection-pane";
import { CollectionSettingsDialog, deleteCollectionMessage } from "./collection-settings-dialog";
import { deletionMessage } from "./danger-zone";
import { copyName } from "./duplicate-workspace-dialog";
import { monthBarFraction } from "./stats-charts";
import { aiFeatureCount, aiStatus, WorkspaceAiSection } from "./workspace-ai-section";
import { initialOf } from "./people-section";

let api: FakeApi;
let session: Session;

beforeAll(() => {
  Object.defineProperty(window, "matchMedia", {
    configurable: true,
    value: (query: string) => ({ matches: false, media: query, addEventListener() {}, removeEventListener() {} }),
  });
});

beforeEach(async () => {
  api = new FakeApi();
  session = new Session({ api, userId: "u-me", cache: new MemoryKeyValueStore(), accountOrigin: "existing", restoredSession: false, offlineGraceMs: 20 });
  await session.notes.load();
});

afterEach(() => {
  cleanup();
  session.dispose();
});

const withSession = (ui: React.ReactNode) => <SessionProvider session={session}>{ui}</SessionProvider>;

describe("wording", () => {
  it("says what a delete takes with it", () => {
    expect(deletionMessage(0)).toBe("Its labels and board columns are removed. This can't be undone.");
    expect(deletionMessage(1)).toMatch(/^1 note and all its attachments/);
    expect(deletionMessage(3)).toMatch(/^3 notes and all their attachments/);
    expect(deleteCollectionMessage(1)).toMatch(/^1 note will move/);
    expect(deleteCollectionMessage(2)).toMatch(/^2 notes will move/);
  });

  it("names a copy within the length limit", () => {
    expect(copyName("Groceries")).toBe("Groceries copy");
    expect(copyName("x".repeat(70))).toBe(`${"x".repeat(55)} copy`);
  });

  it("explains whose provider runs the AI", () => {
    expect(aiStatus(true, true, "Ada")).toBe("Uses your AI provider for all members");
    expect(aiStatus(true, false, "Ada")).toBe("Runs on Ada's AI provider");
    expect(aiStatus(false, true, "Ada")).toBe("No AI provider configured");
    expect(aiStatus(false, false, "Ada")).toBe("No AI provider configured by Ada");
  });

  it("draws quiet months empty and busy ones above the floor", () => {
    expect(monthBarFraction(0, 5)).toBe(0);
    expect(monthBarFraction(5, 5)).toBe(1);
    expect(monthBarFraction(1, 100)).toBeGreaterThan(0.06);
    expect(initialOf("  ada")).toBe("A");
    expect(initialOf("")).toBe("?");
  });
});

describe("WorkspaceAiSection", () => {
  it("counts a feature as off while AI is", () => {
    expect(aiFeatureCount(DEFAULT_AI_SWITCHES)).toEqual({ on: 7, total: 7 });
    expect(aiFeatureCount({ ...DEFAULT_AI_SWITCHES, enabled: false, imageText: false })).toEqual({ on: 3, total: 7 });
  });

  it("gives the owner switches, and turning AI off locks the features", () => {
    const workspace = session.notes.workspaceById("w-default");
    if (!workspace) {
      throw new Error("no workspace");
    }
    const view = render(withSession(<WorkspaceAiSection workspace={workspace} isOwner />));
    const master = screen.getByRole("switch", { name: /AI in this workspace/ });
    expect(master.getAttribute("aria-checked")).toBe("true");
    fireEvent.click(master);
    const updated = session.notes.workspaceById("w-default");
    expect(updated?.ai.switches.enabled).toBe(false);
    view.rerender(withSession(<WorkspaceAiSection workspace={updated ?? workspace} isOwner />));
    expect(screen.getByRole("switch", { name: /Automatic labeling/ }).hasAttribute("disabled")).toBe(true);
  });

  it("keeps the services live while AI is off", async () => {
    session.notes.updateWorkspaceAi("w-default", { ...DEFAULT_AI_SWITCHES, enabled: false });
    render(withSession(<WorkspaceAiSection workspace={session.notes.workspaceById("w-default")!} isOwner />));
    await act(async () => fireEvent.click(screen.getByRole("switch", { name: /Text recognition/ })));
    expect(session.notes.workspaceById("w-default")?.ai.switches).toMatchObject({ enabled: false, imageText: false, search: true });
  });

  it("shows a member what is in effect, read-only", () => {
    const shared = makeWorkspace({
      id: "w-other",
      name: "Shared",
      owner: { id: "u-ada", name: "Ada" },
      ai: { ...NO_WORKSPACE_AI, switches: { ...DEFAULT_AI_SWITCHES, enabled: false }, providerReady: true },
    });
    render(withSession(<WorkspaceAiSection workspace={shared} isOwner={false} />));
    expect(screen.queryByRole("switch")).toBeNull();
    expect(screen.getByText("Only Ada can change these settings.")).toBeTruthy();
    expect(screen.getByText("Runs on Ada's AI provider")).toBeTruthy();
    // Labeling is on, but AI is off here, so it reads Off.
    expect(screen.getAllByText("Off").length).toBe(4);
  });
});

describe("CollectionSettingsDialog", () => {
  it("refuses a blank name and saves a new collection", async () => {
    const onOpenChange = vi.fn();
    render(withSession(<CollectionSettingsDialog workspaceId="w-default" open onOpenChange={onOpenChange} />));
    fireEvent.click(screen.getByText("Save"));
    expect(screen.getByText("Enter a collection name")).toBeTruthy();
    fireEvent.change(screen.getByLabelText("Name"), { target: { value: "Recipes" } });
    fireEvent.click(screen.getByRole("radio", { name: /Board/ }));
    await act(async () => fireEvent.click(screen.getByText("Save")));
    const created = session.notes.workspaceById("w-default")?.collections.find((c) => c.name === "Recipes");
    expect(created?.layout).toBe("board");
    expect(onOpenChange).toHaveBeenCalledWith(false);
  });

  it("saves an edit without opening the collection it edited", async () => {
    const notes = session.notes;
    const general = notes.workspaceById("w-default")!.collections[0]!;
    notes.saveCollection({ ...general, id: "reading", name: "Reading", position: general.position + 1024 });
    const onOpenChange = vi.fn();
    render(withSession(<CollectionSettingsDialog workspaceId="w-default" collectionId="reading" open onOpenChange={onOpenChange} />));
    const save = screen.getByRole("button", { name: "Save" });
    expect(save.hasAttribute("disabled")).toBe(true);
    fireEvent.change(screen.getByLabelText("Name"), { target: { value: "Books" } });
    await act(async () => fireEvent.click(save));
    expect(notes.workspaceById("w-default")!.collections.find((c) => c.id === "reading")?.name).toBe("Books");
    expect(notes.activeCollection?.id).toBe(general.id);
    expect(onOpenChange).toHaveBeenCalledWith(false);
  });

  it("offers the calendar layout and marks the one picked", async () => {
    render(withSession(<CollectionSettingsDialog workspaceId="w-default" open onOpenChange={() => undefined} />));
    const layouts = within(screen.getByRole("radiogroup", { name: "Layout" }));
    expect(layouts.getAllByRole("radio")).toEqual(["Masonry", "List", "Board", "Calendar"].map((name) => layouts.getByRole("radio", { name })));
    fireEvent.change(screen.getByLabelText("Name"), { target: { value: "Diary" } });
    fireEvent.click(screen.getByRole("radio", { name: /Calendar/ }));
    expect(screen.getByRole("radio", { name: /Calendar/ }).getAttribute("aria-checked")).toBe("true");
    await act(async () => fireEvent.click(screen.getByText("Save")));
    expect(session.notes.workspaceById("w-default")?.collections.find((c) => c.name === "Diary")?.layout).toBe("calendar");
  });
});

describe("CollectionPane", () => {
  it("creates a drafted collection and hands its id back", () => {
    const onCreated = vi.fn();
    render(
      withSession(<CollectionPane workspaceId="w-default" collection={null} onCreated={onCreated} onDeleted={() => undefined} onDone={() => undefined} />),
    );
    fireEvent.click(screen.getByRole("button", { name: "Create" }));
    expect(screen.getByText("Enter a collection name")).toBeTruthy();
    fireEvent.change(screen.getByLabelText("Name"), { target: { value: "Ideas" } });
    fireEvent.click(screen.getByRole("button", { name: "Create" }));
    const created = session.notes.workspaceById("w-default")?.collections.find((c) => c.name === "Ideas");
    expect(onCreated).toHaveBeenCalledWith(created?.id);
  });

  it("saves an existing collection only on Save changes", () => {
    const general = session.notes.workspaceById("w-default")!.collections[0]!;
    const onDirtyChange = vi.fn();
    render(
      withSession(
        <CollectionPane
          workspaceId="w-default"
          collection={general}
          onCreated={() => undefined}
          onDeleted={() => undefined}
          onDone={() => undefined}
          onDirtyChange={onDirtyChange}
        />,
      ),
    );
    const save = screen.getByRole("button", { name: "Save changes" });
    expect(save.hasAttribute("disabled")).toBe(true);
    fireEvent.change(screen.getByLabelText("Name"), { target: { value: "Everything" } });
    fireEvent.click(screen.getByRole("radio", { name: /List/ }));
    expect(onDirtyChange).toHaveBeenLastCalledWith(true);
    expect(session.notes.workspaceById("w-default")!.collections[0]!.name).toBe(general.name);
    fireEvent.click(save);
    expect(session.notes.workspaceById("w-default")!.collections[0]).toMatchObject({ name: "Everything", layout: "list" });
    expect(onDirtyChange).toHaveBeenLastCalledWith(false);
  });

  it("asks before leaving a collection with unsaved edits in the wide manager", async () => {
    const matchMedia = window.matchMedia;
    Object.defineProperty(window, "matchMedia", {
      configurable: true,
      value: (query: string) => ({ matches: true, media: query, addEventListener() {}, removeEventListener() {} }),
    });
    try {
      const notes = session.notes;
      const general = notes.workspaceById("w-default")!.collections[0]!;
      notes.saveCollection({ ...general, id: "reading", name: "Reading", position: general.position + 1024 });
      render(withSession(<CollectionsDialog open onOpenChange={() => undefined} />));
      fireEvent.change(screen.getByLabelText("Name"), { target: { value: "Everything" } });

      fireEvent.click(screen.getByRole("button", { name: "Reading" }));
      expect(await screen.findByText("Discard changes?")).toBeTruthy();
      fireEvent.click(screen.getByRole("button", { name: "Cancel" }));
      expect((screen.getByLabelText("Name") as HTMLInputElement).value).toBe("Everything");

      fireEvent.click(screen.getByRole("button", { name: "Reading" }));
      await act(async () => fireEvent.click(await screen.findByRole("button", { name: "Discard" })));
      expect(await screen.findByDisplayValue("Reading")).toBeTruthy();
      expect(notes.workspaceById("w-default")!.collections[0]!.name).toBe(general.name);
    } finally {
      Object.defineProperty(window, "matchMedia", { configurable: true, value: matchMedia });
    }
  });

  it("writes nothing when closed with unsaved edits", async () => {
    vi.useFakeTimers();
    try {
      const general = session.notes.workspaceById("w-default")!.collections[0]!;
      const view = render(
        withSession(
          <CollectionPane workspaceId="w-default" collection={general} onCreated={() => undefined} onDeleted={() => undefined} onDone={() => undefined} />,
        ),
      );
      fireEvent.change(screen.getByLabelText("Name"), { target: { value: "Everything" } });
      view.unmount();
      await act(async () => {
        await vi.advanceTimersByTimeAsync(1000);
      });
      expect(session.notes.workspaceById("w-default")!.collections[0]!.name).toBe(general.name);
    } finally {
      vi.useRealTimers();
    }
  });
});
