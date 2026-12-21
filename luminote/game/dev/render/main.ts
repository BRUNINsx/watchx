/**
 * Renderer dev harness (not shipped). Query string:
 *  scene=neon-city|cyber-grid|cosmos|aurora-peaks|custom   play=1  lanes=4|6
 *  t=<sec>      song time to start at (fixed-step simulation)
 *  freeze=<sec> stop advancing after this many simulated seconds (screenshots); sets window.__ready
 *  quality=low|medium|high|ultra  scale=0.5..1  particles=off|low|normal|high
 *  dim=0..0.9   hit=glow|solid|dashed|minimal  fx=burst|ring|spark|minimal  cover=0..0.5
 *  bench=<frames>  measure avg frame time (renderer.frame + 1px readPixels sync) → window.__bench
 *  speed=<approachMs>  bpm=<bpm>  energy=0..1  img=<url> (custom scene)
 */
import { createRenderer } from "../../src/render/index";
import type { PlayController, PlayFrame, NoteRenderState, PlayVisualOptions } from "../../src/contracts";
import type { GameEvent, Judgement, Note, NoteType, ParsedChart, ScoreState } from "../../src/core/types";

const q = new URLSearchParams(location.search);
const num = (k: string, d: number) => (q.has(k) ? Number(q.get(k)) : d);
const sceneId = q.get("scene") ?? "aurora-peaks";
const play = q.get("play") === "1";
const lanes = (num("lanes", 4) === 6 ? 6 : 4) as 4 | 6;
const bpm = num("bpm", 128);
const approach = num("speed", 1100);

const canvas = document.getElementById("stage") as HTMLCanvasElement;
const renderer = createRenderer(canvas);
renderer.setQuality({
  quality: (q.get("quality") as "high") ?? "high",
  renderScale: num("scale", 0.75),
  particles: (q.get("particles") as "normal") ?? "normal",
  reduceEffects: q.get("reduce") === "1",
  reduceFlashing: q.get("noflash") === "1",
});
renderer.setScene(sceneId, { fadeMs: 0, customImageUrl: q.get("img") ?? undefined });
renderer.setDim(num("dim", play ? 0.25 : 0));

// ---------------------------------------------------------------- fake chart
const msPerBeat = 60000 / bpm;
const notes: Note[] = [];
function add(beat: number, lane: number, type: NoteType, endBeat?: number) {
  notes.push({ id: 0, lane, type, beat, endBeat, timeMs: beat * msPerBeat, endTimeMs: endBeat !== undefined ? endBeat * msPerBeat : undefined });
}
for (let bar = 0; bar < 64; bar++) {
  const b = bar * 4;
  const L = lanes;
  add(b, bar % L, "big");
  add(b + 1, (bar + 1) % L, "tap");
  add(b + 1.5, (bar + 2) % L, "alt");
  add(b + 2, (bar + 3) % L, "hold", b + 3.5);
  add(b + 2.5, bar % L, "small");
  add(b + 2.75, (bar + 1) % L, "small");
  add(b + 3, (bar + 2 + (L === 6 ? 2 : 0)) % L, "tap");
  if (L === 6) {
    add(b + 0.5, (bar + 4) % L, "alt");
    add(b + 1, (bar + 5) % L, "hold", b + 2.5);
    add(b + 3.5, (bar + 5) % L, "tap");
  }
}
notes.sort((a, b) => a.timeMs - b.timeMs || a.lane - b.lane);
notes.forEach((n, i) => (n.id = i));
const chart = { def: {} as never, notes, lanes, judgementCount: notes.length, firstNoteMs: 0, lastNoteMs: 1e9 } as ParsedChart;

const states: NoteRenderState[] = notes.map(() => ({ status: "pending", holdProgressMs: 0, missed: false }));
const JUDGE_CYCLE: Judgement[] = ["perfect", "perfect", "great", "perfect", "good", "perfect", "great", "bad", "perfect", "miss"];
const lanesDown = new Array<boolean>(lanes).fill(false);
const downUntil = new Array<number>(lanes).fill(-1);
const score: ScoreState = { score: 0, accuracy: 100, combo: 0, maxCombo: 0, counts: { perfect: 0, great: 0, good: 0, bad: 0, miss: 0 }, judged: 0, total: notes.length };
const frame: PlayFrame = { visualMs: 0, approachMs: approach, beat: 0, bpm, lanesDown, score, progress: 0 };
const listeners: ((e: GameEvent) => void)[] = [];
let songMs = num("t", 6) * 1000;
let cursor = 0;

