/**
 * SettingsStore (Agent 4): defaults, validation/clamping, versioned persistence,
 * migrations and change notification. Side effects (audio volumes, renderer
 * quality, refresh rate, <html> classes) are applied by app.ts via subscribe().
 */

import type {
  DeepPartial,
  FpsTarget,
  HitEffectStyle,
  HitLineStyle,
  NoteColorScheme,
  ParticleLevel,
  PerformanceMode,
  QualityLevel,
  Settings,
  SettingsStore,
  UiTheme,
} from "@/contracts";
import type { NoteShape, NoteType } from "@/core/types";
import { isObject, kvGet, kvSet, safeParse } from "./kv";

export const SETTINGS_KEY = "luminote.settings.v1";
export const SETTINGS_VERSION = 1 as const;

// ---------------------------------------------------------------------------
// Allowed values
// ---------------------------------------------------------------------------

export const NOTE_TYPES: readonly NoteType[] = ["tap", "alt", "small", "big", "hold"];
export const NOTE_SHAPES: readonly NoteShape[] = ["circle", "square", "diamond", "hexagon", "bar"];
export const COLOR_SCHEMES: readonly NoteColorScheme[] = ["luminote", "sakura", "cyber", "mono", "colorblind", "custom"];
export const HIT_EFFECTS: readonly HitEffectStyle[] = ["burst", "ring", "spark", "minimal"];
export const HIT_LINES: readonly HitLineStyle[] = ["glow", "solid", "dashed", "minimal"];
export const PARTICLE_LEVELS: readonly ParticleLevel[] = ["off", "low", "normal", "high"];
export const UI_THEMES: readonly UiTheme[] = ["nocturne", "sakura", "cyber", "aurora"];
/** Wave 3: fixed menu theme; the brand cyan is the default accent. */
export const DEFAULT_ACCENT_COLOR = "#3CF2FF";
/** Old per-theme look → the curated accent closest to it (src/ui/components/accent.ts SWATCHES). */
export const LEGACY_THEME_ACCENT: Readonly<Record<UiTheme, string>> = {
  nocturne: "#3CF2FF",
  sakura: "#FF7EB9",
  cyber: "#3CF2FF",
  aurora: "#3EEBC0",
};
export const PERFORMANCE_MODES: readonly PerformanceMode[] = ["battery", "balanced", "max"];
export const FPS_TARGETS: readonly FpsTarget[] = ["auto", 30, 60, 90, 120, 144, 165, 180];
export const QUALITY_LEVELS: readonly QualityLevel[] = ["low", "medium", "high", "ultra"];
export const HITSOUND_SETS: readonly Settings["audio"]["hitsoundSet"][] = ["soft", "clap", "crystal", "off"];

export const SPEED_MIN = 1;
export const SPEED_MAX = 12;
export const OFFSET_LIMIT_MS = 500;

/** Default note colours (ARCHITECTURE §6), also the base of the "custom" scheme. */
export const DEFAULT_NOTE_COLORS: Readonly<Record<NoteType, string>> = {
  tap: "#3CF2FF",
  alt: "#FF4FA3",
  small: "#EAF6FF",
  big: "#FFC46B",
  hold: "#8B6CFF",
};

export function defaultSettings(): Settings {
  return {
    version: SETTINGS_VERSION,
    gameplay: {
      speed: 7.0,
      useChartSpeed: true,
      audioOffsetMs: 0,
      visualOffsetMs: 0,
      hitsounds: true,
      showTimingIndicator: true,
      laneCover: 0,
      showCharacter: true,
    },
    visuals: {
      shapes: { tap: "circle", alt: "square", small: "circle", big: "circle", hold: "bar" },
      colorScheme: "luminote",
      customColors: { ...DEFAULT_NOTE_COLORS },
      hitEffect: "burst",
      hitLine: "glow",
      particles: "normal",
      background: "song",
      backgroundDim: 0.35,
      animationIntensity: 1,
      uiTheme: "nocturne",
      accentColor: DEFAULT_ACCENT_COLOR,
      noteScale: 1,
    },
    audio: {
      master: 0.9,
      music: 0.8,
      sfx: 0.7,
      hitsoundSet: "soft",
      menuMusic: true,
    },
    performance: {
      mode: "balanced",
      fpsTarget: "auto",
      quality: "high",
      renderScale: 0.85,
      reduceParticles: false,
      reduceEffects: false,
      showDiagnostics: false,
    },
    haptics: { enabled: true, intensity: 0.6 },
    accessibility: {
      reduceMotion: false,
      reduceFlashing: false,
      highContrast: false,
      largeText: false,
    },
  };
}

// ---------------------------------------------------------------------------
// Validation helpers
// ---------------------------------------------------------------------------

function num(v: unknown, def: number, min: number, max: number, step = 0): number {
  if (typeof v !== "number" || !Number.isFinite(v)) return def;
  let x = Math.min(max, Math.max(min, v));
  if (step > 0) x = Math.round(x / step) * step;
  // kill float noise from the rounding (e.g. 6.300000000000001)
  return Number(x.toFixed(4));
}

