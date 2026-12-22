/**
 * Beatrix — the menu character (the player's own art, design/character/beatrix-sheet.png).
 *
 * Poses: the MAIN IDLE art is the high-res keytar.webp (+ keytar-blink.webp); the other
 * four were cut out of the pose sheet (alpha from the sheet, region from isnet-anime,
 * labels/badges/effects removed, waifu2x 2×): tools/character/beatrix_poses.py.
 *
 * All poses are drawn at the same scale on the sheet, so one factor (K) maps a pose
 * pixel to an idle-art pixel; each pose knows where its eyes (and feet) are, which is
 * what the framings below anchor on:
 *  - "stage" (home/title, full body): full-body poses stand on the same floor; poses cut
 *    at the thighs (READY, MISS, VICTORY) come a little closer to the camera with their
 *    cut on the floor line, so nothing floats.
 *  - "bust" (gameplay): head-to-hips window with a soft fade at the bottom; every pose
 *    keeps the head in place (eye anchored), so swaps read as the same girl reacting.
 *  - "solo": one pose filling its own box (library peek, results).
 *
 * Motion is CSS only (breathing, pose crossfade + small hop, FX) — compositor-friendly
 * transforms and opacity, no per-frame JS — and stops with reduced motion (OS setting or
 * the app's .reduce-motion / .lm-still classes). Colours follow the accent variables.
 */
import idleUrl from "./keytar.webp";
import blinkUrl from "./keytar-blink.webp";
import readyUrl from "./beatrix-ready.webp";
import feverUrl from "./beatrix-fever.webp";
import missUrl from "./beatrix-miss.webp";
import victoryUrl from "./beatrix-victory.webp";

export type BeatrixPose = "idle" | "ready" | "fever" | "miss" | "victory";
export type BeatrixFrame = "stage" | "bust";

export interface PoseArt {
  url: string;
  /** image size (px) */
  w: number;
  h: number;
  /** midpoint between the eyes (image px) */
  eye: readonly [number, number];
  /** y of the soles when the pose shows the feet; undefined = cut at the thighs */
  foot?: number;
  /** extra scale so the head matches the idle art (FEVER is drawn a bit smaller on the sheet) */
  fit?: number;
}

/** Idle art (keytar.webp) — the reference frame. */
export const IDLE_ART = { w: 637, h: 1067 } as const;
/** Blink overlay rectangle inside the idle art. */
export const BLINK_RECT = { x: 230, y: 109, w: 121, h: 56 } as const;

export const BEATRIX: Readonly<Record<BeatrixPose, PoseArt>> = {
  idle: { url: idleUrl, w: 637, h: 1067, eye: [293, 129], foot: 1062 },
  ready: { url: readyUrl, w: 665, h: 855, eye: [303, 150] },
  fever: { url: feverUrl, w: 578, h: 897, eye: [278, 159], foot: 885, fit: 1.15 },
  miss: { url: missUrl, w: 558, h: 818, eye: [240, 157] },
  victory: { url: victoryUrl, w: 575, h: 958, eye: [215, 292] },
};

/** Sheet pose pixel → idle-art pixel (same drawing scale on the sheet; idle art is the 1067 px re-cut). */
export const POSE_SCALE = 0.844;
/** Stage framing: how much closer the thigh-cut poses come (×) so their cut sits on the floor. */
export const STAGE_PUSH = 1.4;
/** Bust framing: visible window height in idle-art px (head → hips, plus BUST_TOP of headroom); the bottom ~30 % fades out. */
export const BUST_H = 740;
/** Headroom above the idle art's top in the bust window (hair tips of livelier poses). */
export const BUST_TOP = 40;

export interface Box {
  x: number;
  y: number;
  w: number;
  h: number;
}

