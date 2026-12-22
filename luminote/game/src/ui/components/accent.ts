/**
 * Accent colour system (Wave 3). The menu has ONE fixed design; the player only
 * picks the accent colour (settings.visuals.accentColor). From that single hex we
 * derive a harmonious palette in OKLCH — accent, strong, soft, glow, a secondary
 * hue, button gradient, text-on-accent and hue-tinted neutrals — and write it to
 * CSS custom properties. Changes tween in OKLCH (~400 ms) so the whole menu
 * recolours live; the renderer and the idol get the same colour.
 */

// ---------------------------------------------------------------------------
// Colour maths (OKLab / OKLCH ↔ sRGB, WCAG contrast)
// ---------------------------------------------------------------------------

export type Rgb = [number, number, number]; // 0..1 gamma-encoded sRGB
export interface Lch {
  l: number;
  c: number;
  h: number;
}

const toLin = (v: number): number => (v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4));
const toGam = (v: number): number => (v <= 0.0031308 ? 12.92 * v : 1.055 * Math.pow(v, 1 / 2.4) - 0.055);

export function hexToRgb(hex: string): Rgb {
  let s = hex.trim().replace(/^#/, "");
  if (s.length === 3) s = s.replace(/./g, (c) => c + c);
  const n = /^[0-9a-f]{6}$/i.test(s) ? parseInt(s, 16) : 0x3cf2ff;
  return [((n >> 16) & 255) / 255, ((n >> 8) & 255) / 255, (n & 255) / 255];
}

export function rgbToHex(c: Rgb): string {
  return (
    "#" +
    c
      .map((v) =>
        Math.round(Math.min(1, Math.max(0, v)) * 255)
          .toString(16)
          .padStart(2, "0"),
      )
      .join("")
      .toUpperCase()
  );
}

/** Linear sRGB of an OKLCH colour (may be out of gamut). */
function lchToLinear({ l, c, h }: Lch): Rgb {
  const hr = (h * Math.PI) / 180;
  const a = c * Math.cos(hr);
  const b = c * Math.sin(hr);
  const l_ = l + 0.3963377774 * a + 0.2158037573 * b;
  const m_ = l - 0.1055613458 * a - 0.0638541728 * b;
  const s_ = l - 0.0894841775 * a - 1.291485548 * b;
  const L = l_ * l_ * l_;
  const M = m_ * m_ * m_;
  const S = s_ * s_ * s_;
  return [
    4.0767416621 * L - 3.3077115913 * M + 0.2309699292 * S,
    -1.2684380046 * L + 2.6097574011 * M - 0.3413193965 * S,
    -0.0041960863 * L - 0.7034186147 * M + 1.707614701 * S,
  ];
}

export function rgbToLch(c: Rgb): Lch {
  const r = toLin(c[0]);
  const g = toLin(c[1]);
  const b = toLin(c[2]);
  const l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
  const m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
  const s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
  const L = 0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s;
  const A = 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s;
  const B = 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s;
  const C = Math.hypot(A, B);
  let H = (Math.atan2(B, A) * 180) / Math.PI;
  if (H < 0) H += 360;
  return { l: L, c: C, h: H };
}

const inGamut = (v: Rgb): boolean => v.every((x) => x >= -1e-4 && x <= 1 + 1e-4);

/** OKLCH → sRGB, reducing chroma (keeping L and h) until the colour fits the gamut. */
export function lchToRgb(x: Lch): Rgb {
  const l = Math.min(1, Math.max(0, x.l));
  let lin = lchToLinear({ l, c: x.c, h: x.h });
  if (!inGamut(lin)) {
    let lo = 0;
    let hi = x.c;
    for (let i = 0; i < 18; i++) {
      const mid = (lo + hi) / 2;
      if (inGamut(lchToLinear({ l, c: mid, h: x.h }))) lo = mid;
      else hi = mid;
    }
    lin = lchToLinear({ l, c: lo, h: x.h });
  }
  return [toGam(clamp01(lin[0])), toGam(clamp01(lin[1])), toGam(clamp01(lin[2]))];
}

const clamp01 = (v: number): number => Math.min(1, Math.max(0, v));

export function luminance(c: Rgb): number {
  return 0.2126 * toLin(c[0]) + 0.7152 * toLin(c[1]) + 0.0722 * toLin(c[2]);
}

/** WCAG 2.x contrast ratio (1..21). */
export function contrast(a: Rgb, b: Rgb): number {
  const la = luminance(a);
  const lb = luminance(b);
  return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05);
}

// ---------------------------------------------------------------------------
// Curated swatches + legacy theme migration
// ---------------------------------------------------------------------------

export interface Swatch {
  id: string;
  hex: string;
}

