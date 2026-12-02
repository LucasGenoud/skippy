// Plain-language explanation of a request that never reached the server's
// application layer. Ported from `util/network_error.dart`; the browser
// reports most failures as a TypeError("Failed to fetch"), which lands in the
// browser-specific branch.

import { L10n } from "@/lib/i18n";

function hostOf(baseUrl: string): string {
  try {
    const url = new URL(baseUrl);
    if (!url.hostname) {
      return baseUrl || L10n.current.theServer;
    }
    return url.port ? `${url.hostname}:${url.port}` : url.hostname;
  } catch {
    return baseUrl || L10n.current.theServer;
  }
}

/** Marks a request that ran out of time (see the API transport). */
export class TimeoutError extends Error {
  constructor(message = "request timeout") {
    super(message);
    this.name = "TimeoutError";
  }
}

export function describeConnectionFailure(error: unknown, baseUrl: string): string {
  const host = hostOf(baseUrl);
  const l10n = L10n.current;
  const text = (error instanceof Error ? `${error.name}: ${error.message}` : String(error)).toLowerCase();
  const mentions = (needle: string): boolean => text.includes(needle);

  if (error instanceof TimeoutError || mentions("timeout") || mentions("aborterror")) {
    return l10n.netTimeout(host);
  }
  if (
    mentions("failed host lookup") ||
    mentions("nodename nor servname") ||
    mentions("name or service not known") ||
    mentions("no address associated")
  ) {
    return l10n.netLookup(host);
  }
  if (mentions("connection refused")) {
    return l10n.netRefused(host);
  }
  if (mentions("handshake") || mentions("certificate") || (mentions("tls") && mentions("error"))) {
    return l10n.netTls(host);
  }
  if (
    mentions("network is unreachable") ||
    mentions("no route to host") ||
    mentions("connection reset") ||
    mentions("connection closed") ||
    mentions("connection failed")
  ) {
    return l10n.netUnreachable(host);
  }
  // The browser reports a blocked or failed fetch identically whether the
  // server is down, the certificate is untrusted, or CORS refused it.
  if (mentions("xmlhttprequest") || mentions("failed to fetch") || mentions("networkerror") || mentions("load failed")) {
    return l10n.netBrowser(host);
  }
  if (mentions("invalid url") || mentions("formatexception")) {
    return l10n.netBadAddress;
  }
  return l10n.netGeneric(host);
}
