/**
 * PerfMonitor (Agent 4): frame pacing, frame statistics, adaptive quality and
 * the diagnostics overlay (#diag).
 *
 * Frame pacing strategy (docs/RESEARCH.md):
 *  1. Prefer switching the DISPLAY to the target rate (Android: the app asks the
 *     shell for a matching display mode — see desiredDisplayRate()). Then rAF runs
 *     at the target and every tick renders: no judder.
 *  2. Fallback (web, or a panel without a matching mode): skip rAF ticks with a
 *     time accumulator, so e.g. 60 fps on 120 Hz renders every other vsync evenly.
 *  We never render faster than the display delivers rAF ticks.
 *
 * Adaptive quality: if frames run over budget for ~1 s, lower the background
 * renderScale by 0.1 (min 0.5), then particles; restore with hysteresis.
 *
 * Hot path (shouldRender/beginFrame/endFrame) allocates nothing: typed-array rings.
 */

import type { DisplayInfo, FpsTarget, ParticleLevel, PerfMonitor, PerfSnapshot, PerformanceMode, Renderer } from "@/contracts";
import { snapRefreshRate } from "./platform";

const TICK_RING = 120;
const RENDER_RING = 512;
const INTERVAL_RING = 600;
const CPU_RING = 120;

export interface PerfDeps {
  audioLatencyMs(): number;
}

export interface AdaptiveState {
  /** Steps of −0.1 applied to the user's renderScale (floor 0.5). */
  scaleSteps: number;
  /** Particle levels removed from the user's choice (floor "low"). */
  particleSteps: number;
}

const PARTICLE_ORDER: readonly ParticleLevel[] = ["off", "low", "normal", "high"];

export function lowerParticles(level: ParticleLevel, steps: number): ParticleLevel {
  if (steps <= 0 || level === "off") return level;
  const i = PARTICLE_ORDER.indexOf(level);
  return PARTICLE_ORDER[Math.max(1, i - steps)];
}

export class AppPerfMonitor implements PerfMonitor {
  // --- raw rAF ticks (display rate estimation) ---
  private lastTick = -1;
  private readonly tickDeltas = new Float64Array(TICK_RING);
  private tickI = 0;
  private tickN = 0;
  private ticksSinceEstimate = 0;
  /** Rate at which rAF is actually delivered (snapped), Hz. */
  rafHz = 60;

  // --- display / target ---
  private nativeInfo: DisplayInfo | null = null;
  private mode: PerformanceMode = "balanced";
  private fpsTarget: FpsTarget = "auto";
  private thermalCap = Infinity;
  targetFps = 60;
  private acc = 0;

  // --- rendered frames ---
  private lastRender = -1;
  private lastInterval = 0;
  private readonly renderTimes = new Float64Array(RENDER_RING);
  private renderI = 0;
  private renderN = 0;
  private readonly intervals = new Float64Array(INTERVAL_RING);
  private intI = 0;
  private intN = 0;
  private readonly cpu = new Float64Array(CPU_RING);
  private cpuI = 0;
  private cpuN = 0;
  private readonly scratch = new Float64Array(INTERVAL_RING);
  private frameStartCpu = 0;
  private frameNow = 0;
  private dropped = 0;

  // --- adaptive ---
  readonly adaptive: AdaptiveState = { scaleSteps: 0, particleSteps: 0 };
  adaptiveEnabled = true;
  /** User's renderScale (before adaptive), set by the app. */
  private userScale = 0.85;
  private winStart = -1;
  private winFrames = 0;
  private winOver = 0;
  private badWindows = 0;
  private goodWindows = 0;
  private lastChange = 0;
  private holdUntil = 0;
  /** Effective background renderScale reported in snapshots (set by the app). */
  effectiveScale = 0.85;

  /** Called when the adaptive state changes (app re-applies renderer quality). */
  onAdaptiveChange: (() => void) | null = null;
  /** Called when the measured rAF rate changes. */
  onRafRateChange: ((hz: number) => void) | null = null;

  constructor(private readonly deps: PerfDeps) {}

  // =========================================================================
  // Configuration
  // =========================================================================

  configure(mode: PerformanceMode, fpsTarget: FpsTarget, userScale: number): void {
    this.mode = mode;
    this.fpsTarget = fpsTarget;
    this.userScale = userScale;
    this.recomputeTarget();
  }

  setDisplayInfo(info: DisplayInfo): void {
    this.nativeInfo = info.source === "native" ? info : null;
    this.recomputeTarget();
  }

