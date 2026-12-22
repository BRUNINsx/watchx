/**
 * Results: cinematic reveal — score roll-up, judgement bars, rank slam with
 * burst, performance stars, new record, hit-error histogram (mean, UR,
 * FAST/SLOW) and the suggested audio offset.
 */
import type { ScreenId } from "../../contracts";
import type { Judgement, PlayResult } from "../../core/types";
import { JUDGEMENTS } from "../../core/types";
import { diffBadge, fcBadge, rankLetter, starRow } from "../components/badges";
import { button } from "../components/controls";
import { cover, h, wait } from "../components/dom";
import { sfx } from "../components/feedback";
import { fmtAcc, fmtInt, fmtMs, fmtSpeed } from "../components/format";
import { icon } from "../components/icons";
import { allowFlash, anim, dist, EASE, isReducedMotion } from "../components/motion";
import { toast } from "../components/overlay";
import { HIST_BIN_MS, HIST_RANGE_MS, uiState, type HitStatsSnapshot } from "../components/shared";
import { tr } from "../strings";
import { BEATRIX, createBeatrix, type BeatrixHandle, type BeatrixPose } from "../character/beatrix";
import { BaseScreen } from "./base";

const J_COLOR: Record<Judgement, string> = {
  perfect: "#FFE17A",
  great: "#3CF2FF",
  good: "#74FFBF",
  bad: "#FF9A4D",
  miss: "#B97A8A",
};
const MIN_HITS_FOR_OFFSET = 30;

export class ResultsScreen extends BaseScreen {
  private r: PlayResult | null = null;
  private skip = false;
  private scoreEl!: HTMLElement;
  private stage!: HTMLElement;
  private rankEl!: HTMLElement;
  private rays!: HTMLElement;
  private starsEl!: HTMLElement;
  private badgesEl!: HTMLElement;
  private recordEl!: HTMLElement;
  private bars: { fill: HTMLElement; count: HTMLElement; n: number }[] = [];
  private histCanvas!: HTMLCanvasElement;
  private stats: HitStatsSnapshot | null = null;
  private rafRoll = 0;
  /** Beatrix reacting to the result (behind the rank, enters with the rank slam). */
  private bx: BeatrixHandle | null = null;

