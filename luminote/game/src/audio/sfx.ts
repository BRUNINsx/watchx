/**
 * Procedural sound effects, synthesized once at start-up (no audio files).
 *
 * Every sound is mono, starts and ends at zero (short fades: no clicks) and is
 * peak-normalized to a fixed level ≤ −3 dBFS. Hitsounds sit at −3 dBFS, UI
 * sounds lower so they never dominate the music. Pure functions of the sample
 * rate (deterministic noise), so they are unit-tested in Node.
 */

import type { SfxName } from "../contracts";

export type SynthName = SfxName | "click-hi" | "click-lo";

const TAU = Math.PI * 2;
const db = (d: number) => Math.pow(10, d / 20);

/** Peak level (linear) per sound. All ≤ −3 dBFS. */
export const SFX_PEAK: Readonly<Record<SynthName, number>> = {
  "hit-soft": db(-3.5),
  "hit-clap": db(-3.5),
  "hit-crystal": db(-4),
  "hit-big": db(-3),
  "ui-tap": db(-14),
  "ui-back": db(-14),
  "ui-select": db(-12),
  "ui-confirm": db(-9),
  "ui-swipe": db(-16),
  "result-rank": db(-6),
  count: db(-8),
  "click-hi": db(-5),
  "click-lo": db(-7),
};

/** Deterministic noise (LCG) so every build sounds identical. */
function makeNoise(seed: number): () => number {
  let s = seed >>> 0;
  return () => {
    s = (Math.imul(s, 1664525) + 1013904223) >>> 0;
    return (s / 4294967296) * 2 - 1;
  };
}

/** RBJ biquad (band-pass constant 0 dB peak gain / high-pass), coefficients updatable per sample. */
class Biquad {
  private b0 = 0;
  private b1 = 0;
  private b2 = 0;
  private a1 = 0;
  private a2 = 0;
  private x1 = 0;
  private x2 = 0;
  private y1 = 0;
  private y2 = 0;
  constructor(private readonly sr: number) {}
  bandpass(freq: number, q: number): this {
    const w = (TAU * Math.min(freq, this.sr * 0.45)) / this.sr;
    const alpha = Math.sin(w) / (2 * q);
    const a0 = 1 + alpha;
    this.b0 = alpha / a0;
    this.b1 = 0;
    this.b2 = -alpha / a0;
    this.a1 = (-2 * Math.cos(w)) / a0;
    this.a2 = (1 - alpha) / a0;
    return this;
  }
  highpass(freq: number, q = Math.SQRT1_2): this {
    const w = (TAU * freq) / this.sr;
    const alpha = Math.sin(w) / (2 * q);
    const cw = Math.cos(w);
    const a0 = 1 + alpha;
    this.b0 = (1 + cw) / 2 / a0;
    this.b1 = -(1 + cw) / a0;
    this.b2 = (1 + cw) / 2 / a0;
    this.a1 = (-2 * cw) / a0;
    this.a2 = (1 - alpha) / a0;
    return this;
  }
  run(x: number): number {
    const y = this.b0 * x + this.b1 * this.x1 + this.b2 * this.x2 - this.a1 * this.y1 - this.a2 * this.y2;
    this.x2 = this.x1;
    this.x1 = x;
    this.y2 = this.y1;
    this.y1 = y;
    return y;
  }
}

/** Linear attack ramp then exponential decay. */
function ad(t: number, attack: number, tau: number): number {
  if (t < 0) return 0;
  return (t < attack ? t / attack : 1) * Math.exp(-Math.max(0, t - attack) / tau);
}

/** Remove DC, fade edges and normalize to `peak`. */
function finish(x: Float32Array, sr: number, peak: number, fadeInMs = 0.6, fadeOutMs = 6): Float32Array {
  let mean = 0;
  for (let i = 0; i < x.length; i++) mean += x[i]!;
  mean /= x.length || 1;
  const fi = Math.max(1, Math.round((fadeInMs / 1000) * sr));
  const fo = Math.max(1, Math.round((fadeOutMs / 1000) * sr));
  let max = 0;
  for (let i = 0; i < x.length; i++) {
    let v = x[i]! - mean;
    if (i < fi) v *= i / fi;
    const fromEnd = x.length - 1 - i;
    if (fromEnd < fo) v *= fromEnd / fo;
    x[i] = v;
    const a = v < 0 ? -v : v;
    if (a > max) max = a;
  }
  if (max > 0) {
    const k = peak / max;
    for (let i = 0; i < x.length; i++) x[i]! *= k;
  }
  return x;
}

function buf(sr: number, seconds: number): Float32Array {
  return new Float32Array(Math.max(1, Math.round(sr * seconds)));
}

