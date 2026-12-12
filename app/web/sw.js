// Lets the app open without a connection. Flutter's files keep their names
// from one build to the next, so the server's copy always wins; the saved one
// answers when the server does not. /api is never touched: notes have their
// own offline cache. The Next.js client has its own worker at the same path
// (web/service-worker/worker.js), so switching clients replaces this one.
"use strict";

const CACHE_PREFIX = "skippy-";
const CACHE = `${CACHE_PREFIX}flutter`;
const SHELL = new URL("./", self.location.href).href;
const NETWORK_TIMEOUT_MS = 4000;
const SERVER_ERROR = 500;
// Where Flutter loads its renderer and fallback fonts from.
const ASSET_ORIGINS = [self.location.origin, "https://www.gstatic.com", "https://fonts.gstatic.com"];

function isAsset(url) {
  const isApi = url.pathname.startsWith("/api/") || url.href.startsWith(`${SHELL}api/`);
  return ASSET_ORIGINS.includes(url.origin) && !isApi;
}

/** Whether [response] is worth saving: a missing file is answered with the app page. */
function isSavable(response, isPage) {
  const isHtml = (response.headers.get("content-type") ?? "").includes("text/html");
  return response.ok && !response.redirected && isHtml === isPage;
}

/** Saves what the page loaded before this worker was running. */
async function saveLoaded(urls) {
  const cache = await caches.open(CACHE);
  const wanted = new Set([SHELL, ...urls].filter((url) => isAsset(new URL(url))));
  await Promise.allSettled(
    [...wanted].map(async (url) => {
      const response = await fetch(url);
      if (isSavable(response, url === SHELL)) {
        await cache.put(url, response);
      }
    }),
  );
}

async function activate() {
  const names = await caches.keys();
  await Promise.all(
    names.filter((name) => name.startsWith(CACHE_PREFIX) && name !== CACHE).map((name) => caches.delete(name)),
  );
  await self.clients.claim();
}

async function answer(event) {
  const { request } = event;
  const isPage = request.mode === "navigate";
  const key = isPage ? SHELL : request.url;
  const cache = await caches.open(CACHE);
  const saved = await cache.match(key);

  const network = fetch(request).then((response) => {
    if (isSavable(response, isPage)) {
      event.waitUntil(cache.put(key, response.clone()));
    }
    return response;
  });
  if (!saved) {
    return network;
  }

  const timeout = new Promise((_, reject) => {
    setTimeout(() => reject(new Error("timeout")), NETWORK_TIMEOUT_MS);
  });
  try {
    const response = await Promise.race([network, timeout]);
    return response.status >= SERVER_ERROR ? saved : response;
  } catch {
    return saved;
  }
}

self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", (event) => event.waitUntil(activate()));
self.addEventListener("message", (event) => event.waitUntil(saveLoaded(event.data)));

self.addEventListener("fetch", (event) => {
  if (event.request.method === "GET" && isAsset(new URL(event.request.url))) {
    event.respondWith(answer(event));
  }
});
