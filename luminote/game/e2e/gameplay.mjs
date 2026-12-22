#!/usr/bin/env node
/**
 * Gameplay & judgement e2e (Agent 5).
 *
 * Plays real charts in Chromium with synthetic input dispatched at exact song
 * times (busy-wait against ctrl.clock.perfToSongMs, so event.timeStamp lands
 * within ~1 ms of the target) through the real input path (PointerEvent on
 * .lm-play__surface, or KeyboardEvent D F J K / S D F J K L on window).
 *
 *   node e2e/gameplay.mjs [--url=…] [--runs=a,b] [--size=915x412]
 *
 * Runs (full songs unless noted):
 *   perfect-4k  yozakura expert, touch, every note on time      → all Perfect, 1 000 000, SSS, 5★
 *   perfect-6k  hyperlane master, touch                        → all Perfect (6-lane mapping)
 *   mixed-6k    hoshizora hard, touch, offset cycle + holds    → per-note judgement + results = formulas, record
 *   mixed-4k-kb yozakura normal, keyboard, offset cycle        → same, keyboard path
 *   second      yozakura normal again, perfect                 → new record shows previous record
 *   demo        hoshizora easy autoplay                        → all Perfect, not saved
 *   offsets     yozakura easy: 4 short runs (+60/+100/+130/none, first 20 notes) → Great/Good/Bad/Miss
 * Output: e2e/out/gameplay-report.json + screenshots e2e/out/gameplay/*.png
 */
import { mkdirSync } from "node:fs";
import { join } from "node:path";
import { arg, bootToHome, collectErrors, go, launch, outDir, sleep, startServer, waitScreen, writeJson } from "./lib.mjs";

const url = await startServer();
const [W, H] = arg("size", "915x412").split("x").map(Number);
const only = arg("runs", "").split(",").filter(Boolean);
const shotsDir = join(outDir, "gameplay");
mkdirSync(shotsDir, { recursive: true });

// ------------------------------------------------------------------ independent reference formulas (ARCHITECTURE.md §3)
const VAL = { perfect: 1, great: 0.75, good: 0.5, bad: 0.25, miss: 0 };
export function judgeOf(d, tail = false) {
  const k = tail ? 1.5 : 1;
  const a = Math.abs(d);
  if (a <= 42 * k) return "perfect";
  if (a <= 83 * k) return "great";
  if (a <= 108 * k) return "good";
  if (a <= 150 * k) return "bad";
  return "miss";
}
function rankOf(acc) {
  for (const [r, m] of [["SSS", 99.5], ["SS", 98], ["S", 95], ["A", 90], ["B", 80], ["C", 70]]) if (acc + 1e-9 >= m) return r;
  return "D";
}
function reference(judgeEvents, notes) {
  const total = notes.reduce((s, n) => s + (n.type === "hold" ? 2 : 1), 0);
  const totalW = notes.reduce((s, n) => s + (n.type === "hold" || n.type === "big" ? 2 : 1), 0);
  const type = new Map(notes.map((n) => [n.id, n.type]));
  const counts = { perfect: 0, great: 0, good: 0, bad: 0, miss: 0 };
  let wv = 0;
  let v = 0;
  let combo = 0;
  let max = 0;
  for (const e of judgeEvents) {
    counts[e.judgement]++;
    v += VAL[e.judgement];
    wv += VAL[e.judgement] * (type.get(e.noteId) === "big" ? 2 : 1);
    if (e.judgement === "miss" || e.judgement === "bad") combo = 0;
    else max = Math.max(max, ++combo);
  }
  const judged = judgeEvents.length;
  const accuracy = judged ? (100 * v) / judged : 100;
  const score = Math.min(1_000_000, Math.round((900_000 * wv) / totalW + (100_000 * max) / total));
  const rank = rankOf(accuracy);
  const fc = counts.miss === 0 && counts.bad === 0 && judged === total;
  const ap = counts.perfect === total;
  const order = ["D", "C", "B", "A", "S", "SS", "SSS"];
  const stars = 1 + (order.indexOf(rank) >= 3) + (order.indexOf(rank) >= 4) + fc + ap;
  return { total, judged, counts, accuracy, score, maxCombo: max, rank, fullCombo: fc, allPerfect: ap, stars };
}

