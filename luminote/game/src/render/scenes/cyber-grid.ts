/**
 * cyber-grid — futuristic horizon. Sky with haze bands, a data core that pulses
 * on the beat inside rotating holographic rings, megastructure silhouettes with
 * light strips and beacons, sky light trails, an infinite grid floor flowing
 * toward the camera (beat waves travel along it), floor light trails, rising
 * data motes and subtle scanlines.
 */
export const CYBER_GRID = /* glsl */ `
const float YH = 0.40;
FBM_FN(fbm3, 3)

mat2 rot2(float a) { float c = cos(a), s = sin(a); return mat2(c, s, -s, c); }

vec3 skyCol(vec2 p, float A, vec2 par) {
  vec3 c = mix(tintA(vec3(0.30, 0.05, 0.42), 0.3), vec3(0.07, 0.03, 0.21), smoothstep(YH, YH + 0.3, p.y));
  c = mix(c, vec3(0.012, 0.01, 0.05), smoothstep(YH + 0.25, 1.0, p.y));
  c += vec3(0.7, 0.85, 1.0) * stars(p + par * 0.003, 0.03, 0.25, uTime) * smoothstep(0.55, 0.9, p.y) * 0.6;
#if Q >= 1
  float hz = fbm3(vec2(p.x * 1.4 + uTime * 0.008, p.y * 7.0));
  c += vec3(0.35, 0.12, 0.55) * 0.22 * smoothstep(0.45, 0.8, hz) * smoothstep(0.45, 0.85, p.y);
#endif
  return c;
}

// Data core with scan slices + holographic rings. Returns updated colour.
void core(vec2 p, vec2 cc, float R, float bp, inout vec3 c) {
  vec2 q = p - cc;
  float d = length(q);
  float back = 1.0;
  c += tintA(vec3(1.0, 0.3, 0.72), 0.6) * 0.30 * glow(max(d - R, 0.0), 0.045) * (1.0 + 1.2 * bp);
  c += vec3(0.3, 0.85, 1.0) * 0.10 * glow(max(d - R, 0.0), 0.3);
  if (d < R + px() * 2.0) {
    float t = q.y / R;
    float n = sqrt(max(1.0 - (d / R) * (d / R), 0.0));
    vec3 sc = mix(tintA(vec3(1.0, 0.22, 0.62), 0.55), vec3(1.0, 0.86, 0.6), smoothstep(-1.0, 0.95, t));
    sc *= 0.6 + 0.6 * n;
    sc += vec3(0.4, 0.9, 1.0) * 0.25 * pow(1.0 - n, 3.0);
    float slice = fract((t + uTime * 0.08) * 7.0);
    float gapW = smoothstep(0.3, -1.0, t) * 0.6;
    float gap = step(slice, gapW) * step(t, 0.3);
    float m = aa(d - R, px() * 1.5) * (1.0 - gap);
    // hexagonal surface lattice
    vec2 hp = q / R * 9.0;
    float hx = abs(fract(hp.x + 0.5 * floor(hp.y)) - 0.5) + abs(fract(hp.y) - 0.5);
    sc *= 0.92 + 0.08 * smoothstep(0.4, 0.5, hx);
    c = mix(c, sc * (1.0 + 0.45 * bp), m);
    back = 1.0 - m;
  }
  for (int i = 0; i < 3; i++) {
#if Q == 0
    if (i > 1) break;
#endif
    float fi = float(i);
    float tilt = 0.16 + 0.09 * fi;
    float rr = R * (1.38 + 0.3 * fi) * (1.0 + 0.02 * bp);
    vec2 rq = rot2(0.18 * sin(uTime * 0.11 + fi * 1.7) + 0.12 * (fi - 1.0)) * q;
    vec2 ab = vec2(rr, rr * tilt);
    float k1 = length(rq / ab);
    float k2 = length(rq / (ab * ab));
    float de = abs(k1 * (k1 - 1.0) / k2);
    float th = atan(rq.y / tilt, rq.x);
    float dir = mod(fi, 2.0) < 1.0 ? 1.0 : -1.0;
    float dash = smoothstep(0.25, 0.3, fract(th / TAU * (12.0 + 6.0 * fi) + dir * uTime * (0.25 + 0.1 * fi)));
    float vis = rq.y > 0.0 ? back : 1.0; // upper half passes behind the core
    vec3 rc = mod(fi, 2.0) < 1.0 ? vec3(0.3, 0.95, 1.0) : vec3(1.0, 0.4, 0.85);
    c += rc * vis * (aa(de - px() * 0.6, px() * 1.5) * (0.45 + 0.55 * dash) + 0.25 * glow(de, 0.006)) * (0.8 + 0.6 * bp);
  }
}

void megastructures(vec2 p, float A, vec2 par, float bp, inout vec3 c) {
  float x = p.x - A * 0.5 + par.x * 0.02;
  float cw = 0.065;
  float id = floor(x / cw);
  float lx = fract(x / cw);
  vec3 h3 = hash32(vec2(id, 4.2));
  float side = smoothstep(0.17, 0.42, abs(x));
  float h = YH + (0.06 + 0.36 * h3.x * h3.x) * side + 0.025 * side;
  float w0 = 0.12 + 0.2 * h3.y;
  float inX = step(w0, lx) * step(lx, 1.0 - w0 * 0.6);
  float cham = (h - p.y) - (abs(lx - 0.5) - 0.2) * 0.04;
  float m = inX * aa(-cham, px() * 1.5) * step(YH - 0.01, p.y) * step(0.12, side);
  if (m > 0.0) {
    vec3 tc = mix(vec3(0.03, 0.015, 0.09), vec3(0.08, 0.035, 0.17), (p.y - YH) / 0.4);
    float e = min(lx - w0, 1.0 - w0 * 0.6 - lx) * cw;
    tc += vec3(0.25, 0.9, 1.0) * aa(e - px() * 0.7, px()) * 0.7 * step(0.4, h3.z);
    float rib = step(0.9, fract((p.y - YH) * 70.0 + id));
    tc += vec3(0.5, 0.25, 0.9) * rib * 0.12;
    float win = step(0.75, hash12(floor(vec2(lx * 6.0, (p.y - YH) * 90.0)) + id)) * step(0.3, fract(lx * 6.0)) * step(0.4, fract((p.y - YH) * 90.0));
    tc += mix(vec3(0.3, 0.85, 1.0), vec3(1.0, 0.4, 0.8), step(0.6, h3.y)) * win * 0.35;
    c = mix(c, tc, m);
  }
  float bl = step(0.5, fract(uTime * 0.7 + h3.z * 3.0));
  vec2 bpnt = vec2((id + 0.5 - 0.2 * w0) * cw, h + 0.008);
  float bd = length(vec2(x, p.y) - bpnt);
  c += vec3(1.0, 0.18, 0.25) * bl * glow(bd, 0.0035) * 0.9 * step(0.1, side);
  // twin distant spires
  for (int s = 0; s < 2; s++) {
    float sx = (s == 0 ? -0.62 : 0.66) + par.x * 0.008;
    float sw = 0.010 * (1.0 - smoothstep(YH, YH + 0.55, p.y));
    float sm = aa(abs(x - sx) - sw, px() * 1.5) * step(YH, p.y) * step(p.y, YH + 0.55);
    c = mix(c, vec3(0.05, 0.02, 0.12) + vec3(0.3, 0.9, 1.0) * 0.5 * aa(abs(x - sx) - px() * 0.6, px()) * step(fract(p.y * 30.0 - uTime * 0.6), 0.5), sm);
    c += vec3(0.3, 0.9, 1.0) * glow(length(vec2(x - sx, p.y - YH - 0.56)), 0.004) * (0.6 + 0.8 * bp);
  }
}

void skyTrails(vec2 p, float A, inout vec3 c) {
  for (int i = 0; i < 3; i++) {
    float fi = float(i);
    float y = 0.56 + 0.075 * fi + 0.01 * sin(uTime * 0.3 + fi);
    float sp = 0.22 + 0.08 * fi;
    float dir = mod(fi, 2.0) < 1.0 ? 1.0 : -1.0;
    float head = mod(uTime * sp + fi * 0.77, A + 1.0) - 0.5;
    head = dir > 0.0 ? head : A - head;
    float along = (head - p.x) * dir;
    float dy = abs(p.y - y);
    float tail = smoothstep(0.35, 0.0, along) * step(0.0, along);
    vec3 tc = mod(fi, 2.0) < 1.0 ? vec3(0.3, 0.9, 1.0) : vec3(1.0, 0.45, 0.8);
    c += tc * tail * (aa(dy - px() * 0.5, px()) * 0.8 + 0.25 * glow(dy, 0.002));
  }
}

vec3 floorCol(vec2 p, float A, vec2 par, float bp) {
  float dy = YH - p.y;
  float z = 1.0 / max(dy, 1e-4);
  float wx = (p.x - A * 0.5 + par.x * 0.04) * z;
  float flow = uTime * (1.2 + 0.8 * uEnergy);
  vec2 g = vec2(wx * 1.6, (z + flow * 6.0) * 0.5);
  vec2 fw = fwidth(g);
  vec2 gd = abs(fract(g - 0.5) - 0.5) / max(fw, 1e-4);
  float line = 1.0 - min(min(gd.x, gd.y), 1.0);
  float halo = exp(-min(gd.x, gd.y) * 0.35) * 0.35;
  float fade = exp(-z * 0.022);
  vec3 lc = mix(tintA(vec3(1.0, 0.3, 0.8), 0.6), vec3(0.25, 0.9, 1.0), smoothstep(0.0, 0.3, dy));
  float zb = 2.5 + 60.0 * (1.0 - fract(uBeat));
  float wave = uBpm > 0.0 ? exp(-abs(z - zb) * 0.25) * uIntensity : 0.0;
  vec3 c = vec3(0.025, 0.01, 0.07) * (1.0 + 2.0 * exp(-dy * 18.0));
  c += lc * (line + halo) * fade * (0.55 + 0.5 * wave + 0.25 * bp);
  // horizon glow and core reflection
  c += tintA(vec3(0.85, 0.2, 0.6), 0.55) * 0.35 * exp(-dy * 22.0);
  c += tintA(vec3(1.0, 0.35, 0.7), 0.55) * 0.22 * exp(-abs(p.x - A * 0.5) * 7.0) * exp(-dy * 5.0) * (1.0 + bp);
  // traffic light trails
  for (int i = 0; i < 4; i++) {
#if Q == 0
    if (i > 1) break;
#endif
    float fi = float(i);
    float lane = (fi < 2.0 ? -1.0 : 1.0) * (0.95 + 1.25 * mod(fi, 2.0));
    float toward = fi < 2.0 ? 1.0 : -1.0;
    float zh = mod(fi * 17.3 - toward * uTime * (14.0 + 3.0 * fi), 90.0) + 2.0;
    float L = 9.0;
    float along = (z - zh) / L;
    float on = step(0.0, along) * step(along, 1.0);
    float wd = abs(wx - lane);
    vec3 tc = toward > 0.0 ? vec3(0.6, 0.95, 1.0) : vec3(1.0, 0.25, 0.3);
    float b = on * (1.0 - along) * (aa(wd - 0.035, fw.x * 0.4 + 0.01) + 0.4 * exp(-wd * 12.0));
    c += tc * b * fade * 1.4;
  }
  return c;
}

vec3 scene(vec2 p, vec2 uv) {
  float A = uRes.x / uRes.y;
  vec2 par = uParallax * uIntensity;
  float bp = beatPulse(4.5);
  vec3 c;
  if (p.y >= YH) {
    c = skyCol(p, A, par);
    core(p, vec2(A * 0.5 + par.x * 0.01, YH + 0.15), 0.15 * (1.0 + 0.025 * bp), bp, c);
    skyTrails(p, A, c);
    megastructures(p, A, par, bp, c);
    c += tintA(vec3(0.9, 0.25, 0.7), 0.5) * 0.25 * exp(-(p.y - YH) * 14.0);
  } else {
    c = floorCol(p, A, par, bp);
  }
  // rising data motes
  vec2 mp = p * vec2(1.0, 1.0) + vec2(par.x * 0.03, -uTime * 0.035);
  vec2 mc = floor(mp / 0.07);
  vec2 mh = hash22(mc);
  if (mh.x < 0.18) {
    vec2 mo = (mc + 0.5 + (mh - 0.5) * 0.6) * 0.07;
    vec2 dq = abs(mp - mo);
    float sq = max(dq.x, dq.y);
    float tw = 0.5 + 0.5 * sin(uTime * 3.0 + mh.y * 20.0);
    c += mix(vec3(0.3, 0.9, 1.0), vec3(1.0, 0.45, 0.85), step(0.5, mh.y)) * (aa(sq - 0.0018, px()) + 0.2 * glow(sq, 0.004)) * tw * 0.8;
  }
  // scanlines
  c *= 0.95 + 0.05 * sin(uv.y * 380.0 * PI);
  return c * (1.0 + uFlash * 0.35);
}
`;
