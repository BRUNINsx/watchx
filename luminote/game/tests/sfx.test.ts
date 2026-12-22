import { describe, expect, it } from "vitest";
import { SFX_PEAK, SYNTH_NAMES, sfxVariation, synthesizeSfx } from "../src/audio/sfx";

const SR = 48000;
const data = synthesizeSfx(SR);
const peakOf = (x: Float32Array) => x.reduce((m, v) => Math.max(m, Math.abs(v)), 0);

describe("sfx sound set (docs/SFX.md)", () => {
  it("hitsounds reach their level within 3 ms of sample 0 (tight timing)", () => {
    for (const name of SYNTH_NAMES.filter((n) => n.startsWith("hit-") || n.startsWith("click-"))) {
      const x = data[name];
      const p = peakOf(x);
      const first = x.findIndex((v) => Math.abs(v) >= p * 0.5);
      expect(first / SR, name).toBeLessThan(0.003);
      expect(x.length / SR, name).toBeLessThan(0.6);
    }
  });

  it("menu sounds stay well under the hitsounds and the music", () => {
    for (const name of SYNTH_NAMES.filter((n) => n.startsWith("ui-"))) {
      expect(SFX_PEAK[name], name).toBeLessThanOrEqual(Math.pow(10, -11 / 20));
    }
  });

  it("menu sounds are soft: little energy above 4 kHz", () => {
    for (const name of SYNTH_NAMES.filter((n) => n.startsWith("ui-") || n.startsWith("result-"))) {
      const x = data[name];
      // energy of a first difference ≈ high-frequency weighting; compare with a 4 kHz sine at the same RMS
      let e = 0;
      let d = 0;
      for (let i = 1; i < x.length; i++) {
        e += x[i]! * x[i]!;
        d += (x[i]! - x[i - 1]!) ** 2;
      }
      const brightness = Math.sqrt(d / e) * SR / (2 * Math.PI); // ≈ RMS frequency (Hz)
      expect(brightness, name).toBeLessThan(2500);
    }
  });

  it("variation: hits barely move, hover/tap walk D-major pentatonic", () => {
    let seed = 7;
    const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
    for (let k = 0; k < 200; k++) {
      const v = sfxVariation("hit-soft", rnd);
      expect(Math.abs(1200 * Math.log2(v.rate))).toBeLessThanOrEqual(3.001);
      expect(Math.abs(20 * Math.log10(v.gain))).toBeLessThanOrEqual(0.401);
      expect(sfxVariation("click-hi", rnd)).toEqual({ rate: 1, gain: 1 });
    }
    // ui-hover is rendered on D6 (midi 86); every played note must be D, E, F#, A or B
    const seen = new Set<number>();
    for (let k = 0; k < 200; k++) {
      const midi = 86 + 12 * Math.log2(sfxVariation("ui-hover", rnd).rate);
      const pc = ((Math.round(midi) % 12) + 12) % 12;
      expect([2, 4, 6, 9, 11], `pc ${pc}`).toContain(pc);
      expect(Math.abs(midi - Math.round(midi))).toBeLessThan(0.08);
      seen.add(Math.round(midi));
    }
    expect(seen.size).toBeGreaterThanOrEqual(4);
  });
});
