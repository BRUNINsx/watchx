#!/usr/bin/env node
/**
 * Luminote smoke test (Agent 4).
 *
 *   node e2e/smoke.mjs            # build, serve with `vite preview`, test, screenshot
 *   node e2e/smoke.mjs --no-build # reuse the existing dist/
 *   node e2e/smoke.mjs --url=http://127.0.0.1:5173/   # test an already running server
 *
 * Launches the preinstalled Chromium through Playwright (never `playwright install`),
 * loads the app in landscape at 2400×1080 and as a phone (915×412 CSS @2.625x, touch),
 * waits for window.__luminote.ready, walks the registered menu screens, exercises
 * back handling, settings persistence, records storage and the perf monitor,
 * screenshots everything to e2e/out/ and fails on page errors / console errors.
 */

import { spawn, spawnSync } from "node:child_process";
import { mkdirSync, writeFileSync } from "node:fs";
import { createServer } from "node:net";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
const here = dirname(fileURLToPath(import.meta.url));
const gameDir = join(here, "..");
const outDir = join(here, "out");
mkdirSync(outDir, { recursive: true });

const args = new Set(process.argv.slice(2));
const urlArg = process.argv.find((a) => a.startsWith("--url="))?.slice(6);
const noBuild = args.has("--no-build") || !!urlArg;

function log(...m) {
  console.log("[smoke]", ...m);
}

function freePort() {
  return new Promise((resolve, reject) => {
    const s = createServer();
    s.unref();
    s.on("error", reject);
    s.listen(0, "127.0.0.1", () => {
      const { port } = s.address();
      s.close(() => resolve(port));
    });
  });
}