function bool(v: unknown, def: boolean): boolean {
  return typeof v === "boolean" ? v : def;
}

function oneOf<T>(v: unknown, def: T, allowed: readonly T[]): T {
  return allowed.includes(v as T) ? (v as T) : def;
}

function hexColor(v: unknown, def: string): string {
  return typeof v === "string" && /^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6})$/.test(v) ? v.toUpperCase() : def;
}

/** "#rgb" / "#rrggbb" → "#RRGGBB", else `def`. */
function hex6(v: unknown, def: string): string {
  const x = hexColor(v, "");
  if (!x) return def;
  return x.length === 4 ? `#${x[1]}${x[1]}${x[2]}${x[2]}${x[3]}${x[3]}` : x;
}

function str(v: unknown, def: string, maxLen = 64): string {
  return typeof v === "string" && v.length > 0 && v.length <= maxLen ? v : def;
}

function sub(raw: Record<string, unknown>, key: string): Record<string, unknown> {
  const v = raw[key];
  return isObject(v) ? v : {};
}

/** Builds a complete, valid Settings object from anything (missing/invalid → default). */
export function sanitizeSettings(raw: unknown): Settings {
  const d = defaultSettings();
  const r = isObject(raw) ? raw : {};
  const g = sub(r, "gameplay");
  const v = sub(r, "visuals");
  const a = sub(r, "audio");
  const p = sub(r, "performance");
  const h = sub(r, "haptics");
  const x = sub(r, "accessibility");
  const shapes = sub(v, "shapes");
  const colors = sub(v, "customColors");

  const outShapes = {} as Record<NoteType, NoteShape>;
  const outColors = {} as Record<NoteType, string>;
  for (const t of NOTE_TYPES) {
    outShapes[t] = oneOf(shapes[t], d.visuals.shapes[t], NOTE_SHAPES);
    outColors[t] = hexColor(colors[t], d.visuals.customColors[t]);
  }

  return {
    version: SETTINGS_VERSION,
    gameplay: {
      speed: num(g.speed, d.gameplay.speed, SPEED_MIN, SPEED_MAX, 0.1),
      useChartSpeed: bool(g.useChartSpeed, d.gameplay.useChartSpeed),
      audioOffsetMs: num(g.audioOffsetMs, d.gameplay.audioOffsetMs, -OFFSET_LIMIT_MS, OFFSET_LIMIT_MS, 1),
      visualOffsetMs: num(g.visualOffsetMs, d.gameplay.visualOffsetMs, -OFFSET_LIMIT_MS, OFFSET_LIMIT_MS, 1),
      hitsounds: bool(g.hitsounds, d.gameplay.hitsounds),
      showTimingIndicator: bool(g.showTimingIndicator, d.gameplay.showTimingIndicator),
      laneCover: num(g.laneCover, d.gameplay.laneCover, 0, 0.5, 0.01),
      showCharacter: bool(g.showCharacter, d.gameplay.showCharacter),
    },
    visuals: {
      shapes: outShapes,
      colorScheme: oneOf(v.colorScheme, d.visuals.colorScheme, COLOR_SCHEMES),
      customColors: outColors,
      hitEffect: oneOf(v.hitEffect, d.visuals.hitEffect, HIT_EFFECTS),
      hitLine: oneOf(v.hitLine, d.visuals.hitLine, HIT_LINES),
      particles: oneOf(v.particles, d.visuals.particles, PARTICLE_LEVELS),
      background: str(v.background, d.visuals.background, 2048),
      backgroundDim: num(v.backgroundDim, d.visuals.backgroundDim, 0, 0.9, 0.01),
      animationIntensity: num(v.animationIntensity, d.visuals.animationIntensity, 0, 1, 0.01),
      // fixed theme: any old choice becomes the accent closest to it (migration, no version bump)
      uiTheme: d.visuals.uiTheme,
      accentColor: hex6(v.accentColor, LEGACY_THEME_ACCENT[oneOf(v.uiTheme, d.visuals.uiTheme, UI_THEMES)]),
      noteScale: num(v.noteScale, d.visuals.noteScale, 0.8, 1.3, 0.01),
    },
    audio: {
      master: num(a.master, d.audio.master, 0, 1, 0.01),
      music: num(a.music, d.audio.music, 0, 1, 0.01),
      sfx: num(a.sfx, d.audio.sfx, 0, 1, 0.01),
      hitsoundSet: oneOf(a.hitsoundSet, d.audio.hitsoundSet, HITSOUND_SETS),
      menuMusic: bool(a.menuMusic, d.audio.menuMusic),
    },
    performance: {
      mode: oneOf(p.mode, d.performance.mode, PERFORMANCE_MODES),
      fpsTarget: oneOf(p.fpsTarget, d.performance.fpsTarget, FPS_TARGETS),
      quality: oneOf(p.quality, d.performance.quality, QUALITY_LEVELS),
      renderScale: num(p.renderScale, d.performance.renderScale, 0.5, 1, 0.05),
      reduceParticles: bool(p.reduceParticles, d.performance.reduceParticles),
      reduceEffects: bool(p.reduceEffects, d.performance.reduceEffects),
      showDiagnostics: bool(p.showDiagnostics, d.performance.showDiagnostics),
    },
    haptics: {
      enabled: bool(h.enabled, d.haptics.enabled),
      intensity: num(h.intensity, d.haptics.intensity, 0, 1, 0.01),
    },
    accessibility: {
      reduceMotion: bool(x.reduceMotion, d.accessibility.reduceMotion),
      reduceFlashing: bool(x.reduceFlashing, d.accessibility.reduceFlashing),
      highContrast: bool(x.highContrast, d.accessibility.highContrast),
      largeText: bool(x.largeText, d.accessibility.largeText),
    },
  };
}

