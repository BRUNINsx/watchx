/**
 * Chart editor model (pure, no DOM — tested in Node): snapping math, the
 * editable note list with conflict rules, undo/redo, stats and the final
 * ChartFile build (always saved through serializeChart).
 */

import { LEVEL_RANGES, parseChart, rateChart, TimingMap, validateChart } from "@/core";
import type { ChartFile, ChartNoteDef, Difficulty, LaneCount, NoteType } from "@/core/types";

// ---------------------------------------------------------------------------
// Snapping
// ---------------------------------------------------------------------------

/** Grid divisions per beat: 1/1, 1/2, 1/4, 1/8 (beat = quarter note), 1/3, 1/6 (triplets). */
export const SNAPS = [1, 2, 4, 8, 3, 6] as const;
export type Snap = (typeof SNAPS)[number];

/** Clean float noise so 1/3 beats serialize compactly and compare reliably. */
export function cleanBeat(b: number): number {
  return Math.round(b * 1e6) / 1e6;
}

/** Nearest grid line for `beat` with `div` lines per beat. */
export function snapBeat(beat: number, div: number): number {
  return cleanBeat(Math.round(beat * div) / div);
}

/** Grid line strictly after (dir = 1) or before (dir = −1) `beat`. */
export function stepBeat(beat: number, div: number, dir: 1 | -1): number {
  const eps = 1e-6;
  const x = beat * div;
  const n = dir > 0 ? Math.floor(x + eps) + 1 : Math.ceil(x - eps) - 1;
  return cleanBeat(n / div);
}

/** ms on the audio timeline → snapped beat. */
export function snapMs(ms: number, timing: TimingMap, div: number): number {
  return snapBeat(timing.msToBeat(ms), div);
}

/** True when `beat` lies on the grid (with tolerance). */
export function onGrid(beat: number, div: number): boolean {
  const x = beat * div;
  return Math.abs(x - Math.round(x)) < 1e-4;
}

// ---------------------------------------------------------------------------
// Notes
// ---------------------------------------------------------------------------

export const EDIT_NOTE_TYPES: readonly NoteType[] = ["tap", "alt", "small", "big", "hold"];

const BEAT_EPS = 1e-4;

export function noteEnd(n: ChartNoteDef): number {
  return n.type === "hold" && n.endBeat !== undefined ? n.endBeat : n.beat;
}

export function compareNotes(a: ChartNoteDef, b: ChartNoteDef): number {
  return a.beat - b.beat || a.lane - b.lane;
}

/** Notes (from `notes`) that would conflict with `n` on its lane. */
export function conflictsWith(notes: readonly ChartNoteDef[], n: ChartNoteDef): ChartNoteDef[] {
  const s = n.beat;
  const e = noteEnd(n);
  return notes.filter((o) => o !== n && o.lane === n.lane && noteEnd(o) >= s - BEAT_EPS && o.beat <= e + BEAT_EPS);
}

// ---------------------------------------------------------------------------
// Undo / redo
// ---------------------------------------------------------------------------

export interface MetaState {
  songId: string;
  difficulty: Difficulty;
  level: number;
  lanes: LaneCount;
  author: string;
  speedMultiplier: number;
  offsetMs: number;
  bpms: { beat: number; bpm: number }[];
}

export type Edit =
  | { kind: "notes"; added: ChartNoteDef[]; removed: ChartNoteDef[]; label: string }
  | { kind: "meta"; before: MetaState; after: MetaState; label: string };

export class History {
  private undoStack: Edit[] = [];
  private redoStack: Edit[] = [];
  constructor(private readonly limit = 400) {}

  push(e: Edit): void {
    this.undoStack.push(e);
    if (this.undoStack.length > this.limit) this.undoStack.shift();
    this.redoStack = [];
  }
  popUndo(): Edit | undefined {
    const e = this.undoStack.pop();
    if (e) this.redoStack.push(e);
    return e;
  }
  popRedo(): Edit | undefined {
    const e = this.redoStack.pop();
    if (e) this.undoStack.push(e);
    return e;
  }
  get canUndo(): boolean {
    return this.undoStack.length > 0;
  }
  get canRedo(): boolean {
    return this.redoStack.length > 0;
  }
  clear(): void {
    this.undoStack = [];
    this.redoStack = [];
  }
}

// ---------------------------------------------------------------------------
// Document
// ---------------------------------------------------------------------------

export function defaultLevel(d: Difficulty): number {
  const [lo, hi] = LEVEL_RANGES[d];
  return Math.round((lo + hi) / 2);
}

