/**
 * Tempo tools for the chart editor (pure, no DOM — tested in Node):
 *  - onsetEnvelope(): half-wave rectified log-energy flux on two bands.
 *  - estimateBpm(): autocorrelation of the onset envelope scored with a comb of
 *    multiples (sub-frame precision), 60–200 BPM, with confidence and phase.
 *  - TapTempo: BPM from taps (least squares over the last taps).
 */

export interface BpmEstimate {
  bpm: number;
  /** 0..1, how clearly the envelope repeats at this period. */
  confidence: number;
  /** ms of the first beat-aligned onset (phase), usable as timing.offsetMs. */
  offsetMs: number;
  /** Other plausible tempi (e.g. half/double), best first. */
  alternatives: number[];
}

export interface EstimateOptions {
  minBpm?: number;
  maxBpm?: number;
  /** Analyse at most this many seconds (from `startSec`). Default 90. */
  maxSeconds?: number;
  startSec?: number;
}

/** Hop of the onset envelope in seconds (~5 ms). */
export const ENVELOPE_HOP_SEC = 0.005;

/**
 * Onset strength envelope (one value per hop). `samples` is mono audio.
 * Returns the envelope and its frame rate (frames per second).
 */
export function onsetEnvelope(samples: Float32Array, sampleRate: number, startSec = 0, maxSeconds = Infinity): { env: Float32Array; fps: number } {
  const hop = Math.max(1, Math.round(sampleRate * ENVELOPE_HOP_SEC));
  const start = Math.max(0, Math.min(samples.length, Math.floor(startSec * sampleRate)));
  const end = Math.min(samples.length, start + Math.floor(Math.min(maxSeconds, 1e6) * sampleRate));
  const frames = Math.max(0, Math.floor((end - start) / hop));
  const env = new Float32Array(frames);
  // one-pole low-pass at ~200 Hz splits the signal into a low and a high band
  const a = Math.exp((-2 * Math.PI * 200) / sampleRate);
  let lp = 0;
  let prevLo = 0;
  let prevHi = 0;
  const C = 1000;
  for (let f = 0; f < frames; f++) {
    let eLo = 0;
    let eHi = 0;
    const s0 = start + f * hop;
    for (let i = s0; i < s0 + hop; i++) {
      const x = samples[i]!;
      lp = (1 - a) * x + a * lp;
      const hi = x - lp;
      eLo += lp * lp;
      eHi += hi * hi;
    }
    const lLo = Math.log1p((C * eLo) / hop);
    const lHi = Math.log1p((C * eHi) / hop);
    const d = Math.max(0, lLo - prevLo) + Math.max(0, lHi - prevHi);
    prevLo = lLo;
    prevHi = lHi;
    env[f] = d;
  }
  return { env, fps: 1 / (hop / sampleRate) };
}

/** Linear interpolation into an array at a fractional index (0 outside). */
function lerpAt(arr: Float64Array, x: number): number {
  const i = Math.floor(x);
  if (i < 0 || i + 1 >= arr.length) return 0;
  const t = x - i;
  return arr[i]! * (1 - t) + arr[i + 1]! * t;
}

const COMB = 8;

/** Estimate the tempo of mono audio. Returns null for silence / too-short audio. */
export function estimateBpm(samples: Float32Array, sampleRate: number, opts: EstimateOptions = {}): BpmEstimate | null {
  const minBpm = opts.minBpm ?? 60;
  const maxBpm = opts.maxBpm ?? 200;
  const { env, fps } = onsetEnvelope(samples, sampleRate, opts.startSec ?? 0, opts.maxSeconds ?? 90);
  return estimateBpmFromEnvelope(env, fps, minBpm, maxBpm, opts.startSec ?? 0);
}

