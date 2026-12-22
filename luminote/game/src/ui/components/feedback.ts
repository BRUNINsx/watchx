/** Immediate UI feedback: sound + optional haptics. Configured once by createScreens(ctx). */
import type { AppContext, SfxName } from "../../contracts";

let ctxRef: AppContext | null = null;

export function initFeedback(ctx: AppContext): void {
  ctxRef = ctx;
}

export type FeedbackKind = "tap" | "select" | "confirm" | "back" | "swipe" | "start" | "open" | "close" | "error" | "toggleOn" | "toggleOff" | "none";

const SFX: Record<Exclude<FeedbackKind, "none">, SfxName> = {
  tap: "ui-tap",
  select: "ui-select",
  confirm: "ui-confirm",
  back: "ui-back",
  swipe: "ui-swipe",
  start: "ui-start",
  open: "ui-open",
  close: "ui-close",
  error: "ui-error",
  toggleOn: "ui-toggle-on",
  toggleOff: "ui-toggle-off",
};

let lastHover = 0;
let lastTick = 0;

/**
 * Hover / focus move (docs/SFX.md "ui-hover"). Mouse and keyboard only — touch screens
 * have no hover — and at most one every 80 ms so sweeping across a list stays gentle.
 */
export function hoverSound(e?: { pointerType?: string }): void {
  if (e?.pointerType && e.pointerType !== "mouse") return;
  const now = performance.now();
  if (now - lastHover < 80) return;
  lastHover = now;
  sfx("ui-hover");
}

/** Slider step / detent ("ui-tick"), rate-limited so a fast drag is a soft ratchet, not a buzz. */
export function tickSound(): void {
  const now = performance.now();
  if (now - lastTick < 55) return;
  lastTick = now;
  sfx("ui-tick");
}

export function sfx(name: SfxName, volume?: number): void {
  try {
    ctxRef?.audio.playSfx(name, volume !== undefined ? { volume } : undefined);
  } catch {
    /* audio not ready (locked context) — feedback is best effort */
  }
}

/**
 * Haptic tick. `platform.vibrate` already honours settings.haptics (enabled and
 * intensity), so only the relative strength (0..1) is passed here.
 */
export function haptic(ms = 8, strength = 0.5): void {
  if (!ctxRef) return;
  if (!ctxRef.settings.get().haptics.enabled) return;
  try {
    ctxRef.platform.vibrate(ms, Math.min(1, strength));
  } catch {
    /* ignore */
  }
}

export function feedback(kind: FeedbackKind = "tap"): void {
  if (kind === "none") return;
  sfx(SFX[kind]);
  if (kind === "error") haptic(18, 0.5);
  else haptic(kind === "confirm" || kind === "start" ? 12 : 8, kind === "confirm" || kind === "start" ? 0.6 : 0.4);
}
