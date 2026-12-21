import { describe, expect, it } from "vitest";
import {
  ChartError,
  DEFAULT_WINDOWS,
  HitErrorStats,
  ScoreKeeper,
  ScrollMap,
  TAIL_WINDOWS,
  TimingMap,
  approachMs,
  buildResult,
  computeRank,
  computeStars,
  emptyCounts,
  isTooEarly,
  judgeOffset,
  judgeTailRelease,
  leadInBeforeAudio,
  noteProgress,
  parseChart,
  rateChart,
  scoreFormula,
  serializeChart,
  validateChart,
  validateSongMeta,
} from "../src/core";
import type { ChartFile, ChartNoteDef } from "../src/core/types";
import { makeChart } from "./helpers";

describe("TimingMap", () => {
  it("constant BPM", () => {
    const tm = new TimingMap({ offsetMs: 100, bpms: [{ beat: 0, bpm: 120 }] });
    expect(tm.beatToMs(0)).toBe(100);
    expect(tm.beatToMs(4)).toBe(2100);
    expect(tm.msToBeat(2100)).toBe(4);
    expect(tm.beatToMs(-1)).toBe(-400);
    expect(tm.bpmAt(-5000)).toBe(120);
  });

  it("BPM changes (sorted or not) and round trips", () => {
    // 120 BPM for 8 beats (4000 ms), then 60 BPM for 4 beats (4000 ms), then 240 BPM.
    const tm = new TimingMap({
      offsetMs: 50,
      bpms: [
        { beat: 12, bpm: 240 },
        { beat: 0, bpm: 120 },
        { beat: 8, bpm: 60 },
      ],
    });
    expect(tm.segments).toBe(3);
    expect(tm.beatToMs(8)).toBe(4050);
    expect(tm.beatToMs(10)).toBe(6050);
    expect(tm.beatToMs(12)).toBe(8050);
    expect(tm.beatToMs(14)).toBe(8550);
    expect(tm.bpmAt(4049)).toBe(120);
    expect(tm.bpmAt(4050)).toBe(60);
    expect(tm.bpmAt(9000)).toBe(240);
    expect(tm.bpmAtBeat(11.9)).toBe(60);
    for (const b of [-2, 0, 0.5, 3.25, 7.999, 8, 9.5, 12, 30.125]) {
      expect(tm.msToBeat(tm.beatToMs(b))).toBeCloseTo(b, 9);
    }
    expect(tm.bpmRange()).toEqual({ min: 60, max: 240 });
  });

  it("first point not at beat 0 extrapolates backwards", () => {
    const tm = new TimingMap({ offsetMs: 0, bpms: [{ beat: 4, bpm: 60 }] });
    expect(tm.beatToMs(4)).toBe(4000);
    expect(tm.beatToMs(0)).toBe(0);
  });
});

