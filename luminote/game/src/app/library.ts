/**
 * SongLibrary (Agent 4): loads `songs/index.json` and each `song.json`, resolves
 * asset URLs relative to the app base (works under Vite dev, file://, the Android
 * WebViewAssetLoader and a desktop shell), parses charts with core.parseChart and
 * fills ChartRef.stars with core.rateChart when the engine provides it.
 *
 * License guard: songs whose `license.verified !== true` are refused (logged and
 * skipped) — only verified songs may ship (docs/LICENSING.md).
 *
 * "Minhas músicas" (Import agent): songs imported by the player (app/user-songs.ts,
 * IndexedDB) are merged after the official catalog with `category: "personal"`
 * and the personal license (verified: the player owns the file, it stays on the
 * device). Their audio/cover are blob: URLs of the stored original files and
 * their charts come from IndexedDB, so records, previews, play and results use
 * exactly the same paths as official songs. Personal songs are never exported
 * with audio (canExportAudio()).
 *
 * Personal pack: an optional `songs-personal/index.json` (same catalog format,
 * built on the player's machine by tools/personal-pack and git-ignored) is
 * loaded after the official catalog. Its songs are forced to `category:
 * "personal"` + the personal license, so they show under "Minhas músicas" with
 * the "Pessoal" badge and are never exportable; their files are fetched over
 * HTTP like official songs. A missing folder/index (404, SPA fallback HTML,
 * invalid JSON) just means "no pack" and is silent.
 */

import type { LoadedSong, SongLibrary } from "@/contracts";
import * as core from "@/core";
import { DIFFICULTIES } from "@/core/types";
import type { CatalogManifest, ChartFile, ChartRef, Difficulty, ParsedChart, SongMeta } from "@/core/types";
import { isObject } from "./kv";
import { isPersonalMeta, PERSONAL_LICENSE, UserSongStore, userSongs, type UserSongRecord } from "./user-songs";

/** True for songs imported by the player ("Minhas músicas"). */
export function isPersonalSong(song: Pick<LoadedSong, "meta"> | undefined): boolean {
  return isPersonalMeta(song?.meta);
}

/** Only official/community songs may be exported or shared with their audio. */
export function canExportAudio(meta: Pick<SongMeta, "category">): boolean {
  return !isPersonalMeta(meta);
}

/** License check used for every song that enters the library. */
export function isPlayableLicense(meta: Pick<SongMeta, "license">): boolean {
  return meta.license?.verified === true;
}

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

/** Network failure (fetch rejected / 5xx), as opposed to "the file is not there" (404, SPA HTML, bad JSON). */
function isTransient(err: unknown): boolean {
  if (err instanceof TypeError) return true;
  return err instanceof Error && /HTTP 5\d\d/.test(err.message);
}