/** Where a pose sits inside a framing, in idle-art px (the frame box is IDLE_ART.w × frameHeight(frame)). */
export function placePose(p: BeatrixPose, frame: BeatrixFrame): Box {
  const a = BEATRIX[p];
  const top = frame === "bust" ? BUST_TOP : 0;
  if (p === "idle") return { x: 0, y: top, w: IDLE_ART.w, h: IDLE_ART.h };
  const ref = BEATRIX.idle.eye;
  const fit = a.fit ?? 1;
  if (frame === "bust") {
    const s = POSE_SCALE * fit;
    return { x: ref[0] - a.eye[0] * s, y: top + ref[1] - a.eye[1] * s, w: a.w * s, h: a.h * s };
  }
  if (a.foot !== undefined) {
    // full body: same floor as the idle art
    const s = POSE_SCALE * fit;
    return { x: ref[0] - a.eye[0] * s, y: BEATRIX.idle.foot! - a.foot * s, w: a.w * s, h: a.h * s };
  }
  // cut at the thighs: closer to the camera, the cut just below the floor line
  const s = POSE_SCALE * STAGE_PUSH * fit;
  const bottom = IDLE_ART.h * 1.02;
  return { x: ref[0] - a.eye[0] * s, y: bottom - a.h * s, w: a.w * s, h: a.h * s };
}

export function frameHeight(frame: BeatrixFrame): number {
  return frame === "bust" ? BUST_H : IDLE_ART.h;
}

const pct = (v: number, of: number): string => `${((v / of) * 100).toFixed(3)}%`;

/** Absolutely positioned layer for a pose inside a frame (percent geometry, so it scales with the box). */
export function poseLayer(p: BeatrixPose, frame: BeatrixFrame, withLids = false): HTMLElement {
  const box = placePose(p, frame);
  const fh = frameHeight(frame);
  const layer = document.createElement("div");
  layer.className = "lm-bx__layer";
  layer.dataset.p = p;
  layer.style.cssText = `left:${pct(box.x, IDLE_ART.w)};top:${pct(box.y, fh)};width:${pct(box.w, IDLE_ART.w)};height:${pct(box.h, fh)};`;
  layer.append(artImg(BEATRIX[p].url));
  if (withLids && p === "idle") layer.append(blinkLids());
  return layer;
}

/** Closed-eye overlay for the idle art (place inside a layer that spans the idle art). */
export function blinkLids(): HTMLImageElement {
  const lids = artImg(blinkUrl, "lm-bx__lids");
  lids.style.cssText = `left:${pct(BLINK_RECT.x, IDLE_ART.w)};top:${pct(BLINK_RECT.y, IDLE_ART.h)};width:${pct(BLINK_RECT.w, IDLE_ART.w)};height:${pct(BLINK_RECT.h, IDLE_ART.h)};`;
  return lids;
}

export function artImg(src: string, cls = "lm-bx__img"): HTMLImageElement {
  const img = document.createElement("img");
  img.className = cls;
  img.src = src;
  img.alt = "";
  img.decoding = "async";
  img.draggable = false;
  return img;
}

/** Resolves once every <img> inside `el` is decoded (never rejects; capped by `maxMs`). */
export function decodeImages(el: HTMLElement, maxMs = 2500): Promise<void> {
  const imgs = Array.from(el.querySelectorAll("img"));
  const all = Promise.all(imgs.map((i) => (typeof i.decode === "function" ? i.decode().catch(() => undefined) : Promise.resolve())));
  return Promise.race([all.then(() => undefined), new Promise<void>((r) => setTimeout(r, maxMs))]);
}

/** Purely decorative effect sprites (CSS animated): notes for FEVER, drops for MISS, confetti for VICTORY, a twinkle for READY. */
function fxLayer(): HTMLElement {
  const fx = document.createElement("div");
  fx.className = "lm-bx__fx";
  const glow = document.createElement("span");
  glow.className = "lm-bx__glow";
  const ring = document.createElement("span");
  ring.className = "lm-bx__ring";
  fx.append(glow, ring);
  const notes = document.createElement("span");
  notes.className = "lm-bx__notes";
  for (const g of ["♪", "♫", "♬", "♪"]) {
    const n = document.createElement("i");
    n.textContent = g;
    notes.append(n);
  }
  const sweat = document.createElement("span");
  sweat.className = "lm-bx__sweat";
  for (let i = 0; i < 3; i++) sweat.append(document.createElement("i"));
  const confetti = document.createElement("span");
  confetti.className = "lm-bx__confetti";
  for (let i = 0; i < 10; i++) confetti.append(document.createElement("i"));
  const twinkle = document.createElement("span");
  twinkle.className = "lm-bx__twinkle";
  twinkle.append(document.createElement("i"), document.createElement("i"));
  fx.append(notes, sweat, confetti, twinkle);
  return fx;
}

