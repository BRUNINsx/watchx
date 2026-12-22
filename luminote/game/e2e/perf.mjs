#!/usr/bin/env node
/**
 * Performance & refresh-rate e2e (Agent 5).
 *
 *   node e2e/perf.mjs [--url=…] [--seconds=60] [--part=display,pacing,run] [--runs=battery,max]
 *
 * display : mocks window.LuminoteNative.getDisplayInfo (60/90/120/144/165 Hz sets),
 *           checks the FPS options offered in Settings › Desempenho and the
 *           setPreferredRefreshRate requests per mode / FPS target.
 * pacing  : feeds a fresh AppPerfMonitor synthetic vsync ticks at 60/90/120/144/165 Hz
 *           and counts shouldRender() → effective fps and frame-interval pattern.
 * run     : autoplay of hyperlane-2099 master (6K) on the neon-city scene for N s per
 *           performance mode (battery/balanced/max) and per quality (low…ultra):
 *           fps, 1% low, drops, CPU ms/frame, heap growth, adaptive scale changes.
 * Headless Chromium renders WebGL with SwiftShader (CPU): fps numbers are pessimistic.
 * Output: e2e/out/perf-report.json
 */
import { arg, bootToHome, collectErrors, go, launch, sleep, startServer, waitReady, writeJson } from "./lib.mjs";

const url = await startServer();
const seconds = Number(arg("seconds", "60"));
const parts = arg("part", "display,pacing,run").split(",");
const browser = await launch();
const report = { url, seconds, display: [], pacing: [], runs: [] };
const errorsAll = [];

const mockNative = (rates) => {
  const max = Math.max(...rates);
  return `
    window.__nativeCalls = [];
    window.LuminoteNative = {
      getDisplayInfo: () => JSON.stringify({ refreshRate: ${max}, supportedRates: ${JSON.stringify(rates)}, widthPx: 2400, heightPx: 1080, density: 2.625, source: "native" }),
      setPreferredRefreshRate: (hz) => window.__nativeCalls.push(hz),
      vibrate: () => {}, setKeepScreenOn: () => {}, saveFile: () => true, exitApp: () => {},
      getPowerInfo: () => JSON.stringify({ batteryLevel: 0.8, charging: false, thermal: "none" }),
    };`;
};

// ------------------------------------------------------------------ display / settings options
if (parts.includes("display")) {
  const SETS = [[60], [60, 90], [60, 90, 120], [60, 120, 144], [60, 90, 120, 144, 165]];
  for (const rates of SETS) {
    const ctx = await browser.newContext({ viewport: { width: 915, height: 412 }, deviceScaleFactor: 1, isMobile: true, hasTouch: true });
    await ctx.addInitScript(mockNative(rates));
    const page = await ctx.newPage();
    const { errors } = collectErrors(page, `[${rates}] `);
    await page.goto(url);
    await waitReady(page);
    await page.evaluate(() => localStorage.clear());
    await bootToHome(page, url);
    const row = { rates, platform: await page.evaluate(() => window.__luminote.platform.kind), modes: {} };
    for (const mode of ["battery", "balanced", "max"]) {
      const per = {};
      for (const fps of ["auto", 30, 60, 90, 120, 144, 165]) {
        per[fps] = await page.evaluate(
          async ([mode, fps]) => {
            const L = window.__luminote;
            L.settings.update({ performance: { mode, fpsTarget: fps } });
            await new Promise((r) => setTimeout(r, 30));
            const calls = window.__nativeCalls;
            return { requested: calls[calls.length - 1], desired: L.perf.desiredDisplayRate(), target: L.perf.targetFps };
          },
          [mode, fps],
        );
      }
      await page.evaluate((mode) => window.__luminote.settings.update({ performance: { mode, fpsTarget: "auto" } }), mode);
      await go(page, "settings", { section: "performance" }, "fade", 700);
      const chips = await page.$$eval(".lm-fps .lm-chip", (els) => els.map((e) => `${e.textContent.trim()}${e.disabled ? "(x)" : ""}`));
      row.modes[mode] = { requests: per, chips };
      await go(page, "home", undefined, "fade", 300);
    }
    report.display.push(row);
    console.log(
      `[display ${rates.join("/")}] ${row.platform}\n` +
        Object.entries(row.modes)
          .map(([m, v]) => `  ${m.padEnd(8)} chips: ${v.chips.join(" ")}\n           pedidos: ${Object.entries(v.requests).map(([f, r]) => `${f}→${r.requested}`).join("  ")}`)
          .join("\n"),
    );
    errorsAll.push(...errors);
    await ctx.close();
  }
}