describe("chart validate / parse / serialize", () => {
  const notes: ChartNoteDef[] = [
    { beat: 2, lane: 1, type: "tap" },
    { beat: 1, lane: 0, type: "alt", shape: "hexagon" },
    { beat: 1, lane: 3, type: "big" },
    { beat: 3, lane: 2, type: "hold", endBeat: 5 },
    { beat: 3.5, lane: 0, type: "small" },
  ];

  it("accepts a valid chart and parses to sorted ms with stable ids", () => {
    const def = makeChart(notes, { timing: { offsetMs: 200, bpms: [{ beat: 0, bpm: 120 }] } });
    expect(validateChart(def)).toEqual([]);
    const p = parseChart(def);
    expect(p.notes.map((n) => [n.timeMs, n.lane, n.type])).toEqual([
      [700, 0, "alt"],
      [700, 3, "big"],
      [1200, 1, "tap"],
      [1700, 2, "hold"],
      [1950, 0, "small"],
    ]);
    expect(p.notes.map((n) => n.id)).toEqual([0, 1, 2, 3, 4]);
    expect(p.notes[3]!.endTimeMs).toBe(2700);
    expect(p.notes[0]!.shape).toBe("hexagon");
    expect(p.judgementCount).toBe(6);
    expect(p.firstNoteMs).toBe(700);
    expect(p.lastNoteMs).toBe(2700);
    expect(p.lanes).toBe(4);
  });

  it("serialize is stable, one note per line, and round-trips", () => {
    const def = makeChart(notes, {
      speedMultiplier: 1.25,
      speedChanges: [{ beat: 8, multiplier: 0.5 }],
      timing: { offsetMs: -0, bpms: [{ beat: 16, bpm: 90 }, { beat: 0, bpm: 120 }] },
    });
    const text = serializeChart(def);
    const lines = text.split("\n");
    expect(lines.filter((l) => l.includes('"beat"') && l.includes('"lane"')).length).toBe(notes.length);
    expect(text.indexOf('"format"')).toBeLessThan(text.indexOf('"songId"'));
    expect(text.indexOf('"timing"')).toBeLessThan(text.indexOf('"notes"'));
    const back = JSON.parse(text) as ChartFile;
    expect(validateChart(back)).toEqual([]);
    expect(serializeChart(back)).toBe(text); // idempotent
    const a = parseChart(def);
    const b = parseChart(back);
    expect(b.notes).toEqual(a.notes);
    expect(back.timing.bpms[0]).toEqual({ beat: 0, bpm: 120 });
    expect(back.speedMultiplier).toBe(1.25);
    expect(back.notes[0]).toEqual({ beat: 1, lane: 0, type: "alt", shape: "hexagon" });
  });

  it("reports schema errors", () => {
    expect(validateChart(null)).toHaveLength(1);
    const bad = makeChart([{ beat: 1, lane: 4, type: "tap" }], {
      lanes: 5 as never,
      level: 30,
      difficulty: "insane" as never,
      format: "x" as never,
    });
    const errs = validateChart(bad);
    expect(errs.some((e) => e.startsWith("format"))).toBe(true);
    expect(errs.some((e) => e.startsWith("lanes"))).toBe(true);
    expect(errs.some((e) => e.startsWith("level"))).toBe(true);
    expect(errs.some((e) => e.startsWith("difficulty"))).toBe(true);
  });

  it("checks lanes, hold endBeat, BPM at beat 0, level range", () => {
    const errs = validateChart(
      makeChart(
        [
          { beat: 1, lane: 4, type: "tap" },
          { beat: 2, lane: 0, type: "hold" },
          { beat: 3, lane: 1, type: "hold", endBeat: 3 },
          { beat: 4, lane: 2, type: "tap", endBeat: 5 },
          { beat: 5, lane: 1.5, type: "tap" },
          { beat: 6, lane: 0, type: "spin" as never },
        ],
        { timing: { offsetMs: 0, bpms: [{ beat: 1, bpm: 120 }] }, difficulty: "easy", level: 12 },
      ),
    );
    const has = (prefix: string) => errs.some((e) => e.startsWith(prefix));
    expect(has("notes[0].lane")).toBe(true);
    expect(has("notes[1].endBeat")).toBe(true);
    expect(has("notes[2].endBeat")).toBe(true);
    expect(has("notes[3].endBeat")).toBe(true);
    expect(has("notes[4].lane")).toBe(true);
    expect(has("notes[5].type")).toBe(true);
    expect(has("timing.bpms")).toBe(true);
    expect(has("level")).toBe(true);
  });

  it("rejects overlapping notes and notes inside a hold on the same lane", () => {
    const errs = validateChart(
      makeChart([
        { beat: 1, lane: 0, type: "tap" },
        { beat: 1, lane: 0, type: "alt" }, // same lane, same time
        { beat: 2, lane: 1, type: "hold", endBeat: 4 },
        { beat: 3, lane: 1, type: "tap" }, // inside hold
        { beat: 4, lane: 1, type: "tap" }, // at hold end (inclusive)
        { beat: 3, lane: 2, type: "tap" }, // other lane: fine
        { beat: 4.25, lane: 1, type: "tap" }, // after hold: fine
      ]),
    );
    expect(errs.filter((e) => e.includes("sobrepõe"))).toHaveLength(1);
    expect(errs.filter((e) => e.includes("dentro do hold"))).toHaveLength(2);
    expect(errs.some((e) => e.startsWith("notes[5]") || e.startsWith("notes[6]"))).toBe(false);
  });

  it("rejects notes before the audio starts and empty charts", () => {
    expect(validateChart(makeChart([{ beat: 0, lane: 0, type: "tap" }], { timing: { offsetMs: -10, bpms: [{ beat: 0, bpm: 120 }] } })).length).toBe(1);
    expect(validateChart(makeChart([]))).toContain("notes: o chart não tem notas");
  });

  it("parseChart throws ChartError unless validate:false", () => {
    const def = makeChart([{ beat: 1, lane: 9, type: "tap" }]);
    expect(() => parseChart(def)).toThrow(ChartError);
    try {
      parseChart(def);
    } catch (e) {
      expect((e as ChartError).errors.length).toBeGreaterThan(0);
    }
    expect(parseChart(makeChart([{ beat: 1, lane: 0, type: "tap" }, { beat: 1, lane: 0, type: "tap" }]), { validate: false }).notes).toHaveLength(2);
  });

  it("validateSongMeta", () => {
    const meta = {
      format: "luminote-song",
      version: 1,
      id: "test-song",
      title: "T",
      artist: "A",
      genre: "jpop",
      category: "official",
      bpm: 120,
      offsetMs: 0,
      durationMs: 60000,
      audio: "audio.ogg",
      cover: "cover.webp",
      preview: { startMs: 10000, durationMs: 15000 },
      scene: "neon-city",
      palette: { primary: "#fff", secondary: "#000", accent: "#f0f" },
      license: { type: "original", holder: "x", terms: "y", verified: true },
      charts: [{ difficulty: "easy", level: 2, lanes: 4, file: "easy.lnchart", noteCount: 10 }],
    };
    expect(validateSongMeta(meta)).toEqual([]);
    expect(validateSongMeta({ ...meta, license: { ...meta.license, verified: false } }).length).toBe(1);
    expect(validateSongMeta({ ...meta, preview: { startMs: 50000, durationMs: 15000 } }).length).toBe(1);
  });
});

