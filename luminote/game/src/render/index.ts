/**
 * Luminote WebGL2 renderer (Agent 3).
 *
 * Passes per frame (≈ 5–6 draw calls):
 *  1. Background: procedural scene shader(s) into an offscreen target at
 *     renderScale × canvas resolution (two draws while crossfading).
 *  2. Composite: upscale + dim + vignette + big-note flash + dithering.
 *  3. Playfield panel: lanes, separators, press glow, hit line, receptors, cover.
 *  4. Notes: hold bodies + heads, one instanced draw (SDF shapes).
 *  5. Effects: particles, rings, lane columns, shockwaves, one instanced draw.
 *
 * Usage during play (see docs/NOTES.md): the play screen calls
 * `renderer.beginPlay(ctrl, opts)` once, then every frame inside `update()`:
 * `const f = ctrl.tick(); renderer.setPlayFrame(f);` — the app loop then calls
 * `renderer.frame(dt, uniforms)`. Judgement effects: `ctrl.onEvent(e => renderer.effect(e))`.
 * The renderer never calls `tick()`.
 *
 * `frame()` allocates nothing: typed arrays and closures are created up front.
 */
import type { GameEvent, NoteShape, NoteType, Note } from "../core/types";
import type {
  ParticleLevel,
  QualityLevel,
  LaneLayout,
  NoteRenderState,
  PlayController,
  PlayFrame,
  PlayVisualOptions,
  Renderer,
  SceneDef,
  SceneUniforms,
} from "../contracts";
import {
  FULLSCREEN_VS,
  GLSL_HEADER,
  createProgram,
  createTarget,
  deleteProgram,
  deleteTarget,
  parseColor,
  pollProgram,
  resizeTarget,
  type GlProgram,
  type ParallelExt,
  type RenderTarget,
} from "./gl";
import { QUALITY_INDEX, SCENE_DEFS, TOUR_IDS, WORLD_TOUR, hasScene, sceneCaption, sceneFragment, tourState, type TourState } from "./scenes";
import { FX_FS, FX_VS, NOTE_FS, NOTE_VS, PANEL_FS, PANEL_VS } from "./playfield-shaders";
import { EffectPool, FX, FX_STRIDE } from "./effects";

export { SCENE_DEFS } from "./scenes";

const COMPOSITE_FS = `${GLSL_HEADER}
in vec2 vUv;
out vec4 outColor;
uniform sampler2D uTex;
uniform float uDim;
uniform float uFlash;
uniform float uTime;
uniform float uVig;
float hash12(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
void main() {
  vec3 c = texture(uTex, vUv).rgb;
  vec2 v = vUv - 0.5;
  c *= 1.0 - uVig * dot(v, v) * 1.5;
  c *= 1.0 - uDim;
  c += vec3(1.0, 0.93, 0.86) * uFlash * 0.2;
  c += (hash12(gl_FragCoord.xy + fract(uTime * 3.17) * 97.0) - 0.5) / 255.0;
  outColor = vec4(c, 1.0);
}`;

const TYPE_INDEX: Record<NoteType, number> = { tap: 0, alt: 1, small: 2, big: 3, hold: 4 };
const SHAPE_INDEX: Record<NoteShape, number> = { circle: 0, square: 1, diamond: 2, hexagon: 3, bar: 4 };
const SIZE_MUL = [1.0, 1.0, 0.72, 1.22, 1.0];
const DPR_CAP: Record<QualityLevel, number> = { low: 1, medium: 1.5, high: 2, ultra: 8 };
const SPARK_CAP: Record<ParticleLevel, number> = { off: 0, low: 300, normal: 900, high: 2400 };
const PARTICLE_MUL: Record<ParticleLevel, number> = { off: 0, low: 0.55, normal: 1, high: 1.6 };
const HITLINE: Record<string, number> = { glow: 0, solid: 1, dashed: 2, minimal: 3 };
const NOTE_STRIDE = 12;
const DEFAULT_COLORS: Record<NoteType, string> = {
  tap: "#3CF2FF",
  alt: "#FF4FA3",
  small: "#EAF6FF",
  big: "#FFC46B",
  hold: "#3CF2FF",
};
const DEFAULT_SHAPES: Record<NoteType, NoteShape> = { tap: "circle", alt: "square", small: "circle", big: "circle", hold: "bar" };
/** Default scene accent: NoteX brand red-sakura #F0245A. */
const DEFAULT_ACCENT: readonly [number, number, number] = [0xf0 / 255, 0x24 / 255, 0x5a / 255];
/** Minimum interval between big-note screen flashes (≤ 3 per second). */
const FLASH_MIN_INTERVAL = 0.34;

interface SceneEntry {
  cur: GlProgram | null;
  next: GlProgram | null;
}

interface TimerExt {
  TIME_ELAPSED_EXT: number;
  GPU_DISJOINT_EXT: number;
}

/** Renderer with a couple of extras used by dev tools (covers, benchmarks). */
export interface LuminoteRenderer extends Renderer {
  /** Current playfield geometry in device pixels (debug / tooling). */
  readonly devicePixelRatioUsed: number;
  /** Seconds added to the wall clock for the world-tour schedule (random start; tooling sets 0). */
  tourOffset: number;
  setAccent(rgb: readonly [number, number, number], fadeMs?: number): void;
  currentSceneCaption(): string | null;
}

export function createRenderer(canvas: HTMLCanvasElement): LuminoteRenderer {
  return new WebGlRenderer(canvas);
}

function easeInOut(t: number): number {
  return t < 0.5 ? 2 * t * t : 1 - Math.pow(-2 * t + 2, 2) / 2;
}

class WebGlRenderer implements LuminoteRenderer {
  readonly canvas: HTMLCanvasElement;
  readonly scenes: readonly SceneDef[] = SCENE_DEFS;

  private gl: WebGL2RenderingContext | null = null;
  private lost = false;
  private par: ParallelExt | null = null;
  private timerExt: TimerExt | null = null;
  private query: WebGLQuery | null = null;
  private queryPending = false;
  private gpuMs: number | undefined = undefined;

  private composite: GlProgram | null = null;
  private panel: GlProgram | null = null;
  private noteProg: GlProgram | null = null;
  private fxProg: GlProgram | null = null;
  private sceneProgs = new Map<string, SceneEntry>();
  private bg: RenderTarget | null = null;
  private emptyVao: WebGLVertexArrayObject | null = null;
  private noteVao: WebGLVertexArrayObject | null = null;
  private noteBuf: WebGLBuffer | null = null;
  private fxVao: WebGLVertexArrayObject | null = null;
  private fxBuf: WebGLBuffer | null = null;

  // quality
  private quality: QualityLevel = "high";
  private qIndex = 2;
  private renderScale = 0.75;
  private particleLevel: ParticleLevel = "normal";
  private reduceEffects = false;
  private reduceFlashing = false;

