/**
 * Chart files (.lnchart): validation, parsing to absolute time and stable
 * serialization. Format documented in docs/CHART_FORMAT.md.
 *
 * Validation messages are in pt-BR because the chart editor shows them to
 * players; each one starts with the JSON path of the offending field.
 */

import { TimingMap } from "./timing-map";
import {
  DIFFICULTIES,
  type ChartFile,
  type ChartNoteDef,
  type ChartRef,
  type Difficulty,
  type Note,
  type NoteShape,
  type NoteType,
  type ParsedChart,
  type SongMeta,
} from "./types";

export const NOTE_TYPES: readonly NoteType[] = ["tap", "alt", "small", "big", "hold"];
export const NOTE_SHAPES: readonly NoteShape[] = ["circle", "square", "diamond", "hexagon", "bar"];

/** Recommended level range per difficulty (inclusive). Outside it → validation error. */
export const LEVEL_RANGES: Readonly<Record<Difficulty, readonly [number, number]>> = {
  easy: [1, 6],
  normal: [2, 9],
  hard: [4, 12],
  expert: [6, 14],
  master: [8, 15],
};

/** Two notes on the same lane closer than this (ms) are "at the same time". */
export const SAME_TIME_EPS_MS = 1;
export const MAX_NOTES = 20000;

export class ChartError extends Error {
  readonly errors: string[];
  constructor(errors: string[]) {
    super(`Chart inválido:\n- ${errors.slice(0, 20).join("\n- ")}${errors.length > 20 ? `\n(+${errors.length - 20})` : ""}`);
    this.name = "ChartError";
    this.errors = errors;
  }
}

function isObj(v: unknown): v is Record<string, unknown> {
  return typeof v === "object" && v !== null && !Array.isArray(v);
}
function isNum(v: unknown): v is number {
  return typeof v === "number" && Number.isFinite(v);
}

/**
 * Validate a chart file (any JSON value). Returns a list of human-readable
 * errors; an empty list means the chart is playable. Notes do not need to be
 * sorted (the parser sorts them).
 */
