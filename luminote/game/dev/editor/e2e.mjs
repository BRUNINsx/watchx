#!/usr/bin/env node
/**
 * Chart editor end-to-end check (Agent 4). Needs a dev server:
 *   npx vite --port 5191 --host 127.0.0.1 &
 *   node dev/editor/e2e.mjs [--url=http://127.0.0.1:5191/dev/editor/index.html] [--sizes=2400x1080,1280x720]
 * Opens the editor harness, loads a catalog song, places notes (taps + hold drag),
 * undoes, detects BPM, test-plays (auto preview through the real PlayController),
 * exports a .lnchart, leaves with unsaved changes (keep) and checks the draft list.
 * Screenshots → e2e/out/editor/ (gitignored).
 */
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
const { chromium } = require("playwright");
const here = dirname(fileURLToPath(import.meta.url));
const out = join(here, "../../e2e/out/editor");
mkdirSync(out, { recursive: true });
const arg = (k, d) => process.argv.find((a) => a.startsWith(`--${k}=`))?.split("=")[1] ?? d;
const url = arg("url", "http://127.0.0.1:5191/dev/editor/index.html");
const sizes = arg("sizes", "2400x1080,1280x720").split(",").map((s) => s.split("x").map(Number));
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const results = [];
const errors = [];
const check = (name, ok, info = "") => {
  results.push({ name, ok: !!ok, info });
  console.log(`${ok ? "✔" : "✘"} ${name}${info ? ` — ${info}` : ""}`);
};

