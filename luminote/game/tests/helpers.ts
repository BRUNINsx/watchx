import type { ChartFile, ChartNoteDef, GameEvent, LaneCount } from "../src/core/types";

/** Build a chart at 120 BPM (500 ms per beat) with offset 0 unless overridden. */
export function makeChart(notes: ChartNoteDef[], over: Partial<ChartFile> = {}): ChartFile {
  return {
    format: "luminote-chart",
    version: 1,
    songId: "test-song",
    difficulty: "normal",
    level: 5,
    lanes: 4 as LaneCount,
    author: "tests",
    timing: { offsetMs: 0, bpms: [{ beat: 0, bpm: 120 }] },
    notes,
    ...over,
  };
}

/** Copy pooled events into plain objects. */
export function collect(drain: (fn: (e: GameEvent) => void) => void): GameEvent[] {
  const out: GameEvent[] = [];
  drain((e) => out.push({ ...e }));
  return out;
}
