// Covers of the personal pack: renders a NoteX scene (real shaders) + the title/artist typography with a
// "PESSOAL" kicker (game/dev/render/cover.html?personal=1) and writes <songsDir>/<id>/cover.webp (1024², q85).
// No artwork of the songs/artists is used. Usage: node covers.mjs <songsDir> [ids…]
// Starts its own Vite on a free port and stops it at the end.
import { createRequire } from "node:module";
import { spawn, execFileSync } from "node:child_process";
import { readFileSync, mkdtempSync, rmSync } from "node:fs";
import { fileURLToPath } from "node:url";
import net from "node:net";
import path from "node:path";
import os from "node:os";

const here = path.dirname(fileURLToPath(import.meta.url));
const game = path.resolve(here, "../../game");
const require = createRequire(path.join(game, "package.json"));
const { chromium } = require("playwright");

const [songsDir, ...want] = process.argv.slice(2);
if (!songsDir) throw new Error("usage: covers.mjs <songsDir> [ids…]");
const ids = want.length ? want : JSON.parse(readFileSync(path.join(songsDir, "index.json"), "utf8")).songs;

const port = await new Promise((res) => {
  const s = net.createServer().listen(0, "127.0.0.1", () => {
    const p = s.address().port;
    s.close(() => res(p));
  });
});
const vite = spawn(path.join(game, "node_modules/.bin/vite"), ["--port", String(port), "--strictPort", "--host", "127.0.0.1"], { cwd: game, stdio: "ignore" });
const tmp = mkdtempSync(path.join(os.tmpdir(), "notex-pcovers-"));
const hash = (s) => [...s].reduce((h, c) => (h * 31 + c.charCodeAt(0)) >>> 0, 7);
try {
  for (let i = 0; ; i++) {
    try {
      if ((await fetch(`http://127.0.0.1:${port}/dev/render/cover.html`)).ok) break;
    } catch {}
    if (i > 120) throw new Error("vite did not start");
    await new Promise((r) => setTimeout(r, 500));
  }
  const b = await chromium.launch();
  try {
    for (const id of ids) {
      const meta = JSON.parse(readFileSync(path.join(songsDir, id, "song.json"), "utf8"));
      const h = hash(id);
      const params = new URLSearchParams({
        personal: "1",
        scene: meta.scene,
        accent: meta.palette?.primary ?? "#3CF2FF",
        title: meta.title,
        artist: meta.artist,
        bpm: meta.bpmDisplay ?? String(Math.round(meta.bpm)),
        t: String(8 + (h % 40)),
        layout: ["bl", "bottom-c", "top-c"][h % 3],
      });
      const p = await b.newPage({ viewport: { width: 1024, height: 1024 }, deviceScaleFactor: 1 });
      p.on("pageerror", (e) => console.error(id, e));
      await p.goto(`http://127.0.0.1:${port}/dev/render/cover.html?${params}`);
      await p.waitForFunction(() => window.__ready, null, { timeout: 180000 });
      const png = path.join(tmp, id + ".png");
      await p.screenshot({ path: png, clip: { x: 0, y: 0, width: 1024, height: 1024 } });
      await p.close();
      const out = path.join(songsDir, id, "cover.webp");
      execFileSync("ffmpeg", ["-loglevel", "error", "-y", "-i", png, "-c:v", "libwebp", "-quality", "85", out]);
      console.log("[cover]     " + id);
    }
  } finally {
    await b.close();
  }
} finally {
  vite.kill();
  rmSync(tmp, { recursive: true, force: true });
}
