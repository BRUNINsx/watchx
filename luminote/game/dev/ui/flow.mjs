#!/usr/bin/env node
/**
 * Full UI flow (Agent 3): title → home → library → play (autoplay, real song) → results,
 * driven by real clicks. Screenshots to e2e/out/ui/flow-*.png.
 *   node dev/ui/flow.mjs --url=http://127.0.0.1:5173/ [--song=hoshizora-orbit] [--diff=easy] [--size=1280x720]
 */
import { mkdirSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
const { chromium } = require("playwright");
const out = join(dirname(fileURLToPath(import.meta.url)), "../../e2e/out/ui");
mkdirSync(out, { recursive: true });
const arg = (k, d) => process.argv.find((a) => a.startsWith(`--${k}=`))?.split("=")[1] ?? d;
const url = arg("url", "http://127.0.0.1:5173/");
const song = arg("song", "");
const diff = arg("diff", "easy");
const [W, H] = arg("size", "1280x720").split("x").map(Number);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const errors = [];
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: W, height: H }, deviceScaleFactor: 1 });
page.on("pageerror", (e) => errors.push(`pageerror: ${e.message}`));
page.on("console", (m) => m.type() === "error" && errors.push(`console: ${m.text()}`));
const screen = () => page.evaluate(() => document.documentElement.dataset.screen);
const waitScreen = async (id, ms = 15000) => {
  await page.waitForFunction((id) => document.documentElement.dataset.screen === id && !document.querySelector("#screens[data-transitioning]"), id, { timeout: ms });
};
const shot = (n) => page.screenshot({ path: join(out, `flow-${n}.png`) });
const step = (m) => console.log(`[flow] ${m}`);

await page.goto(url);
await page.waitForFunction(() => window.__luminote?.ready === true, null, { timeout: 30000 });
await waitScreen("title");
await sleep(2200);
await page.mouse.click(W / 2, H * 0.8);
await waitScreen("home");
step(`home ok (${await screen()})`);
await sleep(900);
await shot("1-home");
await page.click(".lm-playcard");
await waitScreen("library");
await sleep(1200);
if (song) {
  await page.click(`.lm-song[data-id="${song}"]`).catch(() => step("song card selector not found, using first"));
  await sleep(600);
}
const dtab = page.locator(`.lm-dtab--${diff}`);
if (await dtab.count()) await dtab.first().click();
await sleep(400);
await page.locator(".lm-chip--toggle").nth(1).click(); // Demonstração
await sleep(300);
await shot("2-library");
const label = await page.locator(".lm-lib__play .lm-btn__label").textContent();
step(`library ok, play label = ${label}`);
await page.click(".lm-lib__play");
await waitScreen("play", 20000);
step("play mounted");
await sleep(6000);
await shot("3-play");
const st = await page.evaluate(() => {
  const c = window.__luminote.activePlay?.();
  const f = c?.tick ? null : null;
  return { combo: document.querySelector(".lm-hud__combo-num")?.textContent, score: document.querySelector(".lm-hud__score-val")?.textContent, acc: document.querySelector(".lm-hud__acc")?.textContent, paused: c?.paused };
});
step(`HUD ${JSON.stringify(st)}`);
// pause / resume with countdown
await page.click(".lm-hud__pause");
await sleep(500);
const paused = await page.evaluate(() => document.querySelector(".lm-pause")?.classList.contains("is-open"));
step(`pause overlay open = ${paused}`);
await shot("4-pause");
await page.locator(".lm-pause .lm-btn--primary").click();
await sleep(3600);
const resumed = await page.evaluate(() => !window.__luminote.activePlay?.()?.paused);
step(`resumed after countdown = ${resumed}`);
step("waiting for the song to end…");
await waitScreen("results", 300000);
await sleep(3500);
await shot("5-results");
const res = await page.evaluate(() => ({
  rank: document.querySelector(".lm-res__rank")?.textContent,
  score: document.querySelector(".lm-res__score")?.textContent,
  bars: [...document.querySelectorAll(".lm-jbar__count")].map((e) => e.textContent).join("/"),
}));
step(`results ${JSON.stringify(res)}`);
await page.locator(".lm-res__actions .lm-btn--primary").click();
await waitScreen("library");
step("back to library ok");
await browser.close();
if (errors.length) console.log("ERRORS:\n" + [...new Set(errors)].join("\n"));
else console.log("[flow] no page errors");
