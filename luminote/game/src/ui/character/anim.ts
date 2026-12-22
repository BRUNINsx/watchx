/**
 * Frame-rate independent building blocks for the idol animation (pure, no DOM):
 * a seeded RNG, an analytic damped spring, a blink scheduler that is a pure
 * function of time, and small easing helpers.
 */

/** Small fast seeded PRNG (mulberry32). Returns floats in [0, 1). */
export function mulberry32(seed: number): () => number {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

/**
 * Damped spring integrated with the closed-form solution, so the result over a
 * span of time does not depend on how that span is split into frames (for a
 * target that is constant within each step).
 */
export class Spring {
  x = 0;
  v = 0;
  constructor(
    public omega: number,
    public zeta: number,
  ) {}

  step(target: number, dt: number): number {
    if (dt <= 0) return this.x;
    const w = this.omega;
    const z = this.zeta;
    const y0 = this.x - target;
    const v0 = this.v;
    if (z >= 0.999) {
      const e = Math.exp(-w * dt);
      const c = v0 + w * y0;
      this.x = target + (y0 + c * dt) * e;
      this.v = (v0 - w * c * dt) * e;
    } else {
      const wd = w * Math.sqrt(1 - z * z);
      const e = Math.exp(-z * w * dt);
      const cs = Math.cos(wd * dt);
      const sn = Math.sin(wd * dt);
      this.x = target + e * (y0 * cs + ((v0 + z * w * y0) / wd) * sn);
      this.v = e * (v0 * cs - ((w * w * y0 + z * w * v0) / wd) * sn);
    }
    return this.x;
  }

  reset(x = 0): void {
    this.x = x;
    this.v = 0;
  }
}

/** Blink timings (seconds). */
export const BLINK = { close: 0.05, hold: 0.035, open: 0.085, gap: 0.12, min: 2, max: 6, doubleChance: 0.2 } as const;
const ONE = BLINK.close + BLINK.hold + BLINK.open;

function blinkShape(u: number): number {
  if (u < 0 || u >= ONE) return 0;
  if (u < BLINK.close) {
    const k = u / BLINK.close;
    return k * k;
  }
  if (u < BLINK.close + BLINK.hold) return 1;
  const k = 1 - (u - BLINK.close - BLINK.hold) / BLINK.open;
  return k * (2 - k);
}

/**
 * Natural random blinking: one blink every 2–6 s, sometimes a double blink.
 * value(t) is a pure function of t (monotonic queries), so any frame rate
 * samples the same curve.
 */
export class BlinkScheduler {
  start: number;
  double = false;
  constructor(
    private rng: () => number,
    t0 = 0,
  ) {
    this.start = t0 + 1 + rng() * 2;
  }

  private span(): number {
    return this.double ? ONE * 2 + BLINK.gap : ONE;
  }

  private advance(t: number): void {
    if (t - this.start > 60) {
      // long pause (tab hidden): restart the rhythm instead of replaying it
      this.start = t + BLINK.min * this.rng();
      this.double = false;
      return;
    }
    while (t >= this.start + this.span()) {
      this.start += this.span() + BLINK.min + (BLINK.max - BLINK.min) * this.rng();
      this.double = this.rng() < BLINK.doubleChance;
    }
  }

  /** Eye closedness 0 (open) .. 1 (closed) at time t (seconds). */
  value(t: number): number {
    this.advance(t);
    const u = t - this.start;
    return Math.max(blinkShape(u), this.double ? blinkShape(u - ONE - BLINK.gap) : 0);
  }

  /** Start a blink now (used by reactions); keeps the schedule deterministic. */
  trigger(t: number): void {
    this.advance(t);
    if (t < this.start || t >= this.start + this.span()) {
      this.start = t;
      this.double = false;
    }
  }
}

/** Head-bob curve for a beat phase 0..1: smooth, continuous across beats, peak just after the beat. */
export function beatBob(phase: number): number {
  return 0.5 + 0.5 * Math.cos(2 * Math.PI * (phase - 0.12));
}

/** Short pulse right on the beat (1 at the beat, fades by ~35 % of the beat). Continuous at the wrap. */
export function beatPulse(phase: number): number {
  const p = phase - Math.floor(phase);
  const k = Math.max(0, 1 - p / 0.35);
  const tail = Math.max(0, (p - 0.92) / 0.08); // ramp up into the next beat so there is no jump
  return Math.max(k * k * (3 - 2 * k), tail * tail);
}

export const easeOutBack = (t: number): number => {
  const c = 1.7;
  const u = t - 1;
  return 1 + (c + 1) * u * u * u + c * u * u;
};
export const easeInOut = (t: number): number => (t < 0.5 ? 2 * t * t : 1 - Math.pow(-2 * t + 2, 2) / 2);
export const clamp01 = (t: number): number => (t < 0 ? 0 : t > 1 ? 1 : t);
/** 0 → 1 → 0 bump over [0,1] with eased edges. */
export const bump = (t: number): number => (t <= 0 || t >= 1 ? 0 : Math.sin(Math.PI * t) ** 2);

/** "#rrggbb" → derived accent colours used by the art (dark + light variants). */
export function accentVars(hex: string): { a: string; d: string; l: string } {
  const m = /^#?([0-9a-f]{6})$/i.exec(hex.trim());
  const n = m ? parseInt(m[1]!, 16) : 0xff4fa3;
  const r = n >> 16, g = (n >> 8) & 255, b = n & 255;
  const mix = (t: number, to: [number, number, number]) =>
    "#" + [r, g, b].map((v, i) => Math.round(v + (to[i]! - v) * t).toString(16).padStart(2, "0")).join("");
  return { a: "#" + n.toString(16).padStart(6, "0"), d: mix(0.45, [20, 12, 50]), l: mix(0.5, [255, 255, 255]) };
}
