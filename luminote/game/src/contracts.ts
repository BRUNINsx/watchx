/**
 * Luminote — cross-module runtime contracts (CONTRACT FILE).
 *
 * Each interface names the module that implements it. Modules talk to each
 * other only through these interfaces, so they can be built and tested in
 * parallel. Edit with care: changes ripple across audio, game, render, ui, app.
 *
 * Time domains (never mix them up):
 *  - songMs : position on the song's audio timeline in milliseconds (0 = first
 *             sample of the audio file). Notes and judgements live here.
 *  - perfMs : performance.now() / Event.timeStamp domain (wall clock).
 *  - beat   : musical time from the chart's BPM map (core/timing-map.ts).
 * Scroll speed is purely visual: notes travel at a speed set by the player,
 * whatever the song's BPM. BPM only feeds beat-synced visual effects.
 */

import type {
  Difficulty,
  GameEvent,
  LaneCount,
  NoteShape,
  NoteType,
  ParsedChart,
  PlayResult,
  RecordEntry,
  ScoreState,
  SongMeta,
} from "./core/types";

// ===========================================================================
// Settings (implemented in src/app/settings.ts — Agent 4)
// ===========================================================================

export type QualityLevel = "low" | "medium" | "high" | "ultra";
export type PerformanceMode = "battery" | "balanced" | "max";
/** "auto" = highest stable rate the display offers (within the performance mode). */
export type FpsTarget = "auto" | 30 | 60 | 90 | 120 | 144 | 165 | 180;
export type ParticleLevel = "off" | "low" | "normal" | "high";
export type HitEffectStyle = "burst" | "ring" | "spark" | "minimal";
export type HitLineStyle = "glow" | "solid" | "dashed" | "minimal";
export type NoteColorScheme = "luminote" | "sakura" | "cyber" | "mono" | "colorblind" | "custom";
export type UiTheme = "nocturne" | "sakura" | "cyber" | "aurora";

export interface Settings {
  version: 1;
  gameplay: {
    /** Player scroll speed 1.0..12.0 (approachMs = 4000·0.1^((speed−1)/11), core/speed.ts). Independent of BPM. */
    speed: number;
    /** Apply the chart's speedMultiplier on top of `speed`. */
    useChartSpeed: boolean;
    /** + = judge later (audio arrives later than expected). Calibrated in settings. */
    audioOffsetMs: number;
    /** visualMs = songMs + visualOffsetMs: + = notes reach the hit line earlier. Purely visual (see CHART_FORMAT.md §3.1). */
    visualOffsetMs: number;
    hitsounds: boolean;
    /** Show EARLY/LATE under the judgement text. */
    showTimingIndicator: boolean;
    /** Lane cover (0..0.5 of playfield height hidden from the top). */
    laneCover: number;
    /** Small Beatrix beside the lanes (only where there is free space; off with reduced motion/effects). */
    showCharacter: boolean;
  };
  visuals: {
    shapes: Record<NoteType, NoteShape>;
    colorScheme: NoteColorScheme;
    /** Used when colorScheme === "custom": one colour per NoteType, CSS hex. */
    customColors: Record<NoteType, string>;
    hitEffect: HitEffectStyle;
    hitLine: HitLineStyle;
    particles: ParticleLevel;
    /** "song" = scene chosen by the song, a scene id, or "custom" (user image). */
    background: string;
    /** 0..0.9 darkening over the background during play. */
    backgroundDim: number;
    /** 0..1, scales parallax, pulses, camera shake, UI motion. */
    animationIntensity: number;
    /**
     * @deprecated Wave 3: the menu has one fixed theme; always "nocturne". Kept so old
     * saves still parse. The player picks only `accentColor`.
     */
    uiTheme: UiTheme;
    /** Menu accent colour, CSS hex "#RRGGBB". The UI derives the palette; renderer.setAccent tints scenes. */
    accentColor: string;
    /** Note size multiplier 0.8..1.3. */
    noteScale: number;
  };
  audio: {
    master: number; // 0..1
    music: number; // 0..1
    sfx: number; // 0..1 (UI + hitsounds)
    hitsoundSet: "soft" | "clap" | "crystal" | "off";
    menuMusic: boolean;
  };
  performance: {
    mode: PerformanceMode;
    fpsTarget: FpsTarget;
    quality: QualityLevel;
    /** 0.5..1 resolution scale for the background scene only. */
    renderScale: number;
    reduceParticles: boolean;
    reduceEffects: boolean;
    showDiagnostics: boolean;
  };
  haptics: { enabled: boolean; intensity: number /* 0..1 */ };
  accessibility: {
    reduceMotion: boolean;
    reduceFlashing: boolean;
    highContrast: boolean;
    largeText: boolean;
  };
}

