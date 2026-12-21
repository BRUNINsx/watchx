/** Menu music control shared by screens (title, home, library, settings, play). */
import type { AppContext } from "../../contracts";
import type { CatalogManifest } from "../../core/types";

interface MenuTrack {
  url: string;
  bpm: number;
  offsetMs: number;
  loopStartMs?: number;
  loopEndMs?: number;
}

let trackP: Promise<MenuTrack | null> | null = null;
let playing = false;
let wanted = false;

function songsBase(): string {
  return new URL("songs/", new URL(import.meta.env.BASE_URL || "./", document.baseURI)).href;
}

/** Menu track from the library (if it exposes menuMusic()) or songs/index.json. */
function menuTrack(ctx: AppContext): Promise<MenuTrack | null> {
  if (!trackP) {
    trackP = (async (): Promise<MenuTrack | null> => {
      try {
        await ctx.library.load();
        const lib = ctx.library as unknown as { menuMusic?: () => MenuTrack | undefined };
        const fromLib = typeof lib.menuMusic === "function" ? lib.menuMusic() : undefined;
        if (fromLib) return fromLib;
        const base = songsBase();
        const res = await fetch(new URL("index.json", base).href);
        if (!res.ok) return null;
        const m = (await res.json()) as CatalogManifest;
        if (!m.menuMusic?.file) return null;
        return {
          url: new URL(m.menuMusic.file, base).href,
          bpm: m.menuMusic.bpm,
          offsetMs: m.menuMusic.offsetMs,
          loopStartMs: m.menuMusic.loopStartMs,
          loopEndMs: m.menuMusic.loopEndMs,
        };
      } catch {
        return null;
      }
    })();
    void trackP.then((t) => {
      if (!t) trackP = null; // allow a retry later
    });
  }
  return trackP;
}

export function isMenuMusicPlaying(): boolean {
  return playing;
}

/** Start (or un-duck) the menu loop when the setting allows it. Safe to call often. */
export async function ensureMenuMusic(ctx: AppContext): Promise<void> {
  if (!ctx.settings.get().audio.menuMusic) {
    stopMenuMusic(ctx);
    return;
  }
  wanted = true;
  try {
    ctx.audio.setMenuDuck(0);
  } catch {
    /* ignore */
  }
  if (playing) return;
  const t = await menuTrack(ctx);
  if (!t || !wanted || playing) return;
  playing = true;
  try {
    await ctx.audio.playMenuMusic(t.url, { bpm: t.bpm, offsetMs: t.offsetMs, loopStartMs: t.loopStartMs, loopEndMs: t.loopEndMs });
  } catch (err) {
    playing = false;
    console.warn("[ui] música do menu indisponível", err);
  }
}

export function stopMenuMusic(ctx: AppContext, fadeMs = 600): void {
  wanted = false;
  if (!playing) return;
  playing = false;
  try {
    ctx.audio.stopMenuMusic(fadeMs);
  } catch {
    /* ignore */
  }
}