describe("judgement windows", () => {
  it("boundaries are inclusive (42/83/108/150)", () => {
    expect(DEFAULT_WINDOWS).toEqual({ perfect: 42, great: 83, good: 108, bad: 150 });
    expect(judgeOffset(0)).toBe("perfect");
    expect(judgeOffset(42)).toBe("perfect");
    expect(judgeOffset(-42)).toBe("perfect");
    expect(judgeOffset(42.001)).toBe("great");
    expect(judgeOffset(83)).toBe("great");
    expect(judgeOffset(-83.5)).toBe("good");
    expect(judgeOffset(108)).toBe("good");
    expect(judgeOffset(108.01)).toBe("bad");
    expect(judgeOffset(150)).toBe("bad");
    expect(judgeOffset(-150)).toBe("bad");
    expect(judgeOffset(150.01)).toBe("miss");
  });

  it("early input beyond 150 ms is ignored", () => {
    expect(isTooEarly(-150)).toBe(false);
    expect(isTooEarly(-150.01)).toBe(true);
    expect(isTooEarly(200)).toBe(false);
  });

  it("tail release windows are 1.5x (63/125/162/225)", () => {
    expect(TAIL_WINDOWS).toEqual({ perfect: 63, great: 125, good: 162, bad: 225 });
    expect(judgeTailRelease(0)).toBe("perfect");
    expect(judgeTailRelease(500)).toBe("perfect"); // after the end
    expect(judgeTailRelease(-63)).toBe("perfect");
    expect(judgeTailRelease(-64)).toBe("great");
    expect(judgeTailRelease(-125)).toBe("great");
    expect(judgeTailRelease(-162)).toBe("good");
    expect(judgeTailRelease(-225)).toBe("bad");
    expect(judgeTailRelease(-225.5)).toBe("miss");
  });
});