  // size (device px)
  private W = 1;
  private H = 1;
  private dpr = 1;
  private cssH = 1;
  private sizeDirty = true;

  // scene state
  private time = 0;
  private sceneId = "aurora-peaks";
  private prevSceneId: string | null = null;
  private fade = 1;
  private fadeDur = 800;
  private dim = 0;
  private dimFrom = 0;
  private dimTo = 0;
  private dimT = 1;
  private dimDur = 0;
  private energy = 0;
  private parX = 0;
  private parY = 0;
  private framesDrawn = 0;
  // scene accent (uAccent): eased from → to
  private sAccent = new Float32Array(DEFAULT_ACCENT);
  private sAccentFrom = new Float32Array(DEFAULT_ACCENT);
  private sAccentTo = new Float32Array(DEFAULT_ACCENT);
  private sAccentT = 1;
  private sAccentDur = 400;
  // world-tour
  tourOffset = Math.floor(Math.random() * TOUR_IDS.length) * 26.5;
  private readonly tour: TourState = { a: 0, b: 0, mix: 0, camA: [1, 0, 0], camB: [1, 0, 0] };
  private tourPrimed = -1;

  // custom background image
  private customUrl: string | null = null;
  private customImg: HTMLImageElement | HTMLCanvasElement | null = null;
  private customTex: WebGLTexture | null = null;
  private customW = 1;
  private customH = 1;

  // play state
  private ctrl: PlayController | null = null;
  private opts: PlayVisualOptions | null = null;
  private pf: PlayFrame | null = null;
  private playing = false;
  private playAlpha = 0;
  private lanes: 4 | 6 = 4;
  private cx = 0;
  private halfW = 0;
  private hitY = 0;
  private topY = 0;
  private persp = 0.35;
  private laneW = 0;
  private noteR = 0;
  private noteScale = 1;
  private intensity = 1;
  private hitStyle = 0;
  private colors = new Float32Array(15);
  private shapeByType = new Float32Array(5);
  private down = new Float32Array(6);
  private holdingLanes = new Uint8Array(6);
  private holdAcc = new Float32Array(6);
  private holdColor = new Float32Array(3);
  private accent = new Float32Array(3);
  private accent2 = new Float32Array(3);
  private noteCap = 0;
  private noteData = new Float32Array(0);
  private nBodies = 0;
  private nHeads = 0;
  private vMs = 0;
  private appr = 1;
  private readonly layoutObj: LaneLayout = { lanes: 4, left: 0, width: 0, hitLineY: 0, height: 0 };

  // effects
  private fx = new EffectPool(SPARK_CAP.normal);
  private flashFx = 0;
  private lastFlash = -10;
  private kickY = 0;
  private kickV = 0;
  private breakFx = 0;
  private drawCalls = 0;

  private readonly visit: (note: Note, st: NoteRenderState) => void;

  constructor(canvas: HTMLCanvasElement) {
    this.canvas = canvas;
    this.visit = (note, st) => this.visitNote(note, st);
    canvas.addEventListener(
      "webglcontextlost",
      (e) => {
        e.preventDefault();
        this.lost = true;
      },
      false,
    );
    canvas.addEventListener(
      "webglcontextrestored",
      () => {
        this.initGl();
      },
      false,
    );
    if (typeof ResizeObserver !== "undefined") {
      new ResizeObserver(() => {
        this.sizeDirty = true;
      }).observe(canvas);
    }
    if (typeof window !== "undefined") window.addEventListener("resize", () => (this.sizeDirty = true));
    this.setColorsFrom(DEFAULT_COLORS, DEFAULT_SHAPES);
    this.initGl();
  }

  get devicePixelRatioUsed(): number {
    return this.dpr;
  }

  // ------------------------------------------------------------------ GL setup

  private initGl(): void {
    const gl = this.canvas.getContext("webgl2", {
      alpha: false,
      antialias: false,
      depth: false,
      stencil: false,
      premultipliedAlpha: true,
      preserveDrawingBuffer: false,
      powerPreference: "high-performance",
    });
    this.gl = gl;
    if (!gl) {
      console.error("[render] WebGL2 indisponível");
      return;
    }
    this.lost = false;
    this.par = gl.getExtension("KHR_parallel_shader_compile") as ParallelExt | null;
    this.timerExt = gl.getExtension("EXT_disjoint_timer_query_webgl2") as TimerExt | null;
    this.query = this.timerExt ? gl.createQuery() : null;
    this.queryPending = false;

    this.sceneProgs.clear();
    this.composite = createProgram(gl, "composite", FULLSCREEN_VS, COMPOSITE_FS);
    this.panel = createProgram(gl, "panel", PANEL_VS, PANEL_FS);
    this.noteProg = createProgram(gl, "notes", NOTE_VS, NOTE_FS);
    this.fxProg = createProgram(gl, "effects", FX_VS, FX_FS);
    this.sceneEntry(this.sceneId);

    this.bg = createTarget(gl);
    this.emptyVao = gl.createVertexArray();

    this.noteBuf = gl.createBuffer();
    this.noteVao = this.makeInstanceVao(gl, this.noteBuf, NOTE_STRIDE);
    this.fxBuf = gl.createBuffer();
    this.fxVao = this.makeInstanceVao(gl, this.fxBuf, FX_STRIDE);
    this.ensureNoteCapacity(512);

    this.customTex = null;
    if (this.customImg) this.uploadCustom();
    this.sizeDirty = true;
  }

  private makeInstanceVao(gl: WebGL2RenderingContext, buf: WebGLBuffer | null, stride: number): WebGLVertexArrayObject | null {
    const vao = gl.createVertexArray();
    gl.bindVertexArray(vao);
    gl.bindBuffer(gl.ARRAY_BUFFER, buf);
    gl.bufferData(gl.ARRAY_BUFFER, 16, gl.DYNAMIC_DRAW);
    for (let i = 0; i < 3; i++) {
      gl.enableVertexAttribArray(i);
      gl.vertexAttribPointer(i, 4, gl.FLOAT, false, stride * 4, i * 16);
      gl.vertexAttribDivisor(i, 1);
    }
    gl.bindVertexArray(null);
    return vao;
  }

  private ensureNoteCapacity(n: number): void {
    if (n <= this.noteCap) return;
    this.noteCap = Math.max(n, this.noteCap * 2);
    // second half is scratch space for heads (copied after the bodies)
    this.noteData = new Float32Array(this.noteCap * 2 * NOTE_STRIDE);
  }

