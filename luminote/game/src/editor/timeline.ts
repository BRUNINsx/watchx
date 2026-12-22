/**
 * Horizontal timeline (browser, canvas 2D): ruler, waveform, beat grid and the
 * lanes as rows (lane 0 on top). Time flows left → right, which shows far more
 * of the song than vertical lanes on a landscape phone.
 *
 * Input (pointer events, touch-first):
 *  - ruler / waveform: tap = seek, drag = scroll
 *  - lanes, place mode: tap = add note (or remove the note under the finger);
 *    hold type: drag = hold, or two taps on the same lane (start, end)
 *  - lanes, select mode: tap = toggle selection, drag = box selection
 *  - 2 fingers: pinch = zoom, pan = scroll · wheel = scroll · Ctrl/⌘+wheel = zoom
 * The view redraws only when marked dirty (or every frame while playing).
 */

import type { ChartNoteDef, NoteType } from "@/core/types";
import type { Peaks } from "./audio-utils";
import { noteEnd, snapBeat, type ChartDoc } from "./model";

export type Tool = "place" | "select";

export interface TimelineCallbacks {
  onSeek(ms: number): void;
  /** Doc changed through the timeline (note added/removed). */
  onEdit(kind: "add" | "remove", note: ChartNoteDef): void;
  onSelection(): void;
  /** User scrolled/zoomed manually. */
  onView(): void;
}

interface Ptr {
  id: number;
  x: number;
  y: number;
  x0: number;
  y0: number;
  t0: number;
}

const MIN_PX_PER_MS = 0.02;
const MAX_PX_PER_MS = 2.5;
const DRAG_PX = 8;

export class Timeline {
  readonly canvas: HTMLCanvasElement;
  private readonly g: CanvasRenderingContext2D;
  doc: ChartDoc | null = null;
  peaks: Peaks | null = null;
  durationMs = 0;
  colors: Record<NoteType, string> = { tap: "#3CF2FF", alt: "#FF4FA3", small: "#EAF6FF", big: "#FFC46B", hold: "#8B6CFF" };
  snap = 4;
  tool: Tool = "place";
  noteType: NoteType = "tap";
  /** Left edge of the view (ms) and zoom. */
  viewMs = -500;
  pxPerMs = 0.25;
  /** Playhead (ms). */
  cursorMs = 0;
  /** Keep the playhead at this fraction of the width while following playback. */
  followAt = 0.3;
  readonly selection = new Set<ChartNoteDef>();
  pendingHold: { lane: number; beat: number } | null = null;
  private dirty = true;
  private w = 0;
  private h = 0;
  private dpr = 1;
  private ptrs: Ptr[] = [];
  private gesture: "none" | "pan" | "hold" | "box" | "pinch" | "tap" = "none";
  private panFrom = 0;
  private pinch: { d0: number; ppm0: number; ms0: number; cx: number } | null = null;
  private dragHold: { lane: number; beat: number; end: number } | null = null;
  private box: { x0: number; y0: number; x1: number; y1: number } | null = null;
  private readonly tmpRange: [number, number] = [0, 0];
  private readonly tmpNotes: ChartNoteDef[] = [];
  private ro: ResizeObserver | null = null;

  constructor(
    private readonly host: HTMLElement,
    private readonly cb: TimelineCallbacks,
  ) {
    this.canvas = document.createElement("canvas");
    this.canvas.className = "lme-canvas";
    this.canvas.style.touchAction = "none";
    host.appendChild(this.canvas);
    const g = this.canvas.getContext("2d", { alpha: true });
    if (!g) throw new Error("canvas 2D indisponível");
    this.g = g;
    this.canvas.addEventListener("pointerdown", this.onDown);
    this.canvas.addEventListener("pointermove", this.onMove);
    this.canvas.addEventListener("pointerup", this.onUp);
    this.canvas.addEventListener("pointercancel", this.onCancel);
    this.canvas.addEventListener("wheel", this.onWheel, { passive: false });
    this.canvas.addEventListener("contextmenu", (e) => e.preventDefault());
    if (typeof ResizeObserver !== "undefined") {
      this.ro = new ResizeObserver(() => this.resize());
      this.ro.observe(host);
    }
    this.resize();
  }