  /** Thermal throttling hint from the platform (caps the target, e.g. 60). */
  setThermalCap(cap: number | null): void {
    this.thermalCap = cap && cap > 0 ? cap : Infinity;
    this.recomputeTarget();
  }

  /** Highest rate the display supports (native list when known, else what rAF delivers). */
  displayMaxHz(): number {
    const rates = this.nativeInfo?.supportedRates;
    if (rates && rates.length) return Math.max(...rates);
    return this.rafHz;
  }

  /** Target fps before clamping to the current rAF rate (mode × fpsTarget × display max × thermal). */
  private wantedFps(): number {
    const modeCap = this.mode === "battery" ? 60 : this.mode === "balanced" ? 120 : Infinity;
    const explicit = this.fpsTarget === "auto" ? Infinity : this.fpsTarget;
    return Math.min(modeCap, explicit, this.displayMaxHz(), this.thermalCap);
  }

  /**
   * Display refresh rate the app should request from the platform so the panel
   * matches the target (0 = highest available). The Android shell picks the
   * same-resolution mode with the closest rate ≤ this value.
   */
  desiredDisplayRate(): number {
    const modeCap = this.mode === "battery" ? 60 : this.mode === "balanced" ? 120 : Infinity;
    const explicit = this.fpsTarget === "auto" ? Infinity : this.fpsTarget;
    const want = Math.min(modeCap, explicit, this.thermalCap);
    if (!Number.isFinite(want)) return 0;
    const rates = this.nativeInfo?.supportedRates;
    if (rates && rates.length) {
      // Prefer an exact multiple-friendly mode: the smallest supported rate that is a
      // whole multiple of the target (e.g. 30 fps → 60 Hz), else the closest ≤ want.
      const sorted = [...rates].sort((a, b) => a - b);
      const multiple = sorted.find((r) => r >= want - 0.5 && Math.abs(r / want - Math.round(r / want)) < 0.02);
      if (multiple) return multiple;
      const below = sorted.filter((r) => r <= want + 0.5);
      return below.length ? below[below.length - 1] : sorted[0];
    }
    return want;
  }

  private recomputeTarget(): void {
    const t = Math.min(this.wantedFps(), this.rafHz);
    this.targetFps = Math.max(24, Math.round(t));
    this.acc = 0;
  }

  // =========================================================================
  // Hot path (called by the loop)
  // =========================================================================

  /** True when this rAF tick should render (frame pacing). Also measures the rAF rate. */
  shouldRender(now: number): boolean {
    let d = 0;
    if (this.lastTick >= 0) {
      d = now - this.lastTick;
      if (d > 0 && d < 250) {
        this.tickDeltas[this.tickI] = d;
        this.tickI = (this.tickI + 1) % TICK_RING;
        if (this.tickN < TICK_RING) this.tickN++;
      } else {
        d = 0;
      }
    }
    this.lastTick = now;
    if (++this.ticksSinceEstimate >= 60 && this.tickN >= 30) {
      this.ticksSinceEstimate = 0;
      this.estimateRafRate();
    }

    // Display already at (or below) the target → render every tick.
    if (this.targetFps >= this.rafHz * 0.97) {
      this.acc = 0;
      return true;
    }
    if (d === 0) return true;
    const interval = 1000 / this.targetFps;
    const tick = 1000 / this.rafHz;
    this.acc += d;
    if (this.acc + tick * 0.5 >= interval) {
      this.acc -= interval;
      if (this.acc > interval || this.acc < -interval) this.acc = 0;
      return true;
    }
    return false;
  }

  /** Mark the start of a rendered frame (after shouldRender returned true). */
  beginFrame(now: number): void {
    this.frameStartCpu = performance.now();
    this.frameNow = now;
    if (this.lastRender >= 0) {
      const iv = now - this.lastRender;
      if (iv > 0 && iv < 250) {
        this.lastInterval = iv;
        this.intervals[this.intI] = iv;
        this.intI = (this.intI + 1) % INTERVAL_RING;
        if (this.intN < INTERVAL_RING) this.intN++;
        const expected = 1000 / this.targetFps;
        if (iv > expected * 1.5) this.dropped += Math.round(iv / expected) - 1;
      } else {
        this.lastInterval = 0;
      }
    }
    this.lastRender = now;
    this.renderTimes[this.renderI] = now;
    this.renderI = (this.renderI + 1) % RENDER_RING;
    if (this.renderN < RENDER_RING) this.renderN++;
  }

