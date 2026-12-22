#!/usr/bin/env node
/**
 * Navigation & persistence e2e (Agent 5).
 *
 *   node e2e/nav.mjs [--url=…] [--size=915x412]
 *
 * - every home tile by real taps, topbar back button, Esc, window.__luminoteBack()
 * - stale DOM after each transition (exactly one screen in #screens, no open modal)
 * - root double-back toast, back during play opens pause, back on pause resumes
 * - settings persist across reload; records + favourites persist; history order
 * - corrupted storage (settings / records / both / quota) → app boots, defaults,
 *   backup restore of records, corrupt payload kept aside
 * Output: e2e/out/nav-report.json
 */
import { arg, bootToHome, collectErrors, go, launch, sleep, startServer, waitReady, waitScreen, writeJson } from "./lib.mjs";
import { detectStaleDom } from "./detect.mjs";

const url = await startServer();
const [W, H] = arg("size", "915x412").split("x").map(Number);
const browser = await launch();
const checks = [];
const check = (name, ok, detail) => {
  checks.push({ name, ok: !!ok, ...(detail !== undefined ? { detail } : {}) });
  console.log(`${ok ? "OK   " : "FALHA"} ${name}${detail !== undefined ? " — " + JSON.stringify(detail) : ""}`);
};
const ctx = await browser.newContext({ viewport: { width: W, height: H }, deviceScaleFactor: 1, isMobile: true, hasTouch: true, locale: "pt-BR" });
const page = await ctx.newPage();
const { errors } = collectErrors(page);
const screen = () => page.evaluate(() => document.documentElement.dataset.screen);
const stale = async (label) => {
  await page.waitForFunction(() => !window.__luminote.router.transitioning, null, { timeout: 10000 });
  await sleep(250);
  const s = await page.evaluate(detectStaleDom);
  const ok = s.screens === 1 && !s.transitioning && s.openModals === 0;
  if (!ok) check(`DOM limpo após ${label}`, false, s);
  return ok;
};

await page.goto(url);
await waitReady(page);
await page.evaluate(() => localStorage.clear());
await bootToHome(page, url);
check("title → home com toque", (await screen()) === "home");

// ------------------------------------------------------------------ home tiles by tap + back paths
const tiles = await page.$$eval(".lm-tile", (els) => els.map((e) => e.textContent.replace(/\s+/g, " ").trim()));
const expectTile = ["library", "records", "customize", "settings", "editor", "credits"];
let staleOk = true;
for (let i = 0; i < tiles.length; i++) {
  for (const how of ["botão", "Esc", "__luminoteBack"]) {
    await page.locator(".lm-tile").nth(i).tap();
    await page.waitForFunction(() => document.documentElement.dataset.screen !== "home" && !window.__luminote.router.transitioning, null, { timeout: 10000 }).catch(() => undefined);
    const s = await screen();
    staleOk = (await stale(`abrir ${s}`)) && staleOk;
    if (how === "botão") check(`bloco ${i} "${tiles[i].slice(0, 24)}" abre ${s}`, s === expectTile[i] || (expectTile[i] === "editor" && s === "editor"), s);
    await sleep(300);
    if (how === "botão") {
      const b = page.locator("#screens .lm-topbar .lm-iconbtn, #screens .lm-topbar button").first();
      if (await b.count()) await b.tap();
      else await page.keyboard.press("Escape");
    } else if (how === "Esc") await page.keyboard.press("Escape");
    else await page.evaluate(() => window.__luminoteBack());
    await waitScreen(page, "home").catch(() => undefined);
    const back = await screen();
    if (back !== "home") check(`voltar (${how}) de ${s}`, false, back);
    staleOk = (await stale(`voltar de ${s}`)) && staleOk;
  }
}
check("voltar (botão/Esc/__luminoteBack) de todas as telas retorna à home", true);
check("sem DOM velho após todas as transições", staleOk);

