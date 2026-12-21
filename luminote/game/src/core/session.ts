/**
 * GameSession — the platform-agnostic gameplay state machine.
 *
 * Time: every method takes song time in ms on the *judgement* timeline
 * (the controller passes clock time − audioOffsetMs).
 *
 * Rules (docs/ARCHITECTURE.md §3):
 *  - A press judges, among the lane's pending notes inside the Bad window
 *    (|Δ| ≤ 150 ms), the one with the smallest |Δ| (ties → the older one).
 *    This avoids "note lock" in fast streams/jacks. Older pending notes of that
 *    lane that are already past the Good window (Δ > 108 ms) at that press
 *    become Miss. Presses with no candidate (e.g. > 150 ms early) are ignored:
 *    they emit `emptyTap`, consume nothing and do not break combo.
 *  - Notes nobody pressed become Miss once now − time > 150 ms (+ a small
 *    input grace in update(), because input events can arrive after the frame
 *    that would have missed them; press() always uses its exact timestamp).
 *  - Holds: head judged on press. Tail judged on release with the 1.5× tail
 *    windows (63/125/162/225) around endTimeMs; release at/after the end =
 *    Perfect; held to the end = auto Perfect at endTimeMs; released > 225 ms
 *    early = Miss. A missed head also misses the tail. 2 judgement objects.
 *  - Bad/Miss break the combo. Big notes weigh 2 in the score.
 *
 * Hot paths (press/release/update/forEachVisible) do not allocate: note state
 * lives in typed arrays and pre-built objects, events come from pools.
 * Events are only valid during drainEvents(); copy them to keep them.
 */

import { HitErrorStats, ScoreKeeper } from "./scoring";
import { TAIL_WINDOW_SCALE, judgeOffset, judgeTailRelease, normalizeWindows, scaleWindows } from "./timing";
import type { GameEvent, HitWindows, Judgement, Note, NoteType, ParsedChart } from "./types";
import type { NoteRenderState } from "../contracts";

export interface SessionOptions {
  windows?: Partial<HitWindows>;
  /** Tail (release) windows. Default: windows × 1.5 (63/125/162/225). */
  tailWindows?: Partial<HitWindows>;
  autoplay?: boolean;
  /** Extra delay before update() declares an unpressed note missed (default 50 ms). */
  missGraceMs?: number;
}

type JudgeEvent = Extract<GameEvent, { kind: "judge" }>;
type HoldStartEvent = Extract<GameEvent, { kind: "holdStart" }>;
type HoldEndEvent = Extract<GameEvent, { kind: "holdEnd" }>;
type ComboBreakEvent = Extract<GameEvent, { kind: "comboBreak" }>;
type EmptyTapEvent = Extract<GameEvent, { kind: "emptyTap" }>;

/** Pooled event queue: objects are reused after each drain. */
class EventQueue {
  readonly list: GameEvent[] = [];
  length = 0;
  private judge: JudgeEvent[] = [];
  private nJudge = 0;
  private hs: HoldStartEvent[] = [];
  private nHs = 0;
  private he: HoldEndEvent[] = [];
  private nHe = 0;
  private cb: ComboBreakEvent[] = [];
  private nCb = 0;
  private et: EmptyTapEvent[] = [];
  private nEt = 0;

