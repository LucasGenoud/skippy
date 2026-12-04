import { ApiError } from "@/lib/api/errors";
import type { PendingOp } from "@/lib/state/pending-operation";
import type { SyncIssue } from "@/lib/state/sync-issue";
import { syncFailureDecision } from "@/lib/state/sync-retry-policy";
import type { JsonObject } from "@/lib/util/json";
import type { ConnectionMonitor } from "./connection-monitor";

// The serial, persisted write queue behind every optimistic mutation. Exactly
// one write is in flight, so a slow one can never land after a newer one. A
// transient failure retries later; a permanent one is dropped into the sync
// issues, kept with the note as it stood so the user can retry or dismiss it.

const DRAIN_POLL_MS = 50;

type Timer = ReturnType<typeof setTimeout>;

export interface SyncQueueHost {
  /** Sends one queued write to the server. */
  run(op: PendingOp): Promise<void>;
  /** The note [id] as JSON now, kept with a refused write. */
  noteSnapshot(id: string): JsonObject | null;
  /** The queue or the issues changed: persist them. */
  persist(): void;
  /** Publish the change; "notify" when the sync indicator may have moved. */
  changed(kind: "notify" | "publish"): void;
  /** A flush finished with nothing left to send. */
  drained(): void;
}

export class SyncQueue {
  private readonly ops: PendingOp[] = [];
  private issues: readonly SyncIssue[] = [];
  private flushing = false;
  private retryTimer: Timer | null = null;
  private disposed = false;

  constructor(
    private readonly host: SyncQueueHost,
    private readonly connection: ConnectionMonitor,
    private readonly queueRetryMs: number,
  ) {}

  get length(): number {
    return this.ops.length;
  }

  get pending(): readonly PendingOp[] {
    return this.ops;
  }

  get syncIssues(): readonly SyncIssue[] {
    return this.issues;
  }

  /** Puts back what the offline cache held. */
  restore(ops: readonly PendingOp[], issues: readonly SyncIssue[]): void {
    this.ops.length = 0;
    this.ops.push(...ops);
    this.issues = [...issues];
  }

  push(op: PendingOp): void {
    this.ops.push(op);
  }

  /** Forgets [issue]; false when it is no longer listed. */
  removeIssue(issue: SyncIssue): boolean {
    if (!this.issues.includes(issue)) {
      return false;
    }
    this.issues = this.issues.filter((i) => i !== issue);
    return true;
  }

  /** A retry (of the queue or of a load) is waiting on its timer. */
  get retryScheduled(): boolean {
    return this.retryTimer !== null;
  }

  /** Runs [action] after [delayMs], replacing any retry already waiting. */
  retryLater(delayMs: number, action: () => void): void {
    this.clearRetry();
    this.retryTimer = setTimeout(() => {
      this.retryTimer = null;
      action();
    }, delayMs);
  }

  clearRetry(): void {
    if (this.retryTimer !== null) {
      clearTimeout(this.retryTimer);
      this.retryTimer = null;
    }
  }

  /** Waits for the queue to empty, giving up while offline or waiting to retry. */
  async drain(): Promise<void> {
    while (!this.disposed && this.ops.length > 0 && !this.connection.isDown) {
      if (this.retryTimer !== null) {
        return;
      }
      await this.flush();
      if (this.ops.length > 0) {
        await new Promise<void>((resolve) => setTimeout(resolve, DRAIN_POLL_MS));
      }
    }
  }

  /** Sends queued writes in order until the queue empties or a write fails. */
  async flush(): Promise<void> {
    if (this.disposed || this.flushing) {
      return;
    }
    this.flushing = true;
    try {
      while (!this.disposed && this.ops.length > 0) {
        const op = this.ops[0] as PendingOp;
        try {
          await this.host.run(op);
          if (this.disposed) {
            break;
          }
          this.ops.shift();
          this.host.persist();
          const connectionChanged = this.connection.markUp();
          this.host.changed(connectionChanged || this.ops.length === 0 ? "notify" : "publish");
        } catch (error) {
          if (this.disposed) {
            break;
          }
          if (!(error instanceof ApiError)) {
            this.scheduleRetry("markDown", this.queueRetryMs);
            break;
          }
          const decision = syncFailureDecision(error.statusCode);
          if (decision.kind === "drop") {
            this.dropAsIssue(op, error);
            continue;
          }
          this.scheduleRetry(decision.markConnectionDown ? "markDown" : "keepUp", decision.retryDelayMs);
          break;
        }
      }
    } finally {
      this.flushing = false;
    }
    if (!this.disposed && this.ops.length === 0) {
      this.host.drained();
    }
  }

  dispose(): void {
    this.disposed = true;
    this.clearRetry();
  }

  private dropAsIssue(op: PendingOp, error: ApiError): void {
    const sameFailure = (i: SyncIssue): boolean => i.operation.id === op.id && i.operation.kind === op.kind && i.statusCode === error.statusCode;
    this.issues = [
      ...this.issues.filter((i) => !sameFailure(i)),
      {
        operation: op,
        message: error.serverMessage,
        statusCode: error.statusCode,
        note: op.id === null ? null : this.host.noteSnapshot(op.id),
      },
    ];
    this.ops.shift();
    this.host.persist();
    this.host.changed("notify");
  }

  private scheduleRetry(connection: "markDown" | "keepUp", delayMs: number): void {
    if (this.disposed) {
      return;
    }
    if (connection === "markDown") {
      this.connection.markDown();
    }
    this.retryLater(delayMs, () => void this.flush());
  }
}