describe("scoring", () => {
  it("all Perfect = 1,000,000, 100 %, SSS, 5 stars", () => {
    const k = new ScoreKeeper(10, 12); // two big notes among 10 objects
    for (let i = 0; i < 10; i++) k.apply("perfect", i < 2 ? 2 : 1);
    expect(k.state.score).toBe(1_000_000);
    expect(k.state.accuracy).toBe(100);
    expect(k.state.maxCombo).toBe(10);
    const r = buildResult({ songId: "s", difficulty: "hard", lanes: 4, state: k.state, autoplay: false, speed: 7 });
    expect(r.rank).toBe("SSS");
    expect(r.stars).toBe(5);
    expect(r.fullCombo).toBe(true);
    expect(r.allPerfect).toBe(true);
  });

  it("formula: weights, values and combo share", () => {
    // 4 objects, one big (weight 2): total weight 5.
    const k = new ScoreKeeper(4, 5);
    k.apply("great", 2); // 1.5
    k.apply("good"); // 0.5
    k.apply("miss"); // 0, breaks combo 2
    k.apply("bad"); // 0.25
    const expected = Math.round((900000 * (1.5 + 0.5 + 0 + 0.25)) / 5 + (100000 * 2) / 4);
    expect(k.state.score).toBe(expected);
    expect(k.state.score).toBe(455000);
    expect(k.state.accuracy).toBeCloseTo((100 * (0.75 + 0.5 + 0 + 0.25)) / 4, 10);
    expect(k.state.combo).toBe(0);
    expect(k.state.maxCombo).toBe(2);
    expect(k.state.counts).toEqual({ perfect: 0, great: 1, good: 1, bad: 1, miss: 1 });
    expect(scoreFormula(5, 5, 4, 4)).toBe(1_000_000);
    expect(scoreFormula(0, 0, 0, 0)).toBe(0);
  });

  it("apply returns the broken combo", () => {
    const k = new ScoreKeeper(5);
    expect(k.apply("perfect")).toBe(-1);
    expect(k.apply("great")).toBe(-1);
    expect(k.apply("bad")).toBe(2);
    expect(k.apply("miss")).toBe(-1); // combo already 0
    k.reset();
    expect(k.state).toMatchObject({ score: 0, combo: 0, judged: 0, accuracy: 100 });
  });

  it("rank thresholds", () => {
    expect(computeRank(100)).toBe("SSS");
    expect(computeRank(99.5)).toBe("SSS");
    expect(computeRank(99.49)).toBe("SS");
    expect(computeRank(98)).toBe("SS");
    expect(computeRank(97.99)).toBe("S");
    expect(computeRank(95)).toBe("S");
    expect(computeRank(90)).toBe("A");
    expect(computeRank(89.99)).toBe("B");
    expect(computeRank(80)).toBe("B");
    expect(computeRank(70)).toBe("C");
    expect(computeRank(69.99)).toBe("D");
    expect(computeRank(0)).toBe("D");
  });

  it("stars are cumulative", () => {
    const c = (p: number, g: number, gd: number, b: number, m: number) => ({ perfect: p, great: g, good: gd, bad: b, miss: m });
    expect(computeStars({ accuracy: 60, counts: c(0, 0, 0, 5, 5), total: 10 })).toBe(1);
    expect(computeStars({ accuracy: 91, counts: c(8, 0, 0, 1, 1), total: 10 })).toBe(2);
    expect(computeStars({ accuracy: 96, counts: c(9, 0, 0, 0, 1), total: 10 })).toBe(3);
    expect(computeStars({ accuracy: 97.5, counts: c(9, 1, 0, 0, 0), total: 10 })).toBe(4);
    expect(computeStars({ accuracy: 100, counts: c(10, 0, 0, 0, 0), total: 10 })).toBe(5);
    expect(computeStars({ accuracy: 50, counts: c(0, 0, 10, 0, 0), total: 10 })).toBe(2); // FC with rank D
    expect(computeStars({ accuracy: 100, counts: c(10, 0, 0, 0, 0), total: 10, cleared: false })).toBe(0);
    expect(emptyCounts()).toEqual(c(0, 0, 0, 0, 0));
  });

  it("hit error stats (mean, std, fast/slow, histogram)", () => {
    const h = new HitErrorStats();
    expect(Number.isNaN(h.mean)).toBe(true);
    for (const d of [-10, 10, -50, 50, 0]) h.add(d);
    h.add(NaN);
    expect(h.count).toBe(5);
    expect(h.mean).toBeCloseTo(0, 10);
    expect(h.std).toBeCloseTo(Math.sqrt((100 + 100 + 2500 + 2500) / 5), 10);
    expect(h.fast).toBe(1);
    expect(h.slow).toBe(1);
    expect(h.histogram.reduce((a, b) => a + b, 0)).toBe(5);
    expect(h.unstableRate).toBeCloseTo(h.std * 10, 10);
  });
});

