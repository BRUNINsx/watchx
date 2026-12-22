/**
 * Chart editor module (Agent 4 — Engenharia).
 *
 * Register in place of the UI placeholder:
 *   import { createEditorScreen } from "@/editor";
 *   router.register({ editor: createEditorScreen(ctx) });
 */

import type { AppContext, Screen } from "@/contracts";
import { EditorScreen } from "./screen";

export function createEditorScreen(ctx: AppContext): Screen {
  return new EditorScreen(ctx);
}

export { EditorScreen } from "./screen";
export { estimateBpm, estimateBpmFromEnvelope, onsetEnvelope, TapTempo, type BpmEstimate } from "./bpm";
export { ChartDoc, History, SNAPS, snapBeat, stepBeat, snapMs, chartStats, blankChart } from "./model";
export { Peaks, encodeWav } from "./audio-utils";