// ------------------------------------------------------------------ pacing logic with synthetic vsync
if (parts.includes("pacing")) {
  const ctx = await browser.newContext({ viewport: { width: 915, height: 412 } });
  const page = await ctx.newPage();
  await page.goto(url);
  await waitReady(page);
  const CASES = [
    [60, [60], "balanced", "auto"],
    [90, [60, 90], "balanced", "auto"],
    [120, [60, 90, 120], "balanced", "auto"],
    [120, [60, 90, 120], "battery", "auto"],
    [120, [60, 90, 120], "balanced", 60],
    [120, [60, 90, 120], "max", 90],
    [144, [60, 120, 144], "max", "auto"],
    [144, [60, 120, 144], "balanced", "auto"],
    [144, [60, 120, 144], "max", 60],
    [144, [60, 120, 144], "max", 120],
    [165, [60, 90, 120, 144, 165], "max", "auto"],
    [165, [60, 90, 120, 144, 165], "max", 144],
    [120, [60, 90, 120], "max", 30],
  ];
  for (const [hz, rates, mode, target] of CASES) {
    const r = await page.evaluate(
      ([hz, rates, mode, target]) => {
        const M = window.__luminote.perf.constructor;
        const m = new M({ audioLatencyMs: () => 0 });
        m.configure(mode, target, 1);
        m.setDisplayInfo({ refreshRate: hz, supportedRates: rates, widthPx: 2400, heightPx: 1080, density: 2.6, source: "native" });
        let t = 1000;
        let seed = 7;
        const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647 - 0.5) * 0.6; // ±0.3 ms vsync jitter
        const rendered = [];
        const N = hz * 4;
        // vsync k at k·T plus non-accumulating timestamp noise (as real rAF timestamps)
        for (let i = 0; i < N; i++) {
          t = 1000 + (i * 1000) / hz + rnd();
          if (m.shouldRender(t)) rendered.push(t);
        }
        const last = rendered.filter((x) => x > t - 2000);
        const hist = {};
        for (let i = 1; i < last.length; i++) {
          const k = Math.round(last[i] - last[i - 1]);
          hist[k] = (hist[k] ?? 0) + 1;
        }
        return { rafHz: m.rafHz, targetFps: m.targetFps, desired: m.desiredDisplayRate(), fps: last.length / 2, intervals: hist };
      },
      [hz, rates, mode, target],
    );
    const expected = Math.min(target === "auto" ? Infinity : target, mode === "battery" ? 60 : mode === "balanced" ? 120 : Infinity, hz);
    const ok = Math.abs(r.fps - expected) <= Math.max(1, expected * 0.02);
    report.pacing.push({ hz, rates, mode, target, expected, ...r, ok });
    console.log(`[pacing] ${ok ? "OK   " : "FALHA"} tela ${hz} Hz ${mode}/${target}: rAF ${r.rafHz} alvo ${r.targetFps} → ${r.fps} fps (esperado ${expected}) pede ${r.desired} Hz · intervalos ${JSON.stringify(r.intervals)}`);
  }
  await ctx.close();
}

