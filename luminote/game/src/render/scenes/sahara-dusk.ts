/**
 * sahara-dusk — dunes at sunset. Indigo → magenta → orange → gold sky with a
 * crescent moon and first stars, an enormous setting sun with heat shimmer,
 * four dune ranges (sharp crests, sunlit / shadow faces with a slanted
 * terminator, ripples on the nearest), a camel caravan walking along a crest,
 * and wind-blown sand. Accent tints the magenta band, the sun halo and the
 * sky light in the dune shadows.
 */
export const SAHARA_DUSK = /* glsl */ `
const float YH = 0.33;

vec2 sunS(float A) { return vec2(A * 0.70, YH + 0.055); }

vec3 skySahara(vec2 p, float A, vec2 par) {
  float y = p.y;
  vec3 c = grad4(y, vec3(1.0, 0.62, 0.30), tintA(vec3(0.92, 0.36, 0.38), 0.3), tintA(vec3(0.45, 0.18, 0.42), 0.25), vec3(0.06, 0.05, 0.20),
                 YH, YH + 0.13, YH + 0.34, 1.0);
  vec2 sp = sunS(A) + par * 0.003;
  float sd = length((p - sp) * vec2(0.5, 1.0));
  c += vec3(1.0, 0.55, 0.25) * 0.42 * exp(-sd * 2.8);
  c += vec3(0.85, 0.9, 1.0) * stars(p + par * 0.003, 0.03, 0.4, uTime) * smoothstep(0.62, 0.95, y) * 0.7;
  // crescent moon
  vec2 mc = vec2(A * 0.17, 0.83) + par * 0.004;
  float moon = discMask(p, mc, 0.022) * (1.0 - discMask(p, mc + vec2(0.009, 0.006), 0.021));
  c = mix(c, vec3(1.0, 0.95, 0.85), moon * 0.9);
  c += vec3(1.0, 0.85, 0.7) * 0.05 * glow(length(p - mc), 0.03);
  // thin cirrus catching the last light
#if Q >= 1
  float ci = cloudBand(p + vec2(par.x * 0.005, 0.0), 0.50, 0.70, vec2(2.2, 16.0), 0.005, 0.52, 3.0);
  vec3 cc = mix(tintA(vec3(1.0, 0.5, 0.45), 0.3), vec3(1.0, 0.78, 0.5), exp(-sd * 1.5));
  c = mix(c, cc, ci * 0.55);
#endif
  // the sun (heat shimmer at its lower edge)
  float sh = abs(p.y - YH) > 0.07 ? 0.0 : (noise(vec2(p.x * 40.0, p.y * 90.0 - uTime * 3.0)) - 0.5) * 0.006 * smoothstep(YH + 0.06, YH, p.y);
  vec2 sq = p + vec2(sh, 0.0);
  float sm = discMask(sq, sp, 0.085);
  vec3 sunC = mix(vec3(1.0, 0.40, 0.16), vec3(1.0, 0.74, 0.46), smoothstep(sp.y - 0.09, sp.y + 0.08, p.y));
  c = mix(c, sunC, sm);
  c += halo(p, sp, 0.085, tintA(vec3(1.0, 0.5, 0.25), 0.15), 0.42) * (1.0 - sm * 0.7);
  return c;
}

/** Dune profile: broad undulation + sharp ridged crests. */
float duneH(float x, float seed) {
  float n = fbm1_3(x * 0.8 + seed);
  float w = x * 1.6 + seed * 3.1 + 1.1 * noise1(x * 0.55 + seed);
  float r = 1.0 - abs(noise1(w) * 2.0 - 1.0);
  float r2 = 1.0 - abs(noise1(w * 2.37 + 5.0) * 2.0 - 1.0);
  return 0.42 * n + (0.4 * r * r + 0.18 * r2 * r2) * (0.4 + 0.6 * noise1(x * 0.45 + seed * 2.0));
}

/** Paints one dune range. near 0 (far) .. 1 (near). */
/** Extra large-scale shape for the nearest range: big dunes at the sides, low in the middle. */
float nearShape(float x, float A) {
  return 0.24 * exp(-pow((x - A * 0.16) / 0.42, 2.0)) + 0.16 * exp(-pow((x - A * 0.97) / 0.30, 2.0));
}

void dune(vec2 p, float h, float base, float amp, float freq, float seed, float near, float haze, vec3 hz, inout vec3 c) {
  float x = p.x * freq;
  float A = uRes.x / uRes.y;
  if (p.y > h + 0.004) return;
  // slanted terminator: sample the slope further left the deeper we are under the crest
  float depth = h - p.y;
  float xs = x - depth * freq * 0.55;
  float e = 0.01;
  float slope = amp * (duneH(xs + e, seed) - duneH(xs - e, seed)) / (2.0 * e * freq);
  if (near > 0.99) slope += (nearShape(p.x - depth * 0.55 + 0.01, A) - nearShape(p.x - depth * 0.55 - 0.01, A)) / 0.02;
  // lit faces descend toward the sun (right); light fades with depth below the crest (sand occlusion)
  float lit = smoothstep(0.12, -0.55, slope) * exp(-depth * mix(22.0, 6.0, near * near)); // faces sloping down to the right face the sun
  vec3 litC = mix(vec3(1.0, 0.58, 0.28), vec3(0.98, 0.70, 0.40), near);
  vec3 shC = mix(tintA(vec3(0.40, 0.16, 0.30), 0.35), tintA(vec3(0.24, 0.09, 0.20), 0.3), near);
  vec3 dc = mix(shC, litC, lit);
  // crest rim light and darker troughs
  dc += vec3(1.0, 0.7, 0.4) * 0.25 * exp(-depth * 260.0) * (0.3 + 0.7 * lit);
  dc *= mix(1.0, 0.72, smoothstep(0.0, 0.25, depth));
#if Q >= 2
  if (near > 0.5) {
    float rip = sin((p.y - h) * 420.0 + noise(p * vec2(30.0, 60.0)) * 6.0 + p.x * 40.0);
    dc *= 1.0 + 0.06 * rip * smoothstep(0.0, 0.03, depth);
  }
#endif
  dc = aerial(dc, hz, haze);
  c = mix(c, dc, aa(p.y - h, px() * 1.5));
}

/** One camel with a rider, walking right, feet on y = 0 (local), size s. */
float camel(vec2 q, float s, float ph) {
  q /= s;
  if (q.x < -1.3 || q.x > 1.4 || q.y < -0.1 || q.y > 2.4) return 0.0;
  float d = length((q - vec2(0.0, 1.0)) / vec2(0.75, 0.32)) - 1.0;             // body
  d = min(d, length((q - vec2(-0.05, 1.3)) / vec2(0.32, 0.3)) - 1.0);          // hump
  d = min(d, sdSegment(q, vec2(0.62, 1.05), vec2(0.95, 1.55)) / 0.16 - 1.0);   // neck
  d = min(d, length((q - vec2(1.08, 1.55)) / vec2(0.24, 0.12)) - 1.0);         // head
  d = min(d, length((q - vec2(-0.08, 1.75)) / vec2(0.12, 0.3)) - 1.0);         // rider
  d = min(d, length(q - vec2(-0.06, 2.1)) / 0.1 - 1.0);
  for (int i = 0; i < 4; i++) {
    float fi = float(i);
    float hx = (fi < 2.0 ? 0.45 : -0.45) + (mod(fi, 2.0) - 0.5) * 0.12;
    float sw = 0.18 * sin(ph + fi * 1.7 + (fi < 2.0 ? 0.0 : 3.14));
    d = min(d, sdSegment(q, vec2(hx, 0.9), vec2(hx + sw, 0.0)) / 0.075 - 1.0);
  }
  return aa(d * 0.08, px() * 1.2 / s);
}

float caravan(vec2 p, float A, float base, float amp, float freq, float seed) {
  float m = 0.0;
  float t = uTime * 0.006;
  for (int i = 0; i < 5; i++) {
#if Q == 0
    if (i > 2) break;
#endif
    float fi = float(i);
    float cx = mod(A * 0.30 + t - fi * 0.056, A + 0.4) - 0.2;
    float gy = base + amp * duneH(cx * freq, seed) - 0.003;
    m = max(m, camel(p - vec2(cx, gy), 0.0125, uTime * 2.2 + fi * 1.3));
  }
  return m;
}

vec3 scene(vec2 p, vec2 uv) {
  float A = uRes.x / uRes.y;
  vec2 par = uParallax * uIntensity;
  vec3 c = skySahara(p, A, par);
  vec3 hz = mix(vec3(1.0, 0.58, 0.42), tintA(vec3(0.85, 0.42, 0.50), 0.3), 0.35);
  // ranges far → near; heights once, then shade only the ranges not hidden by a nearer one
  if (p.y < YH + 0.06) {
    vec2 p0 = p + vec2(par.x * 0.008, 0.0);
    vec2 p1 = p + vec2(par.x * 0.016, 0.0);
    vec2 p2 = p + vec2(par.x * 0.03, 0.0);
    vec2 p3 = p + vec2(par.x * 0.06, 0.0);
    float h3 = -0.06 + 0.12 * duneH(p3.x * 1.1, 21.0) + nearShape(p3.x, A);
    float h2 = p.y < h3 - 0.004 ? 1.0 : 0.11 + 0.14 * duneH(p2.x * 0.9, 13.0);
    float h1 = p.y < min(h2, h3) - 0.004 ? 1.0 : YH - 0.08 + 0.10 * duneH(p1.x * 1.5, 7.0);
    float h0 = p.y < min(h1, min(h2, h3)) - 0.004 ? 1.0 : YH - 0.02 + 0.06 * duneH(p0.x * 2.2, 1.0);
    bool hid0 = p.y < min(h1, min(h2, h3)) - 0.004;
    bool hid1 = p.y < min(h2, h3) - 0.004;
    bool hid2 = p.y < h3 - 0.004;
    if (!hid0) dune(p0, h0, YH - 0.02, 0.06, 2.2, 1.0, 0.0, 0.62, hz, c);
    if (!hid1) {
      dune(p1, h1, YH - 0.08, 0.10, 1.5, 7.0, 0.25, 0.42, hz, c);
      if (abs(p.y - YH + 0.06) < 0.06) {
        float cv = caravan(p1, A, YH - 0.08, 0.10, 1.5, 7.0);
        c = mix(c, aerial(vec3(0.16, 0.06, 0.12), hz, 0.25), cv);
      }
    }
    if (!hid2) dune(p2, h2, 0.11, 0.14, 0.9, 13.0, 0.6, 0.2, hz, c);
    dune(p3, h3, -0.06, 0.12, 1.1, 21.0, 1.0, 0.0, hz, c);
  }
  // blowing sand: streaks hugging the dunes + flying grains
  float wind = p.y > 0.4 ? 0.0 : fbm3(vec2(p.x * 3.0 - uTime * 0.25, p.y * 40.0)) * smoothstep(0.4, 0.05, p.y);
  c += vec3(1.0, 0.7, 0.45) * smoothstep(0.5, 0.85, wind) * 0.10;
  float gr = motes(p + vec2(uTime * 0.12, sin(p.x * 3.0 + uTime) * 0.01), 0.035, 0.25, 0.0012, 4.0) * smoothstep(0.5, 0.1, p.y);
  c += vec3(1.0, 0.8, 0.55) * gr * 0.35;
#if Q >= 2
  gr = motes(p * 0.7 + vec2(uTime * 0.2, 0.0), 0.05, 0.2, 0.002, 9.0) * smoothstep(0.3, 0.0, p.y);
  c += vec3(1.0, 0.8, 0.55) * gr * 0.3;
#endif
  c *= 1.0 + 0.05 * beatPulse(4.0);
  return landFinish(c, p, A);
}
`;
