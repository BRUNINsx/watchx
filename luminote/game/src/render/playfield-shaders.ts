/**
 * Playfield GLSL. Everything works in device pixels with y pointing DOWN.
 * Perspective: depth z (0 = hit line, 1 = spawn at the top) maps to
 *   screen y = hitY - (hitY - topY) * z(1+k)/(1+kz)   and width scale s = 1/(1+kz),
 * i.e. a real pinhole projection of a tilted plane (notes accelerate slightly
 * as they approach, lanes narrow toward the top).
 */
import { GLSL_HEADER } from "./gl";

const COMMON = `
uniform vec2 uRes;
uniform vec2 uOffset;
uniform vec4 uGeom; // cx, halfW (at hit line), hitY, topY
uniform float uK;
float fz(float z) { return z * (1.0 + uK) / (1.0 + uK * z); }
float sz(float z) { return 1.0 / (1.0 + uK * z); }
vec4 toClip(vec2 P) { vec2 s = P + uOffset; return vec4(s.x / uRes.x * 2.0 - 1.0, 1.0 - s.y / uRes.y * 2.0, 0.0, 1.0); }
float sdBox(vec2 p, vec2 b) { vec2 d = abs(p) - b; return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0); }
`;

export const PANEL_VS = `${GLSL_HEADER}${COMMON}
uniform vec4 uRect;
out vec2 vPx;
void main() {
  vec2 c = vec2[6](vec2(0.0, 0.0), vec2(1.0, 0.0), vec2(1.0, 1.0), vec2(0.0, 0.0), vec2(1.0, 1.0), vec2(0.0, 1.0))[gl_VertexID];
  vec2 P = mix(uRect.xy, uRect.zw, c);
  vPx = P;
  gl_Position = toClip(P);
}`;