  private sceneEntry(id: string): SceneEntry {
    let e = this.sceneProgs.get(id);
    if (!e) {
      e = { cur: null, next: null };
      this.sceneProgs.set(id, e);
      if (this.gl && id !== WORLD_TOUR) e.next = createProgram(this.gl, `scene:${id}`, FULLSCREEN_VS, sceneFragment(id, this.qIndex));
    }
    return e;
  }

  /** Ready program for a scene or null; swaps in recompiled variants when they finish. */
  private sceneProgram(id: string): GlProgram | null {
    const gl = this.gl;
    if (!gl) return null;
    const e = this.sceneEntry(id);
    if (e.next) {
      if (pollProgram(gl, e.next, this.par)) {
        deleteProgram(gl, e.cur);
        e.cur = e.next;
        e.next = null;
      } else if (e.next.failed) {
        deleteProgram(gl, e.next);
        e.next = null;
      }
    }
    return e.cur && e.cur.ready ? e.cur : null;
  }

  // ------------------------------------------------------------------ public API

  setScene(id: string, opts?: { fadeMs?: number; customImageUrl?: string }): void {
    if (!hasScene(id)) id = "aurora-peaks";
    if (id === "custom") this.loadCustom(opts?.customImageUrl);
    if (id === this.sceneId) return;
    const fadeMs = opts?.fadeMs ?? 800;
    this.sceneEntry(id);
    if (fadeMs <= 0 || this.framesDrawn === 0) {
      this.sceneId = id;
      this.prevSceneId = null;
      this.fade = 1;
      return;
    }
    if (!this.prevSceneId || this.fade >= 0.5) this.prevSceneId = this.sceneId;
    this.sceneId = id;
    this.fade = 0;
    this.fadeDur = fadeMs;
  }

  setAccent(rgb: readonly [number, number, number], fadeMs = 400): void {
    const to = this.sAccentTo;
    for (let i = 0; i < 3; i++) {
      const v = Number(rgb[i]);
      to[i] = Number.isFinite(v) ? Math.min(Math.max(v, 0), 1) : DEFAULT_ACCENT[i];
    }
    if (fadeMs <= 0 || this.framesDrawn === 0) {
      this.sAccent.set(to);
      this.sAccentT = 1;
      return;
    }
    this.sAccentFrom.set(this.sAccent);
    this.sAccentT = 0;
    this.sAccentDur = fadeMs;
  }

  currentSceneCaption(): string | null {
    if (this.sceneId === WORLD_TOUR) {
      const st = tourState(this.time + this.tourOffset, this.tour);
      return sceneCaption(TOUR_IDS[st.mix < 0.5 ? st.a : st.b]);
    }
    return sceneCaption(this.sceneId);
  }

  setDim(dim: number, fadeMs = 0): void {
    const d = Math.min(Math.max(dim, 0), 0.95);
    if (fadeMs <= 0) {
      this.dim = this.dimTo = this.dimFrom = d;
      this.dimT = 1;
      return;
    }
    this.dimFrom = this.dim;
    this.dimTo = d;
    this.dimT = 0;
    this.dimDur = fadeMs;
  }

  setQuality(q: { quality: QualityLevel; renderScale: number; particles: ParticleLevel; reduceEffects: boolean; reduceFlashing: boolean }): void {
    const rs = Math.min(Math.max(q.renderScale || 1, 0.35), 1);
    if (rs !== this.renderScale) {
      this.renderScale = rs;
      this.sizeDirty = true;
    }
    if (q.quality !== this.quality) {
      this.quality = q.quality;
      this.qIndex = QUALITY_INDEX[q.quality] ?? 2;
      this.sizeDirty = true;
      const gl = this.gl;
      if (gl) {
        // recompile only what is (or is about to be) on screen; other cached scenes are
        // dropped and compile lazily at the new quality when shown again
        const keep = new Set<string>([this.sceneId]);
        if (this.prevSceneId) keep.add(this.prevSceneId);
        if (keep.has(WORLD_TOUR)) {
          const st = tourState(this.time + this.tourOffset, this.tour);
          keep.add(TOUR_IDS[st.a]).add(TOUR_IDS[st.b]).add(TOUR_IDS[(st.a + 1) % TOUR_IDS.length]);
        }
        for (const [id, e] of this.sceneProgs) {
          if (id === WORLD_TOUR) continue;
          deleteProgram(gl, e.next);
          e.next = null;
          if (!keep.has(id)) {
            deleteProgram(gl, e.cur);
            this.sceneProgs.delete(id);
            continue;
          }
          e.next = createProgram(gl, `scene:${id}`, FULLSCREEN_VS, sceneFragment(id, this.qIndex));
        }
        this.tourPrimed = -1;
      }
    }
    this.particleLevel = q.particles;
    this.fx.alloc(SPARK_CAP[q.particles] ?? SPARK_CAP.normal);
    this.reduceEffects = q.reduceEffects;
    this.reduceFlashing = q.reduceFlashing;
  }

  resize(): void {
    this.sizeDirty = true;
    this.applySize();
  }

  stats(): { drawCalls: number; particles: number; gpuMs?: number } {
    return { drawCalls: this.drawCalls, particles: this.fx.count, gpuMs: this.gpuMs };
  }

  beginPlay(ctrl: PlayController, opts: PlayVisualOptions): void {
    this.ctrl = ctrl;
    this.opts = opts;
    this.pf = null;
    this.playing = true;
    this.lanes = ctrl.chart.lanes === 6 ? 6 : 4;
    this.noteScale = Math.min(Math.max(opts.noteScale || 1, 0.6), 1.5);
    this.intensity = Math.min(Math.max(opts.intensity ?? 1, 0), 1);
    this.hitStyle = HITLINE[opts.hitLine] ?? 0;
    this.setColorsFrom(opts.colors, opts.shapes);
    this.down.fill(0);
    this.holdingLanes.fill(0);
    this.holdAcc.fill(0);
    this.fx.clear();
    this.breakFx = 0;
    this.kickY = this.kickV = 0;
    this.applySize();
    this.computeGeom();
  }

  setPlayFrame(frame: PlayFrame): void {
    this.pf = frame;
  }

  endPlay(): void {
    this.ctrl = null;
    this.pf = null;
    this.playing = false;
  }

  laneLayout(): LaneLayout {
    if (this.sizeDirty) this.applySize();
    const L = this.layoutObj;
    L.lanes = this.lanes;
    L.left = (this.cx - this.halfW) / this.dpr;
    L.width = (2 * this.halfW) / this.dpr;
    L.hitLineY = this.hitY / this.dpr;
    L.height = this.cssH;
    return L;
  }

