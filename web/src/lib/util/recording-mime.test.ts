import { expect, it } from "vitest";
import { recordingMime } from "./recording-mime";

it("prefers AAC in mp4, which every client plays", () => {
  expect(recordingMime(() => true)).toBe("audio/mp4;codecs=mp4a.40.2");
});

it("falls back to webm where the browser cannot encode AAC", () => {
  // Such a browser's plain mp4 holds Opus, which iPhones do not open.
  expect(recordingMime((mime) => !mime.includes("mp4a"))).toBe("audio/webm;codecs=opus");
  expect(recordingMime(() => false)).toBe("");
});