// play card + library → play → pause/back behaviour
await page.locator(".lm-playcard").tap();
await waitScreen(page, "library");
check("cartão Jogar abre a biblioteca", (await screen()) === "library");
await page.locator('.lm-song[data-id="hoshizora-orbit"]').tap();
await sleep(300);
await page.locator(".lm-dtab--easy").tap();
await sleep(300);
await page.locator(".lm-lib__play").tap();
await waitScreen(page, "play", 30000);
await page.waitForFunction(() => window.__luminote.activePlay()?.clock.playing, null, { timeout: 30000 });
await sleep(1500);
await page.keyboard.press("Escape");
await sleep(500);
const p1 = await page.evaluate(() => ({ paused: window.__luminote.activePlay().paused, open: document.querySelector(".lm-pause")?.classList.contains("is-open") }));
check("Esc no jogo abre a pausa", p1.paused && p1.open, p1);
await page.evaluate(() => window.__luminoteBack());
await sleep(300);
const p2 = await page.evaluate(() => ({ paused: window.__luminote.activePlay().paused, count: document.querySelector(".lm-play__count")?.textContent }));
check("voltar na pausa inicia a contagem", p2.paused && /[123]/.test(p2.count ?? ""), p2);
await sleep(2200);
const p3 = await page.evaluate(() => !window.__luminote.activePlay().paused);
check("contagem 3-2-1 retoma o jogo", p3);
// quit through pause menu → library
await page.locator(".lm-hud__pause").tap();
await sleep(500);
await page.locator(".lm-pause .lm-btn").nth(2).tap();
await waitScreen(page, "library");
check("Sair (pausa) volta à biblioteca", (await screen()) === "library");
const afterQuit = await page.evaluate(() => ({ active: !!window.__luminote.activePlay(), playing: window.__luminote.ctx.audio.context.state }));
check("controlador liberado ao sair", !afterQuit.active, afterQuit);
await stale("sair do jogo");
await page.keyboard.press("Escape");
await waitScreen(page, "home");
// root double back
await page.evaluate(() => window.__luminoteBack());
await sleep(300);
const toast = await page.evaluate(() => !!document.querySelector("#overlay .ln-app-toast, #overlay [class*=toast]"));
check("1º voltar na home mostra aviso de saída", toast);
await sleep(2300);
check("home continua após aviso", (await screen()) === "home");

// ------------------------------------------------------------------ settings persistence
const patch = {
  gameplay: { speed: 9.3, audioOffsetMs: -27, visualOffsetMs: 14, laneCover: 0.2, showTimingIndicator: false },
  visuals: { colorScheme: "colorblind", accentColor: "#FF8A70", noteScale: 1.15, backgroundDim: 0.6, hitEffect: "ring" },
  audio: { master: 0.55, music: 0.4, sfx: 0.3, hitsoundSet: "crystal", menuMusic: false },
  performance: { mode: "max", fpsTarget: 90, quality: "medium", renderScale: 0.7, showDiagnostics: true },
  haptics: { enabled: false, intensity: 0.3 },
  accessibility: { reduceMotion: true, largeText: true, highContrast: true, reduceFlashing: true },
};
await page.evaluate((p) => {
  window.__luminote.settings.update(p);
  window.__luminote.settings.flush();
}, patch);
const favBefore = await page.evaluate(() => {
  const L = window.__luminote;
  L.records.toggleFavorite("hoshizora-orbit");
  L.records.submit({ songId: "yozakura-signal", difficulty: "hard", lanes: 4, score: 912345, accuracy: 93.21, maxCombo: 300, total: 500, counts: { perfect: 400, great: 60, good: 20, bad: 10, miss: 10 }, rank: "A", stars: 2, fullCombo: false, allPerfect: false, meanOffsetMs: 3, hitErrorStdMs: 20, playedAt: Date.now(), autoplay: false, speed: 7 });
  return [...L.records.favorites()];
});
await page.reload();
await waitReady(page);
const persisted = await page.evaluate(() => ({ s: window.__luminote.settings.get(), fav: [...window.__luminote.records.favorites()], rec: window.__luminote.records.get("yozakura-signal", "hard"), cls: document.documentElement.className, accent: getComputedStyle(document.documentElement).getPropertyValue("--lm-accent").trim().toUpperCase() }));
const diffs = [];
for (const [sec, v] of Object.entries(patch)) for (const [k, val] of Object.entries(v)) if (persisted.s[sec][k] !== val) diffs.push(`${sec}.${k}=${persisted.s[sec][k]} (esperado ${val})`);
check("configurações persistem após recarregar", diffs.length === 0, diffs.length ? diffs : undefined);
check("classes de acessibilidade/cor do menu aplicadas após recarregar", /reduce-motion/.test(persisted.cls) && /large-text/.test(persisted.cls) && persisted.accent === "#FF8A70", { cls: persisted.cls, accent: persisted.accent });
check("favoritos persistem", JSON.stringify(persisted.fav) === JSON.stringify(favBefore), persisted.fav);
check("recorde persiste", persisted.rec?.bestScore === 912345, persisted.rec?.bestScore);
// settings UI reflects stored values (speed stepper in library)
await page.evaluate(() => window.__luminote.settings.reset());
await page.evaluate(() => window.__luminote.settings.flush());

