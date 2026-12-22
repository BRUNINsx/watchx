/**
 * Library + song selection: list, animated hero cover, details, difficulty tabs,
 * personal record, speed control and play. Selecting a song crossfades the
 * scene to the song's scene and starts its preview (menu music ducked).
 */
import type { LoadedSong, ScreenId } from "../../contracts";
import { approachMs } from "../../core";
import type { ChartRef, Difficulty, Genre, RecordEntry } from "../../core/types";
import { DIFFICULTIES } from "../../core/types";
import { chartStars, diffName, fcBadge, licenseBadge, rankLetter, starRow } from "../components/badges";
import { ensureMenuMusic } from "../components/catalog";
import { menuScene } from "../components/colors";
import { button, chip, iconButton, setChipActive } from "../components/controls";
import { clamp, cover, h, setText } from "../components/dom";
import { feedback } from "../components/feedback";
import { fmtAcc, fmtDuration, fmtInt, fmtSpeed } from "../components/format";
import { icon } from "../components/icons";
import { anim, dist, EASE, motion } from "../components/motion";
import { toast } from "../components/overlay";
import { uiState } from "../components/shared";
import { tr } from "../strings";
import { preloadReady, readyCutIn } from "../character/cutin";
import { BaseScreen } from "./base";

interface LibraryParams {
  songId?: string;
}

type Filter = "all" | "fav" | "personal" | Genre;

/** Category of songs the player imported (app/library.ts, Import agent). */
const PERSONAL = "personal";
const isPersonal = (s: LoadedSong): boolean => (s.meta.category as string) === PERSONAL;

export class LibraryScreen extends BaseScreen<LibraryParams> {
  private songs: LoadedSong[] = [];
  private filtered: LoadedSong[] = [];
  private filter: Filter = "all";
  private query = "";
  private sel: LoadedSong | null = null;
  private diff: Difficulty = "normal";
  private cards = new Map<string, HTMLElement>();
  private previewTimer = 0;
  private previewing = "";
  private entered = false;

  // DOM refs
  private listEl!: HTMLElement;
  private countEl!: HTMLElement;
  private chipsEl!: HTMLElement;
  private searchEl!: HTMLInputElement;
  private heroArt!: HTMLElement;
  private heroCover!: HTMLElement;
  private heroInfo!: HTMLElement;
  private heroFav!: HTMLButtonElement;
  private tabsEl!: HTMLElement;
  private recEl!: HTMLElement;
  private speedVal!: HTMLElement;
  private speedApproach!: HTMLElement;
  private speedChart!: HTMLElement;
  private speedRange!: HTMLInputElement;
  private chartChip!: HTMLButtonElement;
  private autoChip!: HTMLButtonElement;
  private playBtn!: HTMLButtonElement;
  private autoplay = false;
  private lastBeatQ = -1;

