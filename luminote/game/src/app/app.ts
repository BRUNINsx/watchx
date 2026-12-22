/**
 * App bootstrap (Agent 4): builds the AppContext from the module factories
 * (ARCHITECTURE §9), wires settings side effects, lifecycle, back handling,
 * menu music, the main loop and diagnostics, then opens the first screen.
 *
 * Test hook: window.__luminote = { ctx, version, ready, … } (see LuminoteDebug).
 */

import type {
  AppContext,
  AudioEngine,
  PlayController,
  PlayOptions,
  Renderer,
  ScreenId,
  Settings,
  TransitionLayer,
} from "@/contracts";
import { createAudioEngine } from "@/audio";
import { createPlayController } from "@/game";
import { createRenderer } from "@/render";
import { createScreens, createTransitionLayer, installUi } from "@/ui";
import { createFallbackRenderer } from "./fallback-renderer";
import { t } from "./i18n";
import { HttpSongLibrary } from "./library";
import { createImportScreen } from "@/ui/views/import";
import { AppLoop } from "./loop";
import { MenuMusicDirector } from "./menu-music";
import { AppPerfMonitor, DiagOverlay, lowerParticles } from "./perf";
import { AppPlatform } from "./platform";
import type { PowerInfo } from "./platform";
import { AppRouter } from "./router";
import { LocalSettingsStore } from "./settings";
import { LocalRecordsStore } from "./storage";
import { showToast } from "./toast";

export const APP_VERSION: string = __APP_VERSION__;
export const BUILD_TIME: string = __BUILD_TIME__;

export interface LuminoteDebug {
  ctx: AppContext;
  version: string;
  buildTime: string;
  /** true once the first screen has entered. */
  ready: boolean;
  router: AppRouter;
  settings: LocalSettingsStore;
  records: LocalRecordsStore;
  library: HttpSongLibrary;
  platform: AppPlatform;
  perf: AppPerfMonitor;
  loop: AppLoop;
  menuMusic: MenuMusicDirector;
  /** Play controller created most recently via ctx.createPlay (null when none). */
  activePlay(): PlayController | null;
  /** Effective renderer quality currently applied. */
  quality(): Parameters<Renderer["setQuality"]>[0];
}

declare global {
  interface Window {
    __luminote?: LuminoteDebug;
  }
}

const THERMAL_HOT = new Set(["severe", "critical", "emergency", "shutdown"]);

function el<T extends HTMLElement>(id: string): T {
  const e = document.getElementById(id);
  if (!e) throw new Error(`#${id} ausente no index.html`);
  return e as T;
}

function delay(ms: number): Promise<void> {
  return new Promise((r) => setTimeout(r, ms));
}

