/** Records: totals, best results per song × difficulty and recent history. */
import type { LoadedSong } from "../../contracts";
import type { PlayResult, RecordEntry } from "../../core/types";
import { DIFFICULTIES } from "../../core/types";
import { diffBadge, diffName, fcBadge, rankLetter, starRow } from "../components/badges";
import { menuScene } from "../components/colors";
import { cover, h } from "../components/dom";
import { fmtAcc, fmtInt, timeAgo } from "../components/format";
import { icon, type IconName } from "../components/icons";
import { tr } from "../strings";
import { BaseScreen } from "./base";

export class RecordsScreen extends BaseScreen {
  protected async build(): Promise<void> {
    const ctx = this.ctx;
    ctx.renderer.setScene(menuScene(this.ctx.renderer), { fadeMs: 900 });
    ctx.renderer.setDim(0.2, 600);
    this.el.classList.add("lm-vignette");
    const songs = await ctx.library.load().catch(() => [] as LoadedSong[]);
    const all = safe(() => ctx.records.all(), [] as RecordEntry[]);
    const history = safe(() => ctx.records.history(14), [] as PlayResult[]);

    // charts that are gone (a rebuilt pack ships fewer difficulties, a deleted import) keep their
    // plays in the total but leave the per-chart tiles, so the tiles match the table below
    const charts = new Set(songs.flatMap((s) => s.meta.charts.map((c) => `${s.meta.id}|${c.difficulty}`)));
    const live = songs.length ? all.filter((r) => charts.has(`${r.songId}|${r.difficulty}`)) : all;
    const plays = all.reduce((s, r) => s + r.plays, 0);
    const fc = live.filter((r) => r.fullCombo).length;
    const ap = live.filter((r) => r.allPerfect).length;
    const stars = live.reduce((s, r) => s + r.bestStars, 0);
    const avg = live.length ? live.reduce((s, r) => s + r.bestAccuracy, 0) / live.length : NaN;

    const summary = h(
      "div",
      { class: "lm-recs__summary" },
      tile("history", tr("rec.plays"), fmtInt(plays)),
      tile("check", tr("rec.cleared"), fmtInt(live.length)),
      tile("sparkle", tr("rec.fc"), fmtInt(fc)),
      tile("starFill", tr("rec.ap"), fmtInt(ap)),
      tile("target", tr("rec.avgAcc"), fmtAcc(avg)),
      tile("trophy", tr("rec.stars"), fmtInt(stars)),
    );

    const bySong = h(
      "section",
      { class: "lm-recs__songs lm-panel lm-edge", "data-in": "left" },
      h("div", { class: "lm-sectitle" }, h("span", null, tr("rec.bySong"))),
      h(
        "div",
        { class: "lm-recs__table lm-scroll" },
        songs.map((s) =>
          h(
            "div",
            { class: "lm-recs__song" },
            h("div", { class: "lm-recs__songhead" }, cover(s.coverUrl, "lm-recs__cover"), h("div", { class: "lm-recs__songtext" }, h("strong", null, s.meta.title), h("span", null, s.meta.artist))),
            h(
              "div",
              { class: "lm-recs__cells" },
              DIFFICULTIES.map((d) => {
                const ref = s.meta.charts.find((c) => c.difficulty === d);
                if (!ref) return null;
                const r = safe(() => ctx.records.get(s.meta.id, d), undefined);
                return h(
                  "div",
                  { class: `lm-rcell lm-rcell--${d} ${r ? "" : "is-empty"}` },
                  h("span", { class: "lm-rcell__diff" }, diffName(d), h("b", null, ref.level)),
                  r
                    ? [
                        rankLetter(r.bestRank, "lm-rcell__rank"),
                        h("span", { class: "lm-rcell__score lm-num" }, fmtInt(r.bestScore)),
                        h("span", { class: "lm-rcell__acc lm-num" }, fmtAcc(r.bestAccuracy)),
                        h("span", { class: "lm-rcell__foot" }, starRow(r.bestStars, 5, "lm-stars--sm"), r.allPerfect ? fcBadge("ap") : r.fullCombo ? fcBadge("fc") : null),
                      ]
                    : h("span", { class: "lm-rcell__none" }, tr("rec.notPlayed")),
                );
              }),
            ),
          ),
        ),
      ),
    );

    const recent = h(
      "section",
      { class: "lm-recs__recent lm-panel lm-edge", "data-in": "right" },
      h("div", { class: "lm-sectitle" }, h("span", null, tr("rec.recent"))),
      history.length
        ? h(
            "div",
            { class: "lm-recs__list lm-scroll" },
            history.map((p) => {
              const s = ctx.library.byId(p.songId);
              return h(
                "div",
                { class: "lm-hist" },
                s ? cover(s.coverUrl, "lm-hist__cover") : h("span", { class: "lm-cover lm-hist__cover" }),
                h(
                  "div",
                  { class: "lm-hist__text" },
                  h("strong", null, s?.meta.title ?? p.songId),
                  h("span", { class: "lm-hist__meta" }, diffBadge(p.difficulty), h("span", null, timeAgo(p.playedAt)), p.autoplay ? icon("robot") : null),
                ),
                h("div", { class: "lm-hist__score" }, h("span", { class: "lm-num" }, fmtInt(p.score)), h("small", { class: "lm-num" }, fmtAcc(p.accuracy))),
                rankLetter(p.rank, "lm-hist__rank"),
              );
            }),
          )
        : h("div", { class: "lm-recs__empty" }, icon("trophy"), h("strong", null, tr("rec.empty")), h("span", null, tr("rec.empty.hint"))),
    );

    this.el.append(this.topbar("rec.title", "rec.jp"), summary, h("main", { class: "lm-recs" }, bySong, recent));
  }
}

function tile(ico: IconName, label: string, value: string): HTMLElement {
  return h("div", { class: "lm-rtile lm-panel", "data-in": "up" }, icon(ico), h("span", { class: "lm-rtile__val lm-num" }, value), h("span", { class: "lm-micro" }, label));
}

function safe<T>(fn: () => T, def: T): T {
  try {
    return fn();
  } catch {
    return def;
  }
}
