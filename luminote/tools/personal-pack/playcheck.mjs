// Plays every song of the personal pack in the real game (headless Chromium, autoplay) and checks that
// it loads, plays to the end and shows the results screen with an all-Perfect 1,000,000 score.
// Also loads every difficulty's chart through the app's library.
//   node tools/personal-pack/playcheck.mjs [--diff=master (falls back to the hardest shipped)] [--par=4] [--only=a,b] [--out=report.json]
// Starts its own dev server on a free port (game/e2e/lib.mjs) and stops it at exit.
import { writeFileSync } from "node:fs";
import { arg, bootToHome, collectErrors, go, launch, sleep, startServer, stopServer, waitScreen } from "../../game/e2e/lib.mjs";

const diff = arg("diff", "master");
const par = Number(arg("par", "4"));
const only = arg("only", "").split(",").filter(Boolean);
const outFile = arg("out", "");
const url = await startServer();
const browser = await launch();
const results = [];
try {
  const probe = await browser.newPage({ viewport: { width: 915, height: 412 } });
  await bootToHome(probe, url);
  const ids = await probe.evaluate(async () => {
    const L = window.__luminote;
    const songs = (await L.library.load()).filter((s) => s.meta.category === "personal" && !s.baseUrl.startsWith("notex-user:"));
    const out = [];
    for (const s of songs) {
      const charts = [];
      for (const ref of s.meta.charts) {
        try {
          const c = await L.library.loadChart(s, ref.difficulty);
          charts.push({ d: ref.difficulty, notes: c.notes.length, lanes: c.lanes });
        } catch (e) {
          charts.push({ d: ref.difficulty, error: String(e) });
        }
      }
      out.push({ id: s.meta.id, durationMs: s.meta.durationMs, charts });
    }
    return out;
  });
  await probe.close();
  const queue = ids.filter((s) => !only.length || only.includes(s.id));
  console.log(`pack: ${ids.length} músicas; tocando ${queue.length} (${diff}, ${par} em paralelo)`);

  async function worker() {
    const page = await browser.newPage({ viewport: { width: 915, height: 412 } });
    const { errors } = collectErrors(page);
    await bootToHome(page, url);
    await page.evaluate(() => window.__luminote.settings.update({ performance: { quality: "low", renderScale: 0.5 } }));
    for (let s = queue.shift(); s; s = queue.shift()) {
      const t0 = Date.now();
      const r = { id: s.id, charts: s.charts, ok: false, fails: [] };
      for (const c of s.charts) if (c.error) r.fails.push(`chart ${c.d}: ${c.error}`);
      const e0 = errors.length;
      try {
        // the requested difficulty, or the song's hardest one when it doesn't ship that difficulty
        const order = ["easy", "normal", "hard", "expert", "master"];
        const have = s.charts.filter((c) => !c.error).map((c) => c.d);
        const d = have.includes(diff) ? diff : have.sort((a, b) => order.indexOf(b) - order.indexOf(a))[0];
        r.diff = d;
        await go(page, "play", { songId: s.id, difficulty: d, autoplay: true }, "zoom", 0);
        await page.waitForFunction(() => window.__luminote.activePlay()?.clock.playing, null, { timeout: 60000 });
        const res = await page.evaluate(async () => {
          const c = window.__luminote.activePlay();
          while (!c.result) await new Promise((r) => setTimeout(r, 250));
          const x = c.result;
          return { score: x.score, rank: x.rank, counts: x.counts, maxCombo: x.maxCombo, notes: c.chart.notes.length };
        });
        await waitScreen(page, "results", 30000);
        r.result = res;
        if (res.score !== 1_000_000) r.fails.push(`score ${res.score}`);
        if (res.counts.miss || res.counts.bad || res.counts.good || res.counts.great) r.fails.push(`counts ${JSON.stringify(res.counts)}`);
        await page.evaluate(() => window.__luminote.router.go("library", undefined, "fade"));
        await waitScreen(page, "library");
      } catch (e) {
        r.fails.push(String(e.message ?? e).split("\n")[0]);
        await page.evaluate(() => window.__luminote.router.go("library", undefined, "fade")).catch(() => undefined);
        await sleep(1500);
      }
      const errs = errors.slice(e0);
      if (errs.length) r.fails.push(...errs.slice(0, 3));
      r.ok = r.fails.length === 0;
      r.seconds = Math.round((Date.now() - t0) / 1000);
      results.push(r);
      console.log(`${r.ok ? "OK   " : "FALHA"} ${s.id.padEnd(28)} ${r.result ? `${r.result.notes} notas score=${r.result.score} rank=${r.result.rank}` : ""} (${r.seconds}s)${r.fails.length ? "\n   " + r.fails.join("\n   ") : ""}`);
    }
    await page.close();
  }
  await Promise.all(Array.from({ length: Math.max(1, par) }, worker));
} finally {
  await browser.close();
  stopServer();
}
if (outFile) writeFileSync(outFile, JSON.stringify(results, null, 1));
console.log(`\n${results.filter((r) => r.ok).length}/${results.length} OK`);
process.exit(results.length && results.every((r) => r.ok) ? 0 : 1);
