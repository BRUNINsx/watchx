/**
 * Web Audio engine (contracts.ts → AudioEngine).
 *
 * Graph:
 *   song voice ─→ songBus ──┐
 *   preview cycles → previewBus ─┼→ musicMix ─→ musicBus(volume) ─→ master(volume) ─→ destination
 *   menu voice → menuDuck → menuMute ┘     └→ analyser (energy, pre-volume)
 *   sfx sources ─→ sfxBus(volume) ─→ master
 *   metronome clicks ─────────────→ master
 *
 * Timing: every clock is an AnchoredClock over one shared OutputMapper (see
 * clock.ts). Sources are scheduled in context time from the same anchors, so
 * what the clock says is what the speaker plays.
 */

import type { AudioEngine, SfxName, SongClock } from "../contracts";
import { AnchoredClock, OutputMapper } from "./clock";
import { SYNTH_NAMES, sfxVariation, synthesizeOne, type SynthName } from "./sfx";

/** Scheduling margin ahead of currentTime (s). */
const SAFETY_SEC = 0.03;
const PREVIEW_FADE_SEC = 0.4;
const MAX_CACHED_BUFFERS = 2; // ~45 MB each decoded; keep menu theme + current song

interface Voice {
  src: AudioBufferSourceNode;
  gain: GainNode;
}

interface PreviewCycle extends Voice {
  whenCtx: number;
  endCtx: number;
}

interface MenuState extends Voice {
  url: string;
  startCtx: number;
  durationMs: number;
  loopStartMs: number;
  loopEndMs: number;
  bpm: number;
  offsetMs: number;
}

const clamp01 = (v: number) => (v < 0 ? 0 : v > 1 ? 1 : Number.isFinite(v) ? v : 0);

export class WebAudioEngine implements AudioEngine {
  readonly context: AudioContext;
  private readonly perfNow = () => performance.now();
  private readonly mapper: OutputMapper;
  private readonly songClock: AnchoredClock;
  private readonly metroClock: AnchoredClock;

  private readonly master: GainNode;
  private readonly musicBus: GainNode;
  private readonly musicMix: GainNode;
  private readonly sfxBus: GainNode;
  private readonly songBus: GainNode;
  private readonly previewBus: GainNode;
  private readonly menuDuck: GainNode;
  private readonly menuMute: GainNode;
  private readonly analyser: AnalyserNode;
  private readonly timeData: Float32Array<ArrayBuffer>;
  private readonly sfx = new Map<SynthName, AudioBuffer>();

  private readonly cache = new Map<string, Promise<AudioBuffer>>();

  // song
  private songBuffer: AudioBuffer | null = null;
  private songVoice: Voice | null = null;

  // preview
  private previewToken = 0;
  private previewCycles: PreviewCycle[] = [];
  private previewTimer: ReturnType<typeof setTimeout> | null = null;
  private previewInfo: { buffer: AudioBuffer; startMs: number; durationMs: number; beat?: { bpm: number; offsetMs: number } } | null = null;

  // menu music
  private menuToken = 0;
  private menu: MenuState | null = null;

  // metronome
  private metroTimer: ReturnType<typeof setInterval> | null = null;
  private metroBeatMs = 500;
  private metroNext = 0;
  private metroSources: { src: AudioBufferSourceNode; at: number }[] = [];

  // energy
  private energyValue = 0;
  private energyAtPerf = -1;

  private suspendedByUs = false;

