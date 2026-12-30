import { act, cleanup, fireEvent, render, screen } from "@testing-library/react";
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { makeWorkspace } from "@/lib/models/workspace";
import { MemoryKeyValueStore } from "@/lib/state/local-cache";
import { setLocaleForTests } from "@/lib/i18n";
import { en } from "@/lib/i18n/generated/en";
import { fr } from "@/lib/i18n/generated/fr";
import { getRoute, useRoute } from "@/lib/router";
import { AuthStore } from "@/lib/store/auth-store";
import { MemoryPrefs } from "@/tests/helpers";
import { AuthProvider, SessionProvider } from "@/lib/store/hooks";
import { Session } from "@/lib/store/session";
import { FakeApi } from "@/tests/fake-api";
import { SettingsScreen } from "./settings-screen";

let wide = false;
let api: FakeApi;
let session: Session;
let auth: AuthStore;

beforeEach(async () => {
  Object.defineProperty(window, "matchMedia", {
    configurable: true,
    value: (query: string) => ({ matches: wide, media: query, addEventListener() {}, removeEventListener() {} }),
  });
  // jsdom has none, and Radix measures a checkbox inside a form.
  vi.stubGlobal(
    "ResizeObserver",
    class {
      observe() {}
      unobserve() {}
      disconnect() {}
    },
  );
  api = new FakeApi();
  auth = new AuthStore(api, new MemoryPrefs());
  session = new Session({ api, userId: "u-me", cache: new MemoryKeyValueStore(), accountOrigin: "existing", restoredSession: false, offlineGraceMs: 20 });
  await session.notes.load();
  window.history.replaceState(null, "", "/settings");
});

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
  session.dispose();
  window.history.replaceState(null, "", "/");
});

function Routed() {
  const route = useRoute();
  return <SettingsScreen page={route.name === "settings" ? (route.page ?? undefined) : undefined} />;
}

const mount = () =>
  render(
    <AuthProvider auth={auth}>
      <SessionProvider session={session}>
        <Routed />
      </SessionProvider>
    </AuthProvider>,
  );

it("opens one page at a time on a phone, pushed over the index", async () => {
  wide = false;
  mount();
  expect(screen.getByRole("navigation", { name: "Settings" })).toBeTruthy();
  await act(async () => fireEvent.click(screen.getByText("About")));
  expect(getRoute()).toEqual({ name: "settings", page: "about" });
  // The index stays underneath, out of reach, as a pushed route leaves it.
  expect(screen.getByRole("navigation", { name: "Settings" }).hasAttribute("inert")).toBe(true);
  expect(screen.getByText("Client version")).toBeTruthy();
});

it("keeps the index beside the page on a wide window, Account first", async () => {
  wide = true;
  mount();
  expect(screen.getByRole("navigation", { name: "Settings" })).toBeTruthy();
  expect(screen.getByRole("button", { name: "Account" }).getAttribute("aria-current")).toBe("page");
  await act(async () => fireEvent.click(screen.getByRole("button", { name: "About" })));
  expect(getRoute()).toEqual({ name: "settings", page: "about" });
  expect(screen.getByRole("button", { name: "About" }).getAttribute("aria-current")).toBe("page");
});

it("marks the open page with one wash, as the sidebar marks a collection", async () => {
  wide = true;
  mount();
  const washes = () => document.querySelectorAll("[data-sidebar-selection]");
  expect(washes()).toHaveLength(1);
  await act(async () => fireEvent.click(screen.getByRole("button", { name: "About" })));
  expect(washes()).toHaveLength(1);
});

function signInAs(hasPassword: boolean) {
  auth.store.setState({ status: "signedIn", user: { ...api.account, hasPassword } });
}

it("drops the email and password rows for an account made by single sign-on", async () => {
  wide = true;
  signInAs(false);
  mount();
  expect(screen.queryByRole("button", { name: /Password/ })).toBeNull();
  expect(screen.getByText("me@example.test")).toBeTruthy();
  // Deleting it asks for no password: the session alone confirms it.
  await act(async () => fireEvent.click(screen.getByRole("button", { name: /Delete account/ })));
  expect(screen.queryByLabelText("Current password")).toBeNull();
});

it("keeps the password row for an account that has one", () => {
  wide = true;
  signInAs(true);
  mount();
  expect(screen.getByRole("button", { name: /Password/ })).toBeTruthy();
  expect(screen.getByRole("combobox", { name: "Language" })).toBeTruthy();
});

it("leaves a kind out of the new-note buttons", async () => {
  wide = true;
  signInAs(true);
  window.history.replaceState(null, "", "/settings/appearance");
  mount();
  const drawing = screen.getByRole("checkbox", { name: "Drawing" });
  expect(drawing.getAttribute("aria-checked")).toBe("true");
  await act(async () => fireEvent.click(drawing));
  expect(session.settings.state.hiddenNoteKinds).toContain("drawing");
  expect(screen.getByRole("checkbox", { name: "Drawing" }).getAttribute("aria-checked")).toBe("false");
});