  constructor() {
    for (let i = 0; i < 64; i++) {
      this.judge.push(EventQueue.newJudge());
      this.list.push(this.judge[i]!);
    }
    this.list.length = 0;
  }
  private static newJudge(): JudgeEvent {
    return { kind: "judge", noteId: 0, lane: 0, noteType: "tap", judgement: "perfect", deltaMs: 0, tail: false, combo: 0, songTimeMs: 0 };
  }
  private push(e: GameEvent): void {
    if (this.length < this.list.length) this.list[this.length] = e;
    else this.list.push(e);
    this.length++;
  }
  pushJudge(noteId: number, lane: number, noteType: NoteType, j: Judgement, deltaMs: number, tail: boolean, combo: number, t: number): void {
    let e = this.judge[this.nJudge];
    if (!e) this.judge.push((e = EventQueue.newJudge()));
    this.nJudge++;
    e.noteId = noteId;
    e.lane = lane;
    e.noteType = noteType;
    e.judgement = j;
    e.deltaMs = deltaMs;
    e.tail = tail;
    e.combo = combo;
    e.songTimeMs = t;
    this.push(e);
  }
  pushHoldStart(noteId: number, lane: number, t: number): void {
    let e = this.hs[this.nHs];
    if (!e) this.hs.push((e = { kind: "holdStart", noteId: 0, lane: 0, songTimeMs: 0 }));
    this.nHs++;
    e.noteId = noteId;
    e.lane = lane;
    e.songTimeMs = t;
    this.push(e);
  }
  pushHoldEnd(noteId: number, lane: number, t: number, completed: boolean): void {
    let e = this.he[this.nHe];
    if (!e) this.he.push((e = { kind: "holdEnd", noteId: 0, lane: 0, songTimeMs: 0, completed: false }));
    this.nHe++;
    e.noteId = noteId;
    e.lane = lane;
    e.songTimeMs = t;
    e.completed = completed;
    this.push(e);
  }
  pushComboBreak(previousCombo: number, t: number): void {
    let e = this.cb[this.nCb];
    if (!e) this.cb.push((e = { kind: "comboBreak", previousCombo: 0, songTimeMs: 0 }));
    this.nCb++;
    e.previousCombo = previousCombo;
    e.songTimeMs = t;
    this.push(e);
  }
  pushEmptyTap(lane: number, t: number): void {
    let e = this.et[this.nEt];
    if (!e) this.et.push((e = { kind: "emptyTap", lane: 0, songTimeMs: 0 }));
    this.nEt++;
    e.lane = lane;
    e.songTimeMs = t;
    this.push(e);
  }
  drain(fn: (e: GameEvent) => void): void {
    // Events pushed by a listener during the drain are delivered in the same drain.
    for (let i = 0; i < this.length; i++) fn(this.list[i]!);
    this.clear();
  }
  clear(): void {
    this.length = 0;
    this.nJudge = this.nHs = this.nHe = this.nCb = this.nEt = 0;
  }
}

export class GameSession {
  readonly chart: ParsedChart;
  readonly notes: readonly Note[];
  readonly lanes: number;
  readonly windows: Readonly<HitWindows>;
  readonly tailWindows: Readonly<HitWindows>;
  readonly autoplay: boolean;
  readonly missGraceMs: number;
  readonly scoreKeeper: ScoreKeeper;
  readonly hitErrors: HitErrorStats;
  /** Per-note render state, index = Note.id. Reused objects. */
  readonly states: NoteRenderState[];

  private readonly n: number;
  private readonly laneNotes: Int32Array[];
  private readonly laneCursor: Int32Array;
  private readonly laneHold: Int32Array;
  private readonly headDone: Uint8Array;
  private readonly prefixMaxEnd: Float64Array;
  private readonly events = new EventQueue();

  constructor(chart: ParsedChart, opts: SessionOptions = {}) {
    this.chart = chart;
    this.notes = chart.notes;
    this.n = chart.notes.length;
    this.lanes = chart.lanes;
    this.windows = normalizeWindows(opts.windows);
    const tail = scaleWindows(this.windows, TAIL_WINDOW_SCALE);
    this.tailWindows = opts.tailWindows ? normalizeWindows({ ...tail, ...opts.tailWindows }) : tail;
    this.autoplay = !!opts.autoplay;
    this.missGraceMs = opts.missGraceMs ?? 50;

    let totalWeight = 0;
    const perLane: number[][] = [];
    for (let l = 0; l < this.lanes; l++) perLane.push([]);
    this.states = new Array(this.n);
    this.prefixMaxEnd = new Float64Array(this.n);
    let maxEnd = -Infinity;
    for (let i = 0; i < this.n; i++) {
      const note = this.notes[i]!;
      if (note.lane < 0 || note.lane >= this.lanes) throw new Error(`nota ${i}: faixa ${note.lane} fora de 0..${this.lanes - 1}`);
      perLane[note.lane]!.push(i);
      totalWeight += note.type === "hold" ? 2 : note.type === "big" ? 2 : 1;
      this.states[i] = { status: "pending", holdProgressMs: note.timeMs, missed: false };
      const end = note.endTimeMs ?? note.timeMs;
      if (end > maxEnd) maxEnd = end;
      this.prefixMaxEnd[i] = maxEnd;
    }
    this.laneNotes = perLane.map((a) => Int32Array.from(a));
    this.laneCursor = new Int32Array(this.lanes);
    this.laneHold = new Int32Array(this.lanes).fill(-1);
    this.headDone = new Uint8Array(this.n);
    this.scoreKeeper = new ScoreKeeper(chart.judgementCount, totalWeight);
    this.hitErrors = new HitErrorStats(this.windows.perfect);
  }

  get score() {
    return this.scoreKeeper.state;
  }