  constructor() {
    const ctx = new AudioContext({ latencyHint: "interactive" });
    this.context = ctx;
    this.mapper = new OutputMapper(ctx, this.perfNow);
    this.songClock = new AnchoredClock(this.mapper, this.perfNow);
    this.metroClock = new AnchoredClock(this.mapper, this.perfNow);

    this.master = ctx.createGain();
    this.musicBus = ctx.createGain();
    this.musicMix = ctx.createGain();
    this.sfxBus = ctx.createGain();
    this.songBus = ctx.createGain();
    this.previewBus = ctx.createGain();
    this.menuDuck = ctx.createGain();
    this.menuMute = ctx.createGain();
    this.analyser = ctx.createAnalyser();
    this.analyser.fftSize = 1024;
    this.analyser.smoothingTimeConstant = 0;
    this.timeData = new Float32Array(this.analyser.fftSize);

    this.master.connect(ctx.destination);
    this.musicBus.connect(this.master);
    this.sfxBus.connect(this.master);
    this.musicMix.connect(this.musicBus);
    this.musicMix.connect(this.analyser);
    this.songBus.connect(this.musicMix);
    this.previewBus.connect(this.musicMix);
    this.menuDuck.connect(this.menuMute);
    this.menuMute.connect(this.musicMix);

    // Hitsounds and metronome clicks now (a few ms); the longer menu sounds are
    // synthesized one per task right after, or on first use if needed sooner.
    const later: SynthName[] = [];
    for (const name of SYNTH_NAMES) {
      if (name.startsWith("hit-") || name.startsWith("click-")) this.sfxBuffer(name);
      else later.push(name);
    }
    const step = (): void => {
      const name = later.shift();
      if (!name) return;
      this.sfxBuffer(name);
      setTimeout(step, 0);
    };
    setTimeout(step, 0);

    if (typeof document !== "undefined") {
      document.addEventListener("visibilitychange", this.onVisibility);
    }
  }

  // -------------------------------------------------------------------------
  // Lifecycle
  // -------------------------------------------------------------------------

  async unlock(): Promise<void> {
    const ctx = this.context;
    if (ctx.state !== "running") {
      try {
        await ctx.resume();
      } catch {
        /* resumed later by another gesture */
      }
    }
    // A silent one-sample buffer fully unlocks output on some WebViews.
    const s = ctx.createBufferSource();
    s.buffer = ctx.createBuffer(1, 1, ctx.sampleRate);
    s.connect(ctx.destination);
    s.start();
    this.mapper.sample(this.perfNow(), true);
  }

  private readonly onVisibility = (): void => {
    if (document.hidden) {
      setTimeout(() => this.maybeSuspendHidden(), 150);
    } else if (this.suspendedByUs) {
      this.suspendedByUs = false;
      void this.context.resume().catch(() => undefined);
    }
  };

  /** Page hidden and no song playing → suspend the context (the UI pauses gameplay itself). */
  private maybeSuspendHidden(): void {
    if (typeof document === "undefined" || !document.hidden) return;
    if (this.songClock.playing) return; // pauseSong() calls this again
    if (this.context.state === "running") {
      this.suspendedByUs = true;
      void this.context.suspend().catch(() => undefined);
    }
  }

  private ensureRunning(): void {
    if (this.context.state !== "running" && !(typeof document !== "undefined" && document.hidden)) {
      this.suspendedByUs = false;
      void this.context.resume().catch(() => undefined);
    }
  }

  // -------------------------------------------------------------------------
  // Loading
  // -------------------------------------------------------------------------

  load(url: string): Promise<AudioBuffer> {
    const hit = this.cache.get(url);
    if (hit) {
      // refresh LRU order
      this.cache.delete(url);
      this.cache.set(url, hit);
      return hit;
    }
    const p = fetch(url)
      .then((r) => {
        if (!r.ok) throw new Error(`HTTP ${r.status} ao carregar ${url}`);
        return r.arrayBuffer();
      })
      .then((ab) => this.context.decodeAudioData(ab));
    p.catch(() => {
      if (this.cache.get(url) === p) this.cache.delete(url);
    });
    this.cache.set(url, p);
    while (this.cache.size > MAX_CACHED_BUFFERS) {
      const oldest = this.cache.keys().next().value as string;
      this.cache.delete(oldest); // still playing sources keep their buffer alive
    }
    return p;
  }