export function estimateBpmFromEnvelope(env: Float32Array, fps: number, minBpm = 60, maxBpm = 200, startSec = 0): BpmEstimate | null {
  const n = env.length;
  const maxLag = Math.ceil(((60 / minBpm) * fps * COMB) + 2);
  if (n < (60 / minBpm) * fps * 4) return null;
  // mean-removed envelope
  let mean = 0;
  for (let i = 0; i < n; i++) mean += env[i]!;
  mean /= n;
  const e = new Float64Array(n);
  let energy = 0;
  for (let i = 0; i < n; i++) {
    const v = env[i]! - mean;
    e[i] = v;
    energy += v * v;
  }
  if (energy <= 1e-9) return null;
  const L = Math.min(maxLag, n - 1);
  const ac = new Float64Array(L + 1);
  for (let lag = 1; lag <= L; lag++) {
    let s = 0;
    for (let i = lag; i < n; i++) s += e[i]! * e[i - lag]!;
    ac[lag] = s / energy;
  }
  ac[0] = 1;

  // comb score at fine BPM steps
  const step = 0.05;
  const count = Math.floor((maxBpm - minBpm) / step) + 1;
  const scores = new Float64Array(count);
  let best = -Infinity;
  for (let k = 0; k < count; k++) {
    const bpm = minBpm + k * step;
    const lag = (60 / bpm) * fps;
    let s = 0;
    let m = 0;
    for (let j = 1; j <= COMB; j++) {
      const x = lag * j;
      if (x >= L) break;
      s += lerpAt(ac, x);
      m++;
    }
    const v = m > 0 ? s / m : 0;
    scores[k] = v;
    if (v > best) best = v;
  }
  if (!(best > 0)) return null;

  // local maxima
  const peaks: { bpm: number; score: number }[] = [];
  for (let k = 1; k < count - 1; k++) {
    const v = scores[k]!;
    if (v >= scores[k - 1]! && v > scores[k + 1]! && v > best * 0.5) {
      // parabolic refinement
      const a = scores[k - 1]!;
      const c = scores[k + 1]!;
      const den = a - 2 * v + c;
      const off = den !== 0 ? (0.5 * (a - c)) / den : 0;
      peaks.push({ bpm: minBpm + (k + Math.max(-0.5, Math.min(0.5, off))) * step, score: v });
    }
  }
  if (peaks.length === 0) return null;
  peaks.sort((p, q) => q.score - p.score);
  // octave resolution: among near-best candidates prefer the fastest one
  // (a half-tempo candidate scores the same as the true tempo on its multiples).
  const near = peaks.filter((p) => p.score >= peaks[0]!.score * 0.9);
  near.sort((p, q) => q.bpm - p.bpm);
  const chosen = near[0]!;

  // confidence: how much the peak stands out from the typical score
  const sorted = Array.from(scores).sort((x, y) => x - y);
  const median = sorted[Math.floor(sorted.length / 2)]!;
  const confidence = Math.max(0, Math.min(1, (chosen.score - median) / (Math.abs(chosen.score) + 0.15)));

  const bpm = Math.round(chosen.bpm * 100) / 100;
  const offsetMs = startSec * 1000 + estimatePhaseMs(env, fps, bpm);
  const alternatives = peaks
    .filter((p) => Math.abs(p.bpm - chosen.bpm) > 1)
    .slice(0, 3)
    .map((p) => Math.round(p.bpm * 10) / 10);
  return { bpm, confidence, offsetMs, alternatives };
}

/** Phase (ms in [0, period)) where onsets line up best with a beat grid at `bpm`. */
export function estimatePhaseMs(env: Float32Array, fps: number, bpm: number): number {
  const period = (60 / bpm) * fps; // frames
  const steps = Math.max(8, Math.ceil(period * 2));
  let bestPhase = 0;
  let best = -Infinity;
  const arr = new Float64Array(env);
  for (let s = 0; s < steps; s++) {
    const ph = (s / steps) * period;
    let sum = 0;
    for (let x = ph; x < arr.length - 1; x += period) {
      // small tolerance window: max over ±1 frame
      const i = Math.round(x);
      sum += Math.max(arr[i] ?? 0, arr[i - 1] ?? 0, arr[i + 1] ?? 0);
    }
    if (sum > best) {
      best = sum;
      bestPhase = ph;
    }
  }
  return (bestPhase / fps) * 1000;
}

/** Mix an AudioBuffer-like set of channels to mono. */
export function mixToMono(channels: readonly Float32Array[]): Float32Array {
  if (channels.length === 1) return channels[0]!;
  const n = channels[0]?.length ?? 0;
  const out = new Float32Array(n);
  const k = 1 / channels.length;
  for (const ch of channels) for (let i = 0; i < n; i++) out[i]! += ch[i]! * k;
  return out;
}

/** Tap tempo: keeps the last taps; restarts after a 2 s pause. */
export class TapTempo {
  private taps: number[] = [];
  constructor(
    private readonly maxTaps = 16,
    private readonly resetMs = 2000,
  ) {}

  /** Register a tap (ms timestamp). Returns the current BPM estimate or null (needs ≥ 2 taps). */
  tap(nowMs: number): number | null {
    const last = this.taps[this.taps.length - 1];
    if (last !== undefined && nowMs - last > this.resetMs) this.taps = [];
    this.taps.push(nowMs);
    if (this.taps.length > this.maxTaps) this.taps.shift();
    return this.bpm();
  }

  get count(): number {
    return this.taps.length;
  }

  reset(): void {
    this.taps = [];
  }

  /** Least-squares slope of tap index vs time → interval → BPM. */
  bpm(): number | null {
    const t = this.taps;
    const n = t.length;
    if (n < 2) return null;
    let sx = 0;
    let sy = 0;
    let sxx = 0;
    let sxy = 0;
    for (let i = 0; i < n; i++) {
      sx += i;
      sy += t[i]!;
      sxx += i * i;
      sxy += i * t[i]!;
    }
    const den = n * sxx - sx * sx;
    const interval = den !== 0 ? (n * sxy - sx * sy) / den : t[1]! - t[0]!;
    if (!(interval > 0)) return null;
    return 60000 / interval;
  }
}