// ------------------------------------------------------------------ autoplay perf runs
if (parts.includes("run")) {
  const RUNS = [
    { name: "battery", perf: { mode: "battery", quality: "high", fpsTarget: "auto" }, s: seconds },
    { name: "balanced", perf: { mode: "balanced", quality: "high", fpsTarget: "auto" }, s: seconds },
    { name: "max", perf: { mode: "max", quality: "ultra", fpsTarget: "auto" }, s: seconds },
    { name: "q-low", perf: { mode: "balanced", quality: "low" }, s: Math.min(25, seconds) },
    { name: "q-medium", perf: { mode: "balanced", quality: "medium" }, s: Math.min(25, seconds) },
    { name: "q-high", perf: { mode: "balanced", quality: "high" }, s: Math.min(25, seconds) },
    { name: "q-ultra", perf: { mode: "balanced", quality: "ultra" }, s: Math.min(25, seconds) },
  ].filter((r) => arg("runs", "") === "" || arg("runs").split(",").includes(r.name));
  const ctx = await browser.newContext({ viewport: { width: 915, height: 412 }, deviceScaleFactor: 2.625, isMobile: true, hasTouch: true });
  const page = await ctx.newPage();
  const { errors } = collectErrors(page, "[run] ");
  await page.goto(url);
  await waitReady(page);
  await page.evaluate(() => localStorage.clear());
  await bootToHome(page, url);
  await page.evaluate(() => window.__luminote.settings.update({ visuals: { background: "neon-city" }, performance: { renderScale: 1, showDiagnostics: false } }));
  for (const run of RUNS) {
    await page.evaluate((p) => window.__luminote.settings.update({ performance: p }), run.perf);
    await page.evaluate(() => window.gc?.());
    const heap0 = await page.evaluate(() => performance.memory?.usedJSHeapSize ?? 0);
    await go(page, "play", { songId: "hyperlane-2099", difficulty: "master", autoplay: true }, "fade", 0);
    await page.waitForFunction(() => window.__luminote.activePlay()?.clock.playing, null, { timeout: 30000 });
    await sleep(1500);
    await page.evaluate(() => {
      window.__luminote.perf.resetDrops();
      const iv = [];
      let prev = 0;
      window.__perfIv = iv;
      const tick = (t) => {
        if (window.__perfIv !== iv) return;
        if (prev) iv.push(t - prev);
        prev = t;
        requestAnimationFrame(tick);
      };
      requestAnimationFrame(tick);
    });
    const samples = [];
    for (let i = 0; i < run.s; i++) {
      await sleep(1000);
      samples.push(
        await page.evaluate(() => {
          const L = window.__luminote;
          const s = L.perf.snapshot();
          const q = L.quality();
          return { ...s, quality: q.quality, particles: q.particles, scaleSteps: L.perf.adaptive.scaleSteps, particleSteps: L.perf.adaptive.particleSteps, draws: L.ctx.renderer.stats().drawCalls };
        }),
      );
    }
    const iv = await page.evaluate(() => {
      const a = window.__perfIv.slice();
      window.__perfIv = null;
      return a;
    });
    await go(page, "library", undefined, "fade", 600);
    await page.evaluate(() => window.gc?.());
    await sleep(500);
    const heap1 = await page.evaluate(() => performance.memory?.usedJSHeapSize ?? 0);
    const fps = samples.map((s) => s.fps);
    const sorted = iv.slice().sort((a, b) => a - b);
    const p99 = sorted[Math.floor(sorted.length * 0.99)] ?? 0;
    const avg = (a) => a.reduce((x, y) => x + y, 0) / Math.max(1, a.length);
    const last = samples[samples.length - 1];
    const r = {
      name: run.name,
      settings: run.perf,
      seconds: run.s,
      fpsAvg: +avg(fps).toFixed(1),
      fpsMin: Math.min(...fps),
      low1: p99 ? +(1000 / p99).toFixed(1) : 0,
      appLow1: last.fpsLow1,
      targetFps: last.targetFps,
      rafFrames: iv.length,
      droppedFrames: last.droppedFrames,
      cpuMsAvg: +avg(samples.map((s) => s.frameMs)).toFixed(2),
      heapStartMB: +(heap0 / 1048576).toFixed(1),
      heapEndMB: +(heap1 / 1048576).toFixed(1),
      heapPeakMB: Math.max(...samples.map((s) => s.jsHeapMB ?? 0)),
      renderScale: [samples[0].renderScale, last.renderScale],
      scaleChanges: samples.reduce((n, s, i) => n + (i && s.renderScale !== samples[i - 1].renderScale ? 1 : 0), 0),
      adaptiveEnd: `${last.scaleSteps}/${last.particleSteps}`,
      quality: `${last.quality} · ${last.particles}`,
      draws: last.draws,
    };
    report.runs.push(r);
    console.log(`[run] ${r.name.padEnd(9)} fps ${r.fpsAvg} (min ${r.fpsMin}, 1% low ${r.low1}) alvo ${r.targetFps} quedas ${r.droppedFrames} CPU ${r.cpuMsAvg} ms heap ${r.heapStartMB}→${r.heapEndMB} MB (pico ${r.heapPeakMB}) escala ${r.renderScale.join("→")} (${r.scaleChanges} mudanças, adapt ${r.adaptiveEnd}) ${r.quality} draws ${r.draws}`);
  }
  errorsAll.push(...errors);
  await ctx.close();
}

await browser.close();
report.errors = [...new Set(errorsAll)];
const f = writeJson("perf-report.json", report);
const bad = report.pacing.filter((p) => !p.ok).length;
console.log(`\npacing falhas: ${bad} · erros de página: ${report.errors.length} · ${f}`);
if (report.errors.length) console.log(report.errors.slice(0, 10).join("\n"));
process.exit(bad ? 1 : 0);
