import { describe, expect, it } from "vitest";
import { BLINK, BlinkScheduler, Spring, accentVars, beatBob, beatPulse, mulberry32 } from "../src/ui/character/anim";

/** Run `fn(t, dt)` from 0 to `dur` at `fps`. */
function run(fps: number, dur: number, fn: (t: number, dt: number) => void): void {
  const dt = 1 / fps;
  const n = Math.round(dur * fps);
  for (let i = 1; i <= n; i++) fn(i * dt, dt);
}

describe("idol springs", () => {
  it("are frame-rate independent for a constant target", () => {
    const end = (fps: number) => {
      const s = new Spring(7, 0.25);
      s.x = -3;
      s.v = 20;
      run(fps, 2, (_t, dt) => s.step(5, dt));
      return [s.x, s.v];
    };
    const a = end(30), b = end(60), c = end(144);
    expect(b[0]).toBeCloseTo(a[0]!, 9);
    expect(c[0]).toBeCloseTo(a[0]!, 9);
    expect(c[1]).toBeCloseTo(a[1]!, 7);
  });

  it("stay close across frame rates for a moving target and settle", () => {
    const trace = (fps: number) => {
      const s = new Spring(8.5, 0.28);
      const out: number[] = [];
      run(fps, 3, (t, dt) => {
        s.step(Math.sin(t * 3) * 4, dt);
        if (Math.abs(t * 10 - Math.round(t * 10)) < 1e-6) out.push(s.x);
      });
      return out;
    };
    const a = trace(30), b = trace(120);
    expect(a.length).toBe(b.length);
    for (let i = 0; i < a.length; i++) expect(Math.abs(a[i]! - b[i]!)).toBeLessThan(0.35);
    const s = new Spring(10, 1);
    run(60, 3, (_t, dt) => s.step(1, dt));
    expect(s.x).toBeCloseTo(1, 4);
  });
});

describe("idol blink scheduler", () => {
  it("gives the same curve whatever the frame rate", () => {
    const sample = (fps: number) => {
      const b = new BlinkScheduler(mulberry32(42));
      const at: number[] = [];
      run(fps, 40, (t) => {
        const v = b.value(t);
        if (Math.abs(t * 20 - Math.round(t * 20)) < 1e-6) at.push(v);
      });
      return at;
    };
    const a = sample(20), b = sample(60), c = sample(240);
    for (const other of [b, c]) {
      expect(other.length).toBe(a.length);
      for (let i = 0; i < a.length; i++) expect(Math.abs(other[i]! - a[i]!)).toBeLessThan(1e-6);
    }
    expect(a.some((v) => v > 0.5)).toBe(true);
  });

  it("blinks every 2–6 s with occasional double blinks", () => {
    const b = new BlinkScheduler(mulberry32(7));
    const starts: number[] = [];
    let was = false;
    let doubles = 0;
    run(240, 400, (t) => {
      const closed = b.value(t) > 0.5;
      if (closed && !was) starts.push(t);
      was = closed;
    });
    for (let i = 1; i < starts.length; i++) {
      const gap = starts[i]! - starts[i - 1]!;
      if (gap < 1) {
        doubles++;
        expect(gap).toBeLessThan(BLINK.close + BLINK.hold + BLINK.open + BLINK.gap + 0.05);
      } else {
        expect(gap).toBeGreaterThan(BLINK.min - 0.01);
        expect(gap).toBeLessThan(BLINK.max + 0.6);
      }
    }
    expect(starts.length).toBeGreaterThan(60);
    expect(doubles).toBeGreaterThan(3);
  });
});

describe("idol helpers", () => {
  it("beat curves are continuous across the beat wrap", () => {
    expect(Math.abs(beatBob(0.9999) - beatBob(0))).toBeLessThan(1e-3);
    expect(Math.abs(beatPulse(0.9999) - beatPulse(0))).toBeLessThan(1e-2);
    expect(beatPulse(0)).toBe(1);
    expect(beatPulse(0.5)).toBe(0);
  });
  it("derives accent variants", () => {
    const v = accentVars("#5EE6D8");
    expect(v.a).toBe("#5ee6d8");
    expect(v.l).toMatch(/^#[0-9a-f]{6}$/);
    expect(accentVars("nope").a).toBe("#ff4fa3");
  });
});
