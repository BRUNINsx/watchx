import { describe, expect, it } from "vitest";
import { parseChart, serializeChart, validateChart } from "../src/core";
import { encodeWav, Peaks } from "../src/editor/audio-utils";
import { estimateBpm, TapTempo } from "../src/editor/bpm";
import { blankChart, chartStats, ChartDoc, cleanBeat, onGrid, snapBeat, snapMs, stepBeat } from "../src/editor/model";

const SR = 22050;

/** Click track: short decaying noise bursts on every beat, optional off-beat hats and leading silence. */
function clickTrack(bpm: number, seconds: number, opts: { offsetSec?: number; hats?: boolean; seed?: number } = {}): Float32Array {
  const n = Math.floor(seconds * SR);
  const out = new Float32Array(n);
  let s = opts.seed ?? 12345;
  const rnd = (): number => {
    s = (s * 1103515245 + 12345) & 0x7fffffff;
    return s / 0x7fffffff - 0.5;
  };
  const period = 60 / bpm;
  const off = opts.offsetSec ?? 0;
  const burst = (t: number, amp: number, len: number): void => {
    const i0 = Math.round(t * SR);
    for (let i = 0; i < len && i0 + i < n; i++) {
      if (i0 + i < 0) continue;
      const env = Math.exp(-i / (len / 6));
      out[i0 + i]! += amp * env * (0.6 * Math.sin((2 * Math.PI * 900 * i) / SR) + rnd());
    }
  };
  for (let k = 0; off + k * period < seconds; k++) {
    burst(off + k * period, k % 4 === 0 ? 0.9 : 0.6, Math.round(SR * 0.03));
    if (opts.hats) burst(off + (k + 0.5) * period, 0.18, Math.round(SR * 0.012));
  }
  // light noise floor
  for (let i = 0; i < n; i++) out[i]! += rnd() * 0.004;
  return out;
}

describe("editor: BPM estimate", () => {
  for (const bpm of [90, 128, 150, 174]) {
    it(`click track at ${bpm} BPM → ±1`, () => {
      const est = estimateBpm(clickTrack(bpm, 30), SR);
      expect(est).not.toBeNull();
      expect(Math.abs(est!.bpm - bpm)).toBeLessThanOrEqual(1);
      expect(est!.confidence).toBeGreaterThan(0.3);
    });
  }

  it("handles off-beat hats and a leading offset (phase)", () => {
    const est = estimateBpm(clickTrack(128, 30, { offsetSec: 0.37, hats: true }), SR);
    expect(est).not.toBeNull();
    expect(Math.abs(est!.bpm - 128)).toBeLessThanOrEqual(1);
    const period = 60000 / 128;
    const phase = ((est!.offsetMs % period) + period) % period;
    const d = Math.min(Math.abs(phase - 370), period - Math.abs(phase - 370));
    expect(d).toBeLessThan(20);
  });

  it("returns null for silence", () => {
    expect(estimateBpm(new Float32Array(SR * 10), SR)).toBeNull();
  });

  it("tap tempo converges and resets after a pause", () => {
    const t = new TapTempo();
    let bpm: number | null = null;
    for (let i = 0; i < 8; i++) bpm = t.tap(1000 + i * 500 + (i % 2 ? 6 : -6));
    expect(bpm).not.toBeNull();
    expect(Math.abs(bpm! - 120)).toBeLessThan(2);
    t.tap(1000 + 8 * 500 + 5000);
    expect(t.count).toBe(1);
  });
});

describe("editor: snapping", () => {
  it("snaps to binary and triplet grids", () => {
    expect(snapBeat(1.13, 4)).toBe(1.25);
    expect(snapBeat(1.1, 1)).toBe(1);
    expect(snapBeat(0.3, 3)).toBe(cleanBeat(1 / 3));
    expect(snapBeat(2.9, 6)).toBe(cleanBeat(17 / 6));
    expect(snapBeat(7.07, 8)).toBe(7.125);
    expect(onGrid(cleanBeat(2 / 3), 3)).toBe(true);
    expect(onGrid(0.5, 3)).toBe(false);
  });

  it("steps to the next/previous grid line", () => {
    expect(stepBeat(1, 4, 1)).toBe(1.25);
    expect(stepBeat(1.1, 4, 1)).toBe(1.25);
    expect(stepBeat(1.1, 4, -1)).toBe(1);
    expect(stepBeat(1, 4, -1)).toBe(0.75);
    expect(stepBeat(cleanBeat(1 / 3), 3, 1)).toBe(cleanBeat(2 / 3));
  });

  it("snaps song ms through the timing map (offset + bpm)", () => {
    const doc = new ChartDoc(blankChart("s", 120, 1000));
    expect(snapMs(1000 + 260, doc.timing, 2)).toBe(0.5);
    expect(snapMs(1000 + 1490, doc.timing, 4)).toBe(3);
    expect(doc.timing.beatToMs(snapMs(1830, doc.timing, 4))).toBeCloseTo(1875, 6);
  });
});

