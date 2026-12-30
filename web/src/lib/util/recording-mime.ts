/**
 * Containers a recording is made in, best first. AAC in mp4 plays everywhere;
 * iPhones cannot open webm.
 */
const RECORDING_MIMES = ["audio/mp4;codecs=mp4a.40.2", "audio/webm;codecs=opus", "audio/webm", "audio/ogg;codecs=opus", "audio/mp4"];

/** The first of them the browser records; empty lets it choose. */
export function recordingMime(isSupported: (mime: string) => boolean): string {
  return RECORDING_MIMES.find(isSupported) ?? "";
}
