"use client";

import { useEffect } from "react";
import { BASE_PATH } from "@/lib/util/base-path";

/**
 * Registers the service worker that opens the app without a connection.
 * Browsers only offer one over HTTPS or on localhost; `next dev` has none.
 */
export function OfflineWorker() {
  useEffect(() => {
    if (process.env.NODE_ENV !== "production" || !("serviceWorker" in navigator)) {
      return;
    }
    // Best effort: without it the app only needs a connection to open.
    navigator.serviceWorker.register(`${BASE_PATH}/sw.js`, { updateViaCache: "none" }).catch(() => {});
  }, []);
  return null;
}
