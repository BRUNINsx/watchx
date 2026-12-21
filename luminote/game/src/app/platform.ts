/**
 * Platform bridge (Agent 4).
 *
 * Android: the Kotlin shell injects `window.LuminoteNative` (see
 * luminote/android/.../LuminoteBridge.kt). Web/desktop fall back to standard APIs:
 * navigator.vibrate, the Wake Lock API, Blob downloads, a rAF-estimated refresh
 * rate and the Battery Status API. The back button calls `window.__luminoteBack()`
 * (Android) or the Esc key (desktop/web).
 */

import type { DisplayInfo, Platform } from "@/contracts";
import { isObject, safeParse } from "./kv";

/** Methods exposed by the Android shell (@JavascriptInterface). All arguments are primitives. */
export interface LuminoteNativeBridge {
  getDisplayInfo(): string;
  setPreferredRefreshRate(hz: number): void;
  vibrate(ms: number, amplitude: number): void;
  setKeepScreenOn(on: boolean): void;
  saveFile(name: string, mime: string, base64: string): boolean;
  exitApp(): void;
  getPowerInfo(): string;
  getAudioInfo?(): string;
  getAppInfo?(): string;
}

export interface PowerInfo {
  batteryLevel?: number;
  charging?: boolean;
  thermal?: string;
  /** Android battery saver on. */
  powerSave?: boolean;
}

export interface NativeAudioInfo {
  sampleRate?: number;
  framesPerBuffer?: number;
  lowLatency?: boolean;
  proAudio?: boolean;
}

declare global {
  interface Window {
    LuminoteNative?: LuminoteNativeBridge;
    /** Called by the Android shell on the hardware/gesture back. Returns true if handled. */
    __luminoteBack?: () => boolean;
    /** Called by the Android shell on Activity lifecycle / audio focus changes. */
    __luminoteLifecycle?: (state: "pause" | "resume" | "focus-loss" | "focus-gain") => void;
  }
}

export interface HapticsConfig {
  enabled: boolean;
  intensity: number;
}

const COMMON_RATES = [24, 30, 48, 50, 60, 72, 75, 90, 96, 100, 120, 144, 165, 180, 240];

/** Snap a measured rate to the nearest common display rate (within 6 %). */
export function snapRefreshRate(hz: number): number {
  if (!Number.isFinite(hz) || hz <= 0) return 60;
  let best = hz;
  let bestErr = Infinity;
  for (const r of COMMON_RATES) {
    const err = Math.abs(hz - r) / r;
    if (err < bestErr) {
      bestErr = err;
      best = r;
    }
  }
  return bestErr <= 0.06 ? best : Math.round(hz);
}

/** Estimate the display refresh rate from rAF intervals (10th percentile = robust under load). */
export function estimateRefreshRate(frames = 48): Promise<number> {
  return new Promise((resolve) => {
    if (typeof requestAnimationFrame !== "function" || document.hidden) {
      resolve(60);
      return;
    }
    const deltas: number[] = [];
    let last = -1;
    const timeout = window.setTimeout(() => resolve(60), 2500);
    const step = (now: number): void => {
      if (last >= 0) deltas.push(now - last);
      last = now;
      if (deltas.length < frames) {
        requestAnimationFrame(step);
        return;
      }
      clearTimeout(timeout);
      deltas.sort((a, b) => a - b);
      const p10 = deltas[Math.floor(deltas.length * 0.1)] || 16.67;
      resolve(snapRefreshRate(1000 / p10));
    };
    requestAnimationFrame(step);
  });
}

function bytesToBase64(bytes: Uint8Array): string {
  let bin = "";
  const CHUNK = 0x8000;
  for (let i = 0; i < bytes.length; i += CHUNK) {
    bin += String.fromCharCode.apply(null, Array.from(bytes.subarray(i, i + CHUNK)));
  }
  return btoa(bin);
}

