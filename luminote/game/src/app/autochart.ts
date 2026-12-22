/**
 * Auto-chart for imported songs (Import agent). Pure TypeScript: no DOM, no
 * Web Audio — runs in the browser and in Node tests, deterministic for the same
 * input (no randomness, stable sorts with explicit tie-breakers).
 *
 * Pipeline
 *  1. analyzeAudio(mono, sampleRate)
 *     - decimates to ≤ 24 kHz, Hann STFT (≈32 ms window, 10 ms hop, real FFT);
 *     - log-magnitude spectral flux (SuperFlux-style max filter) on three bands:
 *       low 30–150 Hz (kick), mid 150–2000 Hz (snare, vocals, melody),
 *       high 2–8 kHz (hats); band energy, mid-band centroid and flatness;
 *     - adaptive-threshold peak picking per band, merged into onsets with a
 *       strength per band, a pitch-ish centroid (lane contour) and a sustain
 *       length (tonal mid energy that keeps ringing → hold candidates);
 *     - tempo: editor/bpm.ts autocorrelation (coarse) → octave fold into
 *       85–175 BPM → fine BPM + phase from the circular resultant of the onsets
 *       (sub-ms phase over the whole song) → downbeat from low-band accents;
 *     - loudness every 50 ms (sections, drops, silence, preview choice).
 *     The result (`Analysis`) is plain JSON so it can be stored and charts can
 *     be regenerated later with another BPM/offset without decoding again.
 *     analyzeAudioAsync() is the same work in slices that yield to the event
 *     loop (progress + cancel), so a 4-min song never blocks the UI.
 *  2. generateCharts(analysis, grid)
 *     - quantizes onsets to the beat grid (1/4; 1/8 and 1/6-1/3 triplets only
 *       when strongly supported), adds soft "pulse" slots on beats/half beats
 *       where the music is not silent, bar energy and drops;
 *     - per difficulty, a per-bar top-K selection by salience (band weights +
 *       metric position) with minimum gaps, K scaled by section energy and
 *       solved by bisection so the average density lands in the project's band
 *       (easy 1.25 · normal 2.4 · hard 4 · expert 5.75 · master 8 notes/s);
 *     - ergonomic lane placement: kick → left hand, snare/hats alternate, mid
 *       notes follow the centroid contour, alternate thumbs in runs, no jack
 *       faster than max(1/2 beat, 120–400 ms), hands holding a hold are busy,
 *       ≤ 2 simultaneous notes (3 only on master 6K), nothing inside holds,
 *       nothing in the first 1.5 s;
 *     - types: hold (sustained tonal onsets), big (drops / strongest accents),
 *       small (16th/triplet runs, hard+), alt (off-beats, hats, chord partner);
 *     - output validated with core validateChart + the official play rules
 *       (checkPlayRules mirrors tools/charts/validate.mjs), stars from
 *       core/rating.ts and a level inside the project's band.
 */

import { parseChart, validateChart, LEVEL_RANGES } from "../core/chart";
import { rateChart } from "../core/rating";
import type { ChartFile, ChartNoteDef, ChartRef, Difficulty, LaneCount, NoteType } from "../core/types";
import { DIFFICULTIES } from "../core/types";
import { estimateBpmFromEnvelope } from "../editor/bpm";

// ===========================================================================
// Types
// ===========================================================================

export const ANALYSIS_VERSION = 1;

export interface TempoEstimate {
  bpm: number;
  /** ms of the first downbeat (≥ 0, < one bar): use as timing.offsetMs. */
  offsetMs: number;
  /** 0..1 */
  confidence: number;
  /** Other plausible tempi (half/double…). */
  alternatives: number[];
}

/** Everything the chart generator needs, as plain JSON (stored with the song). */
export interface Analysis {
  version: 1;
  durationMs: number;
  /** Analysis sample rate (after decimation). */
  sampleRate: number;
  tempo: TempoEstimate;
  /** Onsets as parallel arrays: time (ms), band strengths (≈0..2), mid centroid (0..1), sustain (ms). */
  onsets: { t: number[]; lo: number[]; mid: number[]; hi: number[]; c: number[]; sus: number[] };
  /** Loudness in dB (relative) every `loudHopMs`. */
  loudHopMs: number;
  loud: number[];
}

export interface AnalyzeOptions {
  /** Called with 0..1 while working. */
  onProgress?: (p: number) => void;
  signal?: AbortSignal;
  /** Max ms of work before yielding to the event loop (async variant). Default 12. */
  sliceMs?: number;
}

export interface Grid {
  bpm: number;
  offsetMs: number;
}

export interface GenerateOptions {
  songId: string;
  author?: string;
  /** Lanes for expert (default 4) and master (default 6). Easy–hard always use 4. */
  lanesExpert?: LaneCount;
  lanesMaster?: LaneCount;
  /** Limit to some difficulties (default all five). */
  difficulties?: readonly Difficulty[];
}

export interface GeneratedChart {
  chart: ChartFile;
  ref: ChartRef;
  /** Average notes/s as computed by tools/charts/validate.mjs. */
  nps: number;
  /** Soft warnings (e.g. density outside the official band on very sparse audio). */
  warnings: string[];
}

// ===========================================================================
// Difficulty rules (mirror tools/charts/generate.py + validate.mjs conventions)
// ===========================================================================

interface Rule {
  nps: number;
  band: readonly [number, number];
  /** min gap between consecutive rows, beats (runs use `runGap`). */
  gap: number;
  /** finest gap for strong runs (16ths/triplets/32nds), beats. */
  runGap: number;
  minGapMs: number;
  /** subdivisions allowed (1 beat, 2 = 8ths, 4 = 16ths, 3/6 triplets, 8 = 32nds). */
  subs: ReadonlySet<number>;
  simul: number;
  jackBeats: number;
  jackMs: number;
  holdMin: number;
  holdMax: number;
  holdShare: number;
  chordShare: number;
  chordSal: number;
  runSal: number;
  gamma: number;
  level: readonly [number, number];
  speed: number;
}

const RULES: Record<Difficulty, Rule> = {
  easy: { nps: 1.25, band: [1.0, 1.5], gap: 1, runGap: 1, minGapMs: 380, subs: new Set([1, 2]), simul: 1, jackBeats: 1, jackMs: 400, holdMin: 2, holdMax: 2, holdShare: 0.06, chordShare: 0, chordSal: 9, runSal: 9, gamma: 0.8, level: [2, 3], speed: 0.9 },
  normal: { nps: 2.4, band: [2.0, 2.8], gap: 0.5, runGap: 0.5, minGapMs: 210, subs: new Set([1, 2]), simul: 2, jackBeats: 0.5, jackMs: 250, holdMin: 1.5, holdMax: 4, holdShare: 0.07, chordShare: 0.05, chordSal: 1.3, runSal: 9, gamma: 1.0, level: [5, 6], speed: 1.0 },
  hard: { nps: 4.0, band: [3.5, 4.5], gap: 0.5, runGap: 0.25, minGapMs: 125, subs: new Set([1, 2, 4, 3]), simul: 2, jackBeats: 0.5, jackMs: 170, holdMin: 1, holdMax: 4, holdShare: 0.07, chordShare: 0.08, chordSal: 1.2, runSal: 0.45, gamma: 1.3, level: [8, 9], speed: 1.05 },
  expert: { nps: 5.75, band: [5.0, 6.5], gap: 0.25, runGap: 1 / 6, minGapMs: 95, subs: new Set([1, 2, 4, 3, 6]), simul: 2, jackBeats: 0.5, jackMs: 140, holdMin: 1, holdMax: 4, holdShare: 0.06, chordShare: 0.12, chordSal: 1.0, runSal: 0.35, gamma: 1.5, level: [11, 12], speed: 1.1 },
  master: { nps: 8.0, band: [7.0, 9.0], gap: 0.25, runGap: 0.125, minGapMs: 70, subs: new Set([1, 2, 4, 3, 6, 8]), simul: 2, jackBeats: 0.5, jackMs: 120, holdMin: 1, holdMax: 4, holdShare: 0.05, chordShare: 0.18, chordSal: 0.85, runSal: 0.3, gamma: 1.5, level: [13, 14], speed: 1.15 },
};

/** Official density band (notes/s) per difficulty. */
export const NPS_BANDS: Readonly<Record<Difficulty, readonly [number, number]>> = {
  easy: RULES.easy.band,
  normal: RULES.normal.band,
  hard: RULES.hard.band,
  expert: RULES.expert.band,
  master: RULES.master.band,
};
/** Max simultaneous notes per difficulty in tools/charts/validate.mjs. */
export const MAX_SIMUL: Readonly<Record<Difficulty, number>> = { easy: 1, normal: 2, hard: 2, expert: 3, master: 3 };
export const SPEED_MULTIPLIER: Readonly<Record<Difficulty, number>> = { easy: 0.9, normal: 1.0, hard: 1.05, expert: 1.1, master: 1.15 };
export const FIRST_NOTE_MS = 1500;
const EPS = 1e-6;
/** Detection latency correction (ms) for the STFT onset times, calibrated with synthetic drums. */
export const ONSET_BIAS_MS = 0;