export function validateChart(file: unknown): string[] {
  const errs: string[] = [];
  if (!isObj(file)) return ["(raiz): o chart deve ser um objeto JSON"];
  const f = file;

  if (f.format !== "luminote-chart") errs.push(`format: esperado "luminote-chart"`);
  if (f.version !== 1) errs.push("version: esperado 1");
  if (typeof f.songId !== "string" || f.songId.trim() === "") errs.push("songId: texto obrigatório");
  const diffOk = typeof f.difficulty === "string" && (DIFFICULTIES as readonly string[]).includes(f.difficulty);
  if (!diffOk) errs.push(`difficulty: use ${DIFFICULTIES.join(", ")}`);
  if (!isNum(f.level) || !Number.isInteger(f.level) || f.level < 1 || f.level > 15) {
    errs.push("level: inteiro de 1 a 15");
  } else if (diffOk) {
    const [lo, hi] = LEVEL_RANGES[f.difficulty as Difficulty];
    if (f.level < lo || f.level > hi) errs.push(`level: ${f.level} fora da faixa de "${String(f.difficulty)}" (${lo}–${hi})`);
  }
  const lanesOk = f.lanes === 4 || f.lanes === 6;
  if (!lanesOk) errs.push("lanes: use 4 ou 6");
  if (typeof f.author !== "string") errs.push("author: texto obrigatório");
  if (f.speedMultiplier !== undefined && (!isNum(f.speedMultiplier) || f.speedMultiplier < 0.25 || f.speedMultiplier > 4)) {
    errs.push("speedMultiplier: número entre 0,25 e 4");
  }

  // --- timing -------------------------------------------------------------
  let timingOk = false;
  if (!isObj(f.timing)) {
    errs.push("timing: objeto obrigatório");
  } else {
    const t = f.timing;
    let ok = true;
    if (!isNum(t.offsetMs) || Math.abs(t.offsetMs) > 600000) {
      errs.push("timing.offsetMs: número obrigatório (ms do início do áudio até o beat 0)");
      ok = false;
    }
    if (!Array.isArray(t.bpms) || t.bpms.length === 0) {
      errs.push("timing.bpms: lista com pelo menos um ponto { beat, bpm }");
      ok = false;
    } else {
      const seen = new Set<number>();
      let hasZero = false;
      t.bpms.forEach((p: unknown, i: number) => {
        if (!isObj(p) || !isNum(p.beat) || !isNum(p.bpm)) {
          errs.push(`timing.bpms[${i}]: esperado { beat: número, bpm: número }`);
          ok = false;
          return;
        }
        if (p.beat < 0) {
          errs.push(`timing.bpms[${i}].beat: não pode ser negativo`);
          ok = false;
        }
        if (p.bpm < 10 || p.bpm > 1000) {
          errs.push(`timing.bpms[${i}].bpm: entre 10 e 1000`);
          ok = false;
        }
        if (seen.has(p.beat)) {
          errs.push(`timing.bpms[${i}].beat: beat ${p.beat} repetido`);
          ok = false;
        }
        seen.add(p.beat);
        if (p.beat === 0) hasZero = true;
      });
      if (!hasZero) {
        errs.push("timing.bpms: é preciso um ponto no beat 0");
        ok = false;
      }
    }
    timingOk = ok;
  }

  if (f.speedChanges !== undefined) {
    if (!Array.isArray(f.speedChanges)) errs.push("speedChanges: lista de { beat, multiplier }");
    else
      f.speedChanges.forEach((p: unknown, i: number) => {
        if (!isObj(p) || !isNum(p.beat) || !isNum(p.multiplier)) errs.push(`speedChanges[${i}]: esperado { beat, multiplier }`);
        else if (p.multiplier <= 0 || p.multiplier > 10) errs.push(`speedChanges[${i}].multiplier: maior que 0 e no máximo 10`);
        else if (p.beat < 0) errs.push(`speedChanges[${i}].beat: não pode ser negativo`);
      });
  }

  // --- notes --------------------------------------------------------------
  if (!Array.isArray(f.notes)) {
    errs.push("notes: lista obrigatória");
    return errs;
  }
  if (f.notes.length === 0) errs.push("notes: o chart não tem notas");
  if (f.notes.length > MAX_NOTES) errs.push(`notes: no máximo ${MAX_NOTES} notas`);
  const lanes = lanesOk ? (f.lanes as number) : 6;
  let notesOk = true;
  f.notes.forEach((n: unknown, i: number) => {
    const p = `notes[${i}]`;
    if (!isObj(n)) {
      errs.push(`${p}: esperado um objeto`);
      notesOk = false;
      return;
    }
    if (!isNum(n.beat)) {
      errs.push(`${p}.beat: número obrigatório`);
      notesOk = false;
    }
    if (!isNum(n.lane) || !Number.isInteger(n.lane) || n.lane < 0 || n.lane >= lanes) {
      errs.push(`${p}.lane: inteiro de 0 a ${lanes - 1}`);
      notesOk = false;
    }
    if (typeof n.type !== "string" || !NOTE_TYPES.includes(n.type as NoteType)) {
      errs.push(`${p}.type: use ${NOTE_TYPES.join(", ")}`);
      notesOk = false;
    }
    if (n.type === "hold") {
      if (!isNum(n.endBeat)) {
        errs.push(`${p}.endBeat: obrigatório em notas hold`);
        notesOk = false;
      } else if (isNum(n.beat) && !(n.endBeat > n.beat)) {
        errs.push(`${p}.endBeat: deve ser maior que beat`);
        notesOk = false;
      }
    } else if (n.endBeat !== undefined) {
      errs.push(`${p}.endBeat: só notas hold têm endBeat`);
    }
    if (n.shape !== undefined && !NOTE_SHAPES.includes(n.shape as NoteShape)) {
      errs.push(`${p}.shape: use ${NOTE_SHAPES.join(", ")}`);
    }
  });

  // Time-based checks need valid timing and notes.
  if (timingOk && notesOk) {
    const tm = new TimingMap(f.timing as ChartFile["timing"]);
    const notes = f.notes as ChartNoteDef[];
    const byLane: { i: number; s: number; e: number; hold: boolean }[][] = [];
    for (let l = 0; l < lanes; l++) byLane.push([]);
    notes.forEach((n, i) => {
      const s = tm.beatToMs(n.beat);
      const e = n.type === "hold" && n.endBeat !== undefined ? tm.beatToMs(n.endBeat) : s;
      if (s < 0) errs.push(`notes[${i}]: começa antes do início do áudio (${s.toFixed(1)} ms)`);
      byLane[n.lane]!.push({ i, s, e, hold: n.type === "hold" });
    });
    for (let l = 0; l < lanes; l++) {
      const arr = byLane[l]!;
      arr.sort((a, b) => a.s - b.s || a.i - b.i);
      for (let k = 1; k < arr.length; k++) {
        if (arr[k]!.s - arr[k - 1]!.s < SAME_TIME_EPS_MS) {
          errs.push(`notes[${arr[k]!.i}]: sobrepõe notes[${arr[k - 1]!.i}] (faixa ${l}, mesmo instante)`);
        }
      }
      for (let k = 0; k < arr.length; k++) {
        const h = arr[k]!;
        if (!h.hold) continue;
        for (let m = k + 1; m < arr.length && arr[m]!.s <= h.e + SAME_TIME_EPS_MS; m++) {
          if (arr[m]!.s - h.s < SAME_TIME_EPS_MS) continue; // already reported as same-time overlap
          errs.push(`notes[${arr[m]!.i}]: está dentro do hold notes[${h.i}] (faixa ${l})`);
        }
      }
    }
  }
  return errs;
}

