#!/usr/bin/env node
// NoteX chart validator (standalone, no dependencies).
//
//   node tools/charts/validate.mjs [songsDir]      (default: game/public/songs, then
//                                                 game/public/songs-personal when it exists)
//
// A folder named "songs-personal" is the player's personal pack (git-ignored, never shipped publicly):
// its songs must use category "personal" with the personal license and may carry bigger audio files
// (full-length songs). The official folder keeps refusing "personal".
//
// Checks index.json, every song.json and every chart it references:
//  - schema (mirrors game/src/core/chart.ts: validateChart / validateSongMeta / checkChartAgainstSong)
//  - lanes, holds (endBeat > beat, nothing inside a hold on its lane), same-lane overlaps
//  - simultaneity limit per difficulty (notes starting together + holds still held)
//  - jack limit: same-lane repeats closer than 1/8 beat (normal/hard; all difficulties here)
//  - nothing in the first 1.5 s, density (average notes/s) inside the difficulty band
//  - level / speedMultiplier conventions, noteCount and stars vs song.json
// Prints a stats table and exits with code 1 on any error.
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const defaultDirs = [path.join(here, "../../game/public/songs"), path.join(here, "../../game/public/songs-personal")];
const dirs = process.argv[2] ? [path.resolve(process.argv[2])] : defaultDirs.filter((d, i) => i === 0 || fs.existsSync(path.join(d, "index.json")));
let songsDir = dirs[0];
let personal = false;
const PERSONAL_AUDIO_MAX = 8 * 1024 * 1024;

const DIFFS = ["easy", "normal", "hard", "expert", "master"];
const TYPES = ["tap", "alt", "small", "big", "hold"];
const SHAPES = ["circle", "square", "diamond", "hexagon", "bar"];
const LEVEL_RANGES = { easy: [1, 6], normal: [2, 9], hard: [4, 12], expert: [6, 14], master: [8, 15] };
// project conventions (stricter than the engine)
const LEVEL_TARGET = { easy: [2, 3], normal: [5, 6], hard: [8, 9], expert: [11, 12], master: [13, 14] };
const SPEED = { easy: 0.9, normal: 1.0, hard: 1.05, expert: 1.1, master: 1.15 };
const NPS = { easy: [1.0, 1.5], normal: [2.0, 2.8], hard: [3.5, 4.5], expert: [5.0, 6.5], master: [7.0, 9.0] };
// personal pack: notes only on real attacks of the player's own songs, so a sparse song may sit below the
// official floor (upper bounds unchanged; the builder still aims at the official floor when the audio allows)
const PERSONAL_NPS_MIN = { hard: 3.0, expert: 3.8, master: 4.5 };
const PERSONAL_EASY_MIN = 0.6;
const MAX_SIMUL = { easy: 1, normal: 2, hard: 2, expert: 3, master: 3 };
const JACK_BEATS = 0.5; // no same-lane repeat faster than an 8th note
const FIRST_MS = 1500;
const GENRES = ["anime-op", "anime-ed", "jpop", "vocaloid", "pop", "pop-br", "rock", "electronic", "edm", "instrumental", "orchestral"];

const errors = [];
const warnings = [];
const err = (m) => errors.push(m);
const isNum = (v) => typeof v === "number" && Number.isFinite(v);
const isObj = (v) => typeof v === "object" && v !== null && !Array.isArray(v);

function readJson(p, label) {
  try {
    return JSON.parse(fs.readFileSync(p, "utf8"));
  } catch (e) {
    err(`${label}: não foi possível ler (${e.message})`);
    return undefined;
  }
}

function timing(chart) {
  // ms = offsetMs + Σ(beats in each segment × 60000 / bpm); before the first point → first bpm.
  const pts = [...chart.timing.bpms].sort((a, b) => a.beat - b.beat);
  return (beat) => {
    let ms = chart.timing.offsetMs;
    if (beat <= pts[0].beat) return ms + ((beat - 0) * 60000) / pts[0].bpm;
    ms += (pts[0].beat * 60000) / pts[0].bpm;
    for (let i = 0; i < pts.length; i++) {
      const end = i + 1 < pts.length ? pts[i + 1].beat : Infinity;
      ms += ((Math.min(beat, end) - pts[i].beat) * 60000) / pts[i].bpm;
      if (beat <= end) break;
    }
    return ms;
  };
}

