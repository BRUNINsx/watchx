/**
 * Browser harness for the audio engine (driven by audio-check.mjs).
 * A probe AudioWorklet taps the engine's master bus and reports the context
 * time at which each click is actually rendered, so the song/metronome clocks
 * can be compared against the real audio, not against themselves.
 */

import { createAudioEngine, synthesizeSfx, type WebAudioEngine } from "../../src/audio";
import type { SongClock } from "../../src/contracts";

const PROBE = `
class Probe extends AudioWorkletProcessor {
  constructor() { super(); this.armed = true; this.quiet = 0; }
  process(inputs) {
    const ch = inputs[0] && inputs[0][0];
    if (ch) for (let i = 0; i < ch.length; i++) {
      const v = Math.abs(ch[i]);
      if (this.armed && v > 0.2) { this.armed = false; this.quiet = 0; this.port.postMessage(currentTime + i / sampleRate); }
      else if (!this.armed) { if (v < 0.02) { if (++this.quiet > 0.08 * sampleRate) this.armed = true; } else this.quiet = 0; }
    }
    return true;
  }
}
registerProcessor("probe", Probe);`;

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));
const raf = () => new Promise<number>((r) => requestAnimationFrame(r));

let engine: WebAudioEngine;
let onsets: number[] = [];

interface ClockInternals {
  ctxAtSong(ms: number): number;
}

function stats(xs: number[]) {
  if (!xs.length) return { n: 0, mean: NaN, std: NaN, min: NaN, max: NaN, maxAbs: NaN };
  const mean = xs.reduce((a, b) => a + b, 0) / xs.length;
  const std = Math.sqrt(xs.reduce((a, b) => a + (b - mean) ** 2, 0) / xs.length);
  return { n: xs.length, mean, std, min: Math.min(...xs), max: Math.max(...xs), maxAbs: Math.max(...xs.map(Math.abs)) };
}
const r2 = (o: Record<string, number>) => Object.fromEntries(Object.entries(o).map(([k, v]) => [k, Math.round(v * 100) / 100]));

/** Record clock values every frame for `ms`. */
async function sampleFrames(clock: SongClock, ms: number) {
  const out: { perf: number; now: number; cur: number; viaPerf: number }[] = [];
  const end = performance.now() + ms;
  while (performance.now() < end) {
    await raf();
    const t = performance.now();
    const now = clock.nowMs();
    out.push({ perf: t, now, cur: engine.context.currentTime * 1000, viaPerf: clock.perfToSongMs(t) });
  }
  return out;
}

function frameReport(fr: { perf: number; now: number; cur: number; viaPerf: number }[]) {
  let backwards = 0;
  const stepErr: number[] = [];
  const curStepErr: number[] = [];
  const consistency: number[] = [];
  for (let i = 1; i < fr.length; i++) {
    const a = fr[i - 1]!;
    const b = fr[i]!;
    if (b.now < a.now) backwards++;
    const dt = b.perf - a.perf;
    stepErr.push(b.now - a.now - dt);
    curStepErr.push(b.cur - a.cur - dt);
    consistency.push(b.now - b.viaPerf);
  }
  return {
    frames: fr.length,
    backwards,
    clockStepMinusRafDt: r2(stats(stepErr)),
    rawCurrentTimeStepMinusRafDt: r2(stats(curStepErr)),
    nowMinusPerfToSong: r2(stats(consistency)),
  };
}

/** Match detected onsets (ctx s) to expected click song positions using `toCtx`. */
function align(det: number[], clickMs: number[], toCtx: (ms: number) => number) {
  const errs: number[] = [];
  for (const t of det) {
    let best = Infinity;
    for (const c of clickMs) {
      const e = (t - toCtx(c)) * 1000;
      if (Math.abs(e) < Math.abs(best)) best = e;
    }
    if (Math.abs(best) < 100) errs.push(best);
  }
  return { matched: errs.length, detected: det.length, errMs: r2(stats(errs)) };
}

