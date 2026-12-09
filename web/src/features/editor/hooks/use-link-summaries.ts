"use client";

import { useEffect, useRef, useState } from "react";
import { CircleAlert, Sparkles } from "@/lib/theme/material-icons";
import { showAppSnack } from "@/components/common/snack";
import { AbortedError } from "@/lib/api/errors";
import { useT } from "@/lib/i18n";
import { useApi, useSettingsController } from "@/lib/store";

export interface LinkSummaries {
  /** URLs being summarized now. */
  readonly running: ReadonlySet<string>;
  start(url: string): void;
  stop(url: string): void;
}

/**
 * Summaries of linked pages, appended to the note's text as they arrive.
 * [append] writes the summary into the body; each URL runs at most once at a
 * time, and closing the editor cancels what is still running.
 */
export function useLinkSummaries(noteId: string, append: (summary: string) => void): LinkSummaries {
  const t = useT();
  const api = useApi();
  const settings = useSettingsController();
  const aborts = useRef(new Map<string, AbortController>());
  const [running, setRunning] = useState<ReadonlySet<string>>(() => new Set());

  useEffect(() => {
    const current = aborts.current;
    return () => current.forEach((a) => a.abort());
  }, []);

  const publish = (): void => setRunning(new Set(aborts.current.keys()));

  const summarize = async (url: string): Promise<void> => {
    if (aborts.current.has(url)) {
      return;
    }
    const abort = new AbortController();
    aborts.current.set(url, abort);
    publish();
    try {
      const summary = (await api.summarizeUrl(url, { noteId, length: settings.state.linkSummaryLength, signal: abort.signal })).trim();
      if (abort.signal.aborted || summary === "") {
        return;
      }
      append(summary);
      showAppSnack(t.pageSummaryAdded, { icon: Sparkles });
    } catch (error) {
      if (!abort.signal.aborted && !(error instanceof AbortedError)) {
        showAppSnack(t.pageSummaryFailed, { icon: CircleAlert, kind: "danger" });
      }
    } finally {
      if (aborts.current.get(url) === abort) {
        aborts.current.delete(url);
      }
      publish();
    }
  };

  return {
    running,
    start: (url) => void summarize(url),
    stop: (url) => {
      const abort = aborts.current.get(url);
      if (!abort) {
        return;
      }
      aborts.current.delete(url);
      abort.abort();
      publish();
    },
  };
}
