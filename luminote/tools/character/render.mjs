#!/usr/bin/env node
/**
 * Preview renders of the idol SVG (dev aid).
 *   node tools/character/render.mjs [outDir] [--accent=#ff4fa3]
 * Writes full.png (2x), head.png (zoomed face), phone.png (as on a 851x393 phone).
 */
import { readFileSync, mkdirSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
const { chromium } = require("playwright");
const HERE = dirname(fileURLToPath(import.meta.url));
const out = process.argv[2] && !process.argv[2].startsWith("--") ? process.argv[2] : join(HERE, "out");
mkdirSync(out, { recursive: true });
const arg = (k, dflt) => process.argv.find((a) => a.startsWith(`--${k}=`))?.split("=")[1] ?? dflt;
const accent = arg("accent", "#ff4fa3");
const svg = readFileSync(join(HERE, "../../design/character/idol.svg"), "utf8");

function mix(hex, t, to) {
  const n = parseInt(hex.slice(1), 16);
  const c = [n >> 16, (n >> 8) & 255, n & 255];
  const r = c.map((v, i) => Math.round(v + (to[i] - v) * t));
  return `#${r.map((v) => v.toString(16).padStart(2, "0")).join("")}`;
}
const vars = `--ia:${accent};--ia-d:${mix(accent, 0.45, [20, 12, 50])};--ia-l:${mix(accent, 0.5, [255, 255, 255])}`;
const bg = `radial-gradient(120% 90% at 70% 30%, #3a2a7a 0%, #140f36 55%, #0b0820 100%)`;
const html = (w, h, inner) =>
  `<!doctype html><html><body style="margin:0;width:${w}px;height:${h}px;overflow:hidden;background:${bg}">${inner}</body></html>`;

const browser = await chromium.launch();
async function shot(name, w, h, scale, inner) {
  const page = await browser.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: scale });
  await page.setContent(html(w, h, inner));
  await page.screenshot({ path: join(out, name) });
  await page.close();
}
await shot("full.png", 620, 900, 1.4, `<div style="${vars};width:620px;height:900px">${svg}</div>`);
// zoomed head: show region x 180..480, y 40..400 at 2.5x
await shot(
  "head.png",
  600,
  720,
  1.5,
  `<div style="${vars};width:1240px;height:1800px;transform:translate(-360px,-80px)">${svg.replace("<svg ", '<svg width="1240" height="1800" ')}</div>`,
);
await shot(
  "body.png",
  680,
  720,
  1.2,
  `<div style="${vars};width:1240px;height:1800px;transform:translate(-260px,-700px)">${svg.replace("<svg ", '<svg width="1240" height="1800" ')}</div>`,
);
// phone: 851x393 css, dpr 2.75 -> character ~ 82% of height, bottom-right
const ph = 393, hh = Math.round(ph * 0.92), ww = Math.round(hh * 620 / 900);
await shot(
  "phone.png",
  851,
  393,
  2,
  `<div style="${vars};position:absolute;right:30px;bottom:${-Math.round(hh * 0.12)}px;width:${ww}px;height:${hh}px">${svg.replace("<svg ", `<svg width="${ww}" height="${hh}" `)}</div>` +
    `<div style="position:absolute;left:40px;top:90px;display:grid;gap:12px">${["Jogar", "Recordes", "Personalizar", "Ajustes"].map((t) => `<div style="width:260px;height:44px;border-radius:12px;background:rgba(255,255,255,.08);color:#fff;font:600 16px system-ui;display:flex;align-items:center;padding-left:16px">${t}</div>`).join("")}</div>`,
);
await browser.close();
console.log("rendered to", out);
