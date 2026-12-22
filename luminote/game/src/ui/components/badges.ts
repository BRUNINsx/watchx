/** Difficulty badges, rank letters, star rows, lane and license badges. */
import type { Difficulty, Rank, SongMeta } from "../../core/types";
import { tr } from "../strings";
import { h } from "./dom";
import { icon } from "./icons";

export function diffName(d: Difficulty): string {
  return tr(`diff.${d}`);
}

export function diffBadge(d: Difficulty, level?: number, cls = ""): HTMLElement {
  return h(
    "span",
    { class: `lm-diff lm-diff--${d} ${cls}` },
    h("span", { class: "lm-diff__name" }, diffName(d)),
    level !== undefined ? h("span", { class: "lm-diff__lv" }, String(level)) : null,
  );
}

export function rankLetter(rank: Rank | null | undefined, cls = ""): HTMLElement {
  if (!rank) return h("span", { class: `lm-rank lm-rank--none ${cls}` }, "—");
  return h("span", { class: `lm-rank lm-rank--${rank.toLowerCase()} ${cls}`, "data-rank": rank }, rank);
}

/** Performance stars 0..5 */
export function starRow(n: number, max = 5, cls = ""): HTMLElement {
  const row = h("span", { class: `lm-stars ${cls}`, role: "img", "aria-label": `${n} de ${max} estrelas` });
  for (let i = 0; i < max; i++) {
    const s = icon(i < n ? "starFill" : "star", i < n ? "is-on" : "");
    row.appendChild(s);
  }
  return row;
}

/** Chart difficulty rating (0..10+, one decimal). */
export function chartStars(v: number | undefined, cls = ""): HTMLElement {
  return h(
    "span",
    { class: `lm-cstars ${cls}` },
    icon("starFill"),
    v !== undefined && Number.isFinite(v) ? v.toFixed(1).replace(".", ",") : "—",
  );
}

export function fcBadge(kind: "fc" | "ap", long = false): HTMLElement {
  return h("span", { class: `lm-fc lm-fc--${kind}` }, long ? tr(kind === "fc" ? "ui.fullCombo" : "ui.allPerfect") : tr(kind === "fc" ? "ui.fc" : "ui.ap"));
}

export function licenseBadge(meta: SongMeta): HTMLElement {
  // songs the player imported from their own device: private, never "official"
  if (String(meta.category) === "personal") {
    return h("span", { class: "lm-lic lm-lic--personal", title: tr("lib.personal.title") }, icon("heart"), tr("lib.personal"));
  }
  const official = meta.category !== "community";
  return h(
    "span",
    { class: `lm-lic ${official ? "lm-lic--official" : "lm-lic--community"}`, title: meta.license?.verified ? tr("lib.verified") : "" },
    icon(meta.license?.verified ? "shield" : "info"),
    tr(official ? "lib.official" : "lib.community"),
  );
}