function validateChartSchema(c, p) {
  if (!isObj(c)) return err(`${p}: objeto JSON esperado`);
  if (c.format !== "luminote-chart") err(`${p}.format: esperado "luminote-chart"`);
  if (c.version !== 1) err(`${p}.version: esperado 1`);
  if (typeof c.songId !== "string" || !c.songId) err(`${p}.songId: texto obrigatório`);
  if (!DIFFS.includes(c.difficulty)) err(`${p}.difficulty: inválida`);
  if (!Number.isInteger(c.level) || c.level < 1 || c.level > 15) err(`${p}.level: inteiro 1–15`);
  else if (DIFFS.includes(c.difficulty)) {
    const [lo, hi] = LEVEL_RANGES[c.difficulty];
    if (c.level < lo || c.level > hi) err(`${p}.level: ${c.level} fora de ${lo}–${hi} (${c.difficulty})`);
    const [tlo, thi] = LEVEL_TARGET[c.difficulty];
    if (c.level < tlo || c.level > thi) err(`${p}.level: ${c.level} fora da convenção ${tlo}–${thi}`);
  }
  if (c.lanes !== 4 && c.lanes !== 6) err(`${p}.lanes: 4 ou 6`);
  if (typeof c.author !== "string") err(`${p}.author: texto obrigatório`);
  if (c.speedMultiplier !== undefined && (!isNum(c.speedMultiplier) || c.speedMultiplier < 0.25 || c.speedMultiplier > 4))
    err(`${p}.speedMultiplier: 0,25–4`);
  if (DIFFS.includes(c.difficulty) && c.speedMultiplier !== SPEED[c.difficulty])
    err(`${p}.speedMultiplier: esperado ${SPEED[c.difficulty]} para ${c.difficulty}`);
  if (!isObj(c.timing) || !isNum(c.timing.offsetMs) || !Array.isArray(c.timing.bpms) || !c.timing.bpms.length)
    return err(`${p}.timing: { offsetMs, bpms[] } obrigatório`);
  const beats = new Set();
  c.timing.bpms.forEach((b, i) => {
    if (!isObj(b) || !isNum(b.beat) || !isNum(b.bpm) || b.bpm < 10 || b.bpm > 1000) err(`${p}.timing.bpms[${i}]: inválido`);
    else if (beats.has(b.beat)) err(`${p}.timing.bpms[${i}]: beat repetido`);
    else beats.add(b.beat);
  });
  if (!beats.has(0)) err(`${p}.timing.bpms: precisa de um ponto no beat 0`);
  if (!Array.isArray(c.notes) || c.notes.length === 0) return err(`${p}.notes: pelo menos uma nota`);
  if (c.notes.length > 20000) err(`${p}.notes: no máximo 20 000`);
  c.notes.forEach((n, i) => {
    const q = `${p}.notes[${i}]`;
    if (!isObj(n)) return err(`${q}: objeto esperado`);
    if (!isNum(n.beat)) err(`${q}.beat: número`);
    if (!Number.isInteger(n.lane) || n.lane < 0 || n.lane >= c.lanes) err(`${q}.lane: inteiro 0–${c.lanes - 1}`);
    if (!TYPES.includes(n.type)) err(`${q}.type: inválido`);
    if (n.type === "hold") {
      if (!isNum(n.endBeat) || !(n.endBeat > n.beat)) err(`${q}.endBeat: obrigatório e > beat no hold`);
    } else if (n.endBeat !== undefined) err(`${q}.endBeat: só hold tem endBeat`);
    if (n.shape !== undefined && !SHAPES.includes(n.shape)) err(`${q}.shape: inválido`);
  });
}

