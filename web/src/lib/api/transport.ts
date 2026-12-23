import { TimeoutError } from "@/lib/util/network-error";
import { AbortedError, ApiError, NetworkError } from "./errors";
import { defaultWebSocketFactory, type WebSocketFactory } from "./sockets";

// What every endpoint shares (`_ApiTransport` in `app/lib/api/`): URLs, the
// session header, timeouts, and turning a response into JSON or an error.

/** Ceiling on any ordinary request. */
const REQUEST_TIMEOUT_MS = 15_000;
/** Ceiling on a request a model answers. */
const AI_REQUEST_TIMEOUT_MS = 90_000;
/** Ceiling on a rewrite, which writes a whole note; the server gives up at ten minutes. */
const REWRITE_TIMEOUT_MS = 11 * 60_000;
/** Ceiling on the reachability probe. */
const PROBE_TIMEOUT_MS = 3_000;
const HTTP_UNAUTHORIZED = 401;
/** A profile-picture fetch reads this as "no picture". */
const HTTP_NOT_FOUND = 404;

type Method = "GET" | "POST" | "PUT" | "PATCH" | "DELETE";

/**
 * How a request authenticates: `session` sends the token and lets a 401 end
 * the session; `revoking` sends it without that (logout); `anonymous` sends none.
 */
type Auth = "session" | "revoking" | "anonymous";

/** Which timeout bounds a request. */
type Deadline = "standard" | "ai" | "rewrite" | "probe" | "none";

interface RequestOptions {
  readonly body?: unknown;
  /** Raw bytes sent as-is with [contentType]. */
  readonly raw?: Blob;
  readonly contentType?: string;
  readonly auth?: Auth;
  readonly deadline?: Deadline;
  readonly signal?: AbortSignal;
  readonly query?: Record<string, string>;
  readonly form?: FormData;
}

const DEADLINES: Record<Deadline, number | null> = {
  standard: REQUEST_TIMEOUT_MS,
  ai: AI_REQUEST_TIMEOUT_MS,
  rewrite: REWRITE_TIMEOUT_MS,
  probe: PROBE_TIMEOUT_MS,
  none: null,
};

export interface TransportOptions {
  readonly baseUrl: string;
  readonly fetch?: typeof fetch;
  readonly webSocketFactory?: WebSocketFactory;
}

function isSuccess(status: number): boolean {
  return status >= 200 && status < 300;
}

export class HttpTransport {
  baseUrl: string;
  /** Session token; set by the auth store after sign-in. */
  token: string | null = null;
  /** Called when the current server rejects the active session. */
  onUnauthorized: (() => void) | null = null;
  readonly webSocketFactory: WebSocketFactory;

  private readonly fetchImpl: typeof fetch;

  constructor(options: TransportOptions) {
    this.baseUrl = options.baseUrl;
    this.fetchImpl = options.fetch ?? ((input, init) => globalThis.fetch(input, init));
    this.webSocketFactory = options.webSocketFactory ?? defaultWebSocketFactory;
  }

  url(path: string, query?: Record<string, string>): string {
    const base = `${this.baseUrl}/api${path}`;
    if (!query) {
      return base;
    }
    const params = new URLSearchParams(query).toString();
    return params ? `${base}?${params}` : base;
  }

  webSocketUrl(path: string): string {
    const http = new URL(this.url(path), typeof window === "undefined" ? undefined : window.location.href);
    if (http.protocol !== "https:" && http.protocol !== "http:") {
      throw new Error("backend URL must use http or https");
    }
    http.protocol = http.protocol === "https:" ? "wss:" : "ws:";
    return http.toString();
  }

