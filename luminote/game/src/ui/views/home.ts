/**
 * Home: the menu travels the world (renderer scene "world-tour") with a small
 * location caption; the idol/DJ stands at the right, dancing to the menu music;
 * the buttons sit at the left — a large "Jogar" card, the last song and a dock
 * with the six destinations.
 */
import logoSvg from "../assets/logo-word.svg?raw";
import type { LoadedSong, ScreenId } from "../../contracts";
import type { PlayResult } from "../../core/types";
import { diffBadge, rankLetter } from "../components/badges";
import { ensureMenuMusic, isMenuMusicPlaying } from "../components/catalog";
import { menuScene, splitCaption } from "../components/colors";
import { button } from "../components/controls";
import { clamp, cover, h, setText } from "../components/dom";
import { feedback } from "../components/feedback";
import { icon, type IconName } from "../components/icons";
import { createIdolSafe, type IdolHandle, type IdolReaction } from "../components/idol";
import { anim, dist, EASE, motion } from "../components/motion";
import { closeTopOverlay } from "../components/overlay";
import { uiState } from "../components/shared";
import { tr } from "../strings";
import { BaseScreen } from "./base";

interface MenuItem {
  id: ScreenId;
  key: string;
  ico: IconName;
}

const MENU: MenuItem[] = [
  { id: "library", key: "home.library", ico: "library" },
  { id: "records", key: "home.records", ico: "trophy" },
  { id: "customize", key: "home.customize", ico: "palette" },
  { id: "settings", key: "home.settings", ico: "sliders" },
  { id: "editor", key: "home.editor", ico: "editor" },
  { id: "credits", key: "home.credits", ico: "info" },
];

export class HomeScreen extends BaseScreen {
  private ring: HTMLElement | null = null;
  private eqBars: HTMLElement[] = [];
  private nowChip: HTMLElement | null = null;
  private place: HTMLElement | null = null;
  private placeName: HTMLElement | null = null;
  private placeRegion: HTMLElement | null = null;
  private stage: HTMLElement | null = null;
  private left: HTMLElement | null = null;
  private idol: IdolHandle | null = null;
  private caption = "";
  private captionT = 0;
  private px = 0;
  private py = 0;
  private tx = 0;
  private ty = 0;
  private lastPulse = -1;
  private lastEq: number[] = [0, 0, 0, 0];
  private lastPx = 9;
  private gyroBase: { b: number; g: number } | null = null;
  private eqT = 0;
  private hero: HTMLElement | null = null;
  private meta: HTMLElement | null = null;
  private cont: HTMLElement | null = null;
  private offLibrary: (() => void) | null = null;

