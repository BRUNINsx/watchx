import { afterEach, beforeEach, describe, expect, it } from "vitest";
import type { AudioEngine, LoadedSong, PlayOptions, SfxName, SongClock } from "../src/contracts";
import { approachMs, parseChart } from "../src/core";
import type { ChartNoteDef, GameEvent, PlayResult } from "../src/core/types";
import { createPlayController, PlayControllerImpl } from "../src/game";
import { makeChart } from "./helpers";

/** Fake engine: song time = perf − startPerf − leadIn, controllable perf clock. */
class FakeAudio {
  perf = 0;
  sfx: SfxName[] = [];
  songs = 0;
  stops = 0;
  private anchorPerf = 0;
  private anchorSong = 0;
  private held = 0;
  playing = false;
  readonly clock: SongClock = {
    nowMs: () => (this.playing ? this.anchorSong + (this.perf - this.anchorPerf) : this.held),
    perfToSongMs: (p: number) => (this.playing ? this.anchorSong + (p - this.anchorPerf) : this.held),
    get playing() {
      return false;
    },
    rate: 1,
  };
  engine(): AudioEngine {
    const self = this;
    const clock = this.clock;
    Object.defineProperty(clock, "playing", { get: () => self.playing });
    return {
      context: {} as AudioContext,
      unlock: async () => undefined,
      load: async () => ({ duration: 30 }) as AudioBuffer,
      playSong: (_b, o) => {
        self.songs++;
        self.anchorPerf = self.perf;
        self.anchorSong = (o?.startAtMs ?? 0) - (o?.leadInMs ?? 0);
        self.playing = true;
        return clock;
      },
      pauseSong: () => {
        self.held = clock.nowMs();
        self.playing = false;
      },
      resumeSong: (rewind = 0) => {
        self.anchorSong = self.held - rewind;
        self.anchorPerf = self.perf;
        self.playing = true;
      },
      stopSong: () => {
        self.stops++;
        self.held = clock.nowMs();
        self.playing = false;
      },
      playPreview: async () => undefined,
      stopPreview: () => undefined,
      playMenuMusic: async () => undefined,
      stopMenuMusic: () => undefined,
      setMenuDuck: () => undefined,
      playSfx: (n) => void self.sfx.push(n),
      setVolumes: () => undefined,
      menuBeat: () => null,
      energy: () => 0,
      latencyInfo: () => ({ baseLatencyMs: 0, outputLatencyMs: 0, sampleRate: 48000 }),
      startMetronome: () => clock,
      stopMetronome: () => undefined,
    };
  }
}

const song: LoadedSong = {
  meta: { id: "test-song" } as LoadedSong["meta"],
  baseUrl: "songs/test/",
  coverUrl: "",
  audioUrl: "songs/test/audio.ogg",
};

// 120 BPM: beat b at b*500 ms
const notes: ChartNoteDef[] = [
  { beat: 2, lane: 0, type: "tap" }, // 1000
  { beat: 3, lane: 1, type: "big" }, // 1500
  { beat: 4, lane: 2, type: "hold", endBeat: 6 }, // 2000–3000
  { beat: 7, lane: 3, type: "tap" }, // 3500
];

function opts(over: Partial<PlayOptions> = {}): PlayOptions {
  return {
    song,
    chart: parseChart(makeChart(notes)),
    speed: 7,
    audioOffsetMs: 0,
    visualOffsetMs: 0,
    autoplay: false,
    hitsounds: true,
    hitsoundSet: "soft",
    ...over,
  };
}

let win: EventTarget;
beforeEach(() => {
  win = new EventTarget();
  (globalThis as Record<string, unknown>).window = win;
});
afterEach(() => {
  delete (globalThis as Record<string, unknown>).window;
});

function fakeSurface(): HTMLElement {
  const el = new EventTarget() as unknown as HTMLElement & { captured: number[] };
  el.captured = [];
  (el as unknown as { setPointerCapture: (id: number) => void }).setPointerCapture = (id: number) => void el.captured.push(id);
  return el;
}
function pointer(type: string, id: number, x: number, ts: number): Event {
  const e = new Event(type, { cancelable: true }) as Event & Record<string, unknown>;
  Object.defineProperty(e, "timeStamp", { value: ts });
  Object.assign(e, { pointerId: id, clientX: x, pointerType: "touch", button: 0 });
  return e;
}
function key(type: string, code: string, ts: number, repeat = false): Event {
  const e = new Event(type, { cancelable: true });
  Object.defineProperty(e, "timeStamp", { value: ts });
  Object.assign(e, { code, repeat, ctrlKey: false, metaKey: false, altKey: false });
  return e;
}
const layout = () => ({ lanes: 4 as const, left: 100, width: 400, hitLineY: 500, height: 600 });

