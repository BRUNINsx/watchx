/**
 * SongLibrary (Agent 4): loads `songs/index.json` and each `song.json`, resolves
 * asset URLs relative to the app base (works under Vite dev, file://, the Android
 * WebViewAssetLoader and a desktop shell), parses charts with core.parseChart and
 * fills ChartRef.stars with core.rateChart when the engine provides it.
 *
 * License guard: songs whose `license.verified !== true` are refused (logged and
 * skipped) — only verified songs may ship (docs/LICENSING.md).
 */

import type { LoadedSong, SongLibrary } from "@/contracts";
import * as core from "@/core";
import { DIFFICULTIES } from "@/core/types";
import type { CatalogManifest, ChartFile, ChartRef, Difficulty, ParsedChart, SongMeta } from "@/core/types";
import { isObject } from "./kv";

export interface MenuMusicInfo {
  url: string;
  bpm: number;
  offsetMs: number;
  loopStartMs?: number;
  loopEndMs?: number;
}

export interface LibraryIssue {
  songId: string;
  reason: string;
}

/** Base URL of the app (folder that contains index.html). */
export function appBaseUrl(): string {
  return new URL(import.meta.env.BASE_URL || "./", document.baseURI).href;
}

async function fetchJson(url: string): Promise<unknown> {
  const res = await fetch(url, { cache: "no-cache" });
  if (!res.ok) throw new Error(`HTTP ${res.status} em ${url}`);
  const text = await res.text();
  try {
    return JSON.parse(text) as unknown;
  } catch {
    // Dev/preview servers answer missing files with index.html (SPA fallback).
    const hint = /^\s*</.test(text) ? " (arquivo ausente? o servidor devolveu HTML)" : "";
    throw new Error(`JSON inválido em ${url}${hint}`);
  }
}

const difficultyOrder = (d: Difficulty): number => DIFFICULTIES.indexOf(d);

function checkMeta(raw: unknown, folder: string): SongMeta {
  if (!isObject(raw) || raw.format !== "luminote-song") throw new Error(`song.json inválido em "${folder}"`);
  const m = raw as unknown as SongMeta;
  if (typeof m.id !== "string" || typeof m.title !== "string" || typeof m.audio !== "string") {
    throw new Error(`song.json incompleto em "${folder}"`);
  }
  if (!Array.isArray(m.charts) || m.charts.length === 0) throw new Error(`"${m.id}" não tem charts`);
  return m;
}

/** Calls core.rateChart when the engine exports it (it may return a number or { stars }). */
function rate(chart: ParsedChart): number | undefined {
  const fn = (core as unknown as Record<string, unknown>)["rateChart"];
  if (typeof fn !== "function") return undefined;
  try {
    const v: unknown = (fn as (c: ParsedChart) => unknown)(chart);
    const n = typeof v === "number" ? v : isObject(v) && typeof v.stars === "number" ? v.stars : undefined;
    return n !== undefined && Number.isFinite(n) ? Math.round(n * 10) / 10 : undefined;
  } catch (err) {
    console.warn("[luminote] rateChart falhou", err);
    return undefined;
  }
}

export class HttpSongLibrary implements SongLibrary {
  private list: LoadedSong[] = [];
  private loading: Promise<LoadedSong[]> | null = null;
  private readonly charts = new Map<string, Promise<ParsedChart>>();
  private manifest: CatalogManifest | null = null;
  private readonly songsBase: string;
  /** Songs that were skipped while loading (missing files, unverified license…). */
  readonly issues: LibraryIssue[] = [];

  constructor(baseUrl = appBaseUrl()) {
    this.songsBase = new URL("songs/", baseUrl).href;
  }

  load(): Promise<LoadedSong[]> {
    if (!this.loading) {
      this.loading = this.doLoad().catch((err: unknown) => {
        console.error("[luminote] falha ao carregar o catálogo", err);
        this.loading = null; // allow a retry later
        return [];
      });
    }
    return this.loading;
  }

