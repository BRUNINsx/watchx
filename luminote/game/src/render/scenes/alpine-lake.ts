/**
 * alpine-lake — the Alps at blue hour. Deep blue sky with the pink Earth-shadow
 * band (accent-tinted alpenglow), an evening planet and first stars, a jagged
 * range led by a pyramidal horn whose summits still catch the last pink light,
 * snowfields and rock ribs, forested slopes on both sides, a chalet with warm
 * windows, a mirror-still lake with drifting mist and foreground boulders.
 */
export const ALPINE_LAKE = /* glsl */ `
const float YL = 0.30;

float rangeH(float x, float A) {
  float horn = 0.46 * max(1.0 - abs(x - A * 0.62) / 0.16, 0.0);
  horn = horn * horn * (3.0 - 2.0 * horn / 0.46) * 0.5 + horn * 0.5;
  // warped, lower-frequency ridges whose height is modulated by broad massifs,
  // so peaks differ in size, spacing and slope instead of a regular saw blade
  float w = x * 1.9 + 3.0 + 0.55 * noise1(x * 1.3 + 1.7);
  float r = ridgeL(w);
  float massif = 0.45 + 0.85 * noise1(x * 0.8 + 11.0);
  float second = 0.15 * exp(-pow((x - A * 0.31) / 0.12, 2.0)) * (0.55 + 0.6 * r);
  float shoulder = 0.04 * noise1(x * 0.55 + 2.0);
  float env = 0.13 + 0.08 * smoothstep(A * 0.2, A * 0.55, x) * smoothstep(A * 1.05, A * 0.7, x);
  return YL + 0.07 + max(env * massif * r + 0.03 + shoulder + second, horn);
}

vec3 world(vec2 p, float A, vec2 par, float refl) {
  float y = p.y;
  vec3 belt = tintA(vec3(0.92, 0.62, 0.72), 0.4);
  vec3 c = grad4(y, vec3(0.52, 0.55, 0.78), belt, vec3(0.24, 0.30, 0.62), vec3(0.03, 0.05, 0.18), YL + 0.02, YL + 0.16, YL + 0.36, 1.0);
  c += vec3(0.85, 0.9, 1.0) * stars(p + par * 0.003, 0.032, 0.3, uTime) * smoothstep(0.62, 0.92, y) * 0.6;
  vec2 vp = vec2(A * 0.2, 0.74) + par * 0.003;
  c += vec3(1.0, 0.97, 0.9) * (smoothstep(0.004, 0.0, length(p - vp)) + 0.25 * glow(length(p - vp), 0.006));
#if Q >= 1
  float cl = cloudBand(p + vec2(par.x * 0.004, 0.0), 0.62, 0.78, vec2(1.2, 10.0), 0.004, 0.55, 8.0);
  c = mix(c, mix(vec3(0.30, 0.30, 0.55), belt * 0.95, smoothstep(0.78, 0.62, y)), cl * 0.6);
#endif
  // main range
  float xr = p.x + par.x * 0.01;
  float hr = rangeH(xr, A);
  if (y < hr + 0.004) {
    float e = 0.003;
    float slope = (rangeH(xr + e, A) - rangeH(xr - e, A)) / (2.0 * e);
    float depth = hr - y;
    // gullies follow the fall line: sheared one way on each face, cross-faded where
    // the face turns so there is neither a seam nor a vertical drip
    vec2 rq = vec2(xr * 45.0, y * 8.0);
    float rib = mix(noise(rq + vec2(17.0 - depth * 20.0, 3.0)), noise(rq + vec2(depth * 20.0, 0.0)), smoothstep(-0.08, 0.08, slope));
    float snow = smoothstep(0.5, 0.62, rib + 0.3 * exp(-depth * 22.0) - 0.35 * smoothstep(0.06, 0.22, depth));
    float sunward = smoothstep(0.6, -0.8, slope);     // west faces (left) catch the last light
    float glowH = smoothstep(YL + 0.18, YL + 0.40, y); // only the high summits are still lit
    vec3 shadowSnow = vec3(0.42, 0.50, 0.78);
    vec3 litSnow = tintA(vec3(1.0, 0.66, 0.70), 0.45);
    vec3 sn = mix(shadowSnow, litSnow, sunward * glowH);
    vec3 rock = mix(vec3(0.12, 0.13, 0.28), tintA(vec3(0.45, 0.28, 0.38), 0.3), sunward * glowH * 0.8);
    vec3 mc = mix(rock, sn, snow);
    mc = aerial(mc, vec3(0.45, 0.50, 0.75), 0.35 * smoothstep(YL + 0.25, YL, y));
    c = mix(c, mc, aa(y - hr, px() * 1.5));
  }
  // forested slopes
  float xs = p.x + par.x * 0.025;
  float hs = YL + 0.012 + 0.16 * smoothstep(A * 0.36, A * 0.02, xs) + 0.11 * smoothstep(A * 0.74, A * 0.98, xs) + 0.02 * fbm1_3(xs * 8.0);
  float fm = conifers(vec2(xs, y), hs, 0.009, 0.012, 0.035, 0.85, 4.0);
  vec3 fc = mix(vec3(0.04, 0.07, 0.14), vec3(0.10, 0.15, 0.28), smoothstep(YL, YL + 0.18, y));
  c = mix(c, fc, fm);
  // chalet
  vec2 cq = p - vec2(A * 0.30 + par.x * 0.025, YL + 0.002);
  float body = sdBox(cq - vec2(0.0, 0.011), vec2(0.024, 0.011));
  float roof = max(abs(cq.x) * 0.5 + (cq.y - 0.034), -(cq.y - 0.02));
  float ch = aa(min(body, roof * 0.9), px() * 1.3);
  vec3 chC = mix(vec3(0.16, 0.09, 0.10), vec3(0.45, 0.50, 0.70), step(0.02, cq.y));
  vec2 wq = vec2(mod(cq.x + 0.024, 0.012) - 0.006, cq.y - 0.01);
  float win = aa(sdBox(wq, vec2(0.0028, 0.0035)), px()) * step(abs(cq.x), 0.02);
  chC = mix(chC, vec3(1.0, 0.75, 0.42) * 1.3, win);
  c = mix(c, chC, ch);
  c += vec3(1.0, 0.65, 0.35) * 0.22 * glow(length(cq - vec2(0.0, 0.01)), 0.02);
  return c;
}

vec3 scene(vec2 p, vec2 uv) {
  float A = uRes.x / uRes.y;
  vec2 par = uParallax * uIntensity;
  vec3 c;
  if (p.y >= YL) {
    c = world(p, A, par, 0.0);
  } else {
    vec2 rp = mirror(p, YL, 0.004, 140.0);
    float dp = YL - p.y;
    c = world(rp, A, par, 1.0) * (0.78 - dp * 0.5);
    c = mix(c, vec3(0.03, 0.05, 0.14), smoothstep(0.05, 0.3, dp) * 0.5);
    c += vec3(0.7, 0.75, 1.0) * 0.04 * smoothstep(0.7, 0.95, noise(vec2(p.x * 50.0, dp * 400.0 - uTime * 0.3)));
  }
  // drifting mist over the water
#if Q >= 1
  float mist = fbm3(vec2(p.x * 2.5 - uTime * 0.015, p.y * 18.0 + 3.0)) * exp(-abs(p.y - YL - 0.005) * 22.0);
  c = mix(c, mix(vec3(0.55, 0.60, 0.85), tintA(vec3(0.85, 0.65, 0.78), 0.3), 0.3), smoothstep(0.3, 0.75, mist) * 0.4);
#endif
  // foreground boulders and grass
  float bx = p.x + par.x * 0.07;
  float rocks = 0.03 + 0.08 * exp(-pow((bx - A * 0.08) / 0.12, 2.0)) + 0.05 * exp(-pow((bx - A * 0.22) / 0.06, 2.0))
              + 0.06 * exp(-pow((bx - A * 0.93) / 0.1, 2.0)) + 0.01 * fbm1_3(bx * 30.0);
  float rm = aa(p.y - rocks, px() * 1.5);
  vec3 rcol = mix(vec3(0.03, 0.04, 0.09), vec3(0.20, 0.22, 0.40), smoothstep(rocks - 0.03, rocks, p.y) * 0.6);
  c = mix(c, rcol, rm);
  float grass = 0.0;
  float gx = bx * 260.0;
  float gh = (0.01 + 0.02 * hash11(floor(gx))) * (1.0 - abs(fract(gx) - 0.5) * 2.0);
  grass = aa(p.y - rocks - gh, px()) * step(rocks - 0.005, p.y) * step(0.5, noise1(bx * 12.0));
  c = mix(c, vec3(0.03, 0.05, 0.09), grass);
  c *= 1.0 + 0.04 * beatPulse(4.0);
  return landFinish(c, p, A);
}
`;
