/**
 * Score, accuracy, rank and stars (docs/ARCHITECTURE.md §3).
 *
 *   value:    Perfect 1 · Great 0.75 · Good 0.5 · Bad 0.25 · Miss 0
 *   weight:   big notes 2, every other judgement object 1 (a hold = 2 objects of weight 1)
 *   score    = round(900 000 × Σ(value×weight) / Σ(weight over the whole chart)
 *                   + 100 000 × maxCombo / total)            (max 1 000 000)
 *   accuracy = 100 × Σ(value) / judgedSoFar                  (unweighted; 100 before the first judgement)
 *   rank     : SSS ≥ 99.5 · SS ≥ 98 · S ≥ 95 · A ≥ 90 · B ≥ 80 · C ≥ 70 · D
 *
 * Performance stars (0..5) are cumulative, one per condition met:
 *   +1 cleared (finished the song) · +1 rank A or better · +1 rank S or better
 *   +1 Full Combo (no Bad, no Miss) · +1 All Perfect
 * so the usual progression is 1 clear → 2 A → 3 S → 4 FC (with S) → 5 AP,
 * and a Full Combo with a low rank never outranks a clean S play.
 */

import { JUDGEMENT_VALUE, breaksCombo } from "./timing";
import type { Difficulty, Judgement, JudgementCounts, LaneCount, PlayResult, Rank, ScoreState } from "./types";

export const MAX_SCORE = 1_000_000;
const EPS = 1e-9;

export const RANK_THRESHOLDS: readonly (readonly [Rank, number])[] = [
  ["SSS", 99.5],
  ["SS", 98],
  ["S", 95],
  ["A", 90],
  ["B", 80],
  ["C", 70],
];

export function computeRank(accuracy: number): Rank {
  for (const [rank, min] of RANK_THRESHOLDS) if (accuracy + EPS >= min) return rank;
  return "D";
}

const RANK_ORDER: Record<Rank, number> = { D: 0, C: 1, B: 2, A: 3, S: 4, SS: 5, SSS: 6 };
export function rankAtLeast(r: Rank, min: Rank): boolean {
  return RANK_ORDER[r] >= RANK_ORDER[min];
}

export function isFullCombo(counts: JudgementCounts, total: number): boolean {
  return total > 0 && counts.miss === 0 && counts.bad === 0 && counts.perfect + counts.great + counts.good === total;
}

export function isAllPerfect(counts: JudgementCounts, total: number): boolean {
  return total > 0 && counts.perfect === total;
}

export function computeStars(p: { accuracy: number; counts: JudgementCounts; total: number; cleared?: boolean }): number {
  if (p.cleared === false) return 0;
  const rank = computeRank(p.accuracy);
  let stars = 1;
  if (rankAtLeast(rank, "A")) stars++;
  if (rankAtLeast(rank, "S")) stars++;
  if (isFullCombo(p.counts, p.total)) stars++;
  if (isAllPerfect(p.counts, p.total)) stars++;
  return stars;
}

/** Pure score formula (exported for tests and the results screen). */
export function scoreFormula(weightedValueSum: number, totalWeight: number, maxCombo: number, total: number): number {
  if (total <= 0 || totalWeight <= 0) return 0;
  const s = Math.round((900_000 * weightedValueSum) / totalWeight + (100_000 * maxCombo) / total);
  return s > MAX_SCORE ? MAX_SCORE : s < 0 ? 0 : s;
}

export function emptyCounts(): JudgementCounts {
  return { perfect: 0, great: 0, good: 0, bad: 0, miss: 0 };
}

/** Histogram bins for the results screen: 10 ms bins from −150 to +150 (30 bins). */
export const HIT_HIST_BIN_MS = 10;
export const HIT_HIST_RANGE_MS = 150;

/**
 * Running hit-error statistics (Welford mean/std, FAST/SLOW counts, fixed
 * histogram). No allocation after construction.
 * FAST = hit earlier than the Perfect window, SLOW = later (Perfect hits count
 * in neither), the usual convention of rhythm games.
 */
