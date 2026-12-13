"use client";

import { CloudOff, RefreshCw } from "@/lib/theme/material-icons";
import { cn } from "cn";
import { AutoHeight } from "@/components/common/auto-height";
import { AnimatePresence, motion, useReducedMotion } from "motion/react";
import { TRANSITION, transitionFor } from "@/lib/theme/motion";
import { Button } from "@/components/ui/button";
import { useT } from "@/lib/i18n";
import { displayUrl } from "./server-url";

// The server the form signs in to (`_ServerStatusRow`), above it, so the
// choice that decides what the form offers reads first. Turns into a banner
// with a way out when the server does not answer.

/** Whether the active server answered the login screen's capabilities probe. */
export type Reachability = "checking" | "reachable" | "unreachable";

interface ServerStatusProps {
  url: string;
  reachability: Reachability;
  busy: boolean;
  onChange(): void;
  onRetry(): void;
}

export function ServerStatus({ url, reachability, busy, onChange, onRetry }: ServerStatusProps) {
  const t = useT();
  const host = displayUrl(url);
  const unreachable = reachability === "unreachable";
  const transition = transitionFor(TRANSITION.fast, useReducedMotion());
  return (
    <AutoHeight inset>
      <AnimatePresence mode="wait" initial={false}>
        <motion.div key={String(unreachable)} initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }} transition={transition}>
          {unreachable ? (
            <div role="alert" className="flex w-full flex-col gap-2 rounded-md bg-error-container p-3 text-on-error-container">
              <div className="flex items-start gap-2">
                <CloudOff aria-hidden className="mt-px size-[18px] shrink-0" />
                <div className="flex min-w-0 flex-col gap-0.5">
                  <span className="text-sm font-semibold">{t.serverCantReach(host)}</span>
                  <span className="text-xs">{t.serverCantReachHint}</span>
                </div>
              </div>
              <div className="flex flex-wrap justify-end gap-1">
                <Button
                  type="button"
                  variant="ghost"
                  size="sm"
                  className="text-on-error-container hover:bg-on-error-container/10"
                  disabled={busy}
                  onClick={onRetry}
                >
                  <RefreshCw aria-hidden />
                  {t.retry}
                </Button>
                <Button
                  type="button"
                  variant="ghost"
                  size="sm"
                  className="text-on-error-container hover:bg-on-error-container/10"
                  disabled={busy}
                  onClick={onChange}
                >
                  {t.serverChangeServer}
                </Button>
              </div>
            </div>
          ) : (
            <div className="flex w-full items-center gap-3 rounded-md border border-outline-variant py-2 pr-1 pl-3">
              <span
                aria-hidden
                className={cn(
                  "size-2 shrink-0 rounded-full transition-colors duration-200 ease-standard",
                  reachability === "reachable" ? "bg-primary" : "bg-outline-variant",
                )}
              />
              <div className="flex min-w-0 flex-1 flex-col">
                <span className="text-xs text-on-surface-variant">{t.serverSigningInTo}</span>
                <span className="truncate text-sm font-semibold text-on-surface">{host}</span>
              </div>
              <Button type="button" variant="ghost" size="sm" className="text-primary" disabled={busy} onClick={onChange}>
                {t.serverChange}
              </Button>
            </div>
          )}
        </motion.div>
      </AnimatePresence>
    </AutoHeight>
  );
}