  /** Restore the initial state (restart) without reallocating. */
  reset(): void {
    for (let i = 0; i < this.n; i++) {
      const s = this.states[i]!;
      s.status = "pending";
      s.missed = false;
      s.holdProgressMs = this.notes[i]!.timeMs;
    }
    this.headDone.fill(0);
    this.laneCursor.fill(0);
    this.laneHold.fill(-1);
    this.scoreKeeper.reset();
    this.hitErrors.reset();
    this.events.clear();
  }

  /** All judgement objects processed. */
  isComplete(): boolean {
    return this.scoreKeeper.state.judged >= this.scoreKeeper.state.total;
  }

  /** Note id of the hold currently held on `lane`, or -1. */
  heldNote(lane: number): number {
    return this.laneHold[lane] ?? -1;
  }

  /** Number of events waiting to be drained. */
  get pendingEvents(): number {
    return this.events.length;
  }

  /** Deliver queued events (pooled objects: copy them to keep them) and clear the queue. */
  drainEvents(fn: (e: GameEvent) => void): void {
    this.events.drain(fn);
  }

  // -------------------------------------------------------------------------
  // Input
  // -------------------------------------------------------------------------

  /**
   * Finger/key down on `lane` at song time `t`. Returns the judged note id,
   * or -1 when nothing was judged (empty tap / ignored / autoplay).
   */
  press(lane: number, t: number): number {
    if (this.autoplay || lane < 0 || lane >= this.lanes) return -1;
    const w = this.windows;
    const list = this.laneNotes[lane]!;
    const notes = this.notes;
    // Pass 1: best candidate = smallest |Δ| within ±bad among pending notes.
    let best = -1;
    let bestAbs = Infinity;
    for (let k = this.laneCursor[lane]!; k < list.length; k++) {
      const idx = list[k]!;
      if (this.headDone[idx]) continue;
      const d = t - notes[idx]!.timeMs;
      if (d < -w.bad) break; // this and every later note are too early
      if (d > w.bad) continue; // too late: handled below
      const a = d < 0 ? -d : d;
      if (a < bestAbs) {
        bestAbs = a;
        best = k;
      }
    }
    // Pass 2: older pending notes already past Good (or past Bad when there is
    // no candidate) become Miss before the press is judged.
    const lateLimit = best >= 0 ? w.good : w.bad;
    const stop = best >= 0 ? best : list.length;
    for (let k = this.laneCursor[lane]!; k < stop; k++) {
      const idx = list[k]!;
      if (this.headDone[idx]) continue;
      const note = notes[idx]!;
      if (note.timeMs > t) break;
      if (t - note.timeMs > lateLimit) this.missHead(idx, Math.min(t, note.timeMs + w.bad));
    }
    if (best < 0) {
      this.advanceCursor(lane);
      this.events.pushEmptyTap(lane, t);
      return -1;
    }
    const idx = list[best]!;
    const d = t - notes[idx]!.timeMs;
    this.hitHead(idx, judgeOffset(d, w), d, t);
    this.advanceCursor(lane);
    return idx;
  }

  /** Finger/key up on `lane` at song time `t` (releases a held hold, if any). */
  release(lane: number, t: number): void {
    if (this.autoplay || lane < 0 || lane >= this.lanes) return;
    const h = this.laneHold[lane]!;
    if (h < 0) return;
    const end = this.notes[h]!.endTimeMs!;
    const d = t - end;
    const j = judgeTailRelease(d, this.tailWindows);
    this.completeTail(h, j, d > 0 ? 0 : d, d > 0 ? end : t);
  }

  // -------------------------------------------------------------------------
  // Simulation
  // -------------------------------------------------------------------------

  /** Advance to song time `t`: hold progress/auto-complete, autoplay, late misses. */
  update(t: number): void {
    const notes = this.notes;
    const missAfter = this.windows.bad + (this.autoplay ? 0 : this.missGraceMs);
    for (let lane = 0; lane < this.lanes; lane++) {
      this.updateHold(lane, t);
      const list = this.laneNotes[lane]!;
      if (this.autoplay) {
        for (let k = this.laneCursor[lane]!; k < list.length; k++) {
          const idx = list[k]!;
          if (this.headDone[idx]) continue;
          const note = notes[idx]!;
          if (note.timeMs > t) break;
          this.hitHead(idx, "perfect", 0, note.timeMs);
          this.updateHold(lane, t);
        }
      } else {
        for (let k = this.laneCursor[lane]!; k < list.length; k++) {
          const idx = list[k]!;
          if (this.headDone[idx]) continue;
          const note = notes[idx]!;
          if (t - note.timeMs <= missAfter) break;
          this.missHead(idx, note.timeMs + this.windows.bad);
        }
      }
      this.advanceCursor(lane);
    }
  }