function softPluck(sr: number): Float32Array {
  const x = buf(sr, 0.16);
  const f = 784; // G5
  const noise = makeNoise(11);
  const hp = new Biquad(sr).bandpass(3200, 0.9);
  for (let i = 0; i < x.length; i++) {
    const t = i / sr;
    let v = Math.sin(TAU * f * t) * ad(t, 0.0015, 0.045);
    v += 0.35 * Math.sin(TAU * 2 * f * t) * ad(t, 0.001, 0.022);
    v += 0.12 * Math.sin(TAU * 3.01 * f * t) * ad(t, 0.001, 0.012);
    v += 0.25 * hp.run(noise()) * ad(t, 0.0003, 0.003);
    x[i] = v;
  }
  return finish(x, sr, SFX_PEAK["hit-soft"]);
}

function clap(sr: number): Float32Array {
  const x = buf(sr, 0.2);
  const noise = makeNoise(23);
  const bp = new Biquad(sr).bandpass(1400, 1.1);
  const bp2 = new Biquad(sr).bandpass(2600, 1.4);
  const bursts = [0, 0.009, 0.018];
  for (let i = 0; i < x.length; i++) {
    const t = i / sr;
    let e = 0;
    for (const b of bursts) e += ad(t - b, 0.0005, 0.0045);
    e += 0.55 * ad(t - 0.026, 0.001, 0.045);
    const n = noise();
    x[i] = (bp.run(n) + 0.5 * bp2.run(n)) * e;
  }
  return finish(x, sr, SFX_PEAK["hit-clap"]);
}

function crystalBell(sr: number): Float32Array {
  const x = buf(sr, 0.42);
  const fc = 1568; // G6
  const fm = fc * 3.5;
  for (let i = 0; i < x.length; i++) {
    const t = i / sr;
    const index = 2.0 * Math.exp(-t / 0.05) + 0.25;
    let v = Math.sin(TAU * fc * t + index * Math.sin(TAU * fm * t)) * ad(t, 0.001, 0.13);
    v += 0.28 * Math.sin(TAU * fc * 2.76 * t) * ad(t, 0.001, 0.05);
    v += 0.18 * Math.sin(TAU * fc * 0.5 * t) * ad(t, 0.002, 0.09);
    x[i] = v;
  }
  return finish(x, sr, SFX_PEAK["hit-crystal"], 0.6, 12);
}

function bigHit(sr: number): Float32Array {
  const x = buf(sr, 0.45);
  const noise = makeNoise(37);
  const hp = new Biquad(sr).highpass(2500);
  let phase = 0;
  for (let i = 0; i < x.length; i++) {
    const t = i / sr;
    const f = 52 + 130 * Math.exp(-t / 0.028);
    phase += (TAU * f) / sr;
    let v = 0.95 * Math.sin(phase) * ad(t, 0.001, 0.13);
    v += 0.45 * hp.run(noise()) * ad(t, 0.0005, 0.012);
    const fc = 1046.5; // C6 bell layer
    v += 0.3 * Math.sin(TAU * fc * t + 1.2 * Math.exp(-t / 0.08) * Math.sin(TAU * fc * 2 * t)) * ad(t, 0.002, 0.2);
    v += 0.15 * Math.sin(TAU * 1568 * t) * ad(t, 0.002, 0.12);
    x[i] = Math.tanh(1.4 * v);
  }
  return finish(x, sr, SFX_PEAK["hit-big"], 0.6, 15);
}

function blip(sr: number, seconds: number, f0: number, f1: number, tau: number, peak: number, harmonic = 0.15): Float32Array {
  const x = buf(sr, seconds);
  let phase = 0;
  for (let i = 0; i < x.length; i++) {
    const t = i / sr;
    const f = f0 * Math.pow(f1 / f0, Math.min(1, t / seconds));
    phase += (TAU * f) / sr;
    x[i] = (Math.sin(phase) + harmonic * Math.sin(2 * phase)) * ad(t, 0.0015, tau);
  }
  return finish(x, sr, peak, 1.5, 8);
}

function uiSelect(sr: number): Float32Array {
  const x = buf(sr, 0.14);
  for (let i = 0; i < x.length; i++) {
    const t = i / sr;
    x[i] = Math.sin(TAU * 1318.5 * t) * ad(t, 0.0015, 0.02) + 0.9 * Math.sin(TAU * 1760 * t) * ad(t - 0.04, 0.0015, 0.03);
  }
  return finish(x, sr, SFX_PEAK["ui-select"], 1.5, 10);
}