  /** Mark the end of a rendered frame; feeds CPU time and adaptive quality. */
  endFrame(): void {
    const cpuMs = performance.now() - this.frameStartCpu;
    this.cpu[this.cpuI] = cpuMs;
    this.cpuI = (this.cpuI + 1) % CPU_RING;
    if (this.cpuN < CPU_RING) this.cpuN++;
    this.adapt(cpuMs);
  }

  /** Forget timing across a pause (page hidden) so the gap is not counted as drops. */
  resetTiming(): void {
    this.lastTick = -1;
    this.lastRender = -1;
    this.acc = 0;
    this.winStart = -1;
  }

  /** Suspend adaptive decisions for a while (screen transitions, loading spikes). */
  holdAdaptive(ms: number): void {
    this.holdUntil = Math.max(this.holdUntil, performance.now() + ms);
    this.winStart = -1;
  }

  resetDrops(): void {
    this.dropped = 0;
  }

  // =========================================================================
  // Stats
  // =========================================================================

  snapshot(): PerfSnapshot {
    const now = this.lastRender;
    let frames = 0;
    for (let i = 0; i < this.renderN; i++) if (now - this.renderTimes[i] < 1000) frames++;
    // 1% low: 99th percentile interval over the ring.
    let low = 0;
    let avgIv = 0;
    if (this.intN > 0) {
      const n = this.intN;
      const s = this.scratch.subarray(0, n);
      s.set(this.intervals.subarray(0, n));
      s.sort();
      const p99 = s[Math.min(n - 1, Math.floor(n * 0.99))];
      low = p99 > 0 ? 1000 / p99 : 0;
      // average of the most recent 60 intervals
      const m = Math.min(60, n);
      for (let k = 1; k <= m; k++) avgIv += this.intervals[(this.intI - k + INTERVAL_RING) % INTERVAL_RING];
      avgIv /= m;
    }
    let cpu = 0;
    for (let i = 0; i < this.cpuN; i++) cpu += this.cpu[i];
    if (this.cpuN) cpu /= this.cpuN;
    const mem = (performance as Performance & { memory?: { usedJSHeapSize: number } }).memory;
    return {
      fps: frames,
      fpsLow1: Math.round(low * 10) / 10,
      refreshRate: this.nativeInfo?.refreshRate ?? this.rafHz,
      targetFps: this.targetFps,
      frameMs: Math.round(cpu * 100) / 100,
      frameIntervalMs: Math.round(avgIv * 100) / 100,
      droppedFrames: this.dropped,
      jsHeapMB: mem ? Math.round((mem.usedJSHeapSize / 1048576) * 10) / 10 : undefined,
      renderScale: this.effectiveScale,
      audioLatencyMs: Math.round(this.deps.audioLatencyMs()),
    };
  }

  nativeDisplay(): DisplayInfo | null {
    return this.nativeInfo;
  }

  // =========================================================================
  // Internals
  // =========================================================================

  private estimateRafRate(): void {
    const n = this.tickN;
    const s = this.scratch.subarray(0, n);
    s.set(this.tickDeltas.subarray(0, n));
    s.sort();
    // 10th percentile: robust against frames delayed by load.
    const p10 = s[Math.floor(n * 0.1)];
    if (!(p10 > 0)) return;
    // Floor at 30: a GPU-bound frame rate is not the display rate.
    const measured = 1000 / p10;
    let hz = Math.max(30, snapRefreshRate(measured));
    // The p10 interval reads high under vsync jitter (165 Hz → ~178 → "180"): when the shell
    // reported the real modes, snap to the nearest supported rate instead.
    const rates = this.nativeInfo?.supportedRates;
    if (rates && rates.length) {
      let best = hz;
      let bestErr = Infinity;
      for (const r of rates) {
        const err = Math.abs(measured - r) / r;
        if (err < bestErr) {
          bestErr = err;
          best = r;
        }
      }
      if (bestErr <= 0.1) hz = best;
    }
    if (hz !== this.rafHz) {
      this.rafHz = hz;
      this.recomputeTarget();
      this.onRafRateChange?.(hz);
    }
  }

