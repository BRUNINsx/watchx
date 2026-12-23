/**
 * Play: minimal DOM HUD over the WebGL playfield. Per frame: ctrl.tick() →
 * renderer.setPlayFrame(); the HUD writes text/transform only when values change.
 */
import type { LaneLayout, LoadedSong, PlayController, PlayVisualOptions, ScreenId, Settings } from "../../contracts";
import { HitErrorStats } from "../../core";
import type { Difficulty, GameEvent, Judgement, ParsedChart, PlayResult } from "../../core/types";
import { diffBadge } from "../components/badges";
import { noteColors } from "../components/colors";
import { button, iconButton } from "../components/controls";
import { cover, h, setText, wait } from "../components/dom";
import { haptic, sfx } from "../components/feedback";
import { fmtAcc, scoreParts } from "../components/format";
import { icon } from "../components/icons";
import { allowFlash, anim, dist, EASE, makeAnim, motion, restart } from "../components/motion";
import { closeAllOverlays } from "../components/overlay";
import { HIST_BIN_MS, HIST_RANGE_MS, uiState } from "../components/shared";
import { tr } from "../strings";
import { getCustomBackgroundUrl } from "../custom-bg";
import { BUST_H, IDLE_ART, createBeatrix, type BeatrixHandle } from "../character/beatrix";
import { BaseScreen } from "./base";

export interface PlayParams {
  songId: string;
  difficulty: Difficulty;
  autoplay?: boolean;
}

const JUDGE_TEXT: Record<Judgement, string> = {
  perfect: tr("judge.perfect"),
  great: tr("judge.great"),
  good: tr("judge.good"),
  bad: tr("judge.bad"),
  miss: tr("judge.miss"),
};

export class PlayScreen extends BaseScreen<PlayParams> {
  private params: PlayParams = { songId: "", difficulty: "normal" };
  private chart: ParsedChart | null = null;
  private ctrl: PlayController | null = null;
  private offs2: Array<() => void> = [];
  private started = false;
  private finished = false;
  private pausedUi = false;
  private counting = false;
  private countTimer = 0;
  private stats = new HitErrorStats();
  private showTiming = true;

  // HUD
  private surface!: HTMLElement;
  private hud!: HTMLElement;
  private progressFill!: HTMLElement;
  private scoreDim!: HTMLElement;
  private scoreVal!: HTMLElement;
  private accEl!: HTMLElement;
  private comboWrap!: HTMLElement;
  private comboNum!: HTMLElement;
  private judgeWrap!: HTMLElement;
  private judgeText!: HTMLElement;
  private judgeTiming!: HTMLElement;
  private intro!: HTMLElement;
  private pauseEl!: HTMLElement;
  private countEl!: HTMLElement;
  private bannerEl!: HTMLElement;
  private judgeAnim: Animation | null = null;
  private comboAnim: Animation | null = null;
  private countAnim: Animation | null = null;
  /** Optional Beatrix beside the lanes (settings.gameplay.showCharacter); never touches timing. */
  private bx: BeatrixHandle | null = null;
  private bxFever = false;

  // last written values
  private dispScore = 0;
  private lastScoreInt = -1;
  private lastAcc = -1;
  private lastCombo = -1;
  private lastProgress = -1;
  private introHidden = false;
  private layoutKey = "";