  dispose(): void {
    this.ro?.disconnect();
    this.canvas.remove();
  }

  invalidate(): void {
    this.dirty = true;
  }

  resize(): void {
    const r = this.host.getBoundingClientRect();
    this.dpr = Math.min(2.5, window.devicePixelRatio || 1);
    this.w = Math.max(1, Math.round(r.width));
    this.h = Math.max(1, Math.round(r.height));
    this.canvas.width = Math.round(this.w * this.dpr);
    this.canvas.height = Math.round(this.h * this.dpr);
    this.canvas.style.width = `${this.w}px`;
    this.canvas.style.height = `${this.h}px`;
    this.dirty = true;
  }

  // ------------------------------------------------------------------ geometry
  private get rulerH(): number {
    return Math.max(16, Math.round(this.h * 0.075));
  }
  private get waveH(): number {
    return Math.max(28, Math.round(this.h * 0.17));
  }
  private get lanesTop(): number {
    return this.rulerH + this.waveH;
  }
  private laneH(): number {
    const lanes = this.doc?.meta.lanes ?? 4;
    return (this.h - this.lanesTop) / lanes;
  }
  xOf(ms: number): number {
    return (ms - this.viewMs) * this.pxPerMs;
  }
  msAt(x: number): number {
    return this.viewMs + x / this.pxPerMs;
  }
  laneAt(y: number): number {
    if (y < this.lanesTop) return -1;
    const lanes = this.doc?.meta.lanes ?? 4;
    return Math.max(0, Math.min(lanes - 1, Math.floor((y - this.lanesTop) / this.laneH())));
  }
  get widthMs(): number {
    return this.w / this.pxPerMs;
  }

  /** Scroll so that `ms` sits at the follow position. */
  follow(ms: number): void {
    const v = ms - (this.followAt * this.w) / this.pxPerMs;
    if (v !== this.viewMs) {
      this.viewMs = v;
      this.dirty = true;
    }
  }

  /** Make sure the playhead is visible (paused seeks). */
  reveal(ms: number): void {
    const x = this.xOf(ms);
    if (x < this.w * 0.08 || x > this.w * 0.92) this.follow(ms);
  }

  setZoom(pxPerMs: number, anchorX = this.xOf(this.cursorMs)): void {
    const z = Math.max(MIN_PX_PER_MS, Math.min(MAX_PX_PER_MS, pxPerMs));
    const ms = this.msAt(anchorX);
    this.pxPerMs = z;
    this.viewMs = ms - anchorX / z;
    this.clampView();
    this.dirty = true;
  }

  private clampView(): void {
    const lo = -0.5 * this.widthMs;
    const hi = Math.max(lo, this.durationMs - 0.5 * this.widthMs);
    this.viewMs = Math.max(lo, Math.min(hi, this.viewMs));
  }

  private tolBeats(ms: number, px: number): number {
    const bpm = this.doc ? this.doc.timing.bpmAt(ms) : 120;
    return (px / this.pxPerMs) / (60000 / bpm);
  }

  // ------------------------------------------------------------------ input
  private local(e: PointerEvent): { x: number; y: number } {
    const r = this.canvas.getBoundingClientRect();
    return { x: e.clientX - r.left, y: e.clientY - r.top };
  }

