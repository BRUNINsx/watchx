/**
 * GLSL toolkit shared by the world landscapes (fuji-dawn … amazon-mist).
 * Prepended to each landscape body after sceneHeader(). Everything is
 * texture-free; loop counts depend on the compile-time quality Q.
 *
 * Conventions: p is aspect space (x 0..A, y 0..1, y up), `par` the parallax
 * offset, layers are painted back to front with `aa()` edges, and distance is
 * expressed through atmospheric perspective (mix toward the haze colour).
 */
export const LAND = /* glsl */ `
FBM_FN(fbm2, 2)
FBM_FN(fbm3, 3)
FBM_FN(fbm4, 4)
FBM1_FN(fbm1_3, 3)
FBM1_FN(fbm1_4, 4)
#if Q == 0
#define LOCT 3
#elif Q == 1
#define LOCT 4
#else
#define LOCT 5
#endif
FBM1_FN(fbm1_L, LOCT)

/** Ridged 1D noise: sharp crests, 0..~0.9. */
float ridgeL(float x) {
  float s = 0.0, a = 0.5;
  for (int i = 0; i < LOCT; i++) {
    float n = 1.0 - abs(noise1(x) * 2.0 - 1.0);
    s += a * n * n;
    x = x * 2.13 + 7.1;
    a *= 0.46;
  }
  return s;
}

/** Atmospheric perspective. */
vec3 aerial(vec3 c, vec3 hz, float k) { return mix(c, hz, clamp(k, 0.0, 1.0)); }

/** Smooth vertical gradient through 4 colours at heights y0 < y1 < y2 < y3. */
vec3 grad4(float y, vec3 c0, vec3 c1, vec3 c2, vec3 c3, float y0, float y1, float y2, float y3) {
  vec3 c = mix(c0, c1, smoothstep(y0, y1, y));
  c = mix(c, c2, smoothstep(y1, y2, y));
  return mix(c, c3, smoothstep(y2, y3, y));
}

/** Sun / moon: disc mask (anti-aliased). */
float discMask(vec2 p, vec2 c, float r) { return aa(length(p - c) - r, px() * 1.5); }

/** Soft halo stack around a light: tight corona + wide bloom. */
vec3 halo(vec2 p, vec2 c, float r, vec3 col, float k) {
  float d = length(p - c);
  return col * k * (0.55 * glow(max(d - r, 0.0), r * 0.9) + 0.30 * glow(d, r * 4.0) + 0.12 * glow(d, r * 12.0));
}

/** Horizontal cloud bank: density 0..1 in a band [y0, y1]. */
float cloudBand(vec2 p, float y0, float y1, vec2 scale, float speed, float cover, float seed) {
  if (p.y < y0 - 0.02 || p.y > y1 + 0.02) return 0.0;
  float band = smoothstep(y0, y0 + (y1 - y0) * 0.35, p.y) * smoothstep(y1, y1 - (y1 - y0) * 0.45, p.y);
#if Q >= 2
  float n = fbm4(vec2(p.x * scale.x - uTime * speed + seed, p.y * scale.y + seed * 0.37));
#else
  float n = fbm3(vec2(p.x * scale.x - uTime * speed + seed, p.y * scale.y + seed * 0.37));
#endif
  return smoothstep(cover, cover + 0.22, n * band + 0.12 * band);
}

/** One bird (seagull "m" silhouette), q in bird space, flap phase ph. Coverage 0..1. */
float bird(vec2 q, float s, float ph) {
  q /= s;
  q.x = abs(q.x);
  if (q.x > 1.05 || abs(q.y) > 0.9) return 0.0;
  float f = sin(ph);
  float y = q.x * (0.42 * f + 0.10) - q.x * q.x * (0.35 + 0.35 * f);
  float w = 0.11 * (1.0 - q.x * 0.85) + 0.02;
  return aa(abs(q.y - y) - w, px() * 1.2 / s);
}

/** Flock drifting across the sky: n birds around a path; returns coverage. */
float flock(vec2 p, float A, float t, float y0, float speed, float size, float seed) {
  float c = 0.0;
  if (abs(p.y - y0) > size * 6.0) return 0.0;
  float span = A + 0.6;
  float bx = mod(t * speed + seed * 7.3, span) - 0.3;
  for (int i = 0; i < 5; i++) {
#if Q == 0
    if (i > 2) break;
#endif
    float fi = float(i);
    vec2 o = vec2(-abs(fi - 2.0) * 0.045 - fi * 0.01, (fi - 2.0) * 0.018 + 0.012 * sin(t * 0.7 + fi * 1.9));
    vec2 q = p - vec2(bx, y0) - o * (size / 0.012);
    float s = size * (0.85 + 0.3 * hash11(fi + seed));
    c = max(c, bird(q, s, t * (5.0 + fi * 0.37) + fi * 1.3));
  }
  return c;
}

/** Twinkling motes on a grid (fireflies, sparks, dust). Returns intensity. */
float motes(vec2 p, float cs, float dens, float r, float seed) {
  vec2 c = floor(p / cs);
  vec2 h = hash22(c + seed);
  if (h.x > dens) return 0.0;
  vec2 o = (c + 0.2 + 0.6 * hash22(c + seed + 3.3)) * cs;
  o += vec2(sin(uTime * (0.6 + h.y) + h.x * 30.0), cos(uTime * (0.5 + h.x) + h.y * 20.0)) * cs * 0.18;
  float tw = 0.5 + 0.5 * sin(uTime * (1.2 + 2.2 * h.y) + h.x * 50.0);
  float d = length(p - o);
  return tw * tw * (glow(d, r) + smoothstep(r * 1.2, 0.0, d));
}

/** Conifer skyline over a base line: coverage of trees on cells of width cs. */
float conifers(vec2 p, float base, float cs, float hmin, float hmax, float dens, float seed) {
  float yr = p.y - base;
  if (yr > hmax * 1.05) return 0.0;
  if (yr < 0.0) return 1.0;
  float cell = floor(p.x / cs);
  float m = 0.0;
  for (int k = -1; k <= 1; k++) {
    float id = cell + float(k);
    vec2 h = hash22(vec2(id, seed));
    if (h.x > dens) continue;
    float H = mix(hmin, hmax, h.y);
    float cx = (id + 0.3 + 0.4 * hash11(id * 3.7 + seed)) * cs;
    float t = yr / H;
    if (t > 1.0) continue;
    // tiered silhouette: tapering width with a sawtooth for the branch whorls
    float w = H * 0.30 * (1.0 - t) * (0.72 + 0.28 * fract(t * 4.5 + h.x * 3.0));
    w = max(w, H * 0.025 * step(t, 0.25));
    m = max(m, aa(abs(p.x - cx) - w, px() * 1.4));
  }
  return m;
}

/** Broadleaf canopy (round crowns) over a base: coverage. */
float canopy(vec2 p, float base, float cs, float rmin, float rmax, float seed) {
  float cell = floor(p.x / cs);
  float m = aa(p.y - base, px() * 1.4);
  for (int k = -1; k <= 1; k++) {
    float id = cell + float(k);
    vec2 h = hash22(vec2(id, seed));
    float r = mix(rmin, rmax, h.y);
    vec2 c = vec2((id + 0.5 + 0.4 * (h.x - 0.5)) * cs, base + r * (0.15 + 0.5 * hash11(id + seed * 1.3)));
    vec2 q = p - c;
    float bump = 0.18 * r * noise(q / r * 3.0 + id);
    m = max(m, aa(length(q * vec2(1.0, 1.15)) - r - bump, px() * 1.4));
  }
  return m;
}

/** Ripple-distorted mirror coordinate for water below the horizon yl. */
vec2 mirror(vec2 p, float yl, float amp, float freq) {
  float dp = yl - p.y;
  float rip = noise(vec2(p.x * 7.0, dp * freq / (0.25 + dp * 3.0) - uTime * 0.55)) - 0.5;
  rip += 0.5 * (noise(vec2(p.x * 21.0 + 3.0, dp * freq * 2.3 / (0.25 + dp * 3.0) - uTime * 0.9)) - 0.5);
  return vec2(p.x + rip * amp * (0.15 + dp * 5.0), yl + dp * 1.08);
}

/** Glitter of a light path on water (sun / moon), column centred at x0. */
float glitter(vec2 p, float yl, float x0, float width) {
  float dp = yl - p.y;
  float w = width * (0.4 + dp * 6.0);
  float col = exp(-pow((p.x - x0) / max(w, 1e-3), 2.0));
  float sp = noise(vec2(p.x * 90.0, dp * 600.0 / (0.3 + dp * 4.0) - uTime * 1.7));
  sp = smoothstep(0.62, 0.95, sp);
  return col * (0.25 + sp * 1.6) * step(0.0, dp);
}

/** Keeps the central (playfield) column calmer: 1 at the sides, ≈0.86 at the centre. */
float calm(vec2 p, float A) {
  float dx = (p.x - A * 0.5) / 0.36;
  return 1.0 - 0.14 * exp(-dx * dx);
}

/** Final grade shared by the landscapes: accent sky lift, vignette-safe contrast, flash. */
vec3 landFinish(vec3 c, vec2 p, float A) {
  c *= calm(p, A);
  return c * (1.0 + uFlash * 0.35);
}
`;