  protected async build(p: PlayParams): Promise<void> {
    this.params = { songId: p?.songId ?? this.ctx.session.selectedSongId ?? "", difficulty: p?.difficulty ?? this.ctx.session.selectedDifficulty ?? "normal", autoplay: !!p?.autoplay };
    this.resetState();
    this.el.classList.add("lm-play-root");

    this.surface = h("div", { class: "lm-play__surface", "aria-hidden": "true" });
    this.el.append(this.surface);

    const ctx = this.ctx;
    try {
      ctx.audio.stopPreview(200);
      ctx.audio.setMenuDuck(0);
    } catch {
      /* ignore */
    }

    // Beatrix: decoded before the song starts, placed by placeHud() only where the lanes leave room
    const s0 = ctx.settings.get();
    const calm = s0.accessibility.reduceMotion || s0.accessibility.highContrast || s0.performance.reduceEffects || s0.visuals.animationIntensity <= 0.02;
    if (s0.gameplay.showCharacter && !calm) {
      this.bx = createBeatrix({ frame: "bust", poses: ["idle", "fever", "miss"], cls: "lm-play__bx is-off" });
      this.el.append(this.bx.el);
    }

    try {
      if (!ctx.library.songs().length) await ctx.library.load();
      const song = ctx.library.byId(this.params.songId);
      if (!song) throw new Error(`música "${this.params.songId}" não encontrada`);

      const [chart] = await Promise.all([ctx.library.loadChart(song, this.params.difficulty), this.bx?.ready]);
      this.chart = chart;
      this.buildHud(song, this.chart);
      this.createController(song, this.chart);
    } catch (err) {
      console.error("[ui] falha ao iniciar a música", err);
      this.showError(err);
    }
  }

  private resetState(): void {
    this.bxFever = false;
    this.started = this.finished = this.pausedUi = this.counting = false;
    this.introHidden = false;
    this.dispScore = 0;
    this.lastScoreInt = this.lastAcc = this.lastCombo = this.lastProgress = -1;
    this.layoutKey = "";
    this.stats = new HitErrorStats();
  }

  // ---------------------------------------------------------------- controller
  private createController(song: LoadedSong, chart: ParsedChart): void {
    const ctx = this.ctx;
    const s = ctx.settings.get();
    this.showTiming = s.gameplay.showTimingIndicator;
    const speed = Math.min(12, Math.max(1, s.gameplay.speed * (s.gameplay.useChartSpeed ? chart.def.speedMultiplier ?? 1 : 1)));
    const ctrl = ctx.createPlay({
      song,
      chart,
      speed,
      audioOffsetMs: s.gameplay.audioOffsetMs,
      visualOffsetMs: s.gameplay.visualOffsetMs,
      autoplay: !!this.params.autoplay,
      hitsounds: s.gameplay.hitsounds && s.audio.hitsoundSet !== "off",
      hitsoundSet: s.audio.hitsoundSet,
      leadInMs: 2400,
    });
    this.ctrl = ctrl;

    void this.applyBackground(song, s);
    ctx.renderer.setDim(s.visuals.backgroundDim, 900);
    ctx.renderer.beginPlay(ctrl, visualOptions(s));
    ctrl.attachInput(this.surface, () => ctx.renderer.laneLayout());
    this.offs2.push(ctrl.onEvent(this.onGameEvent));
    this.offs2.push(ctrl.onFinish(this.onFinish));
    ctx.platform.keepScreenOn(true);

    this.listen(document, "visibilitychange", () => {
      if (document.visibilityState === "hidden") this.pause();
    });
    this.listen(window, "luminote:pause-request" as keyof WindowEventMap, () => this.pause());
    this.listen(window, "blur", () => this.pause());
    this.listen(window, "resize", () => (this.layoutKey = ""));
  }

  private async applyBackground(song: LoadedSong, s: Readonly<Settings>): Promise<void> {
    const bg = s.visuals.background;
    if (bg === "custom") {
      try {
        const url = await getCustomBackgroundUrl();
        if (url) {
          this.ctx.renderer.setScene("custom", { fadeMs: 900, customImageUrl: url });
          return;
        }
      } catch {
        /* fall through to the song scene */
      }
      this.ctx.renderer.setScene(song.meta.scene, { fadeMs: 900 });
    } else {
      this.ctx.renderer.setScene(bg === "song" || !bg ? song.meta.scene : bg, { fadeMs: 900 });
    }
  }