// ===========================================================================
// Small helpers
// ===========================================================================

const now = (): number => (typeof performance !== "undefined" ? performance.now() : Date.now());

function percentile(arr: ArrayLike<number>, q: number): number {
  const n = arr.length;
  if (n === 0) return 0;
  const a = Float64Array.from(arr as ArrayLike<number>);
  a.sort();
  const i = Math.min(n - 1, Math.max(0, Math.floor(q * (n - 1))));
  return a[i]!;
}

const r1 = (v: number): number => Math.round(v * 10) / 10;
const r3 = (v: number): number => Math.round(v * 1000) / 1000;

class Aborted extends Error {
  constructor() {
    super("Análise cancelada");
    this.name = "AbortError";
  }
}

// ===========================================================================
// FFT (radix-2, in place) + real FFT magnitudes
// ===========================================================================

class RealFft {
  readonly n: number;
  private readonly m: number;
  private readonly re: Float64Array;
  private readonly im: Float64Array;
  private readonly rev: Uint32Array;
  private readonly cosM: Float64Array;
  private readonly sinM: Float64Array;
  private readonly cosN: Float64Array;
  private readonly sinN: Float64Array;

  constructor(n: number) {
    this.n = n;
    const m = n >> 1;
    this.m = m;
    this.re = new Float64Array(m);
    this.im = new Float64Array(m);
    this.rev = new Uint32Array(m);
    const bits = Math.round(Math.log2(m));
    for (let i = 0; i < m; i++) {
      let r = 0;
      for (let b = 0; b < bits; b++) r |= ((i >> b) & 1) << (bits - 1 - b);
      this.rev[i] = r;
    }
    this.cosM = new Float64Array(m / 2);
    this.sinM = new Float64Array(m / 2);
    for (let i = 0; i < m / 2; i++) {
      this.cosM[i] = Math.cos((2 * Math.PI * i) / m);
      this.sinM[i] = -Math.sin((2 * Math.PI * i) / m);
    }
    this.cosN = new Float64Array(m + 1);
    this.sinN = new Float64Array(m + 1);
    for (let k = 0; k <= m; k++) {
      this.cosN[k] = Math.cos((2 * Math.PI * k) / n);
      this.sinN[k] = Math.sin((2 * Math.PI * k) / n);
    }
  }

  /** Power spectrum |X[k]|², k = 0..n/2, of the real frame `x` (length n). */
  power(x: Float64Array, out: Float64Array): void {
    const { m, re, im, rev } = this;
    for (let i = 0; i < m; i++) {
      const j = rev[i]!;
      re[j] = x[2 * i]!;
      im[j] = x[2 * i + 1]!;
    }
    for (let size = 2; size <= m; size <<= 1) {
      const half = size >> 1;
      const step = m / size;
      for (let start = 0; start < m; start += size) {
        for (let k = 0; k < half; k++) {
          const wr = this.cosM[k * step]!;
          const wi = this.sinM[k * step]!;
          const a = start + k;
          const b = a + half;
          const tr = re[b]! * wr - im[b]! * wi;
          const ti = re[b]! * wi + im[b]! * wr;
          re[b] = re[a]! - tr;
          im[b] = im[a]! - ti;
          re[a] = re[a]! + tr;
          im[a] = im[a]! + ti;
        }
      }
    }
    for (let k = 0; k <= m; k++) {
      const a = re[k % m]!;
      const b = im[k % m]!;
      const c = re[(m - k) % m]!;
      const d = im[(m - k) % m]!;
      const er = (a + c) / 2;
      const ei = (b - d) / 2;
      const or = (b + d) / 2;
      const oi = -(a - c) / 2;
      const cs = this.cosN[k]!;
      const sn = this.sinN[k]!;
      const xr = er + cs * or + sn * oi;
      const xi = ei + cs * oi - sn * or;
      out[k] = xr * xr + xi * xi;
    }
  }
}

// ===========================================================================
// 1. Features
// ===========================================================================

interface Features {
  fps: number;
  frames: number;
  /** ms of frame f = f * frameMs + t0Ms */
  frameMs: number;
  t0Ms: number;
  fluxLo: Float32Array;
  fluxMid: Float32Array;
  fluxHi: Float32Array;
  /** tonal mid energy (mid power × (1 − flatness)) */
  tonal: Float32Array;
  /** mid-band log-frequency centroid 0..1 */
  cent: Float32Array;
  /** total power in dB */
  db: Float32Array;
}

/** Decimate by an integer factor with a box low-pass (good enough for onset features). */
function decimate(x: Float32Array, sr: number): { x: Float32Array; sr: number } {
  if (sr <= 24000) return { x, sr };
  const d = Math.max(2, Math.round(sr / 16000));
  const n = Math.floor(x.length / d);
  const y = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    let s = 0;
    const o = i * d;
    for (let k = 0; k < d; k++) s += x[o + k]!;
    y[i] = s / d;
  }
  return { x: y, sr: sr / d };
}

/** Generator: yields progress 0..1 between frame chunks. */
function* featureSteps(mono: Float32Array, sr: number, out: { f?: Features }): Generator<number, void, void> {
  const n = 1 << Math.max(8, Math.round(Math.log2(sr * 0.032)));
  const hop = Math.max(1, Math.round(sr / 100));
  const frames = mono.length >= n ? Math.floor((mono.length - n) / hop) + 1 : 0;
  const fft = new RealFft(n);
  const half = n >> 1;
  const win = new Float64Array(n);
  for (let i = 0; i < n; i++) win[i] = 0.5 - 0.5 * Math.cos((2 * Math.PI * i) / n);
  const binHz = sr / n;
  const bin = (hz: number): number => Math.max(1, Math.min(half, Math.round(hz / binHz)));
  const loA = bin(30);
  const loB = Math.max(loA + 1, bin(150));
  const midB = Math.max(loB + 1, bin(2000));
  const hiB = Math.max(midB + 1, bin(Math.min(8000, sr * 0.47)));
  const logLo = Math.log2(150);
  const logHi = Math.log2(2000);
  const binLog = new Float64Array(half + 1);
  for (let k = 1; k <= half; k++) binLog[k] = (Math.log2(k * binHz) - logLo) / (logHi - logLo);

  const f: Features = {
    fps: sr / hop,
    frames,
    frameMs: (hop / sr) * 1000,
    t0Ms: (n / 2 / sr) * 1000,
    fluxLo: new Float32Array(frames),
    fluxMid: new Float32Array(frames),
    fluxHi: new Float32Array(frames),
    tonal: new Float32Array(frames),
    cent: new Float32Array(frames),
    db: new Float32Array(frames),
  };
  out.f = f;
  const frame = new Float64Array(n);
  const pw = new Float64Array(half + 1);
  let L = new Float64Array(half + 1);
  let P = new Float64Array(half + 1);
  const norm = 4 / (n * n); // |X|² of a full-scale sine ≈ (n/4)²
  const G = 100;
  for (let fr = 0; fr < frames; fr++) {
    const o = fr * hop;
    for (let i = 0; i < n; i++) frame[i] = mono[o + i]! * win[i]!;
    fft.power(frame, pw);
    let tot = 0;
    for (let k = 0; k <= half; k++) {
      const p = pw[k]! * norm;
      tot += p;
      L[k] = Math.log1p(G * Math.sqrt(p));
    }
    // flux against the max-filtered previous frame (SuperFlux, reduces vibrato)
    let fl = 0;
    let fm = 0;
    let fh = 0;
    if (fr > 0) {
      for (let k = loA; k < hiB; k++) {
        const prev = Math.max(P[k - 1] ?? 0, P[k]!, P[k + 1] ?? 0);
        const d = L[k]! - prev;
        if (d > 0) {
          if (k < loB) fl += d;
          else if (k < midB) fm += d;
          else fh += d;
        }
      }
    }
    f.fluxLo[fr] = fl / (loB - loA);
    f.fluxMid[fr] = fm / (midB - loB);
    f.fluxHi[fr] = fh / (hiB - midB);
    // mid band: power, centroid, flatness
    let mp = 0;
    let ml = 0;
    let lg = 0;
    let am = 0;
    for (let k = loB; k < midB; k++) {
      const p = pw[k]! * norm;
      const a = Math.sqrt(p);
      mp += p;
      ml += a * binLog[k]!;
      am += a;
      lg += Math.log(a + 1e-9);
    }
    const nb = midB - loB;
    const flat = am > 1e-9 ? Math.exp(lg / nb) / (am / nb) : 1;
    f.tonal[fr] = mp * (1 - Math.min(1, flat));
    f.cent[fr] = am > 1e-9 ? Math.max(0, Math.min(1, ml / am)) : 0.5;
    f.db[fr] = 10 * Math.log10(tot + 1e-12);
    const t = L;
    L = P;
    P = t;
    if ((fr & 255) === 255) yield fr / frames;
  }
}

