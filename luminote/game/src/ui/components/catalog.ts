/**
 * Menu music helpers. The app shell (src/app/menu-music.ts) owns the menu loop:
 * screens never call playMenuMusic/stopMenuMusic. The UI only un-ducks it,
 * asks whether it is playing, and suspends it during calibration.
 */
import type { AppContext } from "../../contracts";

interface MenuDirector {
  readonly isPlaying: boolean;
  setSuspended(on: boolean): void;
}

function director(): MenuDirector | undefined {
  const w = window as unknown as { __luminote?: { menuMusic?: MenuDirector } };
  return w.__luminote?.menuMusic;
}

/** Make sure the menu loop is audible (un-duck after a preview). */
export function ensureMenuMusic(ctx: AppContext): void {
  try {
    ctx.audio.setMenuDuck(0);
  } catch {
    /* ignore */
  }
}

export function isMenuMusicPlaying(ctx: AppContext): boolean {
  const d = director();
  if (d) return d.isPlaying;
  try {
    return ctx.audio.menuBeat() !== null;
  } catch {
    return false;
  }
}

/** Temporarily silence the menu loop (calibration) without touching settings. */
export function suspendMenuMusic(on: boolean): void {
  director()?.setSuspended(on);
}
