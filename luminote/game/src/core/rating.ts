/**
 * Chart difficulty rating ("stars" shown in the song list, 0..10+, one decimal).
 *
 * Formula (all times in seconds, N = weighted object count where a tap/alt/
 * small/big counts 1 and a hold counts 1.5 — head plus a release):
 *
 *   duration  = max(lastNoteMs − firstNoteMs, 1000) / 1000
 *   avgNps    = N / duration
 *   peakNps   = max over 4-second windows of (weighted notes in window) / 4
 *               (windows start at every note; short charts use their length)
 *   density   = 0.6 × peakNps + 0.4 × avgNps
 *
 *   pattern   = 1 + 0.15 × switchRate     (consecutive rows that change lane set)
 *               + 0.25 × chordRate        (notes sharing their instant with another)
 *               + 0.15 × holdRate         (holds / notes)
 *               + 0.40 × jackRate         (same-lane repeats < 180 ms apart / notes)
 *   lanes     = 1 + 0.08 × (lanes − 4)    (6 lanes → ×1.16)
 *
 *   stars     = round1(0.9 × density × pattern × lanes)
 *
 * Roughly: 1.5 notes/s with simple patterns ≈ 1.5★, 3 nps ≈ 3★, 6 nps with
 * chords ≈ 6–7★, 10+ nps streams/jacks on 6 lanes ≈ 10★+. The rating grows
 * monotonically with density for a fixed pattern. Not a hot path.
 */

import type { ParsedChart } from "./types";

const WINDOW_S = 4;
const JACK_MS = 180;
const SAME_TIME_MS = 2;

export interface RatingBreakdown {
  stars: number;
  avgNps: number;
  peakNps: number;
  switchRate: number;
  chordRate: number;
  holdRate: number;
  jackRate: number;
  laneFactor: number;
}

export function rateChartDetailed(parsed: ParsedChart): RatingBreakdown {
  const notes = parsed.notes;
  const n = notes.length;
  const empty: RatingBreakdown = { stars: 0, avgNps: 0, peakNps: 0, switchRate: 0, chordRate: 0, holdRate: 0, jackRate: 0, laneFactor: 1 };
  if (n === 0) return empty;

  const w = (i: number) => (notes[i]!.type === "hold" ? 1.5 : 1);
  let total = 0;
  for (let i = 0; i < n; i++) total += w(i);

  const durationMs = Math.max(parsed.lastNoteMs - parsed.firstNoteMs, 1000);
  const avgNps = total / (durationMs / 1000);

  // Peak density over a sliding window (two pointers).
  const winMs = Math.min(WINDOW_S * 1000, durationMs);
  let peak = 0;
  let sum = 0;
  let j = 0;
  for (let i = 0; i < n; i++) {
    while (j < n && notes[j]!.timeMs < notes[i]!.timeMs + winMs) sum += w(j++);
    if (sum > peak) peak = sum;
    sum -= w(i);
  }
  const peakNps = peak / (winMs / 1000);

  // Rows (notes at the same instant) for switches and chords.
  let rows = 0;
  let switches = 0;
  let chordNotes = 0;
  let prevMask = -1;
  for (let i = 0; i < n; ) {
    let k = i;
    let mask = 0;
    while (k < n && notes[k]!.timeMs - notes[i]!.timeMs <= SAME_TIME_MS) mask |= 1 << notes[k++]!.lane;
    const size = k - i;
    if (size > 1) chordNotes += size;
    if (prevMask >= 0 && mask !== prevMask) switches++;
    prevMask = mask;
    rows++;
    i = k;
  }
  const switchRate = rows > 1 ? switches / (rows - 1) : 0;
  const chordRate = chordNotes / n;

  let holds = 0;
  for (let i = 0; i < n; i++) if (notes[i]!.type === "hold") holds++;
  const holdRate = holds / n;

  // Jacks: consecutive notes on the same lane closer than JACK_MS.
  const lastOnLane = new Float64Array(parsed.lanes).fill(-Infinity);
  let jacks = 0;
  for (let i = 0; i < n; i++) {
    const note = notes[i]!;
    if (note.timeMs - lastOnLane[note.lane]! < JACK_MS) jacks++;
    lastOnLane[note.lane] = note.endTimeMs ?? note.timeMs;
  }
  const jackRate = jacks / n;

  const density = 0.6 * peakNps + 0.4 * avgNps;
  const pattern = 1 + 0.15 * switchRate + 0.25 * chordRate + 0.15 * holdRate + 0.4 * jackRate;
  const laneFactor = 1 + 0.08 * (parsed.lanes - 4);
  const stars = Math.round(0.9 * density * pattern * laneFactor * 10) / 10;
  return { stars, avgNps, peakNps, switchRate, chordRate, holdRate, jackRate, laneFactor };
}

/** Difficulty stars of a chart (0..10+, one decimal). */
export function rateChart(parsed: ParsedChart): number {
  return rateChartDetailed(parsed).stars;
}
