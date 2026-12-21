import { describe, expect, it } from "vitest";
import { GameSession, buildResult, parseChart } from "../src/core";
import type { ChartNoteDef, GameEvent } from "../src/core/types";
import { collect, makeChart } from "./helpers";

// 120 BPM, offset 0 → beat b is at b*500 ms.
function session(notes: ChartNoteDef[], opts: ConstructorParameters<typeof GameSession>[1] = {}) {
  return new GameSession(parseChart(makeChart(notes)), opts);
}
const judges = (ev: GameEvent[]) =>
  ev.filter((e): e is Extract<GameEvent, { kind: "judge" }> => e.kind === "judge").map((e) => [e.noteId, e.judgement, e.tail] as const);

describe("GameSession — taps", () => {
  it("judges by offset and ignores presses more than 150 ms early", () => {
    const s = session([
      { beat: 2, lane: 0, type: "tap" }, // 1000
      { beat: 4, lane: 0, type: "tap" }, // 2000
    ]);
    expect(s.press(0, 849)).toBe(-1); // 151 early → ignored
    let ev = collect((f) => s.drainEvents(f));
    expect(ev).toEqual([{ kind: "emptyTap", lane: 0, songTimeMs: 849 }]);
    expect(s.score.judged).toBe(0);
    expect(s.press(0, 850)).toBe(0); // exactly 150 early → Bad
    ev = collect((f) => s.drainEvents(f));
    expect(judges(ev)).toEqual([[0, "bad", false]]);
    expect(s.press(0, 2042)).toBe(1); // 42 late → Perfect
    ev = collect((f) => s.drainEvents(f));
    expect(ev[0]).toMatchObject({ kind: "judge", noteId: 1, judgement: "perfect", deltaMs: 42, combo: 1 });
    expect(s.isComplete()).toBe(true);
  });

  it("press on an empty lane does not break combo", () => {
    const s = session([
      { beat: 2, lane: 0, type: "tap" },
      { beat: 3, lane: 1, type: "tap" },
    ]);
    s.press(0, 1000);
    s.press(2, 1100); // nothing on lane 2
    s.press(1, 1500);
    expect(s.score.combo).toBe(2);
    expect(collect((f) => s.drainEvents(f)).some((e) => e.kind === "comboBreak")).toBe(false);
  });

  it("chords: each lane judged independently", () => {
    const s = session([
      { beat: 2, lane: 0, type: "tap" },
      { beat: 2, lane: 1, type: "tap" },
      { beat: 2, lane: 3, type: "big" },
    ]);
    expect(s.press(1, 1010)).toBe(1);
    expect(s.press(0, 990)).toBe(0);
    expect(s.press(3, 1060)).toBe(2);
    expect(judges(collect((f) => s.drainEvents(f)))).toEqual([
      [1, "perfect", false],
      [0, "perfect", false],
      [2, "great", false],
    ]);
    expect(s.score.maxCombo).toBe(3);
  });

  it("late notes become Miss in update() (after the input grace) and break combo", () => {
    const s = session([
      { beat: 1, lane: 0, type: "tap" }, // 500
      { beat: 2, lane: 1, type: "tap" }, // 1000
    ]);
    s.press(0, 500);
    s.update(1150); // 150 late: still hittable
    s.update(1199); // within grace
    expect(s.score.judged).toBe(1);
    s.update(1201); // 150 + 50 grace passed
    const ev = collect((f) => s.drainEvents(f));
    expect(ev[1]).toMatchObject({ kind: "judge", noteId: 1, judgement: "miss", tail: false, songTimeMs: 1150 });
    expect(Number.isNaN((ev[1] as { deltaMs: number }).deltaMs)).toBe(true);
    expect(ev[2]).toEqual({ kind: "comboBreak", previousCombo: 1, songTimeMs: 1150 });
    expect(s.score.combo).toBe(0);
  });

  it("a press within the grace still hits a late note (exact timestamp wins)", () => {
    const s = session([{ beat: 2, lane: 0, type: "tap" }]);
    s.update(1180); // frame ran before the input event was delivered
    expect(s.press(0, 1149)).toBe(0); // input timestamp 149 ms late → Bad, not Miss
    expect(s.score.counts.bad).toBe(1);
  });

  it("Bad breaks combo, Good keeps it", () => {
    const s = session([
      { beat: 1, lane: 0, type: "tap" },
      { beat: 2, lane: 0, type: "tap" },
      { beat: 3, lane: 0, type: "tap" },
    ]);
    s.press(0, 500);
    s.press(0, 1100); // +100 Good
    expect(s.score.combo).toBe(2);
    s.press(0, 1640); // +140 Bad
    expect(s.score.combo).toBe(0);
    const ev = collect((f) => s.drainEvents(f));
    expect(ev.filter((e) => e.kind === "comboBreak")).toEqual([{ kind: "comboBreak", previousCombo: 2, songTimeMs: 1640 }]);
  });
});

