/**
 * GLSL shared by every scene: uniforms, hashes, value noise, fbm and helpers.
 * Each scene fragment shader is `sceneHeader(q) + body`, where body defines
 * `vec3 scene(vec2 p, vec2 uv)` (p: aspect space, x 0..aspect, y 0..1, y up).
 * Quality `Q` (0 low .. 3 ultra) is a compile-time constant so loops unroll.
 */
import { GLSL_HEADER } from "../gl";

export function sceneHeader(quality: number): string {
  return `${GLSL_HEADER}
#define Q ${quality}
in vec2 vUv;
out vec4 outColor;
uniform vec2 uRes;
uniform float uTime;
uniform float uBeat;
uniform float uBpm;
uniform float uEnergy;
uniform float uIntensity;
uniform vec2 uParallax;
uniform float uFlash;
uniform float uAlpha;
/** UI accent colour (0..1 linear-ish sRGB), smoothed by the renderer. */
uniform vec3 uAccent;
/** Camera: zoom (>= 1 zooms in), uv offset x, uv offset y (world-tour drift; (1,0,0) otherwise). */
uniform vec3 uCam;

const float PI = 3.14159265;
const float TAU = 6.2831853;

float hash11(float p) { p = fract(p * 0.1031); p *= p + 33.33; p *= p + p; return fract(p); }
float hash12(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
vec2 hash22(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.xx + p3.yz) * p3.zy); }
vec3 hash32(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); p3 += dot(p3, p3.yxz + 33.33); return fract((p3.xxy + p3.yzz) * p3.zyx); }

float noise1(float x) { float i = floor(x); float f = fract(x); float u = f * f * (3.0 - 2.0 * f); return mix(hash11(i), hash11(i + 1.0), u); }
float noise(vec2 p) {
  vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
  float a = hash12(i), b = hash12(i + vec2(1.0, 0.0)), c = hash12(i + vec2(0.0, 1.0)), d = hash12(i + vec2(1.0, 1.0));
  return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}
const mat2 ROT = mat2(0.8, 0.6, -0.6, 0.8);
#define FBM_FN(NAME, OCT) float NAME(vec2 p) { float s = 0.0, a = 0.5; for (int i = 0; i < OCT; i++) { s += a * noise(p); p = ROT * p * 2.03 + 17.1; a *= 0.5; } return s; }
#define FBM1_FN(NAME, OCT) float NAME(float x) { float s = 0.0, a = 0.5; for (int i = 0; i < OCT; i++) { s += a * noise1(x); x = x * 2.07 + 13.7; a *= 0.5; } return s; }

/** 0..1 pulse right after each beat (0 when no music). */
float beatPulse(float sharp) { return uBpm > 0.0 ? exp(-fract(uBeat) * sharp) * uIntensity : 0.0; }
/** Pixel size in aspect space. */
float px() { return 1.0 / (uRes.y * uCam.x); }
float aa(float d, float w) { return clamp(0.5 - d / w, 0.0, 1.0); }
float sdBox(vec2 p, vec2 b) { vec2 d = abs(p) - b; return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0); }
float sdSegment(vec2 p, vec2 a, vec2 b) { vec2 pa = p - a, ba = b - a; float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0); return length(pa - ba * h); }
/** Soft additive glow around a point: radius r, falloff k. */
float glow(float d, float r) { return r * r / (d * d + r * r); }
const vec3 LUMA = vec3(0.299, 0.587, 0.114);
/** Accent re-scaled to the luminance of c (keeps brightness, swaps hue/saturation). */
vec3 accentAt(vec3 c) { float la = max(dot(uAccent, LUMA), 0.06); return uAccent * (dot(c, LUMA) / la); }
/** Tints c toward the accent by k (0..1) at constant luminance. */
vec3 tintA(vec3 c, float k) { return mix(c, accentAt(c), k); }
/** Accent with a minimum brightness (usable as a light colour even for dark accents). */
vec3 accentLight() { float m = max(max(uAccent.r, uAccent.g), uAccent.b); return uAccent / max(m, 0.2); }
vec3 dither(vec3 c) { return c + (hash12(gl_FragCoord.xy + fract(uTime * 7.31) * 113.0) - 0.5) / 255.0; }
/** Sparse twinkling stars on a grid of cell size cs. */
float stars(vec2 p, float cs, float density, float t) {
  vec2 c = floor(p / cs);
  vec2 h = hash22(c);
  if (h.x > density) return 0.0;
  vec2 sp = (c + 0.2 + 0.6 * hash22(c + 7.7)) * cs;
  float d = length(p - sp) / cs;
  float tw = 0.6 + 0.4 * sin(t * (1.5 + 3.0 * h.y) + h.x * 40.0);
  float b = (0.25 + 0.75 * h.y * h.y);
  return b * tw * (smoothstep(0.08, 0.0, d) + 0.25 * glow(d, 0.03));
}
`;
}

/** Shared main(): camera (zoom/drift), aspect-space coordinates, scene(), crossfade alpha, dithering. */
export const SCENE_MAIN = `
void main() {
  float aspect = uRes.x / uRes.y;
  const vec2 CAM_PIVOT = vec2(0.5, 0.4);
  vec2 uv = (vUv - CAM_PIVOT) / uCam.x + CAM_PIVOT + uCam.yz;
  vec2 p = vec2(uv.x * aspect, uv.y);
  vec3 col = scene(p, uv);
  col = dither(max(col, 0.0));
  outColor = vec4(col, uAlpha);
}
`;
