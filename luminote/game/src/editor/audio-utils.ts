/**
 * Pure audio helpers for the editor (tested in Node):
 *  - Peaks: min/max per bucket with a mip chain for zooming the waveform.
 *  - encodeWav(): 16-bit PCM WAV slice (used to test-play from the playhead
 *    through the real PlayController, which always starts at songMs 0).
 */

export interface PeakLevel {
  /** samples per bucket */
  spb: number;
  min: Float32Array;
  max: Float32Array;
}

export class Peaks {
  readonly levels: PeakLevel[] = [];
  readonly sampleRate: number;
  readonly length: number;
  /** Largest absolute sample value (for display normalisation). */
  readonly peak: number;

  /** `mono` audio; base bucket of `baseSpb` samples; halves until ≤ 64 buckets. */
  constructor(mono: Float32Array, sampleRate: number, baseSpb = 128) {
    this.sampleRate = sampleRate;
    this.length = mono.length;
    const n = Math.max(1, Math.ceil(mono.length / baseSpb));
    const min = new Float32Array(n);
    const max = new Float32Array(n);
    for (let b = 0; b < n; b++) {
      let lo = 1;
      let hi = -1;
      const end = Math.min(mono.length, (b + 1) * baseSpb);
      for (let i = b * baseSpb; i < end; i++) {
        const v = mono[i]!;
        if (v < lo) lo = v;
        if (v > hi) hi = v;
      }
      if (lo > hi) lo = hi = 0;
      min[b] = lo;
      max[b] = hi;
    }
    this.levels.push({ spb: baseSpb, min, max });
    let pk = 0;
    for (let b = 0; b < n; b++) pk = Math.max(pk, -min[b]!, max[b]!);
    this.peak = pk;
    let cur = this.levels[0]!;
    while (cur.min.length > 64) {
      const m = Math.ceil(cur.min.length / 2);
      const nmin = new Float32Array(m);
      const nmax = new Float32Array(m);
      for (let i = 0; i < m; i++) {
        const a = 2 * i;
        const b = Math.min(a + 1, cur.min.length - 1);
        nmin[i] = Math.min(cur.min[a]!, cur.min[b]!);
        nmax[i] = Math.max(cur.max[a]!, cur.max[b]!);
      }
      cur = { spb: cur.spb * 2, min: nmin, max: nmax };
      this.levels.push(cur);
    }
  }

  /** Finest level whose bucket is ≥ `samplesPerPixel` / 2 (≤ 2 buckets per pixel). */
  levelFor(samplesPerPixel: number): PeakLevel {
    let best = this.levels[0]!;
    for (const l of this.levels) {
      if (l.spb <= samplesPerPixel) best = l;
      else break;
    }
    return best;
  }

  /** min/max over [ms0, ms1). Returns [min, max]. */
  range(ms0: number, ms1: number, spp: number, out: [number, number]): [number, number] {
    const lvl = this.levelFor(spp);
    const b0 = Math.max(0, Math.floor((ms0 / 1000) * this.sampleRate / lvl.spb));
    const b1 = Math.min(lvl.min.length, Math.ceil((ms1 / 1000) * this.sampleRate / lvl.spb));
    let lo = 0;
    let hi = 0;
    for (let b = b0; b < b1; b++) {
      if (lvl.min[b]! < lo) lo = lvl.min[b]!;
      if (lvl.max[b]! > hi) hi = lvl.max[b]!;
    }
    out[0] = lo;
    out[1] = hi;
    return out;
  }
}

/** Encode channels [start, end) (sample indexes) as a 16-bit PCM WAV file. */
export function encodeWav(channels: readonly Float32Array[], sampleRate: number, start = 0, end = channels[0]?.length ?? 0): Uint8Array {
  const nch = Math.max(1, Math.min(2, channels.length));
  const s0 = Math.max(0, Math.floor(start));
  const s1 = Math.max(s0, Math.min(channels[0]?.length ?? 0, Math.floor(end)));
  const frames = s1 - s0;
  const dataBytes = frames * nch * 2;
  const buf = new ArrayBuffer(44 + dataBytes);
  const v = new DataView(buf);
  const str = (o: number, s: string): void => {
    for (let i = 0; i < s.length; i++) v.setUint8(o + i, s.charCodeAt(i));
  };
  str(0, "RIFF");
  v.setUint32(4, 36 + dataBytes, true);
  str(8, "WAVE");
  str(12, "fmt ");
  v.setUint32(16, 16, true);
  v.setUint16(20, 1, true);
  v.setUint16(22, nch, true);
  v.setUint32(24, sampleRate, true);
  v.setUint32(28, sampleRate * nch * 2, true);
  v.setUint16(32, nch * 2, true);
  v.setUint16(34, 16, true);
  str(36, "data");
  v.setUint32(40, dataBytes, true);
  let o = 44;
  for (let i = s0; i < s1; i++) {
    for (let c = 0; c < nch; c++) {
      const x = channels[Math.min(c, channels.length - 1)]![i]!;
      const s = x < -1 ? -1 : x > 1 ? 1 : x;
      v.setInt16(o, s < 0 ? s * 0x8000 : s * 0x7fff, true);
      o += 2;
    }
  }
  return new Uint8Array(buf);
}