  protected async build(params: LibraryParams | undefined): Promise<void> {
    const ctx = this.ctx;
    this.entered = false;
    this.previewing = "";
    this.cards.clear();
    this.el.classList.add("lm-vignette");
    preloadReady();
    void ensureMenuMusic(ctx);

    this.songs = await ctx.library.load().catch(() => []);
    const favs = this.favs();

    // ------------------------------------------------ top bar
    this.chipsEl = h("div", { class: "lm-lib__chips" });
    this.searchEl = h("input", {
      type: "search",
      class: "lm-lib__search-input",
      placeholder: tr("lib.search.short"),
      "aria-label": tr("lib.search"),
      enterkeyhint: "search",
      autocomplete: "off",
      spellcheck: "false",
    });
    this.searchEl.addEventListener("input", () => {
      this.query = this.searchEl.value.trim().toLowerCase();
      this.applyFilter();
    });
    const searchWrap = h("label", { class: "lm-lib__search" }, icon("search"), this.searchEl);
    const right = h(
      "div",
      { class: "lm-lib__tools" },
      this.chipsEl,
      searchWrap,
      iconButton("palette", tr("lib.customize"), () => void this.go("customize", { from: "library" }, "slide-left")),
    );
    const top = this.topbar("lib.title", "lib.jp", right);

    // ------------------------------------------------ list (+ import entry)
    this.listEl = h("div", { class: "lm-lib__list lm-scroll", role: "listbox", "aria-label": tr("lib.title") });
    this.countEl = h("span", { class: "lm-lib__count" });
    const listCol = h(
      "div",
      { class: "lm-lib__col", "data-in": "left" },
      h(
        "div",
        { class: "lm-lib__listhead" },
        this.countEl,
        this.canImport()
          ? button({ label: tr("lib.import.short"), icon: "upload", variant: "glass", size: "sm", cls: "lm-lib__import", title: tr("lib.import"), sound: "open", onClick: () => this.openImport() })
          : null,
      ),
      this.listEl,
    );

    // ------------------------------------------------ hero
    this.heroCover = h("div", { class: "lm-hero__cover" });
    this.heroFav = h("button", { type: "button", class: "lm-hero__fav lm-press", "aria-label": tr("lib.fav") }, icon("starFill"));
    this.heroFav.addEventListener("click", () => this.sel && this.toggleFav(this.sel.meta.id));
    this.heroArt = h(
      "div",
      { class: "lm-hero__art" },
      h("span", { class: "lm-hero__glow", "aria-hidden": "true" }),
      h("span", { class: "lm-hero__ring lm-anim-loop", "aria-hidden": "true" }),
      this.heroCover,
      this.heroFav,
    );
    this.heroInfo = h("div", { class: "lm-hero__info" });
    const hero = h("section", { class: "lm-lib__hero", "data-in": "scale" }, this.heroArt, this.heroInfo);

    // ------------------------------------------------ side panel: record, speed, options
    this.recEl = h("div", { class: "lm-lib__rec" });
    const s = ctx.settings.get();
    this.speedVal = h("output", { class: "lm-speed__val lm-num" });
    this.speedApproach = h("span", { class: "lm-speed__approach lm-num" });
    this.speedChart = h("span", { class: "lm-speed__chart lm-num" });
    this.speedRange = h("input", { type: "range", min: 1, max: 12, step: 0.1, class: "lm-range", "aria-label": tr("lib.speed") });
    this.speedRange.value = String(s.gameplay.speed);
    this.speedRange.addEventListener("input", () => this.setSpeed(Number(this.speedRange.value), false));
    this.speedRange.addEventListener("change", () => {
      feedback("select");
      this.setSpeed(Number(this.speedRange.value), true);
    });
    const stepBtn = (ico: "minus" | "plus", d: number): HTMLButtonElement => {
      const b = h("button", { type: "button", class: "lm-stepper__btn lm-press", "aria-label": ico === "minus" ? "−0,1" : "+0,1" }, icon(ico));
      let t = 0;
      let rep = 0;
      const stop = (): void => {
        clearTimeout(t);
        clearInterval(rep);
      };
      b.addEventListener("pointerdown", () => {
        feedback("tap");
        this.nudgeSpeed(d);
        stop();
        t = window.setTimeout(() => (rep = window.setInterval(() => this.nudgeSpeed(d), 65)), 380);
      });
      for (const ev of ["pointerup", "pointerleave", "pointercancel"] as const) b.addEventListener(ev, stop);
      this.onDispose(stop);
      return b;
    };
    const speed = h(
      "div",
      { class: "lm-speed" },
      h("div", { class: "lm-speed__head" }, h("span", { class: "lm-micro" }, icon("bolt"), tr("lib.speed"), this.speedVal), this.speedChart, this.speedApproach),
      h("div", { class: "lm-speed__ctl" }, stepBtn("minus", -0.1), this.speedRange, stepBtn("plus", 0.1)),
    );
    this.chartChip = chip(tr("lib.useChartSpeed"), s.gameplay.useChartSpeed, () => {
      const v = !this.ctx.settings.get().gameplay.useChartSpeed;
      this.ctx.settings.update({ gameplay: { useChartSpeed: v } });
      setChipActive(this.chartChip, v);
      this.renderSpeed();
    }, "bolt", "lm-chip--toggle");
    this.autoChip = chip(tr("lib.autoplay"), this.autoplay, () => {
      this.autoplay = !this.autoplay;
      setChipActive(this.autoChip, this.autoplay);
      this.renderPlayLabel();
    }, "robot", "lm-chip--toggle");
    this.autoChip.title = tr("lib.autoplay.hint");
    const side = h(
      "section",
      { class: "lm-lib__side lm-panel lm-edge", "data-in": "right" },
      this.recEl,
      h("div", { class: "lm-lib__sep" }),
      speed,
      h("div", { class: "lm-lib__opts" }, this.chartChip, this.autoChip),
    );

    // ------------------------------------------------ bottom bar: difficulty tabs + play
    this.tabsEl = h("div", { class: "lm-diffs", role: "tablist" });
    this.playBtn = button({ label: tr("lib.play"), icon: "play", variant: "primary", size: "xl", cls: "lm-lib__play", sound: "start", onClick: () => this.play() });
    const bar = h("section", { class: "lm-lib__bar", "data-in": "up" }, this.tabsEl, this.playBtn);

    this.el.append(top, h("main", { class: "lm-lib" }, listCol, hero, side, bar));

    // ------------------------------------------------ data
    this.renderChips();
    this.applyFilter(false);
    const want = params?.songId ?? uiState.librarySong ?? ctx.session.selectedSongId;
    uiState.librarySong = undefined;
    const first = (want && this.songs.find((x) => x.meta.id === want)) || this.filtered[0] || this.songs[0] || null;
    if (first) {
      const sd = ctx.session.selectedSongId === first.meta.id ? ctx.session.selectedDifficulty : undefined;
      this.select(first, { instant: true, difficulty: sd });
    } else {
      this.renderEmpty();
    }
    void favs;

    this.listen(window, "keydown", (e) => this.onKey(e));
    // songs that arrive later (personal pack retried after a network hiccup, imports) show up live
    const off = ctx.library.onChange?.(() => {
      const next = ctx.library.songs();
      if (next.length === this.songs.length && next.every((s, i) => s === this.songs[i])) return;
      this.songs = [...next];
      this.renderChips();
      this.applyFilter(false);
      if (!this.sel && this.filtered[0]) this.select(this.filtered[0], { instant: true });
    });
    if (off) this.onDispose(off);
  }

