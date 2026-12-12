import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it, vi } from "vitest";

// Runs the real worker script against a fake service worker scope.

const ORIGIN = "https://notes.test";
const SCRIPT = readFileSync(path.resolve(import.meta.dirname, "../../service-worker/worker.js"), "utf8");
const HTML = { headers: { "content-type": "text/html" } };
const JS = { headers: { "content-type": "text/javascript" } };

type Fetch = (url: string) => Promise<Response>;
type Handler = (event: object) => void;

function fakeCaches() {
  const stores = new Map<string, Map<string, Response>>();
  const open = async (name: string) => {
    const entries = stores.get(name) ?? new Map<string, Response>();
    stores.set(name, entries);
    return {
      put: async (key: string, response: Response) => void entries.set(new URL(key, ORIGIN).href, response),
      match: async (key: string) => entries.get(new URL(key, ORIGIN).href)?.clone(),
    };
  };
  return { stores, open, keys: async () => [...stores.keys()], delete: async (name: string) => stores.delete(name) };
}

function startWorker(fetchImpl: Fetch, options: { version?: string; base?: string; caches?: ReturnType<typeof fakeCaches> } = {}) {
  const base = options.base ?? "";
  const caches = options.caches ?? fakeCaches();
  const handlers = new Map<string, Handler>();
  const self = {
    location: new URL(`${ORIGIN}${base}/sw.js`),
    clients: { claim: async () => {} },
    addEventListener: (type: string, handler: Handler) => handlers.set(type, handler),
  };
  const script = SCRIPT.replace("__VERSION__", options.version ?? "v1").replace("__ASSETS__", JSON.stringify(["_next/static/app.js"]));
  const fetchMock = vi.fn((input: string | Request) => fetchImpl(typeof input === "string" ? input : input.url));
  new Function("self", "caches", "fetch", script)(self, caches, fetchMock);

  const run = async (type: string) => {
    let done: Promise<unknown> = Promise.resolve();
    handlers.get(type)?.({ waitUntil: (p: Promise<unknown>) => (done = p) });
    await done;
  };
  /** The worker's answer, or null when it leaves the request to the browser. */
  const request = async (target: string, mode = "cors", method = "GET"): Promise<Response | null> => {
    let answer: Promise<Response> | null = null;
    handlers.get("fetch")?.({
      request: { url: new URL(target, ORIGIN).href, mode, method },
      respondWith: (p: Promise<Response>) => (answer = p),
      waitUntil: () => {},
    });
    return answer;
  };
  return { caches, run, request, fetchMock };
}

const online: Fetch = async (url) => (url.endsWith(".js") ? new Response("script", JS) : new Response("shell", HTML));
const offline: Fetch = async () => {
  throw new TypeError("Failed to fetch");
};

/** A worker installed online, whose network then becomes [after]. */
async function installed(after: Fetch, base = "") {
  let network = online;
  const worker = startWorker((url) => network(url), { base });
  await worker.run("install");
  await worker.run("activate");
  network = after;
  worker.fetchMock.mockClear();
  return worker;
}

describe("offline worker", () => {
  it("opens any app path offline from the saved shell", async () => {
    const worker = await installed(offline);
    for (const target of ["/", "/n/some-id", "/settings/account"]) {
      expect(await (await worker.request(target, "navigate"))?.text()).toBe("shell");
    }
  });

  it("serves a saved asset without the network", async () => {
    const worker = await installed(offline);
    expect(await (await worker.request("/_next/static/app.js"))?.text()).toBe("script");
    expect(worker.fetchMock).not.toHaveBeenCalled();
  });

  it("prefers the server's page while it answers", async () => {
    const worker = await installed(async () => new Response("newer", HTML));
    expect(await (await worker.request("/", "navigate"))?.text()).toBe("newer");
  });

  it("opens the saved shell when a proxy reports the server down", async () => {
    const worker = await installed(async () => new Response("bad gateway", { status: 502 }));
    expect(await (await worker.request("/", "navigate"))?.text()).toBe("shell");
  });

  it("opens the saved shell when the network hangs", async () => {
    const worker = await installed(() => new Promise<Response>(() => {}));
    vi.useFakeTimers();
    try {
      const answer = worker.request("/", "navigate");
      await vi.advanceTimersByTimeAsync(10_000);
      expect(await (await answer)?.text()).toBe("shell");
    } finally {
      vi.useRealTimers();
    }
  });

  it("never touches the API, writes, or other origins", async () => {
    const worker = await installed(offline);
    expect(await worker.request("/api/notes")).toBeNull();
    expect(await worker.request("/api/auth/sso/start", "navigate")).toBeNull();
    expect(await worker.request("/", "cors", "POST")).toBeNull();
    expect(await worker.request("https://elsewhere.test/_next/static/app.js")).toBeNull();
  });

  it("keeps a font for offline once it was used", async () => {
    let up = true;
    const worker = startWorker((url) => (up ? online(url) : offline(url)));
    await worker.run("install");
    const font = "/fonts/Lora/Lora-Regular.ttf";
    // Answered with the app page, so not worth keeping.
    await worker.request(font);
    const served = startWorker(async () => new Response("font", { headers: { "content-type": "font/ttf" } }), { caches: worker.caches });
    await (await served.request(font))?.text();
    await Promise.resolve();
    up = false;
    expect(await (await worker.request(font))?.text()).toBe("font");
  });

  it("refuses to install when the server answers an asset with the app page", async () => {
    const worker = startWorker(async () => new Response("shell", HTML));
    await expect(worker.run("install")).rejects.toThrow();
  });

  it("drops the previous build's files, and only its own", async () => {
    const caches = fakeCaches();
    await startWorker(online, { version: "old", caches }).run("install");
    await caches.open("someone-elses");
    const next = startWorker(online, { version: "new", caches });
    await next.run("install");
    await next.run("activate");
    expect([...caches.stores.keys()].sort()).toEqual(["skippy-shell-new", "someone-elses"]);
  });

  it("works under a base path", async () => {
    const worker = await installed(offline, "/web");
    expect(await (await worker.request("/web/n/1", "navigate"))?.text()).toBe("shell");
    expect(await (await worker.request("/web/_next/static/app.js"))?.text()).toBe("script");
  });
});