export const PANEL_FS = `${GLSL_HEADER}${COMMON}
in vec2 vPx;
out vec4 outColor;
uniform float uLanes;
uniform float uDown[6];
uniform float uPulse;
uniform float uStyle;
uniform float uCoverY;
uniform float uAlpha;
uniform float uBreak;
uniform float uFlash;
uniform float uTime;
uniform vec3 uAccent;
uniform vec3 uAccent2;

void main() {
  vec2 P = vPx;
  float span = uGeom.z - uGeom.w;
  float f = (uGeom.z - P.y) / span;
  float z = f / (1.0 + uK - f * uK);
  float s = 1.0 / (1.0 + uK * z);
  float hw = uGeom.y * s;
  float X = (P.x - uGeom.x) / hw;
  float ax = abs(X);
  float inside = clamp((1.0 - ax) * hw + 0.5, 0.0, 1.0);
  float topFade = smoothstep(1.0, 0.70, f);
  float lx = (X + 1.0) * 0.5 * uLanes;
  float laneW = 2.0 * hw / uLanes;
  float li = clamp(floor(lx), 0.0, uLanes - 1.0);
  float lf = lx - li;
  vec3 add = vec3(0.0);

  // glass base: dark enough for note readability, softer toward the top
  float gA = f < 0.0 ? 0.80 : mix(0.74, 0.50, clamp(f, 0.0, 1.0));
  gA *= mix(0.25, 1.0, topFade);
  vec3 glass = mix(vec3(0.018, 0.014, 0.055), vec3(0.035, 0.026, 0.09), clamp(f, 0.0, 1.0));
  glass += vec3(0.010, 0.008, 0.026) * mod(li, 2.0);
  glass = mix(glass, vec3(0.12, 0.01, 0.03), uBreak * 0.35);

  // lane separators
  float dl = abs(fract(lx + 0.5) - 0.5) * laneW;
  float nearHit = exp(-abs(f) * 7.0);
  float sep = (1.0 - smoothstep(0.4, 1.4, dl)) * (0.16 + 0.30 * nearHit) * topFade * step(ax, 0.995);
  add += vec3(0.72, 0.82, 1.0) * sep * (1.0 + 0.6 * uPulse);

  // outer edges with glow
  float de = abs(ax - 1.0) * hw;
  vec3 ec = mix(uAccent, uAccent2, clamp(f, 0.0, 1.0));
  ec = mix(ec, vec3(1.0, 0.2, 0.25), uBreak);
  float edge = (1.0 - smoothstep(0.6, 2.0, de)) * 0.85 + exp(-de / 12.0) * 0.28 * (1.0 + 0.9 * uPulse);
  add += ec * edge * topFade * (f < -0.0 ? 0.6 : 1.0);

  // pressed lane glow (rises from the hit line)
  float g = uDown[int(li)] * inside;
  if (g > 0.0) {
    float prof = 1.0 - pow(abs(lf - 0.5) * 2.0, 4.0);
    float vert = f >= 0.0 ? exp(-f * 3.2) : exp(f * 14.0);
    add += mix(uAccent, vec3(1.0), 0.25) * g * prof * vert * 0.42;
  }

  // hit line
  float dh = abs(P.y - uGeom.z);
  float ext = smoothstep(1.06, 0.995, ax);
  if (uStyle < 0.5) {
    float core = 1.0 - smoothstep(1.0, 2.4, dh);
    float halo = exp(-dh / 9.0) * 0.55 + exp(-dh / 38.0) * 0.16;
    add += (mix(uAccent, vec3(1.0), 0.75) * core + uAccent * halo * (1.0 + 1.1 * uPulse)) * ext;
    // diamond ticks on lane boundaries
    float tx = abs(fract(lx + 0.5) - 0.5) * laneW;
    float tick = 1.0 - smoothstep(4.0, 6.0, tx + dh);
    add += vec3(1.0) * tick * 0.8 * ext;
  } else if (uStyle < 1.5) {
    float core = 1.0 - smoothstep(1.8, 2.8, dh);
    add += (mix(uAccent, vec3(1.0), 0.55) * core * 1.1 + uAccent * exp(-dh / 4.0) * 0.25 * (1.0 + uPulse)) * ext;
  } else if (uStyle < 2.5) {
    float dash = step(0.35, fract(lx * 4.0 + 0.175));
    float core = (1.0 - smoothstep(1.2, 2.4, dh)) * dash;
    add += (mix(uAccent, vec3(1.0), 0.7) * core + uAccent * exp(-dh / 6.0) * 0.22 * dash * (1.0 + uPulse)) * ext;
  } else {
    float core = 1.0 - smoothstep(0.5, 1.5, dh);
    add += mix(uAccent, vec3(1.0), 0.5) * core * 0.6 * (1.0 + 0.4 * uPulse) * ext;
  }

  // receptor pads below the hit line
  if (f < 0.0) {
    float py = (P.y - uGeom.z) / laneW;
    float pad = sdBox(vec2(lf - 0.5, py - 0.28) * vec2(1.0, 1.0), vec2(0.40, 0.18)) - 0.04;
    float outline = (1.0 - smoothstep(0.0, 1.6 / laneW, abs(pad)));
    float press = uDown[int(li)];
    add += mix(uAccent, vec3(1.0), 0.3) * (outline * (0.10 + 0.35 * press) + step(pad, 0.0) * 0.10 * press) * inside;
  }

  // lane cover (sudden) from the top
  float coverA = 0.0;
  if (uCoverY > 0.5) {
    float cm = 1.0 - smoothstep(uCoverY - 1.0, uCoverY + 1.0, P.y);
    coverA = cm * 0.94 * inside;
    add += uAccent * exp(-abs(P.y - uCoverY) / 5.0) * 0.6 * inside;
  }

  add += vec3(1.0, 0.9, 0.8) * uFlash * 0.10 * inside;
  float a = max(gA * inside, coverA);
  vec3 base = mix(glass, vec3(0.02, 0.015, 0.05), coverA);
  outColor = vec4(base * a + add, a) * uAlpha;
}`;

export const NOTE_VS = `${GLSL_HEADER}${COMMON}
layout(location = 0) in vec4 iA; // lane X (-1..1), z0, z1, kind (0 head, 1 hold body)
layout(location = 1) in vec4 iC; // rgb, alpha
layout(location = 2) in vec4 iS; // shape, size mul, holding, type
uniform float uNoteR;
uniform float uLaneW;
out vec2 vQ;
flat out vec4 vC;
flat out vec4 vS;
flat out vec4 vA;
void main() {
  vec2 corner = vec2[6](vec2(-1.0, -1.0), vec2(1.0, -1.0), vec2(1.0, 1.0), vec2(-1.0, -1.0), vec2(1.0, 1.0), vec2(-1.0, 1.0))[gl_VertexID];
  float span = uGeom.z - uGeom.w;
  vec2 P;
  if (iA.w < 0.5) {
    float z = iA.y;
    float s = sz(z);
    vec2 c = vec2(uGeom.x + iA.x * uGeom.y * s, uGeom.z - span * fz(z));
    float r = uNoteR * iS.y * s;
    float ax = iS.x > 3.5 ? 1.56 : 1.0;
    float pad = (iS.w > 2.5 && iS.w < 3.5) ? 1.0 : 0.8;
    vec2 ext = vec2(ax + pad, 1.0 + pad);
    P = c + corner * ext * r;
    vQ = corner * ext;
  } else {
    float z0 = iA.y;
    float z1 = iA.z;
    float y0 = uGeom.z - span * fz(z0);
    float y1 = uGeom.z - span * fz(z1);
    float halfB = uLaneW * 0.5 * sz(min(z0, z1));
    float cx0 = uGeom.x + iA.x * uGeom.y * sz(z0);
    float cx1 = uGeom.x + iA.x * uGeom.y * sz(z1);
    float padY = uNoteR * 0.7;
    P = vec2(corner.x < 0.0 ? min(cx0, cx1) - halfB : max(cx0, cx1) + halfB, corner.y < 0.0 ? y0 + padY : y1 - padY);
    vQ = vec2(0.0);
  }
  vC = iC;
  vS = iS;
  vA = iA;
  gl_Position = toClip(P);
}`;

