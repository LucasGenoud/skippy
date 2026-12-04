import { navigationCacheKey, notesCacheKey, type KeyValueStore } from "@/lib/state/local-cache";
import {
  EMPTY_CACHE_DOC,
  navigationDocToJson,
  notesCacheDocToJson,
  parseNavigationDoc,
  parseNotesCacheDoc,
  type NavigationCacheDoc,
  type NotesCacheDoc,
} from "@/lib/state/notes-cache-doc";

// The offline snapshot of one account on one server: the notes document and,
// beside it, the navigation record (open workspace, collection choices, last
// view per workspace).

export interface CachedNotes {
  readonly notes: NotesCacheDoc;
  readonly navigation: NavigationCacheDoc;
}

export class NotesCache {
  private readonly key: string;
  private readonly legacyKey: string;
  private readonly navigationKey: string;

  /**
   * [migrateLegacy]: whether an unscoped cache from before server namespaces
   * may be claimed (a restored session only).
   */
  constructor(
    private readonly store: KeyValueStore,
    namespace: string,
    userId: string | null,
    private readonly migrateLegacy: boolean,
  ) {
    this.key = notesCacheKey(namespace, userId);
    this.legacyKey = notesCacheKey("", userId);
    this.navigationKey = navigationCacheKey(this.key);
  }

  /** What the last session left, or null when there is nothing to show. Throws on an unreadable store. */
  async read(): Promise<CachedNotes | null> {
    const namespaced = this.key !== this.legacyKey;
    let doc = await this.store.read(this.key);
    if (doc === null && namespaced && this.migrateLegacy) {
      doc = await this.store.read(this.legacyKey);
      if (doc !== null) {
        await this.store.write(this.key, doc);
        await this.store.clear(this.legacyKey);
      }
    }
    if (doc === null && namespaced && !this.migrateLegacy) {
      // Claim this server's namespace now, so a later restored launch cannot
      // reinterpret another server's pending writes as its own.
      doc = notesCacheDocToJson(EMPTY_CACHE_DOC);
      await this.store.write(this.key, doc);
    }
    if (doc === null) {
      return null;
    }
    const navigation = (await this.store.read(this.navigationKey)) ?? doc;
    return { notes: parseNotesCacheDoc(doc), navigation: parseNavigationDoc(navigation) };
  }

  /** Writes an already-encoded notes document (`encodeNotesCacheDoc`). */
  writeNotes(encoded: string): Promise<void> {
    return this.store.writeEncoded(this.key, encoded);
  }

  writeNavigation(navigation: NavigationCacheDoc): Promise<void> {
    return this.store.write(this.navigationKey, navigationDocToJson(navigation));
  }
}