  /** Drop decoded buffers (memory pressure, leaving the library). */
  clearCache(): void {
    this.cache.clear();
  }

  // -------------------------------------------------------------------------
  // Song
  // -------------------------------------------------------------------------

  playSong(buffer: AudioBuffer, opts: { leadInMs?: number; startAtMs?: number } = {}): SongClock {
    this.stopMetronome();
    this.stopPreview(150);
    if (this.menu) this.stopMenuMusic(400);
    this.stopVoice(this.songVoice, 0.02);
    this.songVoice = null;
    this.ensureRunning();
    this.songBuffer = buffer;
    const lead = Math.max(0, opts.leadInMs ?? 0);
    const startAt = Math.max(0, opts.startAtMs ?? 0);
    this.scheduleSongFrom(startAt - lead, false);
    return this.songClock;
  }

  /** Anchor the song clock so that `songMs` is heard now and schedule the audio to match. */
  private scheduleSongFrom(songMs: number, fadeIn: boolean): void {
    const buffer = this.songBuffer;
    if (!buffer) return;
    const ctx = this.context;
    const perf = this.perfNow();
    this.mapper.sample(perf, true);
    const heard = this.mapper.heardCtxAt(perf);
    this.songClock.run(songMs, heard);
    const earliest = ctx.currentTime + SAFETY_SEC;
    let when = this.songClock.ctxAtSong(0); // context time at which sample 0 is heard
    let offsetSec = 0;
    if (when < earliest) {
      when = earliest;
      offsetSec = (songMs + (earliest - heard) * 1000) / 1000;
    }
    if (offsetSec >= buffer.duration) return; // nothing left to play
    const src = ctx.createBufferSource();
    src.buffer = buffer;
    const gain = ctx.createGain();
    if (fadeIn || offsetSec > 0) {
      gain.gain.setValueAtTime(0, when);
      gain.gain.linearRampToValueAtTime(1, when + 0.012);
    }
    src.connect(gain);
    gain.connect(this.songBus);
    src.start(when, offsetSec);
    this.songVoice = { src, gain };
  }

  private stopVoice(v: Voice | null, fadeSec: number): void {
    if (!v) return;
    const now = this.context.currentTime;
    const g = v.gain.gain;
    try {
      g.cancelScheduledValues(now);
      g.setValueAtTime(g.value, now);
      g.linearRampToValueAtTime(0, now + fadeSec);
      v.src.stop(now + fadeSec + 0.01);
    } catch {
      /* already stopped */
    }
    const src = v.src;
    const gain = v.gain;
    setTimeout(
      () => {
        src.disconnect();
        gain.disconnect();
      },
      (fadeSec + 0.1) * 1000,
    );
  }

  pauseSong(): void {
    if (!this.songClock.playing) return;
    const at = this.songClock.nowMs();
    this.stopVoice(this.songVoice, 0.012);
    this.songVoice = null;
    this.songClock.hold(at);
    if (typeof document !== "undefined" && document.hidden) this.maybeSuspendHidden();
  }

  resumeSong(rewindMs = 0): void {
    if (this.songClock.playing || !this.songBuffer) return;
    this.ensureRunning();
    const from = this.songClock.nowMs() - Math.max(0, rewindMs);
    this.scheduleSongFrom(from, true);
  }

  stopSong(): void {
    const at = this.songClock.nowMs();
    this.stopVoice(this.songVoice, 0.15);
    this.songVoice = null;
    this.songClock.hold(at);
    this.songBuffer = null;
  }

  /** Duration of the loaded song (ms), 0 when none. */
  songDurationMs(): number {
    return this.songBuffer ? this.songBuffer.duration * 1000 : 0;
  }

  // -------------------------------------------------------------------------
  // Preview (library)
  // -------------------------------------------------------------------------