export const NOTE_FS = `${GLSL_HEADER}${COMMON}
in vec2 vQ;
flat in vec4 vC;
flat in vec4 vS;
flat in vec4 vA;
out vec4 outColor;
uniform float uLaneW;
uniform float uNoteR;
uniform float uCoverY;
uniform float uAlpha;
uniform float uTime;
const float TAU = 6.2831853;

float sdHex(vec2 p, float r) {
  const vec3 k = vec3(-0.866025404, 0.5, 0.577350269);
  p = abs(p);
  p -= 2.0 * min(dot(k.xy, p), 0.0) * k.xy;
  p -= vec2(clamp(p.x, -k.z * r, k.z * r), r);
  return length(p) * sign(p.y);
}
float shapeD(vec2 q, float sh) {
  if (sh < 0.5) return length(q) - 1.0;
  if (sh < 1.5) return sdBox(q, vec2(0.78)) - 0.16;
  if (sh < 2.5) { vec2 r = vec2(q.x + q.y, q.y - q.x) * 0.70710678; return sdBox(r, vec2(0.72)) - 0.12; }
  if (sh < 3.5) return sdHex(q, 0.88) - 0.08;
  return sdBox(q, vec2(1.40, 0.30)) - 0.14;
}
float shapeDepth(float sh) {
  return sh < 0.5 ? 1.0 : sh < 1.5 ? 0.94 : sh < 2.5 ? 0.84 : sh < 3.5 ? 0.96 : 0.44;
}

void main() {
  float yD = uRes.y - gl_FragCoord.y - uOffset.y;
  float xD = gl_FragCoord.x - uOffset.x;
  float fade = smoothstep(uGeom.w, uGeom.w + uRes.y * 0.08, yD);
  if (uCoverY > 0.5) fade *= smoothstep(uCoverY, uCoverY + uRes.y * 0.025, yD);
  float holding = vS.z;
  vec3 base = vC.rgb;

  if (vA.w > 0.5) {
    // ---- hold body: luminous bar consumed from the hit line ----
    float span = uGeom.z - uGeom.w;
    float f = (uGeom.z - yD) / span;
    float z = f / (1.0 + uK - f * uK);
    float s = 1.0 / (1.0 + uK * z);
    float cx = uGeom.x + vA.x * uGeom.y * s;
    float halfB = uLaneW * 0.27 * s;
    float u = (xD - cx) / halfB;
    float au = abs(u);
    float z0 = vA.y;
    float z1 = vA.z;
    float t = clamp((z - z0) / max(z1 - z0, 1e-4), 0.0, 1.0);
    float yTail = uGeom.z - span * fz(z1);
    float yHead = uGeom.z - span * fz(z0);
    float along = smoothstep(yTail - 1.5, yTail + halfB * 0.6, yD) * smoothstep(yHead + halfB * 0.9, yHead - 1.0, yD);
    vec3 tailCol = mix(base, vec3(0.56, 0.34, 1.0), 0.7);
    vec3 bc = mix(base, tailCol, t);
    float flow = 0.75 + 0.25 * sin(z * 46.0 + uTime * (holding > 0.5 ? 18.0 : 7.0));
    float fill = clamp((1.0 - au) * halfB / 1.5 + 0.5, 0.0, 1.0);
    float core = exp(-au * au * 12.0);
    float rim = exp(-pow((au - 0.86) / 0.08, 2.0));
    vec3 col = bc * (0.34 + 0.22 * flow) + mix(bc, vec3(1.0), 0.7) * core * (0.5 + 0.5 * holding) * flow + mix(bc, vec3(1.0), 0.45) * rim * 0.65;
    col *= 1.0 + 0.35 * holding;
    float aB = fill * (0.66 + 0.24 * holding);
    float halo = exp(-max(au - 1.0, 0.0) * 3.0) * (1.0 - fill) * (0.30 + 0.45 * holding);
    float tailLine = exp(-abs(yD - yTail) / 2.5) * fill * step(z1, 1.2);
    vec3 rgb = (col * aB + bc * halo + vec3(1.0) * tailLine * 0.7) * along;
    float k = vC.a * fade * uAlpha;
    outColor = vec4(rgb * k, aB * along * k);
    return;
  }

  // ---- note head ----
  float sh = vS.x;
  float type = vS.w;
  vec2 q = vQ;
  float d = shapeD(q, sh);
  float fw = max(fwidth(d), 1e-4);
  float cover = clamp(0.5 - d / fw, 0.0, 1.0);
  float depth = shapeDepth(sh);
  float dn = clamp(-d / depth, 0.0, 1.0);
  vec3 col = mix(base * 0.28 + 0.015, base * 0.6, smoothstep(0.95, 0.42, dn));
  col = mix(col, base * 1.12 + 0.07, smoothstep(0.44, 0.30, dn));
  col = mix(col, mix(base, vec3(1.0), 0.78), smoothstep(0.13, 0.04, dn));
  vec2 nq = q / max(length(q), 1e-3);
  col += 0.22 * smoothstep(0.25, 0.95, dot(nq, vec2(-0.45, 0.8))) * smoothstep(0.5, 0.3, dn) * smoothstep(0.04, 0.14, dn);

  // type marks (shape-independent, colour-blind safe)
  vec2 mq = q / (sh > 3.5 ? 0.62 : 1.0);
  float mfw = fw / (sh > 3.5 ? 0.62 : 1.0);
  float md = 1e3;
  if (type < 0.5) md = length(mq) - 0.24;                                       // tap: round gem
  else if (type < 1.5) md = abs(abs(mq.x) + abs(mq.y) - 0.36) - 0.075;           // alt: hollow diamond
  else if (type < 2.5) md = 1e3;                                                 // small: solid
  else if (type < 3.5) { vec2 a = abs(mq); md = min(a.x, a.y) * 1.7 + max(a.x, a.y) * 0.32 - 0.16; } // big: star
  else md = sdBox(mq, vec2(0.40, 0.065)) - 0.03;                                 // hold: bar
  float mark = clamp(0.5 - md / mfw, 0.0, 1.0);
  if (type > 1.5 && type < 2.5) col = mix(col, base * 1.05 + 0.12, smoothstep(0.3, 0.5, dn) * 0.8);
  col = mix(col, mix(base, vec3(1.0), 0.88), mark);

  float near = exp(-max(vA.y, 0.0) * 5.0);
  float pulse = holding > 0.5 ? 0.85 + 0.15 * sin(uTime * 22.0) : 1.0;
  col *= (1.0 + 0.18 * near) * (holding > 0.5 ? 1.25 * pulse : 1.0);
  vec2 ext = vec2((sh > 3.5 ? 1.56 : 1.0) + ((type > 2.5 && type < 3.5) ? 1.0 : 0.8), (type > 2.5 && type < 3.5) ? 2.0 : 1.8);
  vec2 eb = ext - abs(q);
  float edgeFade = smoothstep(0.0, 0.45, min(eb.x, eb.y));
  float halo = exp(-max(d, 0.0) * 3.4) * (1.0 - cover) * (0.42 + 0.3 * near + 0.5 * holding) * edgeFade;
  vec3 rgb = col * cover + base * halo;
  float a = cover;
  if (type > 2.5 && type < 3.5) {
    float rr = length(q);
    float rd = abs(rr - 1.42) - 0.05;
    float ang = atan(q.y, q.x);
    float gaps = smoothstep(0.06, 0.12, abs(fract(ang / TAU * 4.0 + uTime * 0.2) - 0.5));
    float ring = clamp(0.5 - rd / fw, 0.0, 1.0) * gaps;
    float rglow = exp(-max(rd, 0.0) * 7.0) * 0.35 * gaps * edgeFade;
    rgb += mix(base, vec3(1.0), 0.55) * ring + base * rglow;
    a = max(a, ring);
  }
  float k = vC.a * fade * uAlpha;
  outColor = vec4(rgb * k, a * k);
}`;