interface WakeLockSentinelLike {
  release(): Promise<void>;
  addEventListener(type: "release", fn: () => void): void;
}
interface NavigatorExtras {
  wakeLock?: { request(type: "screen"): Promise<WakeLockSentinelLike> };
  getBattery?: () => Promise<{ level: number; charging: boolean }>;
}

export class AppPlatform implements Platform {
  readonly kind: "android" | "web" | "desktop";
  private readonly native: LuminoteNativeBridge | undefined;
  private backHandler: (() => boolean) | null = null;
  private wakeLock: WakeLockSentinelLike | null = null;
  private wantWake = false;
  private estimated: Promise<number> | null = null;
  /** Measured rAF rate pushed by the perf monitor (web fallback). */
  private measuredHz = 0;

  constructor(private readonly haptics: () => HapticsConfig) {
    this.native = window.LuminoteNative;
    const desktop = /Electron|Tauri/i.test(navigator.userAgent);
    this.kind = this.native ? "android" : desktop ? "desktop" : "web";
    document.documentElement.dataset.platform = this.kind;

    window.__luminoteBack = () => this.handleBack();
    window.addEventListener("keydown", (e) => {
      if (e.key === "Escape" && !e.repeat) {
        if (this.handleBack()) e.preventDefault();
      }
    });
    document.addEventListener("visibilitychange", () => {
      if (!document.hidden && this.wantWake) void this.acquireWakeLock();
    });
  }

  get isNative(): boolean {
    return this.native !== undefined;
  }

  /** Perf monitor feeds its rAF measurement so displayInfo() is instant on the web. */
  setMeasuredRefreshRate(hz: number): void {
    this.measuredHz = hz;
  }

  async displayInfo(): Promise<DisplayInfo> {
    if (this.native) {
      const raw = safeParse(this.native.getDisplayInfo());
      if (isObject(raw) && typeof raw.refreshRate === "number") {
        const rates = Array.isArray(raw.supportedRates)
          ? raw.supportedRates.filter((r): r is number => typeof r === "number" && r > 0)
          : [];
        return {
          refreshRate: raw.refreshRate,
          supportedRates: rates.length ? rates.sort((a, b) => a - b) : [raw.refreshRate],
          widthPx: typeof raw.widthPx === "number" ? raw.widthPx : Math.round(screen.width * devicePixelRatio),
          heightPx: typeof raw.heightPx === "number" ? raw.heightPx : Math.round(screen.height * devicePixelRatio),
          density: typeof raw.density === "number" ? raw.density : devicePixelRatio,
          source: "native",
        };
      }
    }
    let hz = this.measuredHz;
    if (!hz) {
      this.estimated ??= estimateRefreshRate();
      hz = await this.estimated;
    }
    return {
      refreshRate: hz,
      supportedRates: [hz],
      widthPx: Math.round(screen.width * (window.devicePixelRatio || 1)),
      heightPx: Math.round(screen.height * (window.devicePixelRatio || 1)),
      density: window.devicePixelRatio || 1,
      source: "estimated",
    };
  }

  setPreferredRefreshRate(hz: number | null): void {
    if (!this.native) return;
    try {
      this.native.setPreferredRefreshRate(hz && hz > 0 ? hz : 0);
    } catch (err) {
      console.warn("[luminote] setPreferredRefreshRate falhou", err);
    }
  }

  /**
   * `intensity` is the caller's relative strength (0..1). The user's haptics
   * setting gates it (disabled → no-op) and scales it.
   */
  vibrate(ms: number, intensity: number): void {
    const cfg = this.haptics();
    if (!cfg.enabled || cfg.intensity <= 0 || ms <= 0) return;
    const k = Math.max(0, Math.min(1, intensity)) * cfg.intensity;
    if (k <= 0.01) return;
    const dur = Math.max(1, Math.min(400, Math.round(ms)));
    if (this.native) {
      try {
        this.native.vibrate(dur, Math.max(1, Math.min(255, Math.round(k * 255))));
      } catch {
        /* ignore */
      }
      return;
    }
    // No amplitude control on the web: approximate strength with duration.
    if (typeof navigator.vibrate === "function") {
      try {
        navigator.vibrate(Math.max(1, Math.round(dur * (0.4 + 0.6 * k))));
      } catch {
        /* ignore */
      }
    }
  }