  private updateHold(lane: number, t: number): void {
    const h = this.laneHold[lane]!;
    if (h < 0) return;
    const note = this.notes[h]!;
    const end = note.endTimeMs!;
    if (t >= end) {
      this.completeTail(h, "perfect", 0, end);
    } else {
      const st = this.states[h]!;
      st.holdProgressMs = t < note.timeMs ? note.timeMs : t;
    }
  }

  private advanceCursor(lane: number): void {
    const list = this.laneNotes[lane]!;
    let k = this.laneCursor[lane]!;
    while (k < list.length && this.headDone[list[k]!]) k++;
    this.laneCursor[lane] = k;
  }

  private hitHead(idx: number, j: Judgement, delta: number, t: number): void {
    const note = this.notes[idx]!;
    const st = this.states[idx]!;
    this.headDone[idx] = 1;
    const broken = this.scoreKeeper.apply(j, note.type === "big" ? 2 : 1);
    this.hitErrors.add(delta);
    this.events.pushJudge(idx, note.lane, note.type, j, delta, false, this.scoreKeeper.state.combo, t);
    if (broken >= 0) this.events.pushComboBreak(broken, t);
    if (note.type === "hold") {
      // A previous hold still held on this lane (input arrived before update) ends now.
      const prev = this.laneHold[note.lane]!;
      if (prev >= 0 && prev !== idx) {
        const pend = this.notes[prev]!.endTimeMs!;
        const d = t - pend;
        this.completeTail(prev, judgeTailRelease(d, this.tailWindows), d > 0 ? 0 : d, d > 0 ? pend : t);
      }
      st.status = "holding";
      st.holdProgressMs = t < note.timeMs ? note.timeMs : t;
      this.laneHold[note.lane] = idx;
      this.events.pushHoldStart(idx, note.lane, t);
    } else {
      st.status = "done";
    }
  }

  private missHead(idx: number, t: number): void {
    const note = this.notes[idx]!;
    const st = this.states[idx]!;
    this.headDone[idx] = 1;
    const broken = this.scoreKeeper.apply("miss", note.type === "big" ? 2 : 1);
    this.events.pushJudge(idx, note.lane, note.type, "miss", NaN, false, 0, t);
    if (broken >= 0) this.events.pushComboBreak(broken, t);
    st.status = "done";
    st.missed = true;
    st.holdProgressMs = note.timeMs;
    if (note.type === "hold") {
      // The tail cannot be played without the head.
      this.scoreKeeper.apply("miss", 1);
      this.events.pushJudge(idx, note.lane, note.type, "miss", NaN, true, 0, t);
    }
  }

  private completeTail(h: number, j: Judgement, delta: number, t: number): void {
    const note = this.notes[h]!;
    const st = this.states[h]!;
    const broken = this.scoreKeeper.apply(j, 1);
    this.events.pushJudge(h, note.lane, note.type, j, delta, true, this.scoreKeeper.state.combo, t);
    if (broken >= 0) this.events.pushComboBreak(broken, t);
    const completed = j !== "miss";
    this.events.pushHoldEnd(h, note.lane, t, completed);
    st.status = "done";
    st.missed = !completed;
    const end = note.endTimeMs!;
    st.holdProgressMs = t > end ? end : t < note.timeMs ? note.timeMs : t;
    this.laneHold[note.lane] = -1;
  }

  // -------------------------------------------------------------------------
  // Rendering helpers
  // -------------------------------------------------------------------------

  /**
   * Visit notes overlapping [fromMs, toMs] (hold bodies included) in time
   * order, skipping notes already hit (status "done" and not missed).
   * O(log n + visible), no allocation.
   */
  forEachVisible(fromMs: number, toMs: number, fn: (note: Note, state: NoteRenderState) => void): void {
    const pm = this.prefixMaxEnd;
    let lo = 0;
    let hi = this.n;
    while (lo < hi) {
      const mid = (lo + hi) >> 1;
      if (pm[mid]! < fromMs) lo = mid + 1;
      else hi = mid;
    }
    const notes = this.notes;
    for (let i = lo; i < this.n; i++) {
      const note = notes[i]!;
      if (note.timeMs > toMs) break;
      const end = note.endTimeMs ?? note.timeMs;
      if (end < fromMs) continue;
      const st = this.states[i]!;
      if (st.status === "done" && !st.missed) continue;
      fn(note, st);
    }
  }
}
