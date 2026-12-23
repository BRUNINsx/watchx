// Node side of tools/personal-pack/audit.py (the independent sync audit of the personal pack).
//
//   node tools/personal-pack/audit-helper.mjs notes  <packDir> <out.json> [cacheDir]
//       Parses every chart of the pack with the GAME's own code (game/src/core/chart.ts parseChart and
//       timing-map.ts, bundled on the fly with esbuild) and writes, per song and difficulty, every
//       note's time as the game computes it, plus the grid (beatToMs of every 1/12 beat).
//   node tools/personal-pack/audit-helper.mjs decode <out.json> <rate> <audio>...
//       Decodes each audio file with headless Chromium's decodeAudioData (OfflineAudioContext at
//       <rate> Hz, like the game's AudioContext) and writes, per file, the decoded length and a few
//       short excerpts (channel mean, base64 float32) for cross-correlation against the ffmpeg decode,
//       plus the RMS of every 100 ms block over the whole file.
import { createRequire } from "node:module";
import { mkdirSync, readFileSync, readdirSync, writeFileSync, existsSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { tmpdir } from "node:os";

const here = dirname(fileURLToPath(import.meta.url));
const gameDir = resolve(here, "../../game");
const [cmd, ...rest] = process.argv.slice(2);

async function loadCore(cacheDir) {
  const req = createRequire(join(gameDir, "package.json"));
  const esbuild = req("esbuild");
  mkdirSync(cacheDir, { recursive: true });
  const out = join(cacheDir, "game-core-chart.mjs");
  esbuild.buildSync({
    entryPoints: [join(gameDir, "src/core/chart.ts")],
    bundle: true,
    format: "esm",
    platform: "node",
    outfile: out,
    logLevel: "error",
  });
  const chartMod = await import(pathToFileURL(out).href + `?t=${Date.now()}`);
  const outTm = join(cacheDir, "game-core-timing-map.mjs");
  esbuild.buildSync({
    entryPoints: [join(gameDir, "src/core/timing-map.ts")],
    bundle: true,
    format: "esm",
    platform: "node",
    outfile: outTm,
    logLevel: "error",
  });
  const tmMod = await import(pathToFileURL(outTm).href + `?t=${Date.now()}`);
  return { ...chartMod, ...tmMod };
}

async function notes(packDir, outFile, cacheDir) {
  const core = await loadCore(cacheDir || join(tmpdir(), "notex-audit"));
  const index = JSON.parse(readFileSync(join(packDir, "index.json"), "utf8"));
  const res = { songs: {} };
  for (const id of index.songs) {
    const dir = join(packDir, id);
    const meta = JSON.parse(readFileSync(join(dir, "song.json"), "utf8"));
    const song = { durationMs: meta.durationMs, offsetMs: meta.offsetMs, bpm: meta.bpm, metaErrors: core.validateSongMeta(meta), charts: {} };
    for (const ref of meta.charts) {
      const file = JSON.parse(readFileSync(join(dir, ref.file), "utf8"));
      const entry = { file: ref.file, lanes: file.lanes, level: file.level, stars: ref.stars, noteCount: ref.noteCount };
      try {
        const pc = core.parseChart(file);
        entry.crossErrors = core.checkChartAgainstSong(meta, ref, pc);
        // [id, lane, type, beat, timeMs, endBeat|null, endTimeMs|null]
        entry.notes = pc.notes.map((n) => [n.id, n.lane, n.type, n.beat, n.timeMs, n.endBeat ?? null, n.endTimeMs ?? null]);
        const tm = new core.TimingMap(file.timing);
        const lastBeat = Math.ceil(tm.msToBeat(meta.durationMs)) + 1;
        const grid = new Array(lastBeat * 12 + 1);
        for (let k = 0; k <= lastBeat * 12; k++) grid[k] = tm.beatToMs(k / 12);
        entry.grid12 = grid; // grid12[k] = ms of beat k/12
        entry.timing = file.timing;
      } catch (e) {
        entry.error = String(e && e.message ? e.message : e);
      }
      song.charts[ref.difficulty] = entry;
    }
    res.songs[id] = song;
  }
  writeFileSync(outFile, JSON.stringify(res));
}

async function decode(outFile, rate, files) {
  const require = createRequire(import.meta.url);
  let chromium;
  try {
    ({ chromium } = require("playwright"));
  } catch {
    ({ chromium } = createRequire(join(gameDir, "package.json"))("playwright"));
  }
  const browser = await chromium.launch({ args: ["--autoplay-policy=no-user-gesture-required"] });
  const out = {};
  try {
    const page = await browser.newPage();
    await page.route("http://audit.invalid/**", async (route) => {
      const u = new URL(route.request().url());
      if (u.pathname === "/") return route.fulfill({ status: 200, contentType: "text/html", body: "<!doctype html><title>audit</title>" });
      const p = decodeURIComponent(u.pathname.slice(1));
      return route.fulfill({ status: 200, contentType: "application/octet-stream", body: readFileSync(p) });
    });
    await page.goto("http://audit.invalid/");
    for (const f of files) {
      const r = await page.evaluate(
        async ({ url, rate }) => {
          const ab = await (await fetch(url)).arrayBuffer();
          const ctx = new OfflineAudioContext(2, 1, rate);
          const buf = await ctx.decodeAudioData(ab);
          const n = buf.length;
          const chans = [];
          for (let c = 0; c < buf.numberOfChannels; c++) chans.push(buf.getChannelData(c));
          const mono = (i0, i1) => {
            const o = new Float32Array(Math.max(0, i1 - i0));
            for (let c = 0; c < chans.length; c++) {
              const d = chans[c];
              for (let i = i0; i < i1; i++) o[i - i0] += d[i] / chans.length;
            }
            return o;
          };
          const b64 = (arr) => {
            const u8 = new Uint8Array(arr.buffer);
            let s = "";
            for (let i = 0; i < u8.length; i += 0x8000) s += String.fromCharCode.apply(null, u8.subarray(i, i + 0x8000));
            return btoa(s);
          };
          const seg = Math.round(4 * buf.sampleRate);
          const starts = [0, Math.floor(n * 0.25), Math.floor(n * 0.5), Math.floor(n * 0.75), Math.max(0, n - seg)];
          const excerpts = starts.map((s) => ({ start: s, data: b64(mono(s, Math.min(n, s + seg))) }));
          const blk = Math.round(buf.sampleRate / 10);
          const rms = [];
          for (let s = 0; s < n; s += blk) {
            const m = mono(s, Math.min(n, s + blk));
            let acc = 0;
            for (let i = 0; i < m.length; i++) acc += m[i] * m[i];
            rms.push(Math.sqrt(acc / Math.max(1, m.length)));
          }
          return { sampleRate: buf.sampleRate, length: n, channels: buf.numberOfChannels, excerpts, rms100ms: rms };
        },
        { url: "http://audit.invalid/" + encodeURIComponent(resolve(f)), rate },
      );
      out[resolve(f)] = r;
    }
  } finally {
    await browser.close();
  }
  writeFileSync(outFile, JSON.stringify(out));
}

if (cmd === "notes") await notes(resolve(rest[0]), resolve(rest[1]), rest[2] && resolve(rest[2]));
else if (cmd === "decode") await decode(resolve(rest[0]), Number(rest[1]), rest.slice(2));
else {
  console.error("usage: audit-helper.mjs notes <packDir> <out.json> [cacheDir] | decode <out.json> <rate> <audio>...");
  process.exit(2);
}
