import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { ApiError } from "@/lib/api/errors";
import { FakeApi } from "@/tests/fake-api";
import { AuthStore, type PreferenceStorage } from "./auth-store";

// Ported from `app/test/auth_store_test.dart`.

class MemoryPrefs implements PreferenceStorage {
  readonly values = new Map<string, string>();
  getItem(key: string): string | null {
    return this.values.get(key) ?? null;
  }
  setItem(key: string, value: string): void {
    this.values.set(key, value);
  }
  removeItem(key: string): void {
    this.values.delete(key);
  }
}

let api: FakeApi;
let prefs: MemoryPrefs;
let auth: AuthStore;

beforeEach(() => {
  api = new FakeApi();
  prefs = new MemoryPrefs();
  auth = new AuthStore(api, prefs);
});

afterEach(() => {
  vi.restoreAllMocks();
});

describe("account origin", () => {
  it("marks a registered account as just created, a sign-in as existing", async () => {
    expect(await auth.registerAccount("Ada", "ada@example.test", "pw")).toBe(true);
    expect(auth.state).toMatchObject({ status: "signedIn", accountOrigin: "justCreated" });
    expect(api.token).toBe("t-ada@example.test");
    auth.signOut();
    expect(await auth.signIn("ada@example.test", "pw")).toBe(true);
    expect(auth.state.accountOrigin).toBe("existing");
  });
});

describe("restore", () => {
  it("opens a cached session without waiting for the server", async () => {
    prefs.setItem("sticky_notes_token", "t1");
    prefs.setItem("sticky_notes_user", JSON.stringify({ id: "u-me", name: "Me", email: "me@x" }));
    api.failWith = new TypeError("Failed to fetch");
    await auth.restore();
    expect(auth.state).toMatchObject({ status: "signedIn", restoredSession: true });
    expect(auth.state.user?.id).toBe("u-me");
    await Promise.resolve();
    expect(auth.state.status).toBe("signedIn");
  });

  it("signs out once the server rejects the token", async () => {
    prefs.setItem("sticky_notes_token", "t1");
    prefs.setItem("sticky_notes_user", JSON.stringify({ id: "u-me", name: "Me", email: "me@x" }));
    api.failWith = new ApiError(401, "");
    await auth.restore();
    await vi.waitFor(() => expect(auth.state.status).toBe("signedOut"));
    expect(prefs.getItem("sticky_notes_token")).toBeNull();
  });

  it("keeps the session on a server error", async () => {
    prefs.setItem("sticky_notes_token", "t1");
    prefs.setItem("sticky_notes_user", JSON.stringify({ id: "u-me", name: "Me", email: "me@x" }));
    api.failWith = new ApiError(500, "");
    await auth.restore();
    await Promise.resolve();
    expect(auth.state.status).toBe("signedIn");
  });

  it("without a cached profile, asks the server who the token belongs to", async () => {
    prefs.setItem("sticky_notes_token", "t1");
    await auth.restore();
    expect(auth.state.user?.id).toBe("u-me");
    expect(prefs.getItem("sticky_notes_user")).not.toBeNull();
  });

  it("with no saved token, is signed out", async () => {
    await auth.restore();
    expect(auth.state.status).toBe("signedOut");
  });
});

describe("errors", () => {
  it("words a wrong password and a taken email, and shows the status otherwise", async () => {
    api.failWith = new ApiError(401, "");
    await auth.signIn("a@b", "x");
    expect(auth.state).toMatchObject({ error: "Wrong email or password", errorStatus: 401 });
    api.failWith = new ApiError(409, "");
    await auth.registerAccount("A", "a@b", "x");
    expect(auth.state.error).toBe("That email is already registered");
    api.failWith = new ApiError(404, "");
    await auth.signIn("a@b", "x");
    expect(auth.state.error).toContain("(404)");
  });

  it("a 401 on the current token ends the session", async () => {
    await auth.signIn("a@b", "x");
    api.onUnauthorized?.();
    expect(auth.state.status).toBe("signedOut");
  });
});