  protected build(): void {
    const ctx = this.ctx;
    const r = ctx.session.lastResult ?? null;
    this.r = r;
    this.skip = false;
    this.el.classList.add("lm-vignette");
    ctx.renderer.setDim(0.55, 900);
    if (!r) {
      this.el.append(
        h(
          "div",
          { class: "lm-res__none lm-panel lm-edge", "data-in": "scale" },
          h("strong", null, tr("res.none")),
          button({ label: tr("res.library"), icon: "library", variant: "primary", onClick: () => void this.go("library", undefined, "slide-right") }),
        ),
      );
      return;
    }
    const song = ctx.library.byId(r.songId);
    const ref = song?.meta.charts.find((c) => c.difficulty === r.difficulty);
    const st = uiState.hitStats;
    this.stats = st && st.songId === r.songId && st.playedAt === r.playedAt ? st : null;
    const rec = ctx.session.lastRecord;

    // ------------------------------------------------ left: rank stage
    this.rays = h("span", { class: "lm-res__rays", "aria-hidden": "true" });
    this.rankEl = rankLetter(r.rank, "lm-res__rank");
    this.starsEl = starRow(r.stars, 5, "lm-res__stars");
    this.badgesEl = h(
      "div",
      { class: "lm-res__badges" },
      r.allPerfect ? fcBadge("ap", true) : r.fullCombo ? fcBadge("fc", true) : null,
      r.autoplay ? h("span", { class: "lm-res__auto" }, icon("robot"), tr("play.autoplay")) : null,
    );
    const pose: BeatrixPose = r.allPerfect || r.fullCombo ? "victory" : r.rank === "D" || r.rank === "C" ? "miss" : "ready";
    this.bx = createBeatrix({ frame: "solo", poses: [pose], cls: "lm-res__bx" });
    this.bx.el.style.opacity = "0";
    // same eye line for every pose (VICTORY's raised keytar would otherwise push her face down)
    const eye = BEATRIX[pose].eye[1] / BEATRIX[pose].h;
    if (eye > 0.19) this.bx.el.style.top = `${(-(eye - 0.19) * 100).toFixed(2)}%`;
    this.stage = h(
      "section",
      { class: `lm-res__stage lm-res__stage--${r.rank.toLowerCase()} has-bx` },
      h("span", { class: "lm-res__halo", "aria-hidden": "true" }),
      this.rays,
      // visually hidden while Beatrix stands there (kept for screen readers)
      h("span", { class: "lm-micro lm-res__ranklabel", "data-lm-ignore": "" }, tr("res.rank")),
      this.rankEl,
      this.starsEl,
      this.badgesEl,
    );

    // ------------------------------------------------ right: details
    const head = h(
      "header",
      { class: "lm-res__head", "data-in": "down" },
      song ? cover(song.coverUrl, "lm-res__cover") : null,
      h(
        "div",
        { class: "lm-res__song" },
        h("span", { class: "lm-jp lm-res__jp" }, `${tr("res.jp")} · ${tr("res.title")}`),
        h("span", { class: "lm-res__title" }, song?.meta.title ?? r.songId),
        h(
          "span",
          { class: "lm-res__meta" },
          diffBadge(r.difficulty, ref?.level),
          h("span", { class: "lm-lanes" }, tr("ui.lanes", { n: r.lanes })),
          h("span", { class: "lm-res__speed" }, icon("bolt"), tr("res.speed", { v: fmtSpeed(r.speed) })),
        ),
      ),
    );

    this.scoreEl = h("span", { class: "lm-res__score lm-num" }, "0");
    this.recordEl = h("div", { class: "lm-res__record" });
    this.fillRecord(r, rec);
    const scoreBlock = h(
      "div",
      { class: "lm-res__scoreblock", "data-in": "up" },
      h("span", { class: "lm-micro" }, tr("res.score")),
      this.scoreEl,
      this.recordEl,
    );

    const statsRow = h(
      "div",
      { class: "lm-res__stats", "data-in": "up" },
      stat(tr("res.accuracy"), fmtAcc(r.accuracy)),
      stat(tr("res.maxCombo"), `${fmtInt(r.maxCombo)}`, `/ ${fmtInt(r.total)}`),
    );

    const total = Math.max(1, JUDGEMENTS.reduce((s, j) => s + r.counts[j], 0));
    this.bars = [];
    const barsEl = h(
      "div",
      { class: "lm-res__bars", "data-in": "up" },
      JUDGEMENTS.map((j) => {
        const fill = h("span", { class: "lm-jbar__fill", style: `--c:${J_COLOR[j]};transform:scaleX(0)` });
        const count = h("span", { class: "lm-jbar__count lm-num" }, "0");
        this.bars.push({ fill, count, n: r.counts[j] });
        fill.dataset.p = String(r.counts[j] / total);
        return h("div", { class: `lm-jbar lm-jbar--${j}` }, h("span", { class: "lm-jbar__name" }, tr(`judge.${j}`)), h("span", { class: "lm-jbar__track" }, fill), count);
      }),
    );

    const timing = this.buildTiming(r);

    const actions = h(
      "div",
      { class: "lm-res__actions", "data-in": "up" },
      button({
        label: tr("res.retry"),
        icon: "restart",
        variant: "glass",
        size: "lg",
        sound: "start",
        onClick: () => void this.go("play", { songId: r.songId, difficulty: r.difficulty, autoplay: r.autoplay }, "zoom"),
      }),
      button({
        label: tr("res.library"),
        icon: "library",
        variant: "primary",
        size: "lg",
        sound: "confirm",
        onClick: () => void this.go("library", { songId: r.songId }, "slide-right"),
      }),
    );

    const panel = h(
      "section",
      { class: "lm-res__panel lm-panel lm-edge", "data-in": "right" },
      head,
      h("div", { class: "lm-res__grid" }, h("div", { class: "lm-res__col" }, scoreBlock, statsRow, barsEl), timing),
    );

    this.el.append(
      h("div", { class: "lm-res__bxwrap", "aria-hidden": "true", "data-lm-ignore": "" }, this.bx.el),
      this.stage,
      h("div", { class: "lm-res__main" }, panel, actions),
      h("div", { class: "lm-res__skip lm-micro" }, tr("res.skip")),
    );
    this.listen(this.el, "pointerdown", (e) => {
      if ((e.target as Element).closest("button")) return;
      this.skip = true;
    });
  }