export async function startApp(): Promise<AppContext> {
  const root = document.documentElement;
  const stage = el<HTMLCanvasElement>("stage");
  const screensEl = el<HTMLElement>("screens");
  const overlayEl = el<HTMLElement>("overlay");
  const diagEl = el<HTMLElement>("diag");

  installUi();

  // ---------------------------------------------------------------- services
  const settings = new LocalSettingsStore({
    prefersReducedMotion: window.matchMedia?.("(prefers-reduced-motion: reduce)").matches ?? false,
  });
  const records = new LocalRecordsStore();
  const library = new HttpSongLibrary();
  const platform = new AppPlatform(() => settings.get().haptics);
  const audio: AudioEngine = createAudioEngine();

  let renderer: Renderer;
  try {
    renderer = createRenderer(stage);
  } catch (err) {
    console.error("[luminote] renderer indisponível; usando fundo simplificado", err);
    renderer = createFallbackRenderer(stage);
  }

  let transition: TransitionLayer;
  try {
    transition = createTransitionLayer(overlayEl);
  } catch (err) {
    console.error("[luminote] camada de transição indisponível", err);
    transition = { run: async (_k, swap) => swap() };
  }

  const perf = new AppPerfMonitor({
    audioLatencyMs: () => {
      const l = audio.latencyInfo();
      return l.baseLatencyMs + l.outputLatencyMs;
    },
  });
  perf.onRafRateChange = (hz) => platform.setMeasuredRefreshRate(hz);

  const menuMusic = new MenuMusicDirector(audio, library, settings);
  let activePlay: PlayController | null = null;

  // ---------------------------------------------------------------- router
  const router = new AppRouter(screensEl, transition, {
    afterSwap(_from, to) {
      menuMusic.setScreen(to);
      platform.keepScreenOn(to === "play");
      perf.holdAdaptive(1500);
      if (to === "play") perf.resetDrops();
      if (to !== "play") activePlay = null;
      root.dataset.screen = to;
    },
    onError() {
      showToast(t("app.error.screen"));
    },
  });

  const ctx: AppContext = {
    router,
    settings,
    records,
    library,
    audio,
    renderer,
    platform,
    perf,
    createPlay(opts: PlayOptions): PlayController {
      const c = createPlayController(audio, opts);
      activePlay = c;
      return c;
    },
    session: {},
    t,
  };

  // ---------------------------------------------------------------- settings side effects
  let lastQualityKey = "";
  let appliedQuality: Parameters<Renderer["setQuality"]>[0] = {
    quality: "high",
    renderScale: 0.85,
    particles: "normal",
    reduceEffects: false,
    reduceFlashing: false,
  };

  const applyQuality = (s: Readonly<Settings>): void => {
    const battery = s.performance.mode === "battery";
    const qOrder = ["low", "medium", "high", "ultra"] as const;
    let quality = s.performance.quality;
    if (battery && qOrder.indexOf(quality) > 1) quality = "medium";
    const userScale = Math.min(s.performance.renderScale, battery ? 0.75 : 1);
    const renderScale = Math.max(0.5, Math.round((userScale - 0.1 * perf.adaptive.scaleSteps) * 100) / 100);
    let particles = s.visuals.particles;
    if (s.accessibility.reduceMotion) particles = "off";
    else {
      if (s.performance.reduceParticles) particles = lowerParticles(particles, 1);
      particles = lowerParticles(particles, perf.adaptive.particleSteps);
    }
    const q = {
      quality,
      renderScale,
      particles,
      reduceEffects: s.performance.reduceEffects || s.accessibility.reduceMotion,
      reduceFlashing: s.accessibility.reduceFlashing,
    };
    perf.effectiveScale = renderScale;
    const key = JSON.stringify(q);
    if (key === lastQualityKey) return;
    lastQualityKey = key;
    appliedQuality = q;
    try {
      renderer.setQuality(q);
    } catch (err) {
      console.error("[luminote] setQuality falhou", err);
    }
  };
  perf.onAdaptiveChange = () => applyQuality(settings.get());

  const diag = new DiagOverlay(diagEl, {
    perf,
    renderer,
    screen: () => router.current,
    quality: () =>
      `${appliedQuality.quality} · partíc. ${appliedQuality.particles} · adapt −${perf.adaptive.scaleSteps}/${perf.adaptive.particleSteps}`,
    audio: () => audio.latencyInfo(),
    power: () => powerText,
    t,
  });

  let prev: Readonly<Settings> | null = null;
  const applySettings = (s: Readonly<Settings>): void => {
    try {
      audio.setVolumes({ master: s.audio.master, music: s.audio.music, sfx: s.audio.sfx });
    } catch (err) {
      console.error("[luminote] setVolumes falhou", err);
    }

    root.dataset.theme = s.visuals.uiTheme;
    root.classList.toggle("reduce-motion", s.accessibility.reduceMotion);
    root.classList.toggle("reduce-flashing", s.accessibility.reduceFlashing);
    root.classList.toggle("high-contrast", s.accessibility.highContrast);
    root.classList.toggle("large-text", s.accessibility.largeText);
    root.classList.toggle("reduce-effects", s.performance.reduceEffects);
    root.dataset.perfMode = s.performance.mode;
    root.dataset.quality = s.performance.quality;
    root.style.setProperty("--ln-motion", String(s.accessibility.reduceMotion ? 0 : s.visuals.animationIntensity));

    const perfChanged =
      !prev ||
      prev.performance.mode !== s.performance.mode ||
      prev.performance.fpsTarget !== s.performance.fpsTarget ||
      prev.performance.renderScale !== s.performance.renderScale ||
      prev.performance.quality !== s.performance.quality;
    perf.configure(s.performance.mode, s.performance.fpsTarget, Math.min(s.performance.renderScale, s.performance.mode === "battery" ? 0.75 : 1));
    if (perfChanged) {
      if (prev) perf.resetAdaptive();
      platform.setPreferredRefreshRate(perf.desiredDisplayRate());
    }
    applyQuality(s);
    diag.setVisible(s.performance.showDiagnostics);
    if (!prev || prev.audio.menuMusic !== s.audio.menuMusic) menuMusic.sync();
    prev = s;
  };
  applySettings(settings.get());
  settings.subscribe(applySettings);

  // ---------------------------------------------------------------- display / power
  let powerText = "—";
  const refreshDisplay = (): void => {
    void platform.displayInfo().then((info) => {
      perf.setDisplayInfo(info);
      platform.setPreferredRefreshRate(perf.desiredDisplayRate());
    });
  };
  refreshDisplay();
  const pollPower = async (): Promise<void> => {
    const p: PowerInfo = await platform.powerInfo().catch(() => ({}) as PowerInfo);
    const parts: string[] = [];
    if (p.batteryLevel !== undefined) parts.push(`${Math.round(p.batteryLevel * 100)}%${p.charging ? "⚡" : ""}`);
    if (p.thermal) parts.push(`térmico ${p.thermal}`);
    if (p.powerSave) parts.push("economia");
    powerText = parts.join(" · ") || "—";
    const hot = p.thermal !== undefined && THERMAL_HOT.has(p.thermal);
    perf.setThermalCap(hot ? 60 : null);
    if (hot) platform.setPreferredRefreshRate(perf.desiredDisplayRate());
  };
  void pollPower();
  window.setInterval(() => {
    if (!document.hidden) void pollPower();
  }, 30_000);

  // ---------------------------------------------------------------- loop
  const loop = new AppLoop({
    perf,
    renderer,
    audio,
    diag,
    settings: () => settings.get(),
    activeScreen: () => router.active,
    currentId: () => router.current,
  });

  const onResize = (): void => {
    try {
      renderer.resize();
    } catch (err) {
      console.error("[luminote] resize falhou", err);
    }
  };
  window.addEventListener("resize", onResize);
  window.addEventListener("orientationchange", () => setTimeout(onResize, 120));
  onResize();

  // ---------------------------------------------------------------- audio unlock (first gesture)
  const unlockEvents = ["pointerdown", "touchend", "keydown", "click"] as const;
  const tryUnlock = (): void => {
    audio
      .unlock()
      .then(() => {
        if (audio.context.state === "running") {
          for (const ev of unlockEvents) window.removeEventListener(ev, tryUnlock, true);
          menuMusic.setUnlocked();
        }
      })
      .catch(() => undefined);
  };
  for (const ev of unlockEvents) window.addEventListener(ev, tryUnlock, { capture: true, passive: true });

  // ---------------------------------------------------------------- lifecycle
  let suspendedByApp = false;
  const pauseEverything = (): void => {
    settings.flush();
    if (router.current === "play" && activePlay && !activePlay.paused) {
      try {
        activePlay.pause();
      } catch (err) {
        console.error("[luminote] pause falhou", err);
      }
      window.dispatchEvent(new CustomEvent("luminote:pause-request"));
    }
    if (audio.context.state === "running") {
      suspendedByApp = true;
      void audio.context.suspend().catch(() => undefined);
    }
  };
  const resumeEverything = (): void => {
    if (suspendedByApp) {
      suspendedByApp = false;
      void audio.context.resume().catch(() => undefined);
    }
    menuMusic.sync();
  };
  document.addEventListener("visibilitychange", () => {
    if (document.hidden) {
      pauseEverything();
      loop.stop();
    } else {
      loop.start();
      resumeEverything();
      refreshDisplay();
    }
  });
  window.addEventListener("pagehide", () => settings.flush());
  window.__luminoteLifecycle = (state) => {
    if (state === "pause" || state === "focus-loss") pauseEverything();
    else if (state === "resume" || state === "focus-gain") {
      if (!document.hidden) resumeEverything();
    }
  };

  // ---------------------------------------------------------------- back button
  let lastRootBack = Number.NEGATIVE_INFINITY;
  platform.onBack(() => {
    if (router.transitioning) return true;
    const screen = router.active;
    if (screen?.onBack) {
      try {
        if (screen.onBack()) return true;
      } catch (err) {
        console.error("[luminote] onBack da tela falhou", err);
      }
    }
    if (router.canGoBack()) {
      void router.back();
      return true;
    }
    if (router.current !== "home" && router.current !== "title" && router.has("home")) {
      void router.go("home", undefined, "slide-right");
      return true;
    }
    const now = performance.now();
    if (now - lastRootBack < 2000) {
      if (platform.kind === "android") return false; // shell finishes the Activity
      platform.exit();
      return true;
    }
    lastRootBack = now;
    showToast(t("app.exitHint"));
    return true;
  });

  // ---------------------------------------------------------------- screens
  const screens = createScreens(ctx);
  router.register(screens);
  // "Importar minha música" (Import agent): self-contained screen, registered here
  if (!router.has("import")) router.register({ import: createImportScreen(ctx) });

  const debug: LuminoteDebug = {
    ctx,
    version: APP_VERSION,
    buildTime: BUILD_TIME,
    ready: false,
    router,
    settings,
    records,
    library,
    platform,
    perf,
    loop,
    menuMusic,
    activePlay: () => activePlay,
    quality: () => appliedQuality,
  };
  window.__luminote = debug;

  loop.start();

  // Preload catalog + fonts behind the boot splash (bounded wait).
  const fontsReady = (document as Document & { fonts?: FontFaceSet }).fonts?.ready ?? Promise.resolve();
  await Promise.race([Promise.all([library.load(), fontsReady]), delay(6000)]);
  if (library.songs().length === 0) console.warn("[luminote] nenhuma música carregada", library.issues);
  menuMusic.sync();

  const order: ScreenId[] = ["title", "home", "library"];
  const first = order.find((id) => router.has(id)) ?? (Object.keys(screens)[0] as ScreenId | undefined);
  if (!first) throw new Error("nenhuma tela registrada (createScreens vazio)");
  await router.go(first, undefined, "fade");

  debug.ready = true;
  root.classList.remove("is-booting");
  document.getElementById("boot")?.classList.add("is-done");
  setTimeout(() => document.getElementById("boot")?.remove(), 800);
  return ctx;
}