describe("GameSession — anti note-lock (smallest |error| wins)", () => {
  it("a press between two close notes judges the nearer one", () => {
    // Jack on lane 0: 1000 and 1100 ms.
    const s = session([
      { beat: 2, lane: 0, type: "tap" },
      { beat: 2.2, lane: 0, type: "tap" },
    ]);
    // Press at 1080: |Δ| 80 to the first, 20 to the second → second (Perfect).
    // First is only 80 ms late (inside Good) → stays pending.
    expect(s.press(0, 1080)).toBe(1);
    let ev = collect((f) => s.drainEvents(f));
    expect(judges(ev)).toEqual([[1, "perfect", false]]);
    expect(s.states[0]!.status).toBe("pending");
    // Next press at 1090 takes the remaining older note (Δ 90 → Good).
    expect(s.press(0, 1090)).toBe(0);
    ev = collect((f) => s.drainEvents(f));
    expect(judges(ev)).toEqual([[0, "good", false]]);
  });

  it("older notes past the Good window become Miss at that press", () => {
    // Stream on lane 0 every 125 ms: 1000, 1125, 1250.
    const s = session([
      { beat: 2, lane: 0, type: "tap" },
      { beat: 2.25, lane: 0, type: "tap" },
      { beat: 2.5, lane: 0, type: "tap" },
    ]);
    // Player skipped the first note and presses at 1120: Δ to #0 = +120 (> Good 108) → Miss; #1 → Perfect.
    expect(s.press(0, 1120)).toBe(1);
    const ev = collect((f) => s.drainEvents(f));
    expect(judges(ev)).toEqual([
      [0, "miss", false],
      [1, "perfect", false],
    ]);
    expect(ev[0]).toMatchObject({ songTimeMs: 1120 });
    expect(s.states[0]).toMatchObject({ status: "done", missed: true });
  });

  it("the oldest note is still chosen when it is the closest (ties → older)", () => {
    const s = session([
      { beat: 2, lane: 0, type: "tap" }, // 1000
      { beat: 2.2, lane: 0, type: "tap" }, // 1100
    ]);
    expect(s.press(0, 1050)).toBe(0); // equal distance → older
    expect(s.press(0, 1010)).toBe(1); // remaining one, Δ −90 → Good
    expect(s.score.counts).toMatchObject({ perfect: 0, great: 1, good: 1 });
  });

  it("a press with no candidate misses notes already past Bad", () => {
    const s = session([
      { beat: 2, lane: 0, type: "tap" }, // 1000
      { beat: 4, lane: 0, type: "tap" }, // 2000
    ]);
    expect(s.press(0, 1500)).toBe(-1); // #0 is 500 late, #1 500 early
    const ev = collect((f) => s.drainEvents(f));
    expect(ev.map((e) => e.kind)).toEqual(["judge", "emptyTap"]);
    expect(judges(ev)).toEqual([[0, "miss", false]]);
  });
});

describe("GameSession — holds", () => {
  // Hold on lane 2 from 1000 to 2000 ms.
  const hold: ChartNoteDef[] = [{ beat: 2, lane: 2, type: "hold", endBeat: 4 }];

  it("head on press, auto Perfect when held to the end", () => {
    const s = session(hold);
    expect(s.press(2, 1010)).toBe(0);
    expect(s.states[0]!.status).toBe("holding");
    expect(s.heldNote(2)).toBe(0);
    s.update(1500);
    expect(s.states[0]!.holdProgressMs).toBe(1500);
    s.update(2016);
    const ev = collect((f) => s.drainEvents(f));
    expect(ev.map((e) => e.kind)).toEqual(["judge", "holdStart", "judge", "holdEnd"]);
    expect(ev[2]).toMatchObject({ judgement: "perfect", tail: true, deltaMs: 0, songTimeMs: 2000, combo: 2 });
    expect(ev[3]).toMatchObject({ completed: true, songTimeMs: 2000 });
    expect(s.states[0]).toMatchObject({ status: "done", missed: false, holdProgressMs: 2000 });
    expect(s.isComplete()).toBe(true);
    // releasing afterwards does nothing
    s.release(2, 2100);
    expect(s.pendingEvents).toBe(0);
  });

  it("release after the end is Perfect", () => {
    const s = session(hold);
    s.press(2, 1000);
    s.release(2, 2080); // update has not run yet
    const ev = collect((f) => s.drainEvents(f));
    expect(ev[2]).toMatchObject({ judgement: "perfect", tail: true, deltaMs: 0 });
  });

  it("tail release uses 1.5x windows (63/125/162/225)", () => {
    const cases: [number, string][] = [
      [2000 - 63, "perfect"],
      [2000 - 100, "great"],
      [2000 - 125, "great"],
      [2000 - 150, "good"],
      [2000 - 162, "good"],
      [2000 - 200, "bad"],
      [2000 - 225, "bad"],
      [2000 - 226, "miss"],
    ];
    for (const [t, j] of cases) {
      const s = session(hold);
      s.press(2, 1000);
      s.update(t - 1);
      s.release(2, t);
      const ev = collect((f) => s.drainEvents(f));
      const tail = ev.find((e) => e.kind === "judge" && e.tail);
      expect(tail, `release at ${t}`).toMatchObject({ judgement: j, deltaMs: t - 2000 });
      const end = ev.find((e) => e.kind === "holdEnd");
      expect(end).toMatchObject({ completed: j !== "miss" });
    }
  });

  it("early release (> 225 ms) is Miss, breaks combo and keeps the bar as missed", () => {
    const s = session(hold);
    s.press(2, 1000);
    s.update(1400);
    s.release(2, 1500);
    const ev = collect((f) => s.drainEvents(f));
    expect(ev.map((e) => e.kind)).toEqual(["judge", "holdStart", "judge", "comboBreak", "holdEnd"]);
    expect(ev[2]).toMatchObject({ judgement: "miss", tail: true });
    expect(s.states[0]).toMatchObject({ status: "done", missed: true, holdProgressMs: 1500 });
    expect(s.score.counts.miss).toBe(1);
    expect(s.score.counts.perfect).toBe(1);
  });

  it("missed head also misses the tail (2 objects)", () => {
    const s = session(hold);
    s.update(1300);
    const ev = collect((f) => s.drainEvents(f));
    expect(judges(ev)).toEqual([
      [0, "miss", false],
      [0, "miss", true],
    ]);
    expect(s.score.judged).toBe(2);
    expect(s.isComplete()).toBe(true);
  });

  it("another note on the same lane after the hold is judged normally", () => {
    const s = session([...hold, { beat: 4.5, lane: 2, type: "tap" }]); // tap at 2250
    s.press(2, 1000);
    s.update(2010);
    expect(s.press(2, 2260)).toBe(1);
    expect(s.score.counts.perfect).toBe(3);
  });
});