  async playPreview(url: string, startMs: number, durationMs: number, beat?: { bpm: number; offsetMs: number }): Promise<void> {
    const token = ++this.previewToken;
    this.fadeOutPreview(PREVIEW_FADE_SEC);
    let buffer: AudioBuffer;
    try {
      buffer = await this.load(url);
    } catch (e) {
      if (token === this.previewToken) throw e;
      return;
    }
    if (token !== this.previewToken || this.songClock.playing || this.metroTimer) return;
    this.ensureRunning();
    const dur = buffer.duration * 1000;
    const start = Math.max(0, Math.min(startMs, dur - 2000));
    const len = Math.max(2000, Math.min(durationMs, dur - start));
    this.previewInfo = { buffer, startMs: start, durationMs: len, beat };
    this.startPreviewCycle(this.context.currentTime + SAFETY_SEC, token);
  }

  private startPreviewCycle(when: number, token: number): void {
    const info = this.previewInfo;
    if (token !== this.previewToken || !info) return;
    const ctx = this.context;
    when = Math.max(when, ctx.currentTime + SAFETY_SEC);
    const lenSec = info.durationMs / 1000;
    const fade = Math.min(PREVIEW_FADE_SEC, lenSec / 4);
    const src = ctx.createBufferSource();
    src.buffer = info.buffer;
    const gain = ctx.createGain();
    gain.gain.setValueAtTime(0, when);
    gain.gain.linearRampToValueAtTime(1, when + fade);
    gain.gain.setValueAtTime(1, when + lenSec - fade);
    gain.gain.linearRampToValueAtTime(0, when + lenSec);
    src.connect(gain);
    gain.connect(this.previewBus);
    src.start(when, info.startMs / 1000, lenSec);
    src.onended = () => {
      src.disconnect();
      gain.disconnect();
    };
    const now = ctx.currentTime;
    this.previewCycles = this.previewCycles.filter((c) => c.endCtx > now);
    this.previewCycles.push({ src, gain, whenCtx: when, endCtx: when + lenSec });
    const next = when + lenSec - fade; // crossfade into the next loop
    const delayMs = (next - now - 0.3) * 1000;
    this.previewTimer = setTimeout(() => this.startPreviewCycle(next, token), Math.max(0, delayMs));
  }

  private fadeOutPreview(fadeSec: number): void {
    if (this.previewTimer) clearTimeout(this.previewTimer);
    this.previewTimer = null;
    for (const c of this.previewCycles) this.stopVoice(c, fadeSec);
    this.previewCycles = [];
    this.previewInfo = null;
  }

  stopPreview(fadeMs = 400): void {
    this.previewToken++;
    this.fadeOutPreview(Math.max(0.005, fadeMs / 1000));
  }

  // -------------------------------------------------------------------------
  // Menu music
  // -------------------------------------------------------------------------

  async playMenuMusic(
    url: string,
    opts: { loopStartMs?: number; loopEndMs?: number; bpm?: number; offsetMs?: number } = {},
  ): Promise<void> {
    if (this.menu && this.menu.url === url) {
      if (opts.bpm) this.menu.bpm = opts.bpm;
      this.ensureRunning();
      return; // already playing: keep it seamless across screens
    }
    const token = ++this.menuToken;
    this.fadeOutMenu(0.6);
    let buffer: AudioBuffer;
    try {
      buffer = await this.load(url);
    } catch (e) {
      if (token === this.menuToken) throw e;
      return;
    }
    if (token !== this.menuToken || this.songClock.playing) return;
    this.ensureRunning();
    const ctx = this.context;
    const durationMs = buffer.duration * 1000;
    let ls = Math.max(0, opts.loopStartMs ?? 0);
    let le = opts.loopEndMs ?? durationMs;
    if (!(le > ls + 500 && le <= durationMs + 1)) {
      ls = 0;
      le = durationMs;
    }
    const src = ctx.createBufferSource();
    src.buffer = buffer;
    src.loop = true;
    src.loopStart = ls / 1000;
    src.loopEnd = le / 1000;
    const gain = ctx.createGain();
    const when = ctx.currentTime + SAFETY_SEC;
    gain.gain.setValueAtTime(0, when);
    gain.gain.linearRampToValueAtTime(1, when + 1.2);
    src.connect(gain);
    gain.connect(this.menuDuck);
    src.start(when);
    this.menu = { url, src, gain, startCtx: when, durationMs, loopStartMs: ls, loopEndMs: le, bpm: opts.bpm ?? 0, offsetMs: opts.offsetMs ?? 0 };
  }

