/**
 * Safety net (Agent 4): used only if createRenderer() throws (e.g. no WebGL2).
 * Draws nothing — the #stage CSS gradient stays visible — but keeps the app
 * navigable. Lane layout mirrors a centred playfield so input still maps.
 */

import type { LaneLayout, PlayController, Renderer } from "@/contracts";

export function createFallbackRenderer(canvas: HTMLCanvasElement): Renderer {
  const layout: LaneLayout = { lanes: 4, left: 0, width: 0, hitLineY: 0, height: 0 };
  const relayout = (ctrl: PlayController | null): void => {
    const w = innerWidth;
    const h = innerHeight;
    layout.lanes = ctrl ? ctrl.chart.lanes : 4;
    layout.width = Math.min(w * 0.62, h * (layout.lanes === 6 ? 1.5 : 1.1));
    layout.left = (w - layout.width) / 2;
    layout.hitLineY = h * 0.84;
    layout.height = h;
  };
  let ctrl: PlayController | null = null;
  relayout(null);
  return {
    canvas,
    scenes: [],
    setScene() {},
    setDim() {},
    frame() {},
    beginPlay(c) {
      ctrl = c;
      relayout(c);
    },
    setPlayFrame() {},
    endPlay() {
      ctrl = null;
    },
    laneLayout: () => layout,
    effect() {},
    setQuality() {},
    resize() {
      relayout(ctrl);
    },
    stats: () => ({ drawCalls: 0, particles: 0 }),
  };
}
