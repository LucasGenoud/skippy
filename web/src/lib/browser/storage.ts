// localStorage, tolerating a browser that refuses it (a private window,
// blocked site data, no window at all during a static build).

function localStore(): Storage | null {
  try {
    return typeof window === "undefined" ? null : window.localStorage;
  } catch {
    return null;
  }
}

/** The value stored under [key]; null when absent or storage is unavailable. */
export function readStored(key: string): string | null {
  try {
    return localStore()?.getItem(key) ?? null;
  } catch {
    return null;
  }
}

/** Stores [value] under [key], or removes it for null. Best effort. */
export function writeStored(key: string, value: string | null): void {
  try {
    const store = localStore();
    if (value === null) {
      store?.removeItem(key);
    } else {
      store?.setItem(key, value);
    }
  } catch {
    // Storage blocked or full: the value lives only as long as the page.
  }
}

/** Synchronous key/value storage (localStorage in the app, a map in tests). */
export interface PreferenceStorage {
  getItem(key: string): string | null;
  setItem(key: string, value: string): void;
  removeItem(key: string): void;
}

/** localStorage backed by memory, so a refused write still holds for this session. */
export function browserPreferences(): PreferenceStorage {
  const memory = new Map<string, string>();
  return {
    getItem: (key) => readStored(key) ?? memory.get(key) ?? null,
    setItem: (key, value) => {
      memory.set(key, value);
      writeStored(key, value);
    },
    removeItem: (key) => {
      memory.delete(key);
      writeStored(key, null);
    },
  };
}
