#!/usr/bin/env node
/**
 * UI screenshot tour (Agent 3). Drives the integrated app through every screen
 * at several landscape resolutions and saves PNGs to e2e/out/ui/.
 *
 *   node dev/ui/shots.mjs --url=http://127.0.0.1:5173/ [--sizes=2400x1080,1280x720] [--screens=home,library]
 */
import { mkdirSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
const { chromium } = require("playwright");
const here = dirname(fileURLToPath(import.meta.url));
const out = join(here, "../../e2e/out/ui");
mkdirSync(out, { recursive: true });

const arg = (k, d) => process.argv.find((a) => a.startsWith(`--${k}=`))?.split("=")[1] ?? d;
const url = arg("url", "http://127.0.0.1:5173/");
const sizes = arg("sizes", "2400x1080,1920x1080,1280x720,1024x768")
  .split(",")
  .map((s) => s.split("x").map(Number));
const only = arg("screens", "");
const accent = arg("accent", ""); // e.g. --accent=FF7EB9 (no #)
const rank = arg("rank", "S");
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const TOUR = [
  ["title", null],
  ["home", null],
  ["library", null],
  ["play", "play"],
  ["pause", "pause"],
  ["results", "results"],
  ["records", null],
  ["customize", null],
  ["settings", null],
  ["settings-cal", { screen: "settings", params: { section: "calibration" } }],
  ["settings-perf", { screen: "settings", params: { section: "performance" } }],
  ["credits", null],
  ["editor", null],
].filter(([n]) => !only || only.split(",").includes(n));

const errors = [];
const browser = await chromium.launch();
for (const [w, hgt] of sizes) {
  const page = await browser.newPage({ viewport: { width: w, height: hgt }, deviceScaleFactor: 1 });
  page.on("pageerror", (e) => errors.push(`${w}x${hgt} pageerror: ${e.message}`));
  page.on("console", (m) => m.type() === "error" && errors.push(`${w}x${hgt} console: ${m.text()}`));
  await page.goto(url);
  await page.waitForFunction(() => window.__luminote?.ready === true || window.__luminote?.router, null, { timeout: 30000 });
  if (accent) await page.evaluate((c) => window.__luminote.settings.update({ visuals: { accentColor: `#${c}` } }), accent);
  await sleep(1800);
  const go = (s, p, k = "fade") => page.evaluate(([s, p, k]) => window.__luminote.router.go(s, p ?? undefined, k), [s, p, k]);
  for (const [name, spec] of TOUR) {
    try {
      if (name === "title") {
        await sleep(2200);
      } else if (spec === "play") {
        await go("play", { songId: "yozakura-signal", difficulty: "normal", autoplay: true }, "zoom");
        await sleep(9000);
      } else if (spec === "pause") {
        await page.evaluate(() => window.dispatchEvent(new Event("luminote:pause-request")));
        await sleep(700);
      } else if (spec === "results") {
        // fabricate a result through the real records store
        await page.evaluate((rank) => {
          const L = window.__luminote;
          const r = {
            songId: "hyperlane-2099",
            difficulty: "hard",
            lanes: 6,
            score: 962431,
            accuracy: 97.84,
            maxCombo: 812,
            total: 845,
            counts: { perfect: 701, great: 112, good: 18, bad: 6, miss: 8 },
            rank,
            stars: 3,
            fullCombo: false,
            allPerfect: false,
            autoplay: false,
            speed: 7.5,
            meanOffsetMs: -6.4,
            hitErrorStdMs: 18.2,
            playedAt: Date.now(),
          };
          L.ctx.session.lastRecord = L.records.submit(r);
          L.ctx.session.lastResult = r;
        }, rank);
        await go("results", undefined, "particles");
        await sleep(4200);
      } else {
        const s = spec?.screen ?? name;
        await go(s, spec?.params, "fade");
        await sleep(name === "library" ? 2600 : 1700);
      }
      const f = join(out, `${name}-${w}x${hgt}${accent ? `-${accent}` : ""}.png`);
      await page.screenshot({ path: f });
      // overflow check: any element inside the active screen whose box exceeds the viewport
      const ov = await page.evaluate(() => {
        const vw = innerWidth;
        const vh = innerHeight;
        const bad = [];
        for (const el of document.querySelectorAll("#screens .lm-screen *")) {
          const r = el.getBoundingClientRect();
          if (r.width === 0 || r.height === 0) continue;
          const cs = getComputedStyle(el);
          if (cs.position === "fixed" || el.closest("[data-lm-ignore],.lm-particles,.lm-home__float,.lm-title__halo,.lm-res__rays,.lm-res__halo,.lm-res__burst,.lm-hero__glow,.lm-playcard,.lm-scroll,.lm-title__burst,.lm-lib__chips")) continue;
          if (r.right > vw + 1 || r.bottom > vh + 1 || r.left < -1 || r.top < -1) bad.push(`${el.className || el.tagName} ${Math.round(r.left)},${Math.round(r.top)} ${Math.round(r.width)}x${Math.round(r.height)}`);
        }
        return bad.slice(0, 6);
      });
      console.log(`ok ${name} ${w}x${hgt}${ov.length ? `  OVERFLOW: ${ov.join(" | ")}` : ""}`);
    } catch (e) {
      console.log(`FAIL ${name} ${w}x${hgt}: ${e.message}`);
    }
  }
  await page.close();
}
await browser.close();
if (errors.length) console.log("ERRORS:\n" + [...new Set(errors)].slice(0, 30).join("\n"));
writeFileSync(join(out, "errors.txt"), errors.join("\n"));
