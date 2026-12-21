/**
 * Audio module entry (docs/ARCHITECTURE.md §9): createAudioEngine().
 * See engine.ts (graph, scheduling), clock.ts (song clock) and sfx.ts (synth).
 */

import type { AudioEngine } from "../contracts";
import { WebAudioEngine } from "./engine";

export { WebAudioEngine } from "./engine";
export { AnchoredClock, OutputMapper, type ClockContext } from "./clock";
export { synthesizeSfx, SFX_PEAK, type SynthName } from "./sfx";

/** One engine per app (one AudioContext). Call `unlock()` from the first user gesture. */
export function createAudioEngine(): AudioEngine {
  return new WebAudioEngine();
}