function playRules(c, p, toMs, bpm) {
  const notes = c.notes
    .map((n) => ({ ...n, t: toMs(n.beat), e: n.type === "hold" ? toMs(n.endBeat) : undefined }))
    .sort((a, b) => a.t - b.t || a.lane - b.lane);
  const jackMs = (JACK_BEATS * 60000) / bpm;
  const lastOnLane = new Array(c.lanes).fill(-Infinity);
  const holdEnd = new Array(c.lanes).fill(-Infinity);
  let jacks = 0;
  let maxSimul = 0;
  for (let i = 0; i < notes.length; i++) {
    const n = notes[i];
    const q = `${p} beat ${n.beat} lane ${n.lane}`;
    if (n.t < 0) err(`${q}: antes do início do áudio`);
    if (n.t < FIRST_MS) err(`${q}: nota nos primeiros 1,5 s (${n.t.toFixed(0)} ms)`);
    if (n.t <= holdEnd[n.lane] + 1e-6) err(`${q}: dentro de um hold na mesma faixa`);
    if (n.t - lastOnLane[n.lane] < 1) err(`${q}: sobreposição na mesma faixa`);
    else if (n.t - lastOnLane[n.lane] < jackMs - 0.5) {
      jacks++;
      err(`${q}: repetição na mesma faixa mais rápida que 1/8 (${(n.t - lastOnLane[n.lane]).toFixed(0)} ms)`);
    }
    lastOnLane[n.lane] = n.e ?? n.t;
    if (n.e !== undefined) holdEnd[n.lane] = n.e;
    // simultaneous: notes starting within 2 ms + holds held over this instant
    let starting = 0;
    for (let k = i; k < notes.length && notes[k].t - n.t <= 2; k++) starting++;
    let held = 0;
    for (let l = 0; l < c.lanes; l++) if (l !== n.lane && holdEnd[l] >= n.t - 2 && !(notes[i].e !== undefined && l === n.lane)) held++;
    // holds that started at this same instant are already counted in `starting`
    let sameInstantHolds = 0;
    for (let k = i; k < notes.length && notes[k].t - n.t <= 2; k++) if (notes[k].e !== undefined && notes[k].lane !== n.lane) sameInstantHolds++;
    for (let k = i - 1; k >= 0 && n.t - notes[k].t <= 2; k--) if (notes[k].e !== undefined) sameInstantHolds++;
    const simul = starting + held - sameInstantHolds;
    maxSimul = Math.max(maxSimul, simul);
    if (simul > MAX_SIMUL[c.difficulty]) err(`${q}: ${simul} notas simultâneas (máx. ${MAX_SIMUL[c.difficulty]})`);
  }
  return { notes, jacks, maxSimul };
}

// port of game/src/core/rating.ts
function rate(notes, lanes) {
  const n = notes.length;
  if (!n) return 0;
  const w = (x) => (x.type === "hold" ? 1.5 : 1);
  let total = 0;
  for (const x of notes) total += w(x);
  const last = Math.max(...notes.map((x) => x.e ?? x.t));
  const durationMs = Math.max(last - notes[0].t, 1000);
  const avgNps = total / (durationMs / 1000);
  const winMs = Math.min(4000, durationMs);
  let peak = 0, sum = 0, j = 0;
  for (let i = 0; i < n; i++) {
    while (j < n && notes[j].t < notes[i].t + winMs) sum += w(notes[j++]);
    if (sum > peak) peak = sum;
    sum -= w(notes[i]);
  }
  const peakNps = peak / (winMs / 1000);
  let rows = 0, switches = 0, chordNotes = 0, prevMask = -1;
  for (let i = 0; i < n; ) {
    let k = i, mask = 0;
    while (k < n && notes[k].t - notes[i].t <= 2) mask |= 1 << notes[k++].lane;
    if (k - i > 1) chordNotes += k - i;
    if (prevMask >= 0 && mask !== prevMask) switches++;
    prevMask = mask;
    rows++;
    i = k;
  }
  const holds = notes.filter((x) => x.type === "hold").length;
  const lastOn = new Array(lanes).fill(-Infinity);
  let jacks = 0;
  for (const x of notes) {
    if (x.t - lastOn[x.lane] < 180) jacks++;
    lastOn[x.lane] = x.e ?? x.t;
  }
  const density = 0.6 * peakNps + 0.4 * avgNps;
  const pattern = 1 + 0.15 * (rows > 1 ? switches / (rows - 1) : 0) + 0.25 * (chordNotes / n) + 0.15 * (holds / n) + 0.4 * (jacks / n);
  return Math.round(0.9 * density * pattern * (1 + 0.08 * (lanes - 4)) * 10) / 10;
}