  private onDown = (e: PointerEvent): void => {
    if (e.button !== undefined && e.button > 0 && e.pointerType === "mouse") {
      // right click: remove the note under the cursor
      if (e.button === 2) this.eraseAt(this.local(e));
      return;
    }
    const p = this.local(e);
    try {
      this.canvas.setPointerCapture(e.pointerId);
    } catch {
      /* */
    }
    this.ptrs.push({ id: e.pointerId, x: p.x, y: p.y, x0: p.x, y0: p.y, t0: e.timeStamp });
    if (this.ptrs.length === 2) {
      const [a, b] = this.ptrs as [Ptr, Ptr];
      this.gesture = "pinch";
      this.dragHold = null;
      this.box = null;
      const cx = (a.x + b.x) / 2;
      this.pinch = { d0: Math.max(20, Math.abs(a.x - b.x)), ppm0: this.pxPerMs, ms0: this.msAt(cx), cx };
      this.dirty = true;
      return;
    }
    if (this.ptrs.length > 2) return;
    this.gesture = "tap";
    this.panFrom = this.viewMs;
  };

  private onMove = (e: PointerEvent): void => {
    const ptr = this.ptrs.find((q) => q.id === e.pointerId);
    if (!ptr) return;
    const p = this.local(e);
    ptr.x = p.x;
    ptr.y = p.y;
    if (this.gesture === "pinch" && this.pinch && this.ptrs.length >= 2) {
      const [a, b] = this.ptrs as [Ptr, Ptr];
      const d = Math.max(20, Math.abs(a.x - b.x));
      const cx = (a.x + b.x) / 2;
      const z = Math.max(MIN_PX_PER_MS, Math.min(MAX_PX_PER_MS, this.pinch.ppm0 * (d / this.pinch.d0)));
      this.pxPerMs = z;
      this.viewMs = this.pinch.ms0 - cx / z;
      this.clampView();
      this.dirty = true;
      this.cb.onView();
      return;
    }
    const dx = ptr.x - ptr.x0;
    const dy = ptr.y - ptr.y0;
    if (this.gesture === "tap" && Math.hypot(dx, dy) > DRAG_PX) {
      const lane = this.laneAt(ptr.y0);
      if (lane < 0 || !this.doc) this.gesture = "pan";
      else if (this.tool === "select") {
        this.gesture = "box";
        this.box = { x0: ptr.x0, y0: ptr.y0, x1: ptr.x, y1: ptr.y };
      } else if (this.noteType === "hold" && Math.abs(dx) > Math.abs(dy)) {
        const beat = snapBeat(this.doc.timing.msToBeat(this.msAt(ptr.x0)), this.snap);
        this.gesture = "hold";
        this.dragHold = { lane, beat, end: beat };
        this.pendingHold = null;
      } else this.gesture = "pan";
    }
    if (this.gesture === "pan") {
      this.viewMs = this.panFrom - dx / this.pxPerMs;
      this.clampView();
      this.dirty = true;
      this.cb.onView();
    } else if (this.gesture === "hold" && this.dragHold && this.doc) {
      this.dragHold.end = snapBeat(this.doc.timing.msToBeat(this.msAt(ptr.x)), this.snap);
      this.autoScrollEdge(ptr.x);
      this.dirty = true;
    } else if (this.gesture === "box" && this.box) {
      this.box.x1 = ptr.x;
      this.box.y1 = ptr.y;
      this.dirty = true;
    }
  };

  private autoScrollEdge(x: number): void {
    const edge = this.w * 0.06;
    if (x > this.w - edge) this.viewMs += 12 / this.pxPerMs;
    else if (x < edge) this.viewMs -= 12 / this.pxPerMs;
  }

