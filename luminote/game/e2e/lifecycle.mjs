#!/usr/bin/env node
/**
 * Play lifecycle e2e (Agent 5): lane mapping, chords, pause/resume (button,
 * luminote:pause-request, visibilitychange, window blur), restart, quit, a second
 * song after the first, leaked listeners / audio voices, heap over 6 plays.
 *
 *   node e2e/lifecycle.mjs [--url=…] [--size=915x412]
 * Output: e2e/out/lifecycle-report.json
 */
import { arg, bootToHome, collectErrors, go, launch, sleep, startServer, waitScreen, writeJson } from "./lib.mjs";

const url = await startServer();
const [W, H] = arg("size", "915x412").split("x").map(Number);
const browser = await launch();
const ctx = await browser.newContext({ viewport: { width: W, height: H }, deviceScaleFactor: 1, isMobile: true, hasTouch: true, locale: "pt-BR" });
const page = await ctx.newPage();
const { errors } = collectErrors(page);
const checks = [];
const check = (name, ok, detail) => {
  checks.push({ name, ok: !!ok, ...(detail !== undefined ? { detail } : {}) });
  console.log(`${ok ? "OK   " : "FALHA"} ${name}${detail !== undefined ? " — " + JSON.stringify(detail) : ""}`);
};
const cdp = await ctx.newCDPSession(page);
async function listeners() {
  const counts = {};
  for (const [name, expr] of [
    ["window", "window"],
    ["document", "document"],
  ]) {
    const { result } = await cdp.send("Runtime.evaluate", { expression: expr });
    const { listeners: ls } = await cdp.send("DOMDebugger.getEventListeners", { objectId: result.objectId });
    for (const l of ls) counts[`${name}.${l.type}`] = (counts[`${name}.${l.type}`] ?? 0) + 1;
  }
  return counts;
}
const audioState = () =>
  page.evaluate(() => {
    const a = window.__luminote.ctx.audio;
    return { ctx: a.context.state, songVoice: !!a.songVoice, songBuffer: !!a.songBuffer, previews: a.previewCycles?.length ?? 0, metro: a.metroSources?.length ?? 0 };
  });
const clock = () => page.evaluate(() => window.__luminote.activePlay()?.clock.nowMs() ?? null);
const startPlay = async (songId, difficulty) => {
  await go(page, "play", { songId, difficulty, autoplay: false }, "fade", 0);
  await page.waitForFunction(() => window.__luminote.activePlay()?.clock.playing, null, { timeout: 30000 });
};

await bootToHome(page, url);
await go(page, "library", undefined, "fade", 800);
const base = await listeners();

// ------------------------------------------------------------------ lane mapping (6K) + chords
await startPlay("hyperlane-2099", "master");
await sleep(800);
const map = await page.evaluate(() => {
  const L = window.__luminote;
  const c = L.activePlay();
  const lay = L.ctx.renderer.laneLayout();
  const lanes = c.chart.lanes;
  const lw = lay.width / lanes;
  let bad = 0;
  const samples = [];
  for (let x = 0; x < innerWidth; x += 1) {
    const got = c.laneAt(x);
    const rel = (x - lay.left) / lw;
    const exp = rel < -1 ? -1 : rel < 0 ? 0 : rel >= lanes + 1 ? -1 : rel >= lanes ? lanes - 1 : Math.floor(rel);
    if (got !== exp && Math.abs(rel - Math.round(rel)) > 0.01) {
      bad++;
      if (samples.length < 5) samples.push({ x, got, exp });
    }
  }
  // real pointer events at each lane centre → lanesDown
  const surf = document.querySelector(".lm-play__surface");
  const down = [];
  for (let l = 0; l < lanes; l++) {
    const x = lay.left + (l + 0.5) * lw;
    surf.dispatchEvent(new PointerEvent("pointerdown", { pointerId: 500 + l, pointerType: "touch", clientX: x, clientY: lay.hitLineY - 20, bubbles: true, cancelable: true }));
  }
  const f = c.tick();
  for (let l = 0; l < lanes; l++) down.push(f.lanesDown[l]);
  for (let l = 0; l < lanes; l++) surf.dispatchEvent(new PointerEvent("pointerup", { pointerId: 500 + l, pointerType: "touch", bubbles: true }));
  const f2 = c.tick();
  // chords in the chart
  const byT = new Map();
  for (const n of c.chart.notes) byT.set(Math.round(n.timeMs), (byT.get(Math.round(n.timeMs)) ?? 0) + 1);
  const chords = [...byT.values()].filter((v) => v > 1).length;
  return { lanes, left: Math.round(lay.left), width: Math.round(lay.width), vw: innerWidth, bad, samples, down, released: f2.lanesDown.every((d) => !d), chords };
});
check("6 faixas: x → faixa em toda a largura (margem de 1 faixa nas bordas)", map.bad === 0, { left: map.left, width: map.width, vw: map.vw, bad: map.bad, samples: map.samples });
check("6 toques simultâneos (multi-touch) acendem as 6 faixas e soltam", map.down.every(Boolean) && map.released, map.down);
check("chart master tem acordes (testados na jogada perfeita)", map.chords > 0, map.chords);