  private fadeOutMenu(fadeSec: number): void {
    if (!this.menu) return;
    this.stopVoice(this.menu, fadeSec);
    this.menu = null;
  }

  stopMenuMusic(fadeMs = 600): void {
    this.menuToken++;
    this.fadeOutMenu(Math.max(0.005, fadeMs / 1000));
  }

  setMenuDuck(amount: number): void {
    const g = this.menuDuck.gain;
    g.cancelScheduledValues(this.context.currentTime);
    g.setTargetAtTime(1 - clamp01(amount), this.context.currentTime, 0.12);
  }

  // -------------------------------------------------------------------------
  // SFX & volumes
  // -------------------------------------------------------------------------

  private sfxBuffer(name: SynthName): AudioBuffer {
    let b = this.sfx.get(name);
    if (!b) {
      const ctx = this.context;
      const samples = synthesizeOne(name, ctx.sampleRate);
      b = ctx.createBuffer(1, samples.length, ctx.sampleRate);
      b.getChannelData(0).set(samples);
      this.sfx.set(name, b);
    }
    return b;
  }

  playSfx(name: SfxName, opts?: { volume?: number; pan?: number }): void {
    const ctx = this.context;
    if (ctx.state === "closed") return;
    const b = this.sfxBuffer(name);
    const src = ctx.createBufferSource();
    src.buffer = b;
    // small per-play pitch/level variation (pentatonic steps for hover/tap), see sfx.ts
    const v = sfxVariation(name);
    if (v.rate !== 1) src.playbackRate.value = v.rate;
    const volume = (opts?.volume ?? 1) * v.gain;
    let out: AudioNode = src;
    if (volume !== 1) {
      const g = ctx.createGain();
      g.gain.value = Math.max(0, volume);
      out.connect(g);
      out = g;
    }
    if (opts && opts.pan) {
      const p = ctx.createStereoPanner();
      p.pan.value = Math.max(-1, Math.min(1, opts.pan));
      out.connect(p);
      out = p;
    }
    out.connect(this.sfxBus);
    src.start();
  }

  /** Linear 0..1 slider values; applied with a perceptual (squared) curve. */
  setVolumes(v: { master: number; music: number; sfx: number }): void {
    const t = this.context.currentTime;
    const set = (g: GainNode, x: number) => {
      const val = clamp01(x);
      g.gain.cancelScheduledValues(t);
      g.gain.setTargetAtTime(val * val, t, 0.03);
    };
    set(this.master, v.master);
    set(this.musicBus, v.music);
    set(this.sfxBus, v.sfx);
  }

  // -------------------------------------------------------------------------
  // Visual sync helpers
  // -------------------------------------------------------------------------

  menuBeat(): { beat: number; bpm: number; energy: number } | null {
    const heard = this.mapper.heardCtxAt(this.perfNow());
    const pi = this.previewInfo;
    if (pi && pi.beat && pi.beat.bpm > 0 && this.previewCycles.length) {
      let cyc = this.previewCycles[0]!;
      for (const c of this.previewCycles) if (c.whenCtx <= heard) cyc = c;
      const pos = pi.startMs + (heard - cyc.whenCtx) * 1000;
      return { beat: ((pos - pi.beat.offsetMs) * pi.beat.bpm) / 60000, bpm: pi.beat.bpm, energy: this.energy() };
    }
    const m = this.menu;
    if (m && m.bpm > 0) {
      const elapsed = (heard - m.startCtx) * 1000;
      let pos = elapsed;
      if (elapsed >= m.loopEndMs) pos = m.loopStartMs + ((elapsed - m.loopStartMs) % (m.loopEndMs - m.loopStartMs));
      return { beat: ((pos - m.offsetMs) * m.bpm) / 60000, bpm: m.bpm, energy: this.energy() };
    }
    return null;
  }