  songs(): LoadedSong[] {
    return this.list;
  }

  byId(id: string): LoadedSong | undefined {
    return this.list.find((s) => s.meta.id === id);
  }

  loadChart(song: LoadedSong, difficulty: Difficulty): Promise<ParsedChart> {
    const key = `${song.meta.id}/${difficulty}`;
    let p = this.charts.get(key);
    if (!p) {
      p = this.fetchChart(song, difficulty);
      this.charts.set(key, p);
      p.catch(() => this.charts.delete(key));
    }
    return p;
  }

  /** Menu background music declared in songs/index.json (undefined until load() resolves). */
  menuMusic(): MenuMusicInfo | undefined {
    const m = this.manifest?.menuMusic;
    if (!m || typeof m.file !== "string") return undefined;
    return {
      url: new URL(m.file, this.songsBase).href,
      bpm: typeof m.bpm === "number" ? m.bpm : 90,
      offsetMs: typeof m.offsetMs === "number" ? m.offsetMs : 0,
      loopStartMs: m.loopStartMs,
      loopEndMs: m.loopEndMs,
    };
  }

  // -------------------------------------------------------------------------

  private async doLoad(): Promise<LoadedSong[]> {
    const raw = await fetchJson(new URL("index.json", this.songsBase).href);
    if (!isObject(raw) || raw.format !== "luminote-catalog" || !Array.isArray(raw.songs)) {
      throw new Error("songs/index.json inválido");
    }
    this.manifest = raw as unknown as CatalogManifest;
    const folders = this.manifest.songs.filter((f): f is string => typeof f === "string");
    this.issues.length = 0;

    const loaded = await Promise.all(
      folders.map(async (folder): Promise<LoadedSong | null> => {
        try {
          const baseUrl = new URL(`${encodeURIComponent(folder)}/`, this.songsBase).href;
          const meta = checkMeta(await fetchJson(new URL("song.json", baseUrl).href), folder);
          if (meta.license?.verified !== true) {
            this.issues.push({ songId: meta.id, reason: "licença não verificada" });
            console.warn(`[luminote] "${meta.id}" ignorada: licença não verificada (license.verified !== true)`);
            return null;
          }
          meta.charts = [...meta.charts].sort((a, b) => difficultyOrder(a.difficulty) - difficultyOrder(b.difficulty));
          return {
            meta,
            baseUrl,
            coverUrl: new URL(meta.cover, baseUrl).href,
            audioUrl: new URL(meta.audio, baseUrl).href,
          };
        } catch (err) {
          this.issues.push({ songId: folder, reason: String(err) });
          console.warn(`[luminote] música "${folder}" ignorada`, err);
          return null;
        }
      }),
    );
    this.list = loaded.filter((s): s is LoadedSong => s !== null);

    // Pre-parse every chart (small JSON files) so the library can show computed
    // difficulty stars and the play screen starts without a fetch.
    await Promise.all(
      this.list.flatMap((song) =>
        song.meta.charts.map(async (ref: ChartRef) => {
          try {
            await this.loadChart(song, ref.difficulty);
          } catch (err) {
            console.warn(`[luminote] chart ${song.meta.id}/${ref.difficulty} com problema`, err);
          }
        }),
      ),
    );
    return this.list;
  }

  private async fetchChart(song: LoadedSong, difficulty: Difficulty): Promise<ParsedChart> {
    const ref = song.meta.charts.find((c) => c.difficulty === difficulty);
    if (!ref) throw new Error(`"${song.meta.id}" não tem a dificuldade ${difficulty}`);
    const def = (await fetchJson(new URL(ref.file, song.baseUrl).href)) as ChartFile;
    if (!isObject(def) || def.format !== "luminote-chart") throw new Error(`chart inválido: ${ref.file}`);
    const chart = core.parseChart(def);
    const stars = rate(chart);
    if (stars !== undefined) ref.stars = stars;
    if (!ref.noteCount) ref.noteCount = chart.notes.length;
    return chart;
  }
}
