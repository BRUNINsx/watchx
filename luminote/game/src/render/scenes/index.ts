/**
 * Scene catalogue: SceneDef metadata (pt-BR) + fragment shader sources.
 * "custom" (user image) is not listed in SCENE_DEFS; use setScene("custom", { customImageUrl }).
 * "world-tour" is listed but has no shader: the renderer draws TOUR_IDS in turn.
 */
import type { QualityLevel, SceneDef } from "../../contracts";
import { SCENE_MAIN, sceneHeader } from "./common";
import { NEON_CITY } from "./neon-city";
import { CYBER_GRID } from "./cyber-grid";
import { COSMOS } from "./cosmos";
import { AURORA_PEAKS } from "./aurora-peaks";
import { LAND } from "./land-common";
import { FUJI_DAWN } from "./fuji-dawn";
import { SAHARA_DUSK } from "./sahara-dusk";
import { AURORA_FJORD } from "./aurora-fjord";
import { RIO_BAY } from "./rio-bay";
import { ALPINE_LAKE } from "./alpine-lake";
import { AEGEAN_COAST } from "./aegean-coast";
import { SAVANNA_SUNSET } from "./savanna-sunset";
import { AMAZON_MIST } from "./amazon-mist";
import { TOUR_IDS } from "./world-tour";

export { TOUR_IDS, tourState, type TourState } from "./world-tour";

/** Virtual scene: the renderer cycles through TOUR_IDS (menu theme). */
export const WORLD_TOUR = "world-tour";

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
  {
    id: "world-tour",
    name: "Volta ao Mundo",
    description: "O tema do menu: uma viagem lenta entre paisagens do mundo inteiro, com transições de cinema. A cor de destaque tinge o céu e as luzes.",
    palette: { sky: "#1B1440", glow: "#FF9A6B", accent: "#F0245A" },
  },
  {
    id: "fuji-dawn",
    name: "Monte Fuji ao Amanhecer",
    caption: "Monte Fuji ao amanhecer — Japão",
    description: "Um vulcão nevado refletido num lago calmo ao nascer do sol, pinheiros, névoa e pétalas de cerejeira no vento.",
    palette: { sky: "#2B1D4F", glow: "#FFB38A", accent: "#FF7EB9" },
  },
  {
    id: "sahara-dusk",
    name: "Dunas do Saara",
    caption: "Dunas do Saara ao entardecer — Marrocos",
    description: "Dunas douradas a perder de vista, um sol enorme se pondo, uma caravana no horizonte e areia levada pelo vento.",
    palette: { sky: "#3A1C3F", glow: "#FF9A4A", accent: "#FFD27A" },
  },
  {
    id: "aurora-fjord",
    name: "Fiorde da Aurora",
    caption: "Aurora boreal num fiorde — Islândia",
    description: "Paredões nevados, um fiorde espelhado, uma cabana com a janela acesa e a aurora dançando no céu estrelado.",
    palette: { sky: "#06122A", glow: "#3CFFB0", accent: "#8E7BFF" },
  },
  {
    id: "rio-bay",
    name: "Baía Tropical",
    caption: "Baía tropical à noite — Rio de Janeiro, Brasil",
    description: "Morros de pedra sobre o mar, as luzes da cidade na orla, o bondinho no alto, palmeiras e a lua brilhando na água.",
    palette: { sky: "#0C1338", glow: "#FFC46B", accent: "#3CD6E6" },
  },
  {
    id: "alpine-lake",
    name: "Lago Alpino",
    caption: "Lago alpino na hora azul — Suíça",
    description: "Picos com o último brilho rosado do dia, um lago perfeitamente espelhado, pinheirais e um chalé de luzes acesas.",
    palette: { sky: "#16234F", glow: "#FF9FB8", accent: "#7FD4FF" },
  },
  {
    id: "aegean-coast",
    name: "Costa do Egeu",
    caption: "Costa do Egeu ao pôr do sol — Grécia",
    description: "Casinhas brancas e cúpulas azuis na encosta, o mar profundo cintilando e o sol mergulhando entre as ilhas.",
    palette: { sky: "#3B2457", glow: "#FFAA6B", accent: "#3C8CFF" },
  },
  {
    id: "savanna-sunset",
    name: "Savana ao Pôr do Sol",
    caption: "Savana ao pôr do sol — Quênia",
    description: "Um sol gigante sobre a planície, acácias em silhueta, girafas e elefantes ao longe e um bando de pássaros no céu.",
    palette: { sky: "#3A1530", glow: "#FF7A3C", accent: "#FFC46B" },
  },
  {
    id: "amazon-mist",
    name: "Névoa Amazônica",
    caption: "Floresta Amazônica na névoa da manhã — Brasil",
    description: "Camadas de floresta tropical na névoa, raios de sol, um rio sinuoso, folhas gigantes e vaga-lumes flutuando.",
    palette: { sky: "#0E2A2C", glow: "#B8F28A", accent: "#3CF2C0" },
  },
];

/** pt-BR caption ("Lugar — País") for landscape scenes, null for the others. */
export function sceneCaption(id: string): string | null {
  for (const d of SCENE_DEFS) if (d.id === id) return d.caption ?? null;
  return null;
}

const BODIES: Record<string, string> = {
  "neon-city": NEON_CITY,
  "cyber-grid": CYBER_GRID,
  cosmos: COSMOS,
  "aurora-peaks": AURORA_PEAKS,
  "fuji-dawn": LAND + FUJI_DAWN,
  "sahara-dusk": LAND + SAHARA_DUSK,
  "aurora-fjord": LAND + AURORA_FJORD,
  "rio-bay": LAND + RIO_BAY,
  "alpine-lake": LAND + ALPINE_LAKE,
  "aegean-coast": LAND + AEGEAN_COAST,
  "savanna-sunset": LAND + SAVANNA_SUNSET,
  "amazon-mist": LAND + AMAZON_MIST,
};

// every tour stop must be a real scene
for (const id of TOUR_IDS) if (!(id in BODIES)) throw new Error(`world-tour: cena ausente ${id}`);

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
    c = mix(c, accentAt(c), 0.07);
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
  return id === "custom" || id === WORLD_TOUR || id in BODIES;
}

export function sceneFragment(id: string, quality: number): string {
  const body = id === "custom" ? CUSTOM : BODIES[id] ?? BODIES["aurora-peaks"];
  return sceneHeader(quality) + body + SCENE_MAIN;
}
