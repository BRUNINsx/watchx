/**
 * PlayController — binds the audio clock, the GameSession and input together
 * (contracts.ts → PlayController).
 *
 * Time conventions (docs/CHART_FORMAT.md §3.1):
 *   now        = clock.nowMs()                      audio-based song time (heard)
 *   judge time = clock.perfToSongMs(e.timeStamp) − audioOffsetMs   (inputs)
 *              = now − audioOffsetMs                               (session.update)
 *   visualMs   = now + visualOffsetMs                              (drawing only)
 *
 * Input: Pointer Events on the play surface (multi-touch, pointerId → lane,
 * pointer capture so a hold stays with its finger even if it slides out of the
 * lane), keyboard D F J K (4 lanes) / S D F J K L (6 lanes). A lane is "down"
 * while any pointer/key holds it; the session sees press on every new
 * pointer/key and release only when the last one on that lane lifts.
 *
 * Hot paths (tick, input handlers, forEachVisibleNote) do not allocate.
 */

import type {
  AudioEngine,
  LaneLayout,
  NoteRenderState,
  PlayController,
  PlayFrame,
  PlayOptions,
  SfxName,
  SongClock,
} from "../contracts";
import { GameSession } from "../core/session";
import { buildResult } from "../core/scoring";
import { ScrollMap, approachMs, leadInBeforeAudio, MIN_LEAD_IN_MS } from "../core/speed";
import { TimingMap } from "../core/timing-map";
import type { GameEvent, Note, ParsedChart, PlayResult, ScoreState } from "../core/types";

/** Time after the last note before the result is delivered. */
export const OUTRO_MS = 1500;
/** Notes stay visible this long after passing the hit line (missed ones fade). */
export const VISIBLE_PAST_MS = 200;
/** Touches up to this many lane widths outside the outer lanes still count for them. */
export const EDGE_MARGIN_LANES = 1;
/** Lane glow duration for autoplay taps (ms). */
const AUTO_PRESS_MS = 90;
const MAX_POINTERS = 16;

const KEYS_4 = ["KeyD", "KeyF", "KeyJ", "KeyK"];
const KEYS_6 = ["KeyS", "KeyD", "KeyF", "KeyJ", "KeyK", "KeyL"];

const HITSOUND: Record<PlayOptions["hitsoundSet"], SfxName | null> = {
  soft: "hit-soft",
  clap: "hit-clap",
  crystal: "hit-crystal",
  off: null,
};

/** The audio song clock is shared by the engine: only the latest controller may stop it. */
let activeController: PlayControllerImpl | null = null;

export class PlayControllerImpl implements PlayController {
  readonly chart: ParsedChart;
  readonly clock: SongClock;
  readonly session: GameSession;
  readonly timing: TimingMap;
  readonly scroll: ScrollMap;
  readonly approachMs: number;
  /** Song time before audio starts (−lead-in). */
  readonly leadInMs: number;

  private readonly audio: AudioEngine;
  private readonly opts: PlayOptions;
  private audioClock: SongClock | null = null;
  private buffer: AudioBuffer | null = null;
  private durationMs = 0;
  private started = false;
  private finished = false;
  private disposed = false;
  private isPaused = false;
  private startPromise: Promise<void> | null = null;
  private lastResult: PlayResult | null = null;

  private readonly frame: PlayFrame;
  private readonly lanesDown: boolean[];
  private readonly laneCount: Int16Array;
  private readonly keyDown: Uint8Array;
  private readonly autoUntil: Float64Array;
  private readonly autoHold: Uint8Array;
  private readonly pointerIds = new Int32Array(MAX_POINTERS).fill(-1);
  private readonly pointerLanes = new Int8Array(MAX_POINTERS);
  private readonly keyMap: readonly string[];
  private readonly hitSfx: SfxName | null;

  private eventListeners: ((e: GameEvent) => void)[] = [];
  private finishListeners: ((r: PlayResult) => void)[] = [];
  private inputEl: HTMLElement | null = null;
  private layoutFn: (() => LaneLayout) | null = null;

