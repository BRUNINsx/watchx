import { describe, expect, it } from "vitest";
import {
  analyzeAudio,
  analyzeAudioAsync,
  beatTimes,
  chartNps,
  checkPlayRules,
  foldBpm,
  generateCharts,
  generateChartsAsync,
  gridFromTaps,
  MAX_SIMUL,
  NPS_BANDS,
  suggestPreview,
  type Analysis,
  type GeneratedChart,
} from "../src/app/autochart";
import { parseChart, serializeChart, validateChart, validateSongMeta, checkChartAgainstSong } from "../src/core/chart";
import { DIFFICULTIES, type SongMeta } from "../src/core/types";
import { drumTrack } from "./synth-audio";

/** Node built-ins without @types/node (the project has no Node typings). */
// eslint-disable-next-line @typescript-eslint/no-explicit-any
const nodeImport = (m: string): Promise<any> => import(/* @vite-ignore */ m);

const CASES = [
  { bpm: 90, offsetMs: 420, sampleRate: 44100 },
  { bpm: 120, offsetMs: 300, sampleRate: 22050 },
  { bpm: 128, offsetMs: 0, sampleRate: 16000 },
  { bpm: 150, offsetMs: 1210, sampleRate: 48000 },
  { bpm: 174, offsetMs: 90, sampleRate: 22050 },
];

/** Distance (ms) of t to the nearest multiple of `period` from `origin`. */
function gridDist(t: number, origin: number, period: number): number {
  const k = Math.round((t - origin) / period);
  return Math.abs(t - (origin + k * period));
}

const cache = new Map<string, Analysis>();
function analysed(bpm: number, offsetMs: number, sampleRate: number, extra: Partial<Parameters<typeof drumTrack>[0]> = {}): Analysis {
  const key = JSON.stringify([bpm, offsetMs, sampleRate, extra]);
  let a = cache.get(key);
  if (!a) {
    const { samples, sampleRate: sr } = drumTrack({ bpm, offsetMs, sampleRate, seconds: 48, pads: true, ...extra });
    a = analyzeAudio(samples, sr);
    cache.set(key, a);
  }
  return a;
}

describe("autochart: tempo", () => {
  for (const c of CASES) {
    it(`finds ${c.bpm} BPM and the beat phase (${c.sampleRate} Hz, offset ${c.offsetMs} ms)`, () => {
      const a = analysed(c.bpm, c.offsetMs, c.sampleRate);
      expect(Math.abs(a.tempo.bpm - c.bpm)).toBeLessThan(0.05);
      const spb = 60000 / c.bpm;
      // kick on beats 1 and 3 → the downbeat is right up to a half bar
      expect(gridDist(a.tempo.offsetMs, c.offsetMs, 2 * spb)).toBeLessThan(8);
      expect(a.tempo.offsetMs).toBeGreaterThanOrEqual(0);
      expect(a.tempo.offsetMs).toBeLessThan(4 * spb);
      expect(a.tempo.confidence).toBeGreaterThan(0.5);
      expect(Math.abs(a.durationMs - 48000)).toBeLessThan(5);
    });
  }

  it("onsets land on the drum hits", () => {
    const a = analysed(120, 300, 22050);
    const errs = a.onsets.t.map((t) => gridDist(t, 300, 250)); // 8th-note grid
    errs.sort((x, y) => x - y);
    expect(errs[Math.floor(errs.length / 2)]!).toBeLessThan(6);
    expect(a.onsets.t.length).toBeGreaterThan(150);
  });

  it("folds tempi into 85–175 BPM", () => {
    expect(foldBpm(60)).toBe(120);
    expect(foldBpm(200)).toBe(100);
    expect(foldBpm(174)).toBe(174);
    expect(foldBpm(86)).toBe(86);
  });
});

