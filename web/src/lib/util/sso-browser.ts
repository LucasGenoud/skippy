// The browser half of single sign-on, ported from `util/sso_browser_web.dart`
// and the PKCE helpers in `state/auth_store.dart`. The page leaves for the
// provider (through the server's `/api/auth/sso/start`) and is loaded again
// at `/sso?sso_code=...` (or `?sso_error=...`), which the server's static
// fallback answers with `index.html`.

/** The app path the server sends a web sign-in back to. */
import { BASE_PATH } from "./base-path";
export const SSO_RETURN_PATH = "/sso";

/** Bytes of randomness in a PKCE verifier (43 base64url characters). */
const VERIFIER_BYTES = 32;

/** Where the server should send the result. */
export function ssoReturnTo(): string {
  return `${window.location.origin}${BASE_PATH}${SSO_RETURN_PATH}`;
}

/** Leave for the provider. The page is reloaded at [ssoReturnTo] afterwards. */
export function leaveForSso(start: string): void {
  window.location.assign(start);
}

/**
 * The sign-in result this page was loaded with, if any. Taken once: the
 * address bar is put back to `/` so a reload or a bookmark does not replay a
 * spent code. Call before anything reads the route.
 */
export function takeSsoReturn(): URL | null {
  if (typeof window === "undefined" || window.location.pathname !== `${BASE_PATH}${SSO_RETURN_PATH}`) {
    return null;
  }
  const here = new URL(window.location.href);
  window.history.replaceState(window.history.state, "", "/");
  return here;
}

function base64Url(bytes: Uint8Array): string {
  let binary = "";
  for (const b of bytes) {
    binary += String.fromCharCode(b);
  }
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

/** A fresh PKCE code verifier. */
export function pkceVerifier(): string {
  const bytes = new Uint8Array(VERIFIER_BYTES);
  crypto.getRandomValues(bytes);
  return base64Url(bytes);
}

/** The S256 challenge for [verifier]. */
export async function pkceChallenge(verifier: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(verifier));
  return base64Url(new Uint8Array(digest));
}
