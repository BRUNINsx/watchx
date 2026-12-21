// STUB (lead) — Agent 2 replaces this with the real WebAudio engine.
import type { AudioEngine, SongClock } from "../contracts";

export function createAudioEngine(): AudioEngine {
  const ctx = new AudioContext({ latencyHint: "interactive" });
  const silentClock: SongClock = { nowMs: () => 0, perfToSongMs: () => 0, playing: false, rate: 1 };
  return {
    context: ctx,
    unlock: async () => { if (ctx.state !== "running") await ctx.resume(); },
    load: async (url) => ctx.decodeAudioData(await (await fetch(url)).arrayBuffer()),
    playSong: () => silentClock,
    pauseSong() {},
    resumeSong() {},
    stopSong() {},
    playPreview: async () => {},
    stopPreview() {},
    playMenuMusic: async () => {},
    stopMenuMusic() {},
    setMenuDuck() {},
    playSfx() {},
    setVolumes() {},
    menuBeat: () => null,
    energy: () => 0,
    latencyInfo: () => ({ baseLatencyMs: 0, outputLatencyMs: 0, sampleRate: ctx.sampleRate }),
    startMetronome: () => silentClock,
    stopMetronome() {},
  };
}
