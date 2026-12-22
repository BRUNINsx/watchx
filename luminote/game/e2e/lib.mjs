/**
 * Shared helpers for the Luminote e2e suite (Agent 5).
 *
 * Every script accepts `--url=http://127.0.0.1:5173/` to reuse a running server;
 * otherwise a Vite dev server is started on a free port (no build needed) and
 * stopped at exit. Chromium is the preinstalled one (never `playwright install`).
 */
import { spawn } from "node:child_process";
import { mkdirSync, writeFileSync } from "node:fs";
import { createServer } from "node:net";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
export const { chromium, devices } = require("playwright");

export const here = dirname(fileURLToPath(import.meta.url));
export const gameDir = join(here, "..");
export const outDir = join(here, "out");
mkdirSync(outDir, { recursive: true });

export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
export const arg = (k, d) => {
  const a = process.argv.find((x) => x.startsWith(`--${k}=`));
  return a ? a.slice(k.length + 3) : d;
};
export const flag = (k) => process.argv.includes(`--${k}`);

function freePort() {
  return new Promise((resolve, reject) => {
    const s = createServer();
    s.unref();
    s.on("error", reject);
    s.listen(0, "127.0.0.1", () => {
      const { port } = s.address();
      s.close(() => resolve(port));
    });
  });
}

async function waitForHttp(url, ms = 30000) {
  const end = Date.now() + ms;
  while (Date.now() < end) {
    try {
      const r = await fetch(url);
      if (r.ok) return;
    } catch {
      /* not up yet */
    }
    await sleep(200);
  }
  throw new Error(`servidor não respondeu: ${url}`);
}

let serverProc = null;
/** Returns the base URL (from --url or a fresh Vite server). `preview: true` serves dist/. */
export async function startServer({ preview = false } = {}) {
  const u = arg("url");
  if (u) return u.endsWith("/") ? u : `${u}/`;
  const port = await freePort();
  const cmd = preview
    ? [join(gameDir, "node_modules/vite/bin/vite.js"), "preview", "--port", String(port), "--strictPort", "--host", "127.0.0.1"]
    : [join(here, "serve.mjs"), `--port=${port}`]; // dev server without HMR (see serve.mjs)
  serverProc = spawn(process.execPath, cmd, { cwd: gameDir, stdio: ["ignore", "pipe", "pipe"] });
  serverProc.stderr.on("data", (d) => process.stderr.write(d));
  const url = `http://127.0.0.1:${port}/`;
  await waitForHttp(url);
  // warm up Vite's dependency optimisation / transforms once
  await fetch(url + "src/main.ts").catch(() => undefined);
  return url;
}
export function stopServer() {
  if (serverProc) serverProc.kill("SIGTERM");
  serverProc = null;
}
process.on("exit", stopServer);

export async function launch(extra = []) {
  return chromium.launch({
    args: [
      "--autoplay-policy=no-user-gesture-required",
      "--use-gl=angle",
      "--use-angle=swiftshader",
      "--enable-unsafe-swiftshader",
      "--ignore-gpu-blocklist",
      "--enable-precise-memory-info",
      "--js-flags=--expose-gc",
      ...extra,
    ],
  });
}

/** Attaches error collectors; returns the arrays. */
export function collectErrors(page, tag = "") {
  const errors = [];
  const warnings = [];
  page.on("pageerror", (e) => errors.push(`${tag}pageerror: ${e.message}`));
  page.on("console", (m) => {
    if (m.type() === "error") errors.push(`${tag}console: ${m.text()}`);
    else if (m.type() === "warning") warnings.push(`${tag}${m.text()}`);
  });
  page.on("response", (r) => {
    if (r.status() >= 400) errors.push(`${tag}HTTP ${r.status()} ${r.url()}`);
  });
  return { errors, warnings };
}

export async function waitReady(page) {
  await page.waitForFunction(() => window.__luminote?.ready === true, null, { timeout: 40000 });
}

export async function waitScreen(page, id, ms = 20000) {
  await page.waitForFunction(
    (id) => document.documentElement.dataset.screen === id && !window.__luminote.router.transitioning && !document.querySelector("#screens[data-transitioning]"),
    id,
    { timeout: ms },
  );
}

export async function waitIdle(page, ms = 10000) {
  await page.waitForFunction(() => !window.__luminote?.router.transitioning, null, { timeout: ms }).catch(() => undefined);
}

/** router.go + wait until the screen settled. */
export async function go(page, screen, params, kind = "fade", settle = 900) {
  await page.evaluate(([s, p, k]) => window.__luminote.router.go(s, p ?? undefined, k), [screen, params ?? null, kind]);
  await waitScreen(page, screen);
  if (settle) await sleep(settle);
}

/** Load the app and pass the title screen with a real tap (unlocks audio). */
export async function bootToHome(page, url) {
  await page.goto(url, { waitUntil: "load" });
  await waitReady(page);
  await waitScreen(page, "title");
  await sleep(1600);
  const vp = page.viewportSize();
  await page.mouse.click(vp.width / 2, vp.height * 0.8);
  await waitScreen(page, "home");
  await sleep(500);
}

export function writeJson(name, data) {
  const f = join(outDir, name);
  writeFileSync(f, JSON.stringify(data, null, 2));
  return f;
}

/** Landscape phone/tablet/desktop profiles (CSS px). */
export const VIEWPORTS = [
  { name: "640x360", width: 640, height: 360, dpr: 3, mobile: true, label: "celular 16:9 pequeno" },
  { name: "732x412", width: 732, height: 412, dpr: 2.625, mobile: true, label: "celular 16:9" },
  { name: "780x360", width: 780, height: 360, dpr: 3, mobile: true, label: "celular 19.5:9 pequeno" },
  { name: "800x360", width: 800, height: 360, dpr: 3, mobile: true, label: "celular 20:9 (Galaxy A/S)" },
  { name: "800x369", width: 800, height: 369, dpr: 2.5, mobile: true, label: "celular 19.5:9 (2000×923 px)" },
  { name: "844x390", width: 844, height: 390, dpr: 3, mobile: true, label: "iPhone 12–14 / 19.5:9" },
  { name: "851x393", width: 851, height: 393, dpr: 2.75, mobile: true, label: "Pixel 5" },
  { name: "915x412", width: 915, height: 412, dpr: 2.625, mobile: true, label: "Pixel 7 / Galaxy S20" },
  { name: "932x430", width: 932, height: 430, dpr: 3, mobile: true, label: "celular grande 6.7\"" },
  { name: "960x432", width: 960, height: 432, dpr: 2.5, mobile: true, label: "celular 21:9" },
  { name: "1024x768", width: 1024, height: 768, dpr: 2, mobile: true, label: "tablet 4:3" },
  { name: "1280x800", width: 1280, height: 800, dpr: 2, mobile: true, label: "tablet 16:10" },
  { name: "1280x720", width: 1280, height: 720, dpr: 1, mobile: false, label: "notebook/PC" },
  { name: "1920x1080", width: 1920, height: 1080, dpr: 1, mobile: false, label: "PC Full HD" },
  { name: "2400x1080", width: 2400, height: 1080, dpr: 1, mobile: false, label: "celular 20:9 em px físicos" },
];
