/** Home: main menu, alive while idle (beat-reactive accents, parallax, floating light). */
import type { LoadedSong } from "../../contracts";
import type { PlayResult } from "../../core/types";
import { diffBadge, rankLetter } from "../components/badges";
import { ensureMenuMusic, isMenuMusicPlaying } from "../components/catalog";
import { MENU_SCENE } from "../components/colors";
import { button } from "../components/controls";
import { clamp, cover, h } from "../components/dom";
import { feedback } from "../components/feedback";
import { timeAgo } from "../components/format";
import { icon, type IconName } from "../components/icons";
import { motion } from "../components/motion";
import { openModal } from "../components/overlay";
import { uiState } from "../components/shared";
import { tr } from "../strings";
import { BaseScreen } from "./base";
import type { ScreenId } from "../../contracts";

interface MenuItem {
  id: ScreenId;
  key: string;
  ico: IconName;
  soon?: boolean;
}

const MENU: MenuItem[] = [
  { id: "library", key: "home.library", ico: "library" },
  { id: "records", key: "home.records", ico: "trophy" },
  { id: "customize", key: "home.customize", ico: "palette" },
  { id: "settings", key: "home.settings", ico: "sliders" },
  { id: "editor", key: "home.editor", ico: "editor", soon: true },
  { id: "credits", key: "home.credits", ico: "info" },
];

export class HomeScreen extends BaseScreen {
  private ring: HTMLElement | null = null;
  private ring2: HTMLElement | null = null;
  private eqBars: HTMLElement[] = [];
  private nowChip: HTMLElement | null = null;
  private layerA: HTMLElement | null = null;
  private layerB: HTMLElement | null = null;
  private px = 0;
  private py = 0;
  private tx = 0;
  private ty = 0;
  private lastPulse = -1;
  private lastEq: number[] = [0, 0, 0, 0];
  private lastPx = 9;
  private gyroBase: { b: number; g: number } | null = null;
  private eqT = 0;