  private fillRecord(r: PlayResult, rec: typeof this.ctx.session.lastRecord): void {
    if (r.autoplay) {
      this.recordEl.append(h("span", { class: "lm-res__recline" }, icon("robot"), tr("res.autoplay")));
      return;
    }
    if (!rec) return;
    if (rec.newBest) {
      const prev = rec.previous?.bestScore;
      this.recordEl.append(
        h("span", { class: "lm-res__newrec" }, h("span", { class: "lm-jp" }, tr("res.newRecord.jp")), tr("res.newRecord")),
        prev !== undefined
          ? h("span", { class: "lm-res__delta lm-num" }, `+${fmtInt(r.score - prev)}`, h("span", { class: "lm-muted" }, ` · ${tr("res.prevBest", { score: fmtInt(prev) })}`))
          : h("span", { class: "lm-res__delta" }, tr("res.firstClear")),
      );
      this.recordEl.classList.add("is-new");
    } else {
      const best = rec.current.bestScore;
      this.recordEl.append(
        h("span", { class: "lm-res__recline lm-num" }, icon("trophy"), tr("res.noRecord", { score: fmtInt(best) }), h("span", { class: "lm-res__minus" }, ` (−${fmtInt(best - r.score)})`)),
      );
    }
  }

  private buildTiming(r: PlayResult): HTMLElement {
    const st = this.stats;
    const hits = st ? st.count : r.counts.perfect + r.counts.great + r.counts.good + r.counts.bad;
    const mean = st && Number.isFinite(st.mean) ? st.mean : r.meanOffsetMs;
    const std = st && Number.isFinite(st.std) ? st.std : r.hitErrorStdMs;
    const fast = st?.fast;
    const slow = st?.slow;
    this.histCanvas = h("canvas", { class: "lm-res__hist", "aria-hidden": "true" });
    const tendency = !Number.isFinite(mean) ? "" : Math.abs(mean) < 6 ? tr("res.tendency.ok") : mean < 0 ? tr("res.tendency.early") : tr("res.tendency.late");
    const canApply = !r.autoplay && hits >= MIN_HITS_FOR_OFFSET && Number.isFinite(mean) && Math.abs(mean) >= 3;
    const suggested = Math.round(mean);
    const applyBtn = canApply
      ? button({
          label: tr("res.applyOffset", { v: suggested > 0 ? `+${suggested}` : String(suggested) }),
          icon: "target",
          variant: "glass",
          size: "sm",
          cls: "lm-res__apply",
          onClick: () => {
            const cur = this.ctx.settings.get().gameplay.audioOffsetMs;
            const v = Math.max(-500, Math.min(500, Math.round(cur + mean)));
            this.ctx.settings.update({ gameplay: { audioOffsetMs: v } });
            toast(tr("res.applyOffset.done", { v: v > 0 ? `+${v}` : String(v) }), "target");
            applyBtn!.disabled = true;
          },
        })
      : null;
    return h(
      "div",
      { class: "lm-res__timing", "data-in": "up" },
      h("div", { class: "lm-res__timing-head" }, h("span", { class: "lm-micro" }, tr("res.hitError")), h("span", { class: "lm-res__tendency" }, tendency)),
      h("div", { class: "lm-res__histwrap" }, this.histCanvas),
      h(
        "div",
        { class: "lm-res__fs" },
        h("span", { class: "lm-res__hist-l" }, tr("res.fast"), h("b", { class: "lm-num" }, fast !== undefined ? fmtInt(fast) : "—")),
        h("span", { class: "lm-res__hist-r" }, h("b", { class: "lm-num" }, slow !== undefined ? fmtInt(slow) : "—"), tr("res.slow")),
      ),
      h(
        "div",
        { class: "lm-res__tstats" },
        tstat(tr("res.mean"), fmtMs(mean)),
        tstat(tr("res.ur"), Number.isFinite(std) ? (std * 10).toFixed(1).replace(".", ",") : "—"),
      ),
      applyBtn ?? (!r.autoplay && hits < MIN_HITS_FOR_OFFSET ? h("div", { class: "lm-res__need" }, tr("res.applyOffset.need")) : null),
    );
  }

