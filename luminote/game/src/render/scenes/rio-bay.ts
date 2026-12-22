/**
 * rio-bay — a tropical bay at night. Navy sky warmed by the city glow at the
 * horizon, moon with lit clouds, two granite domes rising from the water
 * (generic sugarloaf-like rocks) joined by a cable car with a lit gondola,
 * forested hills with hillside lights, a waterfront of buildings and street
 * lamps, a mirror bay with stretched light reflections and the moon path, a
 * beach with foam, and palm silhouettes. Accent tints the horizon glow and a
 * share of the city lights.
 */
export const RIO_BAY = /* glsl */ `
const float YL = 0.25;

vec2 moonP(float A) { return vec2(A * 0.83, 0.79); }

/** Granite dome: steep flanks, rounded top; wl / wr = half-widths left / right of the summit. */
float domeH(float x, float cx, float wl, float wr, float H) {
  float u = (x - cx) / (x < cx ? wl : wr);
  float k = max(1.0 - u * u, 0.0);
  return YL - 0.01 + H * pow(k, 0.42);
}

float hillsH(float x, float A) {
  float big = 0.27 * exp(-pow((x - A * 0.10) / (A * 0.17), 2.0)) + 0.16 * exp(-pow((x - A * 0.34) / (A * 0.10), 2.0));
  return YL + 0.02 + big + 0.025 * fbm1_3(x * 9.0);
}

vec3 cityLight(float h) {
  vec3 warm = mix(vec3(1.0, 0.72, 0.38), vec3(1.0, 0.88, 0.65), fract(h * 7.0));
  return h > 0.82 ? accentLight() : warm;
}

vec3 world(vec2 p, float A, vec2 par, float refl) {
  float y = p.y;
  vec3 c = grad4(y, tintA(vec3(0.55, 0.30, 0.38), 0.3), vec3(0.22, 0.14, 0.32), vec3(0.06, 0.07, 0.20), vec3(0.015, 0.02, 0.07), YL, YL + 0.12, YL + 0.36, 1.0);
  c += vec3(0.85, 0.9, 1.0) * stars(p + par * 0.003, 0.03, 0.3, uTime) * smoothstep(0.5, 0.85, y) * 0.6;
  vec2 mp = moonP(A) + par * 0.004;
  float md = length(p - mp);
  float disc = discMask(p, mp, 0.038);
  float cr = md > 0.04 ? 0.5 : noise((p - mp) * 30.0) * 0.6 + noise((p - mp) * 70.0) * 0.4;
  c = mix(c, vec3(1.0, 0.97, 0.9) * (0.82 + 0.18 * smoothstep(0.3, 0.7, cr)), disc);
  c += vec3(0.75, 0.82, 1.0) * (0.25 * glow(max(md - 0.03, 0.0), 0.03) + 0.1 * glow(md, 0.18));
#if Q >= 1
  float cl = cloudBand(p + vec2(par.x * 0.005, 0.0), 0.55, 0.85, vec2(1.6, 6.0), 0.008, 0.55, 2.0);
  vec3 cc = mix(vec3(0.12, 0.12, 0.25), vec3(0.62, 0.66, 0.82), exp(-md * 5.0));
  c = mix(c, cc, cl * 0.75);
#endif
  // far hills across the bay
  float xf = p.x + par.x * 0.01;
  float hf = y > YL + 0.05 ? 0.0 : YL + 0.012 + 0.035 * fbm1_3(xf * 5.0 + 3.0);
  if (y < hf) c = mix(c, vec3(0.10, 0.08, 0.20), aa(y - hf, px() * 1.5));
  // granite domes + cable car
  float xd = p.x + par.x * 0.02;
  float h1 = domeH(xd, A * 0.71, 0.075, 0.12, 0.30);
  float h2 = domeH(xd, A * 0.585, 0.07, 0.06, 0.15);
  float h3 = domeH(xd, A * 0.80, 0.05, 0.08, 0.07);
  float hd = max(max(h1, h2), h3);
  if (y < hd + 0.003) {
    bool big = h1 >= max(h2, h3);
    float cx = big ? A * 0.70 : A * 0.585;
    float u = (xd - cx) / (big ? 0.1 : 0.065);
    float streak = noise(vec2(xd * 120.0, y * 6.0));
    vec3 rc = mix(vec3(0.05, 0.05, 0.12), vec3(0.24, 0.26, 0.38), smoothstep(-0.2, 0.9, u) * (0.6 + 0.4 * streak));
    rc += vec3(0.6, 0.7, 1.0) * 0.18 * exp(-(hd - y) * 90.0) * smoothstep(-0.3, 0.6, u);
    float veg = canopy(vec2(xd, y), YL + 0.02 + 0.03 * noise1(xd * 20.0), 0.012, 0.008, 0.016, 5.0);
    rc = mix(rc, vec3(0.02, 0.05, 0.05), veg);
    c = mix(c, rc, aa(y - hd, px() * 1.5));
  }
  vec2 ca = vec2(A * 0.585, YL - 0.01 + 0.15);
  vec2 cb = vec2(A * 0.71, YL - 0.01 + 0.30);
  float cu = (xd - ca.x) / (cb.x - ca.x);
  if (cu > 0.0 && cu < 1.0) {
    float cy = mix(ca.y, cb.y, cu) - 0.03 * 4.0 * cu * (1.0 - cu);
    c = mix(c, vec3(0.02, 0.02, 0.05), aa(abs(y - cy) - px() * 0.4, px() * 1.2) * 0.9);
  }
  float gu = 0.5 + 0.45 * sin(uTime * 0.05);
  vec2 gp = vec2(mix(ca.x, cb.x, gu), mix(ca.y, cb.y, gu) - 0.03 * 4.0 * gu * (1.0 - gu) - 0.009);
  float gond = aa(sdBox(vec2(xd, y) - gp, vec2(0.006, 0.0045)) - 0.001, px());
  c = mix(c, vec3(1.0, 0.85, 0.6), gond);
  c += vec3(1.0, 0.75, 0.45) * 0.2 * glow(length(vec2(xd, y) - gp), 0.008);
  // forested hills on the left with hillside lights
  float xh = p.x + par.x * 0.03;
  float hh = y > YL + 0.33 || xh > A * 0.62 ? 0.0 : hillsH(xh, A);
  float hm = y > hh + 0.03 ? 0.0 : canopy(vec2(xh, y), hh - 0.01, 0.018, 0.008, 0.016, 9.0);
  if (hm > 0.0) {
    vec3 hc = vec3(0.02, 0.045, 0.06) + vec3(0.25, 0.3, 0.5) * 0.08 * smoothstep(hh - 0.06, hh, y);
    vec2 g = vec2(xh, y) / 0.0075;
    vec2 gc = floor(g);
    float hr = hash12(gc + 41.0);
    float dens = smoothstep(YL + 0.15, YL + 0.02, y) * 0.22 * smoothstep(A * 0.42, A * 0.2, xh) + 0.015;
    float lamp = step(1.0 - dens, hr) * smoothstep(0.38, 0.1, length(fract(g) - 0.5));
    hc += cityLight(hash12(gc + 7.0)) * lamp * (0.7 + 0.3 * sin(uTime * 2.0 + hr * 50.0));
    c = mix(c, hc, hm);
  }
  // waterfront buildings
  float xb = p.x + par.x * 0.035;
  float bid = floor(xb / 0.016);
  float bh = YL + 0.006 + (0.012 + 0.03 * hash11(bid)) * smoothstep(A * 0.55, A * 0.3, xb);
  if (xb < A * 0.56 && y < bh) {
    vec3 bc = vec3(0.04, 0.04, 0.09);
    vec2 wg = vec2(xb / 0.004, (y - YL) / 0.0055);
    float on = step(0.78, hash12(floor(wg) + bid)) * step(0.35, fract(wg.x)) * step(0.4, fract(wg.y));
    bc += cityLight(hash12(floor(wg) * 1.3)) * on * 0.75 * step(y, bh - 0.003);
    c = mix(c, bc, aa(y - bh, px() * 1.2));
  }
  // promenade lamps
  float lx = fract(xb / 0.022);
  float lamps = abs(y - YL) > 0.03 ? 0.0 : glow(length(vec2((lx - 0.5) * 0.022, y - YL - 0.006)), 0.0022) * step(xb, A * 0.63);
  c += vec3(1.0, 0.75, 0.42) * lamps * 0.7;
  // horizon glow of the city
  c += tintA(vec3(1.0, 0.55, 0.40), 0.35) * 0.10 * exp(-abs(y - YL) * 25.0) * (1.0 - refl * 0.4);
  return c;
}

/** Palm: curved trunk + drooping serrated fronds. Coverage. */
float palm(vec2 p, vec2 base, float H, float lean, float s) {
  vec2 q = p - base;
  if (q.y < -0.01 || q.y > H + 0.2 * s || abs(q.x - lean * 0.5) > 0.32 * s + abs(lean)) return 0.0;
  float t = clamp(q.y / H, 0.0, 1.0);
  float tx = lean * t * t;
  float m = aa(abs(q.x - tx) - mix(0.009, 0.005, t) * s, px() * 1.4) * step(q.y, H);
  vec2 crown = vec2(lean, H);
  vec2 d = q - crown;
  if (dot(d, d) > 0.05 * s * s) return m;
  float sway = 0.05 * sin(uTime * 0.9 + base.x * 3.0) * uIntensity;
  for (int i = 0; i < 7; i++) {
    float fi = float(i);
    float a = mix(-0.25, 3.39, fi / 6.0) + 0.25 * (hash11(fi * 3.1 + base.x) - 0.5) + sway * (1.0 + 0.3 * fi);
    if (i == 3) a += 0.5;
    vec2 dir = vec2(cos(a), sin(a));
    float x = dot(d, dir);
    float y = dot(d, vec2(-dir.y, dir.x));
    float L = 0.2 * s * (0.8 + 0.2 * hash11(fi + base.x));
    if (x < 0.0 || x > L) continue;
    float sx = dir.x >= 0.0 ? 1.0 : -1.0;
    // gravity bends every frond down and outward (perpendicular coordinate y grows to the frond's left)
    float droop = -1.4 * x * x / L * (dir.x + 0.6 * sx * (1.0 - abs(dir.x)));
    float leaf = fract(x * 75.0 / s);
    float w = 0.026 * s * pow(sin(3.1416 * min(x / L * 1.15, 1.0)), 0.7) * (0.35 + 0.65 * smoothstep(0.0, 0.7, leaf));
    // leaflets hang below the rib
    float yy = y - droop;
    if (yy * sx > 0.0) w *= 0.35;
    m = max(m, aa(abs(yy) - w, px() * 1.4));
  }
  return m;
}

vec3 scene(vec2 p, vec2 uv) {
  float A = uRes.x / uRes.y;
  vec2 par = uParallax * uIntensity;
  vec3 c;
  if (p.y >= YL) {
    c = world(p, A, par, 0.0);
  } else {
    float dp = YL - p.y;
    // stretched reflections: lights smear into vertical streaks on the ripples
    float rip = noise(vec2(p.x * 40.0, dp * 260.0 / (0.3 + dp * 5.0) - uTime * 0.9)) - 0.5;
    vec2 rp = vec2(p.x + rip * 0.006 * (0.3 + dp * 6.0), YL + dp * 0.55);
    c = world(rp, A, par, 1.0) * 0.55;
    c = mix(c, vec3(0.01, 0.015, 0.05), smoothstep(0.0, 0.22, dp) * 0.5);
    c += vec3(0.85, 0.9, 1.0) * glitter(p, YL, moonP(A).x + par.x * 0.004, 0.012) * 0.35;
  }
  // beach and foam
  float bx = p.x + par.x * 0.06;
  float beach = 0.055 + 0.03 * fbm1_3(bx * 2.5) + 0.03 * smoothstep(A * 0.5, A, bx);
  float wave = beach + 0.006 * sin(bx * 30.0 - uTime * 0.8) + 0.004 * sin(uTime * 0.6);
  float foam = exp(-abs(p.y - wave) * 600.0) * (0.5 + 0.5 * noise(vec2(bx * 60.0, uTime)));
  c += vec3(0.6, 0.7, 0.85) * foam * 0.25;
  c = mix(c, mix(vec3(0.05, 0.045, 0.09), vec3(0.13, 0.11, 0.17), smoothstep(0.0, beach, p.y)), aa(p.y - beach, px() * 1.5));
  // palms
  float pm = palm(p + par * 0.08, vec2(A * 0.93, 0.0), 0.58, -0.07, 1.0);
  pm = max(pm, palm(p + par * 0.08, vec2(A * 0.985, 0.0), 0.44, 0.05, 0.85));
  pm = max(pm, palm(p + par * 0.07, vec2(A * 0.04, 0.02), 0.40, 0.06, 0.8));
  c = mix(c, vec3(0.012, 0.012, 0.03), pm);
  // fireflies / warm dust over the beach
  c += vec3(1.0, 0.8, 0.5) * motes(p + par * 0.04 + vec2(0.0, uTime * 0.004), 0.08, 0.2, 0.0015, 6.0) * 0.3 * smoothstep(0.35, 0.05, p.y);
  c *= 1.0 + 0.05 * beatPulse(4.0);
  return landFinish(c, p, A);
}
`;
