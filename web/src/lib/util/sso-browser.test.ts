import { createHash } from "node:crypto";
import { afterEach, describe, expect, it } from "vitest";
import { pkceChallenge, pkceVerifier, takeSsoReturn } from "./sso-browser";

afterEach(() => {
  window.history.replaceState(null, "", "/");
});

describe("single sign-on browser half", () => {
  it("makes a 43-character verifier and its RFC 7636 S256 challenge", async () => {
    expect(pkceVerifier()).toMatch(/^[A-Za-z0-9_-]{43}$/);
    const verifier = pkceVerifier();
    expect(await pkceChallenge(verifier)).toBe(createHash("sha256").update(verifier).digest("base64url"));
  });

  it("takes the result once and puts the address bar back to /", () => {
    window.history.replaceState(null, "", "/sso?sso_code=abc");
    const back = takeSsoReturn();
    expect(back?.searchParams.get("sso_code")).toBe("abc");
    expect(window.location.pathname).toBe("/");
    expect(takeSsoReturn()).toBeNull();
  });
});
