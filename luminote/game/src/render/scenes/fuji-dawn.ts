/**
 * fuji-dawn — Japan at sunrise. Indigo → violet → rose → gold sky, the sun
 * rising behind low ranges, lit stratus bands, a snow-capped volcano (generic
 * concave cone, alpenglow on the sunward face, snow gullies), hazy ranges, a
 * mirror lake with dawn mist, a black-pine silhouette, a cherry branch with
 * falling petals and a line of cranes. Accent tints the rose band, sun halo
 * and blossoms.
 */
export const FUJI_DAWN = /* glsl */ `
const float YL = 0.27;

vec2 sunPos(float A) { return vec2(A * 0.76, YL + 0.075); }

vec3 skyFuji(vec2 p, float A, vec2 par) {
  float y = p.y;
  vec3 gold = vec3(1.0, 0.70, 0.42);
  vec3 rose = tintA(vec3(0.93, 0.46, 0.55), 0.35);
  vec3 vio = vec3(0.42, 0.28, 0.58);
  vec3 ind = vec3(0.07, 0.07, 0.22);
  vec3 c = grad4(y, gold, rose, vio, ind, YL, YL + 0.14, YL + 0.36, 1.0);
  vec2 sp = sunPos(A) + par * 0.004;
  float sd = length((p - sp) * vec2(0.6, 1.0));
  c += vec3(1.0, 0.62, 0.35) * 0.35 * exp(-sd * 3.2) + tintA(vec3(1.0, 0.5, 0.5), 0.3) * 0.12 * exp(-sd * 1.2);
  c += vec3(0.8, 0.85, 1.0) * stars(p + par * 0.003, 0.03, 0.35, uTime) * smoothstep(0.7, 0.98, y) * 0.55;
  // sun disc (low, softened by haze)
  float sm = discMask(p, sp, 0.042);
  c = mix(c, vec3(1.0, 0.93, 0.78), sm);
  c += halo(p, sp, 0.042, tintA(vec3(1.0, 0.62, 0.38), 0.15), 0.9);
  // stratus bands lit from below by the sun
#if Q >= 1
  float cl1 = cloudBand(p + vec2(par.x * 0.006, 0.0), 0.47, 0.60, vec2(1.3, 9.0), 0.006, 0.50, 1.0);
  float cl2 = cloudBand(p + vec2(par.x * 0.004, 0.0), 0.64, 0.80, vec2(0.9, 7.0), 0.004, 0.55, 5.0);
  float lit = exp(-length((p - sp) * vec2(0.45, 1.0)) * 1.6);
  vec3 cb = mix(vec3(0.30, 0.20, 0.42), tintA(vec3(1.0, 0.55, 0.50), 0.3), 0.35 + 0.65 * lit);
  c = mix(c, cb, cl1 * 0.85);
  vec3 cb2 = mix(vec3(0.20, 0.15, 0.36), tintA(vec3(0.95, 0.52, 0.62), 0.35), 0.25 + 0.5 * lit);
  c = mix(c, cb2, cl2 * 0.7);
#endif
  return c;
}

/** Volcano profile height at x (cone with concave flanks and a flat crater rim). */
float fujiH(float x, float A) {
  float dx = x - A * 0.36;
  float u = abs(dx) / 0.78;
  float h = YL + 0.44 * pow(max(1.0 - u, 0.0), 1.75) + 0.012 * (fbm1_3(x * 14.0) - 0.5) * u;
  float top = YL + 0.405 + 0.004 * noise1(x * 90.0);
  return min(h, top);
}

vec3 land(vec2 p, float A, vec2 par, float sideLit) {
  vec3 c = skyFuji(p, A, par);
  vec3 hz = mix(vec3(1.0, 0.70, 0.52), tintA(vec3(0.9, 0.55, 0.62), 0.3), 0.4);
  // volcano
  float x1 = p.x + par.x * 0.008;
  float h = p.y > YL + 0.42 ? 0.0 : fujiH(x1, A);
  if (p.y < h + 0.01) {
    float dx = x1 - A * 0.36;
    float rel = (p.y - YL) / 0.405;
    float halfW = 0.78 * (1.0 - pow(clamp((p.y - YL) / 0.44, 0.0, 1.0), 1.0 / 1.75));
    float s = dx / max(halfW, 0.01);
    // radial coordinate from the summit: gullies and ridges fan out down the flanks
    float ang = dx / max(YL + 0.43 - p.y, 0.02);
    float gully = noise(vec2(ang * 7.0, p.y * 1.5)) * 0.6 + noise(vec2(ang * 19.0 + 4.0, p.y * 3.0)) * 0.4;
    float snowline = 0.56 - 0.30 * gully * gully + 0.05 * noise1(ang * 3.0);
    float snow = smoothstep(snowline, snowline + 0.025, rel);
    float face = smoothstep(-0.7, 0.8, s);
    vec3 rock = mix(vec3(0.13, 0.12, 0.28), vec3(0.30, 0.21, 0.36), face * face);
    rock *= 0.85 + 0.3 * gully;
    vec3 shadowSnow = vec3(0.50, 0.55, 0.80);
    vec3 litSnow = tintA(vec3(1.0, 0.80, 0.76), 0.22);
    vec3 snowC = mix(shadowSnow, litSnow, face) * (0.78 + 0.3 * smoothstep(0.25, 0.85, gully));
    vec3 mc = mix(rock, snowC, snow);
    mc = aerial(mc, hz, 0.45 * (1.0 - smoothstep(0.0, 0.5, rel)) + 0.1);
    c = mix(c, mc, aa(p.y - h, px() * 1.5));
  }
  // far range (hazy)
  float x2 = p.x + par.x * 0.016;
  // dawn mist on the waterline
  c += mix(vec3(1.0, 0.66, 0.5), uAccent, 0.15) * 0.16 * exp(-abs(p.y - YL - 0.012) * 40.0) * sideLit;
  if (p.y > YL + 0.12) return c;
  float h2 = YL + 0.035 + 0.075 * fbm1_L(x2 * 2.6 + 4.0) * smoothstep(0.0, 0.3, abs(x2 - A * 0.36) - 0.12);
  if (p.y < h2) c = mix(c, aerial(vec3(0.25, 0.18, 0.36), hz, 0.55), aa(p.y - h2, px() * 1.5));
  // near range with conifers
  float x3 = p.x + par.x * 0.03;
  float h3 = YL + 0.012 + 0.045 * fbm1_L(x3 * 4.2 + 11.0);
  float tr = conifers(vec2(x3, p.y), h3, 0.011, 0.006, 0.02, 0.55, 3.0);
  vec3 nc = aerial(vec3(0.10, 0.07, 0.17), hz, 0.34);
  c = mix(c, nc, tr);
  return c;
}

/** Black pine on the left: leaning trunk and flat-bottomed cloud-pruned foliage pads. */
float pine(vec2 p, float A, vec2 par, out float shade) {
  vec2 q = p - vec2(A * 0.075 + par.x * 0.06, 0.0);
  shade = 0.0;
  if (q.x > 0.4 || q.x < -0.2 || q.y > 0.92) return 0.0;
  float tx = 0.025 * sin(q.y * 5.0 + 0.3) + 0.11 * q.y * q.y;
  float trunk = aa(abs(q.x - tx) - mix(0.02, 0.006, q.y / 0.85), px() * 1.5) * step(q.y, 0.84);
  float m = trunk;
  // hand-placed pads: (x offset from trunk, height, half-width, half-height)
  const vec4 PADS[6] = vec4[6](vec4(0.085, 0.47, 0.10, 0.026), vec4(-0.045, 0.56, 0.06, 0.02), vec4(0.13, 0.62, 0.12, 0.03),
                               vec4(0.03, 0.71, 0.09, 0.028), vec4(0.17, 0.76, 0.08, 0.024), vec4(0.07, 0.84, 0.075, 0.026));
  for (int i = 0; i < 6; i++) {
    float fi = float(i);
#if Q == 0
    if (i == 1 || i == 4) continue;
#endif
    vec4 P = PADS[i];
    float yy = P.y;
    float txy = 0.025 * sin(yy * 5.0 + 0.3) + 0.11 * yy * yy;
    vec2 c = vec2(txy + P.x, yy);
    vec2 r = P.zw;
    float side = sign(P.x);
    vec2 d = (q - c) / r;
    if (d.y < 0.0) d.y *= 2.0;
    float edge = 0.3 * (noise((q - c) * 48.0 + fi * 7.0) - 0.5) + 0.15 * (noise((q - c) * 110.0) - 0.5);
    float pad = aa((length(d) - 1.0 - edge) * r.y, px() * 1.5);
    float br = aa(sdSegment(q, vec2(txy, yy - 0.03), c - vec2(side * r.x * 0.3, 0.0)) - 0.0035, px() * 1.5);
    m = max(m, max(pad, br));
    shade = max(shade, pad * smoothstep(0.0, 0.9, d.y));
  }
  return m;
}

/** Cherry branch from the top-right corner: blossom colour (rgb, a) over wood (returned via wood). */
vec4 blossomBranch(vec2 p, float A, vec2 par, out float wood) {
  vec2 q = p + par * 0.07;
  float x0 = A * 0.64;
  wood = 0.0;
  if (q.x < x0 - 0.06 || q.y < 0.74) return vec4(0.0);
  float sway = 0.006 * sin(uTime * 0.8) * uIntensity;
  float u = (q.x - x0) / (A - x0);
  float yb = 0.87 + 0.12 * u * u + 0.012 * sin(u * 9.0) + sway * (1.0 - u);
  wood = aa(abs(q.y - yb) - mix(0.0015, 0.009, clamp(u, 0.0, 1.0)), px() * 1.4) * step(0.0, u);
  float u2 = (q.x - x0 - 0.12) / 0.2;
  float yt = yb - 0.06 * u2 + 0.02;
  wood = max(wood, aa(abs(q.y - yt) - 0.0016, px() * 1.4) * step(0.0, u2) * step(u2, 1.0));
  // flowers on two jittered grids, only near the branch
  vec4 acc = vec4(0.0);
  for (int g = 0; g < 2; g++) {
    float cs = 0.019;
    vec2 gq = q + float(g) * vec2(0.0093, 0.0071);
    vec2 cell = floor(gq / cs);
    vec2 h = hash22(cell + float(g) * 17.0);
    vec2 ctr = (cell + 0.25 + 0.5 * hash22(cell + 5.1)) * cs;
    float uc = (ctr.x - x0) / (A - x0);
    float ybc = 0.87 + 0.12 * uc * uc + 0.012 * sin(uc * 9.0) + sway * (1.0 - uc);
    float near = min(abs(ctr.y - ybc + 0.004), abs(ctr.y - (ybc - 0.06 * ((ctr.x - x0 - 0.12) / 0.2) + 0.02)) + step(0.0, -(ctr.x - x0 - 0.12)) * 9.0);
    if (near > 0.026 * (0.5 + h.y) || uc < -0.05 || h.x > 0.8) continue;
    vec2 d = gq - ctr;
    float th = atan(d.y, d.x) + h.x * 6.0;
    float R = cs * (0.36 + 0.14 * h.y);
    float rf = R * (0.72 + 0.28 * abs(cos(th * 2.5)));
    float f = aa(length(d) - rf, px() * 1.4);
    vec3 col = tintA(vec3(1.0, 0.76, 0.86), 0.3) * (0.82 + 0.18 * h.y);
    col = mix(col, tintA(vec3(0.85, 0.32, 0.5), 0.4), smoothstep(R * 0.45, 0.0, length(d)));
    acc = mix(acc, vec4(col, 1.0), f);
  }
  return acc;
}

vec4 petal(vec2 p, float cs, float speed, float size, float seed, float dens) {
  vec2 q = p;
  q.y += uTime * speed;
  q.x += uTime * speed * 0.6 + sin(q.y * 3.0 + seed) * 0.03;
  vec2 cell = floor(q / cs);
  vec2 h = hash22(cell + seed);
  if (h.x > dens) return vec4(0.0);
  vec2 ctr = (cell + 0.2 + 0.6 * hash22(cell + seed * 1.7)) * cs;
  vec2 d = q - ctr;
  float ang = uTime * (0.8 + h.y * 1.6) + h.x * 6.0;
  d = mat2(cos(ang), sin(ang), -sin(ang), cos(ang)) * d;
  d.x /= 0.45 + 0.55 * abs(sin(ang * 0.7 + h.y * 3.0));
  float r = length(d / (size * vec2(1.0, 0.6)));
  return vec4(tintA(vec3(1.0, 0.74, 0.84), 0.3) * (0.75 + 0.25 * (1.0 - r)), smoothstep(1.0, 0.7, r));
}

vec3 scene(vec2 p, vec2 uv) {
  float A = uRes.x / uRes.y;
  vec2 par = uParallax * uIntensity;
  vec3 c;
  if (p.y >= YL) {
    c = land(p, A, par, 1.0);
  } else {
    vec2 rp = mirror(p, YL, 0.010, 90.0);
    c = land(rp, A, par, 0.0);
    float dp = YL - p.y;
    c = mix(c * 0.78, vec3(0.06, 0.05, 0.14), smoothstep(0.0, 0.3, dp) * 0.55);
    c += vec3(1.0, 0.75, 0.55) * glitter(p, YL, sunPos(A).x + par.x * 0.004, 0.02) * 0.32 * (1.0 - smoothstep(0.0, 0.25, dp));
    c += vec3(1.0, 0.7, 0.6) * 0.08 * exp(-dp * 18.0);
  }
  // low mist drifting over the lake
#if Q >= 1
  float mist = abs(p.y - YL) > 0.12 ? 0.0 : fbm3(vec2(p.x * 2.2 - uTime * 0.02, p.y * 14.0)) * exp(-abs(p.y - YL + 0.01) * 18.0);
  c = mix(c, mix(vec3(0.95, 0.72, 0.68), uAccent, 0.12), smoothstep(0.25, 0.7, mist) * 0.35);
#endif
  // cranes
  float fl = flock(p + par * 0.012, A, uTime, 0.64, 0.018, 0.012, 2.0);
  c = mix(c, vec3(0.10, 0.07, 0.18), fl * 0.9);
  // foreground shore
  float shore = p.y > 0.1 ? 0.0 : aa(p.y - (0.035 + 0.03 * fbm1_3(p.x * 3.0 + par.x * 0.08) - 0.025 * smoothstep(A * 0.25, A * 0.5, p.x) * smoothstep(A * 0.8, A * 0.55, p.x)), px() * 1.5);
  c = mix(c, vec3(0.03, 0.025, 0.07), shore);
  float pshade;
  float pm = pine(p, A, par, pshade);
  c = mix(c, mix(vec3(0.025, 0.03, 0.06), vec3(0.12, 0.10, 0.18), pshade * 0.6), pm);
  float wood;
  vec4 bb = blossomBranch(p, A, par, wood);
  c = mix(c, vec3(0.08, 0.04, 0.07), wood);
  c = mix(c, bb.rgb, bb.a);
  vec4 pt = petal(p + par * 0.03, 0.17, 0.035, 0.007, 1.0, 0.35);
  c = mix(c, pt.rgb, pt.a * 0.9);
#if Q >= 2
  pt = petal(p + par * 0.05, 0.3, 0.05, 0.012, 9.0, 0.25);
  c = mix(c, pt.rgb, pt.a * 0.85);
#endif
  c *= 1.0 + 0.05 * beatPulse(4.0);
  return landFinish(c, p, A);
}
`;
