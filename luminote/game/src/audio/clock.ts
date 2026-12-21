/**
 * Audio clock: maps wall-clock time (perfMs, the performance.now() /
 * Event.timeStamp domain) to the AudioContext time that is *being heard* at
 * that instant, and builds song clocks on top of it.
 *
 *   heardCtx(perfMs) = perfMs / 1000 + offsetSec
 *
 * `offsetSec` is estimated from AudioContext.getOutputTimestamp() pairs
 * ({contextTime, performanceTime}: the context time leaving the speaker at
 * performanceTime) and low-pass filtered, so drawing never follows the 5–20 ms
 * steps of the raw `currentTime`. Without usable timestamps it falls back to
 * `currentTime − baseLatency − outputLatency`, tracked with a peak-hold
 * envelope (currentTime only jumps forward at each audio callback, so the
 * freshest — highest — sample is the right one).
 *
 * Big disagreements (> REANCHOR_SEC, e.g. output device change, context
 * resumed after a suspension) re-anchor the estimate immediately. The heard
 * time is clamped to `currentTime`, so a suspended or stalled context freezes
 * the clocks instead of letting them run ahead of the audio.
 *
 * No DOM types: works with any object shaped like {@link ClockContext}, so it
 * is unit-tested in Node with a fake context.
 */

import type { SongClock } from "../contracts";

export interface ClockContext {
  readonly currentTime: number;
  readonly baseLatency?: number;
  readonly outputLatency?: number;
  readonly state: string;
  getOutputTimestamp?(): { contextTime?: number; performanceTime?: number };
}

/** Re-anchor when a new sample disagrees with the estimate by more than this. */
export const REANCHOR_SEC = 0.03;
/** Low-pass coefficient per sample for timestamp samples. */
export const SMOOTHING = 0.06;
/** Minimum spacing between samples (ms). */
export const SAMPLE_EVERY_MS = 4;

export type MapperSource = "none" | "timestamp" | "fallback";

export class OutputMapper {
  /** heardCtx = perfMs/1000 + offset. NaN until the first sample. */
  offset = NaN;
  source: MapperSource = "none";
  reanchors = 0;
  samples = 0;
  private lastSamplePerf = -Infinity;
  private envelope = NaN;
  private envelopePerf = 0;

  constructor(
    private readonly ctx: ClockContext,
    private readonly perfNow: () => number,
  ) {}

  /** Take a mapping sample (throttled unless `force`). Cheap; call every frame. */
  sample(perfMs: number = this.perfNow(), force = false): void {
    if (!force && perfMs - this.lastSamplePerf < SAMPLE_EVERY_MS) return;
    this.lastSamplePerf = perfMs;
    const ctx = this.ctx;
    let raw = NaN;
    let src: MapperSource = "fallback";
    const ts = ctx.state === "running" && ctx.getOutputTimestamp ? ctx.getOutputTimestamp() : undefined;
    if (ts && ts.contextTime !== undefined && ts.performanceTime !== undefined && ts.contextTime > 0 && ts.performanceTime > 0) {
      // Reject stale/garbage pairs (performanceTime far from now).
      const age = perfMs - ts.performanceTime;
      if (age > -500 && age < 1000) {
        raw = ts.contextTime - ts.performanceTime / 1000;
        src = "timestamp";
      }
    }
    if (src === "fallback") {
      const lat = (ctx.baseLatency ?? 0) + (ctx.outputLatency ?? 0);
      const r = ctx.currentTime - lat - perfMs / 1000;
      // Peak-hold envelope with a slow decay (1 ms per second covers clock drift).
      const decay = Number.isNaN(this.envelope) ? 0 : ((perfMs - this.envelopePerf) / 1000) * 0.001;
      this.envelopePerf = perfMs;
      if (Number.isNaN(this.envelope) || r > this.envelope - decay || r < this.envelope - 0.25) this.envelope = r;
      else this.envelope -= decay;
      raw = this.envelope;
    }
    this.samples++;
    if (Number.isNaN(this.offset) || src !== this.source || Math.abs(raw - this.offset) > REANCHOR_SEC) {
      if (!Number.isNaN(this.offset)) this.reanchors++;
      this.offset = raw;
      this.source = src;
      return;
    }
    this.offset += (raw - this.offset) * (src === "timestamp" ? SMOOTHING : SMOOTHING * 2);
  }

  /** Context time heard at `perfMs` (seconds), clamped to currentTime. */
  heardCtxAt(perfMs: number): number {
    if (Number.isNaN(this.offset)) this.sample(perfMs, true);
    const c = perfMs / 1000 + this.offset;
    const cur = this.ctx.currentTime;
    return c > cur ? cur : c;
  }

  /** Inverse map: perfMs at which context time `ctxSec` is heard. */
  perfAtCtx(ctxSec: number): number {
    if (Number.isNaN(this.offset)) this.sample(this.perfNow(), true);
    return (ctxSec - this.offset) * 1000;
  }

  /** Current estimate of total output latency (currentTime − heard time), ms. */
  latencyMs(): number {
    const p = this.perfNow();
    this.sample(p);
    return Math.max(0, (this.ctx.currentTime - (p / 1000 + this.offset)) * 1000);
  }
}

/**
 * A song clock anchored in context time: songMs = anchorSongMs +
 * (heardCtx − anchorCtx) × 1000 × rate. Monotonic non-decreasing while
 * playing; frozen (constant) while stopped/paused.
 */
export class AnchoredClock implements SongClock {
  playing = false;
  rate = 1;
  private anchorCtx = 0;
  private anchorSong = 0;
  private held = 0;
  private last = -Infinity;

  constructor(
    private readonly mapper: OutputMapper,
    private readonly perfNow: () => number,
  ) {}

  /** Start running so that song time `songMs` is heard at context time `ctxSec`. */
  run(songMs: number, ctxSec: number): void {
    this.anchorSong = songMs;
    this.anchorCtx = ctxSec;
    this.playing = true;
    this.last = -Infinity;
  }

  /** Stop at song time `songMs` (frozen there). */
  hold(songMs: number): void {
    this.playing = false;
    this.held = songMs;
    this.last = songMs;
  }

  /** Context time (s) at which song time `songMs` is heard (valid while running). */
  ctxAtSong(songMs: number): number {
    return this.anchorCtx + (songMs - this.anchorSong) / 1000 / this.rate;
  }

  /** Raw (not monotonic-guarded) song time at a perf timestamp. */
  songAt(perfMs: number): number {
    return this.anchorSong + (this.mapper.heardCtxAt(perfMs) - this.anchorCtx) * 1000 * this.rate;
  }

  nowMs(): number {
    if (!this.playing) return this.held;
    const p = this.perfNow();
    this.mapper.sample(p);
    let v = this.songAt(p);
    if (v < this.last) v = this.last;
    this.last = v;
    return v;
  }

  perfToSongMs(perfMs: number): number {
    if (!this.playing) return this.held;
    return this.songAt(perfMs);
  }
}