  protected override async animateIn(from: ScreenId | null): Promise<void> {
    await super.animateIn(from);
    this.entered = true;
    if (this.sel) this.schedulePreview(this.sel, 60);
    this.selCard()?.scrollIntoView({ block: "nearest" });
  }

  // ---------------------------------------------------------------- filters
  private favs(): Set<string> {
    try {
      return this.ctx.records.favorites();
    } catch {
      return new Set();
    }
  }

  private renderChips(): void {
    const genres: Genre[] = [];
    for (const s of this.songs) if (!genres.includes(s.meta.genre)) genres.push(s.meta.genre);
    const personal = this.songs.some(isPersonal) || this.canImport();
    const opts: { f: Filter; label: string; ico?: "starFill" | "upload" }[] = [
      { f: "all", label: tr("lib.filter.all") },
      ...(personal ? [{ f: "personal" as Filter, label: tr("lib.filter.personal") }] : []),
      ...genres.map((g) => ({ f: g as Filter, label: tr(`genre.${g}`) })),
      { f: "fav", label: tr("lib.filter.fav"), ico: "starFill" as const },
    ];
    this.chipsEl.replaceChildren(
      ...opts.map((o) => {
        const c = chip(o.label, this.filter === o.f, () => {
          this.filter = o.f;
          for (const el of this.chipsEl.children) setChipActive(el as HTMLElement, (el as HTMLElement).dataset.f === o.f);
          this.applyFilter();
        }, o.ico);
        c.dataset.f = o.f;
        return c;
      }),
    );
  }