  // ---------------------------------------------------------------- HUD
  private buildHud(song: LoadedSong, chart: ParsedChart): void {
    const m = song.meta;
    const ref = m.charts.find((c) => c.difficulty === this.params.difficulty);
    this.progressFill = h("span", { class: "lm-hud__progress-fill" });
    this.scoreDim = h("span", { class: "lm-hud__score-dim" }, "0.000.00");
    this.scoreVal = h("span", { class: "lm-hud__score-val" }, "0");
    this.accEl = h("span", { class: "lm-hud__acc lm-num" }, fmtAcc(100));
    this.comboNum = h("span", { class: "lm-hud__combo-num lm-num" }, "0");
    this.comboWrap = h("div", { class: "lm-hud__combo is-hidden" }, this.comboNum, h("span", { class: "lm-hud__combo-label" }, tr("play.combo")));
    this.judgeText = h("span", { class: "lm-hud__judge-text" });
    this.judgeTiming = h("span", { class: "lm-hud__judge-timing" });
    this.judgeWrap = h("div", { class: "lm-hud__judge" }, this.judgeText, this.judgeTiming);
    const pauseBtn = iconButton("pause", tr("play.pause"), () => this.pause(), "lm-hud__pause", "back");

    this.hud = h(
      "div",
      { class: "lm-hud" },
      h("div", { class: "lm-hud__progress" }, this.progressFill),
      h(
        "div",
        { class: "lm-hud__song" },
        cover(song.coverUrl, "lm-hud__cover"),
        h(
          "div",
          { class: "lm-hud__song-text" },
          h("span", { class: "lm-hud__title" }, m.title),
          h("span", { class: "lm-hud__badges" }, diffBadge(this.params.difficulty, ref?.level ?? chart.def.level), this.params.autoplay ? h("span", { class: "lm-hud__auto" }, icon("robot"), tr("play.autoplay")) : null),
        ),
      ),
      h(
        "div",
        { class: "lm-hud__right" },
        h("div", { class: "lm-hud__score" }, h("span", { class: "lm-hud__score-num lm-num" }, this.scoreDim, this.scoreVal), h("span", { class: "lm-hud__acc-row" }, h("span", { class: "lm-micro" }, tr("play.accuracy")), this.accEl)),
        pauseBtn,
      ),
      this.comboWrap,
      this.judgeWrap,
    );

    this.intro = h(
      "div",
      { class: "lm-play__intro" },
      cover(song.coverUrl, "lm-play__intro-cover"),
      h(
        "div",
        { class: "lm-play__intro-text" },
        h("span", { class: "lm-jp lm-play__intro-jp" }, `${tr("play.prepare.jp")} · ${tr("play.prepare")}`),
        h("span", { class: "lm-play__intro-title" }, m.title),
        h("span", { class: "lm-play__intro-artist" }, m.artist),
        h("span", { class: "lm-play__intro-badges" }, diffBadge(this.params.difficulty, ref?.level ?? chart.def.level), h("span", { class: "lm-lanes" }, tr("ui.lanes.long", { n: chart.lanes }))),
      ),
    );
    this.countEl = h("div", { class: "lm-play__count lm-num", "aria-live": "assertive" });
    this.bannerEl = h("div", { class: "lm-play__banner" });
    this.pauseEl = this.buildPause(song);
    this.el.append(this.hud, this.intro, this.countEl, this.bannerEl, this.pauseEl);

    // restartable HUD animations (no allocations per hit)
    const d = dist(1);
    this.judgeAnim = makeAnim(
      this.judgeWrap,
      [
        { opacity: 0, transform: `translate(-50%,-50%) scale(${1 + 0.35 * d})` },
        { opacity: 1, transform: "translate(-50%,-50%) scale(1)", offset: 0.18 },
        { opacity: 1, transform: "translate(-50%,-50%) scale(1)", offset: 0.7 },
        { opacity: 0, transform: `translate(-50%,calc(-50% - ${0.6 * d}rem)) scale(0.96)` },
      ],
      560,
      "linear",
    );
    this.comboAnim = makeAnim(
      this.comboNum,
      [{ transform: `scale(${1 + 0.16 * d})` }, { transform: "scale(1)" }],
      180,
      EASE.out,
    );
    this.countAnim = makeAnim(
      this.countEl,
      [
        { opacity: 0, transform: `translate(-50%,-50%) scale(${1 + 0.6 * d})` },
        { opacity: 1, transform: "translate(-50%,-50%) scale(1)", offset: 0.25 },
        { opacity: 1, transform: "translate(-50%,-50%) scale(1)", offset: 0.7 },
        { opacity: 0, transform: `translate(-50%,-50%) scale(${1 - 0.2 * d})` },
      ],
      560,
      EASE.out,
    );
  }