const api = {
  async init() {
    const t0 = performance.now();
    synthesizeSfx(48000);
    const synthMs = performance.now() - t0;
    const t1 = performance.now();
    engine = createAudioEngine() as WebAudioEngine;
    const createMs = performance.now() - t1;
    await engine.unlock();
    engine.setVolumes({ master: 1, music: 1, sfx: 1 });
    const ctx = engine.context;
    await ctx.audioWorklet.addModule(URL.createObjectURL(new Blob([PROBE], { type: "application/javascript" })));
    const probe = new AudioWorkletNode(ctx, "probe");
    probe.port.onmessage = (e) => onsets.push(e.data as number);
    const sink = ctx.createGain();
    sink.gain.value = 0;
    (engine as unknown as { master: GainNode }).master.connect(probe);
    probe.connect(sink).connect(ctx.destination);
    await sleep(300);
    return { state: ctx.state, sampleRate: ctx.sampleRate, synthMs: Math.round(synthMs), createEngineMs: Math.round(createMs), latency: engine.latencyInfo(), clock: engine.clockDebug(), hasOutputTimestamp: typeof ctx.getOutputTimestamp === "function", outputTimestamp: ctx.getOutputTimestamp?.() };
  },

  async song(url: string) {
    const t0 = performance.now();
    const buf = await engine.load(url);
    const decodeMs = performance.now() - t0;
    const t1 = performance.now();
    await engine.load(url);
    const cachedMs = performance.now() - t1;
    const clicks: number[] = [];
    for (let k = 0; k < 40; k++) clicks.push(500 + k * 500);
    onsets = [];
    const clock = engine.playSong(buf, { leadInMs: 1000 });
    const internals = (engine as unknown as { songClock: ClockInternals }).songClock;
    const startNow = clock.nowMs();
    const a1 = internals.ctxAtSong(0);
    const fr1 = await sampleFrames(clock, 3000);
    const seg1 = onsets.slice();
    const toCtx1 = (ms: number) => a1 + ms / 1000;
    // pause / resume
    const beforePause = clock.nowMs();
    engine.pauseSong();
    const pausedAt = clock.nowMs();
    await sleep(600);
    const stillPaused = clock.nowMs();
    const playingWhilePaused = clock.playing;
    onsets = [];
    engine.resumeSong(0);
    const afterResume = clock.nowMs();
    const a2 = internals.ctxAtSong(0);
    const fr2 = await sampleFrames(clock, 2500);
    const seg2 = onsets.slice();
    const toCtx2 = (ms: number) => a2 + ms / 1000;
    // resume with rewind
    engine.pauseSong();
    const p2 = clock.nowMs();
    engine.resumeSong(1000);
    const afterRewind = clock.nowMs();
    engine.stopSong();
    await sleep(300);
    return {
      decodeMs: Math.round(decodeMs),
      cachedLoadMs: Math.round(cachedMs * 100) / 100,
      durationS: buf.duration,
      bufferSampleRate: buf.sampleRate,
      startNowMs: Math.round(startNow * 100) / 100,
      beforeResume: frameReport(fr1),
      afterResume: frameReport(fr2),
      pause: {
        beforePause: Math.round(beforePause * 100) / 100,
        pausedAt: Math.round(pausedAt * 100) / 100,
        after600msPaused: Math.round(stillPaused * 100) / 100,
        playingWhilePaused,
        firstAfterResume: Math.round(afterResume * 100) / 100,
        resumeJumpMs: Math.round((afterResume - pausedAt) * 100) / 100,
        rewind1000: Math.round((afterRewind - p2) * 100) / 100,
      },
      // detected click render time − time the clock says that click plays (ctx domain)
      clickAlignBeforePause: align(seg1, clicks, toCtx1),
      clickAlignAfterResume: align(seg2, clicks, toCtx2),
      clock: engine.clockDebug(),
      latency: engine.latencyInfo(),
    };
  },

  /** App behaviour on page hidden: pause → suspend → (later) resume context → resumeSong. Also a raw suspend while playing. */
  async suspendResume(url: string) {
    const buf = await engine.load(url);
    const clicks: number[] = [];
    for (let k = 0; k < 40; k++) clicks.push(500 + k * 500);
    const ctx = engine.context;
    const internals = (engine as unknown as { songClock: ClockInternals }).songClock;
    const clock = engine.playSong(buf, { leadInMs: 300 });
    await sampleFrames(clock, 1500);
    engine.pauseSong();
    const pausedAt = clock.nowMs();
    await ctx.suspend();
    await sleep(1000);
    const whileSuspended = clock.nowMs();
    void ctx.resume(); // like the app: not awaited
    engine.resumeSong(0);
    const afterResume = clock.nowMs();
    onsets = [];
    const a = internals.ctxAtSong(0);
    const fr = await sampleFrames(clock, 2000);
    const alignA = align(onsets.slice(), clicks, (ms) => a + ms / 1000);
    // raw suspension while playing (no pause): the clock must freeze, then continue
    const before = clock.nowMs();
    await ctx.suspend();
    await sleep(700);
    const frozen = clock.nowMs();
    await ctx.resume();
    onsets = [];
    const fr2 = await sampleFrames(clock, 1500);
    const alignB = align(onsets.slice(), clicks, (ms) => a + ms / 1000);
    engine.stopSong();
    return {
      pausedAt: Math.round(pausedAt * 100) / 100,
      whileSuspended: Math.round(whileSuspended * 100) / 100,
      resumeJumpMs: Math.round((afterResume - pausedAt) * 100) / 100,
      afterResume: frameReport(fr),
      clickAlignAfterSuspendResume: alignA,
      rawSuspendAdvanceMs: Math.round((frozen - before) * 100) / 100,
      afterRawResume: frameReport(fr2),
      clickAlignAfterRawResume: alignB,
      clock: engine.clockDebug(),
    };
  },

  async metronome(bpm: number) {
    onsets = [];
    const clock = engine.startMetronome(bpm);
    const internals = (engine as unknown as { metroClock: ClockInternals }).metroClock;
    const first = clock.nowMs();
    const fr = await sampleFrames(clock, 3500);
    engine.stopMetronome();
    const stopped = clock.nowMs();
    await sleep(400);
    const beatMs = 60000 / bpm;
    const beats: number[] = [];
    for (let n = 0; n < 20; n++) beats.push(n * beatMs);
    const det = onsets.slice();
    const al = align(det, beats, (ms) => internals.ctxAtSong(ms));
    const intervals: number[] = [];
    for (let i = 1; i < det.length; i++) intervals.push((det[i]! - det[i - 1]!) * 1000 - beatMs);
    return {
      firstNowMs: Math.round(first),
      frames: frameReport(fr),
      clicksDetected: det.length,
      align: al,
      intervalErrMs: r2(stats(intervals)),
      frozenAfterStop: clock.nowMs() === stopped && !clock.playing,
    };
  },

  async previewAndMenu(url: string) {
    await engine.playPreview(url, 2000, 4000, { bpm: 120, offsetMs: 0 });
    await sleep(1200);
    const b1 = engine.menuBeat();
    const e1 = engine.energy();
    // a second preview cancels the first
    const p2 = engine.playPreview(url, 6000, 3000, { bpm: 120, offsetMs: 0 });
    engine.stopPreview(100);
    await p2;
    await sleep(600);
    const afterStop = { beat: engine.menuBeat(), energy: engine.energy() };
    await engine.playMenuMusic(url, { loopStartMs: 1000, loopEndMs: 5000, bpm: 120, offsetMs: 0 });
    await engine.playMenuMusic(url, { bpm: 120 }); // same url: no restart
    await sleep(1500);
    const m1 = engine.menuBeat();
    const eMenu = engine.energy();
    engine.setMenuDuck(1);
    await sleep(800);
    const eDucked = engine.energy();
    engine.setMenuDuck(0);
    engine.stopMenuMusic(200);
    const sfxNames = ["hit-soft", "hit-clap", "hit-crystal", "hit-big", "ui-tap", "ui-back", "ui-select", "ui-confirm", "ui-swipe", "result-rank", "count"] as const;
    onsets = [];
    for (const n of sfxNames) engine.playSfx(n, { volume: 1, pan: 0.2 });
    await sleep(500);
    return {
      previewBeat: b1 && { beat: Math.round(b1.beat * 100) / 100, bpm: b1.bpm },
      previewEnergy: Math.round(e1 * 1000) / 1000,
      afterStopPreview: afterStop,
      menuBeat: m1 && { beat: Math.round(m1.beat * 100) / 100, bpm: m1.bpm },
      menuEnergy: Math.round(eMenu * 1000) / 1000,
      menuEnergyDucked: Math.round(eDucked * 1000) / 1000,
      sfxPlayed: sfxNames.length,
      sfxOnsetsDetected: onsets.length,
    };
  },
};

(window as unknown as { harness: typeof api }).harness = api;
(window as unknown as { harnessReady: boolean }).harnessReady = true;
