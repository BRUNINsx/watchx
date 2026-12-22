/**
 * aurora-fjord — Iceland at night. Navy sky with two star layers and the Milky
 * Way haze, folded aurora curtains (green core, accent-tinted upper fringe),
 * steep snow-dusted fjord walls converging on a far gap, a mirror fjord that
 * reflects the aurora, a red cabin with a warm window on the shore, a snowy
 * bank with spruces and slow snowfall.
 */
export const AURORA_FJORD = /* glsl */ `
const float YL = 0.30;

vec3 auroraF(vec2 p, float A) {
  vec3 acc = vec3(0.0);
  float en = clamp(uEnergy, 0.0, 1.0);
  float t = uTime;
  vec3 fringe = accentLight();
  for (int i = 0; i < 3; i++) {
#if Q == 0
    if (i > 1) break;
#endif
    float fi = float(i);
    float x = p.x * (0.8 + 0.25 * fi) + fi * 2.3;
    // arc across the sky: lower at the sides, higher in the middle
    float arc = 0.10 * (1.0 - pow((p.x / A - 0.55) * 1.6, 2.0));
    float base = 0.52 + 0.07 * fi + arc + 0.13 * (noise1(x * 1.3 + t * 0.03 + fi * 2.0) - 0.5) + 0.04 * sin(x * 3.1 + t * 0.07 + fi);
    float dy = p.y - base;
    if (dy < -0.05) continue;
    float fold = noise1(x * 2.4 - t * (0.09 + 0.1 * en));
    float rays = noise(vec2(x * 38.0 + fold * 8.0, t * (0.2 + 0.2 * en) + fi * 5.0));
    rays = 0.3 + 0.7 * rays * rays;
    float h = 0.15 + 0.12 * noise1(x * 1.5 + 3.0 * fi);
    float v = smoothstep(-0.03, 0.015, dy) * exp(-max(dy, 0.0) / h * 2.2);
    float edge = exp(-abs(dy) * 60.0) * 0.6;
    float patchy = smoothstep(0.12, 0.7, noise1(x * 0.8 + t * 0.025 + fi * 5.0));
    float strength = (v + edge) * rays * (0.3 + 0.7 * patchy);
    vec3 col = mix(vec3(0.20, 1.0, 0.55), vec3(0.25, 0.95, 0.85), fi * 0.4);
    col = mix(col, mix(vec3(0.75, 0.35, 1.0), fringe, 0.6), smoothstep(0.02, h * 1.4, dy));
    acc += col * strength * (0.9 - 0.15 * fi);
  }
  return acc * (0.55 + 0.6 * en + 0.2 * beatPulse(4.0));
}

float wallH(float x, float A) {
  float left = 0.34 * smoothstep(A * 0.46, A * 0.04, x) + 0.06 * smoothstep(A * 0.2, 0.0, x);
  float right = 0.27 * smoothstep(A * 0.60, A * 0.93, x);
  return YL + 0.012 + left + right + 0.09 * ridgeL(x * 3.3 + 2.0) * (0.35 + left * 2.0 + right * 2.0);
}

vec3 world(vec2 p, float A, vec2 par, float isRefl) {
  float y = p.y;
  vec3 c = grad4(y, vec3(0.06, 0.16, 0.24), vec3(0.04, 0.09, 0.19), vec3(0.02, 0.04, 0.12), vec3(0.01, 0.012, 0.05), YL, YL + 0.15, 0.6, 1.0);
  c += vec3(0.85, 0.92, 1.0) * stars(p + par * 0.003, 0.026, 0.42, uTime) * smoothstep(0.38, 0.7, y) * 0.85;
#if Q >= 3
  c += vec3(0.85, 0.92, 1.0) * stars(p + par * 0.006 + 5.0, 0.055, 0.3, uTime * 1.3) * smoothstep(0.4, 0.7, y);
#endif
  // milky way haze
#if Q >= 1
  float mw = y < 0.5 ? 0.0 : fbm3(vec2((p.x + p.y * 0.6) * 3.0, (p.y - p.x * 0.35) * 9.0)) * exp(-pow((p.y - 0.85 + 0.25 * (p.x / A)) * 5.0, 2.0));
  c += vec3(0.30, 0.32, 0.45) * smoothstep(0.35, 0.8, mw) * 0.25;
#endif
  vec3 au = y < 0.36 ? vec3(0.0) : auroraF(p + vec2(par.x * 0.008, 0.0), A);
  c += au;
  c += vec3(0.08, 0.35, 0.3) * 0.18 * exp(-(y - YL) * 9.0);
  vec3 auAmb = au * 0.0 + vec3(0.15, 0.6, 0.45) * 0.4 + accentLight() * 0.08;
  // far mountains in the gap
  float xf = p.x + par.x * 0.01;
  float hf = y > YL + 0.11 ? 0.0 : YL + 0.03 + 0.07 * ridgeL(xf * 4.0 + 11.0);
  if (y < hf) {
    vec3 fc = mix(vec3(0.10, 0.17, 0.27), vec3(0.42, 0.55, 0.62) + auAmb * 0.2, smoothstep(hf - 0.03, hf, y));
    c = mix(c, aerial(fc, vec3(0.07, 0.16, 0.24), 0.45), aa(y - hf, px() * 1.5));
  }
  // fjord walls
  float xw = p.x + par.x * 0.022;
  float hw = wallH(xw, A);
  if (y < hw + 0.004) {
    float e = 0.004;
    float slope = (wallH(xw + e, A) - hw) / e;
    float depth = hw - y;
    // snow on ledges (strata parallel to the slope) broken by vertical gullies
    float wx = xw + 0.02 * noise(vec2(xw * 12.0, y * 12.0));
    float strata = noise(vec2(wx * 10.0, depth * 48.0 + wx * 4.0)) * 0.6 + noise(vec2(wx * 26.0, depth * 110.0)) * 0.4;
    float gully = noise(vec2(wx * 30.0, y * 3.0));
    float snow = smoothstep(0.5, 0.56, strata * 0.8 + gully * 0.3 + 0.3 * exp(-depth * 30.0) - 0.08);
    snow *= 0.55 + 0.45 * exp(-depth * 4.0);
    vec3 rock = vec3(0.05, 0.065, 0.11) * (0.75 + 0.5 * strata);
    vec3 sn = vec3(0.30, 0.40, 0.52) * (0.65 + 0.35 * smoothstep(-1.0, 1.0, -slope)) + auAmb * 0.3;
    vec3 wc = mix(rock, sn, snow);
    wc = aerial(wc, vec3(0.06, 0.13, 0.22), 0.25 * exp(-depth * 4.0));
    c = mix(c, wc, aa(y - hw, px() * 1.5));
  }
  // cabin on the right shore
  vec2 cq = p - vec2(A * 0.77 + par.x * 0.03, YL + 0.004);
  float body = sdBox(cq - vec2(0.0, 0.012), vec2(0.022, 0.012));
  float roof = max(abs(cq.x) * 0.62 + (cq.y - 0.04), -(cq.y - 0.022));
  float cab = aa(min(body, roof * 0.8), px() * 1.3);
  vec3 cabC = mix(vec3(0.30, 0.05, 0.06), vec3(0.55, 0.62, 0.72), step(0.021, cq.y));
  float win = aa(sdBox(cq - vec2(0.008, 0.012), vec2(0.0045, 0.004)), px());
  float flick = 0.9 + 0.1 * noise1(uTime * 3.0);
  cabC = mix(cabC, vec3(1.0, 0.72, 0.36) * 1.4 * flick, win);
  c = mix(c, cabC, cab);
  c += vec3(1.0, 0.6, 0.3) * 0.25 * glow(length(cq - vec2(0.008, 0.012)), 0.012) * flick;
  return c;
}

vec3 scene(vec2 p, vec2 uv) {
  float A = uRes.x / uRes.y;
  vec2 par = uParallax * uIntensity;
  vec3 c;
  if (p.y >= YL) {
    c = world(p, A, par, 0.0);
  } else {
    vec2 rp = mirror(p, YL, 0.008, 110.0);
    float dp = YL - p.y;
    c = world(rp, A, par, 1.0) * (0.62 - dp * 0.6);
    c = mix(c, vec3(0.01, 0.02, 0.05), smoothstep(0.0, 0.3, dp) * 0.45);
    c += vec3(1.0, 0.65, 0.35) * glitter(p, YL, A * 0.778 + par.x * 0.03, 0.004) * 0.25 * exp(-dp * 10.0);
  }
  // snowy bank with spruces (bottom left) and a low bank on the right
  float bx = p.x + par.x * 0.06;
  if (p.y < 0.36) {
  float bank = -0.03 + 0.17 * smoothstep(A * 0.42, 0.0, bx) + 0.02 * fbm1_3(bx * 6.0);
  float bankR = -0.03 + 0.10 * smoothstep(A * 0.78, A, bx) + 0.015 * fbm1_3(bx * 7.0 + 3.0);
  bank = max(bank, bankR);
  float bm = aa(p.y - bank, px() * 1.5);
  vec3 bankC = mix(vec3(0.05, 0.08, 0.13), vec3(0.32, 0.42, 0.52), smoothstep(bank - 0.03, bank, p.y)) + vec3(0.1, 0.4, 0.3) * 0.08;
  c = mix(c, bankC, bm);
  float above = step(bank - 0.004, p.y);
  float tr = conifers(vec2(bx, p.y), bank - 0.004, 0.028, 0.05, 0.15, 0.6, 7.0) * smoothstep(A * 0.32, A * 0.26, bx);
  tr = max(tr, conifers(vec2(bx, p.y), bank - 0.004, 0.022, 0.03, 0.08, 0.5, 12.0) * smoothstep(A * 0.84, A * 0.9, bx));
  tr *= above;
  vec3 treeC = mix(vec3(0.015, 0.025, 0.04), vec3(0.20, 0.27, 0.34), 0.35 * step(0.6, noise(p * vec2(300.0, 90.0))));
  c = mix(c, treeC, tr);
  }
  // snowfall
  for (int i = 0; i < 2; i++) {
#if Q < 3
    if (i > 0) break;
#endif
    float fi = float(i);
    vec2 sp = p + par * (0.02 + 0.03 * fi) + vec2(sin(uTime * 0.4 + p.y * 5.0 + fi) * 0.012, uTime * (0.03 + 0.025 * fi));
    c += vec3(0.85, 0.92, 1.0) * motes(sp, 0.05 + 0.04 * fi, 0.35, 0.0016 + 0.0012 * fi, 3.0 + fi * 7.0) * 0.35;
  }
  c *= 1.0 + 0.04 * beatPulse(4.0);
  return landFinish(c, p, A);
}
`;