  constructor(audio: AudioEngine, opts: PlayOptions) {
    this.audio = audio;
    this.opts = opts;
    this.chart = opts.chart;
    this.timing = new TimingMap(opts.chart.def.timing);
    this.scroll = new ScrollMap(this.timing, opts.chart.def.speedChanges);
    this.session = new GameSession(opts.chart, { autoplay: opts.autoplay });
    this.approachMs = approachMs(opts.speed);
    this.leadInMs = leadInBeforeAudio(opts.chart.firstNoteMs, this.approachMs, opts.leadInMs ?? MIN_LEAD_IN_MS);
    const lanes = opts.chart.lanes;
    this.lanesDown = new Array<boolean>(lanes).fill(false);
    this.laneCount = new Int16Array(lanes);
    this.keyDown = new Uint8Array(lanes);
    this.autoUntil = new Float64Array(lanes).fill(-Infinity);
    this.autoHold = new Uint8Array(lanes);
    this.keyMap = lanes === 6 ? KEYS_6 : KEYS_4;
    this.hitSfx = opts.hitsounds ? HITSOUND[opts.hitsoundSet] : null;
    this.frame = {
      visualMs: -this.leadInMs + opts.visualOffsetMs,
      approachMs: this.approachMs,
      beat: 0,
      bpm: this.timing.bpmAt(0),
      lanesDown: this.lanesDown,
      score: this.session.score as Readonly<ScoreState>,
      progress: 0,
    };
    const self = this;
    this.clock = {
      nowMs: () => (self.audioClock ? self.audioClock.nowMs() : -self.leadInMs),
      perfToSongMs: (p: number) => (self.audioClock ? self.audioClock.perfToSongMs(p) : -self.leadInMs),
      get playing() {
        return self.audioClock ? self.audioClock.playing : false;
      },
      get rate() {
        return 1;
      },
    };
  }

  get paused(): boolean {
    return this.isPaused;
  }

  /** Final result once finished (null before). */
  get result(): PlayResult | null {
    return this.lastResult;
  }

  // -------------------------------------------------------------------------
  // Lifecycle
  // -------------------------------------------------------------------------

  start(): Promise<void> {
    if (this.disposed) return Promise.resolve();
    if (this.started) return Promise.resolve();
    if (!this.startPromise) {
      this.startPromise = this.audio
        .load(this.opts.song.audioUrl)
        .then((buf) => {
          this.buffer = buf;
          this.durationMs = buf.duration * 1000;
          if (!this.disposed) this.beginPlayback();
        })
        .finally(() => {
          this.startPromise = null;
        });
    }
    return this.startPromise;
  }

  private beginPlayback(): void {
    this.session.reset();
    this.resetInput();
    this.autoUntil.fill(-Infinity);
    this.autoHold.fill(0);
    this.finished = false;
    this.isPaused = false;
    this.lastResult = null;
    activeController = this;
    this.audioClock = this.audio.playSong(this.buffer!, { leadInMs: this.leadInMs });
    this.started = true;
  }

  pause(): void {
    if (!this.started || this.isPaused || this.finished || this.disposed) return;
    this.isPaused = true;
    this.audio.pauseSong();
    // Input keeps being tracked (never judged) while paused: lifts are counted,
    // and touches during the resume countdown can grab a hold in progress again.
  }

  resume(): void {
    if (!this.isPaused || this.disposed) return;
    this.isPaused = false;
    this.audio.resumeSong(0);
    // A hold whose lane nobody is touching at resume is released now (otherwise
    // it would auto-complete as Perfect without being held).
    const t = this.clock.nowMs() - this.opts.audioOffsetMs;
    for (let l = 0; l < this.laneCount.length; l++) {
      if (this.laneCount[l] === 0 && this.session.heldNote(l) >= 0) this.session.release(l, t);
    }
  }

  async restart(): Promise<void> {
    if (this.disposed) return;
    if (this.buffer) {
      this.started = false;
      this.beginPlayback();
      return;
    }
    await this.start();
  }

  dispose(): void {
    if (this.disposed) return;
    this.disposed = true;
    this.detachInput();
    if (activeController === this) {
      activeController = null;
      if (this.started) this.audio.stopSong();
    }
    this.eventListeners = [];
    this.finishListeners = [];
  }

  // -------------------------------------------------------------------------
  // Frame
  // -------------------------------------------------------------------------

  tick(): PlayFrame {
    const f = this.frame;
    const now = this.clock.nowMs();
    const judgeNow = now - this.opts.audioOffsetMs;
    if (this.started && !this.isPaused && !this.finished && !this.disposed) this.session.update(judgeNow);
    if (this.session.pendingEvents) this.session.drainEvents(this.dispatch);

    const visualMs = now + this.opts.visualOffsetMs;
    f.visualMs = visualMs;
    f.beat = this.timing.msToBeat(visualMs);
    f.bpm = this.timing.bpmAt(visualMs);
    for (let l = 0; l < this.lanesDown.length; l++) {
      this.lanesDown[l] = this.laneCount[l]! > 0 || this.autoHold[l] === 1 || this.autoUntil[l]! > judgeNow;
    }
    const endRef = this.durationMs > 0 ? Math.min(this.durationMs, this.chart.lastNoteMs + OUTRO_MS) : this.chart.lastNoteMs + OUTRO_MS;
    const p = endRef > 0 ? now / endRef : 0;
    f.progress = p < 0 ? 0 : p > 1 ? 1 : p;

    if (this.started && !this.finished && !this.isPaused && !this.disposed && this.session.isComplete()) {
      const audioEnded = this.durationMs > 0 && now >= this.durationMs;
      if (now > this.chart.lastNoteMs + OUTRO_MS || audioEnded) this.finish();
    }
    return f;
  }