/** fetchJson with two quick retries on transient errors (slow phone storage / WebView loader hiccups). */
async function fetchRetry(url: string): Promise<unknown> {
  for (let i = 0; ; i++) {
    try {
      return await fetchJson(url);
    } catch (err) {
      if (i >= 2 || !isTransient(err)) throw err;
      await new Promise((r) => setTimeout(r, 250 * (i + 1)));
    }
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

  private official: LoadedSong[] = [];
  /** Bundled personal pack (songs-personal/), personal category, loaded over HTTP. */
  private pack: LoadedSong[] = [];
  private personal: LoadedSong[] = [];
  private readonly packBase: string;
  /** blob: URLs per imported song, reused while its files are unchanged. */
  private readonly userUrls = new Map<string, { stamp: string; updatedAt: number; audioUrl: string; coverUrl: string }>();
  private userLoad: Promise<void> | null = null;
  private readonly listeners = new Set<() => void>();
  private done = false;
  private packRetry = 0;

  constructor(
    baseUrl = appBaseUrl(),
    /** Imported songs (null disables them, e.g. in tests). */
    private readonly userStore: UserSongStore | null = UserSongStore.available() ? userSongs : null,
  ) {
    this.songsBase = new URL("songs/", baseUrl).href;
    this.packBase = new URL("songs-personal/", baseUrl).href;
  }

  load(): Promise<LoadedSong[]> {
    if (!this.loading) {
      this.loading = this.doLoad().then(
        (list) => {
          this.done = true;
          this.emit();
          return list;
        },
        (err: unknown) => {
          console.error("[luminote] falha ao carregar o catálogo", err);
          this.loading = null; // allow a retry later
          return [];
        },
      );
    }
    // always resolve to the current list (imported songs can change after the first load)
    return this.loading.then(() => this.list);
  }

  /** True once the first load() finished: songs() is the whole library. */
  get loaded(): boolean {
    return this.done;
  }

  /** Listen for changes of songs() (load finished, pack retried, imported songs refreshed). */
  onChange(fn: () => void): () => void {
    this.listeners.add(fn);
    return () => this.listeners.delete(fn);
  }

  private emit(): void {
    for (const fn of [...this.listeners]) {
      try {
        fn();
      } catch (err) {
        console.warn("[luminote] ouvinte da biblioteca falhou", err);
      }
    }
  }

  private setList(): void {
    const before = this.list;
    this.list = [...this.official, ...this.pack, ...this.personal];
    if (this.done && (before.length !== this.list.length || before.some((s, i) => s !== this.list[i]))) this.emit();
  }

  /** The store of imported songs (null when IndexedDB is unavailable). */
  get userSongs(): UserSongStore | null {
    return this.userStore;
  }

  /**
   * Re-read the imported songs from IndexedDB (after import, rename, regenerate,
   * delete). Parsed charts of changed songs are forgotten; blob: URLs of
   * unchanged files are kept (covers on screen / audio being played stay valid)
   * and those of deleted songs are revoked a little later.
   */
  refreshUserSongs(): Promise<void> {
    const run = async (): Promise<void> => {
      if (!this.userStore) return;
      let recs: UserSongRecord[] = [];
      try {
        recs = await this.userStore.list();
      } catch (err) {
        this.issues.push({ songId: "minhas-musicas", reason: String(err) });
        console.warn("[luminote] músicas importadas indisponíveis", err);
        return;
      }
      const out: LoadedSong[] = [];
      const seen = new Set<string>();
      for (const r of recs) {
        try {
          const s = await this.loadedFromRecord(r);
          if (s) {
            out.push(s);
            seen.add(r.id);
          }
        } catch (err) {
          console.warn(`[luminote] música importada "${r.id}" ignorada`, err);
        }
      }
      for (const [id, u] of [...this.userUrls]) {
        if (seen.has(id)) continue;
        this.userUrls.delete(id);
        for (const d of DIFFICULTIES) this.charts.delete(`${id}/${d}`);
        setTimeout(() => {
          URL.revokeObjectURL(u.audioUrl);
          if (u.coverUrl) URL.revokeObjectURL(u.coverUrl);
        }, 5000);
      }
      this.personal = out;
      this.setList();
    };
    const p = (this.userLoad ?? Promise.resolve()).then(run, run);
    this.userLoad = p;
    return p;
  }

  private async loadedFromRecord(r: UserSongRecord): Promise<LoadedSong | null> {
    const store = this.userStore!;
    const meta: SongMeta = { ...r.meta, category: "personal", license: { ...PERSONAL_LICENSE } };
    if (!isPlayableLicense(meta)) return null;
    meta.charts = [...meta.charts].sort((a, b) => difficultyOrder(a.difficulty) - difficultyOrder(b.difficulty));
    const stamp = `${r.createdAt}:${r.audioBytes}:${r.coverBytes}`;
    let urls = this.userUrls.get(r.id);
    if (urls && urls.updatedAt !== r.updatedAt) {
      // charts / timing changed (regenerate, rename): forget parsed charts
      for (const d of DIFFICULTIES) this.charts.delete(`${r.id}/${d}`);
      urls.updatedAt = r.updatedAt;
    }
    if (!urls || urls.stamp !== stamp) {
      const audio = await store.audio(r.id);
      if (!audio) {
        console.warn(`[luminote] música importada "${r.id}" sem áudio; ignorada`);
        return null;
      }
      const cover = await store.cover(r.id);
      if (urls) {
        URL.revokeObjectURL(urls.audioUrl);
        if (urls.coverUrl) URL.revokeObjectURL(urls.coverUrl);
      }
      urls = { stamp, updatedAt: r.updatedAt, audioUrl: URL.createObjectURL(audio), coverUrl: cover ? URL.createObjectURL(cover) : "" };
      this.userUrls.set(r.id, urls);
      for (const d of DIFFICULTIES) this.charts.delete(`${r.id}/${d}`);
    }
    return { meta, baseUrl: `notex-user:${r.id}/`, coverUrl: urls.coverUrl, audioUrl: urls.audioUrl };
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
          if (!isPlayableLicense(meta)) {
            this.issues.push({ songId: meta.id, reason: "licença não verificada" });
            console.warn(`[luminote] "${meta.id}" ignorada: licença não verificada (license.verified !== true)`);
            return null;
          }
          if (isPersonalMeta(meta)) {
            // "personal" only exists on the device (IndexedDB), never in the shipped catalog
            this.issues.push({ songId: meta.id, reason: "categoria personal não pode vir do catálogo" });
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
    this.official = loaded.filter((s): s is LoadedSong => s !== null);
    this.pack = await this.loadPack(new Set(this.official.map((s) => s.meta.id)));
    this.setList();
    await this.refreshUserSongs();

    // Pre-parse every official chart (small JSON files) so the library can show computed
    // difficulty stars and the play screen starts without a fetch. Pack songs carry their
    // stars in song.json (full-length charts are parsed on demand).
    await Promise.all(
      this.list.filter((song) => !isPersonalMeta(song.meta)).flatMap((song) =>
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

  /**
   * Optional personal pack (songs-personal/index.json). No folder / no index / bad
   * index → no songs, silently; a broken song is skipped and noted in `issues`.
   */
  private async loadPack(taken: ReadonlySet<string>): Promise<LoadedSong[]> {
    let raw: unknown;
    try {
      raw = await fetchRetry(new URL("index.json", this.packBase).href);
    } catch (err) {
      // a network hiccup (not "no pack": 404 / SPA HTML) must not hide the pack for the whole session
      if (isTransient(err) && this.packRetry < 3) this.schedulePackRetry(taken);
      return [];
    }
    if (!isObject(raw) || raw.format !== "luminote-catalog" || !Array.isArray(raw.songs)) return [];
    const folders = raw.songs.filter((f): f is string => typeof f === "string");
    const loaded = await Promise.all(
      folders.map(async (folder): Promise<LoadedSong | null> => {
        try {
          const baseUrl = new URL(`${encodeURIComponent(folder)}/`, this.packBase).href;
          const raw = checkMeta(await fetchRetry(new URL("song.json", baseUrl).href), folder);
          if (taken.has(raw.id)) throw new Error(`id "${raw.id}" já existe no catálogo`);
          const meta: SongMeta = { ...raw, category: "personal", license: { ...PERSONAL_LICENSE } };
          meta.charts = [...meta.charts].sort((a, b) => difficultyOrder(a.difficulty) - difficultyOrder(b.difficulty));
          return { meta, baseUrl, coverUrl: new URL(meta.cover, baseUrl).href, audioUrl: new URL(meta.audio, baseUrl).href };
        } catch (err) {
          this.issues.push({ songId: `songs-personal/${folder}`, reason: String(err) });
          console.warn(`[luminote] música do pacote pessoal "${folder}" ignorada`, err);
          return null;
        }
      }),
    );
    const seen = new Set<string>();
    return loaded.filter((s): s is LoadedSong => s !== null && !seen.has(s.meta.id) && !!seen.add(s.meta.id));
  }

  /** Retries the personal pack later (after a transient error) and publishes the songs it brings. */
  private schedulePackRetry(taken: ReadonlySet<string>): void {
    const n = ++this.packRetry;
    setTimeout(() => {
      void this.loadPack(taken).then((pack) => {
        if (!pack.length || this.pack.length) return;
        this.pack = pack;
        this.setList(); // publishes the change once the first load finished
      });
    }, 1500 * n);
  }

  private async fetchChart(song: LoadedSong, difficulty: Difficulty): Promise<ParsedChart> {
    const ref = song.meta.charts.find((c) => c.difficulty === difficulty);
    if (!ref) throw new Error(`"${song.meta.id}" não tem a dificuldade ${difficulty}`);
    // imported songs live in IndexedDB; official songs and the personal pack are files
    const def = song.baseUrl.startsWith("notex-user:")
      ? await this.userStore?.chart(song.meta.id, difficulty)
      : ((await fetchJson(new URL(ref.file, song.baseUrl).href)) as ChartFile);
    if (!def) throw new Error(`chart ${difficulty} de "${song.meta.id}" não encontrado no aparelho`);
    if (!isObject(def) || def.format !== "luminote-chart") throw new Error(`chart inválido: ${ref.file}`);
    const chart = core.parseChart(def);
    const stars = rate(chart);
    if (stars !== undefined) ref.stars = stars;
    if (!ref.noteCount) ref.noteCount = chart.notes.length;
    return chart;
  }
}
