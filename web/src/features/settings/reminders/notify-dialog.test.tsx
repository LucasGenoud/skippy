import { act, cleanup, fireEvent, render, screen } from "@testing-library/react";
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { MemoryKeyValueStore } from "@/lib/state/local-cache";
import { SessionProvider } from "@/lib/store/hooks";
import { Session } from "@/lib/store/session";
import { FakeApi } from "@/tests/fake-api";
import { NotifyDialog } from "./notify-dialog";

let api: FakeApi;
let session: Session;

beforeEach(async () => {
  Object.defineProperty(window, "matchMedia", {
    configurable: true,
    value: (query: string) => ({ matches: false, media: query, addEventListener() {}, removeEventListener() {} }),
  });
  vi.stubGlobal(
    "ResizeObserver",
    class {
      observe() {}
      unobserve() {}
      disconnect() {}
    },
  );
  api = new FakeApi();
});

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
  session.dispose();
});

async function open() {
  session = new Session({ api, userId: "u-me", cache: new MemoryKeyValueStore(), accountOrigin: "existing", restoredSession: false, offlineGraceMs: 20 });
  await session.settings.load();
  await act(async () => {
    render(
      <SessionProvider session={session}>
        <NotifyDialog open onOpenChange={() => {}} />
      </SessionProvider>,
    );
  });
}

const type = (label: string, value: string) => fireEvent.change(screen.getByLabelText(label), { target: { value } });
const press = (name: string) => act(async () => fireEvent.click(screen.getByRole("button", { name })));

it("confirms an address before the server mails it", async () => {
  api.managedSettings = { smtp_host: { secret: false, value: "mail.host" } };
  await open();
  expect(screen.queryByRole("button", { name: "Send code" })).toBeNull();

  type("Send to", "Ada@example.com");
  await press("Send code");
  expect(api.log).toContain("sendEmailCode:ada@example.com");

  type("Confirmation code", "000000");
  await press("Confirm");
  expect(screen.getByRole("alert").textContent).toContain("This code is incorrect or has expired.");

  type("Confirmation code", FakeApi.emailCode);
  await press("Confirm");
  expect(screen.getByText("Address confirmed")).toBeTruthy();

  // Another address starts over.
  type("Send to", "bob@example.com");
  expect(screen.getByRole("button", { name: "Send code" })).toBeTruthy();
});

it("asks for nothing when the mail server is the user's own", async () => {
  await open();
  type("Send to", "ada@example.com");
  expect(api.log).not.toContain("confirmedEmails");
  expect(screen.queryByRole("button", { name: "Send code" })).toBeNull();
});