export const FX_VS = `${GLSL_HEADER}
layout(location = 0) in vec4 iP; // x, y, vx, vy (px, px/s)
layout(location = 1) in vec4 iD; // size, life 0..1, kind, rotation
layout(location = 2) in vec4 iC; // rgb, alpha
uniform vec2 uRes;
uniform vec2 uOffset;
out vec2 vQ;
flat out vec4 vC;
flat out vec2 vK;
void main() {
  vec2 corner = vec2[6](vec2(-1.0, -1.0), vec2(1.0, -1.0), vec2(1.0, 1.0), vec2(-1.0, -1.0), vec2(1.0, 1.0), vec2(-1.0, 1.0))[gl_VertexID];
  float kind = iD.z;
  vec2 P;
  if (kind > 3.5 && kind < 4.5) {
    P = vec2(iP.x + corner.x * iP.z, iP.y + (corner.y < 0.0 ? -iP.w : iP.w * 0.08));
  } else if (kind > 0.5 && kind < 1.5) {
    vec2 v = iP.zw;
    float sp = length(v);
    vec2 dir = sp > 1e-3 ? v / sp : vec2(0.0, -1.0);
    vec2 nrm = vec2(-dir.y, dir.x);
    float len = iD.x * (1.0 + sp * 0.008);
    P = iP.xy + dir * corner.y * len + nrm * corner.x * iD.x * 0.42;
  } else {
    float c = cos(iD.w);
    float s = sin(iD.w);
    P = iP.xy + vec2(c * corner.x - s * corner.y, s * corner.x + c * corner.y) * iD.x;
  }
  vQ = corner;
  vC = iC;
  vK = iD.zy;
  vec2 sp2 = P + uOffset;
  gl_Position = vec4(sp2.x / uRes.x * 2.0 - 1.0, 1.0 - sp2.y / uRes.y * 2.0, 0.0, 1.0);
}`;

