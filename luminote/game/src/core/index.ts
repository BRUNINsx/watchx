// STUB (lead) — Agent 2 replaces this with the real core exports (see docs/ARCHITECTURE.md §9).
import type { ChartFile, ParsedChart, Note } from "./types";

export function parseChart(def: ChartFile): ParsedChart {
  const bpm = def.timing.bpms[0]?.bpm ?? 120;
  const msPerBeat = 60000 / bpm;
  const notes: Note[] = def.notes
    .map((n, i) => ({
      id: i,
      lane: n.lane,
      type: n.type,
      shape: n.shape,
      beat: n.beat,
      endBeat: n.endBeat,
      timeMs: def.timing.offsetMs + n.beat * msPerBeat,
      endTimeMs: n.endBeat != null ? def.timing.offsetMs + n.endBeat * msPerBeat : undefined,
    }))
    .sort((a, b) => a.timeMs - b.timeMs || a.lane - b.lane)
    .map((n, i) => ({ ...n, id: i }));
  return {
    def,
    notes,
    lanes: def.lanes,
    judgementCount: notes.reduce((c, n) => c + (n.type === "hold" ? 2 : 1), 0),
    firstNoteMs: notes[0]?.timeMs ?? 0,
    lastNoteMs: notes.reduce((m, n) => Math.max(m, n.endTimeMs ?? n.timeMs), 0),
  };
}

export function approachMs(speed: number): number {
  const s = Math.min(12, Math.max(1, speed));
  return 10000 / (s + 1.5);
}