  private applyFilter(animate = true): void {
    const favs = this.favs();
    const q = this.query;
    this.filtered = this.songs.filter((s) => {
      if (this.filter === "fav" && !favs.has(s.meta.id)) return false;
      if (this.filter === "personal" && !isPersonal(s)) return false;
      if (this.filter !== "all" && this.filter !== "fav" && this.filter !== "personal" && s.meta.genre !== this.filter) return false;
      if (q) {
        const hay = `${s.meta.title} ${s.meta.titleAlt ?? ""} ${s.meta.artist} ${(s.meta.tags ?? []).join(" ")}`.toLowerCase();
        if (!hay.includes(q)) return false;
      }
      return true;
    });
    this.renderList(animate);
  }

  private renderList(animate: boolean): void {
    this.cards.clear();
    const favs = this.favs();
    setText(this.countEl, this.filtered.length === 1 ? tr("lib.count1") : tr("lib.count", { n: this.filtered.length }));
    if (!this.filtered.length) {
      const mine = this.filter === "personal" && !this.query;
      this.listEl.replaceChildren(
        h(
          "div",
          { class: "lm-lib__empty" },
          icon(mine ? "upload" : "search"),
          h("strong", null, tr(mine ? "lib.personal.empty" : "lib.empty")),
          h("span", null, tr(mine ? "lib.personal.hint" : "lib.empty.hint")),
          mine && this.canImport() ? button({ label: tr("lib.import"), icon: "upload", variant: "primary", size: "sm", sound: "open", onClick: () => this.openImport() }) : null,
        ),
      );
      return;
    }
    const nodes = this.filtered.map((s, i) => {
      const fav = h("button", { type: "button", class: `lm-song__fav lm-press lm-noripple ${favs.has(s.meta.id) ? "is-on" : ""}`, "aria-label": tr("lib.fav") }, icon("starFill"));
      fav.addEventListener("click", (e) => {
        e.stopPropagation();
        this.toggleFav(s.meta.id);
      });
      const card = h(
        "div",
        {
          class: "lm-song lm-press lm-noripple",
          role: "option",
          tabindex: "0",
          "data-id": s.meta.id,
          style: `--sa:${s.meta.palette?.primary ?? "#3CF2FF"};--sb:${s.meta.palette?.secondary ?? "#FF4FA3"}`,
        },
        h("span", { class: "lm-song__bar", "aria-hidden": "true" }),
        cover(s.coverUrl, "lm-song__cover"),
        h(
          "span",
          { class: "lm-song__text" },
          h("span", { class: "lm-song__title" }, s.meta.title),
          h("span", { class: "lm-song__artist" }, s.meta.titleAlt ? h("span", { class: "lm-song__alt" }, s.meta.titleAlt) : null, s.meta.artist),
          h(
            "span",
            { class: "lm-song__pips" },
            s.meta.charts.map((c) => h("i", { class: `lm-pip lm-pip--${c.difficulty}`, title: `${diffName(c.difficulty)} ${c.level}` }, String(c.level))),
          ),
        ),
        fav,
      );
      card.addEventListener("click", () => {
        if (this.sel?.meta.id === s.meta.id) return;
        this.select(s);
      });
      card.addEventListener("keydown", (e) => {
        if (e.key === "Enter") this.play();
      });
      this.cards.set(s.meta.id, card);
      if (animate) {
        void anim(card, [{ opacity: 0, transform: `translate3d(${-1.2 * dist(1)}rem,0,0)` }, { opacity: 1, transform: "none" }], { duration: 380, delay: i * 35 });
      }
      return card;
    });
    this.listEl.replaceChildren(...nodes);
    this.markSelected();
  }

  /** The import screen is registered by the Import agent; hide the entry until it exists. */
  private canImport(): boolean {
    const r = this.ctx.router as { has?(id: string): boolean };
    return typeof r.has === "function" && r.has("import");
  }

  private openImport(): void {
    clearTimeout(this.previewTimer);
    void this.go("import" as ScreenId, undefined, "slide-left");
  }

  private renderEmpty(): void {
    this.ctx.renderer.setScene(menuScene(this.ctx.renderer), { fadeMs: 900 });
    this.heroInfo.replaceChildren(h("div", { class: "lm-lib__empty" }, h("strong", null, tr("lib.loadError"))));
    this.playBtn.disabled = true;
  }