  protected async build(): Promise<void> {
    const ctx = this.ctx;
    ctx.renderer.setScene(MENU_SCENE, { fadeMs: 1000 });
    ctx.renderer.setDim(0, 600);
    try {
      ctx.audio.stopPreview(400);
    } catch {
      /* ignore */
    }
    void ensureMenuMusic(ctx);
    this.el.classList.add("lm-vignette");
    this.gyroBase = null;

    const songs = await ctx.library.load().catch(() => [] as LoadedSong[]);
    const history = safe(() => ctx.records.history(1), [] as PlayResult[]);
    const all = safe(() => ctx.records.all(), []);
    const plays = all.reduce((s, r) => s + r.plays, 0);
    const stars = all.reduce((s, r) => s + r.bestStars, 0);

    // --- top bar
    this.eqBars = [0, 1, 2, 3].map(() => h("i"));
    this.nowChip = h(
      "div",
      { class: "lm-now", "data-in": "down" },
      h("span", { class: "lm-now__eq", "aria-hidden": "true" }, this.eqBars),
      h("span", { class: "lm-now__text" }, h("span", { class: "lm-micro" }, tr("home.nowPlaying")), h("span", { class: "lm-now__title" }, tr("home.menuTheme"))),
    );
    const top = h(
      "header",
      { class: "lm-home__top" },
      h(
        "div",
        { class: "lm-home__brand", "data-in": "down" },
        h("span", { class: "lm-home__mark", "aria-hidden": "true" }, h("i"), h("i"), h("i")),
        h("span", { class: "lm-home__word" }, tr("ui.brand")),
        h("span", { class: "lm-jp lm-home__kana" }, tr("ui.brand.kana")),
      ),
      h("div", { class: "lm-topbar__spacer" }),
      h("div", { class: "lm-home__stats", "data-in": "down" }, icon("starFill"), tr("home.stats", { plays, stars })),
      this.nowChip,
    );

    // --- hero: play card
    this.ring = h("span", { class: "lm-playcard__ring" });
    this.ring2 = h("span", { class: "lm-playcard__ring lm-playcard__ring--2" });
    const play = h(
      "button",
      { type: "button", class: "lm-playcard lm-press", "data-in": "left", "aria-label": tr("home.play") },
      h("span", { class: "lm-playcard__bg", "aria-hidden": "true" }),
      h("span", { class: "lm-playcard__lanes", "aria-hidden": "true" }, h("i"), h("i"), h("i"), h("i")),
      h("span", { class: "lm-playcard__disc" }, this.ring2, this.ring, h("span", { class: "lm-playcard__core" }, icon("play"))),
      h(
        "span",
        { class: "lm-playcard__text" },
        h("span", { class: "lm-jp lm-playcard__jp" }, tr("home.play.jp")),
        h("span", { class: "lm-playcard__title" }, tr("home.play")),
        h("span", { class: "lm-playcard__desc" }, tr("home.play.desc")),
        h("span", { class: "lm-playcard__meta" }, songs.length === 1 ? tr("home.play.meta1") : tr("home.play.meta", { songs: songs.length })),
      ),
    );
    play.addEventListener("click", () => {
      feedback("confirm");
      void this.go("library", undefined, "zoom");
    });

    // --- continue card (last played)
    const last = history[0];
    const lastSong = last ? ctx.library.byId(last.songId) : undefined;
    let cont: HTMLElement | null = null;
    if (last && lastSong) {
      const rec = safe(() => ctx.records.get(last.songId, last.difficulty), undefined);
      cont = h(
        "div",
        { class: "lm-continue lm-panel lm-edge", "data-in": "left" },
        cover(lastSong.coverUrl, "lm-continue__cover"),
        h(
          "button",
          { type: "button", class: "lm-continue__main lm-press lm-noripple" },
          h("span", { class: "lm-micro" }, `${tr("home.continue.desc")} · ${timeAgo(last.playedAt)}`),
          h("span", { class: "lm-continue__title" }, lastSong.meta.title),
          h("span", { class: "lm-continue__meta" }, diffBadge(last.difficulty, lastSong.meta.charts.find((c) => c.difficulty === last.difficulty)?.level), rec ? rankLetter(rec.bestRank, "lm-continue__rank") : null),
        ),
        button({
          icon: "play",
          label: tr("home.quickPlay"),
          variant: "glass",
          size: "sm",
          cls: "lm-continue__go",
          sound: "confirm",
          onClick: () => void this.go("play", { songId: last.songId, difficulty: last.difficulty, autoplay: false }, "zoom"),
        }),
      );
      cont.querySelector(".lm-continue__main")?.addEventListener("click", () => {
        feedback("tap");
        uiState.librarySong = last.songId;
        this.ctx.session.selectedSongId = last.songId;
        this.ctx.session.selectedDifficulty = last.difficulty;
        void this.go("library", { songId: last.songId }, "slide-left");
      });
    }

    // --- menu grid
    const grid = h(
      "nav",
      { class: "lm-home__menu" },
      MENU.map((m, i) => {
        const b = h(
          "button",
          { type: "button", class: `lm-tile lm-press ${m.soon ? "is-soon" : ""}`, "data-in": "right", "data-d": String(60 + i * 30) },
          h("span", { class: "lm-tile__glow", "aria-hidden": "true" }),
          h("span", { class: "lm-tile__ico" }, icon(m.ico)),
          h(
            "span",
            { class: "lm-tile__text" },
            h("span", { class: "lm-tile__label" }, tr(m.key)),
            h("span", { class: "lm-tile__desc" }, tr(`${m.key}.desc`)),
          ),
          h("span", { class: "lm-jp lm-tile__jp" }, tr(`${m.key}.jp`)),
          icon("next", "lm-tile__chev"),
        );
        b.addEventListener("click", () => {
          feedback("tap");
          void this.go(m.id, undefined, "slide-left");
        });
        return b;
      }),
    );

    this.layerA = h("div", { class: "lm-home__hero" }, play, cont);
    this.layerB = grid;
    this.el.append(
      h("div", { class: "lm-home__float", "aria-hidden": "true" }, h("i"), h("i"), h("i"), h("i"), h("i")),
      top,
      h("main", { class: "lm-home__main" }, this.layerA, this.layerB),
    );

    // parallax sources
    this.listen(window, "pointermove", (e) => {
      if (e.pointerType !== "mouse") return;
      this.tx = clamp((e.clientX / innerWidth) * 2 - 1, -1, 1);
      this.ty = clamp((e.clientY / innerHeight) * 2 - 1, -1, 1);
    });
    this.listen(window, "deviceorientation", (e) => {
      if (e.beta == null || e.gamma == null) return;
      if (!this.gyroBase) this.gyroBase = { b: e.beta, g: e.gamma };
      // landscape: beta tilts left/right, gamma forward/back
      this.tx = clamp((e.beta - this.gyroBase.b) / 18, -1, 1);
      this.ty = clamp(-(e.gamma - this.gyroBase.g) / 18, -1, 1);
    });
  }