/** Ten curated accents (names in strings.ts: `accent.<id>`). Sky is the brand cyan. */
export const SWATCHES: readonly Swatch[] = [
  { id: "sakura", hex: "#FF7EB9" },
  { id: "coral", hex: "#FF8A70" },
  { id: "amber", hex: "#FFC15A" },
  { id: "lime", hex: "#B9F45C" },
  { id: "teal", hex: "#3EEBC0" },
  { id: "sky", hex: "#3CF2FF" },
  { id: "indigo", hex: "#8C9BFF" },
  { id: "violet", hex: "#B888FF" },
  { id: "magenta", hex: "#FF5FD7" },
  { id: "ice", hex: "#D2E9FF" },
];

export const DEFAULT_ACCENT = "#3CF2FF";

/** Custom picker: vivid colour from hue (0..360) and brightness (0..1). */
export function hueBrightnessToHex(hue: number, bright: number): string {
  const l = 0.66 + 0.26 * clamp01(bright);
  // chroma fades a little at the very bright end so the colour stays luminous, not chalky
  const c = 0.2 - 0.07 * Math.max(0, bright - 0.6);
  return rgbToHex(lchToRgb({ l, c, h: ((hue % 360) + 360) % 360 }));
}

export function hexToHueBrightness(hex: string): { hue: number; bright: number } {
  const x = rgbToLch(hexToRgb(hex));
  return { hue: Math.round(x.h), bright: clamp01((x.l - 0.66) / 0.26) };
}

// ---------------------------------------------------------------------------
// Palette derivation
// ---------------------------------------------------------------------------

export interface AccentPalette {
  accent: string;
  strong: string;
  soft: string;
  glow: string;
  second: string;
  onAccent: string;
  vars: Record<string, string>;
}

const rgbCss = (c: Rgb): string => c.map((v) => Math.round(clamp01(v) * 255)).join(", ");
const hueMix = (a: number, b: number, t: number): number => {
  const d = ((b - a + 540) % 360) - 180;
  return (a + d * t + 360) % 360;
};

/** Derives the full palette from an accent in OKLCH space. Pure; unit tested. */
export function derivePalette(input: Lch | string): AccentPalette {
  const src = typeof input === "string" ? rgbToLch(hexToRgb(input)) : input;
  const grey = src.c < 0.03;
  const h = src.h;
  // the accent itself: always luminous enough to glow and to read as text on the dark glass
  const base: Lch = { l: Math.min(0.93, Math.max(0.72, src.l)), c: Math.min(src.c, 0.26), h };
  // a colour already in range is used exactly as picked (no round-trip drift)
  const exact = typeof input === "string" && base.l === src.l && base.c === src.c;
  const accentRgb = exact ? hexToRgb(input) : lchToRgb(base);
  const strongL: Lch = { l: base.l - 0.11, c: Math.min(0.3, base.c * 1.12 + (grey ? 0 : 0.01)), h };
  const soft: Lch = { l: Math.min(0.95, base.l + 0.08), c: base.c * 0.5, h };
  const glow: Lch = { l: 0.74, c: grey ? base.c : Math.max(base.c, 0.14), h };
  const second: Lch = { l: 0.74, c: grey ? 0.1 : Math.max(0.12, base.c * 0.95), h: (h + 55) % 360 };

  // text on accent: deep ink of the same hue. Darken the ink and lift the darkest end of
  // the button gradient until every stop of the gradient reaches 4.5:1.
  let ink: Lch = { l: 0.2, c: Math.min(0.06, base.c * 0.4), h };
  let strongRgb = lchToRgb(strongL);
  for (let i = 0; i < 16 && contrast(lchToRgb(ink), strongRgb) < 4.65; i++) {
    if (ink.l > 0.08) ink = { ...ink, l: ink.l - 0.03 };
    else strongL.l = Math.min(0.95, strongL.l + 0.03);
    strongRgb = lchToRgb(strongL);
  }
  const inkRgb = lchToRgb(ink);

  // neutrals: the fixed night-indigo identity, leaning ~30 % toward the accent hue
  const nh = grey ? 265 : hueMix(272, h, 0.32);
  const nc = grey ? 0.6 : 1;
  const n = (l: number, c: number): Rgb => lchToRgb({ l, c: c * nc, h: nh });
  const na = (l: number, c: number, a: number): string => `rgba(${rgbCss(n(l, c))}, ${a})`;
  const textRgb = n(0.965, 0.014);
  const hiRgb = lchToRgb({ l: 0.9, c: 0.045 * nc, h: hueMix(nh, h, 0.5) });

  const vars: Record<string, string> = {
    "--lm-accent": rgbToHex(accentRgb),
    "--accent": rgbToHex(accentRgb),
    "--accent-rgb": rgbCss(accentRgb),
    "--accent-strong": rgbToHex(strongRgb),
    "--accent-strong-rgb": rgbCss(strongRgb),
    "--accent-soft": rgbToHex(lchToRgb(soft)),
    "--glow-rgb": rgbCss(lchToRgb(glow)),
    "--accent-2": rgbToHex(lchToRgb(second)),
    "--accent-2-rgb": rgbCss(lchToRgb(second)),
    "--accent-ink": rgbToHex(inkRgb),
    "--on-accent": rgbToHex(inkRgb),
    "--btn-a": rgbToHex(lchToRgb({ l: 0.975, c: 0.025, h })),
    "--btn-b": rgbToHex(lchToRgb({ l: Math.min(0.94, base.l + 0.05), c: base.c * 0.8, h })),
    "--btn-c": rgbToHex(strongRgb),
    "--hi-rgb": rgbCss(hiRgb),
    "--bg": rgbToHex(n(0.14, 0.045)),
    "--bg-rgb": rgbCss(n(0.14, 0.045)),
    "--panel-top": na(0.27, 0.07, 0.8),
    "--panel-bot": na(0.135, 0.04, 0.88),
    "--panel-flat": na(0.2, 0.055, 0.84),
    "--panel-solid": rgbToHex(n(0.19, 0.055)),
    "--field": na(0.08, 0.02, 0.55),
    "--line": na(0.86, 0.06, 0.14),
    "--line-2": na(0.86, 0.06, 0.26),
    "--text": rgbToHex(textRgb),
    "--muted": na(0.91, 0.03, 0.7),
    "--faint": na(0.91, 0.03, 0.44),
    "--vignette": na(0.07, 0.03, 0.62),
    "--shadow-rgb": rgbCss(n(0.05, 0.02)),
  };
  return {
    accent: rgbToHex(accentRgb),
    strong: rgbToHex(strongRgb),
    soft: rgbToHex(lchToRgb(soft)),
    glow: rgbToHex(lchToRgb(glow)),
    second: rgbToHex(lchToRgb(second)),
    onAccent: rgbToHex(inkRgb),
    vars,
  };
}

