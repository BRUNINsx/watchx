/**
 * savanna-sunset — East Africa at sunset. Deep plum → crimson → orange → gold
 * sky, an enormous sun striped by haze bands, a flat plain in hazy layers with
 * distant acacias, giraffes walking in front of the sun, an elephant family,
 * a large foreground acacia framing the left, tall grass, a flock of birds
 * and golden dust. Accent tints the upper sky and the haze glow.
 */
export const SAVANNA_SUNSET = /* glsl */ `
const float YH = 0.27;

vec2 sunV(float A) { return vec2(A * 0.60, YH + 0.115); }

vec3 skySav(vec2 p, float A, vec2 par) {
  float y = p.y;
  vec3 c = grad4(y, vec3(1.0, 0.66, 0.28), vec3(0.98, 0.40, 0.20), tintA(vec3(0.62, 0.16, 0.26), 0.35), tintA(vec3(0.12, 0.04, 0.16), 0.2),
                 YH, YH + 0.12, YH + 0.36, 1.0);
  vec2 sp = sunV(A) + par * 0.003;
  float sd = length((p - sp) * vec2(0.55, 1.0));
  c += vec3(1.0, 0.5, 0.2) * 0.35 * exp(-sd * 2.5);
  c += vec3(0.9, 0.85, 1.0) * stars(p + par * 0.003, 0.035, 0.25, uTime) * smoothstep(0.78, 1.0, y) * 0.4;
  // the sun, crossed by thin haze bands
  float sm = discMask(p, sp, 0.155);
  float bands = 1.0 - 0.22 * smoothstep(0.45, 0.8, noise(vec2(p.x * 3.0 - uTime * 0.01, p.y * 55.0))) * smoothstep(sp.y + 0.05, sp.y - 0.12, p.y);
  vec3 sunC = mix(vec3(1.0, 0.42, 0.12), vec3(1.0, 0.72, 0.36), smoothstep(sp.y - 0.15, sp.y + 0.15, p.y)) * bands;
  c = mix(c, sunC, sm);
  c += halo(p, sp, 0.155, vec3(1.0, 0.45, 0.18), 0.3) * (1.0 - sm);
#if Q >= 1
  float cl = cloudBand(p + vec2(par.x * 0.005, 0.0), 0.56, 0.72, vec2(1.8, 14.0), 0.006, 0.55, 4.0);
  c = mix(c, mix(tintA(vec3(0.35, 0.08, 0.16), 0.3), vec3(1.0, 0.55, 0.3), exp(-sd * 2.0) * 0.8), cl * 0.75);
#endif
  return c;
}

/** Acacia: trunk + fanning branches + flat umbrella crown. Coverage; base at (0,0) local, size s. */
float acacia(vec2 q, float s, float seed) {
  q /= s;
  if (q.y < -0.02 || q.y > 1.25 || abs(q.x) > 1.4) return 0.0;
  float d = sdSegment(q, vec2(0.0, 0.0), vec2(0.04, 0.55)) - mix(0.045, 0.03, q.y / 0.55);
  d = min(d, sdSegment(q, vec2(0.04, 0.5), vec2(-0.45, 0.92)) - 0.022);
  d = min(d, sdSegment(q, vec2(0.04, 0.5), vec2(0.55, 0.9)) - 0.022);
  d = min(d, sdSegment(q, vec2(0.04, 0.55), vec2(0.08, 0.95)) - 0.02);
  d = min(d, sdSegment(q, vec2(-0.2, 0.68), vec2(-0.75, 0.93)) - 0.015);
  d = min(d, sdSegment(q, vec2(0.3, 0.72), vec2(0.85, 0.92)) - 0.014);
  d = min(d, sdSegment(q, vec2(-0.1, 0.62), vec2(-0.25, 0.97)) - 0.013);
  // crown: flattened ellipse with a lumpy top and a scalloped underside
  // crown: three flattened tiers with lumpy edges
  float lump = q.y < 0.8 ? 0.0 : 0.3 * (noise(q * vec2(9.0, 4.0) + seed) - 0.5) + 0.16 * (noise(q * 26.0 + seed) - 0.5);
  float crown = (length((q - vec2(0.05, 1.02)) / vec2(0.95, 0.1)) - 1.0 - lump) * 0.1;
  crown = min(crown, (length((q - vec2(-0.5, 0.95)) / vec2(0.5, 0.08)) - 1.0 - lump) * 0.08);
  crown = min(crown, (length((q - vec2(0.62, 0.93)) / vec2(0.5, 0.075)) - 1.0 - lump) * 0.075);
  d = min(d, crown);
  return aa(d * s, px() * 1.4);
}

/** Giraffe walking right; feet at local y = 0, size s (≈ height). */
float giraffe(vec2 q, float s, float ph) {
  q /= s;
  if (q.x < -0.6 || q.x > 0.7 || q.y < -0.02 || q.y > 1.08) return 0.0;
  float d = sdSegment(q, vec2(-0.16, 0.5), vec2(0.14, 0.56)) - 0.085;
  d = min(d, sdSegment(q, vec2(0.15, 0.56), vec2(0.33, 0.96)) - mix(0.05, 0.028, clamp((q.y - 0.55) / 0.4, 0.0, 1.0)));
  d = min(d, sdSegment(q, vec2(0.31, 0.97), vec2(0.44, 0.92)) - 0.032);
  d = min(d, sdSegment(q, vec2(0.32, 0.99), vec2(0.31, 1.05)) - 0.009);
  d = min(d, sdSegment(q, vec2(-0.23, 0.53), vec2(-0.3, 0.38)) - 0.008);
  for (int i = 0; i < 4; i++) {
    float fi = float(i);
    float hx = (fi < 2.0 ? 0.15 : -0.17) + (mod(fi, 2.0) - 0.5) * 0.05;
    float sw = 0.07 * sin(ph + fi * 1.6 + (fi < 2.0 ? 0.0 : 3.14));
    d = min(d, sdSegment(q, vec2(hx, 0.48), vec2(hx + sw, 0.0)) - 0.024);
  }
  return aa(d * s, px() * 1.2);
}

/** Elephant walking left; feet at local y = 0, size s. */
float elephant(vec2 q, float s, float ph) {
  q /= s;
  if (abs(q.x) > 1.0 || q.y < -0.02 || q.y > 0.95) return 0.0;
  float d = (length((q - vec2(0.05, 0.5)) / vec2(0.42, 0.27)) - 1.0) * 0.27;
  d = min(d, (length((q - vec2(-0.42, 0.62)) / vec2(0.17, 0.17)) - 1.0) * 0.17);
  d = min(d, (length((q - vec2(-0.3, 0.6)) / vec2(0.1, 0.17)) - 1.0) * 0.1);
  float tx = -0.55 - 0.04 * sin(ph * 0.5);
  d = min(d, sdSegment(q, vec2(-0.52, 0.58), vec2(tx, 0.18)) - 0.04);
  d = min(d, sdSegment(q, vec2(tx, 0.18), vec2(tx + 0.05, 0.08)) - 0.03);
  for (int i = 0; i < 4; i++) {
    float fi = float(i);
    float hx = (fi < 2.0 ? -0.22 : 0.28) + (mod(fi, 2.0) - 0.5) * 0.08;
    float sw = 0.05 * sin(ph + fi * 1.6 + (fi < 2.0 ? 0.0 : 3.14));
    d = min(d, sdSegment(q, vec2(hx, 0.4), vec2(hx + sw, 0.0)) - 0.065);
  }
  return aa(d * s, px() * 1.2);
}

vec3 scene(vec2 p, vec2 uv) {
  float A = uRes.x / uRes.y;
  vec2 par = uParallax * uIntensity;
  vec3 c = skySav(p, A, par);
  vec3 hz = tintA(vec3(1.0, 0.52, 0.30), 0.15);
  // far plain + distant acacias
  float x1 = p.x + par.x * 0.01;
  float h1 = YH + 0.004 + 0.012 * fbm1_3(x1 * 5.0);
  float far = aa(p.y - h1, px() * 1.5);
  float tid = floor(x1 / 0.09);
  float tx = (tid + 0.5 + 0.3 * (hash11(tid) - 0.5)) * 0.09;
  float ft = acacia(vec2(x1 - tx, p.y - h1 + 0.002), 0.028 + 0.02 * hash11(tid * 3.1), tid) * step(0.45, hash11(tid * 7.7));
  c = mix(c, aerial(vec3(0.35, 0.10, 0.12), hz, 0.55), max(far, ft));
  // mid plain with giraffes and elephants
  float x2 = p.x + par.x * 0.025;
  float h2 = YH - 0.035 + 0.02 * fbm1_3(x2 * 3.0 + 4.0);
  vec3 midC = aerial(vec3(0.18, 0.05, 0.08), hz, 0.3);
  c = mix(c, midC, aa(p.y - h2, px() * 1.5));
  float an = 0.0;
  float gt = uTime * 0.006;
  bool band = p.y > YH - 0.05 && p.y < YH + 0.13;
  for (int i = 0; i < 3; i++) {
    if (!band) break;
#if Q == 0
    if (i > 1) break;
#endif
    float fi = float(i);
    float gx = mod(A * 0.48 + gt + fi * 0.075 + fi * fi * 0.01, A + 0.3) - 0.15;
    float gh = YH - 0.035 + 0.02 * fbm1_3(gx * 3.0 + 4.0);
    an = max(an, giraffe(vec2(x2, p.y) - vec2(gx, gh - 0.002), 0.135 - 0.015 * fi, uTime * 1.6 + fi * 2.0));
  }
  for (int i = 0; i < 3; i++) {
#if Q == 0
    if (i > 0) break;
#endif
    if (!band) break;
    float fi = float(i);
    float ex = mod(A * 0.25 - uTime * 0.004 + fi * 0.07, A + 0.3) - 0.15;
    float eh = YH - 0.035 + 0.02 * fbm1_3(ex * 3.0 + 4.0);
    an = max(an, elephant(vec2(x2, p.y) - vec2(ex, eh - 0.002), fi == 1.0 ? 0.04 : 0.065, uTime * 1.2 + fi));
  }
  c = mix(c, midC * 0.8, an);
  // near ground with tall grass
  float x3 = p.x + par.x * 0.06;
  float h3 = 0.12 + 0.04 * fbm1_3(x3 * 2.0 + 9.0) - 0.03 * smoothstep(A * 0.3, A * 0.5, x3) * smoothstep(A * 0.85, A * 0.6, x3);
  float gx = x3 * 300.0;
  float blade = (0.012 + 0.025 * hash11(floor(gx))) * (1.0 - abs(fract(gx) - 0.5) * 2.0);
  blade *= 0.6 + 0.4 * noise1(x3 * 20.0);
  float sway = 0.003 * sin(uTime * 1.3 + x3 * 15.0) * uIntensity;
  float gm = aa(p.y - h3 - blade - sway * step(h3, p.y), px() * 1.2);
  vec3 groundC = mix(vec3(0.06, 0.02, 0.04), vec3(0.32, 0.10, 0.08), smoothstep(h3 - 0.08, h3 + 0.03, p.y) * 0.6);
  c = mix(c, groundC, gm);
  // foreground acacia
  float big = acacia(p + par * 0.075 - vec2(A * 0.17, 0.1), 0.48, 3.0);
  c = mix(c, vec3(0.04, 0.012, 0.025), big);
  // birds and dust
  float fl = flock(p + par * 0.012, A, uTime, 0.74, 0.02, 0.011, 5.0);
  c = mix(c, vec3(0.12, 0.03, 0.08), fl * 0.95);
  c += vec3(1.0, 0.7, 0.4) * motes(p + par * 0.03 + vec2(uTime * 0.01, uTime * 0.004), 0.06, 0.25, 0.0014, 2.0) * 0.35 * smoothstep(0.5, 0.15, p.y);
  c *= 1.0 + 0.05 * beatPulse(4.0);
  return landFinish(c, p, A);
}
`;