describe("autochart: charts", () => {
  const charts = new Map<string, GeneratedChart[]>();
  const gen = (bpm: number, offsetMs: number, sr: number, extra = {}): GeneratedChart[] => {
    const key = JSON.stringify([bpm, offsetMs, sr, extra]);
    let c = charts.get(key);
    if (!c) {
      const a = analysed(bpm, offsetMs, sr, extra);
      c = generateCharts(a, { bpm: a.tempo.bpm, offsetMs: a.tempo.offsetMs }, { songId: "minha-teste" });
      charts.set(key, c);
    }
    return c;
  };

  for (const c of CASES) {
    it(`${c.bpm} BPM: 5 valid charts, notes on the grid, density grows`, () => {
      const out = gen(c.bpm, c.offsetMs, c.sampleRate);
      expect(out.map((g) => g.chart.difficulty)).toEqual([...DIFFICULTIES]);
      const spb = 60000 / c.bpm;
      let prevNps = 0;
      for (const g of out) {
        const ch = g.chart;
        expect(validateChart(ch)).toEqual([]);
        expect(checkPlayRules(ch)).toEqual([]);
        expect(g.ref.noteCount).toBe(ch.notes.length);
        expect(g.ref.lanes).toBe(ch.lanes);
        const parsed = parseChart(ch);
        // every note on the 1/24-beat grid of the chart and on the real music grid (16ths)
        for (const n of parsed.notes) {
          expect(Math.abs(n.beat * 24 - Math.round(n.beat * 24))).toBeLessThan(1e-6);
          expect(gridDist(n.timeMs, c.offsetMs, spb / 4)).toBeLessThan(6);
          expect(n.timeMs).toBeGreaterThanOrEqual(1500);
        }
        expect(g.nps).toBeGreaterThan(prevNps);
        prevNps = g.nps;
        expect(g.ref.stars).toBeGreaterThan(0);
      }
      // stars grow with the difficulty too
      for (let i = 1; i < out.length; i++) expect(out[i]!.ref.stars!).toBeGreaterThan(out[i - 1]!.ref.stars!);
    });
  }

  it("lanes: easy–hard 4K, expert 4K, master 6K by default; options switch them", () => {
    const a = analysed(128, 0, 16000);
    const def = gen(128, 0, 16000);
    expect(def.map((g) => g.chart.lanes)).toEqual([4, 4, 4, 4, 6]);
    const alt = generateCharts(a, { bpm: a.tempo.bpm, offsetMs: a.tempo.offsetMs }, { songId: "x", lanesExpert: 6, lanesMaster: 4, difficulties: ["expert", "master"] });
    expect(alt.map((g) => g.chart.lanes)).toEqual([6, 4]);
    for (const g of alt) expect(checkPlayRules(g.chart)).toEqual([]);
  });

  it("ergonomics: simultaneous notes ≤ 2 (3 only master 6K), no same-lane repeat < 120 ms", () => {
    for (const c of CASES) {
      for (const g of gen(c.bpm, c.offsetMs, c.sampleRate)) {
        const p = parseChart(g.chart);
        const cap = g.chart.difficulty === "master" && g.chart.lanes === 6 ? 3 : g.chart.difficulty === "easy" ? 1 : 2;
        expect(cap).toBeLessThanOrEqual(MAX_SIMUL[g.chart.difficulty]);
        const last: number[] = new Array(g.chart.lanes).fill(-1e9);
        for (let i = 0; i < p.notes.length; i++) {
          const n = p.notes[i]!;
          expect(n.timeMs - last[n.lane]!).toBeGreaterThanOrEqual(120 - 1e-6);
          last[n.lane] = n.endTimeMs ?? n.timeMs;
          let together = 0;
          for (const m of p.notes) if (Math.abs(m.timeMs - n.timeMs) <= 2 || (m.endTimeMs !== undefined && m.timeMs < n.timeMs && m.endTimeMs >= n.timeMs - 2)) together++;
          expect(together).toBeLessThanOrEqual(cap);
        }
      }
    }
  });

  it("note variety: holds on sustained tones, big notes on the drop, alt/small notes", () => {
    const out = gen(140, 120, 22050, { buildUpBars: 8, hats: 16 });
    const types = new Set(out.flatMap((g) => g.chart.notes.map((n) => n.type)));
    for (const t of ["tap", "alt", "hold", "big", "small"]) expect(types.has(t as never), t).toBe(true);
    const normal = out.find((g) => g.chart.difficulty === "normal")!;
    const big = normal.chart.notes.filter((n) => n.type === "big");
    expect(big.length).toBeGreaterThan(0);
    // the first big note is at the drop (bar 8 → beat 32), not in the build-up
    expect(Math.min(...big.map((n) => n.beat))).toBeGreaterThanOrEqual(31.9);
  });

  it("is deterministic", () => {
    const { samples, sampleRate } = drumTrack({ bpm: 132, offsetMs: 250, seconds: 30, pads: true, hats: 16 });
    const a1 = analyzeAudio(samples, sampleRate);
    const a2 = analyzeAudio(samples.slice(), sampleRate);
    expect(JSON.stringify(a1)).toBe(JSON.stringify(a2));
    const g1 = generateCharts(a1, { bpm: a1.tempo.bpm, offsetMs: a1.tempo.offsetMs }, { songId: "d" });
    const g2 = generateCharts(JSON.parse(JSON.stringify(a2)) as Analysis, { bpm: a2.tempo.bpm, offsetMs: a2.tempo.offsetMs }, { songId: "d" });
    expect(g1.map((g) => serializeChart(g.chart))).toEqual(g2.map((g) => serializeChart(g.chart)));
  });

  it("async variants give the same result and can be cancelled", async () => {
    const { samples, sampleRate } = drumTrack({ bpm: 110, offsetMs: 100, seconds: 20, pads: true });
    const progress: number[] = [];
    const a = await analyzeAudioAsync(samples, sampleRate, { sliceMs: 1, onProgress: (p) => progress.push(p) });
    expect(JSON.stringify(a)).toBe(JSON.stringify(analyzeAudio(samples, sampleRate)));
    expect(progress.length).toBeGreaterThan(2);
    expect(progress[progress.length - 1]).toBe(1);
    const grid = { bpm: a.tempo.bpm, offsetMs: a.tempo.offsetMs };
    const g = await generateChartsAsync(a, grid, { songId: "z" }, { sliceMs: 1 });
    expect(g.map((x) => serializeChart(x.chart))).toEqual(generateCharts(a, grid, { songId: "z" }).map((x) => serializeChart(x.chart)));
    const ac = new AbortController();
    ac.abort();
    await expect(analyzeAudioAsync(samples, sampleRate, { signal: ac.signal, sliceMs: 0 })).rejects.toThrow(/cancelada/);
  });

  it("a user-adjusted grid (half tempo, shifted offset) still produces valid charts", () => {
    const a = analysed(120, 300, 22050);
    for (const grid of [{ bpm: 60, offsetMs: 300 }, { bpm: 120, offsetMs: -200 }, { bpm: 121, offsetMs: 310 }]) {
      for (const g of generateCharts(a, grid, { songId: "adj" })) {
        expect(validateChart(g.chart)).toEqual([]);
        expect(checkPlayRules(g.chart)).toEqual([]);
        expect(g.chart.timing.offsetMs).toBeGreaterThanOrEqual(0);
      }
    }
  });

  it("silence gives a clear error", () => {
    const a = analyzeAudio(new Float32Array(22050 * 10), 22050);
    expect(() => generateCharts(a, { bpm: a.tempo.bpm, offsetMs: a.tempo.offsetMs }, { songId: "s" })).toThrow(/ritmo/);
  });

  it("passes tools/charts/validate.mjs like an official song", async () => {
    const { execFileSync } = await nodeImport("node:child_process");
    const { mkdirSync, mkdtempSync, rmSync, writeFileSync } = await nodeImport("node:fs");
    const { tmpdir } = await nodeImport("node:os");
    const { join } = await nodeImport("node:path");
    const { fileURLToPath } = await nodeImport("node:url");
    const execPath = (globalThis as unknown as { process: { execPath: string } }).process.execPath;
    const bpm = 140;
    const a = analysed(bpm, 120, 22050, { buildUpBars: 4, hats: 16 });
    const out = generateCharts(a, { bpm: a.tempo.bpm, offsetMs: a.tempo.offsetMs }, { songId: "minha-validacao" });
    for (const g of out) expect(g.warnings).toEqual([]);
    for (const g of out) {
      const [lo, hi] = NPS_BANDS[g.chart.difficulty];
      expect(chartNps(g.chart)).toBeGreaterThanOrEqual(lo);
      expect(chartNps(g.chart)).toBeLessThanOrEqual(hi);
    }
    const meta: SongMeta = {
      format: "luminote-song",
      version: 1,
      id: "minha-validacao",
      title: "Validação",
      artist: "Teste",
      genre: "edm",
      category: "official", // the standalone validator only knows official/community
      bpm: a.tempo.bpm,
      offsetMs: out[0]!.chart.timing.offsetMs,
      durationMs: a.durationMs,
      audio: "audio.ogg",
      cover: "cover.webp",
      preview: suggestPreview(a),
      scene: "neon-city",
      palette: { primary: "#ffffff", secondary: "#000000", accent: "#ff0000" },
      license: { type: "personal", holder: "Arquivo pessoal do usuário", terms: "Uso pessoal neste aparelho.", verified: true },
      charts: out.map((g) => g.ref),
    };
    expect(validateSongMeta(meta)).toEqual([]);
    for (const g of out) expect(checkChartAgainstSong(meta, g.ref, parseChart(g.chart))).toEqual([]);
    const dir = mkdtempSync(join(tmpdir(), "notex-autochart-"));
    try {
      const song = join(dir, meta.id);
      mkdirSync(song);
      writeFileSync(join(dir, "index.json"), JSON.stringify({ format: "luminote-catalog", version: 1, songs: [meta.id] }));
      writeFileSync(join(song, "song.json"), JSON.stringify(meta));
      writeFileSync(join(song, "audio.ogg"), "x");
      writeFileSync(join(song, "cover.webp"), "x");
      for (const g of out) writeFileSync(join(song, g.ref.file), serializeChart(g.chart));
      const res = execFileSync(execPath, [fileURLToPath(new URL("../../tools/charts/validate.mjs", import.meta.url)), dir], { encoding: "utf8" }) as string;
      expect(res).toMatch(/OK: 5 charts válidos/);
    } finally {
      rmSync(dir, { recursive: true, force: true });
    }
  });
});