  keepScreenOn(on: boolean): void {
    this.wantWake = on;
    if (this.native) {
      try {
        this.native.setKeepScreenOn(on);
      } catch {
        /* ignore */
      }
      return;
    }
    if (on) void this.acquireWakeLock();
    else if (this.wakeLock) {
      const l = this.wakeLock;
      this.wakeLock = null;
      void l.release().catch(() => undefined);
    }
  }

  async saveFile(name: string, mime: string, data: string | Uint8Array): Promise<boolean> {
    const bytes = typeof data === "string" ? new TextEncoder().encode(data) : data;
    if (this.native) {
      try {
        return this.native.saveFile(name, mime, bytesToBase64(bytes));
      } catch (err) {
        console.warn("[luminote] saveFile nativo falhou", err);
        return false;
      }
    }
    try {
      const blob = new Blob([bytes as BlobPart], { type: mime || "application/octet-stream" });
      const url = URL.createObjectURL(blob);
      const a = document.createElement("a");
      a.href = url;
      a.download = name;
      a.rel = "noopener";
      a.style.display = "none";
      document.body.appendChild(a);
      a.click();
      a.remove();
      setTimeout(() => URL.revokeObjectURL(url), 10_000);
      return true;
    } catch (err) {
      console.warn("[luminote] download falhou", err);
      return false;
    }
  }

  onBack(fn: () => boolean): void {
    this.backHandler = fn;
  }

  exit(): void {
    if (this.native) {
      try {
        this.native.exitApp();
      } catch {
        /* ignore */
      }
      return;
    }
    try {
      window.close();
    } catch {
      /* browsers usually refuse; nothing else to do on the web */
    }
  }

  async powerInfo(): Promise<PowerInfo> {
    if (this.native) {
      const raw = safeParse(this.native.getPowerInfo());
      if (isObject(raw)) {
        return {
          batteryLevel: typeof raw.batteryLevel === "number" ? raw.batteryLevel : undefined,
          charging: typeof raw.charging === "boolean" ? raw.charging : undefined,
          thermal: typeof raw.thermal === "string" ? raw.thermal : undefined,
          powerSave: typeof raw.powerSave === "boolean" ? raw.powerSave : undefined,
        };
      }
    }
    const nav = navigator as Navigator & NavigatorExtras;
    if (typeof nav.getBattery === "function") {
      try {
        const b = await nav.getBattery();
        return { batteryLevel: b.level, charging: b.charging };
      } catch {
        /* ignore */
      }
    }
    return {};
  }

  /** Android audio output properties (sample rate, buffer, low-latency feature). */
  audioInfo(): NativeAudioInfo | null {
    if (!this.native?.getAudioInfo) return null;
    const raw = safeParse(this.native.getAudioInfo());
    return isObject(raw) ? (raw as NativeAudioInfo) : null;
  }

  private handleBack(): boolean {
    if (!this.backHandler) return false;
    try {
      return this.backHandler();
    } catch (err) {
      console.error("[luminote] erro no botão voltar", err);
      return true;
    }
  }

  private async acquireWakeLock(): Promise<void> {
    const nav = navigator as Navigator & NavigatorExtras;
    if (!nav.wakeLock || this.wakeLock || document.hidden) return;
    try {
      const lock = await nav.wakeLock.request("screen");
      this.wakeLock = lock;
      lock.addEventListener("release", () => {
        if (this.wakeLock === lock) this.wakeLock = null;
      });
    } catch {
      /* not allowed (no user activation, battery saver…) */
    }
  }
}
