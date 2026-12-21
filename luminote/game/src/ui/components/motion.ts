/**
 * Motion system: easing curves and durations are defined ONCE here and injected
 * into CSS as variables (--ease-out, --dur-base, …) by installUi(). Every
 * animation only touches transform / opacity (compositor friendly) and honours
 * reduce-motion, animation intensity and reduce-flashing.
 */

export const EASE = {
  /** expo-out: entrances, reveals */
  out: "cubic-bezier(0.16, 1, 0.3, 1)",
  /** smooth in-out: panels, transitions */
  inOut: "cubic-bezier(0.65, 0, 0.35, 1)",
  /** accelerate: exits */
  in: "cubic-bezier(0.55, 0, 0.75, 0.1)",
  /** soft back: pops, badges */
  back: "cubic-bezier(0.34, 1.56, 0.64, 1)",
  /** gentle settle */
  soft: "cubic-bezier(0.22, 1, 0.36, 1)",
} as const;

export const DUR = { fast: 180, base: 320, slow: 600, reveal: 900 } as const;

export function easingCss(): string {
  return (
    `--ease-out:${EASE.out};--ease-inout:${EASE.inOut};--ease-in:${EASE.in};--ease-back:${EASE.back};--ease-soft:${EASE.soft};` +
    `--dur-fast:${DUR.fast}ms;--dur-base:${DUR.base}ms;--dur-slow:${DUR.slow}ms;`
  );
}

let intensity = 1;
let reduceMotion = false;
let reduceFlashing = false;

export function setMotionPrefs(p: { intensity: number; reduceMotion: boolean; reduceFlashing: boolean }): void {
  intensity = Math.max(0, Math.min(1, p.intensity));
  reduceMotion = p.reduceMotion;
  reduceFlashing = p.reduceFlashing;
}

/** 0 when reduce-motion, else the animation intensity 0..1. */
export function motion(): number {
  return reduceMotion ? 0 : intensity;
}
export function isReducedMotion(): boolean {
  return reduceMotion || intensity <= 0.02;
}
export function noFlash(): boolean {
  return reduceFlashing;
}

/** Distance scaling: keeps some motion at low intensity so UI still feels alive. */
export function dist(v: number): number {
  return v * (0.3 + 0.7 * motion());
}

// --- flash limiter: at most 3 big flashes per second, none with reduceFlashing ---
const flashTimes: number[] = [];
export function allowFlash(now = performance.now()): boolean {
  if (reduceFlashing) return false;
  while (flashTimes.length && now - flashTimes[0]! > 1000) flashTimes.shift();
  if (flashTimes.length >= 3) return false;
  flashTimes.push(now);
  return true;
}

type Frames = Keyframe[];

/** Strip transform/filter keys so the animation is a pure fade (reduce motion). */
function fadeOnly(frames: Frames): Frames {
  return frames.map((f) => {
    const o: Keyframe = {};
    if (f.opacity !== undefined) o.opacity = f.opacity;
    if (f.offset !== undefined) o.offset = f.offset;
    return o;
  });
}

export interface AnimOpts {
  duration: number;
  delay?: number;
  easing?: string;
  fill?: FillMode;
  /** Keep transforms even with reduce motion (e.g. progress bars). */
  essential?: boolean;
}

/** WAAPI wrapper. Resolves when finished or cancelled (never rejects). */
export function anim(el: Element, frames: Frames, o: AnimOpts): Promise<void> {
  const reduce = isReducedMotion() && !o.essential;
  const a = el.animate(reduce ? fadeOnly(frames) : frames, {
    duration: Math.max(1, reduce ? Math.min(o.duration, 220) : o.duration),
    delay: reduce ? Math.min(o.delay ?? 0, 120) : o.delay ?? 0,
    easing: o.easing ?? EASE.out,
    fill: o.fill ?? "backwards",
  });
  return a.finished.then(
    () => undefined,
    () => undefined,
  );
}

/** Raw Animation (for reusable, restartable animations such as HUD pops). */
export function makeAnim(el: Element, frames: Frames, duration: number, easing: string = EASE.out): Animation {
  const a = el.animate(frames, { duration, easing, fill: "both" });
  a.pause();
  a.currentTime = duration; // rest at the end state
  return a;
}

export function restart(a: Animation): void {
  a.currentTime = 0;
  a.play();
}

/**
 * Staggered entrance for every `[data-in]` descendant, in DOM order.
 * data-in = up | down | left | right | scale | fade ; data-d = extra delay ms.
 */
export function staggerIn(root: HTMLElement, base = 40, step = 45): Promise<void> {
  const items = root.querySelectorAll<HTMLElement>("[data-in]");
  const d = dist(1);
  const ps: Promise<void>[] = [];
  let i = 0;
  for (const el of items) {
    const kind = el.dataset.in ?? "up";
    const extra = Number(el.dataset.d ?? 0);
    let from = "translate3d(0,0,0)";
    if (kind === "up") from = `translate3d(0,${1.6 * d}rem,0)`;
    else if (kind === "down") from = `translate3d(0,${-1.6 * d}rem,0)`;
    else if (kind === "left") from = `translate3d(${-2.4 * d}rem,0,0)`;
    else if (kind === "right") from = `translate3d(${2.4 * d}rem,0,0)`;
    else if (kind === "scale") from = `scale(${1 - 0.08 * d})`;
    ps.push(
      anim(el, [{ opacity: 0, transform: from }, { opacity: 1, transform: "none" }], {
        duration: 560,
        delay: base + Math.min(i, 14) * step + extra,
        easing: EASE.out,
      }),
    );
    i++;
  }
  return Promise.all(ps).then(() => undefined);
}

export function fadeOutScreen(el: HTMLElement, dir: "up" | "down" | "none" = "none"): Promise<void> {
  const d = dist(1);
  const to = dir === "up" ? `translate3d(0,${-1 * d}rem,0)` : dir === "down" ? `translate3d(0,${1 * d}rem,0)` : `scale(${1 - 0.02 * d})`;
  return anim(el, [{ opacity: 1, transform: "none" }, { opacity: 0, transform: to }], {
    duration: 220,
    easing: EASE.in,
    fill: "forwards",
  });
}
