#!/usr/bin/env node
/**
 * Runs the e2e suites in sequence against ONE dev server (hmr off):
 *   smoke · nav · lifecycle · sync · gameplay · perf (display+pacing) · layout
 *
 *   npm run e2e                       # all (≈ 60 min: layout is ~3.5 min per viewport)
 *   npm run e2e -- --quick            # skips the long ones (gameplay full plays, layout full sweep, perf runs)
 *   npm run e2e -- --only=nav,sync    # a subset
 * Reports: e2e/out/*.json — exit code 1 if any suite failed.
 */
import { spawnSync } from "node:child_process";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { arg, flag, startServer, stopServer } from "./lib.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const quick = flag("quick");
const only = arg("only", "").split(",").filter(Boolean);
const SUITES = [
  ["smoke", []],
  ["nav", []],
  ["lifecycle", []],
  ["sync", quick ? ["--seconds=15"] : []],
  ["gameplay", quick ? ["--runs=offset+60,offset+100,offset+130,offset-none,audio-offset+40"] : []],
  ["perf", quick ? ["--part=display,pacing"] : []],
  ["layout", quick ? ["--sizes=780x360,1280x720"] : []],
];
const url = await startServer();
const results = [];
for (const [name, extra] of SUITES) {
  if (only.length && !only.includes(name)) continue;
  const t0 = Date.now();
  console.log(`\n━━━ ${name} ${extra.join(" ")}`);
  const r = spawnSync(process.execPath, [join(here, `${name}.mjs`), `--url=${url}`, ...extra], { stdio: "inherit" });
  results.push({ name, ok: r.status === 0, s: Math.round((Date.now() - t0) / 1000) });
}
await stopServer();
console.log("\n━━━ resumo");
for (const r of results) console.log(`${r.ok ? "OK   " : "FALHA"} ${r.name.padEnd(10)} ${r.s}s`);
process.exit(results.every((r) => r.ok) ? 0 : 1);