export interface BeatrixHandle {
  el: HTMLElement;
  /** Resolves when every pose image is decoded (call before gameplay starts). */
  ready: Promise<void>;
  readonly current: BeatrixPose;
  /** Switch pose; with `holdMs` it returns to `base` afterwards. */
  pose(p: BeatrixPose, holdMs?: number): void;
  /** Pose to return to after a held pose (default idle). */
  setBase(p: BeatrixPose): void;
  destroy(): void;
}

export interface BeatrixOptions {
  frame: "bust" | "solo";
  /** Poses to build (bust); solo uses the first one. */
  poses: BeatrixPose[];
  cls?: string;
}

/**
 * A self-contained Beatrix: "bust" (gameplay side figure, poses layered and crossfaded)
 * or "solo" (one pose, e.g. library / results). No JS animation loop.
 */
export function createBeatrix(opts: BeatrixOptions): BeatrixHandle {
  const el = document.createElement("div");
  el.className = `lm-bx lm-bx--${opts.frame}${opts.cls ? ` ${opts.cls}` : ""}`;
  el.setAttribute("aria-hidden", "true");
  el.setAttribute("data-lm-ignore", "");
  const first = opts.poses[0] ?? "idle";
  el.dataset.pose = first;

  const fx = fxLayer();
  const hop = document.createElement("div");
  hop.className = "lm-bx__hop";
  const body = document.createElement("div");
  body.className = "lm-bx__body";
  hop.append(body);

  if (opts.frame === "solo") {
    const a = BEATRIX[first];
    el.style.aspectRatio = `${a.w} / ${a.h}`;
    const layer = document.createElement("div");
    layer.className = "lm-bx__layer";
    layer.dataset.p = first;
    layer.style.cssText = "left:0;top:0;width:100%;height:100%;";
    layer.append(artImg(a.url));
    body.append(layer);
    el.append(fx, hop);
  } else {
    el.style.aspectRatio = `${IDLE_ART.w} / ${BUST_H}`;
    const win = document.createElement("div");
    win.className = "lm-bx__window";
    for (const p of opts.poses) body.append(poseLayer(p, "bust", true));
    win.append(hop);
    el.append(fx, win);
  }

  let current: BeatrixPose = first;
  let base: BeatrixPose = first;
  let timer = 0;
  let hopAnim: Animation | null = null;
  const back = (): void => {
    timer = 0;
    set(base);
  };
  const stillNow = (): boolean =>
    document.documentElement.classList.contains("reduce-motion") ||
    document.documentElement.classList.contains("lm-still") ||
    (typeof matchMedia === "function" && matchMedia("(prefers-reduced-motion: reduce)").matches);
  const set = (p: BeatrixPose): void => {
    if (p === current) return;
    current = p;
    el.dataset.pose = p;
    if (stillNow()) return;
    // small hop on every swap (restartable, no allocation after the first)
    if (!hopAnim) {
      hopAnim = hop.animate(
        [
          { transform: "translate3d(0,0,0) scale(1)" },
          { transform: "translate3d(0,-2.2%,0) scale(1.015,0.99)", offset: 0.35 },
          { transform: "translate3d(0,0,0) scale(1)" },
        ],
        { duration: 300, easing: "cubic-bezier(.2,.8,.2,1)" },
      );
    } else {
      hopAnim.currentTime = 0;
      hopAnim.play();
    }
  };

  return {
    el,
    ready: decodeImages(el),
    get current() {
      return current;
    },
    pose(p, holdMs) {
      if (timer) {
        clearTimeout(timer);
        timer = 0;
      }
      set(p);
      if (holdMs && holdMs > 0) timer = window.setTimeout(back, holdMs);
    },
    setBase(p) {
      base = p;
      if (!timer) set(p);
    },
    destroy() {
      if (timer) clearTimeout(timer);
      timer = 0;
      hopAnim?.cancel();
      el.remove();
    },
  };
}
