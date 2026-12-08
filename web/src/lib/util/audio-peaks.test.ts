import { expect, it } from "vitest";
import { computePeaks, resamplePeaks } from "./audio-peaks";

it("measures each slice's loudness relative to the loudest", () => {
  const quiet = new Float32Array(100).fill(0.1);
  const loud = new Float32Array(100).fill(0.8);
  const clip = new Float32Array([...quiet, ...loud]);

  const peaks = computePeaks([clip], 2);

  expect(peaks[1]).toBe(1);
  expect(peaks[0]).toBeGreaterThan(0.1 / 0.8);
  expect(peaks[0]).toBeLessThan(1);
});

it("mixes channels before measuring", () => {
  const left = new Float32Array([1, 1, 1, 1]);
  const right = new Float32Array([-1, -1, 0, 0]);

  const peaks = computePeaks([left, right], 2);

  expect(peaks).toEqual([0, 1]);
});

it("reads silence and an empty clip as flat", () => {
  expect(computePeaks([new Float32Array(10)], 3)).toEqual([0, 0, 0]);
  expect(computePeaks([], 3)).toEqual([]);
});

it("pools peaks into fewer bars between their loudest and mean value", () => {
  const [first, second] = resamplePeaks([0.1, 0.9, 0.2, 0.4], 2);
  expect(first).toBeCloseTo(0.7);
  expect(second).toBeCloseTo(0.35);
  expect(resamplePeaks([0.5, 1], 4)).toEqual([0.5, 0.5, 1, 1]);
  expect(resamplePeaks([], 4)).toEqual([]);
});
