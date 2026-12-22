#!/usr/bin/env node
/**
 * Character sheet: front art, expressions and accent colours.
 *   node tools/character/sheet.mjs   -> design/character/idol-sheet.png
 */
import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
const { chromium } = require("playwright");
const HERE = dirname(fileURLToPath(import.meta.url));
const svg = readFileSync(join(HERE, "../../design/character/idol.svg"), "utf8");

function mix(hex, t, to) {
  const n = parseInt(hex.slice(1), 16);
  const c = [n >> 16, (n >> 8) & 255, n & 255];
  return "#" + c.map((v, i) => Math.round(v + (to[i] - v) * t).toString(16).padStart(2, "0")).join("");
}
const vars = (a) => `--ia:${a};--ia-d:${mix(a, 0.45, [20, 12, 50])};--ia-l:${mix(a, 0.5, [255, 255, 255])}`;
let k = 0;
/** one copy of the art; `show`/`hide` = group ids; viewBox crop optional */
function art(accent, { show = [], hide = [], vb = "0 0 620 900", w = 300, extra = "" } = {}) {
  const p = `s${++k}-`;
  let s = svg.replace(/ixq-/g, p).replace('viewBox="0 0 620 900"', `viewBox="${vb}"`);
  for (const id of show) s = s.replace(new RegExp(`(<g id="${p}${id}") style="display:none"`), "$1");
  for (const id of hide) s = s.replace(`<g id="${p}${id}"`, `<g id="${p}${id}" style="display:none"`);
  s = s.replace(/^<svg /, `<svg width="${w}" ${extra}`);
  return `<div style="${vars(accent)}">${s}</div>`;
}
const face = "196 104 268 252";
const exprs = [
  ["Sorriso", {}],
  ["Piscada", { show: ["ec"], hide: ["eo"] }],
  ["Hover", { show: ["m-open"], hide: ["m-smile"] }],
  ["Select (wink)", { show: ["ew", "m-open"], hide: ["eN", "m-smile"] }],
  ["Back (surpresa)", { show: ["m-o"], hide: ["m-smile"] }],
  ["Celebrar", { show: ["eh", "m-open"], hide: ["eo", "m-smile"] }],
];
const accents = [["sakura", "#ff4fa3"], ["teal", "#5ee6d8"], ["amber", "#ffc94d"], ["violet", "#a07bff"]];
const card = (label, inner) =>
  `<div class="card"><div class="art">${inner}</div><div class="lab">${label}</div></div>`;
const html = `<!doctype html><html><head><style>
body{margin:0;width:2400px;height:1500px;background:radial-gradient(120% 90% at 30% 20%,#3a2a7a 0%,#140f36 55%,#0b0820 100%);color:#eaf6ff;font-family:system-ui,sans-serif;overflow:hidden}
h1{position:absolute;left:60px;top:28px;margin:0;font-size:46px;letter-spacing:.04em}
h1 small{font-size:22px;opacity:.7;font-weight:500;margin-left:14px}
.main{position:absolute;left:20px;top:110px}
.grid{position:absolute;left:720px;top:110px;display:grid;grid-template-columns:repeat(3,300px);gap:22px}
.acc{position:absolute;left:1730px;top:110px;display:grid;grid-template-columns:repeat(2,300px);gap:22px}
.card{background:rgba(255,255,255,.05);border-radius:20px;padding:10px;text-align:center}
.lab{font-size:20px;opacity:.85;margin-top:4px}
.notes{position:absolute;left:720px;top:1000px;width:960px;font-size:21px;line-height:1.5;opacity:.85}
.sec{position:absolute;font-size:24px;opacity:.6;letter-spacing:.12em;text-transform:uppercase}
</style></head><body>
<h1>Lumi <small>NoteX — idol / DJ original</small></h1>
<div class="main">${art("#ff4fa3", { w: 660 })}</div>
<div class="sec" style="left:720px;top:76px">Expressões</div>
<div class="grid">${exprs.map(([l, o]) => card(l, art("#ff4fa3", { ...o, vb: face, w: 280 }))).join("")}</div>
<div class="sec" style="left:1730px;top:76px">Cor de destaque</div>
<div class="acc">${accents.map(([l, a]) => card(l, art(a, { vb: "130 40 470 680", w: 280 }))).join("")}</div>
<div class="notes"><b>Design.</b> Garota idol/DJ original: cabelo índigo assimétrico (bob curto + mecha lateral longa com ponta na cor de destaque),
presilha de estrela de 4 pontas (o brilho do logo NoteX), fones over-ear brancos com anel luminoso, jaqueta varsity cropped oversized,
top de palco navy, luva sem dedos, saia plissada. Cores neutras fixas (navy #1C1446, gelo #F3F6FF); a cor de destaque tinge
olhos, anel do fone, faixas, brilhos e pontas do cabelo.<br><b>Animação.</b> Respira, pisca (2–6 s, às vezes duas vezes), mechas e cabo balançam
com mola, cabeça marca a batida, gestos ociosos (ajusta o fone, olha para os botões, cantarola) e reações (hover, select, back, celebrar).</div>
</body></html>`;

const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 2400, height: 1500 }, deviceScaleFactor: 1 });
await page.setContent(html);
const out = join(HERE, "../../design/character/idol-sheet.png");
await page.screenshot({ path: out });
await browser.close();
console.log("sheet ->", out);
