/**
 * Scroll speed (purely visual; never depends on BPM).
 *
 *   approachMs(speed) = 4000 × 0.1^((clamp(speed, 1, 12) − 1) / 11)
 *
 * speed 1 → 4000 ms · 6 → ~1404 ms · 7 (default) → ~1140 ms · 9 → ~750 ms · 12 → 400 ms.
 * `approachMs` is the time a note takes from the top of the playfield (spawn)
 * to the hit line. The chart's `speedMultiplier` (when the player enables it)
 * is applied to the speed by the caller before calling this.
 *
 * Optional visual speed changes (`ChartFile.speedChanges`) are handled by
 * {@link ScrollMap}: it integrates the multiplier over song time so notes keep
 * their order and judgement timing never changes.
 */

import { TimingMap } from "./timing-map";
import type { SpeedPoint } from "./types";

export const SPEED_MIN = 1;
export const SPEED_MAX = 12;
export const DEFAULT_SPEED = 7;
/** Minimum time between the start of play and the first note. */
export const MIN_LEAD_IN_MS = 2000;
/** Extra time so the first note can scroll in from the very top. */
export const LEAD_IN_MARGIN_MS = 500;

export function clampSpeed(speed: number): number {
  if (!Number.isFinite(speed)) return DEFAULT_SPEED;
  return speed < SPEED_MIN ? SPEED_MIN : speed > SPEED_MAX ? SPEED_MAX : speed;
}

export function approachMs(speed: number): number {
  return 4000 * Math.pow(0.1, (clampSpeed(speed) - 1) / 11);
}

/**
 * Normalized position of a note on its lane: 0 = spawn (top), 1 = hit line,
 * > 1 = past the line, < 0 = not visible yet. Constant scroll (no speed changes).
 */
export function noteProgress(noteMs: number, visualMs: number, approach: number): number {
  return 1 - (noteMs - visualMs) / approach;
}

/**
 * How long before the first note the song clock must start (negative song time)
 * so that the first note can scroll in from the top:
 * max(minLeadIn, approach + 500) − firstNoteMs, never negative.
 */
export function leadInBeforeAudio(firstNoteMs: number, approach: number, minLeadInMs = MIN_LEAD_IN_MS): number {
  const required = Math.max(minLeadInMs, approach + LEAD_IN_MARGIN_MS);
  return Math.max(0, required - firstNoteMs);
}

/**
 * Maps song time to "scroll time" for charts with visual speed changes.
 * position(ms) = ∫ multiplier dt (in ms), so with no speed changes
 * position(ms) = ms. A note's normalized progress is
 * 1 − (position(noteMs) − position(visualMs)) / approachMs.
 * All queries are O(log n) and allocation-free.
 */
export class ScrollMap {
  readonly identity: boolean;
  private readonly segMs: Float64Array;
  private readonly segPos: Float64Array;
  private readonly segMul: Float64Array;

  constructor(timing: TimingMap, speedChanges?: readonly SpeedPoint[]) {
    const pts = (speedChanges ?? [])
      .filter((p) => Number.isFinite(p.beat) && Number.isFinite(p.multiplier) && p.multiplier > 0)
      .map((p) => ({ ms: timing.beatToMs(p.beat), mul: p.multiplier }))
      .sort((a, b) => a.ms - b.ms);
    this.identity = pts.length === 0 || pts.every((p) => p.mul === 1);
    // Segment 0 runs from -∞ with multiplier 1 (position(ms) = ms there).
    const n = pts.length + 1;
    this.segMs = new Float64Array(n);
    this.segPos = new Float64Array(n);
    this.segMul = new Float64Array(n);
    this.segMs[0] = -Infinity;
    this.segPos[0] = 0;
    this.segMul[0] = 1;
    let prevMs = pts.length ? pts[0]!.ms : 0;
    let pos = prevMs; // position at first point (multiplier 1 before it)
    let mul = 1;
    for (let i = 0; i < pts.length; i++) {
      const p = pts[i]!;
      pos += (p.ms - prevMs) * mul;
      prevMs = p.ms;
      mul = p.mul;
      this.segMs[i + 1] = p.ms;
      this.segPos[i + 1] = pos;
      this.segMul[i + 1] = p.mul;
    }
  }

  private seg(ms: number): number {
    const a = this.segMs;
    let lo = 0;
    let hi = a.length - 1;
    while (lo < hi) {
      const mid = (lo + hi + 1) >> 1;
      if (a[mid]! <= ms) lo = mid;
      else hi = mid - 1;
    }
    return lo;
  }

  position(ms: number): number {
    if (this.identity) return ms;
    const i = this.seg(ms);
    if (i === 0) return ms;
    return this.segPos[i]! + (ms - this.segMs[i]!) * this.segMul[i]!;
  }

  /** Inverse of position() (positions are strictly increasing). */
  msAt(position: number): number {
    if (this.identity) return position;
    const p = this.segPos;
    let lo = 1;
    let hi = p.length - 1;
    if (hi < 1 || position < p[1]!) return position; // before the first change
    while (lo < hi) {
      const mid = (lo + hi + 1) >> 1;
      if (p[mid]! <= position) lo = mid;
      else hi = mid - 1;
    }
    return this.segMs[lo]! + (position - p[lo]!) / this.segMul[lo]!;
  }

  /** Multiplier in effect at song time `ms`. */
  multiplierAt(ms: number): number {
    return this.identity ? 1 : this.segMul[this.seg(ms)]!;
  }

  noteProgress(noteMs: number, visualMs: number, approach: number): number {
    return 1 - (this.position(noteMs) - this.position(visualMs)) / approach;
  }
}