  private buildPause(song: LoadedSong): HTMLElement {
    return h(
      "div",
      { class: "lm-pause", "aria-hidden": "true" },
      h("div", { class: "lm-pause__backdrop" }),
      h(
        "div",
        { class: "lm-pause__panel lm-panel lm-edge", role: "dialog", "aria-label": tr("play.paused") },
        h("span", { class: "lm-jp lm-pause__jp" }, tr("play.paused.jp")),
        h("h2", { class: "lm-pause__title" }, tr("play.paused")),
        h("p", { class: "lm-pause__song" }, song.meta.title),
        h(
          "div",
          { class: "lm-pause__actions" },
          button({ label: tr("play.resume"), icon: "play", variant: "primary", size: "lg", sound: "confirm", onClick: () => this.resumeWithCountdown() }),
          button({ label: tr("play.restart"), icon: "restart", variant: "glass", size: "lg", onClick: () => void this.restartPlay() }),
          button({ label: tr("play.quit"), icon: "exit", variant: "glass", size: "lg", sound: "back", onClick: () => this.quit() }),
        ),
      ),
    );
  }

  private showError(err: unknown): void {
    sfx("ui-error");
    const box = h(
      "div",
      { class: "lm-play__error lm-panel lm-edge", "data-in": "scale" },
      icon("info"),
      h("h2", null, tr("play.error")),
      h("p", null, tr("play.error.hint")),
      h("code", null, err instanceof Error ? err.message : String(err)),
      button({ label: tr("ui.back"), icon: "back", variant: "primary", sound: "back", onClick: () => this.quit() }),
    );
    this.el.append(box);
  }

  // ---------------------------------------------------------------- lifecycle
  protected override async animateIn(from: ScreenId | null): Promise<void> {
    await super.animateIn(from);
    if (!this.ctrl || !this.alive) return;
    const d = dist(1);
    void anim(this.intro, [{ opacity: 0, transform: `translate3d(-50%,calc(-50% + ${1.4 * d}rem),0)` }, { opacity: 1, transform: "translate3d(-50%,-50%,0)" }], {
      duration: 700,
      easing: EASE.out,
      fill: "both",
    });
    // Do not block the router (input stays locked until enter resolves): decode + start in background.
    const ctrl = this.ctrl;
    void ctrl.start().then(
      () => {
        if (this.alive && this.ctrl === ctrl) this.started = true;
      },
      (err: unknown) => {
        console.error("[ui] áudio da música falhou", err);
        if (this.alive) this.showError(err);
      },
    );
  }

  update(dt: number): void {
    const ctrl = this.ctrl;
    if (!ctrl || !this.started) return;
    const f = ctrl.tick();
    this.ctx.renderer.setPlayFrame(f);

    this.placeHud();

    // intro card: leave ~0.9 s before the first note
    if (!this.introHidden && this.chart && f.visualMs > this.chart.firstNoteMs - 900) this.hideIntro();

    const sc = f.score;
    // score roll
    const target = sc.score;
    if (this.dispScore !== target) {
      const k = 1 - Math.exp(-dt / 90);
      this.dispScore += (target - this.dispScore) * k;
      if (Math.abs(target - this.dispScore) < 1) this.dispScore = target;
      const si = Math.round(this.dispScore);
      if (si !== this.lastScoreInt) {
        this.lastScoreInt = si;
        const [dim, val] = scoreParts(si);
        setText(this.scoreDim, dim);
        setText(this.scoreVal, val);
      }
    }
    const acc = sc.judged > 0 ? Math.round(sc.accuracy * 100) : 10000;
    if (acc !== this.lastAcc) {
      this.lastAcc = acc;
      this.accEl.textContent = fmtAcc(acc / 100);
    }
    if (sc.combo !== this.lastCombo) {
      const prev = this.lastCombo;
      this.lastCombo = sc.combo;
      this.comboNum.textContent = String(sc.combo);
      const show = sc.combo >= 2;
      if (show !== !this.comboWrap.classList.contains("is-hidden")) this.comboWrap.classList.toggle("is-hidden", !show);
      if (show && sc.combo > prev && this.comboAnim && motion() > 0) restart(this.comboAnim);
      if (show && sc.combo % 100 === 0 && sc.combo > prev) this.milestone();
      if (this.bx) this.beatrixCombo(sc.combo, prev);
    }
    const pq = Math.round(f.progress * 400);
    if (pq !== this.lastProgress) {
      this.lastProgress = pq;
      this.progressFill.style.transform = `scaleX(${(pq / 400).toFixed(4)})`;
    }
    // app may pause the controller (audio focus loss) — reflect it
    if (ctrl.paused && !this.pausedUi && !this.counting && !this.finished) this.showPause();
  }