const browser = await chromium.launch({ args: ["--autoplay-policy=no-user-gesture-required"] });
for (const [w, hgt] of sizes) {
  const tag = `${w}x${hgt}`;
  const ctx = await browser.newContext({ viewport: { width: w, height: hgt }, deviceScaleFactor: 1, acceptDownloads: true });
  const page = await ctx.newPage();
  page.on("pageerror", (e) => errors.push(`${tag} pageerror: ${e.message}`));
  page.on("console", (m) => m.type() === "error" && errors.push(`${tag} console: ${m.text()}`));
  const shot = (name) => page.screenshot({ path: join(out, `${name}-${tag}.png`) });
  const st = () => page.evaluate(() => window.__luminoteEditor.screen.debugState());
  const clickText = (sel, text) => page.locator(sel, { hasText: text }).first().click();

  await page.goto(url);
  await page.waitForFunction(() => window.__editorReady === true, null, { timeout: 30000 });
  // Software GL runs at ~10 fps here; the renderer's camera-kick spring diverges at that dt
  // (reported to the render owner), so keep effects reduced for readable screenshots.
  await page.evaluate(() => window.__luminote.settings.update({ performance: { reduceEffects: true } }));
  await sleep(1200);
  await shot("01-start");
  check(`${tag} start view`, (await st()).mode === "start");

  // --- catalog song: new chart (expert, 4 lanes)
  await page.locator('[data-song="yozakura-signal"]').click();
  await clickText(".lme-diffs .lm-seg__opt", "Expert");
  await page.locator(".lme-new-chart").click();
  await page.waitForFunction(() => window.__luminoteEditor.screen.debugState().mode === "edit", null, { timeout: 20000 });
  await sleep(900);
  let s = await st();
  check(`${tag} catalog song opened (new chart)`, s.mode === "edit" && s.notes === 0 && s.bpm === 128, `bpm ${s.bpm} offset ${s.offsetMs}`);
  await shot("02-edit-empty");

  // --- place notes by tapping the grid
  const place = async (beat, lane) => {
    const p = await page.evaluate(([b, l]) => window.__luminoteEditor.screen.debugPoint(b, l), [beat, lane]);
    await page.mouse.click(p.x, p.y);
  };
  const plan = [
    [2, 0],
    [2.5, 1],
    [3, 2],
    [3.5, 3],
    [4, 0],
    [4, 3],
    [5, 1],
    [5.5, 2],
  ];
  for (const [b, l] of plan) await place(b, l);
  s = await st();
  check(`${tag} placed ${plan.length} notes`, s.notes === plan.length, `notes=${s.notes}`);
  // type: big (key 4) and alt (key 2)
  await page.keyboard.press("4");
  await place(6, 0);
  await page.keyboard.press("2");
  await place(6.5, 3);
  // hold by drag (key 5)
  await page.keyboard.press("5");
  {
    const a = await page.evaluate(() => window.__luminoteEditor.screen.debugPoint(7, 1));
    const b = await page.evaluate(() => window.__luminoteEditor.screen.debugPoint(8.5, 1));
    await page.mouse.move(a.x, a.y);
    await page.mouse.down();
    for (let i = 1; i <= 8; i++) await page.mouse.move(a.x + ((b.x - a.x) * i) / 8, a.y);
    await page.mouse.up();
  }
  // hold by two taps
  await place(7, 2);
  await place(9, 2);
  s = await st();
  check(`${tag} big/alt/holds placed`, s.notes === plan.length + 4, `notes=${s.notes}`);
  const ser = await page.evaluate(() => window.__luminoteEditor.screen.debugSerialize());
  check(`${tag} holds serialized`, (ser.match(/"hold"/g) || []).length === 2 && /"big"/.test(ser) && /"alt"/.test(ser));
  // tap on an existing note removes it
  await page.keyboard.press("1");
  await place(2, 0);
  s = await st();
  check(`${tag} tap on note removes it`, s.notes === plan.length + 3);
  // undo / redo
  await page.locator(".lme-undo").click();
  s = await st();
  check(`${tag} undo restores`, s.notes === plan.length + 4);
  await page.keyboard.press("Control+Shift+Z");
  await page.keyboard.press("Control+Z");
  s = await st();
  check(`${tag} redo + undo via keyboard`, s.notes === plan.length + 4);
  await shot("03-edit-notes");

  // --- playback with hitsounds + metronome
  await clickText(".lm-chip", "Metrônomo");
  await page.keyboard.press("Space");
  await sleep(1500);
  s = await st();
  check(`${tag} playback advances`, s.playing && s.cursorMs > 500, `cursor ${Math.round(s.cursorMs)} ms`);
  await shot("04-playing");
  await page.keyboard.press("Space");

  // --- tempo pane: BPM detection
  await clickText(".lm-seg__opt", "Tempo");
  await page.locator(".lme-detect").click();
  await sleep(300);
  const est = await page.locator('[data-pane="tempo"] .lme-readout', { hasText: "Estimativa" }).first().textContent().catch(() => "");
  const m = /Estimativa:\s*([\d.,]+)/.exec(est || "");
  const bpmEst = m ? Number(m[1].replace(",", ".")) : NaN;
  check(`${tag} BPM detection on catalog song (128)`, Math.abs(bpmEst - 128) <= 1 || Math.abs(bpmEst - 64) <= 1, est?.trim());
  await shot("05-tempo");

  // --- chart pane: stats + validation
  await clickText(".lm-seg__opt", "Chart");
  await sleep(300);
  const valid = await page.locator(".lme-valid").textContent();
  check(`${tag} validation shown`, /válido|level|nível|notes/i.test(valid || ""), valid?.trim().slice(0, 80));
  await shot("06-chart");

  // --- test play (auto preview) from the start
  await page.evaluate(() => window.__luminoteEditor.screen["seek"](0));
  await page.locator(".lme-test-btn").click();
  await clickText(".lm-modal__panel .lm-btn", "Prévia automática");
  await page.waitForFunction(() => window.__luminoteEditor.screen.debugState().mode === "test", null, { timeout: 10000 });
  await sleep(2200);
  await shot("07-test");
  await sleep(2000);
  const judged = await page.evaluate(() => {
    const c = window.__luminoteEditor.screen.debugTest();
    return c ? c.tick().score.judged : -1;
  });
  check(`${tag} test-play judges notes (autoplay)`, judged > 0, `judged=${judged}`);
  await page.keyboard.press("Escape");
  await sleep(600);
  s = await st();
  check(`${tag} test stops back to editor`, s.mode === "edit");

  // --- export
  await clickText(".lm-seg__opt", "Arquivo");
  const dl = page.waitForEvent("download", { timeout: 8000 }).catch(() => null);
  await page.locator(".lme-export").click();
  // the chart has a level-range/other issue? confirm export when asked
  const confirm = page.locator(".lm-modal__panel .lm-btn", { hasText: "Exportar assim mesmo" });
  if (await confirm.count()) await confirm.first().click();
  const d = await dl;
  let exported = null;
  if (d) {
    const p = join(out, `export-${tag}.lnchart`);
    await d.saveAs(p);
    exported = JSON.parse(readFileSync(p, "utf8"));
  }
  check(`${tag} export .lnchart`, exported && exported.format === "luminote-chart" && exported.notes.length === plan.length + 4, d ? d.suggestedFilename() : "no download");
  await shot("08-file");

  // --- leave with unsaved changes → keep
  await page.keyboard.press("Escape");
  await sleep(500);
  const modal = await page.locator(".lm-modal__title", { hasText: "Alterações não salvas" }).count();
  check(`${tag} back asks to keep/discard`, modal > 0);
  await shot("09-leave");
  await clickText(".lm-modal__panel .lm-btn", "Manter");
  await sleep(900);
  s = await st();
  const drafts = await page.locator("[data-draft]").count();
  check(`${tag} draft kept in list`, s.mode === "start" && drafts > 0, `drafts=${drafts}`);
  await shot("10-start-drafts");

  // --- reopen the draft
  await page.locator("[data-draft] .lme-item__main").first().click();
  await page.waitForFunction(() => window.__luminoteEditor.screen.debugState().mode === "edit", null, { timeout: 15000 });
  s = await st();
  check(`${tag} draft reopens`, s.notes === plan.length + 4, `notes=${s.notes}`);

  // --- existing catalog chart (6 lanes)
  await page.keyboard.press("Escape");
  await sleep(600);
  if (await page.locator(".lm-modal__panel").count()) await clickText(".lm-modal__panel .lm-btn", "Descartar");
  await sleep(500);
  await page.locator('[data-song="hyperlane-2099"]').click();
  await clickText(".lme-diffs .lm-seg__opt", "Difícil");
  await page.locator(".lme-edit-chart").click();
  await page.waitForFunction(() => window.__luminoteEditor.screen.debugState().mode === "edit", null, { timeout: 20000 });
  await sleep(900);
  s = await st();
  check(`${tag} existing 6-lane chart loads clean`, s.notes > 100 && s.errors.length === 0, `notes=${s.notes}`);
  await shot("11-existing-6lanes");
  // test-play from the middle of the song (WAV slice from the playhead)
  await page.evaluate(() => window.__luminoteEditor.screen["seek"](30000));
  await page.locator(".lme-test-btn").click();
  await clickText(".lm-modal__panel .lm-btn", "Prévia automática");
  await page.waitForFunction(() => window.__luminoteEditor.screen.debugState().mode === "test", null, { timeout: 10000 });
  await sleep(4500);
  const mid = await page.evaluate(() => {
    const c = window.__luminoteEditor.screen.debugTest();
    const f = c ? c.tick() : null;
    return f ? { judged: f.score.judged, visualMs: f.visualMs, firstMs: c.chart.firstNoteMs } : null;
  });
  check(`${tag} test-play from playhead (6 lanes)`, mid && mid.judged > 0, JSON.stringify(mid));
  await shot("12-test-6lanes");
  await page.keyboard.press("Escape");
  await sleep(500);
  await ctx.close();
}
await browser.close();
writeFileSync(join(out, "report.json"), JSON.stringify({ results, errors }, null, 2));
const failed = results.filter((r) => !r.ok);
if (errors.length) console.log("page errors:\n" + errors.join("\n"));
console.log(`${results.length - failed.length}/${results.length} checks passed`);
process.exit(failed.length || errors.length ? 1 : 0);