const ctrl: PlayController = {
  chart,
  clock: { nowMs: () => songMs, perfToSongMs: () => songMs, playing: true, rate: 1 },
  start: async () => {},
  pause() {},
  resume() {},
  restart: async () => {},
  dispose() {},
  paused: false,
  attachInput() {},
  tick() {
    frame.visualMs = songMs;
    frame.beat = songMs / msPerBeat;
    for (let i = 0; i < notes.length; i++) {
      const n = notes[i];
      const st = states[i];
      if (st.status === "done") continue;
      if (n.timeMs > songMs) break;
      const j = JUDGE_CYCLE[n.id % JUDGE_CYCLE.length];
      if (st.status === "pending") {
        if (j === "miss") {
          if (songMs - n.timeMs > 150) {
            st.status = "done";
            st.missed = true;
            emit({ kind: "judge", noteId: n.id, lane: n.lane, noteType: n.type, judgement: "miss", deltaMs: NaN, tail: false, combo: 0, songTimeMs: songMs });
            emit({ kind: "comboBreak", previousCombo: 10, songTimeMs: songMs });
          }
          continue;
        }
        emit({ kind: "judge", noteId: n.id, lane: n.lane, noteType: n.type, judgement: j, deltaMs: 0, tail: false, combo: 1, songTimeMs: songMs });
        lanesDown[n.lane] = true;
        downUntil[n.lane] = songMs + 90;
        if (n.type === "hold") {
          st.status = "holding";
          emit({ kind: "holdStart", noteId: n.id, lane: n.lane, songTimeMs: songMs });
        } else st.status = "done";
      }
      if (st.status === "holding") {
        st.holdProgressMs = songMs;
        lanesDown[n.lane] = true;
        downUntil[n.lane] = songMs + 60;
        if (songMs >= (n.endTimeMs ?? 0)) {
          st.status = "done";
          emit({ kind: "judge", noteId: n.id, lane: n.lane, noteType: n.type, judgement: "perfect", deltaMs: 0, tail: true, combo: 1, songTimeMs: songMs });
          emit({ kind: "holdEnd", noteId: n.id, lane: n.lane, songTimeMs: songMs, completed: true });
        }
      }
    }
    for (let l = 0; l < lanes; l++) if (songMs > downUntil[l]) lanesDown[l] = false;
    return frame;
  },
  forEachVisibleNote(fn) {
    while (cursor < notes.length && (notes[cursor].endTimeMs ?? notes[cursor].timeMs) < songMs - 600) cursor++;
    for (let i = cursor; i < notes.length; i++) {
      const n = notes[i];
      if (n.timeMs > songMs + approach) break;
      const st = states[i];
      if (st.status === "done" && !st.missed) continue;
      if (st.missed && n.timeMs < songMs - 400) continue;
      fn(n, st);
    }
  },
  onEvent(fn) {
    listeners.push(fn);
    return () => {};
  },
  onFinish() {
    return () => {};
  },
};
function emit(e: GameEvent) {
  for (const l of listeners) l(e);
}

const opts: PlayVisualOptions = {
  shapes: { tap: "circle", alt: "square", small: "circle", big: "circle", hold: (q.get("holdshape") as "bar") ?? "circle" },
  colors: { tap: "#3CF2FF", alt: "#FF4FA3", small: "#EAF6FF", big: "#FFC46B", hold: "#3CF2FF" },
  hitEffect: (q.get("fx") as "burst") ?? "burst",
  hitLine: (q.get("hit") as "glow") ?? "glow",
  noteScale: num("notescale", 1),
  laneCover: num("cover", 0),
  intensity: 1,
};
if (q.has("shapes")) {
  const s = q.get("shapes")!.split(",") as ("circle" | "square" | "diamond" | "hexagon" | "bar")[];
  (["tap", "alt", "small", "big", "hold"] as NoteType[]).forEach((t, i) => s[i] && (opts.shapes[t] = s[i]));
}
if (play) {
  renderer.beginPlay(ctrl, opts);
  ctrl.onEvent((e) => renderer.effect(e));
}

// ---------------------------------------------------------------- loop
const freeze = q.has("freeze") ? num("freeze", 1) * 1000 : -1;
const bench = num("bench", 0);
let simMs = 0;
let last = performance.now();
let sceneTime = num("st", 0);
const gl = canvas.getContext("webgl2")!;
const samples: number[] = [];
const px1 = new Uint8Array(4);
const w = window as unknown as Record<string, unknown>;
w.__renderer = renderer;

function loop(now: number) {
  const real = now - last;
  last = now;
  // fixed step when freezing/benching keeps screenshots deterministic
  let dt = freeze >= 0 || bench ? 1000 / 60 : Math.min(real, 100);
  if (freeze >= 0 && simMs >= freeze) dt = 0;
  simMs += dt;
  songMs += dt;
  sceneTime += dt / 1000;
  if (play) renderer.setPlayFrame(ctrl.tick());
  const beat = songMs / msPerBeat;
  const t0 = performance.now();
  renderer.frame(dt, {
    timeSec: sceneTime,
    beat: play ? undefined : beat,
    bpm: play ? undefined : bpm,
    energy: num("energy", 0.55 + 0.35 * Math.max(0, Math.sin(sceneTime * 0.7))),
    intensity: 1,
    parallax: [Math.sin(sceneTime * 0.21) * 0.4, Math.cos(sceneTime * 0.17) * 0.3],
    flash: 0,
  });
  if (bench) {
    gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, px1); // forces a GPU sync
    samples.push(performance.now() - t0);
    if (samples.length === bench + 10) {
      const s = samples.slice(10);
      w.__bench = { avg: s.reduce((a, b) => a + b, 0) / s.length, min: Math.min(...s), stats: renderer.stats(), w: canvas.width, h: canvas.height };
      return;
    }
  }
  if (freeze >= 0 && simMs >= freeze) w.__ready = true;
  requestAnimationFrame(loop);
}
requestAnimationFrame(loop);

// keyboard helpers in a real browser
addEventListener("keydown", (e) => {
  const ids = ["aurora-peaks", "neon-city", "cyber-grid", "cosmos"];
  const i = Number(e.key) - 1;
  if (ids[i]) renderer.setScene(ids[i], { fadeMs: 1200 });
});