export interface ParseOptions {
  /** Run validateChart first and throw ChartError on problems (default true). */
  validate?: boolean;
}

/**
 * Resolve a chart to absolute song time. Notes are sorted by time, then lane
 * (ties keep file order); `Note.id` is the index in that order, so ids are
 * stable for a given file. Throws ChartError when invalid (unless
 * `validate:false`, used by the editor for work-in-progress charts).
 */
export function parseChart(file: ChartFile, opts: ParseOptions = {}): ParsedChart {
  if (opts.validate !== false) {
    const errs = validateChart(file);
    if (errs.length) throw new ChartError(errs);
  }
  const tm = new TimingMap(file.timing);
  const tmp = file.notes.map((n, i) => ({ n, i, t: tm.beatToMs(n.beat) }));
  tmp.sort((a, b) => a.t - b.t || a.n.lane - b.n.lane || a.i - b.i);
  const notes: Note[] = new Array(tmp.length);
  let judgementCount = 0;
  let lastNoteMs = -Infinity;
  for (let k = 0; k < tmp.length; k++) {
    const { n, t } = tmp[k]!;
    const note: Note = { id: k, lane: n.lane, type: n.type, timeMs: t, beat: n.beat };
    if (n.shape !== undefined) note.shape = n.shape;
    if (n.type === "hold" && n.endBeat !== undefined) {
      note.endBeat = n.endBeat;
      note.endTimeMs = tm.beatToMs(n.endBeat);
      judgementCount += 2;
    } else {
      judgementCount += 1;
    }
    const end = note.endTimeMs ?? note.timeMs;
    if (end > lastNoteMs) lastNoteMs = end;
    notes[k] = note;
  }
  return {
    def: file,
    notes,
    lanes: file.lanes,
    judgementCount,
    firstNoteMs: notes.length ? notes[0]!.timeMs : 0,
    lastNoteMs: notes.length ? lastNoteMs : 0,
  };
}

function num(v: number): string {
  return JSON.stringify(Object.is(v, -0) ? 0 : v);
}

function noteLine(n: ChartNoteDef): string {
  let s = `{ "beat": ${num(n.beat)}, "lane": ${num(n.lane)}, "type": ${JSON.stringify(n.type)}`;
  if (n.endBeat !== undefined) s += `, "endBeat": ${num(n.endBeat)}`;
  if (n.shape !== undefined) s += `, "shape": ${JSON.stringify(n.shape)}`;
  return s + " }";
}