  update(dt: number): void {
    const m = motion();
    // beat pulse on the play disc
    let pulse = 0;
    const mb = safe(() => this.ctx.audio.menuBeat(), null);
    if (mb && mb.bpm > 0) {
      const frac = mb.beat - Math.floor(mb.beat);
      pulse = Math.pow(1 - frac, 3) * (0.55 + 0.45 * clamp(mb.energy, 0, 1));
    }
    const q = Math.round(pulse * m * 100) / 100;
    if (q !== this.lastPulse && this.ring && this.ring2) {
      this.lastPulse = q;
      this.ring.style.transform = `scale(${(1 + 0.09 * q).toFixed(3)})`;
      this.ring.style.opacity = (0.35 + 0.65 * q).toFixed(2);
      this.ring2.style.transform = `scale(${(1.08 + 0.2 * q).toFixed(3)})`;
      this.ring2.style.opacity = (0.5 * q).toFixed(2);
    }
    // equalizer (energy), ~30 Hz is plenty
    this.eqT += dt;
    if (this.eqT > 33) {
      this.eqT = 0;
      const playing = isMenuMusicPlaying();
      const e = playing ? clamp(safe(() => this.ctx.audio.energy(), 0) * 1.6, 0, 1) : 0;
      const t = performance.now() / 1000;
      for (let i = 0; i < this.eqBars.length; i++) {
        const v = playing ? Math.round((0.25 + 0.75 * e * (0.6 + 0.4 * Math.sin(t * (5 + i * 1.7) + i * 1.3))) * 20) / 20 : 0.15;
        if (v !== this.lastEq[i]) {
          this.lastEq[i] = v;
          this.eqBars[i]!.style.transform = `scaleY(${v})`;
        }
      }
      this.nowChip?.classList.toggle("is-idle", !playing);
    }
    // parallax (lerp)
    const k = 1 - Math.exp(-dt / 220);
    this.px += (this.tx * m - this.px) * k;
    this.py += (this.ty * m - this.py) * k;
    const sig = Math.round(this.px * 200) + Math.round(this.py * 200) * 1000;
    if (sig !== this.lastPx && this.layerA && this.layerB) {
      this.lastPx = sig;
      this.layerA.style.transform = `translate3d(${(this.px * -0.6).toFixed(3)}rem,${(this.py * -0.4).toFixed(3)}rem,0)`;
      this.layerB.style.transform = `translate3d(${(this.px * 0.5).toFixed(3)}rem,${(this.py * 0.35).toFixed(3)}rem,0)`;
    }
  }

  protected back(): boolean {
    openModal({
      title: tr("home.exit.title"),
      text: tr("home.exit.text"),
      actions: [
        { label: tr("ui.cancel"), variant: "glass", sound: "back" },
        { label: tr("home.exit.ok"), variant: "primary", icon: "exit", onClick: () => this.ctx.platform.exit() },
      ],
    });
    return true;
  }

  protected teardown(): void {
    this.ring = this.ring2 = this.nowChip = this.layerA = this.layerB = null;
    this.eqBars = [];
    this.lastPulse = -1;
    this.lastEq = [0, 0, 0, 0];
  }
}

function safe<T>(fn: () => T, def: T): T {
  try {
    return fn();
  } catch {
    return def;
  }
}