  effect(e: GameEvent): void {
    if (!this.opts || this.halfW <= 0) return;
    switch (e.kind) {
      case "judge":
        this.judgeFx(e.lane, e.noteType, e.judgement, e.tail);
        break;
      case "holdStart": {
        const x = this.laneX(e.lane);
        this.fx.spawn(FX.RING, x, this.hitY, 0, 0, this.noteR * 0.6, this.noteR * 1.6, 0.28, this.holdColor[0], this.holdColor[1], this.holdColor[2], 0.8);
        break;
      }
      case "comboBreak":
        this.breakFx = this.reduceFlashing ? 0.5 : 1;
        break;
      case "emptyTap": {
        const x = this.laneX(e.lane);
        this.fx.spawn(FX.RING, x, this.hitY, 0, 0, this.noteR * 0.4, this.noteR * 1.1, 0.2, 0.8, 0.85, 1.0, 0.28);
        break;
      }
      default:
        break;
    }
  }

  // ------------------------------------------------------------------ frame

  frame(dtMs: number, u: Partial<SceneUniforms>): void {
    const gl = this.gl;
    if (!gl || this.lost || gl.isContextLost()) return;
    const dt = Math.min(Math.max(dtMs || 0, 0), 100) / 1000;
    this.time = typeof u.timeSec === "number" ? u.timeSec : this.time + dt;
    if (this.sizeDirty) this.applySize();

    const timer = this.timerExt;
    if (timer && this.query) {
      if (this.queryPending) {
        const avail = gl.getQueryParameter(this.query, gl.QUERY_RESULT_AVAILABLE) as boolean;
        if (avail) {
          const disjoint = gl.getParameter(timer.GPU_DISJOINT_EXT) as boolean;
          if (!disjoint) this.gpuMs = (gl.getQueryParameter(this.query, gl.QUERY_RESULT) as number) / 1e6;
          this.queryPending = false;
        }
      }
      if (!this.queryPending) gl.beginQuery(timer.TIME_ELAPSED_EXT, this.query);
    }

    // smoothed inputs
    const sIntensity = u.intensity ?? 1;
    const eTarget = u.energy ?? 0;
    this.energy += (eTarget - this.energy) * (1 - Math.exp(-dt * 6));
    const px = u.parallax ? u.parallax[0] : 0;
    const py = u.parallax ? u.parallax[1] : 0;
    const kp = 1 - Math.exp(-dt * 4);
    this.parX += (px - this.parX) * kp;
    this.parY += (py - this.parY) * kp;
    let beat = u.beat ?? 0;
    let bpm = u.bpm ?? 0;
    const pf = this.pf;
    if (this.playing && pf) {
      beat = pf.beat;
      bpm = pf.bpm;
    }
    let flash = u.flash ?? 0;
    if (this.reduceFlashing) flash = Math.min(flash, 0.12);
    if (this.sAccentT < 1) {
      this.sAccentT = Math.min(1, this.sAccentT + (dt * 1000) / Math.max(this.sAccentDur, 1));
      const k = easeInOut(this.sAccentT);
      for (let i = 0; i < 3; i++) this.sAccent[i] = this.sAccentFrom[i] + (this.sAccentTo[i] - this.sAccentFrom[i]) * k;
    }
    if (this.dimT < 1) {
      this.dimT = Math.min(1, this.dimT + (dt * 1000) / Math.max(this.dimDur, 1));
      this.dim = this.dimFrom + (this.dimTo - this.dimFrom) * easeInOut(this.dimT);
    }
    this.flashFx *= Math.exp(-dt * 11);
    this.breakFx *= Math.exp(-dt * 6);
    // damped spring for the camera kick. Semi-implicit Euler in fixed 1/240 s
    // substeps (total capped at 0.1 s) so a long frame hitch cannot blow it up.
    for (let left = Math.min(dt, 0.1); left > 0; left -= 1 / 240) {
      const h = Math.min(left, 1 / 240);
      this.kickV += (-this.kickY * 900 - this.kickV * 38) * h;
      this.kickY += this.kickV * h;
    }
    const target = this.playing ? 1 : 0;
    this.playAlpha += (target - this.playAlpha) * (1 - Math.exp(-dt * (this.playing ? 7 : 10)));
    if (!this.playing && this.playAlpha < 0.002) this.playAlpha = 0;

    this.drawCalls = 0;
    this.drawBackground(gl, dt, beat, bpm, sIntensity, flash);
    this.drawComposite(gl);
    if (this.playAlpha > 0) this.drawPlayfield(gl, dt, beat, bpm);
    this.drawEffects(gl, dt);

    if (timer && this.query && !this.queryPending) {
      gl.endQuery(timer.TIME_ELAPSED_EXT);
      this.queryPending = true;
    }
    this.framesDrawn++;
  }

  // ------------------------------------------------------------------ passes

  private setSceneUniforms(
    gl: WebGL2RenderingContext,
    p: GlProgram,
    alpha: number,
    beat: number,
    bpm: number,
    intensity: number,
    flash: number,
    cam: readonly number[] | null = null,
  ): void {
    const U = p.u;
    const a = this.sAccent;
    if (U.uAccent) gl.uniform3f(U.uAccent, a[0], a[1], a[2]);
    // reduce-motion (intensity 0) freezes the tour camera at its neutral framing
    if (cam) gl.uniform3f(U.uCam, 1 + (cam[0] - 1) * intensity, cam[1] * intensity, cam[2] * intensity);
    else gl.uniform3f(U.uCam, 1, 0, 0);
    gl.uniform2f(U.uRes, this.bg ? this.bg.width : 1, this.bg ? this.bg.height : 1);
    gl.uniform1f(U.uTime, this.time % 3600);
    gl.uniform1f(U.uBeat, beat);
    gl.uniform1f(U.uBpm, bpm);
    gl.uniform1f(U.uEnergy, this.energy);
    gl.uniform1f(U.uIntensity, intensity);
    gl.uniform2f(U.uParallax, this.parX, this.parY);
    gl.uniform1f(U.uFlash, flash);
    gl.uniform1f(U.uAlpha, alpha);
    if (U.uTex) {
      gl.activeTexture(gl.TEXTURE0);
      gl.bindTexture(gl.TEXTURE_2D, this.customTex);
      gl.uniform1i(U.uTex, 0);
      gl.uniform2f(U.uTexSize, this.customW, this.customH);
      gl.uniform1f(U.uHasTex, this.customTex ? 1 : 0);
    }
  }

  /** True when the scene can be drawn now (for world-tour: the visible stop(s)). */
  private sceneReady(id: string): boolean {
    if (id !== WORLD_TOUR) return this.sceneProgram(id) !== null;
    const st = this.tour;
    const a = this.sceneProgram(TOUR_IDS[st.a]);
    return a !== null && (st.mix <= 0 || this.sceneProgram(TOUR_IDS[st.b]) !== null);
  }