  private onUp = (e: PointerEvent): void => {
    const i = this.ptrs.findIndex((q) => q.id === e.pointerId);
    if (i < 0) return;
    const ptr = this.ptrs[i]!;
    this.ptrs.splice(i, 1);
    const g = this.gesture;
    if (g === "pinch") {
      if (this.ptrs.length === 0) this.gesture = "none";
      else {
        // continue as a pan with the remaining finger
        const r = this.ptrs[0]!;
        r.x0 = r.x;
        r.y0 = r.y;
        this.panFrom = this.viewMs;
        this.gesture = "pan";
      }
      return;
    }
    if (this.ptrs.length > 0) return;
    this.gesture = "none";
    if (g === "tap") this.tapAt(ptr.x, ptr.y);
    else if (g === "hold" && this.dragHold && this.doc) {
      const h = this.dragHold;
      this.dragHold = null;
      const s = Math.min(h.beat, h.end);
      const en = Math.max(h.beat, h.end);
      if (en > s) {
        const note: ChartNoteDef = { beat: s, lane: h.lane, type: "hold", endBeat: en };
        if (this.doc.addNote(note, "Hold")) this.cb.onEdit("add", note);
      }
      this.dirty = true;
    } else if (g === "box" && this.box && this.doc) {
      const b = this.box;
      this.box = null;
      const ms0 = this.msAt(Math.min(b.x0, b.x1));
      const ms1 = this.msAt(Math.max(b.x0, b.x1));
      const l0 = this.laneAt(Math.max(this.lanesTop, Math.min(b.y0, b.y1)));
      const l1 = this.laneAt(Math.max(b.y0, b.y1));
      const t = this.doc.timing;
      if (!e.shiftKey) this.selection.clear();
      for (const n of this.doc.notesInRange(t.msToBeat(ms0), t.msToBeat(ms1), this.tmpNotes)) {
        if (n.lane >= l0 && n.lane <= l1) this.selection.add(n);
      }
      this.cb.onSelection();
      this.dirty = true;
    }
  };

  private onCancel = (e: PointerEvent): void => {
    const i = this.ptrs.findIndex((q) => q.id === e.pointerId);
    if (i >= 0) this.ptrs.splice(i, 1);
    if (this.ptrs.length === 0) {
      this.gesture = "none";
      this.dragHold = null;
      this.box = null;
      this.dirty = true;
    }
  };

  private onWheel = (e: WheelEvent): void => {
    e.preventDefault();
    const p = { x: e.offsetX };
    if (e.ctrlKey || e.metaKey) {
      this.setZoom(this.pxPerMs * Math.exp(-e.deltaY * 0.0025), p.x);
    } else {
      const d = Math.abs(e.deltaX) > Math.abs(e.deltaY) ? e.deltaX : e.deltaY;
      this.viewMs += d / this.pxPerMs;
      this.clampView();
      this.dirty = true;
    }
    this.cb.onView();
  };

  private eraseAt(p: { x: number; y: number }): void {
    const lane = this.laneAt(p.y);
    if (lane < 0 || !this.doc) return;
    const ms = this.msAt(p.x);
    const n = this.doc.noteAt(this.doc.timing.msToBeat(ms), lane, this.tolBeats(ms, 12));
    if (n) {
      this.doc.removeNotes([n], "Apagar");
      this.selection.delete(n);
      this.cb.onEdit("remove", n);
      this.dirty = true;
    }
  }

  /** Tap in the timeline (also used by tests through synthetic pointer events). */
  tapAt(x: number, y: number): void {
    const ms = this.msAt(x);
    const lane = this.laneAt(y);
    if (lane < 0 || !this.doc) {
      this.cb.onSeek(Math.max(0, Math.min(this.durationMs, ms)));
      return;
    }
    const doc = this.doc;
    const beatRaw = doc.timing.msToBeat(ms);
    const hit = doc.noteAt(beatRaw, lane, this.tolBeats(ms, 12));
    if (this.tool === "select") {
      if (hit) {
        if (this.selection.has(hit)) this.selection.delete(hit);
        else this.selection.add(hit);
      } else this.selection.clear();
      this.cb.onSelection();
      this.dirty = true;
      return;
    }
    if (hit) {
      doc.removeNotes([hit], "Apagar");
      this.selection.delete(hit);
      if (this.pendingHold) this.pendingHold = null;
      this.cb.onEdit("remove", hit);
      this.dirty = true;
      return;
    }
    const beat = snapBeat(beatRaw, this.snap);
    if (doc.timing.beatToMs(beat) < 0) return;
    if (this.noteType === "hold") {
      const ph = this.pendingHold;
      if (ph && ph.lane === lane && beat !== ph.beat) {
        const note: ChartNoteDef = { beat: Math.min(ph.beat, beat), lane, type: "hold", endBeat: Math.max(ph.beat, beat) };
        this.pendingHold = null;
        if (doc.addNote(note, "Hold")) this.cb.onEdit("add", note);
      } else this.pendingHold = { lane, beat };
      this.dirty = true;
      return;
    }
    const note: ChartNoteDef = { beat, lane, type: this.noteType };
    if (doc.addNote(note, "Nota")) this.cb.onEdit("add", note);
    this.dirty = true;
  }

