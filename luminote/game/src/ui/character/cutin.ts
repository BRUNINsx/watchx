/**
 * READY cut-in: when a song is started from the library, Beatrix leans in from the
 * right with her wink + peace sign over an accent band, riding the "zoom" screen
 * transition (it is gone before the gameplay lead-in ends, ≥ 2 s before the first note).
 * Purely decorative: transform/opacity animations only, skipped with reduced motion,
 * reduced effects or low-fx.
 */
import { isReducedMotion } from "../components/motion";
import { BEATRIX, createBeatrix } from "./beatrix";

let warm: HTMLImageElement | null = null;

/** Decode the READY art ahead of time (call when the library opens). */
export function preloadReady(): void {
  if (warm) return;
  warm = new Image();
  warm.decoding = "async";
  warm.src = BEATRIX.ready.url;
  void warm.decode?.().catch(() => undefined);
}

export function readyCutIn(): void {
  const root = document.documentElement;
  if (isReducedMotion() || root.classList.contains("reduce-effects") || root.classList.contains("lm-lowfx") || root.classList.contains("lm-still")) return;
  const host = document.getElementById("overlay") ?? document.body;
  const bx = createBeatrix({ frame: "solo", poses: ["ready"], cls: "lm-cutin__bx" });
  const el = document.createElement("div");
  el.className = "lm-cutin";
  el.setAttribute("aria-hidden", "true");
  const band = document.createElement("span");
  band.className = "lm-cutin__band";
  const line = document.createElement("span");
  line.className = "lm-cutin__line";
  el.append(band, line, bx.el);
  host.append(el);

  const T = 950;
  const opts = (delay = 0): KeyframeAnimationOptions => ({ duration: T, delay, easing: "linear", fill: "both" });
  band.animate(
    [
      { transform: "translate3d(60%,0,0) skewX(-16deg)", opacity: 0 },
      { transform: "translate3d(0,0,0) skewX(-16deg)", opacity: 1, offset: 0.22, easing: "cubic-bezier(.2,.8,.2,1)" },
      { transform: "translate3d(-4%,0,0) skewX(-16deg)", opacity: 1, offset: 0.72 },
      { transform: "translate3d(-40%,0,0) skewX(-16deg)", opacity: 0 },
    ],
    opts(),
  );
  line.animate(
    [
      { transform: "translate3d(80%,0,0) skewX(-16deg)", opacity: 0 },
      { transform: "translate3d(0,0,0) skewX(-16deg)", opacity: 1, offset: 0.26 },
      { transform: "translate3d(-6%,0,0) skewX(-16deg)", opacity: 0.8, offset: 0.7 },
      { transform: "translate3d(-60%,0,0) skewX(-16deg)", opacity: 0 },
    ],
    opts(30),
  );
  const a = bx.el.animate(
    [
      { transform: "translate3d(45%,3%,0) rotate(4deg)", opacity: 0 },
      { transform: "translate3d(0,0,0) rotate(0)", opacity: 1, offset: 0.26, easing: "cubic-bezier(.2,.9,.25,1.1)" },
      { transform: "translate3d(-3%,0,0) rotate(-0.5deg)", opacity: 1, offset: 0.74, easing: "cubic-bezier(.55,0,.75,.1)" },
      { transform: "translate3d(-14%,0,0) rotate(-2deg)", opacity: 0 },
    ],
    opts(40),
  );
  let gone = false;
  const done = (): void => {
    if (gone) return;
    gone = true;
    bx.destroy();
    el.remove();
  };
  void a.finished.then(done, done);
  window.setTimeout(done, T + 400);
}
