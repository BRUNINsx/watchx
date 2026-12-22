/**
 * Loader for the idol/DJ character (src/ui/character, Character agent). The
 * module is picked up with import.meta.glob, so the menus build and run even
 * while it does not exist yet; the stage then simply stays empty.
 * Contract (docs/WAVE3.md): createIdol(opts?: { size?: "home" | "title" }): IdolHandle.
 */
import { currentAccent, onAccent } from "./accent";

export type IdolReaction = "hover" | "select" | "back" | "celebrate";

export interface IdolHandle {
  el: HTMLElement;
  setBeat(beatPhase01: number, bpm: number): void;
  react(kind: IdolReaction): void;
  setAccent(hex: string): void;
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
    const idol = make({ size });
    idol.setAccent(currentAccent());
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