// ------------------------------------------------------------------ pause via luminote:pause-request
await page.waitForFunction(() => window.__luminote.activePlay().clock.nowMs() > 3000, null, { timeout: 20000 });
await page.evaluate(() => window.dispatchEvent(new CustomEvent("luminote:pause-request")));
await sleep(300);
const t1 = await clock();
const st1 = await page.evaluate(() => ({ paused: window.__luminote.activePlay().paused, open: document.querySelector(".lm-pause")?.classList.contains("is-open") }));
await sleep(1500);
const t2 = await clock();
check("luminote:pause-request pausa e abre o menu", st1.paused && st1.open, st1);
check("relógio congelado na pausa", Math.abs(t2 - t1) < 5, { t1, t2 });
await page.evaluate(() => {
  const c = window.__luminote.activePlay();
  const orig = c.resume;
  c.resume = function () {
    orig.call(this);
    window.__resumedAt = this.clock.nowMs();
  };
});
await page.locator(".lm-pause .lm-btn--primary").click();
const counts = [];
for (let i = 0; i < 8; i++) {
  counts.push(await page.evaluate(() => document.querySelector(".lm-play__count")?.textContent || "·"));
  await sleep(250);
}
await page.waitForFunction(() => !window.__luminote.activePlay().paused, null, { timeout: 5000 });
const t3 = await page.evaluate(() => window.__resumedAt);
check("contagem 3-2-1 antes de retomar", counts.join("").includes("3") && counts.join("").includes("1"), counts.join(""));
check("retoma de onde parou (sem salto)", t3 - t2 >= -1 && t3 - t2 < 30, { pausedAt: t2, resumedAt: t3 });

// ------------------------------------------------------------------ visibilitychange (app lifecycle)
await sleep(1000);
await page.evaluate(() => {
  Object.defineProperty(document, "hidden", { configurable: true, get: () => true });
  Object.defineProperty(document, "visibilityState", { configurable: true, get: () => "hidden" });
  document.dispatchEvent(new Event("visibilitychange"));
});
await sleep(600);
const hid = await page.evaluate(() => ({ paused: window.__luminote.activePlay().paused, ctx: window.__luminote.ctx.audio.context.state, loop: window.__luminote.loop.running ?? null }));
await page.evaluate(() => {
  delete document.hidden;
  delete document.visibilityState;
  document.dispatchEvent(new Event("visibilitychange"));
});
await sleep(800);
const vis = await page.evaluate(() => ({ paused: window.__luminote.activePlay().paused, open: document.querySelector(".lm-pause")?.classList.contains("is-open"), ctx: window.__luminote.ctx.audio.context.state }));
check("página oculta: jogo pausado e AudioContext suspenso", hid.paused && hid.ctx === "suspended", hid);
check("página visível de novo: contexto retomado, jogo continua pausado com menu", vis.ctx === "running" && vis.paused && vis.open, vis);

