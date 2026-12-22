#!/usr/bin/env node
/**
 * Audio/visual sync e2e (Agent 5).
 *
 * Wraps renderer.frame() to sample, on every drawn frame, the time the renderer
 * used for the notes (renderer.vMs, from PlayFrame.visualMs) against the audio
 * clock (ctrl.clock.perfToSongMs at the frame's start). For every note it finds
 * the two frames around its crossing of the hit line (z = (timeMs − vMs)/approach
 * changes sign), interpolates the crossing instant and converts it to song time:
 *   error = songTimeAtCrossing − note.timeMs   (expected ≈ −visualOffsetMs)
 * Also: vMs monotonic, the z written to the GPU buffer equals (timeMs − vMs)/approach.
 *
 *   node e2e/sync.mjs [--url=…] [--seconds=40]
 * Output: e2e/out/sync-report.json
 */
import { arg, bootToHome, collectErrors, go, launch, sleep, startServer, writeJson } from "./lib.mjs";

const url = await startServer();
const seconds = Number(arg("seconds", "40"));
const browser = await launch();
const ctx = await browser.newContext({ viewport: { width: 915, height: 412 }, deviceScaleFactor: 1, isMobile: true, hasTouch: true });
const page = await ctx.newPage();
const { errors } = collectErrors(page);
await bootToHome(page, url);
const CASES = [
  { song: "hyperlane-2099", diff: "master", visualOffsetMs: 0, quality: "low" },
  { song: "yozakura-signal", diff: "expert", visualOffsetMs: 0, quality: "high" },
  { song: "hoshizora-orbit", diff: "hard", visualOffsetMs: 30, quality: "low" },
];
const out = [];
for (const c of CASES) {
  await page.evaluate((c) => window.__luminote.settings.update({ gameplay: { visualOffsetMs: c.visualOffsetMs }, performance: { quality: c.quality } }), c);
  await go(page, "play", { songId: c.song, difficulty: c.diff, autoplay: true }, "fade", 0);
  await page.waitForFunction(() => window.__luminote.activePlay()?.clock.playing, null, { timeout: 30000 });
  await page.evaluate(() => {
    const L = window.__luminote;
    const r = L.ctx.renderer;
    const ctrl = L.activePlay();
    const orig = r.frame;
    const S = (window.__sync = { frames: [], zChecks: 0, zBad: 0, orig });
    r.frame = function (dt, u) {
      const p = performance.now();
      const clockAtStart = ctrl.clock.perfToSongMs(p);
      const pfMs = this.pf ? this.pf.visualMs : NaN;
      orig.call(this, dt, u);
      if (!this.playing && !this.ctrl) return;
      S.frames.push([p, this.vMs, clockAtStart, pfMs]);
      // GPU buffer z of the heads vs the formula
      const n = this.nHeads | 0;
      const d = this.noteData;
      const cap = this.noteCap;
      if (n && d && S.zChecks < 20000) {
        for (let i = 0; i < n; i++) {
          const o = (cap + i) * 12;
          const z = d[o + 1];
          if (!(Math.abs(z) < 2) || d[o + 10] || d[o + 7] < 1) continue; // skip held / missed heads
          S.zChecks++;
          // find a note on that lane whose formula z matches
          const laneX = d[o];
          let ok = false;
          for (const note of ctrl.chart.notes) {
            const zx = (note.timeMs - this.vMs) / this.appr;
            if (Math.abs(zx - z) < 1e-4 && Math.abs(((note.lane + 0.5) / ctrl.chart.lanes) * 2 - 1 - laneX) < 1e-4) {
              ok = true;
              break;
            }
          }
          if (!ok) S.zBad++;
        }
      }
    };
  });
  await sleep(seconds * 1000);
  const r = await page.evaluate((visualOffsetMs) => {
    const L = window.__luminote;
    const ctrl = L.activePlay();
    const S = window.__sync;
    L.ctx.renderer.frame = S.orig;
    const F = S.frames;
    let mono = 0;
    const drawVsClock = [];
    const pfDiff = [];
    for (let i = 0; i < F.length; i++) {
      if (i && F[i][1] < F[i - 1][1] - 0.01) mono++;
      drawVsClock.push(F[i][1] - visualOffsetMs - F[i][2]);
      if (Number.isFinite(F[i][3])) pfDiff.push(F[i][1] - F[i][3]);
    }
    const errs = [];
    for (const n of ctrl.chart.notes) {
      for (let i = 1; i < F.length; i++) {
        const a = n.timeMs - F[i - 1][1];
        const b = n.timeMs - F[i][1];
        if (a > 0 && b <= 0) {
          const k = a / (a - b);
          const pCross = F[i - 1][0] + k * (F[i][0] - F[i - 1][0]);
          errs.push(ctrl.clock.perfToSongMs(pCross) - n.timeMs);
          break;
        }
      }
    }
    const stat = (a) => {
      const s = a.slice().sort((x, y) => x - y);
      const abs = a.map(Math.abs).sort((x, y) => x - y);
      const mean = a.reduce((x, y) => x + y, 0) / Math.max(1, a.length);
      return { n: a.length, mean: +mean.toFixed(2), p50: +(s[Math.floor(s.length / 2)] ?? 0).toFixed(2), absP95: +(abs[Math.floor(abs.length * 0.95)] ?? 0).toFixed(2), absMax: +(abs[abs.length - 1] ?? 0).toFixed(2) };
    };
    const ivs = [];
    for (let i = 1; i < F.length; i++) ivs.push(F[i][0] - F[i - 1][0]);
    return { frames: F.length, frameIntervalMs: stat(ivs), nonMonotonic: mono, drawMinusClockMs: stat(drawVsClock), rendererVsPlayFrameMs: stat(pfDiff), crossingErrorMs: stat(errs), zChecks: S.zChecks, zBad: S.zBad };
  }, c.visualOffsetMs);
  const ok = r.nonMonotonic === 0 && r.zBad === 0 && Math.abs(r.crossingErrorMs.mean + c.visualOffsetMs) < 3 && r.rendererVsPlayFrameMs.absMax < 0.01;
  out.push({ ...c, ...r, ok });
  console.log(`${ok ? "OK   " : "FALHA"} ${c.song}/${c.diff} visualOffset=${c.visualOffsetMs}: ${r.frames} quadros, cruzamento Δ média ${r.crossingErrorMs.mean} ms |p95| ${r.crossingErrorMs.absP95} |máx| ${r.crossingErrorMs.absMax} (n=${r.crossingErrorMs.n}); desenho−relógio média ${r.drawMinusClockMs.mean} |p95| ${r.drawMinusClockMs.absP95}; intervalo ${r.frameIntervalMs.mean} ms; não-monotônico ${r.nonMonotonic}; z GPU ${r.zChecks - r.zBad}/${r.zChecks}`);
  await go(page, "library", undefined, "fade", 500);
}
await page.evaluate(() => window.__luminote.settings.update({ gameplay: { visualOffsetMs: 0 } }));
await browser.close();
const f = writeJson("sync-report.json", { url, seconds, cases: out, errors: [...new Set(errors)] });
console.log(`\n${out.filter((o) => o.ok).length}/${out.length} OK · erros de página: ${new Set(errors).size} · ${f}`);
process.exit(out.every((o) => o.ok) ? 0 : 1);