  private placeHud(): void {
    let l: LaneLayout | null = null;
    try {
      l = this.ctx.renderer.laneLayout();
    } catch {
      l = null;
    }
    const W = innerWidth;
    const H = innerHeight;
    const valid = !!l && l.width > 0 && l.hitLineY > 0;
    const cx = valid ? l!.left + l!.width / 2 : W / 2;
    const hy = valid ? l!.hitLineY : H * 0.86;
    const key = `${Math.round(cx)}|${Math.round(hy)}|${W}|${H}`;
    if (key === this.layoutKey) return;
    this.layoutKey = key;
    this.hud.style.setProperty("--cx", `${cx}px`);
    this.hud.style.setProperty("--combo-y", `${Math.round(hy * 0.4)}px`);
    this.hud.style.setProperty("--judge-y", `${Math.round(hy * 0.66)}px`);
    if (valid) this.hud.style.setProperty("--lanes-w", `${l!.width}px`);
    if (this.bx) this.placeBeatrix(valid ? l!.left : W / 2, W, H);
  }

  /**
   * Beatrix stands in the free strip left of the lanes, under the song card. Runs only when
   * the lane layout changes (one layout read). Hidden when the strip is too narrow (e.g. 6 lanes
   * on a narrow phone): she must never reach the lanes, notes, hit line, judgement or HUD.
   */
  private placeBeatrix(laneLeft: number, _W: number, H: number): void {
    const bx = this.bx!;
    const rem = parseFloat(getComputedStyle(document.documentElement).fontSize) || 10;
    const card = this.hud.querySelector(".lm-hud__song")?.getBoundingClientRect();
    const left = card ? card.left : 2.8 * rem;
    const top = (card ? card.bottom : H * 0.28) + 0.8 * rem;
    // the lanes flare a little below the hit line, and hit bursts spill past the edge lane
    const right = laneLeft - 0.04 * H - 1.4 * rem;
    const aspect = IDLE_ART.w / BUST_H;
    const height = Math.floor(Math.min(H - top, (right - left) / aspect, H * 0.6));
    // big enough to read as a character (and not a smudge), small enough to stay in the strip
    const ok = right - left >= 100 && height >= 120;
    bx.el.classList.toggle("is-off", !ok);
    if (!ok) return;
    bx.el.style.left = `${Math.round(left)}px`;
    bx.el.style.height = `${height}px`;
  }

  /** Idle normally, FEVER from combo 50, MISS for 0.8 s when a combo of 10+ breaks. */
  private beatrixCombo(combo: number, prev: number): void {
    const bx = this.bx!;
    const fever = combo >= 50;
    if (fever !== this.bxFever) {
      this.bxFever = fever;
      bx.setBase(fever ? "fever" : "idle");
    }
    if (combo < prev && prev >= 10) bx.pose("miss", 800);
  }

  private hideIntro(): void {
    this.introHidden = true;
    void anim(this.intro, [{ opacity: 1, transform: "translate3d(-50%,-50%,0)" }, { opacity: 0, transform: `translate3d(-50%,calc(-50% - ${1 * dist(1)}rem),0) scale(.98)` }], {
      duration: 420,
      easing: EASE.in,
      fill: "forwards",
    });
  }