describe("PlayController", () => {
  it("lead-in = max(2000, approach + 500) before the first note", async () => {
    const fa = new FakeAudio();
    const c = new PlayControllerImpl(fa.engine(), opts({ speed: 1 }));
    expect(c.leadInMs).toBeCloseTo(approachMs(1) + 500 - 1000, 6); // first note at 1000 ms
    const c7 = new PlayControllerImpl(fa.engine(), opts({ speed: 7 }));
    expect(c7.leadInMs).toBe(1000); // 2000 − 1000
    expect(c7.clock.nowMs()).toBe(-1000);
    await c7.start();
    expect(c7.clock.nowMs()).toBe(-1000);
    fa.perf = 500;
    expect(c7.tick().visualMs).toBe(-500);
  });

  it("autoplay: all Perfect, hitsounds, lane glow, finishes exactly once after outro", async () => {
    const fa = new FakeAudio();
    const c = createPlayController(fa.engine(), opts({ autoplay: true }));
    const events: GameEvent[] = [];
    const results: PlayResult[] = [];
    c.onEvent((e) => events.push({ ...e }));
    c.onFinish((r) => results.push(r));
    await c.start();
    let sawGlow = false;
    for (fa.perf = 0; fa.perf < 7000; fa.perf += 16) {
      const f = c.tick();
      if (f.lanesDown[2]) sawGlow = true;
    }
    expect(results).toHaveLength(1);
    expect(results[0]).toMatchObject({ score: 1_000_000, rank: "SSS", stars: 5, allPerfect: true, autoplay: true, songId: "test-song" });
    expect(sawGlow).toBe(true);
    expect(fa.sfx).toEqual(["hit-soft", "hit-big", "hit-soft", "hit-release", "hit-soft"]);
    expect(events.filter((e) => e.kind === "judge")).toHaveLength(5);
    // no more finish after more ticks
    c.tick();
    expect(results).toHaveLength(1);
  });

  it("pointer input: x→lane with edge margin, timestamps judged, holds, multi-touch", async () => {
    const fa = new FakeAudio();
    const c = new PlayControllerImpl(fa.engine(), opts({ audioOffsetMs: 20 }));
    const el = fakeSurface();
    c.attachInput(el, layout);
    expect(c.laneAt(99)).toBe(0); // left margin
    expect(c.laneAt(0)).toBe(0); // within one lane width outside
    expect(c.laneAt(-10)).toBe(-1);
    expect(c.laneAt(499)).toBe(3);
    expect(c.laneAt(599)).toBe(3);
    expect(c.laneAt(601)).toBe(-1);
    await c.start(); // perf 0 = song −1000
    const events: GameEvent[] = [];
    c.onEvent((e) => events.push({ ...e }));
    // tap lane 0 at perf 2020 → song 1020, judge time 1000 → Perfect (Δ 0)
    el.dispatchEvent(pointer("pointerdown", 1, 150, 2020));
    // second finger on lane 1 (big) at song 1500+20 → Δ 0
    el.dispatchEvent(pointer("pointerdown", 2, 250, 2520));
    el.dispatchEvent(pointer("pointerup", 1, 150, 2100));
    el.dispatchEvent(pointer("pointerup", 2, 250, 2600));
    // hold lane 2: press at song 2020+? → judge 2000
    el.dispatchEvent(pointer("pointerdown", 3, 350, 3020));
    fa.perf = 3500;
    expect(c.tick().lanesDown[2]).toBe(true);
    // a second finger lands on lane 2 and lifts: the hold continues
    el.dispatchEvent(pointer("pointerdown", 4, 360, 3600));
    el.dispatchEvent(pointer("pointerup", 4, 360, 3650));
    // release first finger 100 ms before the end (judge 2900) → tail Great (63 < 100 ≤ 125)
    el.dispatchEvent(pointer("pointerup", 3, 350, 3920));
    fa.perf = 4000;
    c.tick();
    const j = events.filter((e): e is Extract<GameEvent, { kind: "judge" }> => e.kind === "judge");
    expect(j.map((e) => [e.noteId, e.judgement, e.tail])).toEqual([
      [0, "perfect", false],
      [1, "perfect", false],
      [2, "perfect", false],
      [2, "great", true],
    ]);
    expect(fa.sfx).toEqual(["hit-soft", "hit-big", "hit-soft", "hit-soft", "hit-release"]);
    expect((el as unknown as { captured: number[] }).captured).toEqual([1, 2, 3, 4]);
    expect(events.some((e) => e.kind === "emptyTap")).toBe(true); // 2nd finger on lane 2
    c.dispose();
  });

  it("keyboard D F J K, repeats ignored, blur releases", async () => {
    const fa = new FakeAudio();
    const c = new PlayControllerImpl(fa.engine(), opts());
    c.attachInput(fakeSurface(), layout);
    await c.start();
    const events: GameEvent[] = [];
    c.onEvent((e) => events.push({ ...e }));
    win.dispatchEvent(key("keydown", "KeyD", 2000)); // lane 0, song 1000
    win.dispatchEvent(key("keydown", "KeyD", 2010, true));
    win.dispatchEvent(key("keyup", "KeyD", 2050));
    win.dispatchEvent(key("keydown", "KeyJ", 3000)); // hold head
    fa.perf = 3200;
    c.tick();
    win.dispatchEvent(new Event("blur")); // judge time 2200 → 800 early → Miss
    fa.perf = 3300;
    c.tick();
    const j = events.filter((e): e is Extract<GameEvent, { kind: "judge" }> => e.kind === "judge");
    expect(j.map((e) => [e.noteId, e.judgement, e.tail])).toEqual([
      [0, "perfect", false],
      [2, "perfect", false],
      [1, "miss", false], // lane 1 (big) never pressed
      [2, "miss", true],
    ]);
    c.dispose();
  });

  it("pause freezes, ignores input, resume continues; restart resets; dispose detaches and stops", async () => {
    const fa = new FakeAudio();
    const c = new PlayControllerImpl(fa.engine(), opts());
    const el = fakeSurface();
    c.attachInput(el, layout);
    await c.start();
    fa.perf = 1500; // song 500
    c.tick();
    c.pause();
    expect(c.paused).toBe(true);
    fa.perf = 9000;
    expect(c.tick().visualMs).toBe(500);
    el.dispatchEvent(pointer("pointerdown", 1, 150, 9000));
    expect(c.session.score.judged).toBe(0); // nothing judged, no late misses while paused
    c.resume();
    fa.perf = 9500; // song 1000
    expect(c.clock.nowMs()).toBe(1000);
    el.dispatchEvent(pointer("pointerdown", 2, 150, 9500));
    expect(c.session.score.counts.perfect).toBe(1);
    await c.restart();
    expect(fa.songs).toBe(2);
    expect(c.session.score.judged).toBe(0);
    expect(c.clock.nowMs()).toBe(-1000);
    c.dispose();
    expect(fa.stops).toBe(1);
    el.dispatchEvent(pointer("pointerdown", 3, 150, 10500));
    expect(c.session.score.judged).toBe(0);
  });

  it("pause during a hold: lifting the finger releases it at resume; re-touching during the countdown keeps it", async () => {
    const judgeTail = async (retouch: boolean): Promise<string | undefined> => {
      const fa = new FakeAudio();
      const c = new PlayControllerImpl(fa.engine(), opts());
      const el = fakeSurface();
      c.attachInput(el, layout);
      await c.start(); // perf 0 = song −1000; hold on lane 2 is 2000–3000
      const events: GameEvent[] = [];
      c.onEvent((e) => events.push({ ...e }));
      el.dispatchEvent(pointer("pointerdown", 1, 350, 3000)); // head at 2000: Perfect
      fa.perf = 3300;
      c.tick();
      c.pause(); // song 2300
      el.dispatchEvent(pointer("pointerup", 1, 350, 3400)); // lifted during the pause: not judged
      if (retouch) el.dispatchEvent(pointer("pointerdown", 2, 350, 5000)); // finger back during the countdown
      fa.perf = 6000;
      c.resume();
      if (retouch) {
        fa.perf = 6800; // song 3000: held to the end
        c.tick();
      } else c.tick();
      const tail = events.find((e): e is Extract<GameEvent, { kind: "judge" }> => e.kind === "judge" && e.tail);
      c.dispose();
      return tail?.judgement;
    };
    expect(await judgeTail(false)).toBe("miss"); // released 700 ms early at resume
    expect(await judgeTail(true)).toBe("perfect");
  });

  it("missed notes finish the song too (result delivered once, after the outro)", async () => {
    const fa = new FakeAudio();
    const c = new PlayControllerImpl(fa.engine(), opts());
    const results: PlayResult[] = [];
    c.onFinish((r) => results.push(r));
    await c.start();
    for (fa.perf = 0; fa.perf < 5900; fa.perf += 16) c.tick();
    expect(results).toHaveLength(0); // lastNote 3500 + 1500 = 5000 song ms = perf 6000
    for (; fa.perf < 6200; fa.perf += 16) c.tick();
    expect(results).toHaveLength(1);
    expect(results[0]).toMatchObject({ score: 0, rank: "D", stars: 1, fullCombo: false });
    expect(results[0]!.counts.miss).toBe(5);
  });

  it("forEachVisibleNote uses the frame's visual window", async () => {
    const fa = new FakeAudio();
    const c = new PlayControllerImpl(fa.engine(), opts({ speed: 12, visualOffsetMs: 10 })); // approach 400
    await c.start();
    fa.perf = 1700; // song 700, visual 710 → window [510, 1110]
    c.tick();
    const ids: number[] = [];
    c.forEachVisibleNote((n) => ids.push(n.id));
    expect(ids).toEqual([0]);
  });
});
