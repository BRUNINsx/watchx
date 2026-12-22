/** Note colour schemes (PlayVisualOptions.colors) and scene fallbacks for the UI. */
import type { NoteColorScheme, Settings } from "../../contracts";
import type { NoteType } from "../../core/types";

export const NOTE_TYPES: readonly NoteType[] = ["tap", "alt", "small", "big", "hold"];

export const SCHEMES: Record<Exclude<NoteColorScheme, "custom">, Record<NoteType, string>> = {
  luminote: { tap: "#3CF2FF", alt: "#FF4FA3", small: "#EAF6FF", big: "#FFC46B", hold: "#8B6CFF" },
  sakura: { tap: "#FF7EB9", alt: "#B48CFF", small: "#FFE6F2", big: "#FFC46B", hold: "#FF9BCF" },
  cyber: { tap: "#2BF6FF", alt: "#FFE45C", small: "#E6FFFF", big: "#FF3D8B", hold: "#4D7DFF" },
  mono: { tap: "#F2F4FF", alt: "#BAC3DC", small: "#FFFFFF", big: "#FFE6A8", hold: "#D3D9EC" },
  // Okabe–Ito palette (safe for the common forms of colour blindness)
  colorblind: { tap: "#56B4E9", alt: "#E69F00", small: "#F0E442", big: "#CC79A7", hold: "#009E73" },
};

export function noteColors(s: Readonly<Settings>, scheme: NoteColorScheme = s.visuals.colorScheme): Record<NoteType, string> {
  if (scheme === "custom") return { ...s.visuals.customColors };
  return { ...SCHEMES[scheme] };
}

/** Scene ids known by the design (used when the renderer does not list scenes yet). */
export const FALLBACK_SCENES = [
  { id: "aurora-peaks", palette: { sky: "#0E1634", glow: "#7CFFC4", accent: "#9B7BFF" } },
  { id: "neon-city", palette: { sky: "#140A2A", glow: "#FF4FA3", accent: "#3CF2FF" } },
  { id: "cyber-grid", palette: { sky: "#050B1E", glow: "#2BF6FF", accent: "#FFE45C" } },
  { id: "cosmos", palette: { sky: "#07051A", glow: "#9B7BFF", accent: "#FFC46B" } },
  { id: "world-tour", palette: { sky: "#1B1440", glow: "#FF9A6B", accent: "#F0245A" } },
  { id: "fuji-dawn", palette: { sky: "#2B1D4F", glow: "#FFB38A", accent: "#FF7EB9" } },
  { id: "sahara-dusk", palette: { sky: "#3A1C3F", glow: "#FF9A4A", accent: "#FFD27A" } },
  { id: "aurora-fjord", palette: { sky: "#06122A", glow: "#3CFFB0", accent: "#8E7BFF" } },
  { id: "rio-bay", palette: { sky: "#0C1338", glow: "#FFC46B", accent: "#3CD6E6" } },
  { id: "alpine-lake", palette: { sky: "#16234F", glow: "#FF9FB8", accent: "#7FD4FF" } },
  { id: "aegean-coast", palette: { sky: "#3B2457", glow: "#FFAA6B", accent: "#3C8CFF" } },
  { id: "savanna-sunset", palette: { sky: "#3A1530", glow: "#FF7A3C", accent: "#FFC46B" } },
  { id: "amazon-mist", palette: { sky: "#0E2A2C", glow: "#B8F28A", accent: "#3CF2C0" } },
] as const;

/** The menu background: the world tour of landscapes. */
export const WORLD_TOUR = "world-tour";
export const MENU_SCENE = WORLD_TOUR;
/** Classic scene used only by a renderer that does not list "world-tour" (fallback renderer). */
export const CLASSIC_MENU_SCENE = "aurora-peaks";

export function menuScene(renderer: { scenes?: readonly { id: string }[] }): string {
  const list = renderer.scenes;
  return !list?.length || list.some((s) => s.id === WORLD_TOUR) ? WORLD_TOUR : CLASSIC_MENU_SCENE;
}

/** "Monte Fuji ao amanhecer — Japão" → { place, region }. */
export function splitCaption(c: string | null | undefined): { place: string; region: string } | null {
  if (!c) return null;
  const i = c.lastIndexOf(" — ");
  return i > 0 ? { place: c.slice(0, i).trim(), region: c.slice(i + 3).trim() } : { place: c.trim(), region: "" };
}
