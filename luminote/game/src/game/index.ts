/**
 * Gameplay module entry (docs/ARCHITECTURE.md §9): createPlayController().
 *
 * Usage (play screen):
 *   const ctrl = ctx.createPlay(opts);
 *   ctrl.attachInput(playSurfaceEl, () => renderer.laneLayout());
 *   ctrl.onEvent((e) => renderer.effect(e));      // events are pooled: copy to keep
 *   ctrl.onFinish((r) => router.go("results", r));
 *   await ctrl.start();
 *   // every frame: const frame = ctrl.tick();   (renderer reads ctrl.forEachVisibleNote)
 *   // pause menu: ctrl.pause() … countdown … ctrl.resume();  leaving: ctrl.dispose()
 */

import type { AudioEngine, PlayController, PlayOptions } from "../contracts";
import { PlayControllerImpl } from "./play-controller";

export { PlayControllerImpl, OUTRO_MS, VISIBLE_PAST_MS, EDGE_MARGIN_LANES } from "./play-controller";

export function createPlayController(audio: AudioEngine, opts: PlayOptions): PlayController {
  return new PlayControllerImpl(audio, opts);
}
