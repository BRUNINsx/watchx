/** Immediate UI feedback: sound + optional haptics. Configured once by createScreens(ctx). */
import type { AppContext, SfxName } from "../../contracts";

let ctxRef: AppContext | null = null;

export function initFeedback(ctx: AppContext): void {
  ctxRef = ctx;
}

export type FeedbackKind = "tap" | "select" | "confirm" | "back" | "swipe" | "none";

const SFX: Record<Exclude<FeedbackKind, "none">, SfxName> = {
  tap: "ui-tap",
  select: "ui-select",
  confirm: "ui-confirm",
  back: "ui-back",
  swipe: "ui-swipe",
};

export function sfx(name: SfxName, volume?: number): void {
  try {
    ctxRef?.audio.playSfx(name, volume !== undefined ? { volume } : undefined);
  } catch {
    /* audio not ready (locked context) — feedback is best effort */
  }
}

export function haptic(ms = 8, scale = 1): void {
  if (!ctxRef) return;
  const s = ctxRef.settings.get().haptics;
  if (!s.enabled || s.intensity <= 0) return;
  try {
    ctxRef.platform.vibrate(ms, Math.min(1, s.intensity * scale));
  } catch {
    /* ignore */
  }
}

export function feedback(kind: FeedbackKind = "tap"): void {
  if (kind === "none") return;
  sfx(SFX[kind]);
  haptic(kind === "confirm" ? 12 : 8);
}