describe("editor: document + undo/redo", () => {
  it("adds, replaces conflicts, removes, undoes and redoes", () => {
    const doc = new ChartDoc(blankChart("s", 120, 0));
    expect(doc.addNote({ beat: 1, lane: 0, type: "tap" })).toBe(true);
    expect(doc.addNote({ beat: 2, lane: 1, type: "hold", endBeat: 4 })).toBe(true);
    // a tap inside the hold replaces it
    expect(doc.addNote({ beat: 3, lane: 1, type: "big" })).toBe(true);
    expect(doc.notes.map((n) => n.type)).toEqual(["tap", "big"]);
    doc.undo();
    expect(doc.notes.map((n) => n.type)).toEqual(["tap", "hold"]);
    doc.redo();
    expect(doc.notes.map((n) => n.type)).toEqual(["tap", "big"]);
    doc.undo();
    doc.undo();
    doc.undo();
    expect(doc.notes).toHaveLength(0);
    expect(doc.history.canUndo).toBe(false);
    doc.redo();
    expect(doc.notes).toHaveLength(1);
    // a new edit clears the redo stack
    doc.addNote({ beat: 5, lane: 3, type: "alt" });
    expect(doc.history.canRedo).toBe(false);
  });

  it("rejects invalid notes", () => {
    const doc = new ChartDoc(blankChart("s", 120, 0, 4));
    expect(doc.addNote({ beat: 1, lane: 4, type: "tap" })).toBe(false);
    expect(doc.addNote({ beat: 2, lane: 0, type: "hold", endBeat: 2 })).toBe(false);
    expect(doc.notes).toHaveLength(0);
  });

  it("meta edits are undoable; reducing lanes removes outer notes", () => {
    const doc = new ChartDoc(blankChart("s", 120, 0, 6));
    doc.addNote({ beat: 1, lane: 5, type: "tap" });
    doc.addNote({ beat: 1, lane: 0, type: "tap" });
    doc.setBpm(150);
    expect(doc.bpm).toBe(150);
    doc.setMeta({ lanes: 4 });
    expect(doc.notes).toHaveLength(1);
    doc.undo(); // note removal
    doc.undo(); // lanes
    expect(doc.meta.lanes).toBe(6);
    expect(doc.notes).toHaveLength(2);
    doc.undo();
    expect(doc.bpm).toBe(120);
  });

  it("noteAt finds taps within tolerance and holds over their length", () => {
    const doc = new ChartDoc(blankChart("s", 120, 0));
    doc.addNote({ beat: 4, lane: 2, type: "hold", endBeat: 6 });
    doc.addNote({ beat: 8, lane: 2, type: "tap" });
    expect(doc.noteAt(5, 2, 0.1)?.type).toBe("hold");
    expect(doc.noteAt(8.05, 2, 0.1)?.type).toBe("tap");
    expect(doc.noteAt(7, 2, 0.1)).toBeUndefined();
    expect(doc.noteAt(8, 1, 0.1)).toBeUndefined();
  });
});

describe("editor: chart build", () => {
  it("builds a chart that validates clean and round-trips through serializeChart", () => {
    const doc = new ChartDoc(blankChart("my-song", 128, 250, 6, "hard"));
    doc.setMeta({ author: "Teste", level: 8 });
    const types = ["tap", "alt", "small", "big"] as const;
    for (let i = 0; i < 64; i++) doc.addNote({ beat: 4 + i * 0.5, lane: i % 6, type: types[i % 4]! });
    doc.addNote({ beat: 40, lane: 2, type: "hold", endBeat: 42 });
    doc.addNote({ beat: 41, lane: 3, type: "small" });
    const file = doc.toChartFile();
    expect(validateChart(file)).toEqual([]);
    const parsed = parseChart(JSON.parse(serializeChart(file)));
    expect(parsed.notes).toHaveLength(66);
    expect(parsed.lanes).toBe(6);
    const st = chartStats(file);
    expect(st.errors).toEqual([]);
    expect(st.notes).toBe(66);
    expect(st.holds).toBe(1);
    expect(st.nps).toBeGreaterThan(1);
    expect(st.stars).not.toBeNull();
  });

  it("stats report validation problems", () => {
    const st = chartStats(blankChart("s", 120, 0));
    expect(st.errors.length).toBeGreaterThan(0);
    const doc = new ChartDoc(blankChart("s", 120, 1000));
    doc.addNote({ beat: -4, lane: 0, type: "tap" }); // before the audio starts
    expect(chartStats(doc.toChartFile()).errors.join(" ")).toMatch(/notes\[0\]/);
  });
});

describe("editor: audio utils", () => {
  it("peaks pick the right level and range", () => {
    const sig = new Float32Array(SR);
    sig[SR / 2] = 0.8;
    sig[SR / 2 + 10] = -0.6;
    const p = new Peaks(sig, SR);
    expect(p.levels.length).toBeGreaterThanOrEqual(3);
    const r = p.range(490, 520, 1000, [0, 0]);
    expect(r[1]).toBeCloseTo(0.8, 5);
    expect(r[0]).toBeCloseTo(-0.6, 5);
    expect(p.range(0, 100, 50, [0, 0])).toEqual([0, 0]);
  });

  it("encodes a WAV slice", () => {
    const ch = new Float32Array(1000).map((_, i) => Math.sin(i / 10));
    const wav = encodeWav([ch, ch], 8000, 100, 600);
    expect(wav.byteLength).toBe(44 + 500 * 2 * 2);
    const v = new DataView(wav.buffer);
    expect(String.fromCharCode(wav[0]!, wav[1]!, wav[2]!, wav[3]!)).toBe("RIFF");
    expect(v.getUint16(22, true)).toBe(2);
    expect(v.getUint32(24, true)).toBe(8000);
    expect(v.getInt16(44, true) / 0x7fff).toBeCloseTo(Math.sin(10), 3);
  });
});