// ------------------------------------------------------------------ restart from pause
const before = await page.evaluate(() => {
  // stand-in for points scored before the restart (the HUD only rewrites the score when it changes)
  document.querySelector(".lm-hud__score-val").textContent = "123.456";
  return window.__luminote.activePlay().session.score.judged;
});
await page.locator(".lm-pause .lm-btn").nth(1).click();
await sleep(600);
const rs = await page.evaluate(() => {
  const c = window.__luminote.activePlay();
  return { now: c.clock.nowMs(), judged: c.session.score.judged, score: c.session.score.score, paused: c.paused, open: document.querySelector(".lm-pause")?.classList.contains("is-open"), hud: document.querySelector(".lm-hud__score-val")?.textContent };
});
check("Reiniciar volta ao começo e zera o placar (HUD também)", rs.now < 500 && rs.judged === 0 && rs.score === 0 && rs.hud === "0" && !rs.paused && !rs.open, { ...rs, judgedBefore: before });

// ------------------------------------------------------------------ window blur pauses
await sleep(500);
await page.evaluate(() => window.dispatchEvent(new Event("blur")));
await sleep(300);
check("perda de foco (blur) pausa", await page.evaluate(() => window.__luminote.activePlay().paused));

// ------------------------------------------------------------------ quit → library, then a second song
await page.locator(".lm-pause .lm-btn").nth(2).click();
await waitScreen(page, "library");
await sleep(800);
const aq = await audioState();
const lq = await listeners();
check("sair: sem voz de música ativa", !aq.songVoice, aq);
check("sair: controlador liberado (activePlay null)", (await page.evaluate(() => window.__luminote.activePlay())) === null);
const leak = (a) => Object.entries(a).filter(([k, v]) => (base[k] ?? 0) !== v);
check("sair: ouvintes de window/document iguais aos de antes do jogo", leak(lq).length === 0, Object.fromEntries(leak(lq).map(([k, v]) => [k, `${base[k] ?? 0}→${v}`])));

await startPlay("hoshizora-orbit", "normal");
await sleep(2500);
const second = await page.evaluate(() => {
  const c = window.__luminote.activePlay();
  return { song: c.chart.def.songId, now: c.clock.nowMs(), playing: c.clock.playing };
});
check("segunda música toca depois da primeira", second.song === "hoshizora-orbit" && second.playing && second.now > -3000, second);
await go(page, "library", undefined, "fade", 600);

// ------------------------------------------------------------------ heap over repeated plays
const heaps = [];
for (let i = 0; i < 6; i++) {
  await startPlay(i % 2 ? "yozakura-signal" : "hyperlane-2099", i % 2 ? "expert" : "master");
  await sleep(3000);
  await go(page, "library", undefined, "fade", 500);
  await page.evaluate(() => window.gc?.());
  await sleep(300);
  heaps.push(await page.evaluate(() => Math.round((performance.memory?.usedJSHeapSize ?? 0) / 1048576 * 10) / 10));
}
const lf = await listeners();
check("heap estável em 6 jogadas (MB após GC)", heaps[5] - heaps[1] < 8, heaps);
check("ouvintes estáveis após 8 jogadas", leak(lf).length === 0, Object.fromEntries(leak(lf).map(([k, v]) => [k, `${base[k] ?? 0}→${v}`])));
check("DOM: 1 tela montada, sem restos de jogo", await page.evaluate(() => document.querySelectorAll("#screens > *").length === 1 && !document.querySelector(".lm-play__surface")));

await browser.close();
const fails = checks.filter((c) => !c.ok);
const f = writeJson("lifecycle-report.json", { url, checks, heaps, errors: [...new Set(errors)] });
console.log(`\n${checks.length - fails.length}/${checks.length} OK · erros de página: ${new Set(errors).size} · ${f}`);
if (errors.length) console.log([...new Set(errors)].slice(0, 10).join("\n"));
process.exit(fails.length ? 1 : 0);
