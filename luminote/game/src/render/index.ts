// STUB (lead) — Agent 3 replaces this with the real WebGL2 renderer.
import type { LaneLayout, Renderer } from "../contracts";

export function createRenderer(canvas: HTMLCanvasElement): Renderer {
  const gl = canvas.getContext("webgl2");
  const layout: LaneLayout = { lanes: 4, left: 0, width: 0, hitLineY: 0, height: 0 };
  return {
    canvas,
    scenes: [],
    setScene() {},
    setDim() {},
    frame() {
      if (!gl) return;
      gl.clearColor(0.04, 0.03, 0.12, 1);
      gl.clear(gl.COLOR_BUFFER_BIT);
    },
    beginPlay() {},
    endPlay() {},
    laneLayout: () => layout,
    effect() {},
    setQuality() {},
    resize() {
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      canvas.width = Math.round(innerWidth * dpr);
      canvas.height = Math.round(innerHeight * dpr);
    },
    stats: () => ({ drawCalls: 0, particles: 0 }),
  };
}