// ------------------------------------------------------------------ in-page input bot
/**
 * mode: "perfect" | "mixed" | "none" | { fixed: ms }   input: "touch" | "keys"
 * limit: only the first N notes get input (others are left alone; caller quits)
 */
async function bot(opt) {
  const L = window.__luminote;
  const ctrl = L.activePlay();
  const notes = ctrl.chart.notes;
  const lanes = ctrl.chart.lanes;
  const surf = document.querySelector(".lm-play__surface");
  const lay = L.ctx.renderer.laneLayout();
  const keys = lanes === 6 ? ["KeyS", "KeyD", "KeyF", "KeyJ", "KeyK", "KeyL"] : ["KeyD", "KeyF", "KeyJ", "KeyK"];
  const events = [];
  const off = ctrl.onEvent((e) => events.push({ ...e }));
  const byLane = Array.from({ length: lanes }, () => []);
  for (const n of notes) byLane[n.lane].push(n);
  const gap = (n) => {
    const arr = byLane[n.lane];
    const i = arr.indexOf(n);
    const p = arr[i - 1];
    const q = arr[i + 1];
    return { before: p ? n.timeMs - (p.endTimeMs ?? p.timeMs) : 1e9, after: q ? q.timeMs - (n.endTimeMs ?? n.timeMs) : 1e9 };
  };
  const CYCLE = ["perfect", "great+60", "good+100", "bad+130", "great-60", "miss", "early", "good-95", "perfect-30", "perfect+35"];
  const OFF = { perfect: 0, "great+60": 60, "good+100": 100, "bad+130": 130, "great-60": -60, "good-95": -95, "perfect-30": -30, "perfect+35": 35, early: 0, miss: null };
  const TAILS = ["end", "early100", "early300", "late"];
  const plan = [];
  const actions = [];
  let ci = 0;
  let ti = 0;
  let pid = 100;
  const limit = opt.limit ?? notes.length;
  for (const n of notes) {
    if (n.id >= limit) break;
    const g = gap(n);
    let kind = opt.mode === "perfect" ? "perfect" : opt.mode === "none" ? "miss" : typeof opt.mode === "object" ? "fixed" : CYCLE[ci++ % CYCLE.length];
    let o = kind === "fixed" ? opt.mode.fixed : OFF[kind];
    if (o !== null && Math.abs(o) > 20 && (g.before < Math.abs(o) + 170 || g.after < Math.abs(o) + 170)) {
      kind = "perfect";
      o = 0;
    }
    if (kind === "early" && (g.before < 450 || n.type === "hold")) kind = "perfect";
    if (kind === "miss" && opt.mode === "mixed" && g.after < 220) {
      kind = "perfect";
      o = 0;
    }
    const p = { id: n.id, lane: n.lane, type: n.type, kind, offset: o, expHead: o === null ? "miss" : null, tail: null, expTail: null };
    if (o !== null) {
      const id = pid++;
      if (kind === "early") {
        const id0 = pid++;
        actions.push({ t: n.timeMs - 200, type: "down", lane: n.lane, pid: id0 });
        actions.push({ t: n.timeMs - 165, type: "up", lane: n.lane, pid: id0 });
      }
      actions.push({ t: n.timeMs + o, type: "down", lane: n.lane, pid: id });
      if (n.type === "hold") {
        const dur = n.endTimeMs - n.timeMs;
        let tk = opt.mode === "mixed" ? TAILS[ti++ % TAILS.length] : "end";
        if ((tk === "early300" && dur < 520) || (tk === "early100" && dur < 300)) tk = "end";
        if (tk === "late" && g.after < 400) tk = "end";
        const rel = tk === "end" ? n.endTimeMs : tk === "early100" ? n.endTimeMs - 100 : tk === "early300" ? n.endTimeMs - 300 : n.endTimeMs + 250;
        p.tail = tk;
        p.expTail = tk === "early100" ? "great" : tk === "early300" ? "miss" : "perfect";
        actions.push({ t: rel, type: "up", lane: n.lane, pid: id });
      } else {
        actions.push({ t: n.timeMs + o + Math.min(45, Math.max(8, (g.after - Math.max(0, o)) / 3)), type: "up", lane: n.lane, pid: id });
      }
    } else if (n.type === "hold") p.expTail = "miss";
    plan.push(p);
  }
  actions.sort((a, b) => a.t - b.t || (a.type === "up" ? -1 : 1));
  const laneX = (l) => lay.left + ((l + 0.5) * lay.width) / lanes;
  const y = lay.hitLineY - 10;
  const achieved = [];
  const busy = (target) => {
    for (;;) {
      const s = ctrl.clock.perfToSongMs(performance.now()) - (opt.audioOffsetMs ?? 0);
      if (s >= target) return s - target;
    }
  };
  for (const a of actions) {
    if (ctrl.paused) await new Promise((r) => setTimeout(r, 50));
    for (;;) {
      const s = ctrl.clock.perfToSongMs(performance.now()) - (opt.audioOffsetMs ?? 0);
      const dt = a.t - s;
      if (dt <= 70) break; // software GL frames can block the main thread for ~50 ms: busy-wait the rest
      await new Promise((r) => setTimeout(r, Math.min(dt - 68, 40)));
    }
    const late = busy(a.t);
    achieved.push(late);
    if (opt.input === "keys") {
      window.dispatchEvent(new KeyboardEvent(a.type === "down" ? "keydown" : "keyup", { code: keys[a.lane], key: keys[a.lane].slice(3).toLowerCase(), bubbles: true, cancelable: true }));
    } else {
      surf.dispatchEvent(
        new PointerEvent(a.type === "down" ? "pointerdown" : "pointerup", {
          pointerId: a.pid,
          pointerType: "touch",
          isPrimary: false,
          clientX: laneX(a.lane),
          clientY: y,
          button: 0,
          buttons: a.type === "down" ? 1 : 0,
          bubbles: true,
          cancelable: true,
        }),
      );
    }
  }
  // wait until every planned note has been judged (or the controller is gone)
  const lastPlanned = plan.length ? Math.max(...plan.map((p) => notes[p.id].endTimeMs ?? notes[p.id].timeMs)) : 0;
  while (ctrl.clock.nowMs() < lastPlanned + 400) await new Promise((r) => setTimeout(r, 50));
  const t0 = performance.now();
  while (performance.now() - t0 < 8000) {
    const judged = ctrl.session?.score?.judged ?? 0;
    if (opt.limit === undefined ? ctrl.result : judged >= plan.reduce((s, p) => s + (p.type === "hold" ? 2 : 1), 0)) break;
    await new Promise((r) => setTimeout(r, 100));
  }
  off();
  achieved.sort((a, b) => a - b);
  return {
    lanes,
    layout: lay,
    notes: notes.map((n) => ({ id: n.id, lane: n.lane, type: n.type, timeMs: n.timeMs, endTimeMs: n.endTimeMs })),
    plan,
    events,
    result: ctrl.result,
    score: { ...ctrl.session.score, counts: { ...ctrl.session.score.counts } },
    dispatchLateMs: { p50: achieved[Math.floor(achieved.length / 2)] ?? 0, p99: achieved[Math.floor(achieved.length * 0.99)] ?? 0, max: achieved[achieved.length - 1] ?? 0, n: achieved.length },
  };
}