/**
 * Serialize a chart with a fixed key order and one note per line, so charts
 * produce small, readable diffs. Notes are written sorted by beat, then lane.
 * Unknown keys are dropped.
 */
export function serializeChart(def: ChartFile): string {
  const out: string[] = [];
  out.push("{");
  out.push(`  "format": "luminote-chart",`);
  out.push(`  "version": 1,`);
  out.push(`  "songId": ${JSON.stringify(def.songId)},`);
  out.push(`  "difficulty": ${JSON.stringify(def.difficulty)},`);
  out.push(`  "level": ${num(def.level)},`);
  out.push(`  "lanes": ${num(def.lanes)},`);
  out.push(`  "author": ${JSON.stringify(def.author)},`);
  if (def.speedMultiplier !== undefined) out.push(`  "speedMultiplier": ${num(def.speedMultiplier)},`);
  out.push(`  "timing": {`);
  out.push(`    "offsetMs": ${num(def.timing.offsetMs)},`);
  const bpms = [...def.timing.bpms].sort((a, b) => a.beat - b.beat);
  out.push(`    "bpms": [`);
  bpms.forEach((p, i) => out.push(`      { "beat": ${num(p.beat)}, "bpm": ${num(p.bpm)} }${i < bpms.length - 1 ? "," : ""}`));
  out.push(`    ]`);
  out.push(`  },`);
  if (def.speedChanges && def.speedChanges.length) {
    const sc = [...def.speedChanges].sort((a, b) => a.beat - b.beat);
    out.push(`  "speedChanges": [`);
    sc.forEach((p, i) =>
      out.push(`    { "beat": ${num(p.beat)}, "multiplier": ${num(p.multiplier)} }${i < sc.length - 1 ? "," : ""}`),
    );
    out.push(`  ],`);
  }
  const notes = def.notes
    .map((n, i) => ({ n, i }))
    .sort((a, b) => a.n.beat - b.n.beat || a.n.lane - b.n.lane || a.i - b.i);
  if (notes.length === 0) {
    out.push(`  "notes": []`);
  } else {
    out.push(`  "notes": [`);
    notes.forEach(({ n }, i) => out.push(`    ${noteLine(n)}${i < notes.length - 1 ? "," : ""}`));
    out.push(`  ]`);
  }
  out.push("}");
  return out.join("\n") + "\n";
}

// ---------------------------------------------------------------------------
// song.json
// ---------------------------------------------------------------------------

const GENRES = [
  "anime-op",
  "anime-ed",
  "jpop",
  "vocaloid",
  "pop",
  "pop-br",
  "rock",
  "electronic",
  "edm",
  "instrumental",
  "orchestral",
];

