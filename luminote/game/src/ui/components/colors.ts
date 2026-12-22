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
] as const;

/** Classic menu scene (fallback while the renderer has no "world-tour"). */
export const MENU_SCENE = "aurora-peaks";
export const WORLD_TOUR = "world-tour";

/** The menu background: the world tour of landscapes when the renderer has it. */
export function menuScene(renderer: { scenes?: readonly { id: string }[] }): string {
  return renderer.scenes?.some((s) => s.id === WORLD_TOUR) ? WORLD_TOUR : MENU_SCENE;
}

/** "Monte Fuji ao amanhecer — Japão" → { place, region }. */
export function splitCaption(c: string | null | undefined): { place: string; region: string } | null {
  if (!c) return null;
  const i = c.lastIndexOf(" — ");
  return i > 0 ? { place: c.slice(0, i).trim(), region: c.slice(i + 3).trim() } : { place: c.trim(), region: "" };
}