// ------------------------------------------------------------------ verification
function verify(name, out, expectations = {}) {
  const fails = [];
  const judge = out.events.filter((e) => e.kind === "judge");
  const head = new Map();
  const tail = new Map();
  for (const e of judge) (e.tail ? tail : head).set(e.noteId, e);
  const mism = [];
  const deltaErr = [];
  for (const p of out.plan) {
    const h = head.get(p.id);
    if (!h) {
      mism.push(`nota ${p.id}: sem julgamento`);
      continue;
    }
    const exp = p.expHead ?? judgeOf(p.offset);
    if (h.judgement !== exp) mism.push(`nota ${p.id} (${p.type}, ${p.kind}) cabeça ${h.judgement} ≠ ${exp} Δ=${h.deltaMs?.toFixed?.(1)}`);
    if (p.offset !== null && Number.isFinite(h.deltaMs)) deltaErr.push(Math.abs(h.deltaMs - p.offset));
    if (p.type === "hold") {
      const t = tail.get(p.id);
      if (!t) mism.push(`hold ${p.id}: cauda sem julgamento`);
      else if (t.judgement !== p.expTail) mism.push(`hold ${p.id} (${p.tail}) cauda ${t.judgement} ≠ ${p.expTail} Δ=${t.deltaMs?.toFixed?.(1)}`);
    }
  }
  const emptyTaps = out.events.filter((e) => e.kind === "emptyTap").length;
  const earlyPlanned = out.plan.filter((p) => p.kind === "early").length;
  if (mism.length) fails.push(...mism.slice(0, 12), mism.length > 12 ? `… +${mism.length - 12}` : "");
  const ref = reference(judge, out.notes.filter((n) => out.plan.some((p) => p.id === n.id) || !expectations.partial));
  if (!expectations.partial) {
    const r = out.result;
    if (!r) fails.push("sem PlayResult (onFinish não disparou)");
    else {
      for (const k of ["score", "maxCombo", "rank", "stars", "fullCombo", "allPerfect", "total"]) if (r[k] !== ref[k]) fails.push(`result.${k}=${r[k]} ≠ referência ${ref[k]}`);
      if (Math.abs(r.accuracy - ref.accuracy) > 0.005) fails.push(`result.accuracy=${r.accuracy} ≠ ${ref.accuracy.toFixed(3)}`);
      for (const k of Object.keys(ref.counts)) if (r.counts[k] !== ref.counts[k]) fails.push(`counts.${k}=${r.counts[k]} ≠ ${ref.counts[k]}`);
    }
  }
  for (const [k, v] of Object.entries(expectations.counts ?? {})) if (ref.counts[k] !== v) fails.push(`esperado ${k}=${v}, obtido ${ref.counts[k]}`);
  if (expectations.score !== undefined && ref.score !== expectations.score) fails.push(`score ${ref.score} ≠ ${expectations.score}`);
  deltaErr.sort((a, b) => a - b);
  return {
    name,
    ok: fails.filter(Boolean).length === 0,
    fails: fails.filter(Boolean),
    notes: out.plan.length,
    judgeEvents: judge.length,
    counts: ref.counts,
    reference: ref,
    result: out.result,
    emptyTaps,
    earlyPlanned,
    dispatchLateMs: out.dispatchLateMs,
    deltaVsIntendedMs: { p50: +(deltaErr[Math.floor(deltaErr.length / 2)] ?? 0).toFixed(2), max: +(deltaErr[deltaErr.length - 1] ?? 0).toFixed(2) },
    kinds: out.plan.reduce((m, p) => ((m[p.kind] = (m[p.kind] ?? 0) + 1), m), {}),
    tails: out.plan.reduce((m, p) => (p.tail ? ((m[p.tail] = (m[p.tail] ?? 0) + 1), m) : m), {}),
  };
}