  /**
   * Draws one scene layer composited with `alpha` over what is already in the target
   * (alpha 1 = opaque, no blending). World-tour expands to one or two landscape draws:
   * A with α·(1−m)/(1−α·m), then B with α·m, which composites exactly to
   * dst·(1−α) + α·(A·(1−m) + B·m).
   */
  private drawLayer(gl: WebGL2RenderingContext, id: string, alpha: number, beat: number, bpm: number, intensity: number, flash: number): void {
    if (id !== WORLD_TOUR) {
      const p = this.sceneProgram(id);
      if (p) this.drawScene(gl, p, alpha, beat, bpm, intensity, flash, null);
      return;
    }
    const st = this.tour;
    const pa = this.sceneProgram(TOUR_IDS[st.a]);
    const pb = st.mix > 0 ? this.sceneProgram(TOUR_IDS[st.b]) : null;
    if (!pb) {
      if (pa) this.drawScene(gl, pa, alpha, beat, bpm, intensity, flash, st.camA);
      return;
    }
    const m = st.mix;
    if (pa && m < 1) this.drawScene(gl, pa, alpha >= 1 ? 1 : (alpha * (1 - m)) / Math.max(1 - alpha * m, 1e-4), beat, bpm, intensity, flash, st.camA);
    this.drawScene(gl, pb, pa ? alpha * m : alpha, beat, bpm, intensity, flash, st.camB);
  }

  private drawScene(gl: WebGL2RenderingContext, p: GlProgram, alpha: number, beat: number, bpm: number, intensity: number, flash: number, cam: readonly number[] | null): void {
    if (alpha < 1) {
      gl.enable(gl.BLEND);
      gl.blendFuncSeparate(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA, gl.ONE, gl.ZERO);
    } else gl.disable(gl.BLEND);
    gl.useProgram(p.prog);
    this.setSceneUniforms(gl, p, alpha, beat, bpm, intensity, flash, cam);
    gl.drawArrays(gl.TRIANGLES, 0, 3);
    this.drawCalls++;
    gl.disable(gl.BLEND);
  }

  /** Keeps the world-tour schedule current and compiles the next stop ahead of time. */
  private updateTour(): void {
    if (this.sceneId !== WORLD_TOUR && this.prevSceneId !== WORLD_TOUR) return;
    const st = tourState(this.time + this.tourOffset, this.tour);
    this.sceneEntry(TOUR_IDS[st.a]);
    const next = (st.a + 1) % TOUR_IDS.length;
    if (this.tourPrimed !== st.a) {
      // compile the upcoming stop now (async with KHR_parallel_shader_compile): ≈20 s of slack
      this.tourPrimed = st.a;
      this.sceneEntry(TOUR_IDS[next]);
    }
    // if the next stop is still compiling when its fade is due, hold the current one
    if (st.mix > 0 && !this.sceneProgram(TOUR_IDS[st.b])) {
      st.b = st.a;
      st.mix = 0;
    }
  }

  private drawBackground(gl: WebGL2RenderingContext, dt: number, beat: number, bpm: number, intensity: number, flash: number): void {
    const bg = this.bg;
    if (!bg) return;
    gl.bindFramebuffer(gl.FRAMEBUFFER, bg.fbo);
    gl.viewport(0, 0, bg.width, bg.height);
    gl.disable(gl.BLEND);
    gl.bindVertexArray(this.emptyVao);
    this.updateTour();
    const curOk = this.sceneReady(this.sceneId);
    const prevOk = this.prevSceneId ? this.sceneReady(this.prevSceneId) : false;
    if (curOk && this.fade < 1) {
      this.fade = Math.min(1, this.fade + (dt * 1000) / Math.max(this.fadeDur, 1));
    }
    if (curOk && this.fade >= 1) this.prevSceneId = null;
    if (!curOk && !prevOk) {
      gl.clearColor(0.05, 0.035, 0.13, 1);
      gl.clear(gl.COLOR_BUFFER_BIT);
      return;
    }
    const showPrev = prevOk && this.prevSceneId !== null && (!curOk || this.fade < 1);
    if (showPrev) this.drawLayer(gl, this.prevSceneId as string, 1, beat, bpm, intensity, flash);
    if (curOk) this.drawLayer(gl, this.sceneId, showPrev ? easeInOut(this.fade) : 1, beat, bpm, intensity, flash);
  }

  private drawComposite(gl: WebGL2RenderingContext): void {
    gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    gl.viewport(0, 0, this.W, this.H);
    const p = this.composite;
    if (!p || !pollProgram(gl, p, this.par) || !this.bg) {
      gl.clearColor(0.05, 0.035, 0.13, 1);
      gl.clear(gl.COLOR_BUFFER_BIT);
      return;
    }
    gl.disable(gl.BLEND);
    gl.useProgram(p.prog);
    gl.activeTexture(gl.TEXTURE0);
    gl.bindTexture(gl.TEXTURE_2D, this.bg.tex);
    gl.uniform1i(p.u.uTex, 0);
    gl.uniform1f(p.u.uDim, this.dim);
    gl.uniform1f(p.u.uFlash, this.flashFx);
    gl.uniform1f(p.u.uTime, this.time % 1000);
    gl.uniform1f(p.u.uVig, 0.55);
    gl.bindVertexArray(this.emptyVao);
    gl.drawArrays(gl.TRIANGLES, 0, 3);
    this.drawCalls++;
  }

  private setPlayGeomUniforms(gl: WebGL2RenderingContext, p: GlProgram, offY: number): void {
    const U = p.u;
    gl.uniform2f(U.uRes, this.W, this.H);
    gl.uniform2f(U.uOffset, 0, offY);
    gl.uniform4f(U.uGeom, this.cx, this.halfW, this.hitY, this.topY);
    gl.uniform1f(U.uK, this.persp);
  }

