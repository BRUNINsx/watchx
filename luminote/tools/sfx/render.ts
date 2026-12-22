/**
 * Render every synthesized SFX to WAV + a listening contact sheet.
 *
 *   cd luminote/game && npx vite-node ../tools/sfx/render.ts [outDir]
 *
 * Writes <outDir>/<name>.wav (48 kHz mono, float → 16-bit) and
 * luminote/design/sfx-preview.wav: every sound in order, 0.45 s apart, with the
 * hover/tap pentatonic walk demonstrated (6 plays each, as the engine would vary
 * them). Then run tools/sfx/analyze.py on outDir for peak/RMS/centroid/clicks.
 */
// @ts-nocheck — Node-only dev script (outside the app tsconfig)
import { mkdirSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { sfxVariation, synthesizeSfx } from "../../game/src/audio/sfx";

const here = dirname(fileURLToPath(import.meta.url));
const SR = 48000;
const outDir = resolve(process.argv[2] ?? join(here, ".out"));
const previewPath = resolve(here, "../../design/sfx-preview.wav");

function wav(samples: Float32Array, sr: number): Buffer {
  const b = Buffer.alloc(44 + samples.length * 2);
  b.write("RIFF", 0);
  b.writeUInt32LE(36 + samples.length * 2, 4);
  b.write("WAVEfmt ", 8);
  b.writeUInt32LE(16, 16);
  b.writeUInt16LE(1, 20);
  b.writeUInt16LE(1, 22);
  b.writeUInt32LE(sr, 24);
  b.writeUInt32LE(sr * 2, 28);
  b.writeUInt16LE(2, 32);
  b.writeUInt16LE(16, 34);
  b.write("data", 36);
  b.writeUInt32LE(samples.length * 2, 40);
  for (let i = 0; i < samples.length; i++) {
    const v = Math.max(-1, Math.min(1, samples[i]));
    b.writeInt16LE(Math.round(v * 32767), 44 + i * 2);
  }
  return b;
}

/** Linear-interpolated resample (what playbackRate does). */
function atRate(x: Float32Array, rate: number, gain: number): Float32Array {
  const n = Math.floor((x.length - 1) / rate);
  const y = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    const p = i * rate;
    const k = Math.floor(p);
    const f = p - k;
    y[i] = gain * (x[k] * (1 - f) + (x[k + 1] ?? 0) * f);
  }
  return y;
}

const t0 = performance.now();
const data = synthesizeSfx(SR);
const ms = performance.now() - t0;
mkdirSync(outDir, { recursive: true });
let total = 0;
for (const [name, x] of Object.entries(data)) {
  writeFileSync(join(outDir, `${name}.wav`), wav(x, SR));
  total += x.length;
}
console.log(`synthesized ${Object.keys(data).length} sounds in ${ms.toFixed(0)} ms; ${(total / SR).toFixed(2)} s, ${((total * 4) / 1024).toFixed(0)} KiB as Float32`);

// Contact sheet: menu flow first, then gameplay. Each entry: [name, plays, gap s]
const ORDER: [string, number, number][] = [
  ["ui-hover", 6, 0.18], ["ui-tap", 6, 0.22], ["ui-select", 1, 0], ["ui-back", 1, 0], ["ui-swipe", 1, 0],
  ["ui-toggle-on", 1, 0], ["ui-toggle-off", 1, 0], ["ui-tick", 8, 0.07], ["ui-open", 1, 0], ["ui-close", 1, 0],
  ["ui-error", 1, 0], ["ui-confirm", 1, 0], ["ui-start", 1, 0], ["count", 3, 0.5],
  ["hit-soft", 8, 0.166], ["hit-clap", 8, 0.166], ["hit-crystal", 8, 0.166], ["hit-big", 2, 0.333], ["hit-release", 2, 0.25],
  ["click-hi", 1, 0.5], ["click-lo", 3, 0.5],
  ["result-reveal", 1, 0], ["result-rank", 1, 0],
];
const parts: Float32Array[] = [];
const gap = (s: number) => new Float32Array(Math.round(s * SR));
parts.push(gap(0.3));
for (const [name, plays, every] of ORDER) {
  const base = data[name];
  if (!base) throw new Error(`missing ${name}`);
  if (plays === 1) {
    const v = sfxVariation(name);
    parts.push(atRate(base, v.rate, v.gain));
  } else {
    const len = Math.round(every * SR * (plays - 1)) + base.length + SR;
    const mix = new Float32Array(len);
    for (let p = 0; p < plays; p++) {
      const v = sfxVariation(name);
      const y = atRate(base, v.rate, v.gain);
      const at = Math.round(p * every * SR);
      for (let i = 0; i < y.length && at + i < len; i++) mix[at + i] += y[i];
    }
    let end = mix.length;
    while (end > 1 && Math.abs(mix[end - 1]) < 1e-5) end--;
    parts.push(mix.slice(0, end));
  }
  parts.push(gap(0.45));
}
const sheetLen = parts.reduce((a, p) => a + p.length, 0);
const sheet = new Float32Array(sheetLen);
let o = 0;
for (const p of parts) {
  sheet.set(p, o);
  o += p.length;
}
mkdirSync(dirname(previewPath), { recursive: true });
writeFileSync(previewPath, wav(sheet, SR));
console.log(`contact sheet ${(sheetLen / SR).toFixed(1)} s → ${previewPath}`);
