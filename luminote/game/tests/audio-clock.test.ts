import { describe, expect, it } from "vitest";
import { AnchoredClock, OutputMapper, type ClockContext } from "../src/audio/clock";
import { SFX_PEAK, synthesizeSfx } from "../src/audio/sfx";

/**
 * Fake AudioContext: the device renders `blockMs` per callback, currentTime
 * jumps by one block at each callback (like Android), output latency `latMs`.
 * True heard context time at perf p = (p − p0)/1000 − latency.
 * getOutputTimestamp() reports the pair from the last callback with jitter.
 */
class FakeCtx implements ClockContext {
  perf = 1000;
  state = "running";
  baseLatency = 0.01;
  outputLatency = 0.03;
  private rnd = 1;
  constructor(
    public blockMs = 10,
    public latMs = 40,
    public jitterMs = 1,
    public timestamps = true,
    private p0 = 1000,
  ) {}
  private noise(): number {
    this.rnd = (this.rnd * 16807) % 2147483647;
    return (this.rnd / 2147483647) * 2 - 1;
  }
  get lastCallbackPerf(): number {
    return this.p0 + Math.floor((this.perf - this.p0) / this.blockMs) * this.blockMs;
  }
  get currentTime(): number {
    // rendered up to the end of the next block
    return (this.lastCallbackPerf - this.p0 + this.blockMs) / 1000;
  }
  trueHeard(p: number): number {
    return (p - this.p0) / 1000 - this.latMs / 1000;
  }
  getOutputTimestamp: ClockContext["getOutputTimestamp"] = () => {
    if (!this.timestamps) return { contextTime: 0, performanceTime: 0 };
    const cb = this.lastCallbackPerf + this.noise() * this.jitterMs;
    return { contextTime: Math.max(1e-6, this.trueHeard(this.lastCallbackPerf)), performanceTime: cb };
  };
}

function run(ctx: FakeCtx, clock: AnchoredClock, mapper: OutputMapper, fromPerf: number, toPerf: number, stepMs: number, onFrame: (v: number, p: number) => void) {
  for (let p = fromPerf; p <= toPerf; p += stepMs) {
    ctx.perf = p;
    mapper.sample(p);
    onFrame(clock.nowMs(), p);
  }
}

