/**
 * Applies UI-related settings to <html>: theme (data-theme), high contrast,
 * large text, reduced motion/flashing, low-effects mode and the --motion
 * variable. Idempotent; only writes what changed.
 */
import type { Settings } from "../../contracts";
import { setMotionPrefs } from "./motion";

let last = "";

export function applyUiSettings(s: Readonly<Settings>): void {
  const lowfx = s.performance.mode === "battery" || s.performance.quality === "low" || s.performance.reduceEffects;
  const motion = s.accessibility.reduceMotion ? 0 : s.visuals.animationIntensity;
  const key = [
    s.visuals.uiTheme,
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
  root.dataset.theme = s.visuals.uiTheme;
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