  energy(): number {
    const p = this.perfNow();
    if (p - this.energyAtPerf < 8) return this.energyValue;
    this.energyAtPerf = p;
    const d = this.timeData;
    this.analyser.getFloatTimeDomainData(d);
    let sum = 0;
    for (let i = 0; i < d.length; i++) sum += d[i]! * d[i]!;
    const rms = Math.sqrt(sum / d.length);
    const target = Math.min(1, rms * 3.2);
    const k = target > this.energyValue ? 0.5 : 0.08;
    this.energyValue += (target - this.energyValue) * k;
    return this.energyValue;
  }

  latencyInfo(): { baseLatencyMs: number; outputLatencyMs: number; sampleRate: number; measuredLatencyMs: number; clockSource: string } {
    const ctx = this.context;
    return {
      baseLatencyMs: (ctx.baseLatency ?? 0) * 1000,
      outputLatencyMs: (ctx.outputLatency ?? 0) * 1000,
      sampleRate: ctx.sampleRate,
      measuredLatencyMs: this.mapper.latencyMs(),
      clockSource: this.mapper.source,
    };
  }

  /** Diagnostics for tests and the debug overlay. */
  clockDebug(): { source: string; offsetSec: number; reanchors: number; samples: number; state: string } {
    return { source: this.mapper.source, offsetSec: this.mapper.offset, reanchors: this.mapper.reanchors, samples: this.mapper.samples, state: this.context.state };
  }

  // -------------------------------------------------------------------------
  // Calibration metronome
  // -------------------------------------------------------------------------

  startMetronome(bpm: number): SongClock {
    this.stopSong();
    this.stopPreview(150);
    this.stopMetronome();
    this.ensureRunning();
    const ctx = this.context;
    this.menuMute.gain.cancelScheduledValues(ctx.currentTime);
    this.menuMute.gain.setTargetAtTime(0, ctx.currentTime, 0.08);
    const perf = this.perfNow();
    this.mapper.sample(perf, true);
    // Beat 0 is heard ~1 s from now.
    this.metroClock.run(-1000, this.mapper.heardCtxAt(perf));
    this.metroBeatMs = 60000 / Math.max(20, Math.min(400, bpm || 120));
    this.metroNext = 0;
    this.metroTick();
    this.metroTimer = setInterval(() => this.metroTick(), 25);
    return this.metroClock;
  }

  private metroTick(): void {
    const ctx = this.context;
    const now = ctx.currentTime;
    const horizon = now + 0.2;
    this.metroSources = this.metroSources.filter((s) => s.at > now - 0.1);
    for (;;) {
      const at = this.metroClock.ctxAtSong(this.metroNext * this.metroBeatMs);
      if (at > horizon) break;
      if (at >= now + 0.002) {
        const src = ctx.createBufferSource();
        src.buffer = this.sfx.get(this.metroNext % 4 === 0 ? "click-hi" : "click-lo")!;
        src.connect(this.master);
        src.start(at);
        this.metroSources.push({ src, at });
      }
      this.metroNext++;
    }
  }

  stopMetronome(): void {
    if (!this.metroTimer) return;
    clearInterval(this.metroTimer);
    this.metroTimer = null;
    this.metroClock.hold(this.metroClock.nowMs());
    for (const s of this.metroSources) {
      try {
        s.src.stop();
      } catch {
        /* not started */
      }
    }
    this.metroSources = [];
    const t = this.context.currentTime;
    this.menuMute.gain.cancelScheduledValues(t);
    this.menuMute.gain.setTargetAtTime(1, t, 0.2);
  }
}
