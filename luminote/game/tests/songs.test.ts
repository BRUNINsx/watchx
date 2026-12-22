/**
 * Validates every song folder shipped in public/songs (song.json + charts):
 * schema, chart rules, song↔chart consistency, and that autoplay clears each
 * chart with 1,000,000. Skips when no songs exist yet. Uses import.meta.glob
 * (no Node typings needed).
 */
import { describe, expect, it } from "vitest";
import { GameSession, checkChartAgainstSong, parseChart, rateChart, validateChart, validateSongMeta } from "../src/core";
import type { ChartFile, SongMeta } from "../src/core/types";

const metas = import.meta.glob("../public/songs/*/song.json", { eager: true, import: "default" }) as Record<string, SongMeta>;
const charts = import.meta.glob("../public/songs/*/*.lnchart", { eager: true, query: "?raw", import: "default" }) as Record<string, string>;
const files = new Set(Object.keys(import.meta.glob("../public/songs/*/*")));

const entries = Object.entries(metas);

describe.skipIf(entries.length === 0)("shipped songs", () => {
  for (const [path, meta] of entries) {
    const dir = path.slice(0, path.lastIndexOf("/") + 1);
    it(`${meta.id}: song.json and charts are valid and playable`, () => {
      expect(validateSongMeta(meta)).toEqual([]);
      expect(dir.endsWith(`/${meta.id}/`)).toBe(true);
      expect(files.has(dir + meta.audio), `${dir}${meta.audio}`).toBe(true);
      for (const ref of meta.charts) {
        const text = charts[dir + ref.file];
        expect(text, `${dir}${ref.file}`).toBeTypeOf("string");
        const file = JSON.parse(text!) as ChartFile;
        expect(validateChart(file), `${meta.id}/${ref.file}`).toEqual([]);
        const parsed = parseChart(file);
        expect(checkChartAgainstSong(meta, ref, parsed)).toEqual([]);
        if (ref.stars !== undefined) expect(Math.abs(rateChart(parsed) - ref.stars), `${meta.id}/${ref.file} stars`).toBeLessThan(0.05);
        const s = new GameSession(parsed, { autoplay: true });
        s.update(parsed.lastNoteMs + 1);
        expect(s.isComplete()).toBe(true);
        expect(s.score.score).toBe(1_000_000);
      }
    });
  }
});

// Personal pack (git-ignored, built by tools/personal-pack): same checks when present on this machine.
const pMetas = import.meta.glob("../public/songs-personal/*/song.json", { eager: true, import: "default" }) as Record<string, SongMeta>;
const pCharts = import.meta.glob("../public/songs-personal/*/*.lnchart", { query: "?raw", import: "default" }) as Record<string, () => Promise<string>>;
const pEntries = Object.entries(pMetas);

describe.skipIf(pEntries.length === 0)("personal pack songs", () => {
  for (const [path, meta] of pEntries) {
    const dir = path.slice(0, path.lastIndexOf("/") + 1);
    it(`${meta.id}: personal song.json and charts are valid and playable`, async () => {
      expect(validateSongMeta(meta)).toEqual([]);
      expect(meta.category).toBe("personal");
      expect(meta.license.type).toBe("personal");
      for (const ref of meta.charts) {
        const load = pCharts[dir + ref.file];
        expect(load, `${dir}${ref.file}`).toBeTypeOf("function");
        const file = JSON.parse(await load!()) as ChartFile;
        expect(validateChart(file), `${meta.id}/${ref.file}`).toEqual([]);
        const parsed = parseChart(file);
        expect(checkChartAgainstSong(meta, ref, parsed)).toEqual([]);
        if (ref.stars !== undefined) expect(Math.abs(rateChart(parsed) - ref.stars), `${meta.id}/${ref.file} stars`).toBeLessThan(0.05);
        const s = new GameSession(parsed, { autoplay: true });
        s.update(parsed.lastNoteMs + 1);
        expect(s.isComplete()).toBe(true);
        expect(s.score.score).toBe(1_000_000);
      }
    });
  }
});