  /** Sends one request; resolves to its JSON (null for an empty body), rejects with ApiError, NetworkError or AbortedError. */
  async request(method: Method, path: string, options: RequestOptions = {}): Promise<unknown> {
    const auth = options.auth ?? "session";
    const sentToken = auth === "anonymous" ? null : this.token;
    const sentBase = this.baseUrl;
    const { headers, body } = encodeBody(options, sentToken);

    const controller = new AbortController();
    const limit = DEADLINES[options.deadline ?? "standard"];
    let timedOut = false;
    const timer =
      limit === null
        ? null
        : setTimeout(() => {
            timedOut = true;
            controller.abort();
          }, limit);
    const onCallerAbort = (): void => controller.abort();
    options.signal?.addEventListener("abort", onCallerAbort);

    let response: Response;
    let text: string;
    try {
      if (options.signal?.aborted) {
        throw new AbortedError();
      }
      response = await this.fetchImpl(this.url(path, options.query), { method, headers, body, signal: controller.signal });
      text = await response.text();
    } catch (error) {
      if (error instanceof AbortedError) {
        throw error;
      }
      if (timedOut) {
        throw new NetworkError(new TimeoutError(), sentBase);
      }
      if (options.signal?.aborted) {
        throw new AbortedError();
      }
      throw new NetworkError(error, sentBase);
    } finally {
      if (timer !== null) {
        clearTimeout(timer);
      }
      options.signal?.removeEventListener("abort", onCallerAbort);
    }

    // A 401 ends the session only when it answers the token and server in use.
    if (response.status === HTTP_UNAUTHORIZED && auth === "session" && sentToken !== null && sentToken === this.token && sentBase === this.baseUrl) {
      this.onUnauthorized?.();
    }
    if (!isSuccess(response.status)) {
      throw new ApiError(response.status, text);
    }
    if (!text) {
      return null;
    }
    try {
      return JSON.parse(text) as unknown;
    } catch {
      throw new ApiError(response.status, text);
    }
  }

  get(path: string, options?: RequestOptions): Promise<unknown> {
    return this.request("GET", path, options);
  }

  post(path: string, body?: unknown, options?: RequestOptions): Promise<unknown> {
    return this.request("POST", path, { ...options, body });
  }

  put(path: string, body?: unknown): Promise<unknown> {
    return this.request("PUT", path, { body });
  }

  patch(path: string, body?: unknown): Promise<unknown> {
    return this.request("PATCH", path, { body });
  }

  del(path: string, body?: unknown): Promise<unknown> {
    return this.request("DELETE", path, { body });
  }

  /** A binary GET with the session header; null when the server has nothing there (404). */
  async sessionBlob(path: string, query?: Record<string, string>): Promise<Blob | null> {
    const headers: Record<string, string> = {};
    const sentToken = this.token;
    if (sentToken !== null) {
      headers.authorization = `Bearer ${sentToken}`;
    }
    let response: Response;
    try {
      response = await this.fetchImpl(this.url(path, query), { headers });
    } catch (error) {
      throw new NetworkError(error, this.baseUrl);
    }
    if (response.status === HTTP_NOT_FOUND) {
      return null;
    }
    if (response.status === HTTP_UNAUTHORIZED && sentToken !== null && sentToken === this.token) {
      this.onUnauthorized?.();
    }
    if (!isSuccess(response.status)) {
      throw new ApiError(response.status, await response.text());
    }
    return response.blob();
  }

  /** The bytes at an absolute [url] without a session header (a signed URL is its own capability). */
  async bytes(url: string, timeoutMs: number): Promise<Uint8Array> {
    const controller = new AbortController();
    let timedOut = false;
    const timer = setTimeout(() => {
      timedOut = true;
      controller.abort();
    }, timeoutMs);
    try {
      const response = await this.fetchImpl(url, { signal: controller.signal });
      if (!isSuccess(response.status)) {
        throw new ApiError(response.status, await response.text());
      }
      return new Uint8Array(await response.arrayBuffer());
    } catch (error) {
      if (error instanceof ApiError) {
        throw error;
      }
      throw new NetworkError(timedOut ? new TimeoutError() : error, this.baseUrl);
    } finally {
      clearTimeout(timer);
    }
  }
}

/**
 * A kept-alive response starts before its outcome is known, so a failure
 * arrives under a 200 with its status in the body: `{"error": …, "status": 502}`.
 */
export function throwLateError(data: unknown): void {
  if (data === null || typeof data !== "object") {
    return;
  }
  const { error, status } = data as Record<string, unknown>;
  if (typeof error === "string" && typeof status === "number") {
    throw new ApiError(status, JSON.stringify({ error }));
  }
}

function encodeBody(options: RequestOptions, token: string | null): { headers: Record<string, string>; body: BodyInit | undefined } {
  const headers: Record<string, string> = {};
  let body: BodyInit | undefined;
  if (options.form) {
    body = options.form;
  } else if (options.raw) {
    headers["content-type"] = options.contentType ?? "application/octet-stream";
    body = options.raw;
  } else if (options.body !== undefined) {
    headers["content-type"] = "application/json";
    body = JSON.stringify(options.body);
  }
  if (token !== null) {
    headers.authorization = `Bearer ${token}`;
  }
  return { headers, body };
}
