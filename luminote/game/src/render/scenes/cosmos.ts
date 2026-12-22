/**
 * cosmos — deep space. Domain-warped fbm nebula with dust lanes, three star
 * layers with parallax + twinkle (diffraction spikes on the nearest), a spiral
 * galaxy core that pulses gently on the beat, a ringed gas giant with rim light,
 * and occasional shooting stars.
 */
export const COSMOS = /* glsl */ `
#if Q == 0
FBM_FN(fbmN, 3)
#elif Q == 1
FBM_FN(fbmN, 4)
#elif Q == 2
FBM_FN(fbmN, 5)
#else
FBM_FN(fbmN, 6)
#endif
FBM_FN(fbm2, 2)
FBM1_FN(bands, 3)

mat2 rot2(float a) { float c = cos(a), s = sin(a); return mat2(c, s, -s, c); }

vec3 starLayer(vec2 p, float cs, float dens, float spikes) {
  vec2 c = floor(p / cs);
  vec3 h = hash32(c);
  if (h.x > dens) return vec3(0.0);
  vec2 sp = (c + 0.15 + 0.7 * hash22(c + 5.3)) * cs;
  vec2 d = (p - sp) / cs;
  float r = length(d);
  float tw = 0.65 + 0.35 * sin(uTime * (1.0 + 2.5 * h.y) + h.z * 50.0);
  float b = 0.2 + 0.8 * h.y * h.y * h.y;
  vec3 tint = mix(vec3(0.7, 0.8, 1.0), vec3(1.0, 0.85, 0.7), h.z);
  float s = smoothstep(0.06, 0.0, r) + 0.18 * glow(r, 0.04);
  if (spikes > 0.0 && h.y > 0.75) {
    s += spikes * (exp(-abs(d.x) * 80.0) * exp(-abs(d.y) * 7.0) + exp(-abs(d.y) * 80.0) * exp(-abs(d.x) * 7.0)) * 0.6;
  }
  return tint * s * b * tw;
}

vec3 scene(vec2 p, vec2 uv) {
  float A = uRes.x / uRes.y;
  vec2 par = uParallax * uIntensity;
  float bp = beatPulse(3.0);
  vec3 c = mix(vec3(0.008, 0.006, 0.025), vec3(0.03, 0.015, 0.07), uv.y);

  // nebula band (diagonal), domain warped
  vec2 np = p * 1.25 + par * 0.025 + vec2(uTime * 0.004, 0.0);
  vec2 w = vec2(fbm2(np * 0.9 + vec2(0.0, uTime * 0.01)), fbm2(np * 0.9 + vec2(5.2, 1.3)));
  float n = fbmN(np + w * 1.7);
  float band = exp(-pow((p.y - 0.52 - (p.x - A * 0.5) * 0.28) / 0.34, 2.0));
  float dens = smoothstep(0.32, 0.85, n) * (0.25 + 0.75 * band);
  float hueN = fbm2(np * 0.6 + 9.0);
  vec3 nc = mix(vec3(0.38, 0.12, 0.62), tintA(vec3(0.95, 0.25, 0.6), 0.6), smoothstep(0.35, 0.65, hueN));
  nc = mix(nc, vec3(0.12, 0.65, 0.75), smoothstep(0.6, 0.85, w.x) * 0.7);
  float dust = smoothstep(0.55, 0.75, 1.0 - abs(noise(np * 2.4 + w * 2.0) * 2.0 - 1.0));
  c += nc * dens * dens * 1.5 * (1.0 - 0.6 * dust);
  c += nc * 0.16 * band * smoothstep(0.2, 0.6, n);
  c += tintA(vec3(0.2, 0.08, 0.35), 0.35) * 0.18 * smoothstep(0.3, 0.7, fbm2(np * 0.5 + 21.0));

  // stars (3 depths)
  vec2 drift = vec2(uTime * 0.0025, 0.0);
  c += starLayer(p + par * 0.004 + drift, 0.018, 0.55, 0.0) * 0.55;
#if Q >= 1
  c += starLayer(p + par * 0.014 + drift * 2.5, 0.042, 0.42, 0.0) * 0.8;
#endif
  c += starLayer(p + par * 0.035 + drift * 6.0, 0.095, 0.3, Q >= 2 ? 1.0 : 0.0);

  // galaxy core (spiral)
  vec2 gc = vec2(A * 0.70, 0.68) + par * 0.012;
  vec2 gq = rot2(0.5) * (p - gc);
  gq.y /= 0.42;
  float gr = length(gq);
  float ga = atan(gq.y, gq.x);
  float arms = 0.5 + 0.5 * cos(2.0 * ga - log(gr + 1e-3) * 5.5 + uTime * 0.04);
  float gb = exp(-gr * 26.0) * 1.2 + arms * exp(-gr * 9.0) * 0.45 * (0.6 + 0.4 * noise(gq * 40.0));
  gb *= 1.0 + 0.3 * bp;
  c += mix(vec3(0.55, 0.45, 1.0), vec3(1.0, 0.9, 0.8), exp(-gr * 18.0)) * gb * 0.8;

  // ringed gas giant (lower left)
  vec2 pc = vec2(A * 0.12, 0.06) + par * 0.05;
  float R = 0.33;
  vec2 q = p - pc;
  float d = length(q);
  vec2 rq = rot2(-0.32) * q;
  float rr = length(rq / vec2(1.0, 0.24)) / R;
  float ringD = smoothstep(1.32, 1.36, rr) * smoothstep(2.05, 1.98, rr) * (0.55 + 0.45 * noise1(rr * 42.0)) * (1.0 - 0.6 * smoothstep(1.62, 1.66, rr) * smoothstep(1.72, 1.68, rr));
  vec3 ringC = mix(vec3(0.95, 0.82, 0.7), vec3(0.65, 0.75, 1.0), smoothstep(1.4, 2.0, rr));
  bool behind = rq.y > 0.0;
  if (behind) c = mix(c, ringC * 0.72, ringD * 0.8);
  vec3 L = normalize(vec3(0.75, 0.55, 0.38));
  float pm = aa(d - R, px() * 1.5);
  if (d < R + 0.2) {
    float atm = glow(max(d - R, 0.0), 0.012);
    vec3 nrm2 = normalize(vec3(q, 0.0));
    float lit = max(dot(nrm2, L), 0.0);
    c += vec3(0.3, 0.8, 1.0) * atm * (0.15 + 0.7 * lit);
  }
  if (pm > 0.0) {
    vec2 sq = q / R;
    vec3 nrm = vec3(sq, sqrt(max(1.0 - dot(sq, sq), 0.0)));
    float diff = max(dot(nrm, L), 0.0);
    float lat = (rot2(-0.32) * sq).y;
    float bnd = bands(lat * 7.0 + noise(sq * 3.0 + uTime * 0.01) * 0.8);
    vec3 surf = mix(vec3(0.10, 0.22, 0.42), vec3(0.45, 0.75, 0.85), bnd);
    surf = mix(surf, vec3(0.75, 0.55, 0.75), smoothstep(0.62, 0.8, bnd) * 0.5);
    float fres = pow(1.0 - nrm.z, 3.0);
    vec3 pcol = surf * (0.04 + 0.96 * diff) + vec3(0.35, 0.85, 1.0) * fres * (0.2 + 0.9 * diff) + vec3(0.6, 0.2, 0.7) * fres * 0.15;
    c = mix(c, pcol, pm);
  }
  if (!behind) c = mix(c, ringC * 0.72, ringD * 0.8);

  // shooting stars
  for (int i = 0; i < 3; i++) {
#if Q == 0
    if (i > 0) break;
#endif
    float fi = float(i);
    float P = 5.5 + fi * 3.1;
    float tt = uTime + fi * 2.7;
    float k = floor(tt / P);
    float lt = tt - k * P;
    if (lt < 1.1) {
      vec2 h = hash22(vec2(k, fi));
      vec2 s = vec2(A * (0.25 + 0.7 * h.x), 0.62 + 0.33 * h.y);
      vec2 dir = normalize(vec2(-0.85 - 0.4 * h.y, -0.42));
      vec2 head = s + dir * lt * 0.75;
      float sd = sdSegment(p, head, head - dir * 0.2);
      float along = clamp(dot(p - head, -dir) / 0.2, 0.0, 1.0);
      float fade = (1.0 - along) * smoothstep(1.1, 0.7, lt) * smoothstep(0.0, 0.08, lt);
      c += vec3(0.85, 0.92, 1.0) * fade * (aa(sd - px() * 0.6, px() * 1.5) + 0.35 * glow(sd, 0.003));
    }
  }
  return c * (1.0 + uFlash * 0.35);
}
`;