describe("autochart: helpers", () => {
  it("beatTimes lists the beats of a grid", () => {
    expect(beatTimes({ bpm: 120, offsetMs: 100 }, 0, 1600)).toEqual([100, 600, 1100, 1600]);
  });

  it("gridFromTaps: steady taps set BPM and phase; few taps only shift the phase", () => {
    const taps = Array.from({ length: 10 }, (_, i) => 1000 + i * (60000 / 125) + (i % 2 ? 6 : -6));
    const g = gridFromTaps(taps, { bpm: 120, offsetMs: 0 });
    expect(Math.abs(g.bpm - 125)).toBeLessThan(0.5);
    expect(gridDist(1000, g.offsetMs, 60000 / g.bpm)).toBeLessThan(8);
    const g2 = gridFromTaps([2030, 2530, 3030, 3530], { bpm: 120, offsetMs: 0 });
    expect(g2.bpm).toBe(120);
    expect(gridDist(g2.offsetMs, 30, 500)).toBeLessThan(1);
  });

  it("suggestPreview picks the loud part, inside the song", () => {
    const a = analysed(140, 120, 22050, { buildUpBars: 8, hats: 16 });
    const p = suggestPreview(a);
    expect(p.startMs).toBeGreaterThan(8 * 4 * (60000 / 140) - 3000);
    expect(p.startMs + p.durationMs).toBeLessThanOrEqual(a.durationMs);
  });
});