/** Validate a song.json (SongMeta). Empty list = OK. */
export function validateSongMeta(meta: unknown): string[] {
  const errs: string[] = [];
  if (!isObj(meta)) return ["(raiz): song.json deve ser um objeto JSON"];
  const m = meta;
  if (m.format !== "luminote-song") errs.push(`format: esperado "luminote-song"`);
  if (m.version !== 1) errs.push("version: esperado 1");
  if (typeof m.id !== "string" || !/^[a-z0-9][a-z0-9-]*$/.test(m.id)) errs.push("id: minúsculas, números e hífens");
  for (const k of ["title", "artist", "audio", "cover", "scene"] as const) {
    if (typeof m[k] !== "string" || (m[k] as string).trim() === "") errs.push(`${k}: texto obrigatório`);
  }
  if (typeof m.genre !== "string" || !GENRES.includes(m.genre)) errs.push(`genre: use ${GENRES.join(", ")}`);
  if (m.category !== "official" && m.category !== "community" && m.category !== "personal") errs.push(`category: "official", "community" ou "personal"`);
  if (!isNum(m.bpm) || m.bpm <= 0) errs.push("bpm: número positivo");
  if (!isNum(m.offsetMs)) errs.push("offsetMs: número obrigatório");
  if (!isNum(m.durationMs) || m.durationMs <= 0) errs.push("durationMs: número positivo");
  if (!isObj(m.preview) || !isNum(m.preview.startMs) || !isNum(m.preview.durationMs) || m.preview.durationMs <= 0) {
    errs.push("preview: { startMs, durationMs } obrigatório");
  } else if (isNum(m.durationMs) && m.preview.startMs + m.preview.durationMs > m.durationMs + 1) {
    errs.push("preview: termina depois do fim do áudio");
  }
  if (!isObj(m.palette) || ["primary", "secondary", "accent"].some((k) => typeof (m.palette as Record<string, unknown>)[k] !== "string")) {
    errs.push("palette: { primary, secondary, accent } obrigatórios");
  }
  if (!isObj(m.license)) errs.push("license: obrigatório");
  else {
    if (typeof m.license.type !== "string") errs.push("license.type: texto obrigatório");
    if (typeof m.license.holder !== "string") errs.push("license.holder: texto obrigatório");
    if (typeof m.license.terms !== "string") errs.push("license.terms: texto obrigatório");
    if (m.license.verified !== true) errs.push("license.verified: só músicas com direitos verificados podem ser distribuídas");
  }
  if (!Array.isArray(m.charts) || m.charts.length === 0) errs.push("charts: pelo menos um chart");
  else {
    const seen = new Set<string>();
    m.charts.forEach((c: unknown, i: number) => {
      const p = `charts[${i}]`;
      if (!isObj(c)) return void errs.push(`${p}: objeto esperado`);
      if (typeof c.difficulty !== "string" || !(DIFFICULTIES as readonly string[]).includes(c.difficulty)) errs.push(`${p}.difficulty inválida`);
      else if (seen.has(c.difficulty)) errs.push(`${p}.difficulty: "${c.difficulty}" repetida`);
      else seen.add(c.difficulty);
      if (c.lanes !== 4 && c.lanes !== 6) errs.push(`${p}.lanes: 4 ou 6`);
      if (!isNum(c.level) || c.level < 1 || c.level > 15) errs.push(`${p}.level: 1 a 15`);
      if (typeof c.file !== "string" || !c.file.endsWith(".lnchart")) errs.push(`${p}.file: arquivo .lnchart`);
      if (!isNum(c.noteCount) || c.noteCount < 0) errs.push(`${p}.noteCount: número`);
    });
  }
  return errs;
}

/**
 * Cross-check a parsed chart against its song.json entry (ids, difficulty,
 * lanes, level, offset, note count). Empty list = consistent.
 */
export function checkChartAgainstSong(meta: SongMeta, ref: ChartRef, chart: ParsedChart): string[] {
  const errs: string[] = [];
  const d = chart.def;
  const p = `${meta.id}/${ref.file}`;
  if (d.songId !== meta.id) errs.push(`${p}: songId "${d.songId}" ≠ "${meta.id}"`);
  if (d.difficulty !== ref.difficulty) errs.push(`${p}: difficulty "${d.difficulty}" ≠ "${ref.difficulty}"`);
  if (d.lanes !== ref.lanes) errs.push(`${p}: lanes ${d.lanes} ≠ ${ref.lanes}`);
  if (d.level !== ref.level) errs.push(`${p}: level ${d.level} ≠ ${ref.level}`);
  if (Math.abs(d.timing.offsetMs - meta.offsetMs) > 0.5) errs.push(`${p}: timing.offsetMs ${d.timing.offsetMs} ≠ song.offsetMs ${meta.offsetMs}`);
  if (chart.notes.length !== ref.noteCount) errs.push(`${p}: noteCount ${ref.noteCount} ≠ ${chart.notes.length} notas`);
  if (chart.lastNoteMs > meta.durationMs) errs.push(`${p}: última nota (${Math.round(chart.lastNoteMs)} ms) depois do fim do áudio`);
  return errs;
}
