// Real-Chromium check of the audio engine (clock, decode, pause/resume, metronome).
// Usage: cd luminote/game && node tests/browser/audio-check.mjs
// Generates a click-track OGG (ffmpeg), serves the game folder with Vite on :5199,
// opens tests/browser/audio-harness.html in headless Chromium and prints the numbers.
import { spawn, execFileSync } from "node:child_process";
import { mkdirSync, writeFileSync, rmSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
const { chromium } = require("playwright");
const here = dirname(fileURLToPath(import.meta.url));
const root = join(here, "..", "..");
const tmp = join(here, ".tmp");
const PORT = 5199;

// 24 s, 48 kHz mono: quiet pad + 5 ms 1 kHz clicks at 0.5 s + k·0.5 s.
function makeClickTrack() {
  mkdirSync(tmp, { recursive: true });
  const sr = 48000, secs = 24, n = sr * secs;
  const pcm = Buffer.alloc(44 + n * 2);
  pcm.write("RIFF", 0); pcm.writeUInt32LE(36 + n * 2, 4); pcm.write("WAVE", 8);
  pcm.write("fmt ", 12); pcm.writeUInt32LE(16, 16); pcm.writeUInt16LE(1, 20); pcm.writeUInt16LE(1, 22);
  pcm.writeUInt32LE(sr, 24); pcm.writeUInt32LE(sr * 2, 28); pcm.writeUInt16LE(2, 32); pcm.writeUInt16LE(16, 34);
  pcm.write("data", 36); pcm.writeUInt32LE(n * 2, 40);
  for (let i = 0; i < n; i++) {
    const t = i / sr;
    let v = 0.01 * Math.sin(2 * Math.PI * 110 * t); // soft bed (energy > 0, below probe threshold)
    const k = Math.round((t - 0.5) / 0.5);
    const tc = t - (0.5 + k * 0.5);
    if (k >= 0 && tc >= 0 && tc < 0.005) v += 0.8 * Math.sin(2 * Math.PI * 1000 * tc) * (1 - tc / 0.005);
    pcm.writeInt16LE(Math.round(Math.max(-1, Math.min(1, v)) * 32767), 44 + i * 2);
  }
  writeFileSync(join(tmp, "clicks.wav"), pcm);
  execFileSync("ffmpeg", ["-y", "-loglevel", "error", "-i", join(tmp, "clicks.wav"), "-c:a", "libvorbis", "-q:a", "6", join(tmp, "clicks.ogg")]);
}

async function waitForServer(url, ms = 20000) {
  const end = Date.now() + ms;
  while (Date.now() < end) {
    try { const r = await fetch(url); if (r.ok) return; } catch {}
    await new Promise((r) => setTimeout(r, 200));
  }
  throw new Error("vite did not start");
}

makeClickTrack();
const vite = spawn(process.execPath, [join(root, "node_modules/vite/bin/vite.js"), "--port", String(PORT), "--strictPort"], { cwd: root, stdio: "ignore" });
let browser;
let failed = false;
try {
  const base = `http://localhost:${PORT}`;
  await waitForServer(`${base}/tests/browser/audio-harness.html`);
  browser = await chromium.launch({ args: ["--autoplay-policy=no-user-gesture-required"] });
  const page = await browser.newPage();
  const errors = [];
  page.on("pageerror", (e) => errors.push(String(e)));
  page.on("console", (m) => { if (m.type() === "error") errors.push(m.text()); });
  await page.goto(`${base}/tests/browser/audio-harness.html`);
  await page.waitForFunction(() => window.harnessReady === true, null, { timeout: 20000 });
  const out = {};
  out.init = await page.evaluate(() => window.harness.init());
  out.song = await page.evaluate((u) => window.harness.song(u), "/tests/browser/.tmp/clicks.ogg");
  out.suspend = await page.evaluate((u) => window.harness.suspendResume(u), "/tests/browser/.tmp/clicks.ogg");
  out.metronome = await page.evaluate(() => window.harness.metronome(120));
  out.previewAndMenu = await page.evaluate((u) => window.harness.previewAndMenu(u), "/tests/browser/.tmp/clicks.ogg");
  out.errors = errors;
  console.log(JSON.stringify(out, null, 2));

  // Pass/fail criteria
  const s = out.song, m = out.metronome, p = out.previewAndMenu;
  const checks = [
    ["context running", out.init.state === "running"],
    ["decoded ~24 s", Math.abs(s.durationS - 24) < 0.1],
    ["no backwards steps", s.beforeResume.backwards === 0 && s.afterResume.backwards === 0 && m.frames.backwards === 0],
    ["clock steps follow wall time (|err| < 2 ms)", s.beforeResume.clockStepMinusRafDt.maxAbs < 2 && s.afterResume.clockStepMinusRafDt.maxAbs < 2],
    ["clicks match the clock (|err| < 3 ms)", s.clickAlignBeforePause.matched >= 3 && s.clickAlignBeforePause.errMs.maxAbs < 3 && s.clickAlignAfterResume.matched >= 3 && s.clickAlignAfterResume.errMs.maxAbs < 3],
    ["pause freezes", s.pause.pausedAt === s.pause.after600msPaused && !s.pause.playingWhilePaused],
    ["resume continuous (|jump| < 2 ms)", Math.abs(s.pause.resumeJumpMs) < 2],
    ["rewind 1000", Math.abs(s.pause.rewind1000 + 1000) < 2],
    ["suspend: paused clock frozen", out.suspend.whileSuspended === out.suspend.pausedAt],
    ["suspend: resume continuous (|jump| < 2 ms)", Math.abs(out.suspend.resumeJumpMs) < 2],
    ["suspend: no backwards, clicks aligned (|err| < 3 ms)", out.suspend.afterResume.backwards === 0 && out.suspend.afterRawResume.backwards === 0 && out.suspend.clickAlignAfterSuspendResume.matched >= 2 && out.suspend.clickAlignAfterSuspendResume.errMs.maxAbs < 3 && out.suspend.clickAlignAfterRawResume.matched >= 1 && out.suspend.clickAlignAfterRawResume.errMs.maxAbs < 3],
    ["suspend while playing freezes the clock (< 60 ms advance)", out.suspend.rawSuspendAdvanceMs < 60],
    ["metronome clicks on beats (|err| < 2 ms)", m.align.matched >= 5 && m.align.errMs.maxAbs < 2],
    ["metronome frozen after stop", m.frozenAfterStop],
    ["preview beat + energy", !!p.previewBeat && p.previewEnergy > 0],
    ["preview stopped", p.afterStopPreview.beat === null],
    ["menu beat", !!p.menuBeat],
    ["duck lowers energy", p.menuEnergyDucked < p.menuEnergy],
    ["sfx render", p.sfxOnsetsDetected >= 1],
    ["no page errors", errors.length === 0],
  ];
  for (const [name, ok] of checks) { console.log(`${ok ? "PASS" : "FAIL"}  ${name}`); if (!ok) failed = true; }
} finally {
  await browser?.close();
  vite.kill();
  rmSync(tmp, { recursive: true, force: true });
}
process.exit(failed ? 1 : 0);