  private adapt(cpuMs: number): void {
    const now = this.frameNow;
    if (!this.adaptiveEnabled || now < this.holdUntil) return;
    if (this.winStart < 0) {
      this.winStart = now;
      this.winFrames = 0;
      this.winOver = 0;
      return;
    }
    const budget = 1000 / this.targetFps;
    this.winFrames++;
    if (cpuMs > budget * 0.85 || this.lastInterval > budget * 1.3) this.winOver++;
    if (now - this.winStart < 1000) return;

    const ratio = this.winFrames > 0 ? this.winOver / this.winFrames : 0;
    this.winStart = now;
    this.winFrames = 0;
    this.winOver = 0;
    if (ratio > 0.3) {
      this.badWindows++;
      this.goodWindows = 0;
    } else if (ratio < 0.05) {
      this.goodWindows++;
      this.badWindows = 0;
    } else {
      this.badWindows = 0;
      this.goodWindows = 0;
    }
    if (this.badWindows >= 1 && now - this.lastChange > 2500) {
      if (this.degrade()) this.lastChange = now;
      this.badWindows = 0;
    } else if (this.goodWindows >= 6 && now - this.lastChange > 8000) {
      if (this.upgrade()) this.lastChange = now;
      this.goodWindows = 0;
    }
  }

  private degrade(): boolean {
    const a = this.adaptive;
    if (this.userScale - 0.1 * (a.scaleSteps + 1) >= 0.5 - 1e-6) a.scaleSteps++;
    else if (a.particleSteps < 2) a.particleSteps++;
    else return false;
    this.onAdaptiveChange?.();
    return true;
  }

  private upgrade(): boolean {
    const a = this.adaptive;
    if (a.particleSteps > 0) a.particleSteps--;
    else if (a.scaleSteps > 0) a.scaleSteps--;
    else return false;
    this.onAdaptiveChange?.();
    return true;
  }

  /** Clear adaptive reductions (e.g. when the user changes performance settings). */
  resetAdaptive(): void {
    const changed = this.adaptive.scaleSteps !== 0 || this.adaptive.particleSteps !== 0;
    this.adaptive.scaleSteps = 0;
    this.adaptive.particleSteps = 0;
    this.badWindows = 0;
    this.goodWindows = 0;
    if (changed) this.onAdaptiveChange?.();
  }
}

// ===========================================================================
// Diagnostics overlay
// ===========================================================================

export interface DiagSources {
  perf: AppPerfMonitor;
  renderer: Renderer;
  screen(): string | null;
  quality(): string;
  audio(): { baseLatencyMs: number; outputLatencyMs: number; sampleRate: number };
  power(): string;
  t(key: string): string;
}

export class DiagOverlay {
  private visible = false;
  private nextAt = 0;

  constructor(
    private readonly el: HTMLElement,
    private readonly src: DiagSources,
  ) {}

  setVisible(on: boolean): void {
    if (on === this.visible) return;
    this.visible = on;
    this.el.hidden = !on;
    this.nextAt = 0;
    if (!on) this.el.textContent = "";
  }

  /** Cheap per-frame check; rebuilds the text 4× per second while visible. */
  tick(now: number): void {
    if (!this.visible || now < this.nextAt) return;
    this.nextAt = now + 250;
    const { perf, renderer, t } = this.src;
    const s = perf.snapshot();
    const r = renderer.stats();
    const a = this.src.audio();
    const nat = perf.nativeDisplay();
    const rates = nat ? ` [${nat.supportedRates.join("/")}]` : " (rAF)";
    const f1 = (n: number): string => n.toFixed(1);
    this.el.textContent =
      `${t("diag.fps")} ${s.fps}  ${t("diag.low")} ${f1(s.fpsLow1)}\n` +
      `${t("diag.display")} ${s.refreshRate} Hz${rates}  rAF ${perf.rafHz} Hz  ${t("diag.target")} ${s.targetFps}\n` +
      `${t("diag.cpu")} ${s.frameMs.toFixed(2)} ms  ${t("diag.interval")} ${s.frameIntervalMs.toFixed(2)} ms\n` +
      `${t("diag.drops")} ${s.droppedFrames}  ${t("diag.heap")} ${s.jsHeapMB !== undefined ? f1(s.jsHeapMB) + " MB" : "—"}\n` +
      `${t("diag.scale")} ${s.renderScale.toFixed(2)}  ${this.src.quality()}\n` +
      `${t("diag.audio")} ${s.audioLatencyMs} ms (base ${f1(a.baseLatencyMs)} + saída ${f1(a.outputLatencyMs)}) ${a.sampleRate} Hz\n` +
      `${t("diag.gpu")} ${r.drawCalls} draws · ${r.particles} partíc.${r.gpuMs !== undefined ? ` · GPU ${r.gpuMs.toFixed(2)} ms` : ""}\n` +
      `${this.src.screen() ?? "—"} · ${this.src.power()}`;
  }
}
