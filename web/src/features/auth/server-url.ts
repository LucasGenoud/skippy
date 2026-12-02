import { normalizeBaseUrl } from "@/lib/api/base-url";
import { L10n } from "@/lib/i18n";

// The server picker's rules: how an address reads, and which addresses can be
// saved at all.

/** The address without its scheme or trailing slashes, for display. */
export function displayUrl(url: string): string {
  return url.replace(/^https?:\/\//, "").replace(/\/+$/, "");
}

export type ServerUrlCheck = { readonly ok: true; readonly url: string } | { readonly ok: false; readonly error: string };

/**
 * [input] as a server address to save, or why it is not one. Only http(s)
 * origins with a host are accepted; a path is kept, for a server under a
 * sub-path.
 */
export function checkServerUrl(input: string): ServerUrlCheck {
  const t = L10n.current;
  const value = normalizeBaseUrl(input);
  if (value === "") {
    return { ok: false, error: t.serverUrlEmpty };
  }
  if (!/^https?:\/\//i.test(value)) {
    return { ok: false, error: t.serverUrlScheme };
  }

  let parsed: URL;
  try {
    parsed = new URL(value);
  } catch {
    return { ok: false, error: t.serverUrlInvalid };
  }
  if (parsed.hostname === "") {
    return { ok: false, error: t.serverUrlInvalid };
  }
  if (parsed.search !== "" || parsed.hash !== "") {
    return { ok: false, error: t.serverUrlNoQuery };
  }
  return { ok: true, url: normalizeBaseUrl(`${parsed.protocol}//${parsed.host}${parsed.pathname}`) };
}
