/**
 * Deterministic synthetic music for the auto-chart tests: kick / snare / hats
 * on a beat grid plus optional sustained tones (hold candidates).
 */

export interface DrumOptions {
  bpm: number;
  seconds: number;
  sampleRate?: number;
  /** ms of the first beat (a downbeat). */
  offsetMs?: number;
  /** hats on 8ths (default) or 16ths. */
  hats?: 8 | 16 | 0;
  /** add 2-beat sustained tones every 2 bars on beat 1 (mid band). */
  pads?: boolean;
  /** silent intro (ms) before the music starts (beats before it are muted). */
  introMs?: number;
  /** first N bars: hats only (quiet build-up), then the full kit (a "drop"). */
  buildUpBars?: number;
}

function lcg(seed: number): () => number {
  let s = seed >>> 0;
  return () => {
    s = (Math.imul(s, 1664525) + 1013904223) >>> 0;
    return s / 4294967296 - 0.5;
  };
}

/** Times (ms) of every beat in the track (beat k at offset + k·60000/bpm). */
export function beatGrid(o: DrumOptions): number[] {
  const spb = 60000 / o.bpm;
  const out: number[] = [];
  for (let t = o.offsetMs ?? 0; t < o.seconds * 1000; t += spb) out.push(t);
  return out;
}

export function drumTrack(o: DrumOptions): { samples: Float32Array; sampleRate: number } {
  const sr = o.sampleRate ?? 22050;
  const n = Math.round(o.seconds * sr);
  const x = new Float32Array(n);
  const rnd = lcg(12345);
  const spb = 60000 / o.bpm;
  const off = o.offsetMs ?? 0;
  const intro = o.introMs ?? 0;
  const add = (startMs: number, len: number, fn: (i: number, t: number) => number): void => {
    const s0 = Math.round((startMs / 1000) * sr);
    for (let i = 0; i < len && s0 + i < n; i++) if (s0 + i >= 0) x[s0 + i]! += fn(i, i / sr);
  };
  const kick = (ms: number): void =>
    add(ms, Math.round(0.18 * sr), (_i, t) => {
      const f = 50 + 70 * Math.exp(-t * 30);
      return 0.8 * Math.exp(-t * 18) * Math.sin(2 * Math.PI * f * t + 0);
    });
  const snare = (ms: number): void =>
    add(ms, Math.round(0.14 * sr), (_i, t) => Math.exp(-t * 28) * (0.45 * rnd() * 2 + 0.25 * Math.sin(2 * Math.PI * 190 * t)));
  let hp = 0;
  let prev = 0;
  const hat = (ms: number): void =>
    add(ms, Math.round(0.035 * sr), (_i, t) => {
      const w = rnd() * 2;
      hp = 0.95 * (hp + w - prev);
      prev = w;
      return 0.18 * Math.exp(-t * 90) * hp;
    });
  const pad = (ms: number, lenMs: number, f: number): void =>
    add(ms, Math.round((lenMs / 1000) * sr), (i, t) => {
      const env = Math.min(1, t / 0.01) * Math.min(1, (lenMs / 1000 - t) / 0.05);
      return 0.22 * env * (Math.sin(2 * Math.PI * f * t) + 0.5 * Math.sin(2 * Math.PI * f * 2 * t) + 0.25 * Math.sin(2 * Math.PI * f * 3 * t)) + 0 * i;
    });
  const hats = o.hats ?? 8;
  const notes = [392, 440, 523.25, 587.33, 659.25, 523.25, 440, 349.23];
  for (let k = 0; ; k++) {
    const t = off + k * spb;
    if (t >= o.seconds * 1000 - 200) break;
    if (t < intro) continue;
    const inBar = k % 4;
    const full = k >= (o.buildUpBars ?? 0) * 4;
    if (full && (inBar === 0 || inBar === 2)) kick(t);
    if (full && (inBar === 1 || inBar === 3)) snare(t);
    if (hats) for (let h = 0; h < hats / 4; h++) hat(t + (h * spb * 4) / hats);
    if (o.pads && inBar === 0 && k % 8 === 0) pad(t, spb * 2, notes[(k / 8) % notes.length]!);
  }
  let peak = 0;
  for (let i = 0; i < n; i++) peak = Math.max(peak, Math.abs(x[i]!));
  if (peak > 0.98) for (let i = 0; i < n; i++) x[i] = (x[i]! / peak) * 0.98;
  return { samples: x, sampleRate: sr };
}