  private selCard(): HTMLElement | undefined {
    return this.sel ? this.cards.get(this.sel.meta.id) : undefined;
  }

  private markSelected(): void {
    for (const [id, c] of this.cards) {
      const on = id === this.sel?.meta.id;
      c.classList.toggle("is-sel", on);
      c.setAttribute("aria-selected", String(on));
    }
  }

  private toggleFav(id: string): void {
    let on = false;
    try {
      on = this.ctx.records.toggleFavorite(id);
    } catch {
      return;
    }
    feedback("select");
    toast(tr(on ? "lib.fav.add" : "lib.fav.remove"), "starFill", "info");
    this.cards.get(id)?.querySelector(".lm-song__fav")?.classList.toggle("is-on", on);
    if (this.sel?.meta.id === id) this.heroFav.classList.toggle("is-on", on);
    if (this.filter === "fav") this.applyFilter();
  }

  // ---------------------------------------------------------------- selection
  private select(song: LoadedSong, o: { instant?: boolean; difficulty?: Difficulty } = {}): void {
    const ctx = this.ctx;
    const prev = this.sel;
    this.sel = song;
    const m = song.meta;
    ctx.session.selectedSongId = m.id;
    this.markSelected();
    if (!o.instant) feedback("select");

    // palette → CSS vars (registered @property, transitions smoothly)
    this.el.style.setProperty("--song-a", m.palette?.primary ?? "#3CF2FF");
    this.el.style.setProperty("--song-b", m.palette?.secondary ?? "#FF4FA3");
    this.el.style.setProperty("--song-c", m.palette?.accent ?? "#FFC46B");

    // scene crossfade
    ctx.renderer.setScene(m.scene || menuScene(ctx.renderer), { fadeMs: o.instant ? 600 : 900 });

    // difficulty: keep the same one when available, else the nearest
    const want = o.difficulty ?? (prev ? this.diff : ctx.session.selectedDifficulty ?? this.diff);
    this.diff = pickDifficulty(m.charts, want);
    ctx.session.selectedDifficulty = this.diff;

    this.renderHero(song, !o.instant);
    this.renderTabs();
    this.renderDetail(!o.instant);
    if (this.entered) this.schedulePreview(song, 280);
  }

  private schedulePreview(song: LoadedSong, delay: number): void {
    clearTimeout(this.previewTimer);
    if (this.previewing === song.meta.id) return;
    this.previewTimer = window.setTimeout(() => {
      if (!this.alive || this.sel !== song) return;
      this.previewing = song.meta.id;
      const m = song.meta;
      try {
        this.ctx.audio.setMenuDuck(1);
        void this.ctx.audio
          .playPreview(song.audioUrl, m.preview?.startMs ?? 30000, m.preview?.durationMs ?? 15000, { bpm: m.bpm, offsetMs: m.offsetMs })
          .catch((err: unknown) => console.warn("[ui] prévia indisponível", err));
      } catch (err) {
        console.warn("[ui] prévia", err);
      }
    }, delay);
  }