  private drawPlayfield(gl: WebGL2RenderingContext, dt: number, beat: number, bpm: number): void {
    const panel = this.panel;
    const notes = this.noteProg;
    if (!panel || !notes || !pollProgram(gl, panel, this.par) || !pollProgram(gl, notes, this.par)) return;
    const pf = this.pf;
    const pa = this.playAlpha;
    const intro = 1 - pa;
    const offY = this.kickY + intro * intro * this.H * 0.04;
    const opts = this.opts;

    // lane press glow smoothing (instant attack, ~140 ms release)
    const lanesDown = pf ? pf.lanesDown : null;
    for (let i = 0; i < 6; i++) {
      const on = lanesDown && i < lanesDown.length && lanesDown[i] ? 1 : 0;
      if (on) this.down[i] = 1;
      else this.down[i] = Math.max(0, this.down[i] - dt / 0.14);
    }
    const pulse = bpm > 0 ? Math.exp(-(beat - Math.floor(beat)) * 6) * this.intensity : 0;
    const laneCover = opts ? Math.min(Math.max(opts.laneCover || 0, 0), 0.5) : 0;
    const coverY = laneCover > 0 ? this.topY + (this.hitY - this.topY) * laneCover : 0;

    gl.enable(gl.BLEND);
    gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
    gl.bindVertexArray(this.emptyVao);
    gl.useProgram(panel.prog);
    this.setPlayGeomUniforms(gl, panel, offY);
    const U = panel.u;
    const sBottom = 1 / (1 + this.persp * this.zAtY(this.H));
    const xr = this.halfW * sBottom + 40;
    gl.uniform4f(U.uRect, this.cx - xr, 0, this.cx + xr, this.H);
    gl.uniform1f(U.uLanes, this.lanes);
    gl.uniform1fv(U.uDown, this.down);
    gl.uniform1f(U.uPulse, pulse);
    gl.uniform1f(U.uStyle, this.hitStyle);
    gl.uniform1f(U.uCoverY, coverY);
    gl.uniform1f(U.uAlpha, pa);
    gl.uniform1f(U.uBreak, this.breakFx);
    gl.uniform1f(U.uFlash, this.flashFx);
    gl.uniform1f(U.uTime, this.time % 1000);
    gl.uniform3f(U.uAccent, this.accent[0], this.accent[1], this.accent[2]);
    gl.uniform3f(U.uAccent2, this.accent2[0], this.accent2[1], this.accent2[2]);
    gl.drawArrays(gl.TRIANGLES, 0, 6);
    this.drawCalls++;

    // notes
    this.holdingLanes.fill(0);
    this.nBodies = 0;
    this.nHeads = 0;
    if (this.ctrl && pf && pf.approachMs > 0) {
      this.vMs = pf.visualMs;
      this.appr = pf.approachMs;
      this.ctrl.forEachVisibleNote(this.visit);
    }
    const total = this.nBodies + this.nHeads;
    if (total > 0) {
      const d = this.noteData;
      if (this.nHeads > 0) d.copyWithin(this.nBodies * NOTE_STRIDE, this.noteCap * NOTE_STRIDE, (this.noteCap + this.nHeads) * NOTE_STRIDE);
      gl.useProgram(notes.prog);
      this.setPlayGeomUniforms(gl, notes, offY);
      gl.uniform1f(notes.u.uNoteR, this.noteR);
      gl.uniform1f(notes.u.uLaneW, this.laneW);
      gl.uniform1f(notes.u.uCoverY, coverY);
      gl.uniform1f(notes.u.uAlpha, pa);
      gl.uniform1f(notes.u.uTime, this.time % 1000);
      gl.bindBuffer(gl.ARRAY_BUFFER, this.noteBuf);
      gl.bufferData(gl.ARRAY_BUFFER, total * NOTE_STRIDE * 4, gl.STREAM_DRAW);
      gl.bufferSubData(gl.ARRAY_BUFFER, 0, d, 0, total * NOTE_STRIDE);
      gl.bindVertexArray(this.noteVao);
      gl.drawArraysInstanced(gl.TRIANGLES, 0, 6, total);
      this.drawCalls++;
    }

    // continuous sparks + glow on held lanes
    for (let l = 0; l < this.lanes; l++) {
      if (!this.holdingLanes[l]) {
        this.holdAcc[l] = 0;
        continue;
      }
      this.emitHold(l, dt);
    }
  }

  private drawEffects(gl: WebGL2RenderingContext, dt: number): void {
    const n = this.fx.update(dt);
    const p = this.fxProg;
    if (n === 0 || !p || !pollProgram(gl, p, this.par)) return;
    gl.enable(gl.BLEND);
    gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
    gl.useProgram(p.prog);
    gl.uniform2f(p.u.uRes, this.W, this.H);
    gl.uniform2f(p.u.uOffset, 0, this.kickY);
    gl.bindBuffer(gl.ARRAY_BUFFER, this.fxBuf);
    gl.bufferData(gl.ARRAY_BUFFER, n * FX_STRIDE * 4, gl.STREAM_DRAW);
    gl.bufferSubData(gl.ARRAY_BUFFER, 0, this.fx.data, 0, n * FX_STRIDE);
    gl.bindVertexArray(this.fxVao);
    gl.drawArraysInstanced(gl.TRIANGLES, 0, 6, n);
    this.drawCalls++;
    gl.disable(gl.BLEND);
  }

  // ------------------------------------------------------------------ notes

  private visitNote(note: Note, st: NoteRenderState): void {
    const missed = st.missed;
    if (st.status === "done" && !missed) return;
    const ti = TYPE_INDEX[note.type] ?? 0;
    const appr = this.appr;
    const vMs = this.vMs;
    const holding = st.status === "holding";
    let zHead = (note.timeMs - vMs) / appr;
    const isHold = ti === 4 && note.endTimeMs !== undefined && note.endTimeMs > note.timeMs;
    if (isHold) {
      const endMs = note.endTimeMs as number;
      let startMs = note.timeMs;
      if (holding) startMs = Math.max(note.timeMs, st.holdProgressMs, vMs);
      else if (missed && st.holdProgressMs > note.timeMs) startMs = st.holdProgressMs;
      let z0 = (startMs - vMs) / appr;
      if (holding) {
        z0 = Math.max(z0, 0);
        zHead = 0;
        this.holdingLanes[note.lane] = 1;
      } else if (missed) {
        zHead = z0;
      }
      const z1 = Math.min((endMs - vMs) / appr, 1.6);
      if (z1 > z0 && z1 > -0.3) this.writeNote(false, note, ti, z0, z1, holding, missed);
    }
    if (zHead < -0.35 || zHead > 1.3) return;
    if (isHold && missed && zHead < -0.2) return;
    this.writeNote(true, note, ti, zHead, zHead, holding, missed);
  }

  private writeNote(head: boolean, note: Note, ti: number, z0: number, z1: number, holding: boolean, missed: boolean): void {
    const idx = head ? this.nHeads : this.nBodies;
    if (idx >= this.noteCap) return; // capacity grows outside the hot path (see ensureNoteCapacity)
    const o = head ? (this.noteCap + this.nHeads++) * NOTE_STRIDE : this.nBodies++ * NOTE_STRIDE;
    const d = this.noteData;
    const lanes = this.lanes;
    d[o] = ((note.lane + 0.5) / lanes) * 2 - 1;
    d[o + 1] = z0;
    d[o + 2] = z1;
    d[o + 3] = head ? 0 : 1;
    let r = this.colors[ti * 3];
    let g = this.colors[ti * 3 + 1];
    let b = this.colors[ti * 3 + 2];
    let a = 1;
    if (missed) {
      const l = r * 0.3 + g * 0.59 + b * 0.11;
      r = (r + (l - r) * 0.65) * 0.8;
      g = (g + (l - g) * 0.65) * 0.8;
      b = (b + (l - b) * 0.65) * 0.8;
      a = 0.38;
    }
    d[o + 4] = r;
    d[o + 5] = g;
    d[o + 6] = b;
    d[o + 7] = a;
    d[o + 8] = note.shape !== undefined ? SHAPE_INDEX[note.shape] ?? this.shapeByType[ti] : this.shapeByType[ti];
    d[o + 9] = SIZE_MUL[ti];
    d[o + 10] = holding ? 1 : 0;
    d[o + 11] = ti;
  }