export function blankChart(songId: string, bpm: number, offsetMs: number, lanes: LaneCount = 4, difficulty: Difficulty = "normal"): ChartFile {
  return {
    format: "luminote-chart",
    version: 1,
    songId,
    difficulty,
    level: defaultLevel(difficulty),
    lanes,
    author: "",
    speedMultiplier: 1,
    timing: { offsetMs: Math.round(offsetMs), bpms: [{ beat: 0, bpm }] },
    notes: [],
  };
}

/** Editable chart: notes kept sorted; every change goes through History. */
export class ChartDoc {
  meta: MetaState;
  notes: ChartNoteDef[];
  readonly history = new History();
  /** Bumped on every change (views redraw / autosave compare it). */
  revision = 0;
  private timingCache: { key: string; map: TimingMap } | null = null;
  private extra: Pick<ChartFile, "speedChanges">;

  constructor(file: ChartFile) {
    this.meta = {
      songId: file.songId,
      difficulty: file.difficulty,
      level: file.level,
      lanes: file.lanes,
      author: file.author ?? "",
      speedMultiplier: file.speedMultiplier ?? 1,
      offsetMs: file.timing.offsetMs,
      bpms: file.timing.bpms.map((p) => ({ beat: p.beat, bpm: p.bpm })),
    };
    this.extra = file.speedChanges ? { speedChanges: file.speedChanges.map((s) => ({ ...s })) } : {};
    this.notes = file.notes.map((n) => ({ ...n })).sort(compareNotes);
  }

  get timing(): TimingMap {
    const key = `${this.meta.offsetMs}|${this.meta.bpms.map((p) => `${p.beat}:${p.bpm}`).join(",")}`;
    if (!this.timingCache || this.timingCache.key !== key) this.timingCache = { key, map: new TimingMap({ offsetMs: this.meta.offsetMs, bpms: this.meta.bpms }) };
    return this.timingCache.map;
  }

  /** BPM of the first tempo point (the one the editor's BPM field edits). */
  get bpm(): number {
    const sorted = [...this.meta.bpms].sort((a, b) => a.beat - b.beat);
    return sorted[0]?.bpm ?? 120;
  }

  // ------------------------------------------------------------------ queries
  /** Note at (beat, lane) — a tap within `tolBeats`, or a hold covering the beat. */
  noteAt(beat: number, lane: number, tolBeats: number): ChartNoteDef | undefined {
    let best: ChartNoteDef | undefined;
    let bestD = Infinity;
    for (const n of this.notes) {
      if (n.lane !== lane) continue;
      if (n.beat > beat + tolBeats) break;
      const end = noteEnd(n);
      const d = beat < n.beat ? n.beat - beat : beat > end ? beat - end : 0;
      if (d <= tolBeats && d < bestD) {
        best = n;
        bestD = d;
      }
    }
    return best;
  }

  notesInRange(b0: number, b1: number, out: ChartNoteDef[] = []): ChartNoteDef[] {
    out.length = 0;
    for (const n of this.notes) {
      if (n.beat > b1) break;
      if (noteEnd(n) >= b0) out.push(n);
    }
    return out;
  }

  // ------------------------------------------------------------------ edits
  private apply(added: readonly ChartNoteDef[], removed: readonly ChartNoteDef[]): void {
    if (removed.length) {
      const rm = new Set(removed);
      this.notes = this.notes.filter((n) => !rm.has(n));
    }
    for (const a of added) this.notes.push(a);
    if (added.length) this.notes.sort(compareNotes);
    this.revision++;
  }

  /** Add a note, replacing whatever it overlaps on its lane. Returns false when invalid. */
  addNote(n: ChartNoteDef, label = "Nota"): boolean {
    if (n.lane < 0 || n.lane >= this.meta.lanes || !Number.isFinite(n.beat)) return false;
    const note: ChartNoteDef = { beat: cleanBeat(n.beat), lane: n.lane, type: n.type };
    if (n.type === "hold") {
      if (n.endBeat === undefined || !(n.endBeat > n.beat + BEAT_EPS)) return false;
      note.endBeat = cleanBeat(n.endBeat);
    }
    if (n.shape) note.shape = n.shape;
    const removed = conflictsWith(this.notes, note);
    this.apply([note], removed);
    this.history.push({ kind: "notes", added: [note], removed, label });
    return true;
  }

  removeNotes(list: readonly ChartNoteDef[], label = "Apagar"): number {
    const set = new Set(list);
    const removed = this.notes.filter((n) => set.has(n));
    if (!removed.length) return 0;
    this.apply([], removed);
    this.history.push({ kind: "notes", added: [], removed, label });
    return removed.length;
  }