  private onGameEvent = (e: GameEvent): void => {
    this.ctx.renderer.effect(e);
    if (e.kind !== "judge") return;
    const j = e.judgement;
    if (!e.tail && j !== "miss") this.stats.add(e.deltaMs);
    // judgement text
    this.judgeWrap.dataset.j = j;
    this.judgeText.textContent = JUDGE_TEXT[j];
    let timing = "";
    if (this.showTiming && j !== "perfect" && j !== "miss" && Number.isFinite(e.deltaMs)) timing = e.deltaMs < 0 ? tr("play.early") : tr("play.late");
    if (this.judgeTiming.textContent !== timing) {
      this.judgeTiming.textContent = timing;
      this.judgeTiming.dataset.t = e.deltaMs < 0 ? "early" : "late";
    }
    if (this.judgeAnim) restart(this.judgeAnim);
    // haptics: light on hits, none on misses
    if (j !== "miss" && !this.params.autoplay) haptic(e.noteType === "big" ? 14 : 7, e.noteType === "big" ? 0.9 : 0.35);
  };

  private milestone(): void {
    if (!allowFlash()) return;
    this.comboWrap.animate(
      [
        { opacity: 0, transform: "scale(0.6)" },
        { opacity: 1, transform: "scale(1.1)", offset: 0.3 },
        { opacity: 0, transform: "scale(1.5)" },
      ],
      { duration: 700, easing: EASE.out, pseudoElement: "::after" },
    );
  }

  // ---------------------------------------------------------------- pause
  private pause(): void {
    if (!this.ctrl || !this.started || this.finished) return;
    if (this.counting) {
      this.cancelCountdown();
    }
    this.ctrl.pause();
    this.showPause();
  }

  private showPause(): void {
    if (this.pausedUi) return;
    this.pausedUi = true;
    sfx("ui-open");
    this.pauseEl.classList.add("is-open");
    this.pauseEl.setAttribute("aria-hidden", "false");
    const panel = this.pauseEl.querySelector(".lm-pause__panel")!;
    void anim(this.pauseEl.querySelector(".lm-pause__backdrop")!, [{ opacity: 0 }, { opacity: 1 }], { duration: 220 });
    void anim(panel, [{ opacity: 0, transform: `translate3d(0,${1.4 * dist(1)}rem,0) scale(.97)` }, { opacity: 1, transform: "none" }], { duration: 380, easing: EASE.out });
  }

  private hidePause(): void {
    this.pausedUi = false;
    this.pauseEl.classList.remove("is-open");
    this.pauseEl.setAttribute("aria-hidden", "true");
  }

  private resumeWithCountdown(): void {
    if (!this.ctrl || this.counting) return;
    this.hidePause();
    this.counting = true;
    this.el.classList.add("is-counting");
    let n = 3;
    const step = (): void => {
      if (!this.alive || !this.counting) return;
      if (n === 0) {
        this.counting = false;
        this.el.classList.remove("is-counting");
        this.countEl.textContent = "";
        this.ctrl?.resume();
        return;
      }
      this.countEl.textContent = String(n);
      if (this.countAnim) restart(this.countAnim);
      sfx("count");
      n--;
      this.countTimer = window.setTimeout(step, 600);
    };
    step();
  }

  private cancelCountdown(): void {
    this.counting = false;
    this.el.classList.remove("is-counting");
    clearTimeout(this.countTimer);
    this.countEl.textContent = "";
  }

  private async restartPlay(): Promise<void> {
    if (!this.ctrl) return;
    this.hidePause();
    this.cancelCountdown();
    this.stats = new HitErrorStats();
    this.dispScore = 0;
    this.lastScoreInt = this.lastAcc = this.lastCombo = this.lastProgress = -1;
    // the score roll only writes when the target moves: put the HUD back to 0 now
    const [dim, val] = scoreParts(0);
    setText(this.scoreDim, dim);
    setText(this.scoreVal, val);
    this.lastScoreInt = 0;
    this.introHidden = false;
    this.finished = false;
    this.bxFever = false;
    this.bx?.setBase("idle");
    this.bx?.pose("idle");
    void anim(this.intro, [{ opacity: 0 }, { opacity: 1 }], { duration: 400, fill: "both" });
    await this.ctrl.restart();
  }