export interface SettingsStore {
  get(): Readonly<Settings>;
  /** Deep-merge a partial update, persist, notify subscribers. */
  update(patch: DeepPartial<Settings>): void;
  reset(section?: keyof Omit<Settings, "version">): void;
  subscribe(fn: (s: Readonly<Settings>) => void): () => void;
}

export type DeepPartial<T> = { [K in keyof T]?: T[K] extends object ? DeepPartial<T[K]> : T[K] };

// ===========================================================================
// Storage (implemented in src/app/storage.ts — Agent 4)
// ===========================================================================

export interface RecordsStore {
  get(songId: string, difficulty: Difficulty): RecordEntry | undefined;
  all(): RecordEntry[];
  /** Saves the play, returns the previous record (if any) and whether it is a new best. */
  submit(result: PlayResult): { previous?: RecordEntry; current: RecordEntry; newBest: boolean };
  /** Recent plays history (newest first, capped). */
  history(limit?: number): PlayResult[];
  favorites(): Set<string>;
  toggleFavorite(songId: string): boolean;
}

// ===========================================================================
// Song library (implemented in src/app/library.ts — Agent 4)
// ===========================================================================

export interface LoadedSong {
  meta: SongMeta;
  /** Absolute/relative URL to the song folder (ends with "/"). */
  baseUrl: string;
  coverUrl: string;
  audioUrl: string;
}

export interface SongLibrary {
  load(): Promise<LoadedSong[]>;
  songs(): LoadedSong[];
  byId(id: string): LoadedSong | undefined;
  loadChart(song: LoadedSong, difficulty: Difficulty): Promise<ParsedChart>;
  /** True once load() finished (the list is complete: catalog + personal pack + imported songs). */
  readonly loaded?: boolean;
  /** Called whenever songs() changes (load finished, pack retried, imported songs refreshed). Returns an unsubscribe. */
  onChange?(fn: () => void): () => void;
}

// ===========================================================================
// Audio (implemented in src/audio/engine.ts — Agent 2)
// ===========================================================================

/** The authoritative song clock. Never derived from frame counts. */
export interface SongClock {
  /** Current song position in ms as heard by the player (output latency compensated). */
  nowMs(): number;
  /** Map an input event timestamp (perfMs) to songMs, for frame-independent judging. */
  perfToSongMs(perfMs: number): number;
  readonly playing: boolean;
  /** Song playback rate (1 = normal). Reserved for practice mode. */
  readonly rate: number;
}

export interface AudioEngine {
  readonly context: AudioContext;
  /** Must be called from a user gesture on first interaction (unlocks audio). */
  unlock(): Promise<void>;
  /** Decode (cached) audio at url. */
  load(url: string): Promise<AudioBuffer>;
  /** Start the song so that songMs 0 plays at (now + leadInMs). Returns its clock. */
  playSong(buffer: AudioBuffer, opts?: { leadInMs?: number; startAtMs?: number }): SongClock;
  pauseSong(): void;
  /** Resume after pauseSong(); `rewindMs` lets the UI rewind a bit before resuming. */
  resumeSong(rewindMs?: number): void;
  stopSong(): void;
  /** Looping preview with fades (library). Cancels any previous preview. `beat` feeds menuBeat(). */
  playPreview(url: string, startMs: number, durationMs: number, beat?: { bpm: number; offsetMs: number }): Promise<void>;
  stopPreview(fadeMs?: number): void;
  /** Background music for menus (loops). `bpm`/`offsetMs` feed menuBeat(). */
  playMenuMusic(url: string, opts?: { loopStartMs?: number; loopEndMs?: number; bpm?: number; offsetMs?: number }): Promise<void>;
  stopMenuMusic(fadeMs?: number): void;
  /** Duck/unduck menu music (e.g. while a preview plays). */
  setMenuDuck(amount: number): void;
  /** Hitsound / UI sound, scheduled as soon as possible. */
  playSfx(name: SfxName, opts?: { volume?: number; pan?: number }): void;
  /** Linear 0..1 volumes. */
  setVolumes(v: { master: number; music: number; sfx: number }): void;
  /** For beat-reactive visuals in menus: current menu/preview beat phase info. */
  menuBeat(): { beat: number; bpm: number; energy: number } | null;
  /** Real-time RMS energy 0..1 of whatever music is playing (song, preview or menu). */
  energy(): number;
  /** Diagnostics: output latency estimate etc. */
  latencyInfo(): { baseLatencyMs: number; outputLatencyMs: number; sampleRate: number };
  /**
   * Calibration metronome: click on every beat at `bpm` starting ~1 s from now.
   * Returns a clock where beat n sounds at songMs = n * 60000 / bpm (n ≥ 0).
   * Stops any song/preview. stopMetronome() ends it.
   */
  startMetronome(bpm: number): SongClock;
  stopMetronome(): void;
}