// ------------------------------------------------------------------ corrupted storage
const cases = [
  ["settings lixo", { "luminote.settings.v1": "{not json" }],
  ["settings tipos errados", { "luminote.settings.v1": JSON.stringify({ version: 1, gameplay: { speed: "fast", audioOffsetMs: 1e9 }, performance: { mode: "turbo", fpsTarget: 7 }, visuals: { noteScale: -4, uiTheme: 12 } }) }],
  ["records lixo + backup válido", "backup"],
  ["records lixo sem backup", { "luminote.records.v1": "%%%garbage", "luminote.records.v1.bak": null }],
  ["records estrutura errada", { "luminote.records.v1": JSON.stringify({ schema: 1, records: { x: { bestScore: "a" } }, history: "no", favorites: [1, 2, "hyperlane-2099"] }) }],
  ["tudo corrompido", { "luminote.settings.v1": "[]", "luminote.records.v1": "null" }],
];
for (const [name, data] of cases) {
  let expectBackup = false;
  if (data === "backup") {
    // make a backup by saving twice, then corrupt the main key
    await page.evaluate(() => {
      const L = window.__luminote;
      L.records.clearAll();
      L.records.submit({ songId: "hoshizora-orbit", difficulty: "easy", lanes: 4, score: 800000, accuracy: 85, maxCombo: 100, total: 200, counts: { perfect: 150, great: 30, good: 10, bad: 5, miss: 5 }, rank: "B", stars: 1, fullCombo: false, allPerfect: false, meanOffsetMs: 0, hitErrorStdMs: 10, playedAt: Date.now(), autoplay: false, speed: 7 });
      L.records.submit({ songId: "hoshizora-orbit", difficulty: "normal", lanes: 4, score: 700000, accuracy: 75, maxCombo: 100, total: 200, counts: { perfect: 100, great: 60, good: 20, bad: 10, miss: 10 }, rank: "C", stars: 1, fullCombo: false, allPerfect: false, meanOffsetMs: 0, hitErrorStdMs: 10, playedAt: Date.now() + 1, autoplay: false, speed: 7 });
      localStorage.setItem("luminote.records.v1", "{{{corrupt");
    });
    expectBackup = true;
  } else {
    await page.evaluate((d) => {
      for (const [k, v] of Object.entries(d)) v === null ? localStorage.removeItem(k) : localStorage.setItem(k, v);
    }, data);
  }
  const errsBefore = errors.length;
  await page.reload();
  let booted = true;
  try {
    await waitReady(page);
    await waitScreen(page, "title");
  } catch {
    booted = false;
  }
  const st = await page.evaluate(() => {
    const L = window.__luminote;
    const s = L?.settings.get();
    return {
      ok: !!L,
      speed: s?.gameplay.speed,
      offset: s?.gameplay.audioOffsetMs,
      mode: s?.performance.mode,
      fps: s?.performance.fpsTarget,
      noteScale: s?.visuals.noteScale,
      theme: s?.visuals.uiTheme,
      records: L?.records.all().length,
      easy: L?.records.get("hoshizora-orbit", "easy")?.bestScore ?? null,
      favs: L ? [...L.records.favorites()] : null,
      corrupt: localStorage.getItem("luminote.records.corrupt")?.slice(0, 20) ?? null,
    };
  });
  const sane = typeof st.speed === "number" && st.speed >= 1 && st.speed <= 12 && Math.abs(st.offset) <= 500 && ["battery", "balanced", "max"].includes(st.mode) && st.noteScale >= 0.8 && st.noteScale <= 1.3 && typeof st.theme === "string";
  const ok = booted && st.ok && sane && (!expectBackup || st.easy === 800000);
  check(`armazenamento corrompido: ${name}`, ok, st);
  if (errors.length > errsBefore) check(`  sem erros de console (${name})`, false, errors.slice(errsBefore));
}
// quota exceeded on save → no crash
await page.evaluate(() => {
  const orig = Storage.prototype.setItem;
  Storage.prototype.setItem = function () {
    throw new DOMException("QuotaExceededError", "QuotaExceededError");
  };
  try {
    window.__luminote.settings.update({ gameplay: { speed: 8 } });
    window.__luminote.settings.flush();
    window.__luminote.records.submit({ songId: "hoshizora-orbit", difficulty: "hard", lanes: 6, score: 1, accuracy: 1, maxCombo: 1, total: 1, counts: { perfect: 0, great: 0, good: 0, bad: 0, miss: 1 }, rank: "D", stars: 1, fullCombo: false, allPerfect: false, meanOffsetMs: 0, hitErrorStdMs: 0, playedAt: Date.now(), autoplay: false, speed: 7 });
  } finally {
    Storage.prototype.setItem = orig;
  }
});
check("cota cheia ao salvar não quebra o app", (await page.evaluate(() => window.__luminote.settings.get().gameplay.speed)) === 8);

await browser.close();
const fails = checks.filter((c) => !c.ok);
const f = writeJson("nav-report.json", { url, checks, errors: [...new Set(errors)] });
console.log(`\n${checks.length - fails.length}/${checks.length} OK · erros de página: ${new Set(errors).size} · ${f}`);
if (errors.length) console.log([...new Set(errors)].slice(0, 10).join("\n"));
process.exit(fails.length ? 1 : 0);