  private quit(): void {
    this.cancelCountdown();
    void this.go("library", { songId: this.params.songId }, "slide-right");
  }

  private onFinish = (r: PlayResult): void => {
    if (this.finished) return;
    this.finished = true;
    const ctx = this.ctx;
    try {
      ctx.session.lastRecord = r.autoplay ? undefined : ctx.records.submit(r);
    } catch (err) {
      console.error("[ui] falha ao salvar o recorde", err);
      ctx.session.lastRecord = undefined;
    }
    ctx.session.lastResult = r;
    uiState.lastPlay = { songId: r.songId, difficulty: r.difficulty, autoplay: r.autoplay };
    const hist = new Uint16Array((2 * HIST_RANGE_MS) / HIST_BIN_MS);
    const src = this.stats.histogram;
    for (let i = 0; i < hist.length && i < src.length; i++) hist[i] = src[i]!;
    uiState.hitStats = {
      songId: r.songId,
      playedAt: r.playedAt,
      count: this.stats.count,
      mean: this.stats.mean,
      std: this.stats.std,
      fast: this.stats.fast,
      slow: this.stats.slow,
      histogram: hist,
    };
    void this.finishBanner(r);
  };

  private async finishBanner(r: PlayResult): Promise<void> {
    const kind = r.allPerfect ? "ap" : r.fullCombo ? "fc" : "clear";
    this.bannerEl.dataset.kind = kind;
    this.bannerEl.replaceChildren(
      h("span", { class: "lm-play__banner-line" }),
      h("span", { class: "lm-play__banner-text" }, tr(kind === "ap" ? "play.allPerfect" : kind === "fc" ? "play.fullCombo" : "play.clear")),
      h("span", { class: "lm-play__banner-line" }),
    );
    this.bannerEl.classList.add("is-on");
    if (kind !== "clear") sfx("result-rank", 0.7);
    void anim(this.bannerEl, [{ opacity: 0, transform: `translate(-50%,-50%) scale(${1 + 0.3 * dist(1)})` }, { opacity: 1, transform: "translate(-50%,-50%) scale(1)" }], {
      duration: 520,
      easing: EASE.back,
      fill: "both",
    });
    await wait(kind === "clear" ? 1100 : 1700);
    if (!this.alive) return;
    void this.go("results", undefined, "particles");
  }

  override onBack(): boolean {
    if (!this.ctrl || this.finished) return true;
    if (this.pausedUi) this.resumeWithCountdown();
    else if (!this.counting) this.pause();
    return true;
  }

  override exit(to: ScreenId): Promise<void> {
    return super.exit(to);
  }

  protected override teardown(): void {
    this.cancelCountdown();
    closeAllOverlays();
    for (const f of this.offs2.splice(0)) f();
    const ctx = this.ctx;
    if (this.ctrl) {
      try {
        ctx.renderer.endPlay();
      } catch (err) {
        console.warn("[ui] endPlay", err);
      }
      this.ctrl.dispose();
      this.ctrl = null;
    }
    try {
      ctx.platform.keepScreenOn(false);
    } catch {
      /* ignore */
    }
    this.judgeAnim = this.comboAnim = this.countAnim = null;
    this.bx?.destroy();
    this.bx = null;

    this.chart = null;
  }
}

export function visualOptions(s: Readonly<Settings>): PlayVisualOptions {
  return {
    shapes: { ...s.visuals.shapes },
    colors: noteColors(s),
    hitEffect: s.visuals.hitEffect,
    hitLine: s.visuals.hitLine,
    noteScale: s.visuals.noteScale,
    laneCover: s.gameplay.laneCover,
    intensity: s.accessibility.reduceMotion ? Math.min(0.25, s.visuals.animationIntensity) : s.visuals.animationIntensity,
  };
}