  /** Client coordinates of (ms, lane) — used by e2e tests. */
  pointFor(ms: number, lane: number): { x: number; y: number } {
    const r = this.canvas.getBoundingClientRect();
    return { x: r.left + this.xOf(ms), y: r.top + this.lanesTop + (lane + 0.5) * this.laneH() };
  }

  // ------------------------------------------------------------------ draw
  draw(force = false): void {
    if (!this.dirty && !force) return;
    this.dirty = false;
    const g = this.g;
    const { w, h, dpr } = this;
    g.setTransform(dpr, 0, 0, dpr, 0, 0);
    g.clearRect(0, 0, w, h);
    const doc = this.doc;
    const lanes = doc?.meta.lanes ?? 4;
    const top = this.lanesTop;
    const lh = this.laneH();
    const t0 = this.viewMs;
    const t1 = this.msAt(w);

    // backgrounds
    g.fillStyle = "rgba(6,4,22,0.72)";
    g.fillRect(0, 0, w, h);
    for (let l = 0; l < lanes; l++) {
      g.fillStyle = l % 2 ? "rgba(140,160,255,0.035)" : "rgba(140,160,255,0.075)";
      g.fillRect(0, top + l * lh, w, lh);
    }
    // outside the audio
    g.fillStyle = "rgba(0,0,0,0.45)";
    if (this.xOf(0) > 0) g.fillRect(0, 0, this.xOf(0), h);
    if (this.durationMs > 0 && this.xOf(this.durationMs) < w) g.fillRect(this.xOf(this.durationMs), 0, w - this.xOf(this.durationMs), h);

    // waveform
    this.drawWave(t0, t1);

    // grid
    if (doc) this.drawGrid(t0, t1);

    // lane separators
    g.fillStyle = "rgba(176,196,255,0.16)";
    for (let l = 0; l <= lanes; l++) g.fillRect(0, Math.round(top + l * lh), w, 1);
    g.fillStyle = "rgba(176,196,255,0.22)";
    g.fillRect(0, this.rulerH, w, 1);

    // notes
    if (doc) this.drawNotes(t0, t1, lh, top);

    // box selection
    if (this.box) {
      const b = this.box;
      g.fillStyle = "rgba(60,242,255,0.12)";
      g.strokeStyle = "rgba(60,242,255,0.8)";
      g.lineWidth = 1;
      const x = Math.min(b.x0, b.x1);
      const y = Math.min(b.y0, b.y1);
      g.fillRect(x, y, Math.abs(b.x1 - b.x0), Math.abs(b.y1 - b.y0));
      g.strokeRect(x + 0.5, y + 0.5, Math.abs(b.x1 - b.x0), Math.abs(b.y1 - b.y0));
    }

    // playhead
    const px = Math.round(this.xOf(this.cursorMs));
    if (px >= -2 && px <= w + 2) {
      g.fillStyle = "#FFC46B";
      g.shadowColor = "rgba(255,196,107,0.8)";
      g.shadowBlur = 8;
      g.fillRect(px - 1, 0, 2, h);
      g.shadowBlur = 0;
      g.beginPath();
      g.moveTo(px - 7, 0);
      g.lineTo(px + 7, 0);
      g.lineTo(px, 9);
      g.closePath();
      g.fill();
    }
  }

