// Lets the app open without a connection. `scripts/build-service-worker.mjs`
// fills in the two placeholders and writes the result to out/sw.js.
//
//   page load     server first, the saved shell when it does not answer
//   built files   saved copy first (their names change with their content)
//   /api          never touched: notes have their own offline cache
//
// A new build's worker waits until every tab of the old one has closed, so an
// open tab keeps the files it may still have to load.
"use strict";

const VERSION = "__VERSION__";
const ASSETS = __ASSETS__;
const CACHE_PREFIX = "skippy-";
const CACHE = `${CACHE_PREFIX}shell-${VERSION}`;
const SHELL = new URL("./", self.location.href).href;
const PAGE_TIMEOUT_MS = 4000;
const SERVER_ERROR = 500;

const isHtml = (response) => (response.headers.get("content-type") ?? "").includes("text/html");

/** Saves one file. The server answers a missing one with the app page, which must not be saved as a script. */
async function save(cache, url) {
  const response = await fetch(url, { cache: "reload" });
  const isPage = url === SHELL;
  if (!response.ok || response.redirected || isHtml(response) !== isPage) {
    throw new Error(`Can't save ${url} for offline use`);
  }
  await cache.put(url, response);
}

async function install() {
  const cache = await caches.open(CACHE);
  await Promise.all([SHELL, ...ASSETS.map((file) => new URL(file, SHELL).href)].map((url) => save(cache, url)));
}

async function activate() {
  const names = await caches.keys();
  await Promise.all(names.filter((name) => name.startsWith(CACHE_PREFIX) && name !== CACHE).map((name) => caches.delete(name)));
  await self.clients.claim();
}

/** Rejects once a page load has taken too long, so a dead network does not hold up the saved shell. */
function pageTimeout() {
  return new Promise((_, reject) => {
    setTimeout(() => reject(new Error("timeout")), PAGE_TIMEOUT_MS);
  });
}

async function page(request) {
  const cache = await caches.open(CACHE);
  const saved = await cache.match(SHELL);
  if (!saved) {
    return fetch(request);
  }
  try {
    const response = await Promise.race([fetch(request), pageTimeout()]);
    return response.status >= SERVER_ERROR ? saved : response;
  } catch {
    return saved;
  }
}

async function asset(request, url) {
  const cache = await caches.open(CACHE);
  const saved = await cache.match(url.href);
  if (saved) {
    return saved;
  }
  const response = await fetch(request);
  // The typefaces nobody picked are not saved up front, only once used.
  if (url.href.startsWith(`${SHELL}fonts/`) && response.ok && !isHtml(response)) {
    await cache.put(url.href, response.clone());
  }
  return response;
}

self.addEventListener("install", (event) => event.waitUntil(install()));
self.addEventListener("activate", (event) => event.waitUntil(activate()));

self.addEventListener("fetch", (event) => {
  const { request } = event;
  const url = new URL(request.url);
  const isApi = url.pathname.startsWith("/api/") || url.href.startsWith(`${SHELL}api/`);
  if (request.method !== "GET" || url.origin !== self.location.origin || isApi) {
    return;
  }
  event.respondWith(request.mode === "navigate" ? page(request) : asset(request, url));
});