  // ------------------------------------------------------------------ effects

  private laneX(lane: number): number {
    return this.cx + (((lane + 0.5) / this.lanes) * 2 - 1) * this.halfW;
  }

  private sparkBurst(x: number, y: number, n: number, speedMin: number, speedMax: number, size: number, life: number, r: number, g: number, b: number, iridescent: boolean): void {
    const U = this.H / 1000;
    for (let i = 0; i < n; i++) {
      const ang = -Math.PI / 2 + (Math.random() - 0.5) * Math.PI * 1.25;
      const sp = (speedMin + Math.random() * (speedMax - speedMin)) * U;
      let cr = r;
      let cg = g;
      let cb = b;
      if (iridescent) {
        const t = Math.random();
        if (t > 0.62) {
          const h = Math.random() * 6.283;
          cr = 0.65 + 0.35 * Math.cos(h);
          cg = 0.65 + 0.35 * Math.cos(h - 2.09);
          cb = 0.65 + 0.35 * Math.cos(h + 2.09);
        } else if (t > 0.5) {
          cr = cg = cb = 1;
        }
      }
      const s = this.fx.spawn(FX.SPARK, x + (Math.random() - 0.5) * this.noteR * 0.6, y, Math.cos(ang) * sp, Math.sin(ang) * sp, size * U * (0.7 + Math.random() * 0.6), size * U * 0.6, life * (0.7 + Math.random() * 0.6), cr, cg, cb, 1);
      if (s < 0) return;
      this.fx.drag[s] = 3.2;
      this.fx.grav[s] = 1500 * U;
    }
  }

  private judgeFx(lane: number, type: NoteType, j: string, tail: boolean): void {
    const opts = this.opts;
    if (!opts) return;
    const fx = this.fx;
    const x = this.laneX(lane);
    const y = this.hitY;
    const R = this.noteR;
    const H = this.H;
    const U = H / 1000;
    const style = opts.hitEffect;
    const minimal = style === "minimal";
    const pm = PARTICLE_MUL[this.particleLevel] * (this.reduceEffects ? 0.5 : 1) * (minimal ? 0 : 1);
    const big = type === "big";
    const scale = big ? 1.35 : tail ? 0.8 : type === "small" ? 0.85 : 1;
    const sparkMul = style === "spark" ? 1.6 : style === "ring" ? 0.45 : 1;
    const colA = this.reduceFlashing ? 0.6 : 1;
    const colHalf = this.laneW * 0.5 * 0.96;
    switch (j) {
      case "perfect": {
        if (!minimal) fx.spawn(FX.COLUMN, x, y, colHalf, H * 0.55, 0, 0, 0.24, 1.0, 0.8, 0.4, 0.34 * colA);
        fx.spawnReserved(FX.IRIS, x, y, R * 0.7 * scale, R * 2.3 * scale, 0.4, 1.0, 0.84, 0.45, minimal ? 0.6 : 1);
        if (style === "ring" || style === "burst") fx.spawn(FX.RING, x, y, 0, 0, R * 0.5 * scale, R * 1.65 * scale, 0.3, 1, 1, 1, 0.7);
        this.sparkBurst(x, y, Math.round(14 * pm * scale * sparkMul), 500, 1350, 9, 0.45, 1.0, 0.82, 0.4, true);
        if (style === "burst") {
          const n = Math.round(4 * pm * scale);
          for (let i = 0; i < n; i++) {
            const s = fx.spawn(FX.STAR, x + (Math.random() - 0.5) * R * 2.2, y - Math.random() * R * 1.6, (Math.random() - 0.5) * 60 * U, (-60 - Math.random() * 120) * U, (16 + Math.random() * 12) * U, (10 + Math.random() * 8) * U, 0.5 + Math.random() * 0.3, 1, 0.92, 0.7, 1);
            if (s >= 0) this.fx.rot[s] = Math.random() * 0.8;
          }
        }
        if (pm > 0) fx.spawn(FX.DOT, x, y, 0, 0, R * 1.7 * scale, R * 2.1 * scale, 0.15, 1, 0.9, 0.7, 0.85);
        break;
      }
      case "great": {
        if (!minimal) fx.spawn(FX.COLUMN, x, y, colHalf, H * 0.45, 0, 0, 0.2, 0.3, 0.85, 1.0, 0.2 * colA);
        fx.spawnReserved(FX.RING, x, y, R * 0.65 * scale, R * 1.95 * scale, 0.34, 0.35, 0.92, 1.0, minimal ? 0.55 : 0.95);
        this.sparkBurst(x, y, Math.round(9 * pm * scale * sparkMul), 400, 1000, 8, 0.38, 0.4, 0.92, 1.0, false);
        if (pm > 0) fx.spawn(FX.DOT, x, y, 0, 0, R * 1.3 * scale, R * 1.6 * scale, 0.12, 0.5, 0.95, 1, 0.6);
        break;
      }
      case "good": {
        fx.spawnReserved(FX.RING, x, y, R * 0.6 * scale, R * 1.5 * scale, 0.28, 0.45, 1.0, 0.72, minimal ? 0.45 : 0.75);
        this.sparkBurst(x, y, Math.round(4 * pm * scale * sparkMul), 260, 600, 7, 0.32, 0.45, 1.0, 0.72, false);
        break;
      }
      case "bad": {
        if (pm > 0) {
          const n = Math.max(2, Math.round(6 * pm));
          for (let i = 0; i < n; i++) {
            const ang = Math.random() * 6.283;
            const sp = (60 + Math.random() * 110) * U;
            const s0 = (16 + Math.random() * 12) * U;
            const s = fx.spawn(FX.DOT, x + Math.cos(ang) * R * 0.3, y + Math.sin(ang) * R * 0.2, Math.cos(ang) * sp, Math.sin(ang) * sp - 40 * U, s0, s0 * 1.9, 0.38 + Math.random() * 0.15, 1.0, 0.5, 0.18, 0.42);
            if (s >= 0) fx.drag[s] = 2.5;
          }
        }
        fx.spawnReserved(FX.RING, x, y, R * 0.5, R * 1.2, 0.22, 1.0, 0.55, 0.2, 0.45);
        break;
      }
      default: {
        // miss: grey-red lane flash
        fx.spawn(FX.COLUMN, x, y, colHalf, H * 0.72, 0, 0, 0.34, 0.75, 0.28, 0.32, (minimal ? 0.18 : 0.32) * colA);
        break;
      }
    }
    if (big && (j === "perfect" || j === "great" || j === "good")) {
      fx.spawnReserved(FX.SHOCK, x, y, R * 0.8, this.halfW * 1.05, 0.5, j === "perfect" ? 1.0 : 0.5, j === "perfect" ? 0.86 : 0.9, j === "perfect" ? 0.5 : 1.0, this.reduceEffects ? 0.35 : 0.65);
      if (!this.reduceFlashing && !this.reduceEffects && this.time - this.lastFlash >= FLASH_MIN_INTERVAL) {
        this.flashFx = 0.6;
        this.lastFlash = this.time;
      }
      if (!this.reduceEffects && this.intensity > 0) this.kickV += 420 * U * this.intensity;
    }
  }

