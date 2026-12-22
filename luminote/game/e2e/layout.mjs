#!/usr/bin/env node
/**
 * Layout audit (Agent 5): every screen × every landscape viewport, with the
 * automatic overflow/overlap/target detector (e2e/detect.mjs) + screenshots.
 *
 *   node e2e/layout.mjs [--url=…] [--sizes=780x360,915x412] [--only=library,results] [--shots] [--targets]
 *                       [--no-home-sweep] [--home-sizes=640x360,800x369]
 *
 * The home sweep (also in --quick) checks the main menu with and without the "Continuar"
 * row at every phone/tablet viewport, plus the gameplay Beatrix beside the lanes.
 * Output: e2e/out/layout/<viewport>/<state>.jpg and e2e/out/layout-report.json.
 * Exit code 1 if any truncated/clipped/offscreen/overlap issue is found
 * (touch-target issues are reported separately; --strict-targets makes them fail too).
 */
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { arg, bootToHome, collectErrors, flag, go, launch, outDir, sleep, startServer, VIEWPORTS, waitScreen, writeJson } from "./lib.mjs";
import { detectLayout, detectStaleDom } from "./detect.mjs";

const url = await startServer();
const sizes = arg("sizes", "");
const only = arg("only", "").split(",").filter(Boolean);
const shots = !flag("no-shots");
const vps = sizes ? VIEWPORTS.filter((v) => sizes.split(",").includes(v.name)) : VIEWPORTS;
const want = (n) => !only.length || only.some((o) => n.startsWith(o));

const SONGS = [
  ["yozakura-signal", ["easy", "normal", "hard", "expert"]],
  ["hyperlane-2099", ["normal", "hard", "expert", "master"]],
  ["hoshizora-orbit", ["easy", "normal", "hard"]],
];
/** Secondary text allowed to end in an ellipsis (full text visible in the hero / detail of the same screen). */

/** 30 s mono 16-bit WAV, 120 BPM kick + hat (original test signal for the import screen). */
function testWav(file) {
  const sr = 22050;
  const n = sr * 30;
  const buf = Buffer.alloc(44 + n * 2);
  buf.write("RIFF", 0);
  buf.writeUInt32LE(36 + n * 2, 4);
  buf.write("WAVEfmt ", 8);
  buf.writeUInt32LE(16, 16);
  buf.writeUInt16LE(1, 20);
  buf.writeUInt16LE(1, 22);
  buf.writeUInt32LE(sr, 24);
  buf.writeUInt32LE(sr * 2, 28);
  buf.writeUInt16LE(2, 32);
  buf.writeUInt16LE(16, 34);
  buf.write("data", 36);
  buf.writeUInt32LE(n * 2, 40);
  for (let i = 0; i < n; i++) {
    const t = i / sr;
    const u = t % 0.5;
    const v = 0.8 * Math.sin(2 * Math.PI * (50 + 90 * Math.exp(-u * 30)) * u) * Math.exp(-u * 14) + 0.1 * Math.sin(i * 1.7) * Math.exp(-((t + 0.25) % 0.5) * 80);
    buf.writeInt16LE(Math.max(-32767, Math.min(32767, Math.round(v * 32767))), 44 + i * 2);
  }
  writeFileSync(file, buf);
  return file;
}

const ACCEPTED = ["span.lm-song__artist", "span.lm-song__alt"]; // the alt title lives inside the artist line
const SETTINGS = ["gameplay", "audio", "calibration", "performance", "haptics", "accessibility"];
const CUSTOM = ["notes", "colors", "effects", "scene", "ui"];

function fakeResult(over = {}) {
  return {
    songId: "hyperlane-2099",
    difficulty: "master",
    lanes: 6,
    score: 1000000,
    accuracy: 100,
    maxCombo: 1188,
    total: 1188,
    counts: { perfect: 1188, great: 0, good: 0, bad: 0, miss: 0 },
    rank: "SSS",
    stars: 5,
    fullCombo: true,
    allPerfect: true,
    autoplay: false,
    speed: 7,
    meanOffsetMs: 0,
    hitErrorStdMs: 0,
    playedAt: Date.now(),
    ...over,
  };
}