// ===========================================================================
// 2. Onsets
// ===========================================================================

interface Peak {
  f: number;
  s: number;
}

function pickPeaks(e: Float32Array, fps: number): Peak[] {
  const n = e.length;
  const scale = percentile(e, 0.98) || 1e-9;
  const pre = Math.round(0.15 * fps);
  const post = Math.round(0.05 * fps);
  const w = Math.max(1, Math.round(0.03 * fps));
  const minGap = Math.max(1, Math.round(0.045 * fps));
  const delta = 0.06 * scale;
  const cs = new Float64Array(n + 1);
  for (let i = 0; i < n; i++) cs[i + 1] = cs[i]! + e[i]!;
  const out: Peak[] = [];
  for (let f = 1; f < n - 1; f++) {
    const v = e[f]!;
    if (v < delta) continue;
    let isMax = true;
    for (let k = Math.max(0, f - w); k <= Math.min(n - 1, f + w); k++) {
      if (e[k]! > v || (e[k] === v && k < f)) {
        isMax = false;
        break;
      }
    }
    if (!isMax) continue;
    const a = Math.max(0, f - pre);
    const b = Math.min(n, f + post + 1);
    const mean = (cs[b]! - cs[a]!) / (b - a);
    if (v < mean * 1.3 + delta) continue;
    const s = Math.min(2, (v - mean) / scale);
    const last = out[out.length - 1];
    if (last && f - last.f < minGap) {
      if (s > last.s) {
        last.f = f;
        last.s = s;
      }
      continue;
    }
    out.push({ f, s });
  }
  return out;
}

interface RawOnset {
  f: number;
  lo: number;
  mid: number;
  hi: number;
}

function mergeBands(lo: Peak[], mid: Peak[], hi: Peak[], fps: number): RawOnset[] {
  const all: { f: number; s: number; b: 0 | 1 | 2 }[] = [];
  for (const p of lo) all.push({ f: p.f, s: p.s, b: 0 });
  for (const p of mid) all.push({ f: p.f, s: p.s, b: 1 });
  for (const p of hi) all.push({ f: p.f, s: p.s, b: 2 });
  all.sort((a, b) => a.f - b.f || a.b - b.b);
  const tol = Math.max(1, Math.round(0.03 * fps));
  const out: RawOnset[] = [];
  let i = 0;
  while (i < all.length) {
    const g0 = all[i]!.f;
    const o: RawOnset = { f: g0, lo: 0, mid: 0, hi: 0 };
    let best = -1;
    let j = i;
    while (j < all.length && all[j]!.f - g0 <= tol) {
      const p = all[j]!;
      const wv = p.s * (p.b === 2 ? 0.6 : 1);
      if (p.b === 0) o.lo = Math.max(o.lo, p.s);
      else if (p.b === 1) o.mid = Math.max(o.mid, p.s);
      else o.hi = Math.max(o.hi, p.s);
      if (wv > best) {
        best = wv;
        o.f = p.f;
      }
      j++;
    }
    out.push(o);
    i = j;
  }
  return out;
}

// ===========================================================================
// 3. Tempo
// ===========================================================================

/** Fold a tempo into a comfortable charting range (85–175 BPM). */
export function foldBpm(bpm: number): number {
  let b = bpm;
  while (b >= 175.5 && b / 2 >= 85) b /= 2;
  while (b < 85 && b * 2 <= 175.5) b *= 2;
  return b;
}

interface WeightedTime {
  t: number;
  w: number;
}

/** Circular resultant of onset times at period T (ms): strength 0..1 and phase (ms in [0,T)). */
function resultant(pts: readonly WeightedTime[], T: number): { r: number; phase: number } {
  let c = 0;
  let s = 0;
  let wsum = 0;
  const k = (2 * Math.PI) / T;
  for (const p of pts) {
    const a = p.t * k;
    c += p.w * Math.cos(a);
    s += p.w * Math.sin(a);
    wsum += p.w;
  }
  if (wsum <= 0) return { r: 0, phase: 0 };
  let ph = (Math.atan2(s, c) / k) % T;
  if (ph < 0) ph += T;
  return { r: Math.hypot(c, s) / wsum, phase: ph };
}

/** Refine BPM (±1.5 %) and beat phase from onsets; returns the best grid. */
export function refineTempo(times: readonly number[], weights: readonly number[], bpm0: number): { bpm: number; phaseMs: number; r: number } {
  const pts: WeightedTime[] = times.map((t, i) => ({ t, w: weights[i] ?? 1 }));
  if (pts.length < 4) return { bpm: bpm0, phaseMs: 0, r: 0 };
  const step = 0.005;
  const lo = bpm0 * 0.985;
  const count = Math.ceil((bpm0 * 0.03) / step);
  let best = -1;
  let bestK = 0;
  const rs = new Float64Array(count + 1);
  for (let k = 0; k <= count; k++) {
    const b = lo + k * step;
    const v = resultant(pts, 60000 / b).r;
    rs[k] = v;
    if (v > best) {
      best = v;
      bestK = k;
    }
  }
  let off = 0;
  if (bestK > 0 && bestK < count) {
    const a = rs[bestK - 1]!;
    const c = rs[bestK + 1]!;
    const den = a - 2 * best + c;
    if (den < 0) off = Math.max(-0.5, Math.min(0.5, (0.5 * (a - c)) / den));
  }
  const bpm = lo + (bestK + off) * step;
  const { r, phase } = resultant(pts, 60000 / bpm);
  return { bpm, phaseMs: phase, r };
}

function estimateTempo(f: Features, onsets: RawOnset[], tMs: (fr: number) => number): TempoEstimate {
  const sLo = percentile(f.fluxLo, 0.98) || 1;
  const sMid = percentile(f.fluxMid, 0.98) || 1;
  const sHi = percentile(f.fluxHi, 0.98) || 1;
  const env = new Float32Array(f.frames);
  for (let i = 0; i < f.frames; i++) env[i] = f.fluxLo[i]! / sLo + f.fluxMid[i]! / sMid + (0.5 * f.fluxHi[i]!) / sHi;
  // the autocorrelation looks at most 120 s (from 15 % into the song)
  const maxFrames = Math.round(120 * f.fps);
  const start = env.length > maxFrames ? Math.floor(Math.min(env.length - maxFrames, env.length * 0.15)) : 0;
  const coarse = estimateBpmFromEnvelope(env.subarray(start, start + maxFrames), f.fps, 70, 190);
  const times = onsets.map((o) => tMs(o.f));
  const weights = onsets.map((o) => o.lo + o.mid + 0.4 * o.hi);
  if (!coarse) {
    if (onsets.length < 4) return { bpm: 120, offsetMs: 0, confidence: 0, alternatives: [] };
    // fall back to the median inter-onset interval
    const iois: number[] = [];
    for (let i = 1; i < times.length; i++) iois.push(times[i]! - times[i - 1]!);
    const med = percentile(iois, 0.5);
    const ref = refineTempo(times, weights, foldBpm(60000 / Math.max(med, 200)));
    return finishTempo(ref.bpm, ref.phaseMs, onsets, times, 0.1 * ref.r, []);
  }
  const folded = foldBpm(coarse.bpm);
  const ref = refineTempo(times, weights, folded);
  const alts = new Set<number>();
  for (const a of [folded / 2, folded * 2, ...coarse.alternatives.map(foldBpm)]) {
    const v = Math.round(a * 10) / 10;
    if (v >= 50 && v <= 260 && Math.abs(v - ref.bpm) > 1) alts.add(v);
  }
  const conf = Math.max(0, Math.min(1, 0.5 * coarse.confidence + 0.5 * Math.min(1, ref.r * 2)));
  return finishTempo(ref.bpm, ref.phaseMs, onsets, times, conf, [...alts].slice(0, 4));
}