  private drawHistogram(progress = 1): void {
    const c = this.histCanvas;
    const r = this.r;
    if (!c || !r) return;
    const rect = c.getBoundingClientRect();
    if (rect.width < 4 || rect.height < 4) return;
    const dpr = Math.min(2, devicePixelRatio || 1);
    const W = Math.round(rect.width * dpr);
    const H = Math.round(rect.height * dpr);
    if (c.width !== W || c.height !== H) {
      c.width = W;
      c.height = H;
    }
    const g = c.getContext("2d");
    if (!g) return;
    g.clearRect(0, 0, W, H);
    const bins = (2 * HIST_RANGE_MS) / HIST_BIN_MS;
    let data: number[];
    if (this.stats && this.stats.count > 0) data = Array.from(this.stats.histogram);
    else {
      // approximate from mean/std when per-hit data is not available
      const m = Number.isFinite(r.meanOffsetMs) ? r.meanOffsetMs : 0;
      const s = Math.max(4, Number.isFinite(r.hitErrorStdMs) ? r.hitErrorStdMs : 20);
      data = Array.from({ length: bins }, (_, i) => {
        const x = -HIST_RANGE_MS + (i + 0.5) * HIST_BIN_MS;
        return Math.exp(-((x - m) ** 2) / (2 * s * s));
      });
    }
    const max = Math.max(1e-6, ...data);
    // judgement windows backdrop
    const win: [number, string][] = [
      [150, "rgba(255,154,77,0.07)"],
      [108, "rgba(116,255,191,0.08)"],
      [83, "rgba(60,242,255,0.09)"],
      [42, "rgba(255,225,122,0.12)"],
    ];
    const xOf = (ms: number): number => ((ms + HIST_RANGE_MS) / (2 * HIST_RANGE_MS)) * W;
    for (const [w, col] of win) {
      g.fillStyle = col;
      g.fillRect(xOf(-w), 0, xOf(w) - xOf(-w), H);
    }
    const bw = W / bins;
    for (let i = 0; i < bins; i++) {
      const v = (data[i]! / max) * progress;
      if (v <= 0) continue;
      const x0 = -HIST_RANGE_MS + i * HIST_BIN_MS;
      const ax = Math.abs(x0 + HIST_BIN_MS / 2);
      g.fillStyle = ax <= 42 ? "#FFE17A" : ax <= 83 ? "#3CF2FF" : ax <= 108 ? "#74FFBF" : "#FF9A4D";
      const bh = Math.max(1, v * (H - 4 * dpr));
      g.globalAlpha = 0.9;
      g.fillRect(i * bw + bw * 0.12, H - bh, bw * 0.76, bh);
    }
    g.globalAlpha = 1;
    g.fillStyle = "rgba(255,255,255,0.75)";
    g.fillRect(W / 2 - dpr * 0.5, 0, dpr, H);
    const m = this.stats?.mean ?? r.meanOffsetMs;
    if (Number.isFinite(m)) {
      g.fillStyle = "#FF4FA3";
      g.fillRect(xOf(Math.max(-HIST_RANGE_MS, Math.min(HIST_RANGE_MS, m))) - dpr, 0, 2 * dpr, H);
    }
  }

  protected override async animateIn(from: ScreenId | null): Promise<void> {
    const base = super.animateIn(from);
    // the reveal runs on its own so the router unlocks input (tap to skip) right away
    void this.reveal();
    await Promise.race([base, wait(450)]);
  }

  private async reveal(): Promise<void> {
    const r = this.r;
    if (!r) return;
    const quick = isReducedMotion();
    this.rankEl.style.opacity = "0";
    this.starsEl.style.opacity = "0";
    this.badgesEl.style.opacity = "0";
    this.drawHistogram(quick ? 1 : 0);

    // score roll-up (1.1 s, ease-out), skippable
    if (!this.skip) sfx("result-reveal");
    const t0 = performance.now();
    const dur = quick ? 1 : 1100;
    await new Promise<void>((resolve) => {
      const step = (): void => {
        if (!this.alive) return resolve();
        const p = this.skip ? 1 : Math.min(1, (performance.now() - t0) / dur);
        const e = 1 - Math.pow(1 - p, 3);
        this.scoreEl.textContent = fmtInt(r.score * e);
        this.drawHistogram(e);
        if (p < 1) this.rafRoll = requestAnimationFrame(step);
        else resolve();
      };
      this.rafRoll = requestAnimationFrame(step);
    });
    // judgement bars
    this.bars.forEach((b, i) => {
      void anim(b.fill, [{ transform: "scaleX(0)" }, { transform: `scaleX(${b.fill.dataset.p})` }], {
        duration: this.skip ? 1 : 700,
        delay: this.skip ? 0 : i * 70,
        easing: EASE.out,
        fill: "forwards",
        essential: true,
      });
      b.count.textContent = fmtInt(b.n);
    });
    this.el.querySelector(".lm-res__skip")?.classList.add("is-gone");
    if (!this.skip && !quick) await wait(260);
    if (!this.alive) return;
    this.slamRank();
  }