export type SfxName =
  | "hit-soft"
  | "hit-clap"
  | "hit-crystal"
  | "hit-big"
  | "ui-tap"
  | "ui-back"
  | "ui-select"
  | "ui-confirm"
  | "ui-swipe"
  | "result-rank"
  | "count"
  // Wave 3 (docs/SFX.md) — added, all optional to use
  | "hit-release" // hold note released cleanly
  | "ui-hover" // focus/hover moves (pentatonic walk)
  | "ui-toggle-on"
  | "ui-toggle-off"
  | "ui-tick" // slider step / scroll detent
  | "ui-open" // panel, sheet or modal opens
  | "ui-close" // panel, sheet or modal closes
  | "ui-error" // not allowed / failed
  | "ui-start" // start a song (song select → play)
  | "result-reveal"; // results screen score reveal

// ===========================================================================
// Gameplay controller (implemented in src/game/play-controller.ts — Agent 2)
// ===========================================================================

/** Geometry of the lanes on screen, in CSS pixels. Provided by the renderer. */
export interface LaneLayout {
  lanes: LaneCount;
  /** left edge of lane 0 */
  left: number;
  /** total width of all lanes */
  width: number;
  /** y of the hit line */
  hitLineY: number;
  /** viewport height */
  height: number;
}

export interface PlayOptions {
  song: LoadedSong;
  chart: ParsedChart;
  /** Effective scroll speed already including the chart multiplier when enabled. */
  speed: number;
  audioOffsetMs: number;
  visualOffsetMs: number;
  autoplay: boolean;
  hitsounds: boolean;
  hitsoundSet: Settings["audio"]["hitsoundSet"];
  /** Lead-in before the first note, ms (default 2000). */
  leadInMs?: number;
}

/** What the renderer needs every frame. Reused object; do not keep references across frames. */
export interface PlayFrame {
  /** songMs used for drawing (clock + visual offset). */
  visualMs: number;
  /** ms a note takes from spawn (top) to the hit line, from core/speed.ts */
  approachMs: number;
  /** Beat position (fractional) for beat-synced effects. */
  beat: number;
  bpm: number;
  /** Lanes currently pressed (for lane glow). */
  lanesDown: readonly boolean[];
  score: Readonly<ScoreState>;
  /** 0..1 progress through the song. */
  progress: number;
}

export interface PlayController {
  readonly chart: ParsedChart;
  readonly clock: SongClock;
  /** Starts audio + lead-in. Resolves when audio is scheduled. */
  start(): Promise<void>;
  pause(): void;
  /** Resumes immediately (UI shows its own countdown before calling). */
  resume(): void;
  restart(): Promise<void>;
  dispose(): void;
  readonly paused: boolean;
  /**
   * Bind pointer/touch/keyboard input to the play surface. The controller maps
   * x positions to lanes using `layout()` and judges with event timestamps.
   */
  attachInput(el: HTMLElement, layout: () => LaneLayout): void;
  /** Advance the simulation to the current clock time and return the frame state. */
  tick(): PlayFrame;
  /** Iterate notes visible in [visualMs - 200, visualMs + approachMs]; no allocations. */
  forEachVisibleNote(fn: (note: import("./core/types").Note, state: NoteRenderState) => void): void;
  /** Subscribe to gameplay events (judgements, holds, combo breaks). */
  onEvent(fn: (e: GameEvent) => void): () => void;
  /** Fires once after the last note + outro; result already final. */
  onFinish(fn: (r: PlayResult) => void): () => void;
}