describe("server list", () => {
  it("keeps the active server listed, edits in place, refuses duplicates", () => {
    auth.loadSavedUrls();
    expect(auth.state.savedUrls).toEqual(["http://fake.test"]);
    auth.addUrl("http://second.test/");
    expect(auth.state.activeUrl).toBe("http://second.test");
    expect(auth.state.savedUrls).toEqual(["http://fake.test", "http://second.test"]);
    auth.editUrl("http://fake.test", "http://first.test");
    expect(auth.state.savedUrls).toEqual(["http://first.test", "http://second.test"]);
    auth.editUrl("http://first.test", "http://second.test");
    expect(auth.state.savedUrls).toEqual(["http://first.test", "http://second.test"]);
    auth.removeUrl("http://second.test");
    expect(auth.state.savedUrls).toHaveLength(2);
    auth.removeUrl("http://first.test");
    expect(auth.state.savedUrls).toEqual(["http://second.test"]);
  });

  it("switching servers signs out and invalidates an in-flight login", async () => {
    auth.loadSavedUrls();
    const login = auth.signIn("a@b", "x");
    auth.addUrl("http://other.test");
    expect(await login).toBe(false);
    expect(auth.state.status).toBe("signedOut");
  });
});

describe("single sign-on", () => {
  const leave = vi.fn<(start: string) => void>();
  const sso = { returnTo: () => "https://app.test/sso", leave };

  beforeEach(() => {
    leave.mockReset();
    auth = new AuthStore(api, prefs, undefined, sso);
  });

  async function startedVerifier(): Promise<string> {
    await auth.signInWithSso();
    const start = new URL(leave.mock.calls[0]![0]);
    expect(start.searchParams.get("return_to")).toBe("https://app.test/sso");
    expect(start.searchParams.get("code_challenge")).toMatch(/^[A-Za-z0-9_-]{43}$/);
    return (JSON.parse(prefs.getItem("sticky_notes_sso_pending") ?? "{}") as { verifier: string }).verifier;
  }

  it("leaves with a PKCE challenge and finishes with the code and verifier on return", async () => {
    const verifier = await startedVerifier();
    api.ssoCodes.set("code-1", verifier);
    expect(await auth.completeSsoReturn(new URL("https://app.test/sso?sso_code=code-1"))).toBe(true);
    expect(auth.state).toMatchObject({ status: "signedIn", accountOrigin: "justCreated" });
    expect(auth.state.user?.hasPassword).toBe(false);
    expect(api.token).toBe("sso-token");
    expect(prefs.getItem("sticky_notes_sso_pending")).toBeNull();
  });

  it("reports the provider's refusal as a sentence", async () => {
    await startedVerifier();
    expect(await auth.completeSsoReturn(new URL("https://app.test/sso?sso_error=sign-in%20was%20cancelled"))).toBe(false);
    expect(auth.state.error).toBe("Sign-in was cancelled");
  });

  it("refuses a return with no sign-in pending, or one started on another server", async () => {
    expect(await auth.completeSsoReturn(new URL("https://app.test/sso?sso_code=x"))).toBe(false);
    expect(auth.state.error).not.toBeNull();
    await startedVerifier();
    api.baseUrl = "https://elsewhere.test";
    expect(await auth.completeSsoReturn(new URL("https://app.test/sso?sso_code=x"))).toBe(false);
    expect(auth.state.status).not.toBe("signedIn");
  });
});

describe("profile", () => {
  it("adopts the account a picture change returns, here and in the offline copy", async () => {
    await auth.signIn("me@example.test", "pw");
    await auth.setAvatar(new Uint8Array([1, 2, 3]));
    expect(auth.state.user?.avatar).toBe(1);
    expect(JSON.parse(prefs.getItem("sticky_notes_user") ?? "{}")).toMatchObject({ avatar: 1 });
    await auth.removeAvatar();
    expect(auth.state.user?.avatar ?? null).toBeNull();
  });

  it("passes the register screen's demo choice on to the session", async () => {
    await auth.registerAccount("Ada", "ada@example.test", "pw", { starter: "demo" });
    expect(auth.state.starterContent).toBe("demo");
    auth.signOut();
    await auth.signIn("ada@example.test", "pw");
    expect(auth.state.starterContent).toBe("welcome");
  });
});