describe("OutputMapper + AnchoredClock", () => {
  it("tracks the heard time within ~1 ms with getOutputTimestamp, monotonic, no block steps", () => {
    const ctx = new FakeCtx(10, 40, 1);
    const mapper = new OutputMapper(ctx, () => ctx.perf);
    const clock = new AnchoredClock(mapper, () => ctx.perf);
    ctx.perf = 1500;
    mapper.sample(ctx.perf, true);
    // song time 0 heard at true heard ctx 0.6 s
    clock.run(0, 0.6);
    let prev = -Infinity;
    let maxErr = 0;
    let minStep = Infinity;
    let maxStep = 0;
    run(ctx, clock, mapper, 1500, 6500, 16.667, (v, p) => {
      expect(v).toBeGreaterThanOrEqual(prev);
      const truth = (ctx.trueHeard(p) - 0.6) * 1000;
      if (p > 2500) {
        maxErr = Math.max(maxErr, Math.abs(v - truth));
        if (prev > -Infinity) {
          minStep = Math.min(minStep, v - prev);
          maxStep = Math.max(maxStep, v - prev);
        }
      }
      prev = v;
    });
    expect(maxErr).toBeLessThan(1.5);
    // frame-to-frame increments stay ≈ 16.7 ms (no 10 ms block staircase)
    expect(minStep).toBeGreaterThan(14);
    expect(maxStep).toBeLessThan(19.5);
    expect(mapper.source).toBe("timestamp");
    // perfToSongMs for an input 7 ms before the frame
    const p = ctx.perf - 7;
    expect(Math.abs(clock.perfToSongMs(p) - (ctx.trueHeard(p) - 0.6) * 1000)).toBeLessThan(1.5);
  });

  it("fallback (no timestamps) uses currentTime − latency with a peak-hold envelope", () => {
    const ctx = new FakeCtx(20, 40, 0, false); // baseLatency + outputLatency = 40 ms = true latency
    const mapper = new OutputMapper(ctx, () => ctx.perf);
    const clock = new AnchoredClock(mapper, () => ctx.perf);
    ctx.perf = 1200;
    mapper.sample(ctx.perf, true);
    clock.run(0, 0.2);
    let prev = -Infinity;
    let maxErr = 0;
    run(ctx, clock, mapper, 1200, 5000, 16.667, (v, p) => {
      expect(v).toBeGreaterThanOrEqual(prev);
      prev = v;
      if (p > 2000) maxErr = Math.max(maxErr, Math.abs(v - (ctx.trueHeard(p) - 0.2) * 1000 - 20));
    });
    expect(mapper.source).toBe("fallback");
    // currentTime is one block ahead of the device position: the estimate is
    // offset by ≤ one block (constant, calibrated by audioOffset), and smooth.
    expect(maxErr).toBeLessThan(12);
  });

  it("re-anchors on a large jump and never goes backwards while playing", () => {
    const ctx = new FakeCtx(10, 40, 0.5);
    const mapper = new OutputMapper(ctx, () => ctx.perf);
    const clock = new AnchoredClock(mapper, () => ctx.perf);
    ctx.perf = 1500;
    mapper.sample(1500, true);
    clock.run(0, 0.6);
    let prev = -Infinity;
    run(ctx, clock, mapper, 1500, 3000, 16, (v) => {
      expect(v).toBeGreaterThanOrEqual(prev);
      prev = v;
    });
    ctx.latMs = 240; // e.g. switched to Bluetooth: heard time jumps 200 ms back
    run(ctx, clock, mapper, 3016, 4000, 16, (v) => {
      expect(v).toBeGreaterThanOrEqual(prev);
      prev = v;
    });
    expect(mapper.reanchors).toBeGreaterThanOrEqual(1);
    // after the freeze the clock follows the new (later) heard time
    ctx.perf = 4500;
    const truth = (ctx.trueHeard(4500) - 0.6) * 1000;
    expect(Math.abs(clock.nowMs() - truth)).toBeLessThan(2);
  });

  it("pause holds the time; resume continues from it (continuity)", () => {
    const ctx = new FakeCtx(10, 40, 0.5);
    const mapper = new OutputMapper(ctx, () => ctx.perf);
    const clock = new AnchoredClock(mapper, () => ctx.perf);
    ctx.perf = 1500;
    mapper.sample(1500, true);
    clock.run(-2000, mapper.heardCtxAt(1500));
    run(ctx, clock, mapper, 1500, 4000, 16, () => undefined);
    const at = clock.nowMs();
    clock.hold(at);
    ctx.perf = 9000;
    expect(clock.nowMs()).toBe(at);
    expect(clock.perfToSongMs(8000)).toBe(at);
    expect(clock.playing).toBe(false);
    // resume exactly as the engine does: anchor `at` at the heard time now
    mapper.sample(9000, true);
    clock.run(at, mapper.heardCtxAt(9000));
    expect(Math.abs(clock.nowMs() - at)).toBeLessThan(0.5);
    ctx.perf = 9100;
    expect(clock.nowMs() - at).toBeGreaterThan(98);
    expect(clock.nowMs() - at).toBeLessThan(102);
  });

  it("a suspended context freezes the clock (clamped to currentTime)", () => {
    const ctx = new FakeCtx(10, 40, 0.5);
    const mapper = new OutputMapper(ctx, () => ctx.perf);
    const clock = new AnchoredClock(mapper, () => ctx.perf);
    ctx.perf = 1500;
    mapper.sample(1500, true);
    clock.run(0, 0.5);
    run(ctx, clock, mapper, 1500, 2000, 16, () => undefined);
    // freeze the device: currentTime stops advancing
    const frozenCur = ctx.currentTime;
    Object.defineProperty(ctx, "currentTime", { get: () => frozenCur });
    ctx.state = "suspended";
    ctx.perf = 5000;
    const v = clock.nowMs();
    expect(v).toBeLessThanOrEqual((frozenCur - 0.5) * 1000 + 1e-6);
  });
});

describe("synthesized SFX", () => {
  const data = synthesizeSfx(48000);
  it("every sound is finite, ≤ −3 dBFS, short and starts/ends at silence", () => {
    for (const [name, x] of Object.entries(data)) {
      let peak = 0;
      for (let i = 0; i < x.length; i++) {
        expect(Number.isFinite(x[i]!)).toBe(true);
        peak = Math.max(peak, Math.abs(x[i]!));
      }
      expect(peak, name).toBeLessThanOrEqual(Math.pow(10, -3 / 20) + 1e-6);
      expect(peak, name).toBeCloseTo(SFX_PEAK[name as keyof typeof SFX_PEAK], 4);
      expect(Math.abs(x[0]!), name).toBeLessThan(1e-3);
      expect(Math.abs(x[x.length - 1]!), name).toBeLessThan(1e-3);
      expect(x.length / 48000, name).toBeLessThan(2);
    }
  });
  it("is deterministic", () => {
    const again = synthesizeSfx(48000);
    expect(Array.from(again["hit-clap"].slice(0, 2000))).toEqual(Array.from(data["hit-clap"].slice(0, 2000)));
  });
});