function finishTempo(bpm: number, phaseMs: number, onsets: RawOnset[], times: number[], confidence: number, alternatives: number[]): TempoEstimate {
  const T = 60000 / bpm;
  // downbeat: which of the 4 beat positions collects the strongest low/mid accents
  const score = [0, 0, 0, 0];
  for (let i = 0; i < onsets.length; i++) {
    const t = times[i]!;
    const k = Math.round((t - phaseMs) / T);
    if (Math.abs(t - (phaseMs + k * T)) > 0.1 * T) continue;
    const o = onsets[i]!;
    score[((k % 4) + 4) % 4]! += o.lo * 1.0 + o.mid * 0.35 + o.hi * 0.1;
  }
  let best = 0;
  for (let k = 1; k < 4; k++) if (score[k]! > score[best]! + 1e-9) best = k;
  const bar = 4 * T;
  let off = (phaseMs + best * T) % bar;
  if (off < 0) off += bar;
  return { bpm: Math.round(bpm * 1000) / 1000, offsetMs: Math.round(off * 10) / 10, confidence: r3(confidence), alternatives };
}

// ===========================================================================
// analyzeAudio
// ===========================================================================

function* analyzeSteps(monoIn: Float32Array, srIn: number, out: { a?: Analysis }): Generator<number, void, void> {
  const { x: mono, sr } = decimate(monoIn, srIn);
  const durationMs = (monoIn.length / srIn) * 1000;
  const holder: { f?: Features } = {};
  for (const p of featureSteps(mono, sr, holder)) yield p * 0.85;
  const f = holder.f!;
  const tMs = (fr: number): number => f.t0Ms + fr * f.frameMs + ONSET_BIAS_MS;

  const raw = mergeBands(pickPeaks(f.fluxLo, f.fps), pickPeaks(f.fluxMid, f.fps), pickPeaks(f.fluxHi, f.fps), f.fps);
  yield 0.88;

  // sustain: tonal mid energy keeps ringing and no new mid onset arrives
  const sus: number[] = new Array(raw.length).fill(0);
  const cent: number[] = new Array(raw.length).fill(0.5);
  const maxSus = Math.round(8 * f.fps);
  for (let i = 0; i < raw.length; i++) {
    const o = raw[i]!;
    const f0 = o.f;
    let peak = 0;
    let cAcc = 0;
    let cW = 0;
    for (let k = f0; k < Math.min(f.frames, f0 + Math.round(0.06 * f.fps)); k++) {
      const tv = f.tonal[k]!;
      if (tv > peak) peak = tv;
      cAcc += f.cent[k]! * tv;
      cW += tv;
    }
    cent[i] = cW > 0 ? cAcc / cW : f.cent[Math.min(f.frames - 1, f0)] ?? 0.5;
    // the sustain ends at the next *tonal* attack (a new pitch), not at drums
    let nextMid = f.frames;
    const lag = Math.max(1, Math.round(0.02 * f.fps));
    for (let j = i + 1; j < raw.length; j++) {
      const fj = raw[j]!.f;
      if (raw[j]!.mid < 0.25) continue;
      const before = f.tonal[Math.max(0, fj - lag)]!;
      let after = 0;
      for (let k = fj; k < Math.min(f.frames, fj + 3 * lag); k++) after = Math.max(after, f.tonal[k]!);
      if (after > 1.6 * before + 1e-9) {
        nextMid = fj;
        break;
      }
    }
    let end = f0;
    if (peak > 1e-7) {
      const lim = Math.min(f.frames, nextMid, f0 + maxSus);
      while (end < lim && f.tonal[end]! >= 0.3 * peak) end++;
    }
    sus[i] = ((end - f0) / f.fps) * 1000;
  }
  yield 0.9;

  const tempo = estimateTempo(f, raw, tMs);
  yield 0.97;

  // loudness every 50 ms (max of the frames in the hop)
  const loudHopMs = 50;
  const per = Math.max(1, Math.round(loudHopMs / f.frameMs));
  const loud: number[] = [];
  for (let i = 0; i < f.frames; i += per) {
    let m = -120;
    for (let k = i; k < Math.min(f.frames, i + per); k++) m = Math.max(m, f.db[k]!);
    loud.push(r1(Math.max(-120, m)));
  }

  out.a = {
    version: 1,
    durationMs: Math.round(durationMs),
    sampleRate: sr,
    tempo,
    onsets: {
      t: raw.map((o) => r1(tMs(o.f))),
      lo: raw.map((o) => r3(o.lo)),
      mid: raw.map((o) => r3(o.mid)),
      hi: raw.map((o) => r3(o.hi)),
      c: cent.map(r3),
      sus: sus.map((v) => Math.round(v)),
    },
    loudHopMs: loudHopMs * (per * f.frameMs / loudHopMs),
    loud,
  };
  yield 1;
}

/** Analyse mono audio synchronously (tests, workers). */
export function analyzeAudio(mono: Float32Array, sampleRate: number): Analysis {
  const out: { a?: Analysis } = {};
  for (const _ of analyzeSteps(mono, sampleRate, out)) {
    /* run to completion */
  }
  return out.a!;
}

/** Same as analyzeAudio, in slices that yield to the event loop (progress + cancel). */
export async function analyzeAudioAsync(mono: Float32Array, sampleRate: number, opts: AnalyzeOptions = {}): Promise<Analysis> {
  const out: { a?: Analysis } = {};
  const slice = opts.sliceMs ?? 12;
  let t0 = now();
  for (const p of analyzeSteps(mono, sampleRate, out)) {
    if (opts.signal?.aborted) throw new Aborted();
    if (now() - t0 >= slice) {
      opts.onProgress?.(p);
      await yieldToLoop();
      if (opts.signal?.aborted) throw new Aborted();
      t0 = now();
    }
  }
  opts.onProgress?.(1);
  return out.a!;
}

function yieldToLoop(): Promise<void> {
  if (typeof MessageChannel !== "undefined") {
    return new Promise((resolve) => {
      const ch = new MessageChannel();
      ch.port1.onmessage = () => {
        ch.port1.close();
        resolve();
      };
      ch.port2.postMessage(0);
    });
  }
  return new Promise((r) => setTimeout(r, 0));
}

/** Suggested preview start (ms): loudest 15 s region, away from the very start. */
export function suggestPreview(a: Analysis, lengthMs = 15000): { startMs: number; durationMs: number } {
  const dur = Math.min(lengthMs, Math.max(1000, a.durationMs - 1000));
  const n = a.loud.length;
  const win = Math.max(1, Math.round(dur / a.loudHopMs));
  if (n <= win) return { startMs: 0, durationMs: Math.max(1000, Math.min(dur, a.durationMs)) };
  let best = -Infinity;
  let bestI = 0;
  let sum = 0;
  for (let i = 0; i < n; i++) {
    sum += a.loud[i]!;
    if (i >= win) sum -= a.loud[i - win]!;
    if (i >= win - 1) {
      const start = i - win + 1;
      const pos = (start * a.loudHopMs) / a.durationMs;
      const v = sum / win - (pos < 0.15 ? 3 : 0); // prefer not to start in the intro
      if (v > best + 1e-9) {
        best = v;
        bestI = start;
      }
    }
  }
  const startMs = Math.round(bestI * a.loudHopMs);
  return { startMs, durationMs: Math.round(Math.min(dur, a.durationMs - startMs)) };
}

// ===========================================================================
// 4. Grid slots
// ===========================================================================

/** Ticks per beat (LCM of 1/8 and 1/3 grids). */
const TPB = 24;

type Band = 0 | 1 | 2;

interface Slot {
  tick: number;
  beat: number;
  ms: number;
  lo: number;
  mid: number;
  hi: number;
  c: number;
  /** sustain in beats */
  sus: number;
  sub: number;
  synth: boolean;
  sal: number;
  band: Band;
  energy: number;
  accent: boolean;
  drop: boolean;
  prange?: number[];
}

function subOf(tick: number): number {
  const r = ((tick % TPB) + TPB) % TPB;
  if (r === 0) return 1;
  if (r % 12 === 0) return 2;
  if (r % 6 === 0) return 4;
  if (r % 8 === 0) return 3;
  if (r % 4 === 0) return 6;
  return 8;
}

function metricBonus(tick: number): number {
  const beat = tick / TPB;
  const inBar = ((beat % 4) + 4) % 4;
  if (tick % TPB === 0) {
    if (Math.abs(inBar) < EPS) return 0.55;
    return Math.abs(inBar - 2) < EPS ? 0.32 : 0.25;
  }
  if (tick % (TPB / 2) === 0) return 0.08;
  return 0;
}

const BAND_W: readonly [number, number, number] = [0.9, 1.0, 0.45];

interface Prepared {
  grid: Grid;
  spb: number;
  slots: Slot[];
  /** energy 0..1 per bar */
  barEnergy: number[];
  firstTick: number;
  lastTick: number;
}

function loudAt(a: Analysis, ms: number): number {
  const i = Math.floor(ms / a.loudHopMs);
  return a.loud[Math.max(0, Math.min(a.loud.length - 1, i))] ?? -120;
}