export const FX_FS = `${GLSL_HEADER}
in vec2 vQ;
flat in vec4 vC;
flat in vec2 vK;
out vec4 outColor;
const float TAU = 6.2831853;
void main() {
  float kind = vK.x;
  float life = vK.y;
  float r = length(vQ);
  float inv = 1.0 - life;
  vec3 col = vC.rgb;
  float a;
  if (kind < 0.5) {
    a = exp(-r * r * 4.5) * inv;
  } else if (kind < 1.5) {
    float head = smoothstep(-1.0, 0.8, vQ.y);
    a = exp(-vQ.x * vQ.x * 7.0) * head * head * smoothstep(1.0, 0.85, vQ.y) * pow(inv, 1.2);
    col = mix(col, vec3(1.0), 0.45 * head);
  } else if (kind < 2.5) {
    vec2 q = abs(vQ);
    float st = exp(-q.x * 16.0) * exp(-q.y * 2.4) + exp(-q.y * 16.0) * exp(-q.x * 2.4) + exp(-r * r * 26.0);
    a = st * sin(min(life, 1.0) * 3.14159) * 1.4;
    col = mix(col, vec3(1.0), 0.35);
  } else if (kind < 3.5) {
    float d = abs(r - 0.86);
    a = (exp(-d * d * 1100.0) + exp(-d * d * 90.0) * 0.3) * pow(inv, 1.4);
  } else if (kind < 4.5) {
    float v = clamp(vQ.y * 0.5 + 0.5, 0.0, 1.0);
    float prof = 1.0 - pow(abs(vQ.x), 3.0);
    a = prof * pow(v, 2.4) * inv;
  } else if (kind < 5.5) {
    float d = r - 0.9;
    a = (exp(-d * d * 160.0) + 0.18 * smoothstep(0.92, 0.2, r) * smoothstep(0.0, 0.85, r)) * inv * inv;
    col = mix(col, vec3(1.0), 0.3 * exp(-d * d * 400.0));
  } else {
    float d = abs(r - 0.86);
    float ang = atan(vQ.y, vQ.x);
    vec3 ir = 0.62 + 0.38 * cos(TAU * (ang / TAU + life * 0.9 + vec3(0.0, 0.33, 0.67)));
    col = mix(col, ir, 0.55);
    a = (exp(-d * d * 900.0) + exp(-d * d * 70.0) * 0.32) * pow(inv, 1.3);
  }
  a *= vC.a;
  outColor = vec4(col * a, 0.0);
}`;
