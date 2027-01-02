import { act, cleanup, fireEvent, render, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from "vitest";
import { ApiError } from "@/lib/api/errors";
import { AuthStore } from "@/lib/store/auth-store";
import { MemoryPrefs } from "@/tests/helpers";
import { AuthProvider } from "@/lib/store/hooks";
import { FakeApi } from "@/tests/fake-api";
import { LoginScreen } from "./login-screen";
import { ResetPasswordScreen } from "./reset-password-screen";
import { probeServer, type ServerProbe } from "./server-probe";
import { ServerStep } from "./server-step";

let api: FakeApi;
let auth: AuthStore;

beforeAll(() => {
  Object.defineProperty(window, "matchMedia", {
    configurable: true,
    value: (query: string) => ({ matches: false, media: query, addEventListener() {}, removeEventListener() {} }),
  });
  // The checkbox measures itself.
  globalThis.ResizeObserver ??= class {
    observe(): void {}
    unobserve(): void {}
    disconnect(): void {}
  } as unknown as typeof ResizeObserver;
});

beforeEach(() => {
  api = new FakeApi();
  auth = new AuthStore(api, new MemoryPrefs());
  auth.loadSavedUrls();
});

afterEach(() => {
  cleanup();
  window.history.replaceState(null, "", "/");
});

async function renderLogin() {
  const view = render(
    <AuthProvider auth={auth}>
      <LoginScreen />
    </AuthProvider>,
  );
  // Let the capabilities probe settle.
  await act(async () => {});
  return view;
}

const field = (label: string): HTMLInputElement => screen.getByLabelText(label) as HTMLInputElement;

describe("LoginScreen", () => {
  it("moves through the fields on Enter and signs in from the password", async () => {
    await renderLogin();
    const email = field("Email");
    expect(document.activeElement).toBe(email);

    fireEvent.change(email, { target: { value: "ada@example.test" } });
    fireEvent.keyDown(email, { key: "Enter" });
    expect(document.activeElement).toBe(field("Password"));

    fireEvent.change(field("Password"), { target: { value: "pw" } });
    await act(async () => {
      fireEvent.submit(field("Password").form!);
    });
    expect(api.log).toContain("login");
    expect(auth.state.status).toBe("signedIn");
  });

  it("flags empty fields inline instead of submitting", async () => {
    await renderLogin();
    await act(async () => {
      fireEvent.submit(field("Email").form!);
    });
    expect(screen.getByText("Enter your email")).toBeTruthy();
    expect(screen.getByText("Enter your password")).toBeTruthy();
    expect(api.log).not.toContain("login");
    expect(document.activeElement).toBe(field("Email"));

    fireEvent.change(field("Email"), { target: { value: "a" } });
    expect(field("Email").getAttribute("aria-invalid")).toBeNull();
  });

  it("offers a reset link only where the server can send one", async () => {
    await renderLogin();
    expect(screen.queryByText("Forgot password?")).toBeNull();
    cleanup();

    api.capabilities = { ...api.capabilities, passwordReset: true };
    await renderLogin();
    expect(screen.getByText("Forgot password?")).toBeTruthy();
  });

  it("shows the server's refusal and outlines the rejected fields", async () => {
    await renderLogin();
    api.failWith = new ApiError(401, '{"error":"invalid credentials"}');
    fireEvent.change(field("Email"), { target: { value: "ada@example.test" } });
    fireEvent.change(field("Password"), { target: { value: "nope" } });
    await act(async () => {
      fireEvent.submit(field("Password").form!);
    });
    expect(screen.getByRole("alert").textContent).toContain("Wrong email or password");
    expect(field("Email").getAttribute("aria-invalid")).toBe("true");
    expect(field("Password").getAttribute("aria-invalid")).toBe("true");
  });

  it("can start a new account with the demo workspace", async () => {
    await renderLogin();
    expect(screen.queryByText("Fill with demo items")).toBeNull();
    fireEvent.mouseDown(screen.getByRole("tab", { name: "Create account" }));
    fireEvent.click(screen.getByRole("checkbox", { name: /Fill with demo items/ }));
    fireEvent.change(field("Full name"), { target: { value: "Ada" } });
    fireEvent.change(field("Email"), { target: { value: "ada@example.test" } });
    fireEvent.change(field("Password"), { target: { value: "secret1" } });
    fireEvent.change(field("Confirm password"), { target: { value: "secret1" } });
    await act(async () => {
      fireEvent.submit(field("Password").form!);
    });
    expect(api.log).toContain("register");
    expect(auth.state.starterContent).toBe("demo");
  });

  it("offers single sign-on beside the password form, or alone", async () => {
    api.capabilities = { ...api.capabilities, ssoName: "Authentik" };
    await renderLogin();
    expect(screen.getByRole("button", { name: "Continue with Authentik" })).toBeTruthy();
    expect(screen.getByLabelText("Email")).toBeTruthy();
    cleanup();

    api.capabilities = { ...api.capabilities, ssoName: "Authentik", passwordLogin: false };
    await renderLogin();
    expect(screen.getByRole("button", { name: "Continue with Authentik" })).toBeTruthy();
    expect(screen.queryByLabelText("Email")).toBeNull();
  });

  it("only signs in where the server takes no new accounts", async () => {
    api.capabilities = { ...api.capabilities, registration: false };
    await renderLogin();
    await waitFor(() => expect(screen.queryByRole("tab", { name: "Create account" })).toBeNull());
    expect(screen.getByLabelText("Email")).toBeTruthy();
  });

  it("prefills the address a reset was for and focuses the password", async () => {
    auth.setPrefillEmail("ada@example.test");
    await renderLogin();
    expect(field("Email").value).toBe("ada@example.test");
    expect(document.activeElement).toBe(field("Password"));
    expect(auth.state.prefillEmail).toBeNull();
  });
});

describe("ResetPasswordScreen", () => {
  function renderReset(token: string) {
    window.history.replaceState(null, "", `/reset/${token}`);
    return render(
      <AuthProvider auth={auth}>
        <ResetPasswordScreen token={token} api={api} />
      </AuthProvider>,
    );
  }

  it("sets the password, then sends the address to the sign-in form", async () => {
    api.resetTokens.set("abc", "ada@example.test");
    renderReset("abc");
    fireEvent.change(field("New password"), { target: { value: "secret1" } });
    fireEvent.change(field("Confirm password"), { target: { value: "secret1" } });
    await act(async () => {
      fireEvent.submit(field("New password").form!);
    });
    expect(screen.getByText("Password updated")).toBeTruthy();

    fireEvent.click(screen.getByRole("button", { name: /sign in/i }));
    expect(auth.state.prefillEmail).toBe("ada@example.test");
    expect(window.location.pathname).toBe("/");
  });

  it("checks the password locally before spending the link", async () => {
    renderReset("abc");
    fireEvent.change(field("New password"), { target: { value: "abc" } });
    await act(async () => {
      fireEvent.submit(field("New password").form!);
    });
    expect(screen.getByText("Use at least 6 characters")).toBeTruthy();
    expect(api.log).not.toContain("resetPassword");
  });

  it("explains an expired or used link", async () => {
    renderReset("dead");
    fireEvent.change(field("New password"), { target: { value: "secret1" } });
    fireEvent.change(field("Confirm password"), { target: { value: "secret1" } });
    await act(async () => {
      fireEvent.submit(field("New password").form!);
    });
    expect(screen.getByText("This link has expired")).toBeTruthy();
  });
});

describe("server choice", () => {
  it("names the server above the form and offers a way out when it is down", async () => {
    api.failWith = new Error("offline");
    await renderLogin();
    expect(await screen.findByText("Can't reach fake.test")).toBeTruthy();

    api.failWith = null;
    await act(async () => {
      fireEvent.click(screen.getByRole("button", { name: "Retry" }));
    });
    expect(await screen.findByText("Signing in to")).toBeTruthy();
    expect(screen.queryByText("Can't reach fake.test")).toBeNull();
  });

  it("swaps the form for the server list and back", async () => {
    await renderLogin();
    fireEvent.click(screen.getByRole("button", { name: "Change" }));
    expect(await screen.findByText("Where are your notes?")).toBeTruthy();

    fireEvent.click(screen.getByRole("button", { name: "Back" }));
    expect(await screen.findByLabelText("Email")).toBeTruthy();
  });

  function renderStep(probe: ServerProbe) {
    const props = { onSelect: vi.fn(), onAdd: vi.fn(), onRemove: vi.fn(), onBack: vi.fn() };
    render(<ServerStep activeUrl="https://a.test" savedUrls={["https://a.test", "https://b.test"]} defaultUrl="https://a.test" probe={probe} {...props} />);
    return props;
  }

  const submitAddress = async (value: string): Promise<void> => {
    fireEvent.change(field("Add a server"), { target: { value } });
    await act(async () => {
      fireEvent.submit(field("Add a server").form!);
    });
  };

  it("finds the server behind a pasted link and adds it", async () => {
    const probe = vi.fn((url: string) => (url === "https://family.test" ? Promise.resolve("skippy" as const) : Promise.reject(new Error("no"))));
    const { onAdd } = renderStep(probe);
    await submitAddress("family.test/s/8f2a?x=1");
    expect(onAdd).toHaveBeenCalledWith("https://family.test");
  });

  it("sends someone to a server that only answers its own page", async () => {
    const { onAdd } = renderStep(() => Promise.resolve("closed"));
    await submitAddress("family.test");
    expect(onAdd).not.toHaveBeenCalled();
    expect(screen.queryByText("No Skippy server answers there.")).toBeNull();
    expect(screen.getByRole("link", { name: "Open family.test" }).getAttribute("href")).toBe("https://family.test");
  });

  it("tells a server closed to this page from one that is down", async () => {
    const fetchMock = vi.spyOn(globalThis, "fetch");
    fetchMock.mockImplementation((_, init) => (init?.mode === "no-cors" ? Promise.resolve(new Response()) : Promise.reject(new TypeError("Failed to fetch"))));
    expect(await probeServer("https://closed.test")).toBe("closed");

    fetchMock.mockRejectedValue(new TypeError("Failed to fetch"));
    await expect(probeServer("https://down.test")).rejects.toThrow();
    fetchMock.mockRestore();
  });

  it("saves an address nothing answers at only on a second press", async () => {
    const { onAdd } = renderStep(() => Promise.reject(new Error("no")));
    await submitAddress("nowhere.test");
    expect(onAdd).not.toHaveBeenCalled();
    expect(screen.getByText("No Skippy server answers there.")).toBeTruthy();

    await act(async () => {
      fireEvent.click(screen.getByRole("button", { name: "Add anyway" }));
    });
    expect(onAdd).toHaveBeenCalledWith("https://nowhere.test");
  });

  it("switches to a saved server, and removes only the inactive one", () => {
    const { onSelect, onRemove } = renderStep(() => Promise.resolve("skippy"));
    expect(screen.getAllByRole("button", { name: "Remove" })).toHaveLength(1);
    fireEvent.click(screen.getByRole("button", { name: "Remove" }));
    expect(onRemove).toHaveBeenCalledWith("https://b.test");

    fireEvent.click(screen.getByRole("button", { name: /b\.test/ }));
    expect(onSelect).toHaveBeenCalledWith("https://b.test");
  });
});
