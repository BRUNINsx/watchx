import { it } from "vitest";
import { analyzeAudio, generateCharts, checkPlayRules } from "../src/app/autochart";
import { drumTrack } from "./synth-audio";
it("probe", () => {
  for (const [bpm, off, sr] of [[120, 300, 22050], [93, 750, 44100], [140, 120, 16000], [174, 0, 48000], [100, 1000, 22050]] as const) {
    const { samples, sampleRate } = drumTrack({ bpm, seconds: 60, offsetMs: off, sampleRate: sr, pads: true });
    const t0 = performance.now();
    const a = analyzeAudio(samples, sampleRate);
    const t1 = performance.now();
    const spb = 60000/bpm;
    // onset errors vs true kick/snare grid
    const errs: number[] = [];
    for (const t of a.onsets.t) { const k = Math.round((t-off)/(spb/2)); errs.push(t - (off + k*spb/2)); }
    errs.sort((x,y)=>x-y);
    const med = errs[Math.floor(errs.length/2)];
    const ch = generateCharts(a, { bpm: a.tempo.bpm, offsetMs: a.tempo.offsetMs }, { songId: "probe" });
    const t2 = performance.now();
    console.log(bpm, off, sr, "->", a.tempo, "onsets", a.onsets.t.length, "medErr", med?.toFixed(1), "ms analyze", (t1-t0).toFixed(0), "gen", (t2-t1).toFixed(0));
    for (const c of ch) console.log("  ", c.ref.difficulty, c.ref.lanes, c.ref.level, c.ref.noteCount, c.nps.toFixed(2), c.ref.stars, c.warnings.join(";"), checkPlayRules(c.chart).slice(0,2).join("|"), JSON.stringify(c.chart.notes.reduce((m: any, n) => (m[n.type]=(m[n.type]||0)+1, m), {})));
  }
}, 120000);