  private slamRank(): void {
    const d = dist(1);
    this.rankEl.style.opacity = "";
    sfx("result-rank");
    void anim(this.rankEl, [{ opacity: 0, transform: `scale(${1 + 1.6 * d}) rotate(${-6 * d}deg)` }, { opacity: 1, transform: "scale(1) rotate(0)", offset: 0.55 }, { transform: `scale(${1 - 0.04 * d})`, offset: 0.75 }, { transform: "scale(1)" }], {
      duration: 640,
      easing: EASE.out,
    });
    if (allowFlash()) {
      const flash = h("span", { class: "lm-res__burst", "aria-hidden": "true" });
      this.stage.appendChild(flash);
      void anim(flash, [{ opacity: 0.9, transform: "translate(-50%,-50%) scale(0.2)" }, { opacity: 0, transform: "translate(-50%,-50%) scale(1.6)" }], {
        duration: 800,
        delay: 300,
        easing: EASE.out,
        fill: "both",
        essential: true,
      }).then(() => flash.remove());
    }
    void anim(this.rays, [{ opacity: 0, transform: "scale(.6)" }, { opacity: 1, transform: "scale(1)" }], { duration: 900, delay: 300, easing: EASE.out, fill: "both" });
    if (this.bx) {
      const bxEl = this.bx.el;
      bxEl.style.opacity = "";
      void anim(bxEl, [{ opacity: 0, transform: `translate3d(0,${6 * d}%,0) scale(${1 - 0.05 * d})` }, { opacity: 1, transform: "none" }], {
        duration: 560,
        delay: 180,
        easing: EASE.out,
        fill: "backwards",
        essential: true,
      });
    }
    // stars pop one by one
    this.starsEl.style.opacity = "";
    Array.from(this.starsEl.children).forEach((s, i) => {
      void anim(s, [{ opacity: 0, transform: `scale(${1 - 0.7 * d})` }, { opacity: 1, transform: "scale(1)" }], { duration: 420, delay: 520 + i * 110, easing: EASE.back });
    });
    this.badgesEl.style.opacity = "";
    void anim(this.badgesEl, [{ opacity: 0, transform: `translate3d(0,${0.8 * d}rem,0)` }, { opacity: 1, transform: "none" }], { duration: 500, delay: 1000 });
    if (this.recordEl.classList.contains("is-new")) {
      void anim(this.recordEl, [{ opacity: 0, transform: `scale(${1 + 0.2 * d})` }, { opacity: 1, transform: "scale(1)" }], { duration: 520, delay: 700, easing: EASE.back });
    }
  }

  protected override back(): boolean {
    void this.go("library", { songId: this.r?.songId }, "slide-right");
    return true;
  }

  protected override teardown(): void {
    cancelAnimationFrame(this.rafRoll);
    this.bx?.destroy();
    this.bx = null;
    this.bars = [];
    this.r = null;
  }
}

function stat(label: string, value: string, sub?: string): HTMLElement {
  return h("div", { class: "lm-stat" }, h("span", { class: "lm-micro" }, label), h("span", { class: "lm-stat__val lm-num" }, value, sub ? h("small", null, ` ${sub}`) : null));
}

function tstat(label: string, value: string, kind = ""): HTMLElement {
  return h("div", { class: `lm-tstat ${kind ? `lm-tstat--${kind}` : ""}` }, h("span", { class: "lm-tstat__label" }, label), h("span", { class: "lm-tstat__val lm-num" }, value));
}