describe("GameSession — autoplay, visibility, reset", () => {
  const chart: ChartNoteDef[] = [
    { beat: 1, lane: 0, type: "tap" },
    { beat: 1, lane: 3, type: "big" },
    { beat: 1.5, lane: 1, type: "small" },
    { beat: 2, lane: 2, type: "hold", endBeat: 3 },
    { beat: 2.25, lane: 0, type: "alt" },
    { beat: 4, lane: 2, type: "tap" },
  ];

  it("autoplay = all Perfect, 1,000,000, even with big frame gaps", () => {
    const s = new GameSession(parseChart(makeChart(chart)), { autoplay: true });
    expect(s.press(0, 500)).toBe(-1); // input ignored
    for (let t = 0; t <= 2600; t += 16.6) s.update(t);
    s.update(10000); // one huge step covers the rest
    expect(s.isComplete()).toBe(true);
    expect(s.score.counts.perfect).toBe(s.score.total);
    expect(s.score.score).toBe(1_000_000);
    const r = buildResult({ songId: "x", difficulty: "normal", lanes: 4, state: s.score, hitErrors: s.hitErrors, autoplay: true, speed: 7 });
    expect(r).toMatchObject({ rank: "SSS", stars: 5, allPerfect: true, fullCombo: true, meanOffsetMs: 0, hitErrorStdMs: 0 });
  });

  it("forEachVisible returns notes overlapping the window, skipping hit ones", () => {
    const s = session(chart);
    const seen: number[] = [];
    s.forEachVisible(900, 1300, (n) => seen.push(n.id));
    expect(seen).toEqual([3, 4]); // hold 1000–1500, alt 1125
    seen.length = 0;
    s.forEachVisible(1400, 1450, (n) => seen.push(n.id));
    expect(seen).toEqual([3]); // only the hold body
    s.press(2, 1000);
    s.update(1600); // hold completes; alt (1125) missed
    seen.length = 0;
    s.forEachVisible(0, 3000, (n, st) => seen.push(n.id * (st.missed ? -1 : 1)));
    expect(seen).toContain(-4);
    expect(seen).not.toContain(3);
  });

  it("reset restores everything", () => {
    const s = session(chart);
    s.press(0, 500);
    s.update(5000);
    expect(s.isComplete()).toBe(true);
    s.reset();
    expect(s.score).toMatchObject({ judged: 0, score: 0, combo: 0 });
    expect(s.states.every((st) => st.status === "pending" && !st.missed)).toBe(true);
    expect(s.pendingEvents).toBe(0);
    expect(s.press(0, 500)).toBe(0);
  });

  it("score weights big notes double", () => {
    const s = session([
      { beat: 1, lane: 0, type: "big" },
      { beat: 2, lane: 1, type: "tap" },
    ]);
    s.update(800); // miss the big (500 ms), the tap (1000 ms) is still ahead
    s.press(1, 1000);
    // weighted: (0*2 + 1*1)/3, combo 1/2
    expect(s.score.score).toBe(Math.round(900000 / 3 + 50000));
    expect(s.score.accuracy).toBe(50);
  });
});