  private emitHold(lane: number, dt: number): void {
    const x = this.laneX(lane);
    const y = this.hitY;
    const U = this.H / 1000;
    const c = this.holdColor;
    this.fx.spawnReserved(FX.DOT, x, y, this.noteR * 1.25, this.noteR * 1.35, 0.07, c[0], c[1], c[2], 0.5);
    const pm = PARTICLE_MUL[this.particleLevel] * (this.reduceEffects ? 0.5 : 1);
    if (pm <= 0 || !this.opts || this.opts.hitEffect === "minimal") return;
    this.holdAcc[lane] += dt * 38 * pm;
    while (this.holdAcc[lane] >= 1) {
      this.holdAcc[lane] -= 1;
      const ang = -Math.PI / 2 + (Math.random() - 0.5) * 1.3;
      const sp = (380 + Math.random() * 520) * U;
      const s = this.fx.spawn(FX.SPARK, x + (Math.random() - 0.5) * this.laneW * 0.4, y, Math.cos(ang) * sp, Math.sin(ang) * sp, 7 * U, 4 * U, 0.3 + Math.random() * 0.2, Math.min(1, c[0] + 0.3), Math.min(1, c[1] + 0.3), Math.min(1, c[2] + 0.3), 0.9);
      if (s >= 0) {
        this.fx.drag[s] = 3;
        this.fx.grav[s] = 1200 * U;
      }
    }
  }

  // ------------------------------------------------------------------ geometry

  private setColorsFrom(colors: Record<NoteType, string>, shapes: Record<NoteType, NoteShape>): void {
    const types: NoteType[] = ["tap", "alt", "small", "big", "hold"];
    for (let i = 0; i < 5; i++) {
      const t = types[i];
      parseColor(colors?.[t] ?? DEFAULT_COLORS[t], this.colors, i * 3);
      this.shapeByType[i] = SHAPE_INDEX[shapes?.[t] ?? DEFAULT_SHAPES[t]] ?? 0;
    }
    this.holdColor[0] = this.colors[12];
    this.holdColor[1] = this.colors[13];
    this.holdColor[2] = this.colors[14];
    this.accent[0] = this.colors[0];
    this.accent[1] = this.colors[1];
    this.accent[2] = this.colors[2];
    this.accent2[0] = this.colors[3];
    this.accent2[1] = this.colors[4];
    this.accent2[2] = this.colors[5];
  }

  private zAtY(y: number): number {
    const f = (this.hitY - y) / (this.hitY - this.topY);
    return f / (1 + this.persp - f * this.persp);
  }

  private computeGeom(): void {
    const W = this.W;
    const H = this.H;
    const playW = this.lanes === 4 ? Math.min(W * 0.56, H * 1.15) : Math.min(W * 0.68, H * 1.55);
    this.halfW = playW / 2;
    this.cx = W / 2;
    this.hitY = H * 0.84;
    this.topY = -H * 0.01;
    this.laneW = playW / this.lanes;
    this.noteR = Math.min(this.laneW * 0.3, H * 0.062) * this.noteScale;
  }

  private applySize(): void {
    this.sizeDirty = false;
    const c = this.canvas;
    const cssW = c.clientWidth || (typeof window !== "undefined" ? window.innerWidth : 1) || 1;
    const cssH = c.clientHeight || (typeof window !== "undefined" ? window.innerHeight : 1) || 1;
    const dev = typeof window !== "undefined" ? window.devicePixelRatio || 1 : 1;
    this.dpr = Math.min(dev, DPR_CAP[this.quality] ?? 2);
    this.cssH = cssH;
    this.W = Math.max(1, Math.round(cssW * this.dpr));
    this.H = Math.max(1, Math.round(cssH * this.dpr));
    if (c.width !== this.W) c.width = this.W;
    if (c.height !== this.H) c.height = this.H;
    if (this.gl && this.bg) resizeTarget(this.gl, this.bg, Math.round(this.W * this.renderScale), Math.round(this.H * this.renderScale));
    this.computeGeom();
  }

  // ------------------------------------------------------------------ custom image

  private loadCustom(url?: string): void {
    if (!url || url === this.customUrl) return;
    this.customUrl = url;
    const img = new Image();
    img.crossOrigin = "anonymous";
    img.decoding = "async";
    img.onload = () => {
      if (this.customUrl !== url) return;
      const max = 2048;
      const w = img.naturalWidth;
      const h = img.naturalHeight;
      if (Math.max(w, h) > max) {
        const s = max / Math.max(w, h);
        const cv = document.createElement("canvas");
        cv.width = Math.round(w * s);
        cv.height = Math.round(h * s);
        cv.getContext("2d")?.drawImage(img, 0, 0, cv.width, cv.height);
        this.customImg = cv;
      } else {
        this.customImg = img;
      }
      this.uploadCustom();
    };
    img.onerror = () => console.warn("[render] imagem de fundo não carregou:", url);
    img.src = url;
  }

  private uploadCustom(): void {
    const gl = this.gl;
    const img = this.customImg;
    if (!gl || !img) return;
    if (this.customTex) gl.deleteTexture(this.customTex);
    const tex = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D, tex);
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, true);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, img);
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, false);
    gl.generateMipmap(gl.TEXTURE_2D);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.MIRRORED_REPEAT);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.MIRRORED_REPEAT);
    this.customTex = tex;
    this.customW = img.width;
    this.customH = img.height;
  }

  /** Releases GL resources (not part of the contract; useful for tests). */
  dispose(): void {
    const gl = this.gl;
    if (!gl) return;
    for (const e of this.sceneProgs.values()) {
      deleteProgram(gl, e.cur);
      deleteProgram(gl, e.next);
    }
    deleteProgram(gl, this.composite);
    deleteProgram(gl, this.panel);
    deleteProgram(gl, this.noteProg);
    deleteProgram(gl, this.fxProg);
    if (this.bg) deleteTarget(gl, this.bg);
  }
}
