/**
 * TimingMap — converts between musical time (beats) and song time (ms) for a
 * chart's tempo map, including BPM changes.
 *
 *   ms(beat) = offsetMs + Σ (beats spent in each tempo segment) × 60000 / bpm
 *
 * Segments are precomputed into typed arrays at construction; every query is a
 * binary search with no allocation, so it is safe in per-frame code.
 *
 * Beats before the first tempo point (and negative beats) extrapolate with the
 * first BPM, beats after the last point with the last BPM.
 */

import type { BpmPoint } from "./types";

export interface TimingInput {
  offsetMs: number;
  bpms: readonly BpmPoint[];
}

export class TimingMap {
  readonly offsetMs: number;
  /** Number of tempo segments (≥ 1). */
  readonly segments: number;
  private readonly segBeat: Float64Array;
  private readonly segMs: Float64Array;
  private readonly segBpm: Float64Array;
  /** ms per beat of each segment (cached 60000 / bpm). */
  private readonly segMsPerBeat: Float64Array;

  constructor(timing: TimingInput) {
    this.offsetMs = Number.isFinite(timing.offsetMs) ? timing.offsetMs : 0;
    // Sort a copy by beat; for duplicate beats the later entry wins.
    const pts = timing.bpms
      .filter((p) => Number.isFinite(p.beat) && Number.isFinite(p.bpm) && p.bpm > 0)
      .map((p, i) => ({ beat: p.beat, bpm: p.bpm, i }))
      .sort((a, b) => a.beat - b.beat || a.i - b.i);
    const dedup: { beat: number; bpm: number }[] = [];
    for (const p of pts) {
      const last = dedup[dedup.length - 1];
      if (last && Math.abs(last.beat - p.beat) < 1e-9) last.bpm = p.bpm;
      else if (last && last.bpm === p.bpm) continue; // redundant point
      else dedup.push({ beat: p.beat, bpm: p.bpm });
    }
    if (dedup.length === 0) dedup.push({ beat: 0, bpm: 120 });
    // The first segment always starts at beat 0 (extrapolated backwards).
    dedup[0]!.beat = Math.min(dedup[0]!.beat, 0);
    const n = dedup.length;
    this.segments = n;
    this.segBeat = new Float64Array(n);
    this.segMs = new Float64Array(n);
    this.segBpm = new Float64Array(n);
    this.segMsPerBeat = new Float64Array(n);
    let ms = this.offsetMs + dedup[0]!.beat * (60000 / dedup[0]!.bpm);
    for (let i = 0; i < n; i++) {
      const p = dedup[i]!;
      if (i > 0) {
        const prev = dedup[i - 1]!;
        ms += (p.beat - prev.beat) * (60000 / prev.bpm);
      }
      this.segBeat[i] = p.beat;
      this.segMs[i] = ms;
      this.segBpm[i] = p.bpm;
      this.segMsPerBeat[i] = 60000 / p.bpm;
    }
  }

  /** Index of the segment containing `beat` (binary search). */
  private segForBeat(beat: number): number {
    const b = this.segBeat;
    let lo = 0;
    let hi = this.segments - 1;
    while (lo < hi) {
      const mid = (lo + hi + 1) >> 1;
      if (b[mid]! <= beat) lo = mid;
      else hi = mid - 1;
    }
    return lo;
  }

  /** Index of the segment containing song time `ms` (binary search). */
  private segForMs(ms: number): number {
    const m = this.segMs;
    let lo = 0;
    let hi = this.segments - 1;
    while (lo < hi) {
      const mid = (lo + hi + 1) >> 1;
      if (m[mid]! <= ms) lo = mid;
      else hi = mid - 1;
    }
    return lo;
  }

  beatToMs(beat: number): number {
    const i = this.segForBeat(beat);
    return this.segMs[i]! + (beat - this.segBeat[i]!) * this.segMsPerBeat[i]!;
  }

  msToBeat(ms: number): number {
    const i = this.segForMs(ms);
    return this.segBeat[i]! + (ms - this.segMs[i]!) / this.segMsPerBeat[i]!;
  }

  /** BPM in effect at song time `ms`. */
  bpmAt(ms: number): number {
    return this.segBpm[this.segForMs(ms)]!;
  }

  /** BPM in effect at `beat`. */
  bpmAtBeat(beat: number): number {
    return this.segBpm[this.segForBeat(beat)]!;
  }

  /** Lowest and highest BPM of the map (for display, e.g. "120-180"). */
  bpmRange(): { min: number; max: number } {
    let min = Infinity;
    let max = -Infinity;
    for (let i = 0; i < this.segments; i++) {
      const v = this.segBpm[i]!;
      if (v < min) min = v;
      if (v > max) max = v;
    }
    return { min, max };
  }
}
