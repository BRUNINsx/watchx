/**
 * amazon-mist — the rainforest on a misty morning. Teal sky with a diffuse sun
 * behind the haze and god rays falling through the mist, five canopy layers
 * fading into fog (emergent trees on the far ones), drifting mist bands, a
 * winding river reflecting the bright haze, dark jungle banks, giant leaves
 * in the corners, a pair of birds and floating fireflies / pollen. Accent
 * tints the sun rays and the fireflies.
 */
export const AMAZON_MIST = /* glsl */ `
vec2 sunA(float A) { return vec2(A * 0.76, 0.74); }

vec3 fogCol(float y) { return mix(vec3(0.62, 0.78, 0.66), vec3(0.30, 0.52, 0.52), smoothstep(0.3, 0.9, y)); }

/** Canopy layer k (0 far .. 4 near). Returns coverage; top line around base. */
float layer(vec2 p, float base, float cs, float rmin, float rmax, float seed, float emergent) {
  float m = canopy(p, base, cs, rmin, rmax, seed);
  if (emergent > 0.0) {
    // tall emergent trees: thin trunk + broad crown
    float cell = floor(p.x / (cs * 6.0));
    vec2 h = hash22(vec2(cell, seed + 4.0));
    if (h.x < 0.6) {
      float cx = (cell + 0.3 + 0.4 * h.y) * cs * 6.0;
      float th = base + emergent * (0.6 + 0.4 * h.x);
      float trunk = aa(abs(p.x - cx) - cs * 0.09, px() * 1.4) * step(p.y, th);
      vec2 q = (p - vec2(cx, th)) / vec2(cs * 1.5, cs * 0.85);
      float crown = aa((length(q) - 1.0 - 0.3 * (noise(p / cs * 4.0) - 0.5)) * cs * 0.85, px() * 1.4) * step(-0.55, q.y);
      m = max(m, max(trunk, crown));
    }
  }
  return m;
}

vec3 scene(vec2 p, vec2 uv) {
  float A = uRes.x / uRes.y;
  vec2 par = uParallax * uIntensity;
  float y = p.y;
  vec2 sp = sunA(A) + par * 0.004;
  float sd = length(p - sp);
  vec3 c = grad4(y, vec3(0.70, 0.82, 0.68), vec3(0.50, 0.70, 0.62), vec3(0.22, 0.45, 0.48), vec3(0.06, 0.18, 0.24), 0.35, 0.5, 0.72, 1.0);
  c += vec3(1.0, 0.95, 0.75) * (0.55 * glow(sd, 0.035) + 0.25 * exp(-sd * 3.0));
  c = mix(c, vec3(1.0, 0.97, 0.85), smoothstep(0.03, 0.022, sd) * 0.8);
  // god rays from the hidden sun
  float ang = atan(p.y - sp.y, p.x - sp.x);
  float rays = p.y > sp.y + 0.02 ? 0.0 : noise(vec2(ang * 14.0, uTime * 0.05)) * 0.6 + noise(vec2(ang * 31.0 + 3.0, uTime * 0.08)) * 0.4;
  rays = smoothstep(0.4, 0.9, rays) * smoothstep(0.05, 0.3, sd) * exp(-sd * 1.8) * smoothstep(sp.y + 0.02, sp.y - 0.15, p.y);
  vec3 rayC = mix(vec3(1.0, 0.95, 0.75), accentLight(), 0.18);
  // canopy layers, far → near, each fading into the mist
  const vec4 L[4] = vec4[4](vec4(0.44, 0.020, 0.012, 0.022), vec4(0.38, 0.026, 0.016, 0.030), vec4(0.31, 0.034, 0.02, 0.038), vec4(0.25, 0.045, 0.028, 0.05));
  // layers only matter between the river plain (fully repainted below 0.27) and their crowns
  for (int k = 0; k < 4; k++) {
    float fk = float(k);
#if Q == 0
    if (k == 1) continue;
#endif
    if (y < 0.265 || y > L[k].x + 0.14) continue;
    // fully hidden behind the solid base of the next nearer layer (fbm ≥ 0 keeps bases above L.x)
    if (k < 3 && y < L[k + 1].x - 0.003) continue;
    vec2 lp = p + vec2(par.x * (0.008 + 0.012 * fk) + uTime * 0.0006 * (fk + 1.0), 0.0);
    float base = L[k].x + 0.04 * fbm1_3(lp.x * (2.0 + fk) + fk * 7.0);
    float m = layer(lp, base, L[k].y, L[k].z, L[k].w, 3.0 + fk * 11.0, k < 2 ? 0.07 : 0.0);
    float f = 0.75 - 0.17 * fk;
    vec3 lc = mix(vec3(0.04, 0.16, 0.10), vec3(0.12, 0.32, 0.17), smoothstep(base - 0.05, base + 0.05, y));
    lc += vec3(0.95, 0.85, 0.45) * 0.2 * smoothstep(base - 0.02, base + 0.06, y) * exp(-length(lp - sp) * 1.6);
    c = mix(c, aerial(lc, fogCol(y), f), m);
    // mist band in front of this layer
#if Q >= 1
#if Q >= 3
    float mb = abs(y - L[k].x) > 0.12 ? 0.0 : fbm3(vec2(p.x * 1.8 - uTime * (0.01 + 0.004 * fk) + fk * 3.0, y * 9.0 + fk * 5.0));
#else
    float mb = abs(y - L[k].x) > 0.12 ? 0.0 : fbm2(vec2(p.x * 1.8 - uTime * (0.01 + 0.004 * fk) + fk * 3.0, y * 9.0 + fk * 5.0));
#endif
    c = mix(c, fogCol(y), smoothstep(0.35, 0.75, mb) * exp(-abs(y - base + 0.03) * 16.0) * 0.55);
#endif
  }
  c += rayC * rays * 0.16;
  // river and dark banks in the foreground
  if (y < 0.3) {
    float persp = 1.0 / (0.31 - y);
    float cx = A * 0.5 + 0.035 * persp * 0.25 * sin(persp * 0.35 + 0.6) + par.x * 0.03;
    float w = 0.0045 * persp;
    float rv = aa(abs(p.x - cx) - w, px() * 1.5) * smoothstep(0.3, 0.29, y);
    float rip = noise(vec2((p.x - cx) / w * 3.0, persp * 3.0 - uTime * 0.6));
    vec3 rc = mix(fogCol(0.45), vec3(0.95, 0.95, 0.8), 0.15 + 0.25 * rip * rip) * mix(0.7, 0.95, smoothstep(0.0, 0.3, y));
    // forest roof seen in perspective: crowns shrink toward the horizon
    vec2 cp = vec2((p.x - A * 0.5) * persp * 0.9, persp * 1.1);
    float crowns = noise(cp) * 0.65 + noise(cp * 2.3 + 7.0) * 0.35;
    vec3 bank = mix(vec3(0.02, 0.07, 0.05), vec3(0.10, 0.26, 0.13), smoothstep(0.3, 0.8, crowns));
    bank += vec3(0.9, 0.8, 0.4) * 0.06 * smoothstep(0.6, 0.9, crowns) * exp(-abs(p.x - sp.x) * 1.5);
    float edge = aa(abs(p.x - cx) - w * 1.6, px() * 3.0);
    bank *= 1.0 - 0.45 * edge;
    bank = aerial(bank, fogCol(y), 0.65 * smoothstep(0.02, 0.29, y));
    vec3 ground = mix(bank, rc, rv);
    c = mix(c, ground, smoothstep(0.3, 0.27, y));
  }
  // near jungle masses framing left and right
  vec2 np = p + vec2(par.x * 0.06, 0.0);
  float hl = -0.06 + 0.5 * smoothstep(A * 0.36, 0.0, np.x) + 0.36 * smoothstep(A * 0.7, A * 1.0, np.x);
  float nm = np.y > hl + 0.1 ? 0.0 : canopy(np, hl - 0.04, 0.06, 0.035, 0.065, 21.0);
  c = mix(c, vec3(0.02, 0.07, 0.05) + vec3(0.2, 0.3, 0.15) * 0.1 * smoothstep(hl - 0.1, hl + 0.04, np.y), nm);
  // giant leaves in the corners
  for (int i = 0; i < 3; i++) {
    float fi = float(i);
    vec2 o = i == 0 ? vec2(-0.02, 0.86) : (i == 1 ? vec2(A + 0.02, 0.92) : vec2(A + 0.03, 0.18));
    float a = i == 0 ? -0.45 : (i == 1 ? 3.7 : 2.6);
    a += 0.04 * sin(uTime * 0.7 + fi * 2.0) * uIntensity;
    vec2 q = p + par * 0.09 - o;
    q = mat2(cos(a), -sin(a), sin(a), cos(a)) * q;
    float L2 = 0.34 - 0.05 * fi;
    float u = q.x / L2;
    if (u > 0.0 && u < 1.0) {
      float wdt = 0.36 * L2 * sin(3.1416 * pow(u, 0.75)) * (1.0 - 0.15 * u);
      // a few deep monstera-like splits reaching in from the edge
      float sl = fract(u * 5.0 + abs(q.y) / L2 * 2.2 + fi * 0.3);
      float slit = smoothstep(0.035, 0.0, abs(sl - 0.5) - 0.01) * step(0.45, abs(q.y) / max(wdt, 1e-3)) * step(0.15, u) * step(u, 0.85);
      float leaf = aa(abs(q.y) - wdt, px() * 1.5) * (1.0 - slit);
      vec3 lcol = mix(vec3(0.02, 0.07, 0.04), vec3(0.07, 0.17, 0.09), 0.5 + 0.4 * sign(q.y)) * (0.85 + 0.3 * (1.0 - u));
      lcol = mix(lcol, vec3(0.12, 0.2, 0.1), aa(abs(q.y) - 0.0018, px()));
      c = mix(c, lcol, leaf);
    }
    c = mix(c, vec3(0.02, 0.05, 0.03), aa(abs(q.y) - 0.003, px()) * step(-0.08, q.x) * step(q.x, 0.0));
  }
  // birds crossing + fireflies / pollen
  float fl = flock(p + par * 0.012, A, uTime * 0.8, 0.64, 0.025, 0.009, 8.0);
  c = mix(c, vec3(0.08, 0.15, 0.14), fl * 0.85);
  vec3 ff = mix(vec3(0.85, 1.0, 0.55), accentLight(), 0.35);
  c += ff * motes(p + par * 0.03 + vec2(0.0, uTime * 0.006), 0.06, 0.3, 0.0018, 1.0) * 0.55 * smoothstep(0.65, 0.2, y);
#if Q >= 3
  c += ff * motes(p * 0.8 + par * 0.05 - vec2(uTime * 0.004, 0.0), 0.09, 0.22, 0.0028, 5.0) * 0.45 * smoothstep(0.7, 0.2, y);
#endif
  c *= 0.9 + 0.05 * beatPulse(4.0);
  return landFinish(c, p, A);
}
`;
