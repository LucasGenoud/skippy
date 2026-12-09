import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { ApiError } from "@/lib/api/errors";
import { pendingOp, type PendingOp } from "@/lib/state/pending-operation";
import { ConnectionMonitor } from "./connection-monitor";
import { SyncQueue, type SyncQueueHost } from "./sync-queue";

const GRACE_MS = 1_000;
const RETRY_MS = 5_000;

function setup(run: (op: PendingOp) => Promise<void>) {
  const host: SyncQueueHost = { run, noteSnapshot: (id) => ({ id }), persist: vi.fn(), changed: vi.fn(), drained: vi.fn() };
  const offlineShown = vi.fn();
  const connection = new ConnectionMonitor(GRACE_MS, offlineShown);
  return { host, connection, offlineShown, queue: new SyncQueue(host, connection, RETRY_MS) };
}

describe("SyncQueue", () => {
  beforeEach(() => vi.useFakeTimers());
  afterEach(() => vi.useRealTimers());

  it("sends writes one at a time, in order, then reports drained", async () => {
    const sent: string[] = [];
    const { host, queue } = setup(async (op) => void sent.push(op.id ?? ""));
    queue.push(pendingOp("patch", "a"));
    queue.push(pendingOp("patch", "b"));
    await queue.flush();
    expect(sent).toEqual(["a", "b"]);
    expect(queue.length).toBe(0);
    expect(host.drained).toHaveBeenCalledTimes(1);
  });

  it("drops a refused write into the issues with the note as it stood", async () => {
    const { queue } = setup(async () => {
      throw new ApiError(422, JSON.stringify({ error: "nope" }));
    });
    queue.push(pendingOp("patch", "a"));
    await queue.flush();
    expect(queue.length).toBe(0);
    expect(queue.syncIssues).toHaveLength(1);
    expect(queue.syncIssues[0]?.note).toEqual({ id: "a" });
  });

  it("keeps a write that failed for want of a network and retries it later", async () => {
    let fail = true;
    const { connection, offlineShown, queue } = setup(async () => {
      if (fail) {
        throw new TypeError("network");
      }
    });
    queue.push(pendingOp("patch", "a"));
    await queue.flush();
    expect(queue.length).toBe(1);
    expect(connection.isDown).toBe(true);
    expect(queue.retryScheduled).toBe(true);

    vi.advanceTimersByTime(GRACE_MS);
    expect(offlineShown).toHaveBeenCalledTimes(1);
    expect(connection.offline).toBe(true);

    fail = false;
    await vi.advanceTimersByTimeAsync(RETRY_MS);
    expect(queue.length).toBe(0);
    expect(connection.offline).toBe(false);
  });
});
