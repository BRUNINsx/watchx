#!/usr/bin/env node
/**
 * "Importar minha música" end-to-end in real Chromium (Import agent).
 *
 *   cd luminote/game && node tests/browser/import-e2e.mjs [--url=http://127.0.0.1:PORT/] [--keep]
 *
 * Generates two original drum tracks (no third-party audio): an MP3 with ID3
 * tags (ffmpeg) and a plain WAV, then through the real UI:
 *   1. broken file → clear error message
 *   2. picks BOTH files at once (multiple) → review shows the ID3 title/artist
 *      and the detected BPM → generate → "Próxima música" → generate the WAV
 *   3. "Jogar agora" → the play screen runs on the shared audio clock, notes
 *      are judged; then an autoplay run of the MP3 song judges everything Perfect
 *   4. reload the page → songs survive (IndexedDB), are in the library with
 *      category "personal" and the personal license, charts load
 *   5. delete both through the UI → gone after another reload
 * Starts its own Vite server on a free port (never 5222) and stops it at exit.
 */
import { execFileSync } from "node:child_process";
import { mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { bootToHome, collectErrors, go, launch, outDir, sleep, startServer, stopServer, waitScreen, flag } from "../../e2e/lib.mjs";

const tmp = join(outDir, "import-e2e");
mkdirSync(tmp, { recursive: true });
const fails = [];
const ok = (cond, msg) => {
  if (cond) console.log(`  ok   ${msg}`);
  else {
    console.log(`  FAIL ${msg}`);
    fails.push(msg);
  }
};

// ------------------------------------------------------------------ synthetic songs
function lcg(seed) {
  let s = seed >>> 0;
  return () => ((s = (Math.imul(s, 1664525) + 1013904223) >>> 0) / 4294967296) * 2 - 1;
}
/** 16-bit mono WAV: kick on beats, snare on 2/4, 8th hats, a pad every 2 bars. */
function drumWav({ bpm, seconds, sr = 22050, offsetMs = 0, seed = 1 }) {
  const n = Math.round(sr * seconds);
  const x = new Float32Array(n);
  const rnd = lcg(seed);
  const spb = 60 / bpm;
  const add = (t0, len, fn) => {
    const a = Math.max(0, Math.round(t0 * sr));
    const b = Math.min(n, a + Math.round(len * sr));
    for (let i = a; i < b; i++) x[i] += fn((i - a) / sr);
  };
  for (let k = 0; ; k++) {
    const t = offsetMs / 1000 + k * spb;
    if (t >= seconds - 0.2) break;
    add(t, 0.25, (u) => 0.9 * Math.sin(2 * Math.PI * (50 + 90 * Math.exp(-u * 30)) * u) * Math.exp(-u * 14));
    if (k % 2 === 1) add(t, 0.18, (u) => 0.55 * rnd() * Math.exp(-u * 22) + 0.25 * Math.sin(2 * Math.PI * 190 * u) * Math.exp(-u * 20));
    for (const h of [0, 0.5]) add(t + h * spb, 0.05, (u) => 0.18 * rnd() * Math.exp(-u * 90));
    if (k % 8 === 0) add(t, spb * 2, (u) => 0.12 * Math.sin(2 * Math.PI * 330 * u) * Math.min(1, u * 40) * Math.exp(-u * 0.8));
  }
  const buf = Buffer.alloc(44 + n * 2);
  buf.write("RIFF", 0);
  buf.writeUInt32LE(36 + n * 2, 4);
  buf.write("WAVE", 8);
  buf.write("fmt ", 12);
  buf.writeUInt32LE(16, 16);
  buf.writeUInt16LE(1, 20);
  buf.writeUInt16LE(1, 22);
  buf.writeUInt32LE(sr, 24);
  buf.writeUInt32LE(sr * 2, 28);
  buf.writeUInt16LE(2, 32);
  buf.writeUInt16LE(16, 34);
  buf.write("data", 36);
  buf.writeUInt32LE(n * 2, 40);
  for (let i = 0; i < n; i++) buf.writeInt16LE(Math.round(Math.max(-1, Math.min(1, x[i] * 0.8)) * 32767), 44 + i * 2);
  return buf;
}

const wavA = join(tmp, "a.wav");
writeFileSync(wavA, drumWav({ bpm: 128, seconds: 42, offsetMs: 300, seed: 3 }));
const mp3 = join(tmp, "faixa-tags.mp3");
execFileSync("ffmpeg", ["-y", "-loglevel", "error", "-i", wavA, "-c:a", "libmp3lame", "-b:a", "128k", "-id3v2_version", "3", "-metadata", "title=Batida de Teste", "-metadata", "artist=Banda Sintética", "-metadata", "genre=Electronic", mp3]);
// ASCII name: Playwright drops non-ASCII paths when setting several files at once
const wavB = join(tmp, "02 - Outro Artista - Ritmo Rapido.wav");
writeFileSync(wavB, drumWav({ bpm: 150, seconds: 36, offsetMs: 120, seed: 9 }));
const broken = join(tmp, "quebrado.mp3");
writeFileSync(broken, Buffer.from(Array.from({ length: 4096 }, (_, i) => (i * 7919) & 0xff)));

// ------------------------------------------------------------------ run
const url = await startServer();
const browser = await launch();
const ctx = await browser.newContext({ viewport: { width: 915, height: 412 }, deviceScaleFactor: 1, hasTouch: true });
const page = await ctx.newPage();
const { errors } = collectErrors(page);
page.on("requestfailed", (r) => errors.push(`requestfailed: ${r.url().slice(0, 80)} ${r.failure()?.errorText}`));
const shot = (name) => page.screenshot({ path: join(tmp, `${name}.png`) });

async function pick(files) {
  await page.locator(".lm-screen--import input[type=file]").setInputFiles(files);
}
async function personalSongs() {
  return page.evaluate(() =>
    window.__luminote.library
      .songs()
      .filter((s) => s.meta.category === "personal")
      .map((s) => ({ id: s.meta.id, title: s.meta.title, artist: s.meta.artist, bpm: s.meta.bpm, license: s.meta.license, charts: s.meta.charts.length, audio: s.audioUrl.slice(0, 5) })),
  );
}

try {
  console.log("boot");
  await bootToHome(page, url);
  await page.evaluate(() => window.__luminote.settings.update({ performance: { quality: "low", renderScale: 0.5 } }));
  // start clean (a previous aborted run may have left songs)
  await page.evaluate(async () => {
    const store = window.__luminote.library.userSongs;
    for (const r of await store.list()) await store.delete(r.id);
    await window.__luminote.library.refreshUserSongs();
  });
  await go(page, "import");
  await shot("01-hub");
  ok(await page.locator("text=Uso pessoal").isVisible(), "aviso de uso pessoal visível");

  console.log("arquivo inválido");
  await pick([broken]);
  await page.waitForSelector("[data-testid=import-error]", { timeout: 30000 });
  const errText = await page.textContent("[data-testid=import-error]");
  ok(/Não foi possível ler este áudio/.test(errText ?? ""), `mensagem de erro clara: "${errText?.slice(0, 60)}…"`);
  await shot("02-error");
  await page.locator(".lm-imp__main button", { hasText: "Voltar" }).click();

  console.log("importar 2 arquivos (MP3 com tags + WAV)");
  const t0 = Date.now();
  await pick([mp3, wavB]);
  await page.waitForSelector(".lm-imp__generate", { timeout: 60000 });
  console.log(`  análise do 1º arquivo: ${Date.now() - t0} ms`);
  const title1 = await page.inputValue("[data-testid=import-title]");
  ok(title1 === "Batida de Teste", `título lido do ID3: "${title1}"`);
  const bpm1 = parseFloat((await page.textContent("[data-testid=import-bpm]")).replace(",", "."));
  ok(Math.abs(bpm1 - 128) < 0.2, `BPM detectado ${bpm1} ≈ 128`);
  await shot("03-review-mp3");
  // metronome preview + tap pad respond
  await page.locator(".lm-imp__listen").click();
  await sleep(1200);
  await page.locator(".lm-imp__listen").click();
  await page.locator(".lm-imp__generate").click();
  await page.waitForSelector("[data-testid=import-done-title]", { timeout: 60000 });
  await shot("04-done-mp3");
  ok((await page.textContent("[data-testid=import-done-title]")) === "Batida de Teste", "música 1 salva");
  await page.locator(".lm-imp__main button", { hasText: "Próxima música" }).click();
  await page.waitForSelector(".lm-imp__generate", { timeout: 60000 });
  const title2 = await page.inputValue("[data-testid=import-title]");
  ok(title2 === "Ritmo Rapido", `título pelo nome do arquivo: "${title2}"`);
  const bpm2 = parseFloat((await page.textContent("[data-testid=import-bpm]")).replace(",", "."));
  ok(Math.abs(bpm2 - 150) < 0.2, `BPM detectado ${bpm2} ≈ 150`);
  await page.locator(".lm-imp__generate").click();
  await page.waitForSelector(".lm-imp__playnow", { timeout: 60000 });
  await shot("05-done-wav");

  let songs = await personalSongs();
  ok(songs.length === 2, `2 músicas pessoais na biblioteca (${songs.map((s) => s.id).join(", ")})`);
  const s1 = songs.find((s) => s.title === "Batida de Teste");
  const s2 = songs.find((s) => s.title === "Ritmo Rapido");
  ok(!!s1 && s1.artist === "Banda Sintética" && s1.charts === 5 && s1.audio === "blob:", "música 1: artista, 5 charts, áudio local");
  ok(s2?.artist === "Outro Artista", "música 2: artista pelo nome do arquivo");
  ok(s1?.license?.type === "personal" && s1.license.verified === true, "licença pessoal verificada");

  console.log("jogar agora");
  await page.locator(".lm-imp__playnow").click();
  await waitScreen(page, "play", 30000);
  await page.waitForFunction(() => window.__luminote.activePlay()?.clock.playing, null, { timeout: 30000 });
  const play = await page.evaluate(async () => {
    const c = window.__luminote.activePlay();
    const ev = [];
    c.onEvent((e) => ev.push(e.kind === "judge" ? e.judgement : e.kind));
    const a = c.clock.nowMs();
    await new Promise((r) => setTimeout(r, 6500));
    return { songId: c.opts?.song?.meta?.id, notes: c.chart.notes.length, from: a, to: c.clock.nowMs(), judged: ev.filter((k) => k === "miss" || k === "perfect").length };
  });
  await shot("06-play");
  ok(play.songId === s2?.id && play.notes > 20, `tocando ${play.songId} (${play.notes} notas)`);
  ok(play.to - play.from > 5000, `relógio de áudio avançou ${Math.round(play.to - play.from)} ms`);
  ok(play.judged > 0, `notas julgadas sem toque: ${play.judged} (miss)`);

  console.log("autoplay (Perfect)");
  await go(page, "play", { songId: s1.id, difficulty: "hard", autoplay: true }, "fade", 0);
  await page.waitForFunction(() => window.__luminote.activePlay()?.clock.playing, null, { timeout: 30000 });
  const auto = await page.evaluate(async () => {
    const c = window.__luminote.activePlay();
    const j = [];
    c.onEvent((e) => e.kind === "judge" && j.push(e.judgement));
    await new Promise((r) => setTimeout(r, 8000));
    return j;
  });
  ok(auto.length > 5 && auto.every((x) => x === "perfect"), `autoplay: ${auto.length} julgamentos, todos perfect`);
  await go(page, "library", { songId: s1.id }, "fade");
  await shot("07-library");

  console.log("persistência após recarregar");
  await bootToHome(page, url);
  songs = await personalSongs();
  ok(songs.length === 2, "as 2 músicas continuam após recarregar");
  const chartOk = await page.evaluate(async (id) => {
    const L = window.__luminote.library;
    const s = L.byId(id);
    const c = await L.loadChart(s, "master");
    return { lanes: c.lanes, notes: c.notes.length };
  }, s1.id);
  ok(chartOk.notes > 50, `chart master carregado do IndexedDB (${chartOk.lanes} faixas, ${chartOk.notes} notas)`);

  console.log("apagar");
  await go(page, "import");
  for (let i = 0; i < 2; i++) {
    await page.locator(".lm-imp__del").first().click();
    await page.locator(".lm-modal button", { hasText: "Apagar" }).click();
    await sleep(700);
  }
  await shot("08-deleted");
  ok((await page.locator(".lm-imp__song").count()) === 0, "lista vazia após apagar");
  await bootToHome(page, url);
  ok((await personalSongs()).length === 0, "nada sobra após recarregar");
} catch (err) {
  fails.push(String(err?.stack ?? err));
  console.error(err);
  await shot("zz-failure").catch(() => undefined);
} finally {
  await browser.close();
  stopServer();
}

const relevant = errors.filter((e) => !/favicon/.test(e));
if (relevant.length) {
  console.log("erros no console:");
  for (const e of relevant.slice(0, 10)) console.log("  ", e);
}
// decode failure of the broken file is expected to log a warning, never a console error
if (relevant.length) fails.push(`${relevant.length} erro(s) no console`);
if (!flag("keep")) for (const f of [wavA, mp3, wavB, broken]) rmSync(f, { force: true });
console.log(fails.length ? `\nFALHOU (${fails.length})` : "\nOK: importação de ponta a ponta");
process.exit(fails.length ? 1 : 0);