  protected async build(): Promise<void> {
    const ctx = this.ctx;
    ctx.renderer.setScene(menuScene(ctx.renderer), { fadeMs: 1000 });
    ctx.renderer.setDim(0, 600);
    try {
      ctx.audio.stopPreview(400);
    } catch {
      /* ignore */
    }
    void ensureMenuMusic(ctx);
    this.el.classList.add("lm-vignette");
    this.el.classList.remove("has-continue");
    this.gyroBase = null;
    this.caption = "";

    // The library normally finished behind the boot splash; if it is still loading
    // (slow storage), show the menu after a short wait and fill in the count / last
    // song as soon as it lands (onLibrary), so the menu never keeps a stale number.
    const loading = ctx.library.load().catch(() => [] as LoadedSong[]);
    await Promise.race([loading, new Promise((r) => setTimeout(r, 2500))]);

    // --- top bar: brand · location caption · now playing
    this.eqBars = [0, 1, 2, 3].map(() => h("i"));
    this.nowChip = h(
      "div",
      { class: "lm-now" },
      h("span", { class: "lm-now__eq", "aria-hidden": "true" }, this.eqBars),
      h("span", { class: "lm-now__text" }, h("span", { class: "lm-now__title" }, tr("home.menuTheme")), h("span", { class: "lm-now__sub" }, tr("home.nowPlaying"))),
    );
    this.placeName = h("span", { class: "lm-place__name" });
    this.placeRegion = h("span", { class: "lm-place__region" });
    this.place = h(
      "div",
      { class: "lm-place is-empty", role: "status", "aria-label": tr("home.place") },
      icon("pin", "lm-place__pin"),
      h("span", { class: "lm-place__text" }, this.placeName, this.placeRegion),
    );
    const top = h(
      "header",
      { class: "lm-home__top", "data-in": "down" },
      h("div", { class: "lm-home__brand" }, brandArt()),
      h("div", { class: "lm-topbar__spacer" }),
      this.place,
      this.nowChip,
    );

    // --- play card
    this.ring = h("span", { class: "lm-playcard__ring" });
    const play = h(
      "button",
      { type: "button", class: "lm-playcard lm-press", "aria-label": tr("home.play") },
      h("span", { class: "lm-playcard__bg", "aria-hidden": "true" }),
      h("span", { class: "lm-playcard__disc" }, this.ring, h("span", { class: "lm-playcard__core" }, icon("play"))),
      h(
        "span",
        { class: "lm-playcard__text" },
        h("span", { class: "lm-playcard__title" }, tr("home.play")),
        h("span", { class: "lm-playcard__desc" }, tr("home.play.desc")),
        (this.meta = h("span", { class: "lm-playcard__meta" })),
      ),
    );
    play.addEventListener("click", () => {
      feedback("confirm");
      this.react("select");
      void this.go("library", undefined, "zoom");
    });
    this.hover(play);

    // --- dock with the six destinations
    const dock = h(
      "nav",
      { class: "lm-home__menu lm-panel lm-edge", "aria-label": "Menu" },
      MENU.map((m) => {
        const b = h(
          "button",
          { type: "button", class: "lm-tile lm-press lm-noripple", "data-id": m.id },
          h("span", { class: "lm-tile__ico" }, icon(m.ico)),
          h("span", { class: "lm-tile__label" }, tr(m.key)),
        );
        b.addEventListener("click", () => {
          feedback("tap");
          this.react("select");
          void this.go(m.id, undefined, "slide-left");
        });
        this.hover(b);
        return b;
      }),
    );

    this.hero = h("div", { class: "lm-home__hero" }, play);
    this.left = h("div", { class: "lm-home__left" }, this.hero, dock);
    this.onLibrary();
    this.offLibrary = ctx.library.onChange?.(() => this.onLibrary()) ?? null;
    void loading.then(() => this.onLibrary());

    // --- the idol's stage (right)
    this.stage = h("div", { class: "lm-home__stage", "aria-hidden": "true" }, h("span", { class: "lm-home__halo", "data-lm-ignore": "" }), h("span", { class: "lm-home__spot", "data-lm-ignore": "" }));
    this.idol = createIdolSafe("home");
    if (this.idol) {
      const idol = this.idol;
      idol.el.classList.add("lm-home__idol");
      this.stage.appendChild(idol.el);
      this.stage.classList.add("has-idol");
      // tap her: wink + peace sign (READY pose) for a moment
      idol.el.style.pointerEvents = "auto";
      idol.el.style.cursor = "pointer";
      idol.el.addEventListener("click", () => {
        feedback("tap");
        try {
          idol.pose?.("ready", 1500);
        } catch {
          /* ignore */
        }
        this.react("select");
      });
    }

    this.el.append(top, h("main", { class: "lm-home__main" }, this.left, this.stage));
    this.pollCaption(true);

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

  /** Song count + "Continuar" row from the current library (called again whenever it changes). */
  private onLibrary(): void {
    if (!this.alive || !this.meta || !this.hero) return;
    const lib = this.ctx.library;
    const n = lib.songs().length;
    setText(this.meta, n === 0 && !lib.loaded ? tr("ui.loading") : n === 1 ? tr("home.play.meta1") : tr("home.play.meta", { songs: n }));
    if (!this.cont) {
      this.cont = this.buildContinue();
      if (this.cont) {
        this.hero.append(this.cont);
        this.el.classList.add("has-continue");
      }
    }
  }

  /** The last played song (cover, title, difficulty, rank) + "Jogar de novo"; null without one. */
  private buildContinue(): HTMLElement | null {
    const ctx = this.ctx;
    const last = safe(() => ctx.records.history(1), [] as PlayResult[])[0];
    const lastSong = last ? ctx.library.byId(last.songId) : undefined;
    // the chart may be gone (a rebuilt personal pack ships only the difficulties that reach their floor)
    if (!last || !lastSong || !lastSong.meta.charts.some((c) => c.difficulty === last.difficulty)) return null;
    const rec = safe(() => ctx.records.get(last.songId, last.difficulty), undefined);
    const main = h(
      "button",
      { type: "button", class: "lm-continue__main lm-press lm-noripple" },
      cover(lastSong.coverUrl, "lm-continue__cover"),
      h(
        "span",
        { class: "lm-continue__text" },
        h("span", { class: "lm-continue__label" }, tr("home.continue")),
        h("span", { class: "lm-continue__title" }, lastSong.meta.title),
      ),
      h("span", { class: "lm-continue__meta" }, diffBadge(last.difficulty, lastSong.meta.charts.find((c) => c.difficulty === last.difficulty)?.level), rec ? rankLetter(rec.bestRank, "lm-continue__rank") : null),
    );
    main.addEventListener("click", () => {
      feedback("tap");
      this.react("select");
      uiState.librarySong = last.songId;
      this.ctx.session.selectedSongId = last.songId;
      this.ctx.session.selectedDifficulty = last.difficulty;
      void this.go("library", { songId: last.songId }, "slide-left");
    });
    return h(
      "div",
      { class: "lm-continue" },
      main,
      button({
        icon: "restart",
        title: tr("home.quickPlay"),
        variant: "glass",
        cls: "lm-btn--icon lm-continue__go",
        sound: "start",
        onClick: () => {
          this.react("select");
          void this.go("play", { songId: last.songId, difficulty: last.difficulty, autoplay: false }, "zoom");
        },
      }),
    );
  }

  /** One orchestrated entrance: the dock rises in sequence while the idol steps in from the right. */
  protected override async animateIn(from: ScreenId | null): Promise<void> {
    const d = dist(1);
    const ps: Promise<void>[] = [];
    const top = this.el.querySelector(".lm-home__top");
    if (top) ps.push(anim(top, [{ opacity: 0, transform: `translate3d(0,${-1 * d}rem,0)` }, { opacity: 1, transform: "none" }], { duration: 600, delay: 40 }));
    const hero = this.left?.querySelector(".lm-home__hero");
    if (hero) ps.push(anim(hero, [{ opacity: 0, transform: `translate3d(${-2 * d}rem,0,0)` }, { opacity: 1, transform: "none" }], { duration: 700, delay: 80 }));
    this.left?.querySelectorAll(".lm-tile").forEach((t, i) => {
      ps.push(anim(t, [{ opacity: 0, transform: `translate3d(0,${1.2 * d}rem,0) scale(${1 - 0.04 * d})` }, { opacity: 1, transform: "none" }], { duration: 560, delay: 200 + i * 45, easing: EASE.out }));
    });
    const dock = this.left?.querySelector(".lm-home__menu");
    if (dock) ps.push(anim(dock, [{ opacity: 0 }, { opacity: 1 }], { duration: 500, delay: 140 }));
    if (this.stage) ps.push(anim(this.stage, [{ opacity: 0, transform: `translate3d(${3 * d}rem,0,0)` }, { opacity: 1, transform: "none" }], { duration: 900, delay: 160, easing: EASE.soft }));
    if (from && from !== "title" && from !== "boot") this.react("back");
    await Promise.race([Promise.all(ps), new Promise((r) => setTimeout(r, 900))]);
  }

  private hover(el: HTMLElement): void {
    el.addEventListener("pointerenter", (e) => {
      if (e.pointerType === "mouse") this.react("hover");
    });
  }

  private react(kind: IdolReaction): void {
    try {
      this.idol?.react(kind);
    } catch {
      /* ignore */
    }
  }

  /** Location caption from the world tour; fades when the landscape changes. */
  private pollCaption(first = false): void {
    const r = this.ctx.renderer;
    const text = safe(() => r.currentSceneCaption?.() ?? null, null) ?? "";
    if (text === this.caption || !this.place || !this.placeName || !this.placeRegion) return;
    this.caption = text;
    const parts = splitCaption(text);
    const swap = (): void => {
      setText(this.placeName!, parts?.place ?? "");
      setText(this.placeRegion!, parts?.region ?? "");
      this.place!.classList.toggle("is-empty", !parts);
    };
    if (first || motion() <= 0.02) {
      swap();
      return;
    }
    const p = this.place;
    void anim(p, [{ opacity: 1, transform: "none" }, { opacity: 0, transform: `translate3d(0,${-0.4 * dist(1)}rem,0)` }], { duration: 260, easing: EASE.in, fill: "forwards" }).then(() => {
      if (!this.alive) return;
      swap();
      void anim(p, [{ opacity: 0, transform: `translate3d(0,${0.5 * dist(1)}rem,0)` }, { opacity: 1, transform: "none" }], { duration: 520, easing: EASE.out, fill: "forwards" });
    });
  }

  update(dt: number): void {
    const m = motion();
    // beat: pulse on the play disc + idol dance
    let pulse = 0;
    const mb = safe(() => this.ctx.audio.menuBeat(), null);
    if (mb && mb.bpm > 0) {
      const frac = mb.beat - Math.floor(mb.beat);
      pulse = Math.pow(1 - frac, 3) * (0.55 + 0.45 * clamp(mb.energy, 0, 1));
      try {
        this.idol?.setBeat(frac, mb.bpm);
      } catch {
        /* ignore */
      }
    }
    const q = Math.round(pulse * m * 100) / 100;
    if (q !== this.lastPulse && this.ring) {
      this.lastPulse = q;
      this.ring.style.transform = `scale(${(1 + 0.12 * q).toFixed(3)})`;
      this.ring.style.opacity = (0.3 + 0.7 * q).toFixed(2);
    }
    // caption + equalizer, ~30 Hz is plenty
    this.eqT += dt;
    this.captionT += dt;
    if (this.captionT > 400) {
      this.captionT = 0;
      this.pollCaption();
    }
    if (this.eqT > 33) {
      this.eqT = 0;
      const playing = isMenuMusicPlaying(this.ctx);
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
    // parallax (lerp): buttons drift one way, the idol the other
    const k = 1 - Math.exp(-dt / 220);
    this.px += (this.tx * m - this.px) * k;
    this.py += (this.ty * m - this.py) * k;
    const sig = Math.round(this.px * 200) + Math.round(this.py * 200) * 1000;
    if (sig !== this.lastPx && this.left && this.stage) {
      this.lastPx = sig;
      this.left.style.transform = `translate3d(${(this.px * -0.5).toFixed(3)}rem,${(this.py * -0.3).toFixed(3)}rem,0)`;
      this.stage.style.translate = `${(this.px * 0.7).toFixed(3)}rem ${(this.py * 0.25).toFixed(3)}rem`;
    }
  }

  /** The app shell handles back on home (press twice to exit). */
  override onBack(): boolean {
    return closeTopOverlay();
  }

  protected override teardown(): void {
    this.offLibrary?.();
    this.offLibrary = null;
    this.hero = this.meta = this.cont = null;
    try {
      this.idol?.destroy();
    } catch {
      /* ignore */
    }
    this.idol = null;
    this.ring = this.nowChip = this.left = this.stage = this.place = this.placeName = this.placeRegion = null;
    this.eqBars = [];
    this.lastPulse = -1;
    this.lastEq = [0, 0, 0, 0];
    this.lastPx = 9;
  }
}

function safe<T>(fn: () => T, def: T): T {
  try {
    return fn();
  } catch {
    return def;
  }
}

function brandArt(): HTMLElement {
  const el = h("span", { class: "lm-home__logo", role: "img", "aria-label": "NoteX" });
  el.innerHTML = logoSvg;
  return el;
}
