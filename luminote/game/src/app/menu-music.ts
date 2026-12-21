/**
 * Menu music director (Agent 4). The app — not the screens — starts and stops
 * the menu loop, based on the current screen, the "menuMusic" setting and
 * whether audio has been unlocked by a user gesture.
 *
 * Screens should NOT call audio.playMenuMusic/stopMenuMusic; use
 * audio.setMenuDuck() for previews (library) instead.
 */

import type { AudioEngine, ScreenId, SettingsStore } from "@/contracts";
import type { HttpSongLibrary } from "./library";

/** Screens with their own audio (no menu loop there). */
const SILENT: ReadonlySet<ScreenId> = new Set<ScreenId>(["boot", "play", "editor"]);

export class MenuMusicDirector {
  private playing = false;
  private unlocked = false;
  private screen: ScreenId | null = null;
  private suspended = false;

  constructor(
    private readonly audio: AudioEngine,
    private readonly library: HttpSongLibrary,
    private readonly settings: SettingsStore,
  ) {}

  get isPlaying(): boolean {
    return this.playing;
  }

  setUnlocked(): void {
    this.unlocked = true;
    this.sync();
  }

  setScreen(id: ScreenId | null): void {
    this.screen = id;
    this.sync();
  }

  /** Temporarily silence (e.g. calibration, editor previews) without changing settings. */
  setSuspended(on: boolean): void {
    this.suspended = on;
    this.sync();
  }

  sync(): void {
    const info = this.library.menuMusic();
    const want =
      this.unlocked &&
      !this.suspended &&
      !!info &&
      this.settings.get().audio.menuMusic &&
      this.screen !== null &&
      !SILENT.has(this.screen);
    if (want && !this.playing && info) {
      this.playing = true;
      this.audio
        .playMenuMusic(info.url, { bpm: info.bpm, offsetMs: info.offsetMs, loopStartMs: info.loopStartMs, loopEndMs: info.loopEndMs })
        .catch((err: unknown) => {
          console.warn("[luminote] música do menu falhou", err);
          this.playing = false;
        });
    } else if (!want && this.playing) {
      this.playing = false;
      this.audio.stopMenuMusic(this.screen === "play" ? 450 : 700);
    }
  }
}