function validateSong(id) {
  const dir = path.join(songsDir, id);
  const meta = readJson(path.join(dir, "song.json"), `${id}/song.json`);
  if (!meta) return [];
  const p = `${id}/song.json`;
  if (meta.format !== "luminote-song" || meta.version !== 1) err(`${p}: format/version`);
  if (meta.id !== id) err(`${p}.id: "${meta.id}" ≠ pasta "${id}"`);
  for (const k of ["title", "artist", "audio", "cover", "scene"]) if (typeof meta[k] !== "string" || !meta[k].trim()) err(`${p}.${k}: texto obrigatório`);
  if (!GENRES.includes(meta.genre)) err(`${p}.genre: inválido`);
  if (personal) {
    if (meta.category !== "personal") err(`${p}.category: o pacote pessoal usa "personal"`);
    if (meta.license?.type !== "personal") err(`${p}.license.type: esperado "personal"`);
  } else if (meta.category !== "official" && meta.category !== "community") err(`${p}.category`);
  if (!isNum(meta.bpm) || meta.bpm <= 0) err(`${p}.bpm`);
  if (!isNum(meta.offsetMs)) err(`${p}.offsetMs`);
  if (!isNum(meta.durationMs) || meta.durationMs <= 0) err(`${p}.durationMs`);
  if (!isObj(meta.preview) || meta.preview.startMs + meta.preview.durationMs > meta.durationMs + 1) err(`${p}.preview: fora do áudio`);
  if (!isObj(meta.palette) || ["primary", "secondary", "accent"].some((k) => typeof meta.palette[k] !== "string")) err(`${p}.palette`);
  if (!isObj(meta.license) || meta.license.verified !== true || typeof meta.license.holder !== "string" || typeof meta.license.terms !== "string")
    err(`${p}.license: incompleta ou não verificada`);
  if (meta.cover !== "cover.webp") err(`${p}.cover: esperado "cover.webp"`);
  const audio = path.join(dir, meta.audio ?? "");
  if (!fs.existsSync(audio)) err(`${p}: áudio ${meta.audio} não encontrado`);
  else if (fs.statSync(audio).size > (personal ? PERSONAL_AUDIO_MAX : 3.5 * 1024 * 1024)) err(`${p}: áudio grande demais`);
  if (!fs.existsSync(path.join(dir, "cover.webp"))) warnings.push(`${id}: cover.webp ainda não existe (outro agente)`);
  const rows = [];
  const seen = new Set();
  for (const ref of meta.charts ?? []) {
    const cp = `${id}/${ref.file}`;
    if (seen.has(ref.difficulty)) err(`${p}: dificuldade ${ref.difficulty} repetida`);
    seen.add(ref.difficulty);
    const c = readJson(path.join(dir, ref.file), cp);
    if (!c) continue;
    const before = errors.length;
    validateChartSchema(c, cp);
    if (errors.length > before) continue;
    const bpm = c.timing.bpms.find((b) => b.beat === 0).bpm;
    const toMs = timing(c);
    const { notes, maxSimul } = playRules(c, cp, toMs, bpm);
    if (c.songId !== meta.id) err(`${cp}: songId ≠ ${meta.id}`);
    if (c.difficulty !== ref.difficulty) err(`${cp}: difficulty ≠ song.json`);
    if (c.lanes !== ref.lanes) err(`${cp}: lanes ≠ song.json`);
    if (c.level !== ref.level) err(`${cp}: level ≠ song.json`);
    if (Math.abs(c.timing.offsetMs - meta.offsetMs) > 0.5) err(`${cp}: offsetMs ≠ song.json`);
    if (c.notes.length !== ref.noteCount) err(`${cp}: noteCount ${ref.noteCount} ≠ ${c.notes.length}`);
    const lastMs = Math.max(...notes.map((x) => x.e ?? x.t));
    if (lastMs > meta.durationMs) err(`${cp}: última nota depois do fim do áudio`);
    const stars = rate(notes, c.lanes);
    if (ref.stars !== undefined && Math.abs(ref.stars - stars) >= 0.05) err(`${cp}: stars ${ref.stars} ≠ calculado ${stars}`);
    const dur = (lastMs - notes[0].t) / 1000;
    const nps = notes.length / dur;
    const [lo0, hi] = NPS[c.difficulty];
    // personal pack: every song keeps at least its easy chart (the player wants all their songs playable),
    // so a very sparse song's easy may sit below the easy floor, never below PERSONAL_EASY_MIN
    const lo = personal ? (c.difficulty === "easy" ? PERSONAL_EASY_MIN : (PERSONAL_NPS_MIN[c.difficulty] ?? lo0)) : lo0;
    if (nps < lo || nps > hi) err(`${cp}: densidade ${nps.toFixed(2)} notas/s fora de ${lo}–${hi}`);
    const types = Object.fromEntries(TYPES.map((t) => [t, 0]));
    for (const x of c.notes) types[x.type]++;
    const laneUse = new Array(c.lanes).fill(0);
    for (const x of c.notes) laneUse[x.lane]++;
    let peak = 0;
    for (let i = 0, j = 0; i < notes.length; i++) {
      while (j < notes.length && notes[j].t < notes[i].t + 4000) j++;
      peak = Math.max(peak, (j - i) / 4);
    }
    rows.push({ song: id, diff: c.difficulty, lanes: c.lanes, lvl: c.level, notes: c.notes.length, nps: nps.toFixed(2), peak: peak.toFixed(2),
      stars: stars.toFixed(1), simul: maxSimul, tap: types.tap, alt: types.alt, small: types.small, big: types.big, hold: types.hold,
      lanesUse: laneUse.map((u) => Math.round((100 * u) / c.notes.length)).join("/") });
  }
  return rows;
}

