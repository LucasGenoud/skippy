// What prompts the notes store to talk to the server on its own: a debounced
// WebSocket change nudge, the browser's online event, and a periodic health
// probe. The store decides what each one means.

type Timer = ReturnType<typeof setTimeout>;

export interface SyncTriggerHandlers {
  /** Subscribes to the server's change nudges; returns the unsubscribe. */
  readonly subscribe: (onEvent: () => void) => () => void;
  /** A burst of nudges settled. */
  readonly onRemoteChange: () => void;
  /** The browser reports the network is back. */
  readonly onOnline: () => void;
  /** Time to check the server's health. */
  readonly probe: () => void;
}

export class SyncTriggers {
  private unsubscribeEvents: (() => void) | null = null;
  private removeOnlineListener: (() => void) | null = null;
  private probeInterval: ReturnType<typeof setInterval> | null = null;
  private eventDebounce: Timer | null = null;

  constructor(
    private readonly handlers: SyncTriggerHandlers,
    private readonly options: { readonly debounceMs: number; readonly probeIntervalMs: number },
  ) {}

  /** (Re)starts every trigger and probes once right away. */
  start(): void {
    this.stop();
    this.unsubscribeEvents = this.handlers.subscribe(() => {
      if (this.eventDebounce !== null) {
        clearTimeout(this.eventDebounce);
      }
      this.eventDebounce = setTimeout(() => {
        this.eventDebounce = null;
        this.handlers.onRemoteChange();
      }, this.options.debounceMs);
    });
    if (typeof window !== "undefined") {
      const onOnline = (): void => this.handlers.onOnline();
      window.addEventListener("online", onOnline);
      this.removeOnlineListener = () => window.removeEventListener("online", onOnline);
    }
    this.probeInterval = setInterval(() => this.handlers.probe(), this.options.probeIntervalMs);
    this.handlers.probe();
  }

  stop(): void {
    this.unsubscribeEvents?.();
    this.unsubscribeEvents = null;
    this.removeOnlineListener?.();
    this.removeOnlineListener = null;
    if (this.probeInterval !== null) {
      clearInterval(this.probeInterval);
      this.probeInterval = null;
    }
    if (this.eventDebounce !== null) {
      clearTimeout(this.eventDebounce);
      this.eventDebounce = null;
    }
  }
}
