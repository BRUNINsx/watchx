/**
 * Loader for the idol/DJ character (src/ui/character, Character agent). The
 * module is picked up with import.meta.glob, so the menus build and run even
 * while it does not exist yet; the stage then simply stays empty.
 * Contract (docs/WAVE3.md): createIdol(opts?: { size?: "home" | "title" }): IdolHandle.
 */
import { currentAccent, onAccent } from "./accent";

export type IdolReaction = "hover" | "select" | "back" | "celebrate";
export type IdolPose = "idle" | "ready" | "fever" | "miss" | "victory";

export interface IdolHandle {
  el: HTMLElement;
  setBeat(beatPhase01: number, bpm: number): void;
  react(kind: IdolReaction): void;
  setAccent(hex: string): void;
  /** Switch to a pose for `holdMs` (Beatrix keytar idol; no-op otherwise). */
  pose?(name: IdolPose, holdMs?: number): void;
  destroy(): void;
}

interface CharacterModule {
  createIdol?: (opts?: { size?: "home" | "title" }) => IdolHandle;
}

const mods = import.meta.glob<CharacterModule>("../character/index.ts", { eager: true });

export function idolAvailable(): boolean {
  return Object.values(mods).some((m) => typeof m.createIdol === "function");
}

/** Creates the idol already tinted with the current accent and following accent changes. */
export function createIdolSafe(size: "home" | "title"): IdolHandle | null {
  const make = Object.values(mods).find((m) => typeof m.createIdol === "function")?.createIdol;
  if (!make) return null;
  try {
    const idol = make({ size, accent: currentAccent() } as { size: "home" | "title" });
    idol.setAccent(currentAccent());
    // the menus place and size her (stage containers); drop the module's own anchoring
    for (const k of ["right", "left", "top", "bottom", "height", "width"] as const) idol.el.style[k] = "";
    // decorative: hair/effects may extend past the viewport edge on purpose (layout detectors skip it)
    idol.el.setAttribute("data-lm-ignore", "");
    const off = onAccent((hex) => {
      try {
        idol.setAccent(hex);
      } catch {
        /* ignore */
      }
    });
    return {
      el: idol.el,
      setBeat: (p, bpm) => idol.setBeat(p, bpm),
      react: (k) => idol.react(k),
      setAccent: (hex) => idol.setAccent(hex),
      pose: (name, ms) => idol.pose?.(name, ms),
      destroy: () => {
        off();
        idol.destroy();
      },
    };
  } catch (err) {
    console.warn("[ui] idol indisponível", err);
    return null;
  }
}