  private finish(): void {
    this.finished = true;
    const r = buildResult({
      songId: this.opts.song.meta.id,
      difficulty: this.chart.def.difficulty,
      lanes: this.chart.lanes,
      state: this.session.score,
      hitErrors: this.session.hitErrors,
      autoplay: this.opts.autoplay,
      speed: this.opts.speed,
    });
    this.lastResult = r;
    const ls = this.finishListeners;
    for (let i = 0; i < ls.length; i++) {
      try {
        ls[i]!(r);
      } catch (err) {
        console.error("[luminote] onFinish listener", err);
      }
    }
  }

  private readonly dispatch = (e: GameEvent): void => {
    if (this.opts.autoplay) {
      if (e.kind === "judge" && !e.tail) {
        this.autoUntil[e.lane] = e.songTimeMs + AUTO_PRESS_MS;
        if (this.hitSfx && e.judgement !== "miss") this.audio.playSfx(e.noteType === "big" ? "hit-big" : this.hitSfx);
      } else if (e.kind === "holdStart") this.autoHold[e.lane] = 1;
      else if (e.kind === "holdEnd") this.autoHold[e.lane] = 0;
    }
    // Clean hold release: tiny kalimba flick.
    if (this.hitSfx && e.kind === "judge" && e.tail && (e.judgement === "perfect" || e.judgement === "great")) {
      this.audio.playSfx("hit-release");
    }
    const ls = this.eventListeners;
    for (let i = 0; i < ls.length; i++) {
      try {
        ls[i]!(e);
      } catch (err) {
        console.error("[luminote] onEvent listener", err);
      }
    }
  };

  forEachVisibleNote(fn: (note: Note, state: NoteRenderState) => void): void {
    const v = this.frame.visualMs;
    const s = this.scroll;
    if (s.identity) {
      this.session.forEachVisible(v - VISIBLE_PAST_MS, v + this.approachMs, fn);
    } else {
      const pos = s.position(v);
      this.session.forEachVisible(s.msAt(pos - VISIBLE_PAST_MS), s.msAt(pos + this.approachMs), fn);
    }
  }

  onEvent(fn: (e: GameEvent) => void): () => void {
    this.eventListeners = [...this.eventListeners, fn];
    return () => {
      this.eventListeners = this.eventListeners.filter((f) => f !== fn);
    };
  }

  onFinish(fn: (r: PlayResult) => void): () => void {
    this.finishListeners = [...this.finishListeners, fn];
    return () => {
      this.finishListeners = this.finishListeners.filter((f) => f !== fn);
    };
  }

  // -------------------------------------------------------------------------
  // Input
  // -------------------------------------------------------------------------

  attachInput(el: HTMLElement, layout: () => LaneLayout): void {
    this.detachInput();
    if (this.disposed) return;
    this.inputEl = el;
    this.layoutFn = layout;
    el.addEventListener("pointerdown", this.onPointerDown, { passive: false });
    el.addEventListener("pointerup", this.onPointerUp);
    el.addEventListener("pointercancel", this.onPointerUp);
    el.addEventListener("lostpointercapture", this.onPointerUp);
    window.addEventListener("keydown", this.onKeyDown);
    window.addEventListener("keyup", this.onKeyUp);
    window.addEventListener("blur", this.onBlur);
  }

  private detachInput(): void {
    const el = this.inputEl;
    if (el) {
      el.removeEventListener("pointerdown", this.onPointerDown);
      el.removeEventListener("pointerup", this.onPointerUp);
      el.removeEventListener("pointercancel", this.onPointerUp);
      el.removeEventListener("lostpointercapture", this.onPointerUp);
    }
    if (typeof window !== "undefined") {
      window.removeEventListener("keydown", this.onKeyDown);
      window.removeEventListener("keyup", this.onKeyUp);
      window.removeEventListener("blur", this.onBlur);
    }
    this.inputEl = null;
    this.layoutFn = null;
    this.resetInput();
  }