/** Per-note runtime state for rendering. */
export interface NoteRenderState {
  /** "pending" (not yet judged), "holding" (hold in progress), "done" (judged/hidden). */
  status: "pending" | "holding" | "done";
  /** For holds being held: songMs until which the bar is consumed. */
  holdProgressMs: number;
  /** Missed notes keep falling faded for a moment. */
  missed: boolean;
}

// ===========================================================================
// Rendering (implemented in src/render — Agent 3)
// ===========================================================================

export interface SceneUniforms {
  timeSec: number; // wall-clock seconds since scene start
  beat: number; // fractional beat (0 if no music)
  bpm: number;
  energy: number; // 0..1 music energy
  intensity: number; // 0..1 animation intensity (settings × reduce motion)
  /** Parallax offset -1..1 (menus: pointer/gyro drift, play: subtle sway). */
  parallax: [number, number];
  /** 0..1 extra brightness kick on judgements / beats. */
  flash: number;
}

export interface SceneDef {
  id: string;
  name: string; // pt-BR display name
  description: string;
  /** Representative colours for UI (hex). */
  palette: { sky: string; glow: string; accent: string };
}

export interface Renderer {
  /** Attach to the full-screen canvas (created once by the app). */
  readonly canvas: HTMLCanvasElement;
  readonly scenes: readonly SceneDef[];
  /** Crossfade to another scene (ms). Accepts "custom" with an image URL. */
  setScene(id: string, opts?: { fadeMs?: number; customImageUrl?: string }): void;
  /** Background dimming 0..1 (play uses settings.backgroundDim). */
  setDim(dim: number, fadeMs?: number): void;
  /** Called by the app loop every frame (dtMs = time since previous frame). */
  frame(dtMs: number, u: Partial<SceneUniforms>): void;
  /** Gameplay layer on/off; when on, renderer draws the playfield using the controller. */
  beginPlay(ctrl: PlayController, opts: PlayVisualOptions): void;
  /**
   * The play screen calls `ctrl.tick()` once per frame in its `update()` and hands the
   * resulting frame here. The app loop runs `screen.update()` BEFORE `renderer.frame()`,
   * so the playfield is always drawn with this frame's state. The renderer never calls tick().
   */
  setPlayFrame(frame: PlayFrame): void;
  endPlay(): void;
  /** Lane geometry for input mapping (valid after beginPlay and on resize). */
  laneLayout(): LaneLayout;
  /** Spawn a judgement effect (called by UI layer from controller events). */
  effect(e: GameEvent): void;
  /** Quality knobs from settings/perf manager. */
  setQuality(q: { quality: QualityLevel; renderScale: number; particles: ParticleLevel; reduceEffects: boolean; reduceFlashing: boolean }): void;
  resize(): void;
  /** Stats for diagnostics. */
  stats(): { drawCalls: number; particles: number; gpuMs?: number };
}

export interface PlayVisualOptions {
  shapes: Record<NoteType, NoteShape>;
  colors: Record<NoteType, string>;
  hitEffect: HitEffectStyle;
  hitLine: HitLineStyle;
  noteScale: number;
  laneCover: number;
  intensity: number;
}

// ===========================================================================
// Screens & navigation (router in src/app/router.ts — Agent 4; screens — Agent 3)
// ===========================================================================

export type ScreenId =
  | "boot"
  | "title"
  | "home"
  | "library"
  | "play"
  | "results"
  | "records"
  | "customize"
  | "settings"
  | "editor"
  | "credits"
  /** "Importar minha música" (src/ui/views/import.ts). */
  | "import";

export type TransitionKind = "fade" | "slide-left" | "slide-right" | "zoom" | "particles";

export interface Screen<P = unknown> {
  readonly id: ScreenId;
  /** Root element owned by the screen; the router mounts it. */
  readonly el: HTMLElement;
  /** Build/refresh DOM. Called before the enter animation. */
  mount(params: P): void | Promise<void>;
  /** Entrance animation; resolve when finished. */
  enter(from: ScreenId | null): Promise<void>;
  /** Exit animation; resolve when finished. Router unmounts afterwards. */
  exit(to: ScreenId): Promise<void>;
  unmount(): void;
  /** Hardware back button / Esc. Return true if handled. */
  onBack?(): boolean;
  /** Per-frame hook while active (dt in ms). Keep it cheap. */
  update?(dtMs: number): void;
}

export interface Router {
  go<P>(id: ScreenId, params?: P, transition?: TransitionKind): Promise<void>;
  back(): Promise<void>;
  readonly current: ScreenId | null;
}

