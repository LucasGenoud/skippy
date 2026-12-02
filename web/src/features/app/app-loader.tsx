"use client";

import dynamic from "next/dynamic";
import { startupLocale, switchLocale } from "@/lib/i18n";

// The app renders on the client only: the static export has one HTML entry,
// and every store reads browser storage. Nothing renders on the server, so
// there is nothing to mismatch on hydration. The language shown last is
// loaded beside the app, so a French interface never flashes English first.
export const AppLoader = dynamic(
  () => Promise.all([import("./app"), switchLocale(startupLocale())]).then(([m]) => m.App),
  { ssr: false },
);
