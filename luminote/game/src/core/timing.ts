/**
 * Judgement windows and helpers (docs/ARCHITECTURE.md §3).
 *
 * All windows are symmetric (± ms) and inclusive: |Δ| = 42.0 is still Perfect,
 * |Δ| = 150.0 is still Bad. Δ = hitTime − noteTime (negative = early).
 *
 *  - Δ < −bad           → the input is ignored (too early: does not consume the
 *                          note, does not break combo).
 *  - Δ >  bad           → Miss (the note was not hit in time).
 *  - otherwise          → Perfect / Great / Good / Bad by |Δ|.
 *
 * Hold tails: the release is judged against endTimeMs with windows 1.5× wider
 * (TAIL_WINDOWS = 63/125/162/225 ms) because lifting a finger off glass is less
 * precise than touching it. Releasing at or after the end is always Perfect,
 * holding to the end auto-completes with Perfect, and releasing more than
 * 225 ms early is a Miss.
 */

import type { HitWindows, Judgement } from "./types";

export const DEFAULT_WINDOWS: Readonly<HitWindows> = Object.freeze({
  perfect: 42,
  great: 83,
  good: 108,
  bad: 150,
});

/** Scale applied to the tap windows for hold releases. */
export const TAIL_WINDOW_SCALE = 1.5;

export function scaleWindows(w: Readonly<HitWindows>, k: number): HitWindows {
  return {
    perfect: Math.round(w.perfect * k),
    great: Math.round(w.great * k),
    good: Math.round(w.good * k),
    bad: Math.round(w.bad * k),
  };
}

/** Release windows for hold tails: 63 / 125 / 162 / 225 ms. */
export const TAIL_WINDOWS: Readonly<HitWindows> = Object.freeze(scaleWindows(DEFAULT_WINDOWS, TAIL_WINDOW_SCALE));

/** Numeric value of each judgement for score and accuracy. */
export const JUDGEMENT_VALUE: Readonly<Record<Judgement, number>> = Object.freeze({
  perfect: 1,
  great: 0.75,
  good: 0.5,
  bad: 0.25,
  miss: 0,
});

/** Bad and Miss break the combo. */
export function breaksCombo(j: Judgement): boolean {
  return j === "bad" || j === "miss";
}

/**
 * Judge a signed hit offset. Returns "miss" for |Δ| beyond the Bad window
 * (callers must check {@link isTooEarly} first to ignore early inputs).
 */
export function judgeOffset(deltaMs: number, w: Readonly<HitWindows> = DEFAULT_WINDOWS): Judgement {
  const a = deltaMs < 0 ? -deltaMs : deltaMs;
  if (a <= w.perfect) return "perfect";
  if (a <= w.great) return "great";
  if (a <= w.good) return "good";
  if (a <= w.bad) return "bad";
  return "miss";
}

/** Input more than `bad` ms before the note: ignored. */
export function isTooEarly(deltaMs: number, w: Readonly<HitWindows> = DEFAULT_WINDOWS): boolean {
  return deltaMs < -w.bad;
}

/** Note more than `bad` ms in the past: it can no longer be hit. */
export function isTooLate(deltaMs: number, w: Readonly<HitWindows> = DEFAULT_WINDOWS): boolean {
  return deltaMs > w.bad;
}

/**
 * Judge a hold release. `deltaMs` = releaseTime − endTimeMs; `w` are the
 * (already widened) tail windows.
 *  - Δ ≥ 0 (released at/after the end) → Perfect
 *  - Δ < −bad (−225 ms by default)     → Miss
 *  - otherwise graded by |Δ|: 63 Perfect · 125 Great · 162 Good · 225 Bad.
 */
export function judgeTailRelease(deltaMs: number, w: Readonly<HitWindows> = TAIL_WINDOWS): Judgement {
  if (deltaMs >= 0) return "perfect";
  if (deltaMs < -w.bad) return "miss";
  return judgeOffset(deltaMs, w);
}

/** Validate/normalize custom windows (each strictly increasing, positive). */
export function normalizeWindows(w?: Partial<HitWindows>): HitWindows {
  const out: HitWindows = { ...DEFAULT_WINDOWS, ...(w ?? {}) };
  const ok =
    out.perfect > 0 && out.great >= out.perfect && out.good >= out.great && out.bad >= out.good && Number.isFinite(out.bad);
  return ok ? out : { ...DEFAULT_WINDOWS };
}