// ===========================================================================
// Platform bridge (implemented in src/app/platform.ts — Agent 4)
// Android shell exposes window.LuminoteNative; desktop/web fall back gracefully.
// ===========================================================================

export interface DisplayInfo {
  /** Current refresh rate reported by the OS (Hz), or estimated from rAF on web. */
  refreshRate: number;
  /** Refresh rates the display supports at the current resolution. */
  supportedRates: number[];
  widthPx: number;
  heightPx: number;
  density: number;
  source: "native" | "estimated";
}

export interface Platform {
  readonly kind: "android" | "web" | "desktop";
  displayInfo(): Promise<DisplayInfo>;
  /** Ask the OS for a refresh rate (Android: preferredDisplayModeId). No-op on web. */
  setPreferredRefreshRate(hz: number | null): void;
  vibrate(ms: number, intensity: number): void;
  keepScreenOn(on: boolean): void;
  /** Save/export a text or binary file (editor charts, backups). */
  saveFile(name: string, mime: string, data: string | Uint8Array): Promise<boolean>;
  /** Register the back handler (Android back button / Esc). */
  onBack(fn: () => boolean): void;
  exit(): void;
  /** Battery / thermal hints when available. */
  powerInfo(): Promise<{ batteryLevel?: number; charging?: boolean; thermal?: string }>;
}

// ===========================================================================
// App context handed to every screen (created in src/app/app.ts — Agent 4)
// ===========================================================================

export interface AppContext {
  router: Router;
  settings: SettingsStore;
  records: RecordsStore;
  library: SongLibrary;
  audio: AudioEngine;
  renderer: Renderer;
  platform: Platform;
  perf: PerfMonitor;
  /** Create a play controller for a chart (factory from src/game). */
  createPlay(opts: PlayOptions): PlayController;
  /** Screen-level state shared across screens (e.g. selected song). */
  session: {
    selectedSongId?: string;
    selectedDifficulty?: Difficulty;
    lastResult?: PlayResult;
    lastRecord?: { previous?: RecordEntry; current: RecordEntry; newBest: boolean };
  };
  /** Translate a key (pt-BR default). */
  t(key: string, vars?: Record<string, string | number>): string;
}

// ===========================================================================
// Performance monitor (implemented in src/app/perf.ts — Agent 4)
// ===========================================================================

export interface PerfSnapshot {
  fps: number; // rendered frames/s (1 s window)
  fpsLow1: number; // 1% low
  refreshRate: number; // display Hz
  targetFps: number; // what we aim for after mode/target/display caps
  frameMs: number; // average CPU time spent in our frame callback
  frameIntervalMs: number; // average interval between rendered frames
  droppedFrames: number; // since reset
  jsHeapMB?: number;
  renderScale: number; // current adaptive scale
  audioLatencyMs: number;
}

export interface PerfMonitor {
  snapshot(): PerfSnapshot;
  resetDrops(): void;
  /** True when the loop should render this rAF tick (frame pacing for fps caps). */
  shouldRender(nowPerfMs: number): boolean;
}

export type { Difficulty, LaneCount, PlayResult, SongMeta };

// ===========================================================================
// Transition layer (implemented in src/ui — Agent 3; driven by the router — Agent 4)
// ===========================================================================

export interface TransitionLayer {
  /** Cover the screen with the transition, run `swap` (screen exchange), then reveal. */
  run(kind: TransitionKind, swap: () => Promise<void>): Promise<void>;
}

// ===========================================================================
// Wave 3 — renderer: accent recolour + world-tour captions (src/render — Scenes agent)
// Declared as interface merges so earlier declarations stay untouched; optional
// so other Renderer implementations (app/fallback-renderer.ts) keep compiling.
// ===========================================================================

export interface SceneDef {
  /** Landscape scenes: pt-BR location caption, e.g. "Monte Fuji ao amanhecer — Japão". */
  caption?: string;
}

export interface Renderer {
  /**
   * UI accent colour (r, g, b in 0..1). Every scene receives it as `uAccent` and tints
   * its lights / glow / sky highlights toward it. Smooth transition (default 400 ms).
   */
  setAccent?(rgb: readonly [number, number, number], fadeMs?: number): void;
  /**
   * Caption of the landscape on screen: for "world-tour" the stop currently dominant
   * (changes mid-crossfade), for a landscape scene its own caption, otherwise null.
   * Cheap; poll it from `screen.update()` and animate when the string changes.
   */
  currentSceneCaption?(): string | null;
}