function prepare(a: Analysis, grid: Grid): Prepared {
  const spb = 60000 / grid.bpm;
  const tickMs = spb / TPB;
  const toTick = (ms: number): number => (ms - grid.offsetMs) / tickMs;
  const tickToMs = (tk: number): number => grid.offsetMs + tk * tickMs;
  const firstTick = Math.ceil(toTick(FIRST_NOTE_MS + 1));
  const lastMs = a.durationMs - 250;
  const lastTick = Math.floor(toTick(lastMs));

  // loudness reference: silence threshold relative to the loud part of the song
  const loudSorted = Float64Array.from(a.loud).sort();
  const pick = (q: number): number => loudSorted[Math.min(loudSorted.length - 1, Math.max(0, Math.floor(q * (loudSorted.length - 1))))] ?? -120;
  const p95 = pick(0.95);
  const p10 = pick(0.1);
  const silence = Math.max(p95 - 40, -100);

  // --- quantize onsets (triplet / 32nd decision per beat)
  const on = a.onsets;
  const n = on.t.length;
  const tolMs = Math.min(38, spb * 0.2);
  const byBeat = new Map<number, number[]>();
  for (let i = 0; i < n; i++) {
    const p = (on.t[i]! - grid.offsetMs) / spb;
    const b = Math.floor(p + 1 / 12); // a little before the beat counts for it
    let arr = byBeat.get(b);
    if (!arr) byBeat.set(b, (arr = []));
    arr.push(i);
  }
  const slotMap = new Map<number, Slot>();
  const addToSlot = (tick: number, i: number): void => {
    if (tick < firstTick || tick > lastTick) return;
    let s = slotMap.get(tick);
    if (!s) {
      s = { tick, beat: tick / TPB, ms: tickToMs(tick), lo: 0, mid: 0, hi: 0, c: 0.5, sus: 0, sub: subOf(tick), synth: false, sal: 0, band: 1, energy: 0.5, accent: false, drop: false };
      slotMap.set(tick, s);
    }
    const prevMax = Math.max(s.lo * BAND_W[0], s.mid * BAND_W[1], s.hi * BAND_W[2]);
    s.lo = Math.max(s.lo, on.lo[i]!);
    s.mid = Math.max(s.mid, on.mid[i]!);
    s.hi = Math.max(s.hi, on.hi[i]!);
    const strength = Math.max(on.lo[i]! * BAND_W[0], on.mid[i]! * BAND_W[1], on.hi[i]! * BAND_W[2]);
    if (strength >= prevMax) s.c = on.c[i]!;
    s.sus = Math.max(s.sus, on.sus[i]! / spb);
  };
  const beats = [...byBeat.keys()].sort((x, y) => x - y);
  for (const b of beats) {
    const idx = byBeat.get(b)!;
    let trip = 0;
    for (const i of idx) {
      const p = (on.t[i]! - grid.offsetMs) / spb;
      const e4 = Math.abs(p - Math.round(p * 4) / 4) * spb;
      const e6 = Math.abs(p - Math.round(p * 6) / 6) * spb;
      if (e4 > 0.07 * spb && e6 < 0.4 * e4) trip++;
    }
    const triplet = trip >= 2 && trip * 2 >= idx.length;
    for (const i of idx) {
      const p = (on.t[i]! - grid.offsetMs) / spb;
      if (triplet) {
        const k = Math.round(p * 6);
        if (Math.abs(p - k / 6) * spb <= tolMs) addToSlot(k * 4, i);
        continue;
      }
      const k4 = Math.round(p * 4);
      const e4 = Math.abs(p - k4 / 4) * spb;
      const k8 = Math.round(p * 8);
      const e8 = Math.abs(p - k8 / 8) * spb;
      if (e4 > 0.07 * spb && e8 < 0.4 * e4 && e8 < 14) addToSlot(k8 * 3, i);
      else if (e4 <= tolMs) addToSlot(k4 * 6, i);
    }
  }

  // --- bar energy: loudness (70 %) + onset density (30 %), smoothed
  const bars = Math.max(1, Math.ceil((lastTick + 1) / (4 * TPB)) + 1);
  const barLoud = new Array<number>(bars).fill(-120);
  const barCount = new Array<number>(bars).fill(0);
  for (let bar = 0; bar < bars; bar++) {
    const t0 = tickToMs(bar * 4 * TPB);
    const t1 = tickToMs((bar + 1) * 4 * TPB);
    let s = 0;
    let c = 0;
    for (let ms = Math.max(0, t0); ms < Math.min(a.durationMs, t1); ms += a.loudHopMs) {
      s += loudAt(a, ms);
      c++;
    }
    barLoud[bar] = c ? s / c : -120;
  }
  for (const s of slotMap.values()) {
    const bar = Math.floor(s.tick / (4 * TPB));
    if (bar >= 0 && bar < bars) barCount[bar]! += 1;
  }
  const maxCount = Math.max(1, percentile(barCount, 0.95));
  // bar loudness relative to the song's own bar distribution (flat songs → all ≈ 1)
  const audible = barLoud.filter((l) => l > silence);
  const bHi = percentile(audible.length ? audible : barLoud, 0.9);
  const bLo = percentile(audible.length ? audible : barLoud, 0.1);
  const bSpan = Math.max(6, bHi - bLo);
  const rawE = barLoud.map((l, i) => 0.7 * Math.max(0, Math.min(1, (l - bHi) / bSpan + 1)) + 0.3 * Math.min(1, barCount[i]! / maxCount));
  const span = Math.max(6, p95 - p10);
  const barEnergy = rawE.map((v, i) => {
    const a0 = rawE[i - 1] ?? v;
    const a2 = rawE[i + 1] ?? v;
    return Math.max(0.05, Math.min(1, 0.25 * a0 + 0.5 * v + 0.25 * a2));
  });
  const dropBars = new Set<number>();
  for (let bar = 4; bar < bars; bar++) {
    let mx = 0;
    let sum = 0;
    let cnt = 0;
    for (let k = Math.max(0, bar - 4); k < bar; k++) {
      mx = Math.max(mx, rawE[k]!);
      sum += rawE[k]!;
      cnt++;
    }
    // a drop is louder than the mean AND than every one of the previous 4 bars
    if (rawE[bar]! - sum / cnt >= 0.22 && rawE[bar]! - mx >= 0.1 && rawE[bar]! >= 0.6) dropBars.add(bar);
  }

  // --- pulse slots on beats / half beats where the music is audible
  for (let tk = Math.ceil(firstTick / (TPB / 2)) * (TPB / 2); tk <= lastTick; tk += TPB / 2) {
    if (slotMap.has(tk)) continue;
    const ms = tickToMs(tk);
    const l = loudAt(a, ms);
    if (l < silence) continue;
    const ln = Math.max(0, Math.min(1, (l - p95) / span + 1));
    const onBeat = tk % TPB === 0;
    slotMap.set(tk, {
      tick: tk,
      beat: tk / TPB,
      ms,
      lo: 0,
      mid: 0,
      hi: 0,
      c: 0.5,
      sus: 0,
      sub: onBeat ? 1 : 2,
      synth: true,
      sal: 0,
      band: onBeat ? 0 : 2,
      energy: 0.5,
      accent: false,
      drop: false,
    });
    const s = slotMap.get(tk)!;
    s.sal = (onBeat ? 0.1 : 0.04) + 0.1 * ln;
  }

  const slots = [...slotMap.values()].sort((x, y) => x.tick - y.tick);
  // salience + band + energy + accents
  const strong: number[] = [];
  for (const s of slots) {
    const bar = Math.max(0, Math.min(bars - 1, Math.floor(s.tick / (4 * TPB))));
    s.energy = barEnergy[bar]!;
    if (!s.synth) {
      const w = [s.lo * BAND_W[0], s.mid * BAND_W[1], s.hi * BAND_W[2]];
      const mx = Math.max(w[0]!, w[1]!, w[2]!);
      s.band = (w[0]! >= mx ? 0 : w[1]! >= mx ? 1 : 2) as Band;
      s.sal = mx + 0.15 * (w[0]! + w[1]! + w[2]! - mx) + metricBonus(s.tick);
      strong.push(s.sal);
    } else {
      s.sal += 0.5 * metricBonus(s.tick);
    }
    if (s.tick % (4 * TPB) === 0 && dropBars.has(bar)) s.drop = true;
  }
  const accentCut = percentile(strong, 0.96);
  for (const s of slots) if (!s.synth && s.sal >= accentCut && s.tick % TPB === 0 && s.lo + s.mid >= 0.8) s.accent = true;
  return { grid, spb, slots, barEnergy, firstTick, lastTick };
}

// ===========================================================================
// 5. Selection
// ===========================================================================