/** A finished play of a known song, so the home shows its "Continuar" row. */
async function seedLastPlayed(page) {
  await page.evaluate((r) => window.__luminote.records.submit({ ...r, playedAt: Date.now() }), fakeResult({ songId: "yozakura-signal", difficulty: "normal", lanes: 4, score: 912345, accuracy: 93.2, rank: "A", stars: 2, fullCombo: false, allPerfect: false, total: 275, maxCombo: 200, counts: { perfect: 220, great: 40, good: 8, bad: 3, miss: 4 } }));
}

/**
 * Gameplay Beatrix (optional side figure): when shown she must stay left of the lanes
 * (incl. their flare and hit bursts) and clear of the HUD. Adds a hard issue otherwise.
 */
async function checkBeatrix(page, tag, states, state) {
  const r = await page.evaluate(() => {
    const bx = document.querySelector(".lm-play__bx");
    if (!bx || bx.classList.contains("is-off") || getComputedStyle(bx).display === "none") return { shown: false };
    const b = bx.getBoundingClientRect();
    const lay = window.__luminote.ctx.renderer.laneLayout();
    const hits = [];
    for (const sel of [".lm-hud__song", ".lm-hud__score", ".lm-hud__pause", ".lm-hud__judge", ".lm-hud__combo", ".lm-play__intro"]) {
      for (const e of document.querySelectorAll(sel)) {
        const q = e.getBoundingClientRect();
        if (q.width < 1 || q.height < 1) continue;
        if (Math.min(b.right, q.right) - Math.max(b.left, q.left) > 1 && Math.min(b.bottom, q.bottom) - Math.max(b.top, q.top) > 1) hits.push(sel);
      }
    }
    return { shown: true, box: [b.left, b.top, b.right, b.bottom].map(Math.round), lanesLeft: Math.round(lay.left), gap: Math.round(lay.left - b.right), hits };
  });
  if (!r.shown) {
    console.log(`${tag.padEnd(36)} beatrix: oculta (sem espaço livre)`);
    return;
  }
  const bad = r.gap < 12 || r.hits.length > 0;
  console.log(`${tag.padEnd(36)} beatrix: ${bad ? "SOBREPÕE" : "ok"} box=${r.box.join(",")} faixas@${r.lanesLeft} folga=${r.gap}px${r.hits.length ? " × " + r.hits.join(" ") : ""}`);
  if (bad) {
    states[state]?.issues.push({ type: "overlap", a: "beatrix", b: r.hits.join(" ") || "faixas", box: r.box });
    hardFails++;
  }
}

const browser = await launch();
const report = { url, startedAt: new Date().toISOString(), viewports: {} };
let hardFails = 0;
let targetFails = 0;
const allErrors = [];

