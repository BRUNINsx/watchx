/**
 * aurora-peaks — menu scene. Starry sky, aurora curtains (vertical rays, green →
 * cyan → violet) reacting to the music energy, slow clouds, three mountain ridges
 * with snow caps lit by the aurora, pine silhouettes, a mirror lake with ripples
 * and floating light motes.
 */
export const AURORA_PEAKS = /* glsl */ `
const float YL = 0.21;
#if Q == 0
#define ROCT 3
#else
#define ROCT 4
#endif
FBM_FN(fbm3, 3)

// jagged mountain profile: sum of triangle waves with noise-modulated amplitude
float ridged(float x) {
  float s = 0.0, a = 0.6;
  for (int i = 0; i < ROCT; i++) {
    float tri = 1.0 - abs(fract(x) * 2.0 - 1.0);
    s += a * tri * (0.45 + 0.55 * noise1(x * 0.5 + 3.7 * float(i)));
    x = x * 2.31 + 0.37;
    a *= 0.42;
  }
  return s;
}

vec3 aurora(vec2 p, float A) {
  vec3 acc = vec3(0.0);
  float en = clamp(uEnergy, 0.0, 1.0);
  float t = uTime;
  for (int i = 0; i < 3; i++) {
#if Q == 0
    if (i > 1) break;
#endif
    float fi = float(i);
    float x = p.x * (0.75 + 0.22 * fi) + fi * 3.1;
    float base = 0.50 + 0.09 * fi + 0.11 * (noise1(x * 1.1 + t * 0.035 + fi * 2.0) - 0.5) + 0.04 * sin(x * 2.1 + t * 0.06);
    float dy = p.y - base;
    if (dy < -0.06) continue;
    float fold = noise1(x * 2.6 - t * (0.10 + 0.12 * en));
    float rays = noise(vec2(x * 34.0 + fold * 7.0, t * (0.22 + 0.2 * en) + fi * 5.0));
    rays = 0.3 + 0.7 * rays * rays;
    float h = 0.16 + 0.12 * noise1(x * 1.7 + 3.0 * fi);
    float v = smoothstep(-0.03, 0.02, dy) * exp(-max(dy, 0.0) / h * 2.0);
    float edge = exp(-abs(dy) * 55.0) * 0.55;
    float patchy = smoothstep(0.15, 0.75, noise1(x * 0.9 + t * 0.03 + fi * 5.0));
    float strength = (v + edge) * rays * (0.35 + 0.65 * patchy) * (0.7 + 0.3 * sin(x * 1.5 + t * 0.13 + fi * 2.0));
    vec3 col = mix(vec3(0.15, 1.0, 0.58), vec3(0.22, 0.88, 1.0), fi * 0.5);
    col = mix(col, vec3(0.72, 0.35, 1.0), smoothstep(0.02, h * 1.3, dy));
    col = mix(col, vec3(1.0, 0.35, 0.7), smoothstep(h * 0.9, h * 2.2, dy) * 0.6);
    acc += col * strength * (0.95 - 0.15 * fi);
  }
  return acc * (0.6 + 0.7 * en + 0.25 * beatPulse(4.0));
}

vec3 skyAndLand(vec2 p, float A, vec2 par, float refl) {
  float y = p.y;
  vec3 c = mix(vec3(0.07, 0.17, 0.30), vec3(0.03, 0.07, 0.17), smoothstep(YL, 0.55, y));
  c = mix(c, vec3(0.012, 0.015, 0.055), smoothstep(0.5, 1.0, y));
  c += vec3(0.85, 0.92, 1.0) * stars(p + par * 0.004, 0.028, 0.4, uTime) * smoothstep(0.35, 0.7, y) * 0.8;
#if Q >= 2
  c += vec3(0.85, 0.92, 1.0) * stars(p + par * 0.008 + 3.0, 0.06, 0.25, uTime * 1.3) * smoothstep(0.4, 0.7, y);
#endif
  vec3 au = aurora(p + vec2(par.x * 0.01, 0.0), A);
  c += au;
#if Q >= 1
  float cl = fbm3(vec2(p.x * 1.6 - uTime * 0.01, p.y * 6.0 + 2.0));
  float ca = smoothstep(0.55, 0.85, cl) * smoothstep(0.32, 0.5, y) * smoothstep(0.85, 0.6, y) * 0.5;
  c = mix(c, vec3(0.10, 0.16, 0.28) + au * 0.35, ca);
#endif
  // far ridge
  float x1 = p.x + par.x * 0.01;
  float h1 = 0.25 + 0.38 * ridged(x1 * 1.5 + 1.7);
  float s1 = (ridged((x1 + 0.004) * 1.5 + 1.7) - ridged((x1 - 0.004) * 1.5 + 1.7)) * 0.38 / 0.008;
  if (y < h1) {
    vec3 mc = vec3(0.13, 0.18, 0.36);
    float snow = smoothstep(h1 - 0.05 - 0.04 * noise1(x1 * 30.0), h1 - 0.02, y) * smoothstep(0.40, 0.50, h1);
    vec3 sc = vec3(0.55, 0.68, 0.9) * (0.55 + 0.45 * clamp(-s1 * 0.6 + 0.5, 0.0, 1.0)) + au * 0.35;
    mc = mix(mc, sc, snow);
    mc = mix(mc, vec3(0.16, 0.25, 0.42), (1.0 - smoothstep(YL, YL + 0.22, y)) * 0.6);
    c = mix(c, mc, aa(y - h1, px() * 1.5));
  }
  // mid ridge
  float x2 = p.x + par.x * 0.025;
  float h2 = 0.27 + 0.22 * ridged(x2 * 2.3 + 9.1) - 0.05;
  if (y < h2) {
    float s2 = (ridged((x2 + 0.004) * 2.3 + 9.1) - ridged((x2 - 0.004) * 2.3 + 9.1)) * 0.22 / 0.008;
    vec3 mc = vec3(0.06, 0.09, 0.20);
    float snow = smoothstep(h2 - 0.04 - 0.03 * noise1(x2 * 40.0), h2 - 0.012, y) * smoothstep(0.33, 0.41, h2);
    vec3 sc = vec3(0.42, 0.55, 0.8) * (0.45 + 0.55 * clamp(-s2 * 0.6 + 0.5, 0.0, 1.0)) + au * 0.3;
    mc = mix(mc, sc, snow);
    mc = mix(mc, vec3(0.09, 0.15, 0.28), (1.0 - smoothstep(YL, YL + 0.16, y)) * 0.55);
    c = mix(c, mc, aa(y - h2, px() * 1.5));
  }
  // near ridge with pines
  float x3 = p.x + par.x * 0.05;
  float h3 = YL + 0.035 + 0.10 * ridged(x3 * 3.1 + 4.4) - 0.04;
  float tc = floor(x3 * 70.0);
  float tf = fract(x3 * 70.0);
  float th = (0.012 + 0.03 * hash11(tc)) * step(0.35, hash11(tc + 9.0));
  float tree = th * (1.0 - abs(tf - 0.5) * 2.0) * (0.8 + 0.2 * step(0.5, fract((y - h3) / max(th, 1e-4) * 4.0)));
  float m3 = aa(y - (h3 + tree), px() * 1.5);
  c = mix(c, vec3(0.015, 0.025, 0.06) + au * 0.04 * refl, m3);
  // mist along the shore
  c += vec3(0.2, 0.35, 0.55) * 0.08 * exp(-abs(y - YL - 0.03) * 25.0);
  return c;
}

vec3 scene(vec2 p, vec2 uv) {
  float A = uRes.x / uRes.y;
  vec2 par = uParallax * uIntensity;
  vec3 c;
  if (p.y >= YL) {
    c = skyAndLand(p, A, par, 1.0);
  } else {
    float dp = YL - p.y;
    float rip = noise(vec2(p.x * 6.0, p.y * 120.0 - uTime * 0.6)) - 0.5;
    vec2 rp = vec2(p.x + rip * 0.01 * (0.2 + dp * 5.0), YL + dp * 1.15);
    c = skyAndLand(rp, A, par, 0.0) * (0.55 - dp * 0.9);
    c += vec3(0.4, 0.8, 0.9) * 0.08 * smoothstep(0.75, 0.95, noise(vec2(p.x * 40.0, p.y * 300.0 + uTime)));
    c = mix(c, vec3(0.01, 0.02, 0.05), smoothstep(0.0, 0.25, dp) * 0.5);
  }
  // floating light motes
  for (int i = 0; i < 2; i++) {
#if Q == 0
    if (i > 0) break;
#endif
    float fi = float(i);
    float cs = 0.09 + 0.07 * fi;
    vec2 mp = p + par * (0.02 + 0.03 * fi) + vec2(sin(uTime * 0.3 + p.y * 4.0) * 0.01, -uTime * (0.015 + 0.01 * fi));
    vec2 mc = floor(mp / cs);
    vec2 mh = hash22(mc + fi * 11.0);
    if (mh.x < 0.25) {
      vec2 mo = (mc + 0.25 + 0.5 * hash22(mc + 3.3)) * cs;
      float md = length(mp - mo);
      float tw = 0.5 + 0.5 * sin(uTime * (1.0 + mh.y * 2.0) + mh.x * 40.0);
      c += mix(vec3(0.5, 1.0, 0.85), vec3(1.0, 0.85, 0.55), mh.y) * glow(md, 0.0025 + 0.002 * fi) * tw * 0.5;
    }
  }
  return c * (1.0 + uFlash * 0.35);
}
`;
