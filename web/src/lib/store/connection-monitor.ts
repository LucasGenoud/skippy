// Whether the server is reachable, and whether the UI should say it is not.
// A failure marks the connection down at once, but "offline" is only shown
// once the outage outlasts a grace period, so a blip never flashes a banner.

type Timer = ReturnType<typeof setTimeout>;

export class ConnectionMonitor {
  private down = false;
  private connectedOnce = false;
  private offlineShown = false;
  private confirmTimer: Timer | null = null;

  /** [onOfflineShown] runs when the grace period ends with the connection still down. */
  constructor(
    private readonly graceMs: number,
    private readonly onOfflineShown: () => void,
  ) {}

  /** The last request failed for want of a connection. */
  get isDown(): boolean {
    return this.down;
  }

  /** Some request has reached the server since this store started. */
  get hasConnected(): boolean {
    return this.connectedOnce;
  }

  /** The outage has lasted past the grace period. */
  get offline(): boolean {
    return this.offlineShown;
  }

  markDown(): void {
    if (this.down) {
      return;
    }
    this.down = true;
    this.clearConfirm();
    this.confirmTimer = setTimeout(() => {
      this.confirmTimer = null;
      if (!this.down || this.offlineShown) {
        return;
      }
      this.offlineShown = true;
      this.onOfflineShown();
    }, this.graceMs);
  }

  /** A request got through. Returns whether that changed anything the UI shows. */
  markUp(): boolean {
    this.clearConfirm();
    const changed = this.down || !this.connectedOnce || this.offlineShown;
    this.down = false;
    this.connectedOnce = true;
    this.offlineShown = false;
    return changed;
  }

  /** The tab came back: forget the verdict until the next request answers. Returns whether "offline" was shown. */
  resume(): boolean {
    this.clearConfirm();
    this.down = false;
    const wasShown = this.offlineShown;
    this.offlineShown = false;
    return wasShown;
  }

  dispose(): void {
    this.clearConfirm();
  }

  private clearConfirm(): void {
    if (this.confirmTimer !== null) {
      clearTimeout(this.confirmTimer);
      this.confirmTimer = null;
    }
  }
}
