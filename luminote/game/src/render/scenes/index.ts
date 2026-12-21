/**
 * Scene catalogue: SceneDef metadata (pt-BR) + fragment shader sources.
 * "custom" (user image) is not listed in SCENE_DEFS; use setScene("custom", { customImageUrl }).
 */
import type { QualityLevel, SceneDef } from "../../contracts";
import { SCENE_MAIN, sceneHeader } from "./common";
import { NEON_CITY } from "./neon-city";
import { CYBER_GRID } from "./cyber-grid";
import { COSMOS } from "./cosmos";
import { AURORA_PEAKS } from "./aurora-peaks";

export const SCENE_DEFS: readonly SceneDef[] = [
  {
    id: "neon-city",
    name: "Cidade Neon",
    description: "Uma cidade japonesa à noite: letreiros de neon, lanternas de papel, pétalas de sakura e ruas molhadas refletindo as luzes.",
    palette: { sky: "#1A0F3D", glow: "#FF4FA3", accent: "#3CF2FF" },
  },
  {
    id: "cyber-grid",
    name: "Grade Cibernética",
    description: "Horizonte futurista: grade de luz infinita, megaestruturas, rastros luminosos e um núcleo que pulsa na batida.",
    palette: { sky: "#0B0624", glow: "#3CF2FF", accent: "#FF4FA3" },
  },
  {
    id: "cosmos",
    name: "Cosmos",
    description: "Espaço profundo: nebulosas, campos de estrelas em camadas, um planeta com anéis e estrelas cadentes.",
    palette: { sky: "#070414", glow: "#B46CFF", accent: "#3CD6E6" },
  },
  {
    id: "aurora-peaks",
    name: "Picos da Aurora",
    description: "Montanhas nevadas sob a aurora boreal, céu estrelado e um lago que reflete as luzes do céu.",
    palette: { sky: "#08142B", glow: "#3CFFB0", accent: "#B46CFF" },
  },
];

const BODIES: Record<string, string> = {
  "neon-city": NEON_CITY,
  "cyber-grid": CYBER_GRID,
  cosmos: COSMOS,
  "aurora-peaks": AURORA_PEAKS,
};

/** User image background: cover fit, slow drift + parallax, soft blur (mip bias), grade, vignette. */
const CUSTOM = /* glsl */ `
uniform sampler2D uTex;
uniform vec2 uTexSize;
uniform float uHasTex;
vec3 scene(vec2 p, vec2 uv) {
  vec2 par = uParallax * uIntensity;
  vec3 c;
  if (uHasTex > 0.5) {
    float sa = uRes.x / uRes.y;
    float ta = uTexSize.x / max(uTexSize.y, 1.0);
    vec2 s = sa > ta ? vec2(1.0, ta / sa) : vec2(sa / ta, 1.0);
    s /= 1.12;
    vec2 drift = vec2(sin(uTime * 0.045), cos(uTime * 0.033)) * 0.018 * uIntensity + par * 0.025;
    vec2 tuv = (uv - 0.5) * s + 0.5 + drift;
    c = texture(uTex, tuv, 1.6).rgb;
    float l = dot(c, vec3(0.299, 0.587, 0.114));
    c = mix(c, vec3(l) * vec3(0.85, 0.82, 1.08), 0.18);
    c *= 1.0 + 0.12 * beatPulse(5.0);
  } else {
    c = mix(vec3(0.16, 0.08, 0.30), vec3(0.03, 0.02, 0.09), uv.y);
  }
  vec2 v = uv - 0.5;
  c *= 1.0 - 0.55 * dot(v, v) * 1.6;
  return c * (1.0 + uFlash * 0.35);
}
`;

export const QUALITY_INDEX: Record<QualityLevel, number> = { low: 0, medium: 1, high: 2, ultra: 3 };

export function hasScene(id: string): boolean {
  return id === "custom" || id in BODIES;
}

export function sceneFragment(id: string, quality: number): string {
  const body = id === "custom" ? CUSTOM : BODIES[id] ?? BODIES["aurora-peaks"];
  return sceneHeader(quality) + body + SCENE_MAIN;
}
