/**
 * neon-city — Japanese city at night. Layers (back to front): sky + moon + clouds,
 * lattice tower, far skyline, mid buildings with lit windows and neon signboards
 * (abstract kanji-like glyph blocks), wet street reflection, utility pole + wires,
 * paper lanterns, falling sakura petals. Signs pulse/flicker on the beat.
 */
export const NEON_CITY = /* glsl */ `
const vec3 NEON[4] = vec3[4](vec3(1.0, 0.30, 0.64), vec3(0.24, 0.95, 1.0), vec3(1.0, 0.70, 0.34), vec3(0.70, 0.50, 1.0));
/** Neon colour i; the pink tubes (0) follow the UI accent. */
vec3 neonC(int i) { return i == 0 ? tintA(NEON[0], 0.65) : NEON[i]; }
const float YS = 0.25;
FBM_FN(fbm3, 3)

float glyphD(vec2 g, float seed) {
  int bits = int(hash11(seed) * 255.0) | 1;
  int bits2 = int(hash11(seed + 7.13) * 15.0);
  float d = 1e3;
  if ((bits & 1) != 0) d = min(d, sdSegment(g, vec2(0.14, 0.80), vec2(0.86, 0.80)));
  if ((bits & 2) != 0) d = min(d, sdSegment(g, vec2(0.22, 0.50), vec2(0.78, 0.50)));
  if ((bits & 4) != 0) d = min(d, sdSegment(g, vec2(0.10, 0.18), vec2(0.90, 0.18)));
  if ((bits & 8) != 0) d = min(d, sdSegment(g, vec2(0.50, 0.92), vec2(0.50, 0.10)));
  if ((bits & 16) != 0) d = min(d, sdSegment(g, vec2(0.22, 0.80), vec2(0.22, 0.30)));
  if ((bits & 32) != 0) d = min(d, sdSegment(g, vec2(0.78, 0.80), vec2(0.78, 0.18)));
  if ((bits & 64) != 0) d = min(d, sdSegment(g, vec2(0.48, 0.45), vec2(0.16, 0.10)));
  if ((bits & 128) != 0) d = min(d, sdSegment(g, vec2(0.52, 0.45), vec2(0.86, 0.10)));
  if ((bits2 & 1) != 0) d = min(d, abs(sdBox(g - vec2(0.5, 0.62), vec2(0.22, 0.16))));
  if ((bits2 & 2) != 0) d = min(d, sdSegment(g, vec2(0.30, 0.95), vec2(0.40, 0.84)));
  return d;
}

vec3 skyCol(vec2 p, float A, vec2 par) {
  float y = p.y;
  vec3 c = mix(vec3(0.42, 0.11, 0.36), vec3(0.14, 0.06, 0.28), smoothstep(YS, 0.58, y));
  c = mix(c, vec3(0.025, 0.02, 0.085), smoothstep(0.52, 1.0, y));
  c += vec3(0.85, 0.9, 1.0) * stars(p + par * 0.004, 0.032, 0.32, uTime) * smoothstep(0.5, 0.85, y) * 0.7;
  vec2 mc = vec2(A * 0.80, 0.70) + par * 0.006;
  vec2 mq = p - mc;
  float md = length(mq);
  float mr = 0.068;
  float disc = aa(md - mr, px() * 1.5);
  float cr = noise(mq * 24.0 + 3.0) * 0.6 + noise(mq * 55.0) * 0.4;
  vec3 moon = vec3(1.0, 0.93, 0.95) * (0.80 + 0.2 * smoothstep(0.35, 0.7, cr)) * (0.92 + 0.08 * (1.0 - md / mr));
  c = mix(c, moon, disc);
  c += vec3(1.0, 0.6, 0.85) * 0.22 * glow(max(md - mr * 0.8, 0.0), 0.035) + vec3(0.55, 0.3, 0.85) * 0.16 * glow(md, 0.2);
#if Q >= 1
  float cl = fbm3(vec2(p.x * 2.0 - uTime * 0.012, p.y * 8.5));
  float ca = smoothstep(0.55, 0.8, cl) * smoothstep(0.52, 0.75, y) * 0.8;
  vec3 cc = mix(vec3(0.14, 0.07, 0.24), vec3(0.8, 0.55, 0.8), 0.7 * glow(md, 0.1));
  c = mix(c, cc, ca);
#endif
  c += tintA(vec3(0.55, 0.12, 0.38), 0.4) * 0.30 * exp(-(y - YS) * 7.0);
  return c;
}

void tower(vec2 p, float A, vec2 par, inout vec3 c) {
  vec2 q = p - vec2(A * 0.18 + par.x * 0.008, YS + 0.08);
  const float H = 0.48;
  if (q.y < -0.1 || q.y > H * 1.25 || abs(q.x) > 0.06) return;
  float t = q.y / H;
  float w = mix(0.028, 0.0032, pow(clamp(t, 0.0, 1.0), 0.6));
  float body = aa(abs(q.x) - w, px() * 1.5) * step(0.0, t) * step(t, 1.0);
  float pod1 = aa(sdBox(q - vec2(0.0, H * 0.56), vec2(0.016, 0.010)), px() * 1.5);
  float pod2 = aa(sdBox(q - vec2(0.0, H * 0.79), vec2(0.0085, 0.006)), px() * 1.5);
  float ant = aa(abs(q.x) - 0.0011, px()) * step(1.0, t) * step(t, 1.2);
  float m = max(max(body, ant), max(pod1, pod2));
  float lat = abs(fract((q.y + abs(q.x) * 2.4) * 60.0) - 0.5);
  vec3 tc = mix(vec3(0.09, 0.05, 0.18), vec3(0.25, 0.12, 0.34), smoothstep(0.34, 0.5, lat) * body * (1.0 - pod1));
  float win = pod1 * step(abs(q.y - H * 0.56), 0.0022) + pod2 * step(abs(q.y - H * 0.79), 0.0016);
  tc += vec3(1.0, 0.82, 0.6) * win * step(0.45, fract(q.x * 240.0));
  c = mix(c, tc, m);
  float blink = step(0.55, fract(uTime * 0.6));
  float dt = length(q - vec2(0.0, H * 1.2));
  c += vec3(1.0, 0.15, 0.1) * blink * (aa(dt - 0.0025, px()) + 0.6 * glow(dt, 0.007));
  float dp = length(q - vec2(0.0, H * 0.79 + 0.007));
  c += vec3(1.0, 0.25, 0.2) * (1.0 - blink) * 0.5 * glow(dp, 0.004);
}

void farCity(vec2 p, vec2 par, inout vec3 c) {
  float x = p.x + uTime * 0.004 + par.x * 0.012;
  float cw = 0.042;
  float id = floor(x / cw);
  float lx = fract(x / cw);
  float h = YS + 0.10 + 0.12 * hash11(id * 1.37) + 0.07 * step(0.84, hash11(id * 4.1));
  h -= step(lx, 0.2 + 0.6 * hash11(id * 2.3)) * 0.014 * step(0.5, hash11(id * 8.9));
  float m = aa(p.y - h, px() * 1.5);
  if (m <= 0.0) return;
  vec3 fc = mix(vec3(0.30, 0.11, 0.34), vec3(0.17, 0.09, 0.30), smoothstep(YS, YS + 0.2, p.y));
#if Q >= 1
  vec2 wg = vec2(x / 0.0055, (p.y - YS) / 0.0075);
  vec2 wc = floor(wg);
  vec2 wf = fract(wg);
  float lit = step(0.84, hash12(wc)) * step(0.35, wf.x) * step(0.4, wf.y) * step(p.y, h - 0.006);
  fc += mix(vec3(1.0, 0.7, 0.45), vec3(0.5, 0.85, 1.0), step(0.7, hash12(wc + 3.1))) * lit * 0.4;
#endif
  c = mix(c, fc, m);
}

vec3 signLight(vec2 lp, float id, float cw, float bp, inout float panel) {
  vec3 hb = hash32(vec2(id, 3.7));
  vec3 hs = hash32(vec2(id, 9.1));
  if (hs.x < 0.28) return vec3(0.0);
  float bw = cw * (0.62 + 0.32 * hb.x);
  float bx0 = (cw - bw) * hb.y;
  float h = YS + 0.13 + 0.25 * hb.z;
  vec3 nc = neonC(int(hs.y * 3.99));
  bool vert = hs.x < 0.72;
  vec2 c0;
  vec2 sz;
  float g;
  if (vert) {
    g = 0.017;
    float n = 3.0 + floor(hs.z * 3.0);
    sz = vec2(g * 0.5 + 0.0025, n * g * 0.5 + 0.004);
    c0 = vec2(hs.y > 0.5 ? bx0 + bw : bx0, h - 0.028 - sz.y - hs.z * 0.04);
  } else {
    g = 0.0155;
    float n = max(3.0, floor(bw * 0.78 / g));
    sz = vec2(n * g * 0.5 + 0.004, g * 0.5 + 0.0035);
    c0 = vec2(bx0 + bw * 0.5, h + 0.014 + sz.y);
  }
  vec2 q = lp - c0;
  float d = sdBox(q, sz);
  if (d > 0.06) return vec3(0.0);
  float f = hash11(id * 5.3);
  float bright = 0.85 + 0.3 * uEnergy;
  if (f > 0.68) bright *= 0.5 + 1.0 * bp;
  else if (f < 0.2) bright *= step(0.15, noise1(uTime * 9.0 + id * 31.0));
  vec3 em = nc * glow(max(d, 0.0), 0.009) * 0.32 * bright;
  float pm = aa(d, px() * 1.5);
  if (!vert) {
    float legs = aa(abs(abs(q.x) - sz.x * 0.6) - 0.0012, px()) * step(h, lp.y) * step(lp.y, c0.y - sz.y);
    pm = max(pm, legs);
  }
  panel = max(panel, pm);
  if (d < 0.0) {
    vec2 gq = vert ? vec2(q.x + g * 0.5, sz.y - 0.004 - q.y) : vec2(q.x + sz.x - 0.004, q.y + g * 0.5);
    float gi = vert ? floor(gq.y / g) : floor(gq.x / g);
    vec2 gl = vert ? vec2(gq.x / g, 1.0 - fract(gq.y / g)) : vec2(fract(gq.x / g), gq.y / g);
    gl = (gl - 0.5) * 1.12 + 0.5;
    float gd = glyphD(gl, id * 13.0 + gi);
    float tube = smoothstep(0.12, 0.05, gd) + 0.3 * exp(-gd * 12.0);
    float chase = (f > 0.4 && f <= 0.68) ? 0.35 + 0.65 * step(fract((gi - uTime * 2.5) / 5.0), 0.6) : 1.0;
    float border = smoothstep(0.0022, 0.0, abs(d + 0.0016));
    em += nc * (tube * chase * 1.15 + border * 0.9) * bright;
  }
  return em;
}

void midCity(vec2 p, vec2 par, float bp, inout vec3 c) {
  float cw = 0.105;
  float x = p.x + uTime * 0.009 + par.x * 0.03;
  float id = floor(x / cw);
  float lx = x - id * cw;
  vec3 hb = hash32(vec2(id, 3.7));
  float bw = cw * (0.62 + 0.32 * hb.x);
  float bx0 = (cw - bw) * hb.y;
  float h = YS + 0.13 + 0.25 * hb.z;
  float m = aa(abs(lx - bx0 - bw * 0.5) - bw * 0.5, px() * 1.5) * aa(p.y - h, px() * 1.5);
  vec3 col = c;
  if (m > 0.0) {
    float fy = (p.y - YS) / (h - YS);
    vec3 fc = mix(vec3(0.045, 0.03, 0.10), vec3(0.10, 0.055, 0.19), fy);
    float edge = (lx - bx0) / bw;
    fc += vec3(0.55, 0.15, 0.5) * 0.22 * smoothstep(0.86, 1.0, edge) + vec3(0.1, 0.4, 0.55) * 0.12 * smoothstep(0.12, 0.0, edge);
    vec2 wg = vec2((lx - bx0) / 0.0125, (p.y - YS - 0.028) / 0.019);
    vec2 wc = floor(wg);
    vec2 wf = fract(wg);
    float r = hash12(wc + id * 17.0);
    float slot = step(0.2, wf.x) * step(wf.x, 0.78) * step(0.24, wf.y) * step(wf.y, 0.74)
               * step(1.0, wc.x) * step(wc.x, floor(bw / 0.0125) - 2.0) * step(0.0, wc.y) * step(p.y, h - 0.014);
    float on = step(0.56, r) * step(0.06, hash12(wc + floor(uTime * 0.12 + r * 9.0)));
    vec3 wcol = r > 0.94 ? vec3(1.0, 0.45, 0.75) : (r > 0.8 ? vec3(0.55, 0.9, 1.0) : vec3(1.0, 0.78, 0.5));
    fc = mix(fc, wcol * (0.5 + 0.5 * hash12(wc * 1.7 + id)), slot * on);
    fc += vec3(0.08, 0.1, 0.18) * slot * (1.0 - on) * 0.5;
    float shop = step(p.y, YS + 0.022) * step(0.06, edge) * step(edge, 0.94);
    vec3 sc = mix(vec3(1.0, 0.75, 0.45), neonC(int(hb.y * 3.99)), 0.45) * (0.75 + 0.25 * step(0.5, fract((lx - bx0) * 90.0)));
    fc = mix(fc, sc, shop * step(YS + 0.004, p.y));
    fc = mix(fc, vec3(0.03, 0.02, 0.05), step(abs(p.y - YS - 0.024), 0.003) * step(0.03, edge) * step(edge, 0.97));
    col = mix(c, fc, m);
  }
  vec3 em = vec3(0.0);
  float panel = 0.0;
  if (p.y < YS + 0.47) {
    for (int o = -1; o <= 1; o++) {
      float nid = id + float(o);
      em += signLight(vec2(x - nid * cw, p.y), nid, cw, bp, panel);
    }
  }
  c = mix(col, vec3(0.025, 0.012, 0.04), panel) + em;
}

vec3 city(vec2 p, float A, vec2 par, float bp) {
  vec3 c = skyCol(p, A, par);
  tower(p, A, par, c);
  farCity(p, par, c);
  c = mix(c, vec3(0.40, 0.13, 0.36), 0.2 * smoothstep(YS + 0.25, YS, p.y));
  midCity(p, par, bp, c);
  return c;
}

float wireMask(vec2 p, vec2 a, vec2 b, float sag) {
  float u = (p.x - a.x) / (b.x - a.x);
  if (u < 0.0 || u > 1.0) return 0.0;
  float y = mix(a.y, b.y, u) - sag * 4.0 * u * (1.0 - u);
  float dy = ((b.y - a.y) - sag * 4.0 * (1.0 - 2.0 * u)) / (b.x - a.x);
  float d = abs(p.y - y) / sqrt(1.0 + dy * dy);
  return aa(d - px() * 0.5, px() * 1.3);
}

void nearLayer(vec2 p, float A, vec2 par, float bp, inout vec3 c) {
  float xp = A * 0.035 + par.x * 0.05;
  vec2 q = p - vec2(xp, 0.0);
  float pole = aa(abs(q.x) - 0.0065, px() * 1.5) * step(p.y, 0.93);
  pole = max(pole, aa(sdBox(q - vec2(0.0, 0.875), vec2(0.05, 0.0035)), px() * 1.5));
  pole = max(pole, aa(sdBox(q - vec2(0.0, 0.83), vec2(0.038, 0.003)), px() * 1.5));
  pole = max(pole, aa(sdBox(q - vec2(0.014, 0.72), vec2(0.009, 0.022)) - 0.003, px() * 1.5));
  vec3 pc = vec3(0.025, 0.015, 0.05) + vec3(0.2, 0.5, 0.7) * 0.25 * smoothstep(0.0, 0.0065, q.x) * step(abs(q.x), 0.0065);
  c = mix(c, pc, pole);
  float wm = 0.0;
  wm = max(wm, wireMask(p, vec2(xp - 0.045, 0.875), vec2(A * 0.62, 1.04), 0.07));
  wm = max(wm, wireMask(p, vec2(xp + 0.045, 0.875), vec2(A * 0.78, 1.06), 0.075));
  wm = max(wm, wireMask(p, vec2(xp - 0.033, 0.83), vec2(A * 0.55, 0.99), 0.09));
  wm = max(wm, wireMask(p, vec2(xp + 0.033, 0.83), vec2(A * 0.95, 1.02), 0.11));
  c = mix(c, vec3(0.02, 0.012, 0.035), wm * 0.95);
  float xr = A - 0.055 + par.x * 0.05;
  float wall = aa(xr - p.x, px() * 1.5);
  if (wall > 0.0) {
    vec3 wc = vec3(0.03, 0.018, 0.06) + vec3(0.6, 0.15, 0.5) * 0.10 * smoothstep(0.02, 0.0, p.x - xr);
    float bal = step(0.82, fract(p.y * 28.0)) * 0.05;
    c = mix(c, wc + bal, wall);
  }
  vec2 sq = p - vec2(xr - 0.004, 0.52);
  vec2 ssz = vec2(0.019, 0.2);
  float sd = sdBox(sq, ssz);
  float sb = 0.75 + 0.5 * bp + 0.15 * uEnergy;
  c += neonC(0) * glow(max(sd, 0.0), 0.016) * 0.4 * sb;
  if (sd < 0.0) {
    c = mix(c, vec3(0.04, 0.01, 0.05), aa(sd, px() * 1.5));
    float gi = floor((ssz.y - sq.y) / 0.036);
    vec2 gl = vec2((sq.x + ssz.x) / (ssz.x * 2.0), 1.0 - fract((ssz.y - sq.y) / 0.036));
    gl = (gl - 0.5) * 1.15 + 0.5;
    float gd = glyphD(gl, 91.0 + gi);
    c += neonC(0) * (smoothstep(0.1, 0.05, gd) * 1.2 + 0.25 * exp(-gd * 10.0)) * sb;
    c += neonC(0) * smoothstep(0.0025, 0.0, abs(sd + 0.002)) * sb;
  }
}

void lanterns(vec2 p, float A, vec2 par, float bp, inout vec3 c) {
  if (p.y < 0.68) return;
  vec2 pp = p - par * 0.045;
  vec2 a = vec2(-0.1, 0.975);
  vec2 b = vec2(A + 0.1, 0.965);
  float sag = 0.085;
  c = mix(c, vec3(0.03, 0.015, 0.03), wireMask(pp, a, b, sag));
  float sp = 0.13;
  float k = floor((pp.x - a.x) / sp + 0.5);
  for (int o = -1; o <= 1; o++) {
    float kk = k + float(o);
    float lxx = a.x + kk * sp;
    float u = (lxx - a.x) / (b.x - a.x);
    float ry = mix(a.y, b.y, u) - sag * 4.0 * u * (1.0 - u);
    float sw = 0.07 * sin(uTime * 1.2 + kk * 1.7) * uIntensity;
    vec2 q = pp - vec2(lxx, ry);
    float cs = cos(sw);
    float sn = sin(sw);
    q = vec2(cs * q.x - sn * q.y, sn * q.x + cs * q.y);
    q.y += 0.042;
    vec2 e = q / vec2(0.018, 0.025);
    float d = (length(e) - 1.0) * 0.018;
    float m = aa(d, px() * 1.4);
    bool red = mod(kk, 2.0) < 1.0;
    vec3 lc = red ? vec3(1.0, 0.24, 0.16) : vec3(1.0, 0.62, 0.28);
    float ribs = 0.78 + 0.22 * cos(e.y * 10.0);
    float lb = 1.0 + 0.35 * bp;
    vec3 body = lc * (1.3 - 0.85 * dot(e, e)) * ribs * lb;
    float cap = aa(abs(q.x) - 0.010, px()) * (aa(abs(q.y - 0.025) - 0.0035, px()) + aa(abs(q.y + 0.025) - 0.0035, px()));
    float str = aa(abs(q.x) - 0.0009, px()) * step(0.025, q.y) * step(q.y, 0.043);
    c = mix(c, body, m);
    c = mix(c, vec3(0.06, 0.03, 0.03), clamp(cap + str, 0.0, 1.0));
    c += lc * 0.30 * glow(length(q), 0.03) * lb;
  }
}

vec4 petalLayer(vec2 p, float cs, float speed, float size, float seed, float dens) {
  vec2 q = p;
  q.y += uTime * speed;
  q.x += uTime * speed * 0.45 + sin(q.y * 3.0 + seed) * 0.03;
  vec2 cell = floor(q / cs);
  vec2 h = hash22(cell + seed);
  if (h.x > dens) return vec4(0.0);
  vec2 ctr = (cell + 0.2 + 0.6 * hash22(cell + seed * 1.7)) * cs;
  vec2 d = q - ctr;
  float ang = uTime * (0.8 + h.y * 1.6) + h.x * 6.0;
  float cs2 = cos(ang);
  float sn2 = sin(ang);
  d = vec2(cs2 * d.x - sn2 * d.y, sn2 * d.x + cs2 * d.y);
  d.x /= 0.45 + 0.55 * abs(sin(ang * 0.7 + h.y * 3.0));
  vec2 e = d / (size * vec2(1.0, 0.62));
  float r = length(e) + 0.35 * smoothstep(0.6, 1.0, e.x) * smoothstep(0.25, 0.0, abs(e.y));
  float m = smoothstep(1.0, 0.72, r);
  return vec4(tintA(vec3(1.0, 0.72, 0.85), 0.3) * (0.7 + 0.3 * (1.0 - r)), m);
}

vec3 scene(vec2 p, vec2 uv) {
  float A = uRes.x / uRes.y;
  vec2 par = uParallax * uIntensity;
  float bp = beatPulse(5.0);
  vec3 c;
  if (p.y >= YS) {
    c = city(p, A, par, bp);
  } else {
    float dp = YS - p.y;
    float rip = noise(vec2(p.x * 9.0, p.y * 85.0 - uTime * 0.9)) - 0.5;
    vec2 rp = vec2(p.x + rip * 0.012 * (0.3 + dp * 4.0), YS + dp * 1.3);
    vec3 r = city(rp, A, par, bp);
    float streak = 0.55 + 0.45 * noise(vec2(p.x * 140.0, p.y * 5.0));
    c = vec3(0.03, 0.022, 0.065) + r * 0.45 * streak * (1.0 - dp * 2.2);
    c += vec3(0.6, 0.3, 0.7) * 0.05 * smoothstep(0.6, 0.9, noise(vec2(p.x * 30.0, p.y * 140.0)));
  }
  c += tintA(vec3(0.6, 0.2, 0.5), 0.4) * 0.12 * exp(-abs(p.y - YS) * 30.0);
  nearLayer(p, A, par, bp, c);
  lanterns(p, A, par, bp, c);
  vec4 pet = petalLayer(p + par * 0.02, 0.16, 0.045, 0.0075, 1.0, 0.45);
  c = mix(c, pet.rgb, pet.a * 0.9);
#if Q >= 1
  pet = petalLayer(p + par * 0.035, 0.23, 0.065, 0.011, 7.0, 0.35);
  c = mix(c, pet.rgb, pet.a * 0.9);
#endif
#if Q >= 2
  pet = petalLayer(p + par * 0.06, 0.42, 0.09, 0.019, 13.0, 0.22);
  c = mix(c, pet.rgb * 1.05, pet.a * 0.8);
#endif
  return c * (1.0 + uFlash * 0.35);
}
`;