  /** Replace notes (e.g. change type of a selection) as one undo step. */
  replaceNotes(oldNotes: readonly ChartNoteDef[], newNotes: readonly ChartNoteDef[], label = "Editar"): void {
    this.apply(newNotes, oldNotes);
    this.history.push({ kind: "notes", added: [...newNotes], removed: [...oldNotes], label });
  }

  setMeta(patch: Partial<MetaState>, label = "Ajuste"): void {
    const before = cloneMeta(this.meta);
    const after = cloneMeta({ ...this.meta, ...patch });
    if (JSON.stringify(before) === JSON.stringify(after)) return;
    // lanes 6 → 4: notes on lanes 4/5 must go (as part of the same step via two entries)
    this.meta = after;
    this.revision++;
    this.history.push({ kind: "meta", before, after, label });
    if (after.lanes < before.lanes) {
      const out = this.notes.filter((n) => n.lane >= after.lanes);
      if (out.length) this.removeNotes(out, "Faixas");
    }
  }

  /** Set the BPM of the first tempo point. */
  setBpm(bpm: number): void {
    const bpms = this.meta.bpms.map((p) => ({ ...p }));
    const first = bpms.reduce((a, b) => (b.beat < a.beat ? b : a), bpms[0] ?? { beat: 0, bpm });
    if (!bpms.length) bpms.push(first);
    first.bpm = Math.round(bpm * 1000) / 1000;
    this.setMeta({ bpms }, "BPM");
  }

  undo(): Edit | undefined {
    const e = this.history.popUndo();
    if (!e) return undefined;
    if (e.kind === "notes") this.apply(e.removed, e.added);
    else {
      this.meta = cloneMeta(e.before);
      this.revision++;
    }
    return e;
  }

  redo(): Edit | undefined {
    const e = this.history.popRedo();
    if (!e) return undefined;
    if (e.kind === "notes") this.apply(e.added, e.removed);
    else {
      this.meta = cloneMeta(e.after);
      this.revision++;
    }
    return e;
  }

  // ------------------------------------------------------------------ output
  toChartFile(): ChartFile {
    const m = this.meta;
    const f: ChartFile = {
      format: "luminote-chart",
      version: 1,
      songId: m.songId,
      difficulty: m.difficulty,
      level: m.level,
      lanes: m.lanes,
      author: m.author,
      speedMultiplier: m.speedMultiplier,
      timing: { offsetMs: m.offsetMs, bpms: m.bpms.map((p) => ({ ...p })) },
      notes: this.notes.map((n) => ({ ...n })),
    };
    if (this.extra.speedChanges) f.speedChanges = this.extra.speedChanges.map((s) => ({ ...s }));
    return f;
  }
}

function cloneMeta(m: MetaState): MetaState {
  return { ...m, bpms: m.bpms.map((p) => ({ ...p })) };
}

// ---------------------------------------------------------------------------
// Stats & validation
// ---------------------------------------------------------------------------

export interface ChartStats {
  notes: number;
  holds: number;
  durationSec: number;
  /** average notes per second between first and last note */
  nps: number;
  /** peak notes per second over 1-second windows */
  peakNps: number;
  /** rateChart stars (null when the chart cannot be parsed) */
  stars: number | null;
  errors: string[];
}

export function chartStats(file: ChartFile): ChartStats {
  const errors = file.notes.length === 0 ? ["notes: adicione pelo menos uma nota"] : validateChart(file);
  const timing = new TimingMap(file.timing);
  const times = file.notes.map((n) => timing.beatToMs(n.beat)).sort((a, b) => a - b);
  const ends = file.notes.map((n) => timing.beatToMs(noteEnd(n)));
  const first = times[0] ?? 0;
  const last = Math.max(first, ...ends);
  const durationSec = (last - first) / 1000;
  const nps = times.length > 1 && durationSec > 0 ? times.length / Math.max(1, durationSec) : times.length;
  let peak = 0;
  let j = 0;
  for (let i = 0; i < times.length; i++) {
    while (times[i]! - times[j]! >= 1000) j++;
    peak = Math.max(peak, i - j + 1);
  }
  let stars: number | null = null;
  if (file.notes.length) {
    try {
      stars = Math.round(rateChart(parseChart(file, { validate: false })) * 10) / 10;
    } catch {
      stars = null;
    }
  }
  return {
    notes: file.notes.length,
    holds: file.notes.filter((n) => n.type === "hold").length,
    durationSec,
    nps: Math.round(nps * 100) / 100,
    peakNps: peak,
    stars,
    errors,
  };
}

/** Slug for file names / song ids (lowercase, digits, hyphens). */
export function slugify(s: string): string {
  const out = s
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "")
    .slice(0, 48);
  return out || "musica";
}