for (const vp of vps) {
  const ctx = await browser.newContext({
    viewport: { width: vp.width, height: vp.height },
    deviceScaleFactor: 1, // screenshots at DPR 1 are enough for layout checks (CSS px are what matters)
    isMobile: vp.mobile,
    hasTouch: vp.mobile,
    locale: "pt-BR",
  });
  const page = await ctx.newPage();
  const { errors } = collectErrors(page, `${vp.name} `);
  const dir = join(outDir, "layout", vp.name);
  mkdirSync(dir, { recursive: true });
  const states = {};
  report.viewports[vp.name] = { label: vp.label, states };

  const check = async (state, opts = {}) => {
    if (!want(state)) return;
    await sleep(opts.settle ?? 0);
    const issues = await page.evaluate(detectLayout, { scope: opts.scope, ignore: opts.ignore });
    const stale = opts.scope ? null : await page.evaluate(detectStaleDom);
    // minor: a few % of an icon/glyph box cut, or an ellipsis that still shows ≥ 90 % of the text
    const minor = (i) => (i.type === "truncated" || i.type === "clipped" || i.type === "offscreen") && i.vis >= 0.9;
    const hard = issues.filter((i) => i.type !== "target" && !minor(i));
    const minorList = issues.filter(minor);
    // accepted by design: secondary lines that end in an ellipsis while the full text is shown elsewhere
    const accepted = (i) => ACCEPTED.some((a) => (i.el ?? "").startsWith(a));
    for (let k = hard.length - 1; k >= 0; k--) if ((hard[k].type === "truncated" || hard[k].type === "clipped") && accepted(hard[k])) minorList.push(...hard.splice(k, 1));
    const tg = issues.filter((i) => i.type === "target");
    if (stale && (stale.screens !== 1 || stale.transitioning)) hard.push({ type: "stale-dom", ...stale });
    states[state] = { issues: hard, minor: minorList, targets: tg };
    hardFails += hard.length;
    targetFails += tg.length;
    if (shots) await page.screenshot({ path: join(dir, `${state}.jpg`), type: "jpeg", quality: 72 });
    const brief = hard.map((i) => `${i.type}:${i.el ?? i.a + " × " + i.b}${i.vis !== undefined ? ` (${i.vis})` : ""}`);
    console.log(`${vp.name} ${state.padEnd(28)} ${hard.length ? "ISSUES " + hard.length : "ok"}${tg.length ? `  targets<44: ${tg.length}` : ""}${brief.length ? "\n    " + brief.slice(0, 8).join("\n    ") : ""}`);
  };

  try {
    await bootToHome(page, url);
    // ----------------------------------------------------------- title + home
    if (want("title")) {
      await go(page, "title", undefined, "fade", 2400);
      await check("title");
      await page.mouse.click(vp.width / 2, vp.height * 0.8);
      await waitScreen(page, "home");
    }
    await go(page, "home", undefined, "fade", 1200);
    await check("home");
    if (want("home")) {
      // with a last played song: the "Continuar" row must never sit under the menu grid
      await seedLastPlayed(page);
      await go(page, "records", undefined, "fade", 300);
      await go(page, "home", undefined, "fade", 1200);
      await check("home-continue");
      await page.evaluate(() => window.__luminote.records.clearAll?.());
    }

    // ----------------------------------------------------------- library: each song × each difficulty
    if (want("library")) {
      await page.evaluate(() => window.__luminote.records.clearAll?.());
      await go(page, "library", undefined, "fade", 1500);
      await check("library");
      for (const [id, diffs] of SONGS) {
        const card = page.locator(`.lm-song[data-id="${id}"]`);
        if (!(await card.count())) {
          console.log(`  (sem card ${id})`);
          continue;
        }
        await card.first().scrollIntoViewIfNeeded();
        await card.first().click();
        await sleep(500);
        for (const d of diffs) {
          const tab = page.locator(`.lm-dtab--${d}`);
          if (await tab.count()) {
            await tab.first().scrollIntoViewIfNeeded();
            await tab.first().click();
          }
          await sleep(350);
          await check(`library-${id.split("-")[0]}-${d}`);
        }
      }
      // search with text + no result state
      await page.fill(".lm-lib__search-input", "hoshi");
      await sleep(400);
      await check("library-search");
      await page.fill(".lm-lib__search-input", "zzzz");
      await sleep(400);
      await check("library-search-empty");
      await page.fill(".lm-lib__search-input", "");
    }

    // ----------------------------------------------------------- play HUD / pause / countdown
    if (want("play")) {
      for (const [song, diff] of [
        ["yozakura-signal", "expert"],
        ["hyperlane-2099", "master"],
      ]) {
        await go(page, "play", { songId: song, difficulty: diff, autoplay: true }, "zoom", 0);
        await page.waitForFunction(() => window.__luminote.activePlay()?.clock.playing, null, { timeout: 20000 });
        await check(`play-intro-${diff}`, { settle: 300 });
        await page.waitForFunction(() => {
          const c = window.__luminote.activePlay();
          return c && c.clock.nowMs() > c.chart.firstNoteMs + 1500;
        }, null, { timeout: 30000 });
        await check(`play-hud-${diff}`);
        await checkBeatrix(page, `${vp.name} play-hud-${diff}`, states, `play-hud-${diff}`);
        await page.evaluate(() => window.dispatchEvent(new CustomEvent("luminote:pause-request")));
        await sleep(600);
        await check(`play-pause-${diff}`, { scope: ".lm-pause" });
        await page.locator(".lm-pause .lm-btn--primary").click();
        await sleep(250);
        await check(`play-countdown-${diff}`);
        await sleep(2000);
      }
      await go(page, "library", undefined, "fade", 600);
    }

    // ----------------------------------------------------------- results variants
    if (want("results")) {
      const shared = await page.evaluate(async () => {
        const m = await import("/src/ui/components/shared.ts");
        return !!m.uiState;
      }).catch(() => false);
      const variants = [
        // played, with misses, first play of the chart → new record, histogram present
        ["results-misses-newrecord", fakeResult({ songId: "yozakura-signal", difficulty: "expert", lanes: 4, score: 812345, accuracy: 88.42, maxCombo: 211, total: 690, counts: { perfect: 480, great: 120, good: 40, bad: 20, miss: 30 }, rank: "B", stars: 1, fullCombo: false, allPerfect: false, meanOffsetMs: 12.4, hitErrorStdMs: 31.5 }), "clear"],
        // improved record with previous shown, 1 000 000 / 100,00 % (widest numbers)
        ["results-ap-improved", fakeResult({ playedAt: Date.now() + 5 }), "prev"],
        // worse than the record
        ["results-worse", fakeResult({ score: 954321, accuracy: 96.12, rank: "S", stars: 3, fullCombo: false, allPerfect: false, counts: { perfect: 1080, great: 60, good: 20, bad: 8, miss: 20 }, maxCombo: 600, playedAt: Date.now() + 9 }), "keep"],
        // demo (autoplay): not saved
        ["results-demo", fakeResult({ autoplay: true, playedAt: Date.now() + 12 }), "demo"],
      ];
      for (const [name, r, mode] of variants) {
        await page.evaluate(
          async ([r, mode, shared]) => {
            const L = window.__luminote;
            if (mode === "clear") L.records.clearAll?.();
            if (mode === "prev") L.records.submit({ ...r, score: 990001, accuracy: 99.1, rank: "SS", stars: 4, allPerfect: false, playedAt: r.playedAt - 1000 });
            L.ctx.session.lastRecord = r.autoplay ? undefined : L.records.submit(r);
            L.ctx.session.lastResult = r;
            if (shared) {
              const m = await import("/src/ui/components/shared.ts");
              const hist = new Uint16Array(30);
              for (let i = 0; i < 30; i++) hist[i] = Math.round(80 * Math.exp(-(((i - 15.5) / 4) ** 2)) + (r.counts.miss ? 3 : 0));
              m.uiState.hitStats = { songId: r.songId, playedAt: r.playedAt, count: r.total - r.counts.miss, mean: r.meanOffsetMs, std: r.hitErrorStdMs || 9, fast: 210, slow: 260, histogram: hist };
            }
          },
          [r, mode, shared],
        );
        await go(page, "results", undefined, "fade", 0);
        await sleep(5200); // score roll + rank slam
        await check(name);
      }
    }

    // ----------------------------------------------------------- records (empty + data)
    if (want("records")) {
      await page.evaluate(() => window.__luminote.records.clearAll?.());
      await go(page, "records", undefined, "fade", 1200);
      await check("records-empty");
      await page.evaluate(() => {
        const L = window.__luminote;
        const base = { lanes: 4, speed: 7, meanOffsetMs: 0, hitErrorStdMs: 10, autoplay: false };
        const mk = (songId, difficulty, lanes, score, accuracy, rank, stars, fc, ap, i) => ({ ...base, songId, difficulty, lanes, score, accuracy, rank, stars, fullCombo: fc, allPerfect: ap, maxCombo: 500, total: 500, counts: { perfect: 400, great: 80, good: 10, bad: 5, miss: 5 }, playedAt: Date.now() - i * 3600e3 });
        const rows = [
          mk("yozakura-signal", "easy", 4, 1000000, 100, "SSS", 5, true, true, 1),
          mk("yozakura-signal", "normal", 4, 987654, 98.76, "SS", 4, true, false, 2),
          mk("yozakura-signal", "hard", 4, 912345, 93.21, "A", 2, false, false, 3),
          mk("yozakura-signal", "expert", 4, 701234, 72.5, "C", 1, false, false, 4),
          mk("hyperlane-2099", "normal", 4, 955555, 96.1, "S", 3, false, false, 5),
          mk("hyperlane-2099", "hard", 6, 888888, 89.9, "B", 1, false, false, 6),
          mk("hyperlane-2099", "expert", 6, 654321, 66.6, "D", 1, false, false, 7),
          mk("hyperlane-2099", "master", 6, 999999, 99.99, "SSS", 5, true, false, 8),
          mk("hoshizora-orbit", "easy", 4, 1000000, 100, "SSS", 5, true, true, 9),
          mk("hoshizora-orbit", "hard", 6, 934567, 95.2, "S", 3, true, false, 10),
        ];
        for (const r of rows) L.records.submit(r);
        L.records.toggleFavorite("hyperlane-2099");
      });
      await go(page, "records", undefined, "fade", 1400);
      await check("records-data");
    }

    // ----------------------------------------------------------- customize tabs
    if (want("customize")) {
      await go(page, "customize", undefined, "fade", 1200);
      for (const [i, t] of CUSTOM.entries()) {
        await page.locator(".lm-tabs .lm-tab").nth(i).click();
        await sleep(450);
        await check(`customize-${t}`);
      }
    }

    // ----------------------------------------------------------- settings sections
    if (want("settings")) {
      for (const s of SETTINGS) {
        await go(page, "settings", { section: s }, "fade", 1100);
        await check(`settings-${s}`);
      }
      // calibration running state
      if (want("settings-calibration")) {
        await go(page, "settings", { section: "calibration" }, "fade", 900);
        const start = page.locator(".lm-set__content .lm-btn--primary").first();
        if (await start.count()) {
          await start.click();
          await sleep(1600);
          await check("settings-calibration-running");
        }
      }
    }

    // ----------------------------------------------------------- credits + OFL modal
    if (want("credits")) {
      await go(page, "credits", undefined, "fade", 1200);
      await check("credits");
      const b = page.locator(".lm-cred__font .lm-btn").first();
      if (await b.count()) {
        await b.scrollIntoViewIfNeeded();
        await b.click();
        await sleep(900);
        await check("credits-ofl-modal");
        await page.keyboard.press("Escape");
        await sleep(500);
      }
    }

    // ----------------------------------------------------------- import ("Importar minha música"): hub + review (not saved)
    if (want("import")) {
      await go(page, "import", undefined, "fade", 1200);
      await check("import");
      if (want("import-review")) {
        await page.setInputFiles(".lm-imp__input-file", testWav(join(outDir, "layout-import.wav")));
        await page.waitForSelector(".lm-imp__form", { timeout: 60000 });
        await sleep(800);
        await check("import-review");
        await page.evaluate(() => window.__luminote.router.back?.() ?? window.__luminoteBack?.());
        await sleep(600);
      }
    }

    // ----------------------------------------------------------- editor (placeholder or real)
    if (want("editor")) {
      await go(page, "editor", undefined, "fade", 1500);
      await check("editor");
      // editing view: open the selected catalog chart, then each side tab
      const edit = page.locator(".lme-row--2 .lm-btn--primary").first();
      if ((await edit.count()) && !(await edit.isDisabled())) {
        await edit.click();
        await page.waitForSelector(".lme-main", { timeout: 15000 });
        await sleep(1200);
        await check("editor-edit-notes");
        const tabs = page.locator(".lme-tabs .lm-seg__opt");
        const names = ["notes", "tempo", "chart", "file"];
        for (let i = 1; i < Math.min(4, await tabs.count()); i++) {
          await tabs.nth(i).click();
          await sleep(500);
          await check(`editor-edit-${names[i]}`);
        }
        await page.evaluate(() => window.__luminote.ctx.audio.stopSong?.());
      }
    }
  } catch (e) {
    console.log(`${vp.name} FALHA no tour: ${e.message.split("\n")[0]}`);
    report.viewports[vp.name].error = e.message;
    hardFails++;
    await page.screenshot({ path: join(dir, `_error.jpg`), type: "jpeg", quality: 70 }).catch(() => undefined);
  }
  allErrors.push(...errors);
  await ctx.close();
}
// ----------------------------------------------------------- home sweep (fast, every phone size)
if (!flag("no-home-sweep") && want("home")) {
  const HOME_SIZES = arg("home-sizes", "640x360,732x412,800x369,844x390,915x412,960x432,1024x768,1280x800").split(",");
  const sweep = {};
  report.homeSweep = sweep;
  for (const vp of VIEWPORTS.filter((v) => HOME_SIZES.includes(v.name))) {
    const ctx = await browser.newContext({ viewport: { width: vp.width, height: vp.height }, deviceScaleFactor: 1, isMobile: vp.mobile, hasTouch: vp.mobile, locale: "pt-BR" });
    const page = await ctx.newPage();
    const { errors } = collectErrors(page, `${vp.name} `);
    const dir = join(outDir, "layout", "home-sweep");
    mkdirSync(dir, { recursive: true });
    try {
      await bootToHome(page, url);
      await page.evaluate(() => window.__luminote.records.clearAll?.());
      for (const state of ["home", "home-continue"]) {
        if (state === "home-continue") await seedLastPlayed(page);
        await go(page, "records", undefined, "fade", 300);
        await go(page, "home", undefined, "fade", 1300);
        const issues = await page.evaluate(detectLayout, {});
        const minor = (i) => (i.type === "truncated" || i.type === "clipped" || i.type === "offscreen") && i.vis >= 0.9;
        const hard = issues.filter((i) => i.type !== "target" && !minor(i));
        const tg = issues.filter((i) => i.type === "target");
        // the count must be the whole library (official + pack + imported), never a stale number
        const count = await page.evaluate(() => {
          const t = document.querySelector(".lm-playcard__meta")?.textContent ?? "";
          return { text: t, n: window.__luminote.ctx.library.songs().length };
        });
        if (!count.text.includes(String(count.n))) hard.push({ type: "stale-count", el: count.text, want: count.n });
        if (state === "home-continue" && !(await page.locator(".lm-continue").count())) hard.push({ type: "missing", el: ".lm-continue" });
        sweep[`${vp.name}/${state}`] = { issues: hard, targets: tg };
        hardFails += hard.length;
        targetFails += tg.length;
        if (shots) await page.screenshot({ path: join(dir, `${vp.name}-${state}.jpg`), type: "jpeg", quality: 72 });
        const brief = hard.map((i) => `${i.type}:${i.el ?? i.a + " × " + i.b}${i.vis !== undefined ? ` (${i.vis})` : ""}`);
        console.log(`${vp.name} ${("sweep " + state).padEnd(28)} ${hard.length ? "ISSUES " + hard.length : "ok"}${tg.length ? `  targets<44: ${tg.length}` : ""}${brief.length ? "\n    " + brief.slice(0, 8).join("\n    ") : ""}`);
      }
    } catch (e) {
      console.log(`${vp.name} FALHA na varredura da home: ${e.message.split("\n")[0]}`);
      sweep[`${vp.name}/error`] = e.message;
      hardFails++;
    }
    allErrors.push(...errors);
    await ctx.close();
  }
}
await browser.close();

report.errors = [...new Set(allErrors)];
report.summary = { hardIssues: hardFails, smallTargets: targetFails };
const f = writeJson("layout-report.json", report);
console.log(`\nproblemas de layout: ${hardFails} · alvos < 44 px: ${targetFails} · erros de página: ${report.errors.length}\nrelatório: ${f}`);
if (report.errors.length) console.log(report.errors.slice(0, 20).join("\n"));
process.exit(hardFails || (flag("strict-targets") && targetFails) ? 1 : 0);