/** Recursive merge of plain objects; arrays and primitives in `patch` replace. */
export function deepMerge<T>(base: T, patch: DeepPartial<T> | undefined): T {
  if (!isObject(patch)) return base;
  const out: Record<string, unknown> = { ...(base as Record<string, unknown>) };
  for (const [k, pv] of Object.entries(patch)) {
    if (pv === undefined) continue;
    const bv = out[k];
    out[k] = isObject(bv) && isObject(pv) ? deepMerge(bv, pv as DeepPartial<typeof bv>) : pv;
  }
  return out as T;
}

// ---------------------------------------------------------------------------
// Migrations: MIGRATIONS[n] converts a raw object of version n to version n+1.
// Add an entry whenever Settings.version is bumped (and keep the old key readable).
// ---------------------------------------------------------------------------

type RawSettings = Record<string, unknown>;
const MIGRATIONS: Record<number, (raw: RawSettings) => RawSettings> = {
  // 1: (raw) => ({ ...raw, version: 2, newSection: {...} }),
};

export function migrateSettings(raw: unknown): unknown {
  if (!isObject(raw)) return raw;
  let cur: RawSettings = raw;
  let ver = typeof cur.version === "number" ? cur.version : SETTINGS_VERSION;
  while (ver < SETTINGS_VERSION && MIGRATIONS[ver]) {
    cur = MIGRATIONS[ver](cur);
    ver += 1;
  }
  return cur;
}

// ---------------------------------------------------------------------------
// Store
// ---------------------------------------------------------------------------

function freezeDeep<T>(o: T): Readonly<T> {
  if (isObject(o)) {
    for (const v of Object.values(o)) freezeDeep(v);
    Object.freeze(o);
  }
  return o;
}

export interface SettingsStoreOptions {
  /** First run only: OS "reduce motion" preference. */
  prefersReducedMotion?: boolean;
}

export class LocalSettingsStore implements SettingsStore {
  private current: Readonly<Settings>;
  private readonly listeners = new Set<(s: Readonly<Settings>) => void>();
  private saveTimer = 0;
  readonly firstRun: boolean;

  constructor(opts: SettingsStoreOptions = {}) {
    const stored = safeParse(kvGet(SETTINGS_KEY));
    this.firstRun = stored === undefined;
    const initial = sanitizeSettings(migrateSettings(stored));
    if (this.firstRun && opts.prefersReducedMotion) initial.accessibility.reduceMotion = true;
    this.current = freezeDeep(initial);
    if (this.firstRun) this.flush();
  }

  get(): Readonly<Settings> {
    return this.current;
  }

  update(patch: DeepPartial<Settings>): void {
    const next = sanitizeSettings(deepMerge<Settings>(structuredCloneSafe(this.current), patch));
    if (JSON.stringify(next) === JSON.stringify(this.current)) return;
    this.commit(next);
  }

  reset(section?: keyof Omit<Settings, "version">): void {
    const d = defaultSettings();
    if (!section) {
      this.commit(d);
      return;
    }
    const next = structuredCloneSafe(this.current) as Settings;
    (next as unknown as Record<string, unknown>)[section] = d[section];
    this.commit(sanitizeSettings(next));
  }

  subscribe(fn: (s: Readonly<Settings>) => void): () => void {
    this.listeners.add(fn);
    return () => this.listeners.delete(fn);
  }

  /** Write pending changes now (called on page hide). */
  flush(): void {
    if (this.saveTimer) {
      clearTimeout(this.saveTimer);
      this.saveTimer = 0;
    }
    kvSet(SETTINGS_KEY, JSON.stringify(this.current));
  }

  private commit(next: Settings): void {
    this.current = freezeDeep(next);
    // Sliders fire many updates; batch the disk write.
    if (this.saveTimer) clearTimeout(this.saveTimer);
    this.saveTimer = window.setTimeout(() => this.flush(), 250);
    for (const fn of [...this.listeners]) {
      try {
        fn(this.current);
      } catch (err) {
        console.error("[luminote] erro em assinante de configurações", err);
      }
    }
  }
}

function structuredCloneSafe<T>(o: T): T {
  return JSON.parse(JSON.stringify(o)) as T;
}