function uiConfirm(sr: number): Float32Array {
  const x = buf(sr, 0.6);
  const notes = [1046.5, 1318.5, 1568, 2093];
  for (let i = 0; i < x.length; i++) {
    const t = i / sr;
    let v = 0;
    notes.forEach((f, k) => {
      const tt = t - k * 0.045;
      if (tt < 0) return;
      v += (Math.sin(TAU * f * tt) + 0.25 * Math.sin(TAU * 2 * f * tt)) * ad(tt, 0.002, 0.16) * (k === 3 ? 0.6 : 1);
    });
    x[i] = v;
  }
  return finish(x, sr, SFX_PEAK["ui-confirm"], 1, 25);
}

function swipe(sr: number): Float32Array {
  const T = 0.28;
  const x = buf(sr, T);
  const noise = makeNoise(51);
  const bp = new Biquad(sr);
  for (let i = 0; i < x.length; i++) {
    const t = i / sr;
    if ((i & 15) === 0) bp.bandpass(400 * Math.pow(7.5, t / T), 1.6);
    const e = Math.pow(Math.sin((Math.PI * t) / T), 2);
    x[i] = bp.run(noise()) * e;
  }
  return finish(x, sr, SFX_PEAK["ui-swipe"], 2, 20);
}

function shimmer(sr: number): Float32Array {
  const x = buf(sr, 1.7);
  const rnd = makeNoise(77);
  const partials: { f: number; a: number; at: number; tau: number; ph: number; delay: number }[] = [];
  for (let k = 0; k < 14; k++) {
    partials.push({
      f: 2000 + (rnd() * 0.5 + 0.5) * 5500,
      a: 0.25 + (rnd() * 0.5 + 0.5) * 0.35,
      at: 0.005 + (rnd() * 0.5 + 0.5) * 0.03,
      tau: 0.25 + (rnd() * 0.5 + 0.5) * 0.6,
      ph: (rnd() * 0.5 + 0.5) * TAU,
      delay: (rnd() * 0.5 + 0.5) * 0.25,
    });
  }
  const chord = [880, 1108.7, 1318.5, 1760];
  for (let i = 0; i < x.length; i++) {
    const t = i / sr;
    let v = 0;
    for (const p of partials) v += p.a * Math.sin(TAU * p.f * t + p.ph) * ad(t - p.delay, p.at, p.tau);
    for (let k = 0; k < chord.length; k++) v += 0.5 * Math.sin(TAU * chord[k]! * t) * ad(t - k * 0.03, 0.01, 0.45);
    x[i] = v;
  }
  return finish(x, sr, SFX_PEAK["result-rank"], 2, 80);
}

function countTick(sr: number): Float32Array {
  const x = buf(sr, 0.08);
  for (let i = 0; i < x.length; i++) {
    const t = i / sr;
    x[i] = (Math.sin(TAU * 1200 * t) + 0.35 * Math.sin(TAU * 2410 * t) * ad(t, 0.0005, 0.008)) * ad(t, 0.001, 0.016);
  }
  return finish(x, sr, SFX_PEAK.count, 1, 8);
}

function click(sr: number, f: number, peak: number, seed: number): Float32Array {
  const x = buf(sr, 0.035);
  const noise = makeNoise(seed);
  const hp = new Biquad(sr).highpass(4000);
  for (let i = 0; i < x.length; i++) {
    const t = i / sr;
    x[i] = Math.sin(TAU * f * t) * ad(t, 0.0004, 0.006) + 0.3 * hp.run(noise()) * ad(t, 0.0002, 0.0015);
  }
  return finish(x, sr, peak, 0.4, 4);
}

/** Synthesize every sound for a sample rate. ~0.3 MB at 48 kHz, a few ms of CPU. */
export function synthesizeSfx(sampleRate: number): Record<SynthName, Float32Array> {
  const sr = sampleRate;
  return {
    "hit-soft": softPluck(sr),
    "hit-clap": clap(sr),
    "hit-crystal": crystalBell(sr),
    "hit-big": bigHit(sr),
    "ui-tap": blip(sr, 0.05, 1760, 1700, 0.012, SFX_PEAK["ui-tap"]),
    "ui-back": blip(sr, 0.09, 1100, 700, 0.03, SFX_PEAK["ui-back"]),
    "ui-select": uiSelect(sr),
    "ui-confirm": uiConfirm(sr),
    "ui-swipe": swipe(sr),
    "result-rank": shimmer(sr),
    count: countTick(sr),
    "click-hi": click(sr, 2093, SFX_PEAK["click-hi"], 5),
    "click-lo": click(sr, 1568, SFX_PEAK["click-lo"], 6),
  };
}
