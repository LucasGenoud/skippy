// What answers at an address someone typed on the sign-in screen.

import { NetworkError } from "@/lib/api/errors";
import { HttpApi } from "@/lib/api/http-api";
import { TimeoutError } from "@/lib/util/network-error";

/**
 * "skippy" answered as one. "closed" answers, but not to this page: a server
 * with a PUBLIC_URL only takes requests from its own site, and the browser
 * hides the rest, so all that is known is that something is there.
 */
export type ProbeAnswer = "skippy" | "closed";

/** Asks the server at [url] what it is; rejects when nothing answers, or something else does. */
export type ServerProbe = (url: string) => Promise<ProbeAnswer>;

const OPAQUE_PROBE_TIMEOUT_MS = 3_000;

export const probeServer: ServerProbe = async (url) => {
  try {
    await new HttpApi({ baseUrl: url }).checkConnection();
    return "skippy";
  } catch (error) {
    const refusedByBrowser = error instanceof NetworkError && !(error.failure instanceof TimeoutError);
    if (!refusedByBrowser) {
      throw error;
    }
    // The browser gives the same error for a server that is down and one that
    // is closed to this page. An unreadable request only fails for the first.
    await fetch(`${url}/api/health`, { mode: "no-cors", signal: AbortSignal.timeout(OPAQUE_PROBE_TIMEOUT_MS) });
    return "closed";
  }
};

export interface FoundServer {
  readonly url: string;
  readonly answer: ProbeAnswer;
}

/** The first of [candidates] that answers as Skippy, else the first closed to this page, else null. */
export async function findServer(candidates: readonly string[], probe: ServerProbe): Promise<FoundServer | null> {
  let closed: FoundServer | null = null;
  for (const url of candidates) {
    try {
      const answer = await probe(url);
      if (answer === "skippy") {
        return { url, answer };
      }
      closed ??= { url, answer };
    } catch {
      continue;
    }
  }
  return closed;
}
