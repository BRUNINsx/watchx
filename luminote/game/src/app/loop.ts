/**
 * Main loop (Agent 4): the only requestAnimationFrame in the app.
 *
 * Per rAF tick:  if (perf.shouldRender(now)) { screen.update?.(dt); renderer.frame(dt, uniforms) }
 * (THIS ORDER — the play screen ticks the controller in update() and hands the
 * frame to the renderer before it draws.)
 *
 * The uniforms object is reused every frame (no allocations). The loop stops
 * while the page is hidden and resets timing on return.
 */

import type { AudioEngine, Renderer, SceneUniforms, Screen, Settings } from "@/contracts";
import type { AppPerfMonitor, DiagOverlay } from "./perf";

export interface LoopDeps {
  perf: AppPerfMonitor;
  renderer: Renderer;
  audio: AudioEngine;
  diag: DiagOverlay;
  settings(): Readonly<Settings>;
  activeScreen(): Screen | null;
  currentId(): string | null;
}

const MAX_DT = 100;

export class AppLoop {
  private raf = 0;
  private running = false;
  private lastFrame = -1;
  private readonly t0 = performance.now();
  private lastErrorLog = 0;
  private errorCount = 0;

  /** Reused every frame. */
  readonly uniforms: SceneUniforms = {
    timeSec: 0,
    beat: 0,
    bpm: 0,
    energy: 0,
    intensity: 1,
    parallax: [0, 0],
    flash: 0,
  };

  // Parallax sources (pointer + gyro), -1..1, smoothed per frame.
  private pointerX = 0;
  private pointerY = 0;
  private gyroX = 0;
  private gyroY = 0;
  private gyroBaseBeta = Number.NaN;
  private gyroBaseGamma = Number.NaN;
  private smoothX = 0;
  private smoothY = 0;

  constructor(private readonly d: LoopDeps) {
    window.addEventListener(
      "pointermove",
      (e) => {
        this.pointerX = (e.clientX / Math.max(1, innerWidth)) * 2 - 1;
        this.pointerY = (e.clientY / Math.max(1, innerHeight)) * 2 - 1;
      },
      { passive: true },
    );
    window.addEventListener("deviceorientation", (e) => this.onOrientation(e), { passive: true });
  }

  start(): void {
    if (this.running) return;
    this.running = true;
    this.lastFrame = -1;
    this.d.perf.resetTiming();
    this.raf = requestAnimationFrame(this.tick);
  }

  stop(): void {
    this.running = false;
    if (this.raf) cancelAnimationFrame(this.raf);
    this.raf = 0;
  }

  get isRunning(): boolean {
    return this.running;
  }

  private readonly tick = (now: number): void => {
    if (!this.running) return;
    this.raf = requestAnimationFrame(this.tick);
    const { perf, renderer, diag } = this.d;
    if (!perf.shouldRender(now)) return;

    let dt = this.lastFrame < 0 ? 1000 / perf.targetFps : now - this.lastFrame;
    if (dt < 0) dt = 0;
    else if (dt > MAX_DT) dt = MAX_DT;
    this.lastFrame = now;

    perf.beginFrame(now);
    try {
      const screen = this.d.activeScreen();
      if (screen && screen.update) screen.update(dt);
      this.fillUniforms(now, dt);
      renderer.frame(dt, this.uniforms);
    } catch (err) {
      this.reportError(now, err);
    }
    perf.endFrame();
    diag.tick(now);
  };

  private fillUniforms(now: number, dt: number): void {
    const u = this.uniforms;
    const s = this.d.settings();
    const reduceMotion = s.accessibility.reduceMotion;
    const intensity = s.visuals.animationIntensity * (reduceMotion ? 0.25 : 1);
    u.timeSec = (now - this.t0) / 1000;
    u.intensity = intensity;

    const audio = this.d.audio;
    const mb = audio.menuBeat();
    if (mb) {
      u.beat = mb.beat;
      u.bpm = mb.bpm;
    } else {
      u.beat = 0;
      u.bpm = 0;
    }
    u.energy = audio.energy();

    // Gentle beat kick (renderer may add its own judgement flashes on top).
    if (mb && mb.bpm > 0 && !s.accessibility.reduceFlashing) {
      const frac = mb.beat - Math.floor(mb.beat);
      const k = 1 - frac;
      u.flash = k * k * k * k * 0.22 * intensity;
    } else {
      u.flash = 0;
    }

    // Parallax: pointer/gyro drift in menus, slow sway during play; none with reduce motion.
    let tx = 0;
    let ty = 0;
    if (!reduceMotion) {
      if (this.d.currentId() === "play") {
        tx = Math.sin(u.timeSec * 0.21) * 0.12;
        ty = Math.cos(u.timeSec * 0.17) * 0.06;
      } else {
        tx = clamp1(this.pointerX * 0.6 + this.gyroX);
        ty = clamp1(this.pointerY * 0.6 + this.gyroY);
      }
    }
    const a = 1 - Math.exp(-dt / 260);
    this.smoothX += (tx - this.smoothX) * a;
    this.smoothY += (ty - this.smoothY) * a;
    u.parallax[0] = this.smoothX * intensity;
    u.parallax[1] = this.smoothY * intensity;
  }

  private onOrientation(e: DeviceOrientationEvent): void {
    if (e.beta == null || e.gamma == null) return;
    // Slowly re-centre the baseline so only relative tilts move the scene.
    if (Number.isNaN(this.gyroBaseBeta)) {
      this.gyroBaseBeta = e.beta;
      this.gyroBaseGamma = e.gamma;
    } else {
      this.gyroBaseBeta += (e.beta - this.gyroBaseBeta) * 0.01;
      this.gyroBaseGamma += (e.gamma - this.gyroBaseGamma) * 0.01;
    }
    const db = e.beta - this.gyroBaseBeta;
    const dg = e.gamma - this.gyroBaseGamma;
    const angle = (screen.orientation && screen.orientation.angle) || 0;
    // beta/gamma are relative to the natural (portrait) orientation.
    let x = dg;
    let y = db;
    if (angle === 90) {
      x = db;
      y = -dg;
    } else if (angle === 270 || angle === -90) {
      x = -db;
      y = dg;
    }
    this.gyroX = clamp1(x / 18) * 0.6;
    this.gyroY = clamp1(y / 18) * 0.6;
  }

  private reportError(now: number, err: unknown): void {
    this.errorCount++;
    if (now - this.lastErrorLog > 2000) {
      this.lastErrorLog = now;
      console.error(`[loop] erro no quadro (${this.errorCount} no total)`, err);
    }
  }
}

function clamp1(v: number): number {
  return v < -1 ? -1 : v > 1 ? 1 : v;
}
