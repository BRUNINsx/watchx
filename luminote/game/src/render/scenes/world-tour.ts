/**
 * world-tour — the menu's fixed theme. Not a shader of its own: the renderer
 * draws the landscape scenes below one at a time (two while crossfading), with
 * a slow cinematic camera (push-in / pull-out + lateral drift) per landscape.
 * The schedule is a pure function of wall-clock seconds so every screen that
 * shows the menu agrees on where the tour is.
 */

/** Landscape order (alternates warm/cool and day/night so consecutive stops contrast). */
export const TOUR_IDS = [
  "fuji-dawn",
  "sahara-dusk",
  "aurora-fjord",
  "aegean-coast",
  "rio-bay",
  "savanna-sunset",
  "alpine-lake",
  "amazon-mist",
] as const;

/** Seconds each landscape is fully on screen, then the crossfade length. */
export const TOUR_HOLD = 22;
export const TOUR_FADE = 4.5;
export const TOUR_STEP = TOUR_HOLD + TOUR_FADE;
const N = TOUR_IDS.length;
const LIFE = TOUR_STEP + TOUR_FADE; // a stop is visible from its fade-in to the end of its fade-out

export interface TourState {
  /** Index (into TOUR_IDS) of the landscape fading out / showing. */
  a: number;
  /** Index of the landscape fading in (== a when not crossfading). */
  b: number;
  /** 0 → only a, 1 → only b (already eased). */
  mix: number;
  /** Camera for a and b: zoom, uv dx, uv dy. */
  camA: [number, number, number];
  camB: [number, number, number];
}

function smooth(t: number): number {
  const x = Math.min(Math.max(t, 0), 1);
  return x * x * x * (x * (x * 6 - 15) + 10);
}

/** Camera for landscape index i, `age` seconds after it began fading in. */
function camera(i: number, age: number, out: [number, number, number]): void {
  const u = Math.min(Math.max(age / LIFE, 0), 1);
  const s = smooth(u) * 0.7 + u * 0.3;
  const zoomIn = i % 2 === 0;
  const dir = i % 4 < 2 ? 1 : -1;
  // gentle Ken Burns: 1.00 ↔ 1.07, lateral drift ±1.6 % of the width, a hint of rise
  out[0] = zoomIn ? 1.0 + 0.07 * s : 1.07 - 0.07 * s;
  out[1] = dir * 0.016 * (s - 0.5) * 2;
  out[2] = 0.006 * (s - 0.5);
  // the outgoing stop keeps pushing in a little faster while it dissolves
  const out01 = (age - TOUR_STEP) / TOUR_FADE;
  if (out01 > 0) out[0] += 0.025 * smooth(out01);
}

/** Fills `st` for wall-clock time `t` (seconds). Allocation-free. */
export function tourState(t: number, st: TourState): TourState {
  const tt = ((t % (N * TOUR_STEP)) + N * TOUR_STEP) % (N * TOUR_STEP);
  const k = Math.floor(tt / TOUR_STEP);
  const local = tt - k * TOUR_STEP; // 0..STEP: hold, then fade to next
  st.a = k % N;
  if (local > TOUR_HOLD) {
    st.b = (k + 1) % N;
    st.mix = smooth((local - TOUR_HOLD) / TOUR_FADE);
  } else {
    st.b = st.a;
    st.mix = 0;
  }
  // stop k began fading in TOUR_FADE before its own hold started
  camera(st.a, local + TOUR_FADE, st.camA);
  camera(st.b, st.b === st.a ? local + TOUR_FADE : local - TOUR_HOLD, st.camB);
  return st;
}

/** Seconds until the next crossfade starts (≤ 0 while one is running). */
export function tourTimeToNextFade(t: number): number {
  const tt = ((t % (N * TOUR_STEP)) + N * TOUR_STEP) % (N * TOUR_STEP);
  return TOUR_HOLD - (tt % TOUR_STEP);
}
