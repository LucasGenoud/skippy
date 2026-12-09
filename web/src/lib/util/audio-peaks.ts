// A clip's loudness over time, for drawing its waveform.
//
// The clip is fetched and decoded once per attachment, reduced to
// PEAK_RESOLUTION loudness values in [0, 1], and kept for the session. A
// player then pools those into however many bars fit its width.

/** Loudness values kept per clip, enough for the widest player. */
export const PEAK_RESOLUTION = 240;

// Decoding resamples to this rate; a waveform needs no more, and it keeps a
// long clip's decoded buffer small.
const DECODE_SAMPLE_RATE = 8000;

// Quiet speech still reads as a shape rather than a flat line.
const LOUDNESS_CURVE = 0.6;

/**
 * RMS loudness of `resolution` equal slices of the clip, channels mixed,
 * normalized so the loudest slice is 1 and shaped by LOUDNESS_CURVE.
 */
export function computePeaks(channels: readonly Float32Array[], resolution: number = PEAK_RESOLUTION): number[] {
  const length = channels[0]?.length ?? 0;
  if (length === 0 || resolution <= 0) {
    return [];
  }

  const rms = Array.from({ length: resolution }, (_, slice) => {
    const start = Math.floor((slice * length) / resolution);
    const end = Math.max(start + 1, Math.floor(((slice + 1) * length) / resolution));
    let sum = 0;
    for (let i = start; i < end && i < length; i++) {
      let sample = 0;
      for (const channel of channels) {
        sample += channel[i] ?? 0;
      }
      sample /= channels.length;
      sum += sample * sample;
    }
    return Math.sqrt(sum / (end - start));
  });

  const loudest = Math.max(...rms);
  if (loudest <= 0) {
    return rms.map(() => 0);
  }
  return rms.map((value) => Math.pow(value / loudest, LOUDNESS_CURVE));
}

/**
 * Pools `peaks` into `count` bars. Each bar is halfway between the loudest
 * and the mean value it covers: the loudest alone flattens a narrow player
 * into a wall, the mean alone hides short syllables.
 */
export function resamplePeaks(peaks: readonly number[], count: number): number[] {
  if (peaks.length === 0 || count <= 0) {
    return [];
  }
  return Array.from({ length: count }, (_, bar) => {
    const start = Math.floor((bar * peaks.length) / count);
    const end = Math.max(start + 1, Math.floor(((bar + 1) * peaks.length) / count));
    let loudest = 0;
    let sum = 0;
    for (let i = start; i < end; i++) {
      const value = peaks[i] ?? 0;
      loudest = Math.max(loudest, value);
      sum += value;
    }
    return (loudest + sum / (end - start)) / 2;
  });
}

/** What decoding a clip yields: its loudness over time and its true length. */
export interface ClipShape {
  peaks: number[];
  /** Seconds; a MediaRecorder WebM may report no duration of its own. */
  duration: number;
}

const cache = new Map<string, Promise<ClipShape>>();

/**
 * The shape of the clip at `url`, decoded once per `key` (the attachment id,
 * since a signed URL rotates). Rejects when the browser cannot decode the
 * clip; a later call tries again.
 */
export function loadPeaks(key: string, url: string): Promise<ClipShape> {
  const cached = cache.get(key);
  if (cached) {
    return cached;
  }

  const pending = decodePeaks(url);
  cache.set(key, pending);
  pending.catch(() => cache.delete(key));
  return pending;
}

async function decodePeaks(url: string): Promise<ClipShape> {
  const response = await fetch(url);
  if (!response.ok) {
    throw new Error(`HTTP ${response.status}`);
  }

  const bytes = await response.arrayBuffer();
  const context = new OfflineAudioContext(1, 1, DECODE_SAMPLE_RATE);
  const buffer = await context.decodeAudioData(bytes);
  const channels = Array.from({ length: buffer.numberOfChannels }, (_, i) => buffer.getChannelData(i));
  return { peaks: computePeaks(channels), duration: buffer.duration };
}
