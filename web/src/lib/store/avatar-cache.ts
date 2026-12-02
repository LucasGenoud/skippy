import type { Api } from "@/lib/api/client";

// Session-scoped profile pictures, fetched once per user and version. Ported
// from `state/avatar_cache.dart`. The version is part of the key, so a
// replaced picture is fetched again and an unchanged one never is. Each
// picture is one object URL for the whole session, so an `<img>` showing it
// never reloads or fades in again on a re-render. The request carries the
// session token, which a plain `<img src>` could not.

type Entry = { readonly state: "loading" } | { readonly state: "done"; readonly url: string | null };

const key = (userId: string, version: number): string => `${userId}@${version}`;

export class AvatarCache {
  private readonly entries = new Map<string, Entry>();
  private readonly listeners = new Set<() => void>();
  private disposed = false;

  constructor(
    private readonly api: Api,
    private readonly objectUrls: { create(blob: Blob): string; revoke(url: string): void } = {
      create: (blob) => URL.createObjectURL(blob),
      revoke: (url) => URL.revokeObjectURL(url),
    },
  ) {}

  subscribe = (listener: () => void): (() => void) => {
    this.listeners.add(listener);
    return () => {
      this.listeners.delete(listener);
    };
  };

  /**
   * [userId]'s picture at [version] as a loadable URL: undefined while it is
   * unknown (and starts fetching it), null when there is none to show.
   */
  url(userId: string, version: number): string | null | undefined {
    const k = key(userId, version);
    const entry = this.entries.get(k);
    if (entry?.state === "done") {
      return entry.url;
    }
    if (!entry) {
      this.fetch(userId, version);
    }
    return undefined;
  }

  private fetch(userId: string, version: number): void {
    const k = key(userId, version);
    this.entries.set(k, { state: "loading" });
    this.api.fetchAvatar(userId, version).then(
      (blob) => {
        if (this.disposed) {
          return;
        }
        const url = blob === null || blob.size === 0 ? null : this.objectUrls.create(blob);
        this.entries.set(k, { state: "done", url });
        this.emit();
      },
      () => {
        // Offline or refused: the initial stands in, and a later render asks again.
        this.entries.delete(k);
      },
    );
  }

  private emit(): void {
    for (const listener of this.listeners) {
      listener();
    }
  }

  dispose(): void {
    this.disposed = true;
    for (const entry of this.entries.values()) {
      if (entry.state === "done" && entry.url !== null) {
        this.objectUrls.revoke(entry.url);
      }
    }
    this.entries.clear();
    this.listeners.clear();
  }
}
