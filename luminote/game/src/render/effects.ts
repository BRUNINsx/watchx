/**
 * Fixed-capacity particle/effect pool (struct of arrays, swap-remove, zero
 * allocation after `alloc`). Rendered with one instanced draw (see FX_VS/FX_FS).
 *
 * "Sparks" (dots, streaks, stars) are budgeted by the particle level; "effects"
 * (rings, lane columns, shockwaves, hold glow) use a small reserved budget so
 * judgement feedback stays visible even with particles off.
 */
export const FX = {
  DOT: 0,
  SPARK: 1,
  STAR: 2,
  RING: 3,
  COLUMN: 4,
  SHOCK: 5,
  IRIS: 6,
} as const;

export const FX_STRIDE = 12;
const RESERVED = 160;

export class EffectPool {
  cap = 0;
  sparkCap = 0;
  count = 0;
  sparks = 0;
  x = new Float32Array(0);
  y = new Float32Array(0);
  vx = new Float32Array(0);
  vy = new Float32Array(0);
  s0 = new Float32Array(0);
  s1 = new Float32Array(0);
  size = new Float32Array(0);
  life = new Float32Array(0);
  rate = new Float32Array(0);
  kind = new Float32Array(0);
  rot = new Float32Array(0);
  vrot = new Float32Array(0);
  r = new Float32Array(0);
  g = new Float32Array(0);
  b = new Float32Array(0);
  a = new Float32Array(0);
  drag = new Float32Array(0);
  grav = new Float32Array(0);
  spark = new Uint8Array(0);
  data = new Float32Array(0);

  constructor(sparkCap: number) {
    this.alloc(sparkCap);
  }

  alloc(sparkCap: number): void {
    if (sparkCap === this.sparkCap && this.cap > 0) return;
    const cap = sparkCap + RESERVED;
    this.sparkCap = sparkCap;
    this.cap = cap;
    this.count = 0;
    this.sparks = 0;
    this.x = new Float32Array(cap);
    this.y = new Float32Array(cap);
    this.vx = new Float32Array(cap);
    this.vy = new Float32Array(cap);
    this.s0 = new Float32Array(cap);
    this.s1 = new Float32Array(cap);
    this.size = new Float32Array(cap);
    this.life = new Float32Array(cap);
    this.rate = new Float32Array(cap);
    this.kind = new Float32Array(cap);
    this.rot = new Float32Array(cap);
    this.vrot = new Float32Array(cap);
    this.r = new Float32Array(cap);
    this.g = new Float32Array(cap);
    this.b = new Float32Array(cap);
    this.a = new Float32Array(cap);
    this.drag = new Float32Array(cap);
    this.grav = new Float32Array(cap);
    this.spark = new Uint8Array(cap);
    this.data = new Float32Array(cap * FX_STRIDE);
  }

  clear(): void {
    this.count = 0;
    this.sparks = 0;
  }

  /** Returns the slot index or -1 when the budget is exhausted. */
  spawn(
    kind: number,
    x: number,
    y: number,
    vx: number,
    vy: number,
    s0: number,
    s1: number,
    lifeSec: number,
    r: number,
    g: number,
    b: number,
    a: number,
  ): number {
    const isSpark = kind === FX.DOT || kind === FX.SPARK || kind === FX.STAR ? 1 : 0;
    if (isSpark && this.sparks >= this.sparkCap) return -1;
    if (this.count >= this.cap) return -1;
    if (!isSpark && this.count - this.sparks >= RESERVED) return -1;
    const i = this.count++;
    this.sparks += isSpark;
    this.spark[i] = isSpark;
    this.kind[i] = kind;
    this.x[i] = x;
    this.y[i] = y;
    this.vx[i] = vx;
    this.vy[i] = vy;
    this.s0[i] = s0;
    this.s1[i] = s1;
    this.size[i] = s0;
    this.life[i] = 0;
    this.rate[i] = 1 / Math.max(lifeSec, 0.001);
    this.r[i] = r;
    this.g[i] = g;
    this.b[i] = b;
    this.a[i] = a;
    this.rot[i] = 0;
    this.vrot[i] = 0;
    this.drag[i] = 0;
    this.grav[i] = 0;
    return i;
  }

  /** Same as spawn() but forces the slot to count against the reserved (non-spark) budget. */
  spawnReserved(kind: number, x: number, y: number, s0: number, s1: number, lifeSec: number, r: number, g: number, b: number, a: number): number {
    if (this.count >= this.cap || this.count - this.sparks >= RESERVED) return -1;
    const i = this.spawn(FX.RING, x, y, 0, 0, s0, s1, lifeSec, r, g, b, a);
    if (i >= 0) this.kind[i] = kind;
    return i;
  }

  private remove(i: number): void {
    const j = --this.count;
    this.sparks -= this.spark[i];
    if (i === j) return;
    this.x[i] = this.x[j];
    this.y[i] = this.y[j];
    this.vx[i] = this.vx[j];
    this.vy[i] = this.vy[j];
    this.s0[i] = this.s0[j];
    this.s1[i] = this.s1[j];
    this.size[i] = this.size[j];
    this.life[i] = this.life[j];
    this.rate[i] = this.rate[j];
    this.kind[i] = this.kind[j];
    this.rot[i] = this.rot[j];
    this.vrot[i] = this.vrot[j];
    this.r[i] = this.r[j];
    this.g[i] = this.g[j];
    this.b[i] = this.b[j];
    this.a[i] = this.a[j];
    this.drag[i] = this.drag[j];
    this.grav[i] = this.grav[j];
    this.spark[i] = this.spark[j];
  }

  /** Integrates and writes instance data. Returns the live count. */
  update(dt: number): number {
    let i = 0;
    while (i < this.count) {
      const l = this.life[i] + dt * this.rate[i];
      if (l >= 1) {
        this.remove(i);
        continue;
      }
      this.life[i] = l;
      const k = this.kind[i];
      if (k !== FX.COLUMN) {
        if (this.drag[i] > 0) {
          const f = Math.exp(-this.drag[i] * dt);
          this.vx[i] *= f;
          this.vy[i] *= f;
        }
        this.vy[i] += this.grav[i] * dt;
        this.x[i] += this.vx[i] * dt;
        this.y[i] += this.vy[i] * dt;
        this.rot[i] += this.vrot[i] * dt;
        const e = 1 - l;
        this.size[i] = this.s0[i] + (this.s1[i] - this.s0[i]) * (1 - e * e * e);
      }
      i++;
    }
    const d = this.data;
    for (let n = 0; n < this.count; n++) {
      const o = n * FX_STRIDE;
      d[o] = this.x[n];
      d[o + 1] = this.y[n];
      d[o + 2] = this.vx[n];
      d[o + 3] = this.vy[n];
      d[o + 4] = this.size[n];
      d[o + 5] = this.life[n];
      d[o + 6] = this.kind[n];
      d[o + 7] = this.rot[n];
      d[o + 8] = this.r[n];
      d[o + 9] = this.g[n];
      d[o + 10] = this.b[n];
      d[o + 11] = this.a[n];
    }
    return this.count;
  }
}
