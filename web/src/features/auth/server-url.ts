// How the sign-in screen reads a server address (`util/server_address.dart`).

const SCHEME = /^[a-z][a-z0-9+.-]*:\/\//i;
const TRAILING_SLASHES = /\/+$/;

/** The address without its scheme or trailing slashes, for display. */
export function displayUrl(url: string): string {
  return url.replace(/^https?:\/\//, "").replace(TRAILING_SLASHES, "");
}

/**
 * The addresses to try for [input], best first, or none when it is not a web
 * address. Query and fragment are dropped. With a path, the bare origin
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
  if ((parsed.protocol !== "http:" && parsed.protocol !== "https:") || parsed.hostname === "") {
    return [];
  }

  const path = parsed.pathname.replace(TRAILING_SLASHES, "");
  return path === "" ? [parsed.origin] : [parsed.origin, `${parsed.origin}${path}`];
}