  private drawWave(t0: number, t1: number): void {
    const p = this.peaks;
    if (!p) return;
    const g = this.g;
    const y0 = this.rulerH;
    const hh = this.waveH;
    const mid = y0 + hh / 2;
    const amp = (hh * 0.46) / Math.max(0.05, p.peak);
    const spp = (p.sampleRate / 1000) / this.pxPerMs;
    const x0 = Math.max(0, Math.floor(this.xOf(0)));
    const x1 = Math.min(this.w, Math.ceil(this.xOf(this.durationMs)));
    g.fillStyle = "rgba(60,242,255,0.55)";
    g.beginPath();
    for (let x = x0; x < x1; x++) {
      const ms = this.msAt(x);
      const [lo, hi] = p.range(ms, ms + 1 / this.pxPerMs, spp, this.tmpRange);
      const a = mid - hi * amp;
      const b = mid - lo * amp;
      g.rect(x, a, 1, Math.max(1, b - a));
    }
    g.fill();
    // faint waveform echo behind the lanes
    void t0;
    void t1;
  }

  private drawGrid(t0: number, t1: number): void {
    const doc = this.doc!;
    const g = this.g;
    const tm = doc.timing;
    const b0 = Math.floor(tm.msToBeat(t0)) - 1;
    const b1 = Math.ceil(tm.msToBeat(t1)) + 1;
    const beatPx = (60000 / tm.bpmAt((t0 + t1) / 2)) * this.pxPerMs;
    const div = this.snap;
    const subOk = beatPx / div >= 7;
    const beatOk = beatPx >= 6;
    const top = this.rulerH;
    const h = this.h;
    g.font = `600 ${Math.max(10, Math.round(this.rulerH * 0.62))}px Manrope, system-ui, sans-serif`;
    g.textBaseline = "middle";
    const triplet = div % 3 === 0;
    for (let b = b0; b <= b1; b++) {
      const measure = b % 4 === 0;
      if (!beatOk && !measure) continue;
      const x = Math.round(this.xOf(tm.beatToMs(b))) + 0.5;
      if (x < -1 || x > this.w + 1) {
        if (!subOk) continue;
      } else {
        g.fillStyle = b === 0 ? "rgba(255,79,163,0.95)" : measure ? "rgba(214,226,255,0.5)" : "rgba(214,226,255,0.24)";
        g.fillRect(x - 0.5, top, b === 0 || measure ? 2 : 1, h - top);
        if (b >= 0 && (measure || beatPx > 38)) {
          g.fillStyle = b === 0 ? "#FF4FA3" : measure ? "rgba(234,246,255,0.9)" : "rgba(234,246,255,0.45)";
          g.fillText(measure ? String(b / 4 + 1) : `·${(b % 4) + 1}`, x + 4, this.rulerH / 2);
        }
      }
      if (subOk) {
        g.fillStyle = triplet ? "rgba(255,196,107,0.16)" : "rgba(60,242,255,0.14)";
        for (let k = 1; k < div; k++) {
          const xs = Math.round(this.xOf(tm.beatToMs(b + k / div)));
          if (xs < 0 || xs > this.w) continue;
          g.fillRect(xs, this.lanesTop, 1, h - this.lanesTop);
        }
      }
    }
  }

