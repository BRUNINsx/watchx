// Generates song covers (1024² WebP q85) and the splash/feature graphic (1920×1080)
// by rendering the real scene shaders (game/dev/render/cover.html) and the HTML typography.
// Usage: node luminote/tools/covers/make-covers.mjs [art ids…]   (starts its own Vite on :5182)
//   no ids = every cover; e.g. `make-covers.mjs prism-diva` renders only that one
import { createRequire } from "node:module";
import { spawn, execFileSync } from "node:child_process";
import { readFileSync, mkdirSync, rmSync } from "node:fs";
import { fileURLToPath } from "node:url";
import path from "node:path";
import os from "node:os";

const require = createRequire(import.meta.url);
const { chromium } = require("playwright");
const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, "../..");
const game = path.join(root, "game");
const PORT = 5182;
const tmp = path.join(os.tmpdir(), "notex-covers");
mkdirSync(tmp, { recursive: true });

const vite = spawn("npx", ["vite", "--port", String(PORT), "--strictPort"], { cwd: game, stdio: "ignore" });
for (let i = 0; ; i++) {
  try {
    if ((await fetch(`http://localhost:${PORT}/dev/render/cover.html`)).ok) break;
  } catch {}
  if (i > 120) throw new Error("vite did not start");
  await new Promise((r) => setTimeout(r, 500));
}

const logo = readFileSync(path.join(root, "design/logo-dark.svg"), "utf8");
const SONGS = ["yozakura-signal", "hyperlane-2099", "hoshizora-orbit",
  "mirage-boss-rush", "akatsuki-drive", "prism-diva", "aurora-bloom", "mare-dourada", "horizon-crown"];
const want = process.argv.slice(2);
const jobs = SONGS.filter((id) => !want.length || want.includes(id))
  .map((id) => ({ art: id, w: 1024, h: 1024, out: path.join(game, `public/songs/${id}/cover.webp`) }));
const b = await chromium.launch();
try {
  for (const j of jobs) {
    const p = await b.newPage({ viewport: { width: j.w, height: j.h }, deviceScaleFactor: 1 });
    p.on("pageerror", (e) => console.error(e));
    await p.goto(`http://localhost:${PORT}/dev/render/cover.html?art=${j.art}`);
    if (j.art === "splash") await p.evaluate((svg) => (document.getElementById("logo-slot").innerHTML = svg), logo);
    await p.waitForFunction(() => window.__ready, null, { timeout: 180000 });
    const png = path.join(tmp, j.art + ".png");
    await p.screenshot({ path: png, clip: { x: 0, y: 0, width: j.w, height: j.h } });
    await p.close();
    mkdirSync(path.dirname(j.out), { recursive: true });
    if (j.out.endsWith(".webp")) execFileSync("ffmpeg", ["-loglevel", "error", "-y", "-i", png, "-c:v", "libwebp", "-quality", "85", j.out]);
    else execFileSync("cp", [png, j.out]);
    console.log("wrote", path.relative(root, j.out));
  }
} finally {
  await b.close();
  vite.kill();
  rmSync(tmp, { recursive: true, force: true });
}