export class HitErrorStats {
  count = 0;
  fast = 0;
  slow = 0;
  readonly histogram = new Uint16Array((2 * HIT_HIST_RANGE_MS) / HIT_HIST_BIN_MS);
  private m = 0;
  private s = 0;
  constructor(private readonly perfectWindowMs = 42) {}
  add(deltaMs: number): void {
    if (!Number.isFinite(deltaMs)) return;
    this.count++;
    const d = deltaMs - this.m;
    this.m += d / this.count;
    this.s += d * (deltaMs - this.m);
    if (deltaMs < -this.perfectWindowMs) this.fast++;
    else if (deltaMs > this.perfectWindowMs) this.slow++;
    let bin = Math.floor((deltaMs + HIT_HIST_RANGE_MS) / HIT_HIST_BIN_MS);
    if (bin < 0) bin = 0;
    else if (bin >= this.histogram.length) bin = this.histogram.length - 1;
    if (this.histogram[bin]! < 65535) this.histogram[bin]!++;
  }
  /** NaN when empty. */
  get mean(): number {
    return this.count ? this.m : NaN;
  }
  /** Population standard deviation; 0 with fewer than 2 samples, NaN when empty. */
  get std(): number {
    if (!this.count) return NaN;
    return this.count < 2 ? 0 : Math.sqrt(this.s / this.count);
  }
  /** osu!-style unstable rate (std × 10). */
  get unstableRate(): number {
    return this.std * 10;
  }
  reset(): void {
    this.count = 0;
    this.fast = 0;
    this.slow = 0;
    this.m = 0;
    this.s = 0;
    this.histogram.fill(0);
  }
}

/**
 * Mutable score accumulator. `state` is one reused object (safe to hand to the
 * renderer every frame). Weighted sums use exact binary fractions (1, .75, .5,
 * .25) so there is no floating-point drift.
 */
export class ScoreKeeper {
  readonly state: ScoreState;
  readonly totalWeight: number;
  private weightedValue = 0;
  private valueSum = 0;

  constructor(total: number, totalWeight: number = total) {
    this.totalWeight = totalWeight;
    this.state = { score: 0, accuracy: 100, combo: 0, maxCombo: 0, counts: emptyCounts(), judged: 0, total };
  }

  /** Apply one judgement object. Returns the previous combo when this judgement broke a combo > 0, else -1. */
  apply(j: Judgement, weight = 1): number {
    const st = this.state;
    const v = JUDGEMENT_VALUE[j];
    st.counts[j]++;
    st.judged++;
    this.valueSum += v;
    this.weightedValue += v * weight;
    let broken = -1;
    if (breaksCombo(j)) {
      if (st.combo > 0) broken = st.combo;
      st.combo = 0;
    } else {
      st.combo++;
      if (st.combo > st.maxCombo) st.maxCombo = st.combo;
    }
    st.accuracy = (100 * this.valueSum) / st.judged;
    st.score = scoreFormula(this.weightedValue, this.totalWeight, st.maxCombo, st.total);
    return broken;
  }

  reset(): void {
    const st = this.state;
    st.score = 0;
    st.accuracy = 100;
    st.combo = 0;
    st.maxCombo = 0;
    st.judged = 0;
    st.counts.perfect = st.counts.great = st.counts.good = st.counts.bad = st.counts.miss = 0;
    this.weightedValue = 0;
    this.valueSum = 0;
  }
}

export interface BuildResultInput {
  songId: string;
  difficulty: Difficulty;
  lanes: LaneCount;
  state: Readonly<ScoreState>;
  hitErrors?: HitErrorStats;
  autoplay: boolean;
  speed: number;
  playedAt?: number;
  /** false when the play was abandoned (0 stars). Default true. */
  cleared?: boolean;
}

/** Final, self-contained result (copies counts; safe to store). */
export function buildResult(i: BuildResultInput): PlayResult {
  const st = i.state;
  const counts: JudgementCounts = { ...st.counts };
  const accuracy = st.judged > 0 ? st.accuracy : st.total > 0 ? 0 : 100;
  return {
    songId: i.songId,
    difficulty: i.difficulty,
    lanes: i.lanes,
    score: st.score,
    accuracy,
    maxCombo: st.maxCombo,
    counts,
    total: st.total,
    rank: computeRank(accuracy),
    stars: computeStars({ accuracy, counts, total: st.total, cleared: i.cleared }),
    fullCombo: isFullCombo(counts, st.total),
    allPerfect: isAllPerfect(counts, st.total),
    meanOffsetMs: i.hitErrors ? i.hitErrors.mean : NaN,
    hitErrorStdMs: i.hitErrors ? i.hitErrors.std : NaN,
    playedAt: i.playedAt ?? Date.now(),
    autoplay: i.autoplay,
    speed: i.speed,
  };
}
