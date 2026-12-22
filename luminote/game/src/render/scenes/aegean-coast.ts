/**
 * aegean-coast — a Greek island at sunset. Gold → rose → lavender → blue sky,
 * the sun touching the sea between hazy islands, a deep blue sea with a
 * glitter path and swell lines, a sailboat with a lantern, a cliff on the left
 * covered with terraces of white cubic houses (blue domes, warm windows
 * lighting up), a windmill turning on the clifftop, bougainvillea hanging from
 * the top corner and seagulls. Accent tints the rose band and the flowers.
 */
export const AEGEAN_COAST = /* glsl */ `
const float YL = 0.30;

vec2 sunG(float A) { return vec2(A * 0.80, YL + 0.03); }

vec3 skyAeg(vec2 p, float A, vec2 par) {
  float y = p.y;
  vec3 c = grad4(y, vec3(1.0, 0.68, 0.40), tintA(vec3(0.96, 0.52, 0.56), 0.35), vec3(0.55, 0.42, 0.68), vec3(0.10, 0.12, 0.34), YL, YL + 0.12, YL + 0.32, 1.0);
  vec2 sp = sunG(A) + par * 0.003;
  float sd = length((p - sp) * vec2(0.5, 1.0));
  c += vec3(1.0, 0.6, 0.3) * 0.4 * exp(-sd * 3.0);
  c += vec3(0.9, 0.92, 1.0) * stars(p + par * 0.003, 0.034, 0.25, uTime) * smoothstep(0.8, 1.0, y) * 0.5;
#if Q >= 1
  float cl = cloudBand(p + vec2(par.x * 0.005, 0.0), 0.46, 0.66, vec2(1.5, 11.0), 0.005, 0.54, 6.0);
  vec3 cc = mix(tintA(vec3(0.62, 0.38, 0.58), 0.3), vec3(1.0, 0.70, 0.48), exp(-sd * 1.8));
  c = mix(c, cc, cl * 0.8);
#endif
  float sm = discMask(p, sp, 0.05) * step(YL, p.y);
  c = mix(c, mix(vec3(1.0, 0.62, 0.32), vec3(1.0, 0.92, 0.7), smoothstep(sp.y - 0.04, sp.y + 0.05, p.y)), sm);
  c += halo(p, sp, 0.05, vec3(1.0, 0.62, 0.32), 0.6) * (1.0 - sm);
  // hazy islands on the horizon
  float xi = p.x + par.x * 0.01;
  float isl = YL + 0.045 * exp(-pow((xi - A * 0.56) / 0.12, 2.0)) * (0.8 + 0.2 * noise1(xi * 20.0))
            + 0.03 * exp(-pow((xi - A * 0.98) / 0.09, 2.0)) + 0.02 * exp(-pow((xi - A * 0.68) / 0.05, 2.0));
  c = mix(c, aerial(vec3(0.30, 0.18, 0.36), vec3(0.95, 0.62, 0.55), 0.45), aa(p.y - isl, px() * 1.5) * step(YL - 0.001, p.y));
  return c;
}

float cliffH(float x, float A) {
  // the headland drops into the sea around x ≈ 0.47 A
  return YL - 0.005 + 0.36 * smoothstep(A * 0.48, A * 0.02, x) + 0.02 * fbm1_3(x * 12.0) - 0.5 * smoothstep(A * 0.43, A * 0.5, x);
}

const float CW = 0.030;          // village column pitch

float villageDens(float x, float A) { return smoothstep(A * 0.455, A * 0.30, x); }

/**
 * One whitewashed house of column c, the row picked from p.y so the houses
 * stack down the slope following the cliff contour. Returns rgba (a = coverage),
 * by = the house's foot (lower = nearer the viewer), zone = 1 inside the
 * village footprint of this column (alleys and terraces between houses).
 */
vec4 houseAt(vec2 p, float A, float c, out float by, out float zone) {
  by = 9.0;
  zone = 0.0;
  vec2 hc2 = hash22(vec2(c, 4.7));
  float xcol = (c + 0.5 + (hc2.x - 0.5) * 0.2) * CW;
  float dens = villageDens(xcol, A);
  if (dens <= 0.0) return vec4(0.0);
  float ct = cliffH(xcol, A) - 0.002;
  float RH = 0.023 + 0.011 * hc2.y;
  // how far down this column the village spills: irregular tongues, never into the sea cliff
  float nH = floor(1.0 + 7.0 * dens * (0.45 + 0.55 * hash11(c * 1.37 + 2.0)));
  nH = min(nH, floor((ct - YL + 0.02 - 0.10 * hash11(c * 7.3 + 1.0)) / RH));
  float rowF = (ct - p.y) / RH;
  if (nH < 1.0 || rowF > nH || rowF < -1.4) return vec4(0.0);
  zone = step(0.0, rowF);
  float j = max(floor(rowF), 0.0);
  vec3 hh = hash32(vec2(c, j) + 0.37);
  if (j > 0.0 && hh.x < 0.10) return vec4(0.0);       // an open terrace
  float w = CW * (0.9 + 0.44 * hh.y);
  float cx = xcol + (hh.z - 0.5) * 0.4 * CW;
  float yb = ct - (j + 1.0) * RH;
  bool top = j < 0.5;
  bool dome = top && hash11(c * 3.1 + 0.4) > 0.82;
  bool vault = !dome && hh.y > 0.74;
  float vh = vault ? w * 0.2 : 0.0;
  float ht = RH * (0.98 - 0.25 * hh.x) + (top ? 0.004 + 0.008 * hh.z : -vh);
  vec2 q = vec2(p.x - cx, p.y - yb);
  if (abs(q.x) > CW || q.y > ht + vh + 0.03) return vec4(0.0);
  // soft, hand-plastered block
  const float R = 0.0024;
  float d = sdBox(q - vec2(0.0, ht * 0.5), vec2(w * 0.5, ht * 0.5) - R) - R;
  if (vault) d = min(d, max((length((q - vec2(0.0, ht)) / vec2(w * 0.5, vh)) - 1.0) * vh, ht - 0.002 - q.y));
  float dd = 1.0;
  vec2 dq = q - vec2(-w * 0.08, ht);
  if (dome) {
    float dr = w * 0.27;
    float drum = sdBox(dq - vec2(0.0, 0.0035), vec2(dr * 0.92, 0.0035));
    dd = max(length(dq - vec2(0.0, 0.007)) - dr, 0.007 - dq.y);
    vec2 cq = dq - vec2(0.0, 0.007 + dr + 0.0028);
    dd = min(dd, min(sdBox(cq, vec2(0.00045, 0.0028)), sdBox(cq - vec2(0.0, 0.0008), vec2(0.0018, 0.00045))));
    d = min(d, drum);
  }
  float m = aa(min(d, dd), px() * 1.1);
  if (m <= 0.0) return vec4(0.0, 0.0, 0.0, 0.0);
  by = yb;
  // light: sun low on the right -> warm side faces, cool lavender fronts
  float sideW = w * (0.14 + 0.14 * hh.z);
  float side = smoothstep(w * 0.5 - sideW - px(), w * 0.5 - sideW + px(), q.x);
  vec3 warm = tintA(vec3(1.0, 0.80, 0.62), 0.10);
  vec3 front = mix(vec3(0.55, 0.55, 0.80), vec3(0.98, 0.78, 0.76), 0.18 + 0.4 * hh.z);
  vec3 col = mix(front, warm * 1.04, side);
  // sunlit parapet / vault crown and a soft contact shadow at the foot
  float crown = vault ? smoothstep(ht - 0.002, ht + vh * 0.6, q.y) : smoothstep(ht - 0.0035, ht - 0.001, q.y);
  col = mix(col, warm * 1.1, crown * 0.6);
  col *= 0.70 + 0.30 * smoothstep(0.0, ht * 0.5, q.y);
  // the house on the left casts a cool shadow onto the left part of the front
  col *= 1.0 - 0.22 * smoothstep(-w * 0.5 + w * (0.15 + 0.3 * hh.x), -w * 0.5, q.x) * step(0.35, hh.y);
  // a few small openings: shuttered windows, blue doors, rare warm lights
  float hw = hash12(vec2(c, j) + 9.1);
  float fx = -w * 0.5 + (w - sideW) * (0.22 + 0.56 * fract(hw * 13.7));
  if (hw < 0.42) {
    vec2 wq = q - vec2(fx, ht * (0.48 + 0.2 * fract(hw * 5.3)));
    float win = aa(sdBox(wq, vec2(0.0018, 0.0024)) - 0.0004, px());
    float lit = step(fract(hw * 31.7), 0.4) * (0.85 + 0.15 * sin(uTime * 0.6 + hw * 40.0));
    col = mix(col, mix(vec3(0.16, 0.24, 0.50), vec3(1.0, 0.72, 0.40) * 1.25, lit), win * (1.0 - side));
  } else if (hw < 0.62) {
    vec2 wq = q - vec2(fx, 0.0045);
    float door = aa(min(sdBox(wq, vec2(0.0022, 0.0045)), length(wq - vec2(0.0, 0.0045)) - 0.0022), px());
    col = mix(col, vec3(0.12, 0.28, 0.66), door * (1.0 - side));
  }
  if (dome && dd < d) {
    float dl = smoothstep(-w * 0.2, w * 0.25, dq.x);
    col = mix(vec3(0.05, 0.13, 0.42), vec3(0.26, 0.50, 0.95), dl);
    col += vec3(1.0, 0.75, 0.55) * 0.35 * smoothstep(0.6, 1.0, dl) * smoothstep(0.012, 0.02, dq.y);
  }
  return vec4(col, m);
}

/** Whitewashed bell tower (two arched tiers, a bell, a blue cupola and a cross). */
vec4 bellTower(vec2 p, vec2 base) {
  vec2 q = p - base;
  if (abs(q.x) > 0.02 || q.y < 0.0 || q.y > 0.095) return vec4(0.0);
  float body = sdBox(q - vec2(0.0, 0.024), vec2(0.0105, 0.024) - 0.0015) - 0.0015;
  float tier = sdBox(q - vec2(0.0, 0.058), vec2(0.0078, 0.011) - 0.0012) - 0.0012;
  float cup = max(length(q - vec2(0.0, 0.069)) - 0.0072, 0.069 - q.y);
  float cross = min(sdBox(q - vec2(0.0, 0.0805), vec2(0.0006, 0.0045)), sdBox(q - vec2(0.0, 0.082), vec2(0.0028, 0.0006)));
  float d = min(min(body, tier), cross);
  float m = aa(min(d, cup), px() * 1.1);
  if (m <= 0.0) return vec4(0.0);
  vec3 warm = tintA(vec3(1.0, 0.80, 0.62), 0.10);
  vec3 col = mix(vec3(0.58, 0.57, 0.82), warm * 1.05, smoothstep(0.003, 0.006, q.x));
  col *= 0.75 + 0.25 * smoothstep(0.0, 0.02, q.y);
  // arched openings with the bell
  vec2 a1 = q - vec2(0.0, 0.034);
  float arch1 = min(sdBox(a1, vec2(0.0042, 0.006)), length(a1 - vec2(0.0, 0.006)) - 0.0042);
  vec2 a2 = q - vec2(0.0, 0.056);
  float arch2 = min(sdBox(a2, vec2(0.0034, 0.0045)), length(a2 - vec2(0.0, 0.0045)) - 0.0034);
  float hole = aa(min(arch1, arch2), px());
  col = mix(col, vec3(0.10, 0.08, 0.20), hole);
  float bell = aa(length((a1 - vec2(0.0, 0.004)) * vec2(1.0, 1.25)) - 0.0026, px()) * step(a1.y, 0.0075);
  col = mix(col, vec3(0.95, 0.66, 0.30), bell);
  if (cup < d) col = mix(vec3(0.05, 0.13, 0.42), vec3(0.28, 0.52, 0.95), smoothstep(-0.004, 0.006, q.x));
  if (cross < 0.0) col = warm;
  return vec4(col, m);
}

/** Organic village: two neighbouring columns composited front to back. */
vec4 village(vec2 p, float A, out float zone) {
  zone = 0.0;
  if (p.x > A * 0.46 || p.y < YL) return vec4(0.0);
  float cI = floor(p.x / CW);
  float cN = cI + (fract(p.x / CW) < 0.5 ? -1.0 : 1.0);
  float b1, b2, z1, z2;
  vec4 h1 = houseAt(p, A, cI, b1, z1);
  vec4 h2 = houseAt(p, A, cN, b2, z2);
  zone = z1;
  vec4 fr = b1 <= b2 ? h1 : h2;
  vec4 bk = b1 <= b2 ? h2 : h1;
  float a = fr.a + bk.a * (1.0 - fr.a);
  if (a <= 0.0) return vec4(0.0);
  // the front house's edge throws a thin shadow onto the one behind it
  vec3 col = (fr.rgb * fr.a + bk.rgb * 0.88 * bk.a * (1.0 - fr.a)) / a;
  return vec4(col, a);
}

/** Warm, stratified volcanic rock of the caldera wall. */
vec3 cliffRock(vec2 p, float xc, float hc, float A) {
  float depth = hc - p.y;
  // warped lava strata of uneven thickness: basalt, rust, ochre and ash
  float s = p.y * 15.0 - xc * 1.1 + 2.4 * fbm2(vec2(xc * 2.4, p.y * 6.0));
  float L = floor(s);
  float f = fract(s);
  float hL = hash11(L * 7.13 + 1.0);
  vec3 r = hL < 0.3 ? vec3(0.20, 0.12, 0.14) : hL < 0.6 ? vec3(0.44, 0.21, 0.17) : hL < 0.85 ? vec3(0.52, 0.36, 0.25) : vec3(0.40, 0.34, 0.40);
  r *= 0.85 + 0.3 * hash11(L * 3.1 + 9.0);
  // each layer: sunlit ledge on top, shadowed overhang below
  r *= 0.78 + 0.42 * smoothstep(0.72, 0.96, f) - 0.38 * smoothstep(0.22, 0.0, f);
  // fissures and crags within the layer; facets turned to the low sun catch light
  vec2 fq = vec2(xc * 40.0 + hL * 50.0, L * 3.3 + f * 0.9);
  float fis = noise(fq);
#if Q >= 1
  float facet = clamp((noise(fq + vec2(0.55, 0.0)) - fis) * 3.0, -1.0, 1.0);
  r *= (0.72 + 0.4 * fis) * (0.95 + 0.35 * facet);
#else
  r *= 0.72 + 0.4 * fis;
#endif
  // low sun: the upper wall glows, the foot sinks into cool shadow
  r *= 0.32 + 0.58 * smoothstep(0.05, YL + 0.14, p.y);
  r += vec3(1.0, 0.52, 0.30) * 0.28 * exp(-depth * 45.0) * smoothstep(A * 0.28, A * 0.46, xc);
  r = mix(r, vec3(0.08, 0.06, 0.14), 0.55 * smoothstep(0.17, 0.07, p.y));
  return tintA(r, 0.08);
}

/** Zigzag stair path from the village down to the landing, with lamps. */
float pathX(float y, float A) {
  float t = (y - 0.09) / 0.034;
  return A * 0.355 + (A * 0.015 + 0.012 * noise1(y * 31.0)) * (abs(fract(t) * 2.0 - 1.0) * 2.0 - 1.0) + 0.012 * noise1(y * 13.0);
}

float windmill(vec2 p, vec2 base, out float sails) {
  vec2 q = p - base;
  sails = 0.0;
  if (abs(q.x) > 0.07 || q.y < -0.005 || q.y > 0.12) return 0.0;
  float tower = sdBox(q - vec2(0.0, 0.025), vec2(0.012 - q.y * 0.06, 0.025));
  float roof = max(abs(q.x) * 1.6 + (q.y - 0.064), -(q.y - 0.05));
  float m = aa(min(tower, roof), px() * 1.2);
  vec2 hub = q - vec2(0.0, 0.052);
  float a = uTime * 0.35 * uIntensity;
  float s = 0.0;
  for (int i = 0; i < 4; i++) {
    float ang = a + float(i) * 1.5708;
    vec2 dir = vec2(cos(ang), sin(ang));
    s = max(s, aa(sdSegment(hub, vec2(0.0), dir * 0.05) - 0.0012, px()));
    vec2 sq = vec2(dot(hub, dir), dot(hub, vec2(-dir.y, dir.x)));
    s = max(s, aa(sdBox(sq - vec2(0.03, 0.006), vec2(0.018, 0.006)), px()) * 0.85);
  }
  sails = s;
  return m;
}

vec3 scene(vec2 p, vec2 uv) {
  float A = uRes.x / uRes.y;
  vec2 par = uParallax * uIntensity;
  vec3 c;
  vec2 sp = sunG(A) + par * 0.003;
  float xc = p.x + par.x * 0.035;
  float hc = cliffH(xc, A);
  float water = 0.075 + 0.004 * sin(xc * 60.0 + uTime * 0.9) + 0.003 * sin(xc * 23.0 - uTime * 0.6);
  vec2 vp = vec2(xc, p.y);
  // deep inside the headland the sky/sea behind it is never seen
  bool solid = p.y < hc - 0.03 && p.y > water + 0.012 && xc < A * 0.40;
  if (solid) {
    c = vec3(0.0);
  } else if (p.y >= YL) {
    c = skyAeg(p, A, par);
  } else {
    float dp = YL - p.y;
    vec2 rp = mirror(p, YL, 0.02, 60.0);
    vec3 refl = skyAeg(rp, A, par);
    vec3 sea = mix(vec3(0.10, 0.12, 0.32), vec3(0.03, 0.05, 0.16), smoothstep(0.0, 0.3, dp));
    c = mix(sea, refl, 0.38 * exp(-dp * 5.0));
    float swell = noise(vec2(p.x * 6.0 / (0.2 + dp * 3.0), dp * 300.0 / (0.25 + dp * 4.0) - uTime * 0.5));
    c += vec3(0.4, 0.45, 0.75) * 0.05 * smoothstep(0.55, 0.85, swell);
    c += vec3(1.0, 0.75, 0.45) * glitter(p, YL, sp.x, 0.025) * 0.55 * exp(-dp * 3.0);
    // sailboat with lantern
    float bx = mod(A * 0.62 + uTime * 0.004, A * 0.5) + A * 0.42;
    vec2 bq = p - vec2(bx + par.x * 0.02, YL - 0.045);
    float hull = aa(sdBox(bq, vec2(0.016 - bq.y * 0.8, 0.003)), px());
    float sail = aa(max(max(-bq.x, bq.x * 1.6 + (bq.y - 0.045)), -(bq.y - 0.004)), px()) * step(bq.x, 0.02);
    float mast = aa(abs(bq.x) - 0.0006, px()) * step(0.0, bq.y) * step(bq.y, 0.05);
    float bm = max(max(hull, sail), mast);
    c = mix(c, mix(vec3(0.10, 0.08, 0.18), vec3(0.85, 0.72, 0.75), sail * 0.6), bm);
    c += vec3(1.0, 0.7, 0.4) * 0.5 * glow(length(bq - vec2(-0.012, 0.005)), 0.003);
  }
  // cliff + village
  if (p.y < hc + 0.06) {
    float cm = aa(p.y - hc, px() * 1.5) * aa(water - p.y, px() * 1.5);
    if (cm > 0.0) {
      vec3 rock = cliffRock(vp, xc, hc, A);
      // stair path: pale steps on a whitewashed retaining wall, lamps at the bends
      if (p.y > 0.085 && p.y < YL + 0.03 && abs(xc - A * 0.355) < A * 0.06) {
        float k = A * 0.02 * 4.0 / 0.034;
        float dx = (xc - pathX(p.y, A)) / sqrt(1.0 + k * k);
        float lk = 0.45 + 0.55 * smoothstep(0.08, YL, p.y);
        rock = mix(rock, vec3(0.66, 0.54, 0.50) * lk * (0.85 + 0.15 * step(0.5, fract(xc * 260.0))), 0.6 * aa(abs(dx + 0.0007) - 0.0011, px()));
        rock = mix(rock, vec3(0.80, 0.72, 0.76) * lk, 0.5 * aa(abs(dx - 0.0011) - 0.0004, px()));
        rock *= 1.0 - 0.35 * aa(abs(dx - 0.0024) - 0.0010, px() * 2.0);
      }
      c = mix(c, rock, cm);
    }
    float zone;
    vec4 v = village(vp, A, zone);
    // alleys and terraces between the houses sit in their shadow
    c = mix(c, vec3(0.26, 0.19, 0.27), zone * cm * 0.75);
    c = mix(c, v.rgb, v.a);
    float xb = A * 0.215;
    vec4 bt = bellTower(vp, vec2(xb, cliffH(xb, A) - 0.03));
    c = mix(c, bt.rgb, bt.a);
    float sails;
    float wm = windmill((vp - vec2(A * 0.085, cliffH(A * 0.085, A) - 0.006)) / 1.7, vec2(0.0), sails);
    c = mix(c, mix(vec3(0.62, 0.56, 0.74), vec3(1.0, 0.86, 0.78), step(A * 0.085, xc)), wm);
    c = mix(c, vec3(0.92, 0.84, 0.82), sails);
  }
  // path lamps (drawn as light so they also glow over the sea edge)
  if (p.y > 0.07 && p.y < YL + 0.05 && abs(xc - A * 0.355) < A * 0.07) {
    float kk = floor((p.y - 0.09) / 0.034 + 0.5);
    float yk = 0.09 + kk * 0.034;
    if (kk >= 0.0 && yk < YL + 0.02) {
      vec2 lp = vec2(pathX(yk, A), yk + 0.0035);
      float fl = 0.85 + 0.15 * sin(uTime * 2.0 + kk * 7.0);
      c += vec3(1.0, 0.70, 0.38) * (aa(length(vp - lp) - 0.0014, px()) * 0.9 + 0.35 * glow(length(vp - lp), 0.004)) * fl;
    }
  }
  // surf where the headland meets the sea
  float foam = exp(-abs(p.y - water) * 500.0) * step(xc, A * 0.48) * (0.6 + 0.4 * noise(vec2(xc * 80.0, uTime * 0.8)));
  c += vec3(0.75, 0.7, 0.85) * foam * 0.35;
  // seagulls
  float fl = flock(p + par * 0.012, A, uTime, 0.70, -0.015, 0.012, 3.0);
  c = mix(c, vec3(0.18, 0.12, 0.26), fl * 0.9);
  // bougainvillea hanging from the top-left corner
  vec2 bq = p + par * 0.08;
  float vine = 0.0;
  vec4 fl4 = vec4(0.0);
  if (bq.x < A * 0.22 && bq.y > 0.8) {
    float edge = 1.0 - 0.15 * smoothstep(A * 0.2, 0.0, bq.x) + 0.02 * sin(bq.x * 25.0) - 0.05 * fbm1_3(bq.x * 18.0);
    for (int g = 0; g < 2; g++) {
      float cs = 0.016;
      vec2 gq = bq + float(g) * vec2(0.008, 0.0055) + vec2(0.0, 0.002 * sin(uTime * 0.9 + bq.x * 10.0) * uIntensity);
      vec2 cell = floor(gq / cs);
      vec2 h = hash22(cell + float(g) * 13.0);
      vec2 ctr = (cell + 0.25 + 0.5 * hash22(cell + 2.7)) * cs;
      if (ctr.y < edge + 0.01 * h.y || h.x > 0.55) continue;
      vec2 d = gq - ctr;
      float th = atan(d.y, d.x) + h.x * 6.0;
      float R = cs * (0.42 + 0.15 * h.y);
      float f = aa(length(d) - R * (0.78 + 0.22 * abs(cos(th * 1.5))), px() * 1.4);
      vec3 col = tintA(vec3(0.85, 0.20, 0.55), 0.45) * (0.6 + 0.35 * h.y);
      fl4 = mix(fl4, vec4(col, 1.0), f);
    }
    vine = aa(bq.y - edge - 0.01, px() * 1.5) * 0.0 + aa(edge + 0.012 - bq.y, px() * 1.5);
  }
  c = mix(c, vec3(0.05, 0.08, 0.06), vine);
  c = mix(c, fl4.rgb, fl4.a);
  c *= 1.0 + 0.05 * beatPulse(4.0);
  return landFinish(c, p, A);
}
`;