function gapBeats(rule: Rule, a: Slot, b: Slot, spb: number): number {
  const floor = rule.minGapMs / spb;
  const fine = a.sub > 2 || b.sub > 2;
  let g = rule.gap;
  if (fine && rule.runGap < rule.gap && Math.min(a.sal, b.sal) >= rule.runSal) {
    const subs = Math.max(a.sub, b.sub);
    g = subs === 8 ? rule.runGap : subs === 3 || subs === 6 ? Math.max(rule.runGap, 1 / 6) : Math.max(rule.runGap, 0.25);
  }
  return Math.max(g, floor) - EPS;
}

/** Slots allowed for this difficulty, grouped by bar and sorted by salience (precomputed once). */
function eligibleByBar(prep: Prepared, rule: Rule): Map<number, Slot[]> {
  const out = new Map<number, Slot[]>();
  for (const s of prep.slots) {
    if (!rule.subs.has(s.sub)) continue;
    if (s.sub > 2 && s.sal < rule.runSal) continue;
    const bar = Math.floor(s.tick / (4 * TPB));
    let arr = out.get(bar);
    if (!arr) out.set(bar, (arr = []));
    arr.push(s);
  }
  for (const arr of out.values()) arr.sort((x, y) => y.sal - x.sal || x.tick - y.tick);
  return out;
}

function select(prep: Prepared, rule: Rule, byBar: Map<number, Slot[]>, scale: number): Slot[] {
  const barSec = (4 * prep.spb) / 1000;
  const chosen: Slot[] = [];
  const bars = [...byBar.keys()].sort((x, y) => x - y);
  for (const bar of bars) {
    const cand = byBar.get(bar)!;
    const energy = prep.barEnergy[Math.max(0, Math.min(prep.barEnergy.length - 1, bar))]!;
    const k = scale * Math.pow(energy, rule.gamma) * barSec;
    let kk = Math.floor(k);
    if (k - kk > 0.5) kk++;
    const picked: Slot[] = [];
    for (const s of cand) {
      if (picked.length >= kk) break;
      let ok = true;
      for (const p of picked) {
        if (Math.abs(s.beat - p.beat) < gapBeats(rule, s, p, prep.spb)) {
          ok = false;
          break;
        }
      }
      if (ok) picked.push(s);
    }
    for (const p of picked) chosen.push(p);
  }
  chosen.sort((x, y) => x.tick - y.tick);
  const out: Slot[] = [];
  for (const s of chosen) {
    const last = out[out.length - 1];
    if (last && s.beat - last.beat < gapBeats(rule, s, last, prep.spb)) {
      if (s.sal > last.sal) out[out.length - 1] = s;
      continue;
    }
    out.push(s);
  }
  return out;
}

// ===========================================================================
// 6. Lane placement
// ===========================================================================

class Placer {
  readonly half: number;
  private readonly lastOnLane: number[];
  readonly holdUntil: number[];
  private cursor: number;
  private prevC: number | null = null;
  prevLane: number | null = null;
  private prevBeat = -1e9;
  private drumCount = 0;
  private readonly jack: number;

  constructor(
    readonly lanes: number,
    rule: Rule,
    spb: number,
  ) {
    this.half = lanes >> 1;
    this.lastOnLane = new Array<number>(lanes).fill(-1e9);
    this.holdUntil = new Array<number>(lanes).fill(-1e9);
    this.cursor = (lanes - 1) / 2;
    this.jack = Math.max(rule.jackBeats, rule.jackMs / spb, 0.5);
  }

  hand(l: number): number {
    return l < this.half ? 0 : 1;
  }

  free(l: number, beat: number): boolean {
    if (this.holdUntil[l]! >= beat - 0.02) return false;
    return beat - this.lastOnLane[l]! >= this.jack - EPS;
  }

  heldHands(beat: number): Set<number> {
    const s = new Set<number>();
    for (let l = 0; l < this.lanes; l++) if (this.holdUntil[l]! >= beat - 0.02) s.add(this.hand(l));
    return s;
  }

  activeHolds(beat: number): number {
    let c = 0;
    for (let l = 0; l < this.lanes; l++) if (this.holdUntil[l]! >= beat - 0.02) c++;
    return c;
  }

  desired(s: Slot): number {
    const n = this.lanes;
    if (!s.synth && s.band === 1) {
      let d = 0;
      if (this.prevC !== null) {
        const dc = s.c - this.prevC;
        if (Math.abs(dc) < 0.02) d = this.cursor < (n - 1) / 2 ? 1 : -1;
        else d = Math.sign(dc) * (Math.abs(dc) < 0.08 ? 1 : Math.abs(dc) < 0.2 ? 2 : 3);
        if (n === 4) d = Math.max(-2, Math.min(2, d));
      }
      let t = this.cursor + d;
      if (s.prange && s.prange.length >= 3) {
        const w = s.prange;
        let below = 0;
        for (const p of w) below += p < s.c ? 1 : p === s.c ? 0.5 : 0;
        const a = (below / w.length) * (n - 1) * 1.3 - 0.15 * (n - 1);
        t = 0.25 * t + 0.75 * a;
      }
      if (t < 0) t = -t;
      if (t > n - 1) t = 2 * (n - 1) - t;
      return Math.round(Math.max(0, Math.min(n - 1, t)));
    }
    this.drumCount++;
    let pool: number[];
    const left = Array.from({ length: this.half }, (_, i) => i);
    const right = Array.from({ length: n - this.half }, (_, i) => this.half + i);
    if (s.band === 0 && !s.synth) pool = left;
    else if (s.band === 1) pool = right;
    else {
      const h = this.prevLane !== null ? 1 - this.hand(this.prevLane) : 0;
      pool = h === 0 ? left : right;
    }
    const len = pool.length;
    const k = len > 1 ? Math.floor(this.drumCount / 2) % (2 * len - 1) : 0;
    const idx = k < len ? k : 2 * len - 2 - k;
    return pool[pool[0]! >= this.half ? idx : len - 1 - idx]!;
  }

  pick(s: Slot, avoid: ReadonlySet<number> = new Set(), wantHand: number | null = null): number | null {
    const beat = s.beat;
    const target = this.desired(s);
    const fast = beat - this.prevBeat < 0.5 - EPS;
    const held = this.heldHands(beat);
    let best: [number, number, number] | null = null;
    for (let l = 0; l < this.lanes; l++) {
      if (avoid.has(l) || !this.free(l, beat)) continue;
      const h = this.hand(l);
      if (held.has(h)) continue;
      let cost = Math.abs(l - target);
      if (wantHand !== null && h !== wantHand) cost += 10;
      if (fast && this.prevLane !== null && h === this.hand(this.prevLane)) cost += 2.5;
      if (this.prevLane !== null && l === this.prevLane) cost += 0.6;
      const c: [number, number, number] = [cost, Math.abs(l - (this.lanes - 1) / 2), l];
      if (!best || c[0] < best[0] - EPS || (Math.abs(c[0] - best[0]) <= EPS && (c[1] < best[1] - EPS || (Math.abs(c[1] - best[1]) <= EPS && c[2] < best[2])))) best = c;
    }
    return best ? best[2] : null;
  }

  commit(l: number, beat: number, end: number | undefined, s: Slot, primary: boolean): void {
    this.lastOnLane[l] = end ?? beat;
    if (end !== undefined) this.holdUntil[l] = end;
    if (primary) {
      this.cursor = 0.6 * l + 0.4 * this.cursor;
      if (!s.synth && s.band === 1) this.prevC = s.c;
      this.prevLane = l;
      this.prevBeat = beat;
    }
  }
}

interface ChordPlan {
  /** rows with salience above this get a second note */
  sal: number;
  /** max share of rows with chords */
  share: number;
  /** phase 2 (sparse audio): half beats and lower energy rows may take chords too */
  loose: boolean;
}

