import { describe, expect, it } from "vitest";
import { DEFAULT_AI_SWITCHES, makeWorkspace, NO_WORKSPACE_AI, type NoteCollection } from "@/lib/models/workspace";
import { closedToChat, effectiveReach, homeOf, newNotesPlace, placeName, reachesIn, scopeOf, type ChatPlaces } from "./chat-reach";

const collection = (id: string, name: string) => ({ id, name }) as NoteCollection;
const recipes = collection("c1", "Recipes");
const home = makeWorkspace({ id: "home", name: "Home", isDefault: true });
const work = makeWorkspace({
  id: "work",
  name: "Work",
  collections: [recipes, collection("c2", "Plans")],
  ai: { ...NO_WORKSPACE_AI, switches: { ...DEFAULT_AI_SWITCHES, chat: false } },
});
const places: ChatPlaces = { workspaces: [home, work], workspace: work, collection: recipes };

describe("chat reach", () => {
  it("offers only choices that differ", () => {
    expect(reachesIn(places)).toEqual(["collection", "workspace", "all"]);
    expect(reachesIn({ ...places, workspaces: [work], collection: null })).toEqual(["workspace"]);
    expect(reachesIn({ ...places, workspace: { ...work, collections: [recipes] } })).toEqual(["workspace", "all"]);
  });

  it("falls back to the workspace when the choice no longer applies", () => {
    expect(effectiveReach("collection", { ...places, collection: null })).toBe("workspace");
    expect(effectiveReach("all", places)).toBe("all");
  });

  it("names the place, and where new notes go", () => {
    expect(placeName("collection", places)).toBe("Work › Recipes");
    expect(placeName("workspace", places)).toBe("Work");
    expect(placeName("all", places)).toBe("All workspaces");
    expect(newNotesPlace("workspace", places)).toBe("Work › Recipes");
    expect(newNotesPlace("all", places)).toBe("Home");
    expect(homeOf("all", places)).toBe(home);
    expect(closedToChat(places.workspaces)).toEqual(["Work"]);
  });

  it("turns into the request the server reads", () => {
    expect(scopeOf("collection", places, false)).toEqual({ workspaceId: "work", collectionId: "c1", collectionOnly: true, readOnly: false });
    expect(scopeOf("workspace", places, true)).toEqual({ workspaceId: "work", collectionId: "c1", collectionOnly: false, readOnly: true });
    expect(scopeOf("all", places, false)).toEqual({ workspaceId: null, collectionId: null, collectionOnly: false, readOnly: false });
  });
});