async function readResultsDom(page) {
  await page.waitForFunction(() => document.documentElement.dataset.screen === "results", null, { timeout: 30000 });
  await sleep(6500); // roll-up
  return page.evaluate(() => {
    const q = (s) => document.querySelector(s)?.textContent?.trim() ?? null;
    return {
      score: q(".lm-res__score"),
      rank: q(".lm-res__rank"),
      stats: [...document.querySelectorAll(".lm-res__stats > *")].map((e) => e.textContent.replace(/\s+/g, " ").trim()),
      bars: [...document.querySelectorAll(".lm-jbar__count")].map((e) => e.textContent.trim()),
      record: q(".lm-res__record")?.replace(/\s+/g, " "),
      stars: document.querySelectorAll(".lm-res__stars .is-on, .lm-res__stars [data-on=true]").length,
    };
  });
}
const fmtInt = (n) => String(Math.round(n)).replace(/\B(?=(\d{3})+(?!\d))/g, ".");
const fmtAcc = (a) => `${a.toFixed(2).replace(".", ",")}%`;

// ------------------------------------------------------------------ runs
const RUNS = [
  { name: "perfect-4k", song: "yozakura-signal", diff: "expert", mode: "perfect", input: "touch", exp: { score: 1000000 } },
  { name: "perfect-6k", song: "hyperlane-2099", diff: "master", mode: "perfect", input: "touch", exp: { score: 1000000 } },
  { name: "mixed-6k", song: "hoshizora-orbit", diff: "hard", mode: "mixed", input: "touch" },
  { name: "mixed-4k-kb", song: "yozakura-signal", diff: "normal", mode: "mixed", input: "keys", clearRecord: true },
  { name: "second", song: "yozakura-signal", diff: "normal", mode: "perfect", input: "keys", expectPrevious: true },
  { name: "demo", song: "hoshizora-orbit", diff: "easy", autoplay: true },
  { name: "offset+60", song: "yozakura-signal", diff: "easy", mode: { fixed: 60 }, input: "touch", limit: 16, partial: true, all: "great" },
  { name: "offset+100", song: "yozakura-signal", diff: "easy", mode: { fixed: 100 }, input: "touch", limit: 16, partial: true, all: "good" },
  { name: "offset+130", song: "yozakura-signal", diff: "easy", mode: { fixed: 130 }, input: "touch", limit: 16, partial: true, all: "bad" },
  { name: "offset-none", song: "yozakura-signal", diff: "easy", mode: "none", input: "touch", limit: 16, partial: true, all: "miss" },
  { name: "audio-offset+40", song: "hoshizora-orbit", diff: "normal", mode: "perfect", input: "touch", limit: 16, partial: true, all: "perfect", audioOffsetMs: 40 },
].filter((r) => !only.length || only.includes(r.name));