function place(prep: Prepared, sel: Slot[], diff: Difficulty, lanes: LaneCount, rule: Rule, plan: ChordPlan): ChartNoteDef[] {
  const P = new Placer(lanes, rule, prep.spb);
  const simul = diff === "master" && lanes === 6 ? 3 : rule.simul;
  // centroid neighbourhood for the melodic contour
  const mel = sel.filter((s) => !s.synth && s.band === 1);
  for (const s of sel) {
    if (s.synth || s.band !== 1) continue;
    const w: number[] = [];
    for (const m of mel) if (Math.abs(m.beat - s.beat) <= 8) w.push(m.c);
    if (w.length >= 3) s.prange = w.sort((x, y) => x - y);
  }
  // first beat of each fast run (gap < 1/2 beat), to keep holds out of runs
  const runStart: number[] = new Array(sel.length).fill(Infinity);
  let nextRun = Infinity;
  for (let i = sel.length - 1; i >= 0; i--) {
    if (i + 1 < sel.length && sel[i + 1]!.beat - sel[i]!.beat < 0.5 - EPS) nextRun = sel[i]!.beat;
    runStart[i] = nextRun;
  }
  const notes: ChartNoteDef[] = [];
  // hold candidates: the most sustained tonal rows (best first), at most holdShare of the rows
  const holdsMax = Math.max(1, Math.ceil(rule.holdShare * sel.length));
  const holdCand = sel
    .filter((s) => !s.synth && (s.band === 1 || s.mid >= 0.5 * Math.max(s.lo, s.hi)) && s.sus >= rule.holdMin - EPS)
    .sort((x, y) => y.sus * (0.5 + y.mid) - x.sus * (0.5 + x.mid) || x.tick - y.tick)
    .slice(0, holdsMax);
  const holdSet = new Set(holdCand.map((s) => s.tick));
  let bigLast = -1e9;
  let chords = 0;
  for (let i = 0; i < sel.length; i++) {
    const s = sel[i]!;
    const b = s.beat;
    const next = i + 1 < sel.length ? sel[i + 1]!.beat : b + 8;
    const prevB = i > 0 ? sel[i - 1]!.beat : -1e9;
    const accent = (s.drop && s.energy >= 0.55) || (s.accent && s.energy >= 0.75);
    // ---- hold?
    let holdEnd: number | undefined;
    if (holdSet.has(s.tick) && P.activeHolds(b) === 0) {
      let L = Math.min(s.sus, rule.holdMax);
      if (diff === "easy") L = Math.min(L, next - b - 1);
      else L = Math.min(L, Math.max(0, runStart[i]! - b - 0.5));
      const q = diff === "easy" ? 2 : 4;
      const end = Math.floor((b + L) * q + EPS) / q;
      if (end - b >= Math.min(rule.holdMin, 1) - EPS) holdEnd = end;
    }
    const lane = P.pick(s);
    if (lane === null) continue;
    let type: NoteType = "tap";
    const minBigGap = diff === "easy" ? 32 : 16;
    if (holdEnd !== undefined) {
      type = "hold";
    } else if (accent && b - bigLast >= minBigGap - EPS && b - prevB >= 0.5 - EPS && next - b >= 0.5 - EPS) {
      type = "big";
      bigLast = b;
    } else if ((diff === "hard" || diff === "expert" || diff === "master") && s.tick % (TPB / 2) !== 0) {
      type = "small";
    } else if (s.band === 2 || (s.tick % TPB !== 0 && s.band !== 1)) {
      type = "alt";
    }
    const note: ChartNoteDef = { beat: b, lane, type };
    if (type === "hold") note.endBeat = holdEnd;
    notes.push(note);
    P.commit(lane, b, note.endBeat, s, true);
    // ---- chord (second/third note on the other hand)
    if (simul >= 2 && type !== "hold") {
      const room = simul - P.activeHolds(b + 0.01) - 1;
      const onGrid = plan.loose ? s.tick % (TPB / 2) === 0 && next - b >= 0.5 - EPS && b - prevB >= 0.5 - EPS : s.tick % TPB === 0;
      const strongRow = accent || (s.sal > plan.sal && onGrid && s.energy >= (plan.loose ? 0.35 : 0.75));
      if (room > 0 && strongRow && chords < plan.share * (i + 1) + 1) {
        const used = new Set([lane]);
        const other = 1 - P.hand(lane);
        const l2 = P.pick(s, used, other);
        if (l2 !== null && P.hand(l2) === other) {
          notes.push({ beat: b, lane: l2, type: type === "big" ? "big" : type === "small" ? "small" : "alt" });
          P.commit(l2, b, undefined, s, false);
          used.add(l2);
          chords++;
          if (room > 1 && type === "big" && s.drop) {
            const l3 = P.pick(s, used, null);
            if (l3 !== null) {
              notes.push({ beat: b, lane: l3, type: "alt" });
              P.commit(l3, b, undefined, s, false);
            }
          }
        }
      }
    }
  }
  return notes;
}

// ===========================================================================
// 7. Play rules (mirror of tools/charts/validate.mjs) and density
// ===========================================================================

function toMsFn(chart: ChartFile): (beat: number) => number {
  const bpm = chart.timing.bpms.find((p) => p.beat === 0)?.bpm ?? chart.timing.bpms[0]!.bpm;
  return (beat) => chart.timing.offsetMs + (beat * 60000) / bpm;
}

/** Average notes/s exactly as tools/charts/validate.mjs computes it. */
export function chartNps(chart: ChartFile): number {
  const toMs = toMsFn(chart);
  if (chart.notes.length === 0) return 0;
  let first = Infinity;
  let last = -Infinity;
  for (const n of chart.notes) {
    const t = toMs(n.beat);
    first = Math.min(first, t);
    last = Math.max(last, n.type === "hold" && n.endBeat !== undefined ? toMs(n.endBeat) : t);
  }
  return chart.notes.length / Math.max(1e-3, (last - first) / 1000);
}

/**
 * Play rules of tools/charts/validate.mjs (first 1.5 s, holds, overlaps, 1/8-beat
 * jacks, simultaneous notes per difficulty). Returns error strings (pt-BR).
 */
export function checkPlayRules(chart: ChartFile): string[] {
  const errs: string[] = [];
  const toMs = toMsFn(chart);
  const bpm = chart.timing.bpms.find((p) => p.beat === 0)?.bpm ?? chart.timing.bpms[0]!.bpm;
  const notes = chart.notes
    .map((n) => ({ ...n, t: toMs(n.beat), e: n.type === "hold" && n.endBeat !== undefined ? toMs(n.endBeat) : undefined }))
    .sort((a, b) => a.t - b.t || a.lane - b.lane);
  const jackMs = (0.5 * 60000) / bpm;
  const lastOnLane = new Array<number>(chart.lanes).fill(-Infinity);
  const holdEnd = new Array<number>(chart.lanes).fill(-Infinity);
  const maxSimul = MAX_SIMUL[chart.difficulty];
  for (let i = 0; i < notes.length; i++) {
    const n = notes[i]!;
    const q = `beat ${n.beat} faixa ${n.lane}`;
    if (n.t < FIRST_NOTE_MS) errs.push(`${q}: nota nos primeiros 1,5 s`);
    if (n.t <= holdEnd[n.lane]! + 1e-6) errs.push(`${q}: dentro de um hold`);
    if (n.t - lastOnLane[n.lane]! < 1) errs.push(`${q}: sobreposição`);
    else if (n.t - lastOnLane[n.lane]! < jackMs - 0.5) errs.push(`${q}: repetição mais rápida que 1/8`);
    lastOnLane[n.lane] = n.e ?? n.t;
    if (n.e !== undefined) holdEnd[n.lane] = n.e;
    let starting = 0;
    for (let k = i; k < notes.length && notes[k]!.t - n.t <= 2; k++) starting++;
    let held = 0;
    for (let l = 0; l < chart.lanes; l++) if (l !== n.lane && holdEnd[l]! >= n.t - 2 && !(n.e !== undefined && l === n.lane)) held++;
    let same = 0;
    for (let k = i; k < notes.length && notes[k]!.t - n.t <= 2; k++) if (notes[k]!.e !== undefined && notes[k]!.lane !== n.lane) same++;
    for (let k = i - 1; k >= 0 && n.t - notes[k]!.t <= 2; k--) if (notes[k]!.e !== undefined) same++;
    const simul = starting + held - same;
    if (simul > maxSimul) errs.push(`${q}: ${simul} notas simultâneas (máx. ${maxSimul})`);
  }
  return errs;
}

/** Drop notes that break the play rules (safety net; normally a no-op). */
function repair(chart: ChartFile): void {
  for (let pass = 0; pass < 4; pass++) {
    const bad = new Set<string>();
    for (const e of checkPlayRules(chart)) {
      const m = /^beat ([\d.e+-]+) faixa (\d+)/.exec(e);
      if (m) bad.add(`${Number(m[1])}/${Number(m[2])}`);
    }
    for (const e of validateChart(chart)) {
      const m = /^notes\[(\d+)\]/.exec(e);
      const n = m ? chart.notes[Number(m[1])] : undefined;
      if (n) bad.add(`${n.beat}/${n.lane}`);
    }
    if (bad.size === 0) return;
    chart.notes = chart.notes.filter((n) => !bad.has(`${n.beat}/${n.lane}`));
  }
}

// ===========================================================================
// 8. generateCharts
// ===========================================================================

function lanesFor(diff: Difficulty, o: GenerateOptions): LaneCount {
  if (diff === "expert") return o.lanesExpert ?? 4;
  if (diff === "master") return o.lanesMaster ?? 6;
  return 4;
}

/** Max share of chord rows when the audio is too sparse for the target density. */
const MAX_CHORD_SHARE: Readonly<Record<Difficulty, number>> = { easy: 0, normal: 0.15, hard: 0.25, expert: 0.45, master: 0.6 };