it("lists assistant tokens under AI and changes what one may do", async () => {
  wide = true;
  await api.createApiToken("Agent", "read");
  window.history.replaceState(null, "", "/settings/ai");
  mount();
  await act(async () => fireEvent.click(screen.getByRole("button", { name: "AI & search" })));
  await act(async () => fireEvent.click(screen.getByRole("button", { name: /^Assistant access/ })));
  expect(await screen.findByText("Agent")).toBeTruthy();

  await act(async () => fireEvent.click(screen.getByRole("button", { name: "Change access" })));
  await act(async () => fireEvent.click(await screen.findByRole("radio", { name: "Full control" })));
  await act(async () => fireEvent.click(screen.getByRole("button", { name: "Save" })));

  expect([...api.apiTokens.values()][0]?.scope).toBe("manage");
  expect(await screen.findByText(/^Full control ·/)).toBeTruthy();
});

it("limits a token to several workspaces", async () => {
  wide = true;
  api.workspaces.set("w-work", makeWorkspace({ id: "w-work", name: "Work" }));
  api.workspaces.set("w-side", makeWorkspace({ id: "w-side", name: "Side" }));
  await session.notes.load();
  await api.createApiToken("Agent", "read");
  window.history.replaceState(null, "", "/settings/ai");
  mount();
  await act(async () => fireEvent.click(screen.getByRole("button", { name: "AI & search" })));
  await act(async () => fireEvent.click(screen.getByRole("button", { name: /^Assistant access/ })));
  await screen.findByText("Agent");

  await act(async () => fireEvent.click(screen.getByRole("button", { name: "Change access" })));
  await act(async () => fireEvent.click(await screen.findByRole("checkbox", { name: /^All workspaces/ })));
  const save = screen.getByRole("button", { name: "Save" }) as HTMLButtonElement;
  expect(save.disabled).toBe(true);
  await act(async () => fireEvent.click(screen.getByRole("checkbox", { name: "Work" })));
  await act(async () => fireEvent.click(screen.getByRole("checkbox", { name: "Side" })));
  await act(async () => fireEvent.click(save));

  expect([...api.apiTokens.values()][0]?.workspaceIds).toEqual(["w-work", "w-side"]);
  expect(await screen.findByText(/Only Work, Side/)).toBeTruthy();
});

it("tests a speech service, then saves it", async () => {
  await session.settings.load();
  window.history.replaceState(null, "", "/settings/ai-transcription");
  mount();
  fireEvent.click(screen.getByText("Transcription service"));
  fireEvent.change(screen.getByLabelText("Server URL"), { target: { value: "http://speech/v1" } });
  const save = () => screen.getByRole<HTMLButtonElement>("button", { name: "Save" });
  // An OpenAI-compatible service needs a model; Whisper has neither key nor model.
  expect(save().disabled).toBe(true);
  fireEvent.click(screen.getByRole("radio", { name: "Whisper" }));
  expect(screen.queryByLabelText("Model")).toBeNull();

  await act(async () => fireEvent.click(screen.getByRole("button", { name: "Test connection" })));
  expect(screen.getByText("Connected")).toBeTruthy();
  expect(api.lastServiceTest).toEqual({ service: "transcription", settings: { transcribe_url: "http://speech/v1", transcribe_type: "whisper" } });

  await act(async () => fireEvent.click(save()));
  expect(session.settings.state.serviceValues.transcribe_type).toBe("whisper");
  expect(screen.getByText("Custom service (speech)")).toBeTruthy();
});

it("opens a feature's page and goes back up to the list", async () => {
  wide = true;
  window.history.replaceState(null, "", "/settings/ai");
  mount();
  const index = screen.getByRole("navigation", { name: "Settings" });
  expect(screen.queryByRole("switch")).toBeNull();
  await act(async () => fireEvent.click(screen.getByRole("button", { name: /^Voice transcription/ })));
  expect(window.location.pathname).toBe("/settings/ai-transcription");
  expect(screen.getByRole("switch", { name: /Automatic transcription/ })).toBeTruthy();
  // The index still marks the page it sits in.
  expect(index.querySelector('[aria-current="page"]')?.textContent).toContain("AI & search");
  // Escape presses the page's one way up, not the screen's.
  const ways = document.querySelectorAll<HTMLButtonElement>("[data-page-back]");
  expect(ways.length).toBe(1);
  await act(async () => fireEvent.click(ways[0]!));
  expect(window.location.pathname).toBe("/settings/ai");
});

it("keeps the list under a feature's page on a phone", async () => {
  wide = false;
  window.history.replaceState(null, "", "/settings/ai-search");
  mount();
  expect(screen.getByRole("heading", { name: "Semantic search" })).toBeTruthy();
  await act(async () => fireEvent.click(document.querySelector<HTMLButtonElement>("[data-page-back]")!));
  expect(window.location.pathname).toBe("/settings/ai");
  await act(async () => fireEvent.click(document.querySelector<HTMLButtonElement>("[data-page-back]")!));
  expect(window.location.pathname).toBe("/settings");
});

it("lists each workspace's settings beside the account's", async () => {
  wide = false;
  await session.notes.load();
  window.history.replaceState(null, "", "/settings");
  mount();
  const name = session.notes.workspaceById("w-default")!.name;
  await act(async () => fireEvent.click(screen.getByRole("button", { name })));
  expect(window.location.pathname).toBe("/workspaces/w-default/settings");
});

it("renames its pages with the language", async () => {
  wide = true;
  window.history.replaceState(null, "", "/settings/appearance");
  mount();
  try {
    act(() => setLocaleForTests("fr", fr));
    expect(screen.getByRole("button", { name: fr.settingsReminders })).toBeTruthy();
    expect(screen.getByRole("heading", { name: fr.settingsAppearance })).toBeTruthy();
  } finally {
    act(() => setLocaleForTests("en", en));
  }
});
