// Renders Luminote brand PNGs from the SVGs in luminote/design (Chromium via Playwright).
// Usage: node luminote/tools/covers/make-brand.mjs
import { createRequire } from "node:module";
import { readFileSync, mkdirSync } from "node:fs";
import { fileURLToPath } from "node:url";
import path from "node:path";

const require = createRequire(import.meta.url);
const { chromium } = require("playwright");
const here = path.dirname(fileURLToPath(import.meta.url));
const design = path.resolve(here, "../../design");
const out = path.join(design, "icons");
mkdirSync(out, { recursive: true });
const mark = readFileSync(path.join(design, "logo-mark.svg"), "utf8");
const logo = readFileSync(path.join(design, "logo.svg"), "utf8");

const BG = `background:
  radial-gradient(ellipse 70% 55% at 50% 18%, rgba(60,255,200,0.16), rgba(60,255,200,0) 70%),
  radial-gradient(ellipse 80% 70% at 50% 62%, #33206e 0%, #1a1145 45%, #0b0820 100%);`;
const STARS = Array.from({ length: 26 }, (_, i) => {
  const x = (i * 37.3) % 100, y = (i * 61.7) % 46, s = 1 + (i % 3) * 0.6;
  return `<i style="left:${x}%;top:${y}%;width:${s}px;height:${s}px"></i>`;
}).join("");

function page(size, body, transparent) {
  return `<!doctype html><html><head><style>
    html,body{margin:0;background:${transparent ? "transparent" : "#0b0820"}}
    .c{position:relative;width:${size}px;height:${size}px;overflow:hidden}
    .bg{position:absolute;inset:0;${BG}}
    .stars i{position:absolute;border-radius:50%;background:#eaf6ff;opacity:.7}
    .m{position:absolute}
    .m svg{width:100%;height:100%;display:block}
  </style></head><body><div class="c">${body}</div></body></html>`;
}
// mark placed so that its ring centre (256,296 in 512 space) lands on (cx,cy) with ring outer radius R
function markAt(size, cx, cy, R) {
  const w = (R / 132) * 512;
  const left = cx - (256 / 512) * w;
  const top = cy - (296 / 512) * w;
  return `<div class="m" style="left:${left}px;top:${top}px;width:${w}px;height:${w}px">${mark}</div>`;
}

const jobs = [
  { file: "ic_launcher_foreground_432.png", size: 432, transparent: true, body: markAt(432, 216, 216, 104) },
  { file: "ic_launcher_background_432.png", size: 432, body: `<div class="bg"></div><div class="stars">${STARS}</div>` },
  { file: "ic_launcher_legacy_512.png", size: 512, body: `<div class="bg"></div><div class="stars">${STARS}</div>${markAt(512, 256, 268, 150)}` },
  { file: "ic_launcher_legacy_192.png", size: 192, body: `<div class="bg"></div>${markAt(192, 96, 100, 58)}` },
  { file: "icon_48_preview.png", size: 48, body: `<div class="bg"></div>${markAt(48, 24, 25, 15)}` },
];

const b = await chromium.launch();
for (const j of jobs) {
  const p = await b.newPage({ viewport: { width: j.size, height: j.size }, deviceScaleFactor: 1 });
  await p.setContent(page(j.size, j.body, j.transparent));
  await p.screenshot({ path: path.join(out, j.file), omitBackground: !!j.transparent, clip: { x: 0, y: 0, width: j.size, height: j.size } });
  await p.close();
  console.log("wrote", j.file);
}
// wordmark PNG (transparent) for docs/UI previews
const p = await b.newPage({ viewport: { width: 1800, height: 400 }, deviceScaleFactor: 1 });
await p.setContent(`<html><body style="margin:0;background:transparent"><div style="width:1800px;height:400px">${logo.replace("<svg ", '<svg style="width:1800px;height:400px" ')}</div></body></html>`);
await p.screenshot({ path: path.join(design, "logo-1800.png"), omitBackground: true });
console.log("wrote logo-1800.png");
await b.close();
