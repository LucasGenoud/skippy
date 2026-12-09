import { describe, expect, it, vi } from "vitest";
import { FakeApi } from "@/tests/fake-api";
import { AvatarCache } from "./avatar-cache";

// Ported from the behaviour of `state/avatar_cache.dart`: one fetch per user
// and version, one URL per picture for the session.

function cacheWith(api: FakeApi): { cache: AvatarCache; revoked: string[] } {
  let next = 0;
  const revoked: string[] = [];
  const cache = new AvatarCache(api, { create: () => `blob:${++next}`, revoke: (url) => revoked.push(url) });
  return { cache, revoked };
}

describe("avatar cache", () => {
  it("fetches a picture once per version and tells listeners when it arrives", async () => {
    const api = new FakeApi();
    api.avatars.set("u-ada", new Blob([new Uint8Array([1])], { type: "image/png" }));
    const { cache, revoked } = cacheWith(api);
    const heard = vi.fn();
    cache.subscribe(heard);

    expect(cache.url("u-ada", 1)).toBeUndefined();
    expect(cache.url("u-ada", 1)).toBeUndefined();
    await vi.waitFor(() => expect(heard).toHaveBeenCalled());
    expect(cache.url("u-ada", 1)).toBe("blob:1");
    expect(api.log.filter((l) => l === "fetchAvatar")).toHaveLength(1);

    // A new version is a new picture.
    cache.url("u-ada", 2);
    await vi.waitFor(() => expect(cache.url("u-ada", 2)).toBe("blob:2"));
    cache.dispose();
    expect(revoked).toEqual(["blob:1", "blob:2"]);
  });

  it("answers null for no picture, and asks again after a failure", async () => {
    const api = new FakeApi();
    const { cache } = cacheWith(api);
    cache.url("u-none", 1);
    await vi.waitFor(() => expect(cache.url("u-none", 1)).toBeNull());

    api.failWith = new TypeError("Failed to fetch");
    cache.url("u-off", 1);
    await vi.waitFor(() => expect(api.log.filter((l) => l === "fetchAvatar").length).toBeGreaterThanOrEqual(2));
    await Promise.resolve();
    api.failWith = null;
    api.avatars.set("u-off", new Blob([new Uint8Array([1])]));
    await vi.waitFor(() => expect(cache.url("u-off", 1)).toMatch(/^blob:/));
  });
});