  private renderHero(song: LoadedSong, animate: boolean): void {
    const m = song.meta;
    // cover crossfade
    const next = cover(song.coverUrl, "lm-hero__img", m.title);
    const old = Array.from(this.heroCover.children) as HTMLElement[];
    this.heroCover.appendChild(next);
    if (animate) {
      void anim(next, [{ opacity: 0, transform: `scale(${1 + 0.06 * dist(1)})` }, { opacity: 1, transform: "none" }], { duration: 520, easing: EASE.out });
      void anim(this.heroArt, [{ transform: `scale(${1 - 0.03 * dist(1)})` }, { transform: "none" }], { duration: 520, easing: EASE.back });
      for (const o of old) {
        void anim(o, [{ opacity: 1 }, { opacity: 0 }], { duration: 420, fill: "forwards" }).then(() => o.remove());
      }
    } else {
      for (const o of old) o.remove();
    }
    this.heroFav.classList.toggle("is-on", this.favs().has(m.id));

    const info = h(
      "div",
      { class: "lm-hero__text" },
      m.titleAlt ? h("div", { class: "lm-hero__alt lm-jp" }, m.titleAlt) : null,
      h("h2", { class: "lm-hero__title" }, m.title),
      h("div", { class: "lm-hero__artist" }, m.artist),
      h(
        "div",
        { class: "lm-hero__meta" },
        h("span", { class: "lm-meta" }, h("b", { class: "lm-num" }, m.bpmDisplay ?? String(Math.round(m.bpm))), tr("lib.bpm")),
        h("span", { class: "lm-meta" }, icon("clock"), h("b", { class: "lm-num" }, fmtDuration(m.durationMs))),
        h("span", { class: "lm-meta" }, tr(`genre.${m.genre}`)),
        licenseBadge(m),
      ),
    );
    this.heroInfo.replaceChildren(info);
    if (animate) {
      void anim(info, [{ opacity: 0, transform: `translate3d(0,${0.8 * dist(1)}rem,0)` }, { opacity: 1, transform: "none" }], { duration: 460, easing: EASE.out });
    }
  }

  private renderTabs(): void {
    const song = this.sel;
    if (!song) return;
    const tabs = DIFFICULTIES.map((d) => song.meta.charts.find((c) => c.difficulty === d)).filter((c): c is ChartRef => !!c);
    this.tabsEl.style.setProperty("--n", String(tabs.length));
    this.tabsEl.replaceChildren(
      ...tabs.map((c) => {
        const rec = this.record(song.meta.id, c.difficulty);
        const b = h(
          "button",
          {
            type: "button",
            role: "tab",
            class: `lm-dtab lm-dtab--${c.difficulty} lm-press lm-noripple ${c.difficulty === this.diff ? "is-on" : ""}`,
            "aria-selected": String(c.difficulty === this.diff),
            "data-d": c.difficulty,
          },
          h("span", { class: "lm-dtab__name" }, diffName(c.difficulty)),
          h("span", { class: "lm-dtab__lv lm-num" }, String(c.level)),
          h("span", { class: "lm-dtab__meta" }, h("span", { class: "lm-dtab__lanes" }, tr("ui.lanes", { n: c.lanes })), chartStars(c.stars)),
          rec ? h("span", { class: "lm-dtab__rank" }, rankLetter(rec.bestRank)) : null,
        );
        b.addEventListener("click", () => this.setDiff(c.difficulty));
        return b;
      }),
    );
  }

  private setDiff(d: Difficulty): void {
    if (!this.sel || d === this.diff) return;
    if (!this.sel.meta.charts.some((c) => c.difficulty === d)) return;
    this.diff = d;
    this.ctx.session.selectedDifficulty = d;
    feedback("select");
    for (const el of this.tabsEl.children) {
      const on = (el as HTMLElement).dataset.d === d;
      el.classList.toggle("is-on", on);
      el.setAttribute("aria-selected", String(on));
    }
    this.renderDetail(true);
  }

  private record(songId: string, d: Difficulty): RecordEntry | undefined {
    try {
      return this.ctx.records.get(songId, d);
    } catch {
      return undefined;
    }
  }

