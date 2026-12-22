/**
 * Editor playback (browser): plays the decoded song on the app's AudioContext
 * at 0.5/0.75/1× from any position, and schedules hitsounds + metronome clicks
 * sample-accurately with a small look-ahead. Independent from AudioEngine's
 * song voice (the real PlayController is only used for test-play).
 */

import { synthesizeSfx, type SynthName } from "@/audio";

export interface TickProvider {
  /** Emit sounds whose song time lies in [fromMs, toMs). */
  events(fromMs: number, toMs: number, emit: (ms: number, sound: SynthName, volume: number) => void): void;
}

const LOOKAHEAD_MS = 160;
const START_DELAY_S = 0.04;

export class EditorPlayer {
  readonly ctx: AudioContext;
  private buffer: AudioBuffer | null = null;
  private src: AudioBufferSourceNode | null = null;
  private readonly musicGain: GainNode;
  private readonly sfxGain: GainNode;
  private readonly sfx = new Map<SynthName, AudioBuffer>();
  private scheduled: AudioBufferSourceNode[] = [];
  private anchorCtx = 0;
  private anchorMs = 0;
  private pausedAt = 0;
  private schedCursor = 0;
  private timer = 0;
  rate = 1;
  playing = false;
  provider: TickProvider | null = null;
  onEnded: (() => void) | null = null;

  constructor(ctx: AudioContext) {
    this.ctx = ctx;
    this.musicGain = ctx.createGain();
    this.sfxGain = ctx.createGain();
    this.musicGain.connect(ctx.destination);
    this.sfxGain.connect(ctx.destination);
    const data = synthesizeSfx(ctx.sampleRate);
    for (const k of Object.keys(data) as SynthName[]) {
      const s = data[k];
      const b = ctx.createBuffer(1, s.length, ctx.sampleRate);
      b.getChannelData(0).set(s);
      this.sfx.set(k, b);
    }
  }

  setVolumes(music: number, sfx: number): void {
    this.musicGain.gain.value = Math.max(0, music);
    this.sfxGain.gain.value = Math.max(0, sfx);
  }

  setBuffer(b: AudioBuffer | null): void {
    this.stop();
    this.buffer = b;
    this.pausedAt = 0;
  }

  get durationMs(): number {
    return this.buffer ? this.buffer.duration * 1000 : 0;
  }

  private latencySec(): number {
    const c = this.ctx as AudioContext & { outputLatency?: number };
    return (c.outputLatency || 0) + (c.baseLatency || 0);
  }

  /** Current song position as heard (ms). */
  positionMs(): number {
    if (!this.playing) return this.pausedAt;
    const t = this.ctx.currentTime - this.latencySec() - this.anchorCtx;
    const ms = this.anchorMs + Math.max(0, t) * 1000 * this.rate;
    return Math.min(ms, this.durationMs);
  }

  /** Context time at which song time `ms` is heard (while playing). */
  private ctxAt(ms: number): number {
    return this.anchorCtx + (ms - this.anchorMs) / 1000 / this.rate;
  }

  play(fromMs = this.pausedAt): void {
    if (!this.buffer) return;
    this.stopSource();
    if (this.ctx.state !== "running") void this.ctx.resume().catch(() => undefined);
    const from = Math.max(0, Math.min(fromMs, this.durationMs - 1));
    const src = this.ctx.createBufferSource();
    src.buffer = this.buffer;
    src.playbackRate.value = this.rate;
    src.connect(this.musicGain);
    const when = this.ctx.currentTime + START_DELAY_S;
    src.start(when, from / 1000);
    src.onended = () => {
      if (this.src === src) {
        this.pausedAt = this.durationMs;
        this.playing = false;
        this.src = null;
        this.stopTimer();
        this.onEnded?.();
      }
    };
    this.src = src;
    this.anchorCtx = when;
    this.anchorMs = from;
    this.schedCursor = from;
    this.playing = true;
    this.pump();
    this.stopTimer();
    this.timer = window.setInterval(() => this.pump(), 40);
  }

  pause(): void {
    if (!this.playing) return;
    this.pausedAt = this.positionMs();
    this.stop(false);
  }

  /** Stop playback; keeps (or resets) the paused position. */
  stop(resetPos = false): void {
    this.stopSource();
    this.playing = false;
    this.stopTimer();
    if (resetPos) this.pausedAt = 0;
  }

  seek(ms: number): void {
    const t = Math.max(0, Math.min(ms, this.durationMs));
    if (this.playing) this.play(t);
    else this.pausedAt = t;
  }

  setRate(r: number): void {
    if (r === this.rate) return;
    const pos = this.positionMs();
    this.rate = r;
    if (this.playing) this.play(pos);
  }

  /** Re-schedule clicks (after the chart changed under the playhead). */
  resync(): void {
    if (!this.playing) return;
    for (const s of this.scheduled) {
      try {
        s.stop();
      } catch {
        /* */
      }
    }
    this.scheduled = [];
    this.schedCursor = this.positionMs() + 30;
    this.pump();
  }

  /** Fire a sound now (tap feedback, tap tempo). */
  click(sound: SynthName, volume = 1): void {
    const b = this.sfx.get(sound);
    if (!b) return;
    const s = this.ctx.createBufferSource();
    s.buffer = b;
    const g = this.ctx.createGain();
    g.gain.value = volume;
    s.connect(g);
    g.connect(this.sfxGain);
    s.start();
  }

  /** Schedule look-ahead events. Called from the frame loop and a timer. */
  pump(): void {
    if (!this.playing || !this.provider) return;
    const until = this.positionMs() + LOOKAHEAD_MS * this.rate;
    if (until <= this.schedCursor) return;
    const from = this.schedCursor;
    this.schedCursor = until;
    const now = this.ctx.currentTime;
    this.provider.events(from, until, (ms, sound, vol) => {
      const b = this.sfx.get(sound);
      if (!b) return;
      const at = this.ctxAt(ms);
      if (at < now - 0.005) return;
      const s = this.ctx.createBufferSource();
      s.buffer = b;
      const g = this.ctx.createGain();
      g.gain.value = vol;
      s.connect(g);
      g.connect(this.sfxGain);
      s.start(Math.max(now, at));
      s.onended = () => {
        const i = this.scheduled.indexOf(s);
        if (i >= 0) this.scheduled.splice(i, 1);
        g.disconnect();
      };
      this.scheduled.push(s);
    });
  }

  private stopSource(): void {
    if (this.src) {
      const s = this.src;
      this.src = null;
      try {
        s.onended = null;
        s.stop();
        s.disconnect();
      } catch {
        /* */
      }
    }
    for (const s of this.scheduled) {
      try {
        s.stop();
      } catch {
        /* */
      }
    }
    this.scheduled = [];
  }

  private stopTimer(): void {
    if (this.timer) clearInterval(this.timer);
    this.timer = 0;
  }

  dispose(): void {
    this.stop();
    this.musicGain.disconnect();
    this.sfxGain.disconnect();
  }
}
