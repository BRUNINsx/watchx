/**
 * Applies UI-related settings to <html>: accent palette (components/accent.ts), high contrast,
 * large text, reduced motion/flashing, low-effects mode and the --motion
 * variable. Idempotent; only writes what changed.
 */
import type { Settings } from "../../contracts";
import { applyAccent } from "./accent";
import { setMotionPrefs } from "./motion";

let last = "";

export function applyUiSettings(s: Readonly<Settings>): void {
  const lowfx = s.performance.mode === "battery" || s.performance.quality === "low" || s.performance.reduceEffects;
  const motion = s.accessibility.reduceMotion ? 0 : s.visuals.animationIntensity;
  applyAccent(s.visuals.accentColor, { instant: !last || s.accessibility.reduceMotion || motion <= 0.02 });
  const key = [
    s.accessibility.highContrast,
    s.accessibility.largeText,
    s.accessibility.reduceMotion,
    s.accessibility.reduceFlashing,
    lowfx,
    motion.toFixed(2),
  ].join("|");
  setMotionPrefs({
    intensity: s.visuals.animationIntensity,
    reduceMotion: s.accessibility.reduceMotion,
    reduceFlashing: s.accessibility.reduceFlashing,
  });
  if (key === last) return;
  last = key;
  const root = document.documentElement;
  root.dataset.theme = "nocturne"; // fixed theme (kept for old selectors/tests)
  // same class names the app shell applies (docs/NOTES.md), so the UI also works standalone
  root.classList.toggle("high-contrast", s.accessibility.highContrast);
  root.classList.toggle("large-text", s.accessibility.largeText);
  root.classList.toggle("reduce-motion", s.accessibility.reduceMotion);
  root.classList.toggle("reduce-flashing", s.accessibility.reduceFlashing);
  root.classList.toggle("reduce-effects", s.performance.reduceEffects);
  root.classList.toggle("lm-still", motion <= 0.02);
  root.classList.toggle("lm-lowfx", lowfx);
  root.style.setProperty("--motion", motion.toFixed(2));
}