  private renderDetail(animate: boolean): void {
    const song = this.sel;
    if (!song) return;
    const ref = song.meta.charts.find((c) => c.difficulty === this.diff);
    const rec = this.record(song.meta.id, this.diff);
    const content = rec
      ? h(
          "div",
          { class: "lm-rec" },
          rankLetter(rec.bestRank, "lm-rec__rank"),
          h(
            "div",
            { class: "lm-rec__body" },
            h("div", { class: "lm-rec__top" }, h("span", { class: "lm-micro" }, tr("lib.record")), h("span", { class: "lm-rec__plays" }, rec.plays === 1 ? tr("lib.plays1") : tr("lib.plays", { n: rec.plays }))),
            h("div", { class: "lm-rec__score lm-num" }, fmtInt(rec.bestScore)),
            h(
              "div",
              { class: "lm-rec__line" },
              h("span", { class: "lm-rec__acc lm-num" }, fmtAcc(rec.bestAccuracy)),
              starRow(rec.bestStars),
              rec.allPerfect ? fcBadge("ap") : rec.fullCombo ? fcBadge("fc") : null,
            ),
          ),
        )
      : h(
          "div",
          { class: "lm-rec lm-rec--empty" },
          rankLetter(null, "lm-rec__rank"),
          h(
            "div",
            { class: "lm-rec__body" },
            h("div", { class: "lm-rec__top" }, h("span", { class: "lm-micro" }, tr("lib.record"))),
            h("div", { class: "lm-rec__none" }, tr("lib.record.none")),
            h("div", { class: "lm-rec__hint" }, ref ? `${diffName(this.diff)} ${ref.level} · ${tr("lib.notes", { n: ref.noteCount })}` : tr("lib.record.hint")),
          ),
        );
    this.recEl.replaceChildren(content);
    if (animate) void anim(content, [{ opacity: 0, transform: `translate3d(${0.8 * dist(1)}rem,0,0)` }, { opacity: 1, transform: "none" }], { duration: 380 });
    this.renderSpeed();
    this.renderPlayLabel();
  }

  private renderPlayLabel(): void {
    const ref = this.sel?.meta.charts.find((c) => c.difficulty === this.diff);
    const label = this.playBtn.querySelector(".lm-btn__label");
    if (label) setText(label, tr(this.autoplay ? "lib.play.auto" : "lib.play"));
    let sub = this.playBtn.querySelector(".lm-btn__sub");
    if (!sub) {
      sub = h("span", { class: "lm-btn__sub" });
      this.playBtn.querySelector(".lm-btn__text")?.appendChild(sub);
    }
    setText(sub, ref ? `${diffName(this.diff)} ${ref.level} · ${tr("ui.lanes", { n: ref.lanes })}` : "");
    this.playBtn.disabled = !ref;
    this.playBtn.classList.toggle("is-auto", this.autoplay);
  }

  // ---------------------------------------------------------------- speed
  private chartMultiplier(): number | null {
    const song = this.sel;
    if (!song) return null;
    // Charts are pre-parsed by the library; read the cached promise result if any.
    const key = `${song.meta.id}/${this.diff}`;
    return this.multCache.get(key) ?? null;
  }
  private multCache = new Map<string, number>();

  private ensureMultiplier(): void {
    const song = this.sel;
    if (!song) return;
    const key = `${song.meta.id}/${this.diff}`;
    if (this.multCache.has(key)) return;
    void this.ctx.library
      .loadChart(song, this.diff)
      .then((c) => {
        this.multCache.set(key, c.def.speedMultiplier ?? 1);
        if (this.alive && this.sel === song) this.renderSpeed();
      })
      .catch(() => this.multCache.set(key, 1));
  }

  private nudgeSpeed(d: number): void {
    const v = clamp(Math.round((this.ctx.settings.get().gameplay.speed + d) * 10) / 10, 1, 12);
    this.speedRange.value = String(v);
    this.setSpeed(v, true);
  }

  private setSpeed(v: number, persist: boolean): void {
    v = clamp(Math.round(v * 10) / 10, 1, 12);
    if (persist) this.ctx.settings.update({ gameplay: { speed: v } });
    this.renderSpeed(v);
  }

  private renderSpeed(v = this.ctx.settings.get().gameplay.speed): void {
    this.ensureMultiplier();
    const s = this.ctx.settings.get();
    const mult = s.gameplay.useChartSpeed ? this.chartMultiplier() ?? 1 : 1;
    const eff = clamp(v * mult, 1, 12);
    setText(this.speedVal, fmtSpeed(v));
    setText(this.speedApproach, tr("lib.speed.approach", { ms: fmtInt(approachMs(eff)) }));
    const showChart = s.gameplay.useChartSpeed && Math.abs(mult - 1) > 0.001;
    setText(this.speedChart, showChart ? tr("lib.speed.chart", { m: fmtSpeed(mult).replace(/,0$/, ""), eff: fmtSpeed(eff) }) : "");
    if (Number(this.speedRange.value) !== v) this.speedRange.value = String(v);
    this.speedRange.style.setProperty("--p", `${(((v - 1) / 11) * 100).toFixed(2)}%`);
  }