  private drawNotes(t0: number, t1: number, lh: number, top: number): void {
    const doc = this.doc!;
    const g = this.g;
    const tm = doc.timing;
    const r = Math.max(5, Math.min(lh * 0.34, 22));
    const list = doc.notesInRange(tm.msToBeat(t0 - 400), tm.msToBeat(t1 + 400), this.tmpNotes);
    for (const n of list) {
      const x = this.xOf(tm.beatToMs(n.beat));
      const cy = top + (n.lane + 0.5) * lh;
      const col = this.colors[n.type] ?? "#fff";
      const sel = this.selection.has(n);
      if (n.type === "hold") {
        const xe = this.xOf(tm.beatToMs(noteEnd(n)));
        this.holdBar(x, xe, cy, r, col, sel);
      } else this.noteGlyph(n.type, x, cy, r, col, sel);
    }
    if (this.dragHold) {
      const d = this.dragHold;
      const xa = this.xOf(tm.beatToMs(Math.min(d.beat, d.end)));
      const xb = this.xOf(tm.beatToMs(Math.max(d.beat, d.end)));
      g.globalAlpha = 0.75;
      this.holdBar(xa, xb, top + (d.lane + 0.5) * lh, r, this.colors.hold, false);
      g.globalAlpha = 1;
    }
    if (this.pendingHold) {
      const ph = this.pendingHold;
      const x = this.xOf(tm.beatToMs(ph.beat));
      const cy = top + (ph.lane + 0.5) * lh;
      g.strokeStyle = this.colors.hold;
      g.lineWidth = 2;
      g.setLineDash([4, 4]);
      g.beginPath();
      g.arc(x, cy, r, 0, Math.PI * 2);
      g.stroke();
      g.setLineDash([]);
    }
  }

  private holdBar(x0: number, x1: number, cy: number, r: number, col: string, sel: boolean): void {
    const g = this.g;
    const bh = r * 1.1;
    const grad = g.createLinearGradient(x0, 0, x1, 0);
    grad.addColorStop(0, col);
    grad.addColorStop(1, "rgba(139,108,255,0.55)");
    g.fillStyle = grad;
    roundRect(g, x0, cy - bh / 2, Math.max(2, x1 - x0), bh, bh / 2);
    g.fill();
    if (sel) {
      g.strokeStyle = "#fff";
      g.lineWidth = 2;
      g.stroke();
    }
    this.noteGlyph("tap", x0, cy, r, col, sel);
    g.fillStyle = "rgba(255,255,255,0.85)";
    g.fillRect(x1 - 1.5, cy - bh / 2, 3, bh);
  }

  private noteGlyph(type: NoteType, x: number, cy: number, r: number, col: string, sel: boolean): void {
    const g = this.g;
    g.fillStyle = col;
    g.strokeStyle = sel ? "#ffffff" : "rgba(4,2,16,0.7)";
    g.lineWidth = sel ? 3 : 1.5;
    g.beginPath();
    if (type === "alt") {
      const s = r * 0.85;
      roundRect(g, x - s, cy - s, 2 * s, 2 * s, s * 0.25);
    } else if (type === "small") {
      g.arc(x, cy, r * 0.62, 0, Math.PI * 2);
    } else if (type === "big") {
      g.arc(x, cy, r * 1.12, 0, Math.PI * 2);
    } else {
      g.arc(x, cy, r, 0, Math.PI * 2);
    }
    g.fill();
    g.stroke();
    if (type === "big") {
      g.strokeStyle = "rgba(255,255,255,0.9)";
      g.lineWidth = 1.5;
      g.beginPath();
      g.arc(x, cy, r * 0.62, 0, Math.PI * 2);
      g.stroke();
    } else if (type === "tap") {
      g.fillStyle = "rgba(4,18,42,0.85)";
      g.beginPath();
      g.arc(x, cy, r * 0.28, 0, Math.PI * 2);
      g.fill();
    }
  }
}

function roundRect(g: CanvasRenderingContext2D, x: number, y: number, w: number, h: number, r: number): void {
  const rr = Math.max(0, Math.min(r, w / 2, h / 2));
  g.beginPath();
  g.moveTo(x + rr, y);
  g.lineTo(x + w - rr, y);
  g.arcTo(x + w, y, x + w, y + rr, rr);
  g.lineTo(x + w, y + h - rr);
  g.arcTo(x + w, y + h, x + w - rr, y + h, rr);
  g.lineTo(x + rr, y + h);
  g.arcTo(x, y + h, x, y + h - rr, rr);
  g.lineTo(x, y + rr);
  g.arcTo(x, y, x + rr, y, rr);
  g.closePath();
}