describe("speed", () => {
  it("approachMs curve: 4000 at 1, ~1140 at 7, 400 at 12, clamped", () => {
    expect(approachMs(1)).toBeCloseTo(4000, 6);
    expect(approachMs(12)).toBeCloseTo(400, 6);
    expect(approachMs(7)).toBeGreaterThan(1130);
    expect(approachMs(7)).toBeLessThan(1150);
    expect(approachMs(6)).toBeCloseTo(1404, 0);
    expect(approachMs(0)).toBe(approachMs(1));
    expect(approachMs(50)).toBe(approachMs(12));
    for (let s = 1; s < 12; s += 0.5) expect(approachMs(s + 0.5)).toBeLessThan(approachMs(s));
  });

  it("note progress and lead-in", () => {
    expect(noteProgress(1000, 1000, 800)).toBe(1);
    expect(noteProgress(1800, 1000, 800)).toBe(0);
    expect(leadInBeforeAudio(500, approachMs(7))).toBe(1500); // 2000 min
    expect(leadInBeforeAudio(500, approachMs(1))).toBeCloseTo(4000, 6); // 4000+500-500
    expect(leadInBeforeAudio(10000, approachMs(1))).toBe(0);
  });

  it("ScrollMap integrates visual speed changes", () => {
    const tm = new TimingMap({ offsetMs: 0, bpms: [{ beat: 0, bpm: 120 }] });
    const id = new ScrollMap(tm);
    expect(id.identity).toBe(true);
    expect(id.position(1234)).toBe(1234);
    // half speed from beat 4 (2000 ms), double speed from beat 8 (4000 ms)
    const sm = new ScrollMap(tm, [
      { beat: 8, multiplier: 2 },
      { beat: 4, multiplier: 0.5 },
    ]);
    expect(sm.position(1000)).toBe(1000);
    expect(sm.position(3000)).toBe(2500);
    expect(sm.position(5000)).toBe(5000);
    for (const ms of [-100, 1000, 2500, 4000, 7777]) expect(sm.msAt(sm.position(ms))).toBeCloseTo(ms, 9);
    expect(sm.multiplierAt(3000)).toBe(0.5);
    expect(sm.position(4000)).toBe(3000);
    expect(sm.noteProgress(4000, 3000, 1000)).toBe(0.5);
  });
});

describe("rating", () => {
  function stream(nps: number, seconds: number, lanes: 4 | 6 = 4): ChartFile {
    const notes: ChartNoteDef[] = [];
    const beatsPerNote = 2 / nps; // 120 BPM = 2 beats/s
    let lane = 0;
    for (let b = 4; b < 4 + seconds * 2; b += beatsPerNote) {
      notes.push({ beat: b, lane, type: "tap" });
      lane = (lane + 1) % lanes;
    }
    return makeChart(notes, { lanes });
  }

  it("is monotonic with density and higher on 6 lanes", () => {
    let prev = -1;
    for (const nps of [1, 2, 3, 4, 6, 8, 10]) {
      const r = rateChart(parseChart(stream(nps, 60)));
      expect(r).toBeGreaterThan(prev);
      prev = r;
    }
    expect(rateChart(parseChart(stream(4, 60, 6)))).toBeGreaterThan(rateChart(parseChart(stream(4, 60, 4))));
    const easy = rateChart(parseChart(stream(1.5, 60)));
    expect(easy).toBeGreaterThan(1);
    expect(easy).toBeLessThan(2.5);
    expect(rateChart(parseChart(stream(10, 60, 6)))).toBeGreaterThan(9);
  });
});