function* buildChartSteps(prep: Prepared, diff: Difficulty, lanes: LaneCount, o: GenerateOptions, out: { r?: GeneratedChart }): Generator<void, void, void> {
  const rule = RULES[diff];
  const byBar = eligibleByBar(prep, rule);
  const base: Omit<ChartFile, "notes" | "level"> = {
    format: "luminote-chart",
    version: 1,
    songId: o.songId,
    difficulty: diff,
    lanes,
    author: o.author ?? "NoteX Auto-Chart",
    speedMultiplier: SPEED_MULTIPLIER[diff],
    timing: { offsetMs: Math.round(prep.grid.offsetMs * 10) / 10, bpms: [{ beat: 0, bpm: prep.grid.bpm }] },
  };
  const make = (scale: number, plan: ChordPlan): { chart: ChartFile; nps: number } => {
    const sel = select(prep, rule, byBar, scale);
    const notes = place(prep, sel, diff, lanes, rule, plan);
    const chart: ChartFile = { ...base, level: rule.level[0], notes };
    return { chart, nps: notes.length ? chartNps(chart) : 0 };
  };
  let best: { chart: ChartFile; nps: number } | null = null;
  let bestErr = Infinity;
  const consider = (r: { chart: ChartFile; nps: number }): void => {
    if (r.chart.notes.length === 0) return;
    const inBand = r.nps >= rule.band[0] && r.nps <= rule.band[1];
    const err = Math.abs(r.nps - rule.nps) - (inBand ? 100 : 0);
    if (err < bestErr - 1e-12) {
      bestErr = err;
      best = r;
    }
  };
  // phase 1: how many rows per bar (official chord share)
  const plan1: ChordPlan = { sal: rule.chordSal, share: rule.chordShare, loose: false };
  let lo = 0.2;
  let hi = 40;
  let saturated = true;
  for (let it = 0; it < 36; it++) {
    const mid = (lo + hi) / 2;
    const r = make(mid, plan1);
    consider(r);
    if (r.nps < rule.nps) lo = mid;
    else {
      hi = mid;
      saturated = false;
    }
    yield;
    if (Math.abs(r.nps - rule.nps) < 0.03) break;
  }
  // phase 2 (sparse audio): all rows, more two-hand chords until the band is reached
  const cur = best as { chart: ChartFile; nps: number } | null;
  if (saturated && MAX_CHORD_SHARE[diff] > rule.chordShare && (!cur || cur.nps < rule.band[0])) {
    let clo = 0; // chord salience cut: lower = more chords
    let chi = 3;
    for (let it = 0; it < 18; it++) {
      const cut = (clo + chi) / 2;
      const r = make(40, { sal: cut, share: MAX_CHORD_SHARE[diff], loose: true });
      consider(r);
      if (r.nps < rule.nps) chi = cut;
      else clo = cut;
      yield;
      if (Math.abs(r.nps - rule.nps) < 0.03) break;
    }
  }
  const found = best as { chart: ChartFile; nps: number } | null;
  if (!found) throw new Error("Não encontramos ritmo suficiente nesta faixa para criar um chart.");
  const chart = found.chart;
  repair(chart);
  if (chart.notes.length === 0) throw new Error("Não encontramos ritmo suficiente nesta faixa para criar um chart.");
  chart.notes.sort((x, y) => x.beat - y.beat || x.lane - y.lane);
  const nps = chartNps(chart);
  const [lvLo, lvHi] = rule.level;
  chart.level = nps >= (rule.band[0] + rule.band[1]) / 2 ? lvHi : lvLo;
  const [rlo, rhi] = LEVEL_RANGES[diff];
  chart.level = Math.max(rlo, Math.min(rhi, chart.level));
  const errs = validateChart(chart);
  if (errs.length) throw new Error(`Chart ${diff} inválido: ${errs[0]}`);
  const stars = Math.round(rateChart(parseChart(chart)) * 10) / 10;
  const warnings: string[] = [];
  if (nps < rule.band[0] - 1e-9 || nps > rule.band[1] + 1e-9) {
    warnings.push(`densidade ${nps.toFixed(2)} notas/s fora da faixa oficial ${rule.band[0]}–${rule.band[1]} (pouco ritmo detectado)`);
  }
  const ref: ChartRef = { difficulty: diff, level: chart.level, lanes, file: `${diff}.lnchart`, noteCount: chart.notes.length, stars };
  out.r = { chart, ref, nps, warnings };
}

function* generateSteps(a: Analysis, grid: Grid, o: GenerateOptions, out: GeneratedChart[]): Generator<number, void, void> {
  if (!(grid.bpm >= 10 && grid.bpm <= 1000)) throw new Error("BPM inválido");
  const g: Grid = { bpm: grid.bpm, offsetMs: grid.offsetMs };
  // beat 0 must not be negative in time: move the offset forward by whole bars
  const bar = (4 * 60000) / g.bpm;
  while (g.offsetMs < 0) g.offsetMs += bar;
  const prep = prepare(a, g);
  const diffs = o.difficulties ?? DIFFICULTIES;
  for (let i = 0; i < diffs.length; i++) {
    const d = diffs[i]!;
    const holder: { r?: GeneratedChart } = {};
    for (const _ of buildChartSteps(prep, d, lanesFor(d, o), o, holder)) yield i / diffs.length;
    out.push(holder.r!);
  }
}

/**
 * Generate charts for an analysed song on the given grid (BPM + offset of beat 0,
 * normally the detected tempo possibly adjusted by the player). Deterministic.
 */
export function generateCharts(a: Analysis, grid: Grid, o: GenerateOptions): GeneratedChart[] {
  const out: GeneratedChart[] = [];
  for (const _ of generateSteps(a, grid, o, out)) {
    /* run to completion */
  }
  return out;
}

/** generateCharts in slices that yield to the event loop (same result). */
export async function generateChartsAsync(a: Analysis, grid: Grid, o: GenerateOptions, opts: AnalyzeOptions = {}): Promise<GeneratedChart[]> {
  const out: GeneratedChart[] = [];
  const slice = opts.sliceMs ?? 12;
  let t0 = now();
  for (const p of generateSteps(a, grid, o, out)) {
    if (opts.signal?.aborted) throw new Aborted();
    if (now() - t0 >= slice) {
      opts.onProgress?.(p);
      await yieldToLoop();
      t0 = now();
    }
  }
  opts.onProgress?.(1);
  return out;
}

/** Beat grid helper for previews/metronome: times (ms) of beats in [fromMs, toMs]. */
export function beatTimes(grid: Grid, fromMs: number, toMs: number): number[] {
  const spb = 60000 / grid.bpm;
  const out: number[] = [];
  let k = Math.ceil((fromMs - grid.offsetMs) / spb);
  for (let t = grid.offsetMs + k * spb; t <= toMs; t = grid.offsetMs + ++k * spb) out.push(t);
  return out;
}

/**
 * Adjust a grid from taps (song ms of each tap, ≥ 4): BPM by least squares when
 * there are ≥ 8 consistent taps, phase by the circular mean of the residuals.
 */
export function gridFromTaps(taps: readonly number[], grid: Grid): Grid {
  if (taps.length < 4) return grid;
  let bpm = grid.bpm;
  if (taps.length >= 8) {
    const n = taps.length;
    let sx = 0;
    let sy = 0;
    let sxx = 0;
    let sxy = 0;
    for (let i = 0; i < n; i++) {
      sx += i;
      sy += taps[i]!;
      sxx += i * i;
      sxy += i * taps[i]!;
    }
    const interval = (n * sxy - sx * sy) / (n * sxx - sx * sx);
    // taps define the tempo when they are steady (no tap off its fit by 20 % of a beat)
    if (interval > 200 && interval < 1500) {
      let dev = 0;
      const a0 = (sy - interval * sx) / n;
      for (let i = 0; i < n; i++) dev = Math.max(dev, Math.abs(taps[i]! - (a0 + interval * i)));
      if (dev < 0.2 * interval) bpm = 60000 / interval;
    }
  }
  const T = 60000 / bpm;
  const { phase } = resultant(
    taps.map((t) => ({ t, w: 1 })),
    T,
  );
  // keep the downbeat closest to the previous offset
  let off = phase;
  const bar = 4 * T;
  let bestOff = off;
  let bestD = Infinity;
  for (let k = -4; k <= 8; k++) {
    const c = off + k * T;
    const d = Math.abs(c - grid.offsetMs);
    if (c >= 0 && d < bestD) {
      bestD = d;
      bestOff = c;
    }
  }
  off = ((bestOff % bar) + bar) % bar;
  return { bpm: Math.round(bpm * 1000) / 1000, offsetMs: Math.round(off * 10) / 10 };
}