let table = [];
for (const dir of dirs) {
  songsDir = dir;
  personal = path.basename(dir) === "songs-personal";
  const index = readJson(path.join(songsDir, "index.json"), `${path.basename(dir)}/index.json`);
  if (!index) continue;
  if (index.format !== "luminote-catalog" || index.version !== 1) err("index.json: format/version");
  if (!Array.isArray(index.songs)) err("index.json.songs: lista obrigatória");
  const mm = index.menuMusic;
  if (mm) {
    if (!fs.existsSync(path.join(songsDir, mm.file))) err(`index.json.menuMusic.file: ${mm.file} não encontrado`);
    if (!isNum(mm.bpm) || !isNum(mm.offsetMs)) err("index.json.menuMusic: bpm/offsetMs");
    if (mm.loopStartMs !== undefined && !(mm.loopEndMs > mm.loopStartMs)) err("index.json.menuMusic: loopEndMs > loopStartMs");
  }
  for (const id of index.songs ?? []) table = table.concat(validateSong(id));
}

const cols = ["song", "diff", "lanes", "lvl", "notes", "nps", "peak", "stars", "simul", "tap", "alt", "small", "big", "hold", "lanesUse"];
const width = cols.map((c) => Math.max(c.length, ...table.map((r) => String(r[c]).length)));
const line = (vals) => vals.map((v, i) => String(v).padEnd(width[i])).join("  ");
console.log(line(cols));
console.log(line(width.map((w) => "-".repeat(w))));
for (const r of table) console.log(line(cols.map((c) => r[c])));
for (const w of warnings) console.log(`aviso: ${w}`);
if (errors.length) {
  console.log(`\n${errors.length} erro(s):`);
  for (const e of errors.slice(0, 60)) console.log(`  - ${e}`);
  if (errors.length > 60) console.log(`  (+${errors.length - 60})`);
  process.exit(1);
}
console.log(`\nOK: ${table.length} charts válidos.`);