  // ---------------------------------------------------------------- play / keys
  private play(): void {
    const song = this.sel;
    if (!song || !song.meta.charts.some((c) => c.difficulty === this.diff)) return;
    clearTimeout(this.previewTimer);
    try {
      this.ctx.audio.stopPreview(350);
    } catch {
      /* ignore */
    }
    this.ctx.session.selectedSongId = song.meta.id;
    this.ctx.session.selectedDifficulty = this.diff;
    readyCutIn();
    void this.go("play", { songId: song.meta.id, difficulty: this.diff, autoplay: this.autoplay }, "zoom");
  }

  private onKey(e: KeyboardEvent): void {
    if (e.target === this.searchEl) return;
    const list = this.filtered;
    const i = this.sel ? list.indexOf(this.sel) : -1;
    if (e.key === "ArrowDown" || e.key === "ArrowUp") {
      e.preventDefault();
      const n = list[clamp(i + (e.key === "ArrowDown" ? 1 : -1), 0, list.length - 1)];
      if (n && n !== this.sel) {
        this.select(n);
        this.selCard()?.scrollIntoView({ block: "nearest", behavior: motion() > 0 ? "smooth" : "auto" });
      }
    } else if (e.key === "ArrowLeft" || e.key === "ArrowRight") {
      const charts = this.sel?.meta.charts ?? [];
      const k = charts.findIndex((c) => c.difficulty === this.diff);
      const n = charts[clamp(k + (e.key === "ArrowRight" ? 1 : -1), 0, charts.length - 1)];
      if (n) this.setDiff(n.difficulty);
    } else if (e.key === "Enter") {
      this.play();
    }
  }

  update(): void {
    // gentle beat pulse of the hero cover while the preview plays
    if (!this.entered) return;
    let q = 0;
    const mb = this.previewing ? safeBeat(this.ctx) : null;
    if (mb && mb.bpm > 0) {
      const frac = mb.beat - Math.floor(mb.beat);
      q = Math.round(Math.pow(1 - frac, 4) * motion() * 50) / 50;
    }
    if (q !== this.lastBeatQ) {
      this.lastBeatQ = q;
      this.heroCover.style.transform = q ? `scale(${(1 + 0.018 * q).toFixed(4)})` : "";
      this.heroArt.style.setProperty("--beat", q.toFixed(2));
    }
  }

  protected override back(): boolean {
    void this.go("home", undefined, "slide-right");
    return true;
  }

  override exit(to: ScreenId): Promise<void> {
    clearTimeout(this.previewTimer);
    if (to !== "play") {
      try {
        this.ctx.audio.stopPreview(450);
        this.ctx.audio.setMenuDuck(0);
      } catch {
        /* ignore */
      }
      this.previewing = "";
    }
    return super.exit(to);
  }

  protected override teardown(): void {
    clearTimeout(this.previewTimer);
    this.cards.clear();
    this.sel = null;
    this.lastBeatQ = -1;
  }
}

function pickDifficulty(charts: ChartRef[], want: Difficulty): Difficulty {
  if (charts.some((c) => c.difficulty === want)) return want;
  const wi = DIFFICULTIES.indexOf(want);
  let best = charts[0]?.difficulty ?? "normal";
  let bd = Infinity;
  for (const c of charts) {
    const d = Math.abs(DIFFICULTIES.indexOf(c.difficulty) - wi);
    if (d < bd) {
      bd = d;
      best = c.difficulty;
    }
  }
  return best;
}

function safeBeat(ctx: { audio: { menuBeat(): { beat: number; bpm: number; energy: number } | null } }): { beat: number; bpm: number } | null {
  try {
    return ctx.audio.menuBeat();
  } catch {
    return null;
  }
}
