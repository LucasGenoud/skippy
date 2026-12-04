import { showAppSnack } from "@/components/common/snack";
import { resolveApiBase } from "@/lib/api/base-url";
import { HttpApi } from "@/lib/api/http-api";
import { IdbKeyValueStore } from "@/lib/state/local-cache";
import { browserPreferences } from "@/lib/browser/storage";
import { AuthStore } from "@/lib/store/auth-store";
import { SessionManager } from "@/lib/store/session-manager";
import { takeSsoReturn } from "@/lib/util/sso-browser";

// The app's long-lived objects, created once on the client (never at module
// scope, never on the server): the API client, the auth store, the offline
// cache, and the manager of the signed-in user's stores.
export interface Runtime {
  readonly api: HttpApi;
  readonly auth: AuthStore;
  readonly sessions: SessionManager;
}

let runtime: Runtime | null = null;

export function getRuntime(): Runtime {
  if (runtime) {
    return runtime;
  }
  const api = new HttpApi({ baseUrl: resolveApiBase() });
  const cache = new IdbKeyValueStore();
  const auth = new AuthStore(api, browserPreferences(), cache);
  const sessions = new SessionManager(auth, api, cache, (message) => void showAppSnack(message));
  // Taken before anything reads the route, so the address bar is cleaned up at once.
  const ssoReturn = takeSsoReturn();
  auth.loadSavedUrls();
  void auth.restore().then(async () => {
    // Back from the identity provider: finish signing in, unless a saved
    // session already did the job.
    if (ssoReturn !== null && auth.state.status === "signedOut") {
      await auth.completeSsoReturn(ssoReturn);
    }
  });
  runtime = { api, auth, sessions };
  return runtime;
}
