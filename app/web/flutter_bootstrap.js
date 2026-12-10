{{flutter_js}}
{{flutter_build_config}}

// Flutter only hands the wasm build to Chromium by default, so Safari and
// every iOS browser ran the dart2js + CanvasKit build: single-threaded,
// rasterizing on the main thread, measured 2-5x slower per frame. Firefox
// was held back once for broken text layout under skwasm; Firefox 160 and
// Zen 1.23 render it correctly. A browser without WasmGC still falls back to
// the JS build.
_flutter.loader.load({
  config: {
    wasmAllowList: { blink: true, webkit: true, gecko: true },
  },
});

// Opens the app without a connection (sw.js). The first visit loads its files
// before the worker runs, so it is told which ones to save.
if ("serviceWorker" in navigator) {
  window.addEventListener("load", async () => {
    try {
      await navigator.serviceWorker.register("sw.js", { updateViaCache: "none" });
      const { active } = await navigator.serviceWorker.ready;
      active.postMessage(performance.getEntriesByType("resource").map((entry) => entry.name));
    } catch {
      // Without it the app only needs a connection to open.
    }
  });
}