  private accepting(): boolean {
    return this.started && !this.isPaused && !this.finished && !this.disposed;
  }

  /** Paused mid-song: input is tracked (lane up/down) but not judged. */
  private trackingPaused(): boolean {
    return this.started && this.isPaused && !this.finished && !this.disposed;
  }

  /** x (CSS px, clientX) → lane, or -1 outside the playfield (+ edge margin). */
  laneAt(x: number): number {
    const lay = this.layoutFn ? this.layoutFn() : null;
    const lanes = this.chart.lanes;
    if (!lay || !(lay.width > 0)) return -1;
    const rel = ((x - lay.left) / lay.width) * lanes;
    if (rel < 0) return rel >= -EDGE_MARGIN_LANES ? 0 : -1;
    if (rel >= lanes) return rel < lanes + EDGE_MARGIN_LANES ? lanes - 1 : -1;
    return rel | 0;
  }

  private readonly onPointerDown = (e: PointerEvent): void => {
    if (!this.accepting() && !this.trackingPaused()) return;
    if (e.pointerType === "mouse" && e.button !== 0) return;
    const lane = this.laneAt(e.clientX);
    if (lane < 0) return;
    let slot = -1;
    for (let i = 0; i < MAX_POINTERS; i++) {
      if (this.pointerIds[i] === e.pointerId) return; // duplicate down
      if (slot < 0 && this.pointerIds[i] === -1) slot = i;
    }
    if (slot < 0) return;
    e.preventDefault();
    try {
      this.inputEl?.setPointerCapture(e.pointerId);
    } catch {
      /* pointer already gone */
    }
    this.pointerIds[slot] = e.pointerId;
    this.pointerLanes[slot] = lane;
    this.laneDown(lane, e.timeStamp);
  };

  private readonly onPointerUp = (e: PointerEvent): void => {
    for (let i = 0; i < MAX_POINTERS; i++) {
      if (this.pointerIds[i] !== e.pointerId) continue;
      this.pointerIds[i] = -1;
      this.laneUp(this.pointerLanes[i]!, e.timeStamp);
      return;
    }
  };

  private keyLane(code: string): number {
    const m = this.keyMap;
    for (let i = 0; i < m.length; i++) if (m[i] === code) return i;
    return -1;
  }

  private readonly onKeyDown = (e: KeyboardEvent): void => {
    if (e.repeat || e.ctrlKey || e.metaKey || e.altKey) return;
    const lane = this.keyLane(e.code);
    if (lane < 0 || this.keyDown[lane] || (!this.accepting() && !this.trackingPaused())) return;
    e.preventDefault();
    this.keyDown[lane] = 1;
    this.laneDown(lane, e.timeStamp);
  };

  private readonly onKeyUp = (e: KeyboardEvent): void => {
    const lane = this.keyLane(e.code);
    if (lane < 0 || !this.keyDown[lane]) return;
    this.keyDown[lane] = 0;
    this.laneUp(lane, e.timeStamp);
  };

  private readonly onBlur = (): void => {
    if (!this.accepting()) {
      this.resetInput();
      return;
    }
    const t = this.clock.nowMs() - this.opts.audioOffsetMs;
    for (let l = 0; l < this.laneCount.length; l++) if (this.laneCount[l]! > 0) this.session.release(l, t);
    this.resetInput();
  };

  private resetInput(): void {
    this.pointerIds.fill(-1);
    this.laneCount.fill(0);
    this.keyDown.fill(0);
    for (let l = 0; l < this.lanesDown.length; l++) this.lanesDown[l] = false;
  }

  /** Lane pressed at event time `perfMs` (also usable by tests / alternative input). */
  laneDown(lane: number, perfMs: number): void {
    this.laneCount[lane]!++;
    if (!this.accepting()) return;
    const t = this.clock.perfToSongMs(perfMs) - this.opts.audioOffsetMs;
    const idx = this.session.press(lane, t);
    if (this.hitSfx && !this.opts.autoplay) {
      this.audio.playSfx(idx >= 0 && this.chart.notes[idx]!.type === "big" ? "hit-big" : this.hitSfx);
    }
  }

  /** Lane released at event time `perfMs`; judged when the last finger/key on it lifts. */
  laneUp(lane: number, perfMs: number): void {
    if (this.laneCount[lane]! > 0) this.laneCount[lane]!--;
    if (this.laneCount[lane] !== 0 || !this.accepting()) return;
    this.session.release(lane, this.clock.perfToSongMs(perfMs) - this.opts.audioOffsetMs);
  }
}
