// How the sign-in screen reads a server address (`util/server_address.dart`).

const SCHEME = /^[a-z][a-z0-9+.-]*:\/\//i;
const TRAILING_SLASHES = /\/+$/;
/** A lone word, with no dot, scheme or port to say it is a machine's name. */
const LONE_WORD = /^[^.:/?#]+(?:[/?#]|$)/;
const LOCALHOST = /^localhost(?:[/?#]|$)/i;
const DOMAIN = /^[a-z0-9_](?:[a-z0-9_-]*[a-z0-9_])?(?:\.[a-z0-9_](?:[a-z0-9_-]*[a-z0-9_])?)*$/;
const ENDS_IN_NUMBER = /(?:^|\.)\d+$/;

/** The address without its scheme or trailing slashes, for display. */
export function displayUrl(url: string): string {
  return url.replace(/^https?:\/\//, "").replace(TRAILING_SLASHES, "");
}

/**
 * The addresses to try for [input], best first, or none when it is not
 * http(s), a domain or IP address, and optionally a port. Query and fragment are dropped. With a path, the bare origin
 * comes first (a link to a page on the server, such as a shared note), then
 * the path as given (a server under a sub-path). With no scheme, https comes
 * before http, which a server on a home network often only speaks:
 *
 *   notes.example.com/s/8f2a?x=1  ->  https://notes.example.com
 *                                     https://notes.example.com/s/8f2a
 *                                     http://notes.example.com
 *                                     http://notes.example.com/s/8f2a
 */
export function serverCandidates(input: string): string[] {
  const trimmed = input.trim();
  if (trimmed === "") {
    return [];
  }

  if (SCHEME.test(trimmed)) {
    return addressesOf(trimmed);
  }
  if (LONE_WORD.test(trimmed) && !LOCALHOST.test(trimmed)) {
    return [];
  }
  const secure = addressesOf(`https://${trimmed}`);
  return secure.length === 0 ? [] : [...secure, ...addressesOf(`http://${trimmed}`)];
}

/** The origin of [url], then its path when it has one. */
function addressesOf(url: string): string[] {
  let parsed: URL;
  try {
    parsed = new URL(url);
  } catch {
    return [];
  }
  if ((parsed.protocol !== "http:" && parsed.protocol !== "https:") || parsed.username !== "" || !isHost(parsed.hostname, url)) {
    return [];
  }

  const path = parsed.pathname.replace(TRAILING_SLASHES, "");
  return path === "" ? [parsed.origin] : [parsed.origin, `${parsed.origin}${path}`];
}

/** Whether [hostname], read from [url], is a domain, a machine's name or an IP address. */
function isHost(hostname: string, url: string): boolean {
  if (hostname.startsWith("[")) {
    return true;
  }
  // URL completes "1.2.3" to 1.2.0.3; only an address typed in full counts.
  return DOMAIN.test(hostname) && (!ENDS_IN_NUMBER.test(hostname) || url.includes(hostname));
}