// ---------------------------------------------------------------------------
// Live application (CSS variables + listeners), smooth OKLCH tween
// ---------------------------------------------------------------------------

type Listener = (hex: string, rgb: Rgb) => void;
const listeners = new Set<Listener>();
let styleEl: HTMLStyleElement | null = null;
let shown: Lch | null = null;
let target = "";
let raf = 0;

function writeVars(p: AccentPalette): void {
  if (!styleEl) {
    styleEl = document.createElement("style");
    styleEl.id = "lm-accent";
    document.head.appendChild(styleEl);
  }
  // a :root rule (not inline style) so html.high-contrast overrides still win
  styleEl.textContent = `:root{${Object.entries(p.vars)
    .map(([k, v]) => `${k}:${v}`)
    .join(";")}}`;
}

/** Hex currently applied (the target of any running tween). */
export function currentAccent(): string {
  return target || DEFAULT_ACCENT;
}

/** Subscribe to accent changes (called once with the target colour per change). */
export function onAccent(fn: Listener): () => void {
  listeners.add(fn);
  return () => listeners.delete(fn);
}

/**
 * Apply an accent. `instant` skips the tween (boot, reduced motion). Listeners
 * (renderer, idol) receive the target colour immediately and fade on their side.
 */
export function applyAccent(hex: string, o: { instant?: boolean; durationMs?: number } = {}): void {
  const norm = rgbToHex(hexToRgb(hex));
  if (norm === target && shown) return;
  target = norm;
  const to = rgbToLch(hexToRgb(norm));
  for (const fn of [...listeners]) {
    try {
      fn(norm, hexToRgb(norm));
    } catch (err) {
      console.warn("[ui] accent listener", err);
    }
  }
  cancelAnimationFrame(raf);
  if (o.instant || !shown || typeof requestAnimationFrame !== "function") {
    shown = to;
    writeVars(derivePalette(to));
    return;
  }
  const from = shown;
  const dur = o.durationMs ?? 420;
  const t0 = performance.now();
  const dh = ((to.h - from.h + 540) % 360) - 180;
  // greys have no meaningful hue: don't spin through the wheel
  const hueFrom = from.c < 0.03 ? to.h : from.h;
  const hueD = from.c < 0.03 || to.c < 0.03 ? 0 : dh;
  const step = (now: number): void => {
    const k = Math.min(1, (now - t0) / dur);
    const e = 1 - Math.pow(1 - k, 3);
    shown = { l: from.l + (to.l - from.l) * e, c: from.c + (to.c - from.c) * e, h: (hueFrom + hueD * e + 360) % 360 };
    if (k >= 1) shown = to;
    writeVars(derivePalette(shown));
    if (k < 1) raf = requestAnimationFrame(step);
  };
  raf = requestAnimationFrame(step);
}