const browser = await launch();
const ctxB = await browser.newContext({ viewport: { width: W, height: H }, deviceScaleFactor: 1, isMobile: true, hasTouch: true, locale: "pt-BR" });
const page = await ctxB.newPage();
const { errors } = collectErrors(page);
await bootToHome(page, url);
// lighter rendering for timing stability in software GL
await page.evaluate(() => window.__luminote.settings.update({ performance: { quality: "low", renderScale: 0.5 }, gameplay: { audioOffsetMs: 0, visualOffsetMs: 0 } }));

const results = [];
for (const run of RUNS) {
  const t0 = Date.now();
  try {
    await page.evaluate(([clear, off]) => {
      const L = window.__luminote;
      if (clear) L.records.clearAll();
      L.settings.update({ gameplay: { audioOffsetMs: off } });
    }, [!!run.clearRecord, run.audioOffsetMs ?? 0]);
    const before = await page.evaluate(([s, d]) => window.__luminote.records.get(s, d) ?? null, [run.song, run.diff]);
    await go(page, "play", { songId: run.song, difficulty: run.diff, autoplay: !!run.autoplay }, "zoom", 0);
    await page.waitForFunction(() => window.__luminote.activePlay()?.clock.playing, null, { timeout: 30000 });
    let out;
    if (run.autoplay) {
      out = await page.evaluate(async () => {
        const c = window.__luminote.activePlay();
        const events = [];
        c.onEvent((e) => events.push({ ...e }));
        while (!c.result) await new Promise((r) => setTimeout(r, 200));
        return { notes: c.chart.notes.map((n) => ({ id: n.id, lane: n.lane, type: n.type })), plan: c.chart.notes.map((n) => ({ id: n.id, type: n.type, kind: "perfect", offset: 0, expHead: "perfect", expTail: n.type === "hold" ? "perfect" : null })), events, result: c.result, dispatchLateMs: null };
      });
    } else {
      out = await page.evaluate(bot, { mode: run.mode, input: run.input, limit: run.limit, audioOffsetMs: run.audioOffsetMs ?? 0 });
    }
    await page.screenshot({ path: join(shotsDir, `${run.name}-end.png`) });
    const v = verify(run.name, out, { partial: run.partial, score: run.exp?.score });
    if (run.all) {
      const bad = out.events.filter((e) => e.kind === "judge" && !e.tail && e.judgement !== run.all);
      if (bad.length) v.fails.push(`${bad.length} julgamentos ≠ ${run.all}: ${bad.slice(0, 3).map((e) => `${e.judgement}@${e.deltaMs?.toFixed(1)}`).join(", ")}`);
    }
    if (run.partial) {
      await page.evaluate(() => window.__luminote.router.go("library", undefined, "fade"));
      await waitScreen(page, "library");
    } else {
      const dom = await readResultsDom(page);
      v.dom = dom;
      const r = out.result;
      if (r) {
        if (dom.score !== fmtInt(r.score)) v.fails.push(`DOM pontuação "${dom.score}" ≠ ${fmtInt(r.score)}`);
        if (dom.rank !== r.rank) v.fails.push(`DOM rank "${dom.rank}" ≠ ${r.rank}`);
        if (!dom.stats.some((s) => s.includes(fmtAcc(r.accuracy)))) v.fails.push(`DOM precisão sem ${fmtAcc(r.accuracy)}: ${dom.stats.join(" | ")}`);
        if (!dom.stats.some((s) => s.includes(fmtInt(r.maxCombo)))) v.fails.push(`DOM combo sem ${r.maxCombo}`);
        const want = ["perfect", "great", "good", "bad", "miss"].map((k) => fmtInt(r.counts[k]));
        if (dom.bars.join("/") !== want.join("/")) v.fails.push(`DOM barras ${dom.bars.join("/")} ≠ ${want.join("/")}`);
      }
      const after = await page.evaluate(([s, d]) => window.__luminote.records.get(s, d) ?? null, [run.song, run.diff]);
      v.recordBefore = before?.bestScore ?? null;
      v.recordAfter = after?.bestScore ?? null;
      if (run.autoplay) {
        if (JSON.stringify(before) !== JSON.stringify(after)) v.fails.push("demonstração alterou o recorde");
        if (!/demonstra/i.test(dom.record ?? "")) v.fails.push(`resultado da demonstração não avisa que não salva: "${dom.record}"`);
      } else {
        if (!after || after.bestScore < r.score) v.fails.push(`recorde não salvo (${after?.bestScore})`);
        if (run.expectPrevious) {
          if (!before) v.fails.push("faltou recorde anterior para o teste");
          else if (!(dom.record ?? "").includes(fmtInt(before.bestScore))) v.fails.push(`recorde anterior ${fmtInt(before.bestScore)} não aparece: "${dom.record}"`);
        }
      }
      await page.screenshot({ path: join(shotsDir, `${run.name}-results.png`) });
      await page.evaluate(() => window.__luminote.router.go("library", undefined, "fade"));
      await waitScreen(page, "library");
    }
    v.ok = v.fails.length === 0;
    v.seconds = Math.round((Date.now() - t0) / 1000);
    results.push(v);
    console.log(`${v.ok ? "OK   " : "FALHA"} ${run.name.padEnd(16)} notas=${v.notes} ${JSON.stringify(v.counts)} score=${v.result?.score ?? v.reference.score} dispatch p99=${v.dispatchLateMs?.p99?.toFixed?.(2) ?? "-"}ms Δ|max|=${v.deltaVsIntendedMs.max}ms (${v.seconds}s)${v.fails.length ? "\n   " + v.fails.join("\n   ") : ""}`);
  } catch (e) {
    results.push({ name: run.name, ok: false, fails: [e.message.split("\n")[0]] });
    console.log(`FALHA ${run.name}: ${e.message.split("\n")[0]}`);
    await page.screenshot({ path: join(shotsDir, `${run.name}-error.png`) }).catch(() => undefined);
    await page.evaluate(() => window.__luminote.router.go("library", undefined, "fade")).catch(() => undefined);
    await sleep(1500);
  }
}
await browser.close();
const f = writeJson("gameplay-report.json", { url, size: `${W}x${H}`, runs: results, errors: [...new Set(errors)] });
console.log(`\n${results.filter((r) => r.ok).length}/${results.length} OK · erros de página: ${new Set(errors).size} · ${f}`);
if (errors.length) console.log([...new Set(errors)].slice(0, 10).join("\n"));
process.exit(results.every((r) => r.ok) ? 0 : 1);