async function waitForHttp(url, ms = 20000) {
  const end = Date.now() + ms;
  while (Date.now() < end) {
    try {
      const r = await fetch(url);
      if (r.ok) return;
    } catch {
      /* not up yet */
    }
    await new Promise((r) => setTimeout(r, 200));
  }
  throw new Error(`servidor não respondeu: ${url}`);
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// ------------------------------------------------------------------ build + serve
let server = null;
let baseUrl = urlArg;
if (!noBuild) {
  log("npm run build …");
  const b = spawnSync("npm", ["run", "build"], { cwd: gameDir, stdio: "inherit" });
  if (b.status !== 0) {
    console.error("[smoke] build falhou");
    process.exit(1);
  }
}
if (!baseUrl) {
  const port = await freePort();
  server = spawn(process.execPath, [join(gameDir, "node_modules/vite/bin/vite.js"), "preview", "--port", String(port), "--strictPort", "--host", "127.0.0.1"], {
    cwd: gameDir,
    stdio: ["ignore", "pipe", "pipe"],
  });
  server.stderr.on("data", (d) => process.stderr.write(d));
  baseUrl = `http://127.0.0.1:${port}/`;
  await waitForHttp(baseUrl);
  log("servindo", baseUrl);
}

// ------------------------------------------------------------------ browser
const { chromium } = require("playwright");
const browser = await chromium.launch({
  args: [
    "--autoplay-policy=no-user-gesture-required",
    "--use-gl=angle",
    "--use-angle=swiftshader",
    "--enable-unsafe-swiftshader",
    "--ignore-gpu-blocklist",
  ],
});

const MENU_SCREENS = ["home", "library", "records", "customize", "settings", "credits"];
const profiles = [
  { name: "landscape-2400x1080", viewport: { width: 2400, height: 1080 }, deviceScaleFactor: 1, isMobile: false, hasTouch: false },
  { name: "phone-915x412", viewport: { width: 915, height: 412 }, deviceScaleFactor: 2.625, isMobile: true, hasTouch: true },
];

const report = { url: baseUrl, startedAt: new Date().toISOString(), profiles: [] };
let failures = 0;

async function waitIdle(page, ms = 8000) {
  await page.waitForFunction(() => !window.__luminote?.router.transitioning, null, { timeout: ms }).catch(() => undefined);
}

for (const prof of profiles) {
  const ctx = await browser.newContext({
    viewport: prof.viewport,
    deviceScaleFactor: prof.deviceScaleFactor,
    isMobile: prof.isMobile,
    hasTouch: prof.hasTouch,
    locale: "pt-BR",
  });
  const page = await ctx.newPage();
  const consoleErrors = [];
  const consoleWarnings = [];
  const pageErrors = [];
  const failedRequests = [];
  page.on("console", (m) => {
    if (m.type() === "error") consoleErrors.push(m.text());
    else if (m.type() === "warning") consoleWarnings.push(m.text());
  });
  page.on("pageerror", (e) => pageErrors.push(String(e?.stack || e)));
  page.on("requestfailed", (r) => failedRequests.push(`${r.url()} — ${r.failure()?.errorText}`));
  page.on("response", (r) => {
    if (r.status() >= 400) failedRequests.push(`${r.url()} — HTTP ${r.status()}`);
  });

  const res = { profile: prof.name, checks: {}, screens: {}, screenshots: [] };
  const shot = async (label) => {
    const file = join(outDir, `${prof.name}-${label}.png`);
    await page.screenshot({ path: file });
    res.screenshots.push(file);
  };
  const check = (name, ok, detail) => {
    res.checks[name] = { ok: !!ok, ...(detail !== undefined ? { detail } : {}) };
    if (!ok) failures++;
    log(`${prof.name}: ${ok ? "OK  " : "FALHA"} ${name}${detail !== undefined ? " — " + JSON.stringify(detail) : ""}`);
  };

  const t0 = Date.now();
  await page.goto(baseUrl, { waitUntil: "load" });
  const ready = await page
    .waitForFunction(() => window.__luminote?.ready === true, null, { timeout: 25000 })
    .then(() => true)
    .catch(() => false);
  res.bootMs = Date.now() - t0;
  check("app pronto (window.__luminote.ready)", ready, { bootMs: res.bootMs });
  await sleep(900);
  await shot("01-first-screen");

  if (ready) {
    const info = await page.evaluate(() => {
      const L = window.__luminote;
      const songs = L.library.songs().map((s) => ({ id: s.meta.id, charts: s.meta.charts.map((c) => `${c.difficulty}:${c.lanes}L★${c.stars ?? "?"}`) }));
      return {
        version: L.version,
        screen: L.router.current,
        registered: ["boot", "title", "home", "library", "play", "results", "records", "customize", "settings", "editor", "credits"].filter((id) => L.router.has(id)),
        songs,
        issues: L.library.issues,
        menuMusic: L.library.menuMusic() ?? null,
        platform: L.platform.kind,
        htmlClass: document.documentElement.className,
        theme: document.documentElement.dataset.theme,
        canvas: { w: document.getElementById("stage").width, h: document.getElementById("stage").height },
        webgl2: !!document.createElement("canvas").getContext("webgl2"),
        bootSplashGone: !document.getElementById("boot") || document.getElementById("boot").classList.contains("is-done"),
      };
    });
    res.info = info;
    log(`${prof.name}: v${info.version} tela=${info.screen} telas=[${info.registered.join(",")}] músicas=${info.songs.length}`);
    check("splash de boot removido", info.bootSplashGone);
    check("primeira tela aberta", !!info.screen, info.screen);

    // Unlock audio with a real gesture (click/tap in the middle).
    if (prof.hasTouch) await page.touchscreen.tap(prof.viewport.width / 2, prof.viewport.height / 2);
    else await page.mouse.click(prof.viewport.width / 2, prof.viewport.height / 2);
    await sleep(1200);
    await waitIdle(page);
    res.afterTap = await page.evaluate(() => ({
      screen: window.__luminote.router.current,
      audio: window.__luminote.ctx.audio.context.state,
      menuMusic: window.__luminote.menuMusic.isPlaying,
    }));
    check("áudio desbloqueado após o toque", res.afterTap.audio === "running", res.afterTap);
    await shot("02-after-tap");

    // Walk every registered menu screen.
    for (const id of MENU_SCREENS) {
      if (!info.registered.includes(id)) continue;
      const before = Date.now();
      await page.evaluate((sid) => window.__luminote.router.go(sid), id);
      await waitIdle(page);
      await sleep(700);
      const cur = await page.evaluate(() => window.__luminote.router.current);
      res.screens[id] = { ok: cur === id, ms: Date.now() - before };
      check(`navegar para "${id}"`, cur === id, { atual: cur });
      await shot(`03-${id}`);
    }

    // Back handling: home → library → back → home.
    if (info.registered.includes("home") && info.registered.includes("library")) {
      const back = await page.evaluate(async () => {
        const L = window.__luminote;
        await L.router.go("home");
        await L.router.go("library");
        const handled = window.__luminoteBack();
        await new Promise((r) => setTimeout(r, 50));
        while (L.router.transitioning) await new Promise((r) => setTimeout(r, 50));
        return { handled, screen: L.router.current };
      });
      check("voltar (library → home)", back.handled && back.screen === "home", back);
    }

    // Settings: clamp + persistence + side effects.
    const st = await page.evaluate(() => {
      const L = window.__luminote;
      L.settings.update({ gameplay: { speed: 99 }, visuals: { accentColor: "#FF7EB9" }, accessibility: { reduceMotion: true }, performance: { showDiagnostics: true } });
      L.settings.flush();
      const saved = JSON.parse(localStorage.getItem("luminote.settings.v1"));
      return {
        speed: L.settings.get().gameplay.speed,
        savedSpeed: saved?.gameplay?.speed,
        // Wave 3: fixed menu theme, only the accent colour changes (applied as CSS variables)
        accent: getComputedStyle(document.documentElement).getPropertyValue("--lm-accent").trim().toUpperCase(),
        reduceMotion: document.documentElement.classList.contains("reduce-motion"),
        diagVisible: !document.getElementById("diag").hidden,
      };
    });
    check("configurações: clamp/persistência/efeitos", st.speed === 12 && st.savedSpeed === 12 && st.accent === "#FF7EB9" && st.reduceMotion && st.diagVisible, st);
    await sleep(1500);
    await shot("04-diagnostics");
    res.perf = await page.evaluate(() => ({ snapshot: window.__luminote.perf.snapshot(), quality: window.__luminote.quality(), diag: document.getElementById("diag").textContent }));
    check("monitor de desempenho medindo", res.perf.snapshot.fps > 0 && res.perf.snapshot.targetFps > 0, res.perf.snapshot);
    await page.evaluate(() => window.__luminote.settings.reset());

    // Records: autoplay ignored, real result saved, history capped & corruption-safe.
    const rec = await page.evaluate(() => {
      const L = window.__luminote;
      const base = {
        songId: "__smoke__", difficulty: "normal", lanes: 4, score: 812345, accuracy: 93.2, maxCombo: 120,
        counts: { perfect: 100, great: 20, good: 5, bad: 2, miss: 3 }, total: 130, rank: "A", stars: 2,
        fullCombo: false, allPerfect: false, meanOffsetMs: NaN, hitErrorStdMs: 12, playedAt: Date.now(), autoplay: true, speed: 7,
      };
      const a = L.records.submit(base);
      const afterAuto = L.records.get("__smoke__", "normal");
      const b = L.records.submit({ ...base, autoplay: false });
      const c = L.records.submit({ ...base, autoplay: false, score: 700000, rank: "S", accuracy: 96 });
      const h = L.records.history(5);
      const fav = L.records.toggleFavorite("__smoke__") && L.records.favorites().has("__smoke__");
      localStorage.setItem("luminote.records.v1", "{corrupt");
      return {
        autoplayIgnored: !a.newBest && afterAuto === undefined,
        firstIsBest: b.newBest && !b.previous,
        secondNotBest: !c.newBest && c.current.bestScore === 812345 && c.current.bestRank === "S" && c.current.plays === 2,
        historyNaN: Number.isNaN(h[0]?.meanOffsetMs),
        favorites: fav,
      };
    });
    check("recordes: autoplay ignorado / melhor / histórico", Object.values(rec).every(Boolean), rec);
    await page.reload({ waitUntil: "load" });
    await page.waitForFunction(() => window.__luminote?.ready === true, null, { timeout: 25000 }).catch(() => undefined);
    const recovered = await page.evaluate(() => ({
      from: window.__luminote?.records.loadedFrom,
      fav: window.__luminote?.records.favorites().has("__smoke__"),
      corruptKept: localStorage.getItem("luminote.records.corrupt") === "{corrupt",
      plays: window.__luminote?.records.get("__smoke__", "normal")?.plays,
    }));
    check("recordes: recuperação de dados corrompidos (backup)", recovered.from === "backup" && recovered.corruptKept && recovered.plays === 2, recovered);
    await page.evaluate(() => {
      window.__luminote.records.clearAll();
      localStorage.removeItem("luminote.records.corrupt");
    });

    // Visibility: hidden page pauses audio context, visible resumes.
    const vis = await page.evaluate(async () => {
      const L = window.__luminote;
      const before = L.ctx.audio.context.state;
      Object.defineProperty(document, "hidden", { configurable: true, get: () => true });
      document.dispatchEvent(new Event("visibilitychange"));
      await new Promise((r) => setTimeout(r, 300));
      const hidden = { audio: L.ctx.audio.context.state, loop: L.loop.isRunning };
      Object.defineProperty(document, "hidden", { configurable: true, get: () => false });
      document.dispatchEvent(new Event("visibilitychange"));
      await new Promise((r) => setTimeout(r, 300));
      return { before, hidden, after: { audio: L.ctx.audio.context.state, loop: L.loop.isRunning } };
    });
    check("página oculta pausa e retoma", vis.hidden.loop === false && vis.after.loop === true && (vis.before !== "running" || (vis.hidden.audio === "suspended" && vis.after.audio === "running")), vis);
  }

  res.consoleErrors = consoleErrors;
  res.consoleWarnings = consoleWarnings.slice(0, 40);
  res.pageErrors = pageErrors;
  res.failedRequests = failedRequests;
  check("sem erros de página (exceções)", pageErrors.length === 0, pageErrors.slice(0, 5));
  check("sem erros no console", consoleErrors.length === 0, consoleErrors.slice(0, 5));
  if (failedRequests.length) log(`${prof.name}: requisições com falha:`, failedRequests.slice(0, 10));
  report.profiles.push(res);
  await ctx.close();
}

await browser.close();
if (server) server.kill("SIGTERM");

report.failures = failures;
writeFileSync(join(outDir, "smoke-report.json"), JSON.stringify(report, null, 2));
log(`relatório: ${join(outDir, "smoke-report.json")}`);
log(failures === 0 ? "TUDO OK" : `${failures} verificação(ões) falharam`);
process.exit(failures === 0 ? 0 : 1);
