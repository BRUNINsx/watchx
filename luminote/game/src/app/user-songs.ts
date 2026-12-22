/**
 * "Minhas músicas" (Import agent): songs the player imports from files they own.
 *
 * Storage: IndexedDB database "notex-user-songs" (survives app restarts, stays
 * on this device, never exported):
 *   songs  → UserSongRecord (SongMeta with category "personal", the analysis
 *            used by the auto-chart, file info, chart options)
 *   blobs  → the ORIGINAL compressed audio file and the cover image, keyed
 *            "<id>:audio" / "<id>:cover" (never decoded PCM — keeps storage and
 *            memory low; the game decodes on play like any song)
 *   charts → ChartFile per "<id>:<difficulty>"
 *
 * Also pure helpers (tested in Node): tag readers for ID3v2 (MP3), FLAC Vorbis
 * comments/picture and MP4/M4A ilst atoms, filename → title/artist, song ids.
 */

import type { ChartFile, Difficulty, Genre, LicenseInfo, SongMeta } from "../core/types";

// ===========================================================================
// Constants / types
// ===========================================================================

export const USER_SONG_PREFIX = "minha-";
export const PERSONAL_LICENSE: Readonly<LicenseInfo> = Object.freeze({
  type: "personal",
  verified: true,
  holder: "Arquivo pessoal do usuário",
  terms: "Uso pessoal neste aparelho; não é exportado nem redistribuído.",
});
/** Accepted extensions (the picker also asks for audio/*). */
export const AUDIO_EXTENSIONS = ["mp3", "m4a", "aac", "ogg", "oga", "opus", "wav", "flac", "weba", "webm", "mp4"] as const;
export const AUDIO_ACCEPT = `audio/*,${AUDIO_EXTENSIONS.map((e) => `.${e}`).join(",")}`;
/** Largest file we accept (a long FLAC is ~60 MB; beyond that decoding on a phone gets risky). */
export const MAX_AUDIO_BYTES = 80 * 1024 * 1024;
export const MAX_DURATION_MS = 15 * 60 * 1000;

export interface UserSongRecord {
  id: string;
  meta: SongMeta;
  /** autochart Analysis (plain JSON). */
  analysis: unknown;
  fileName: string;
  mime: string;
  audioBytes: number;
  coverBytes: number;
  createdAt: number;
  updatedAt: number;
  options: { lanesExpert: 4 | 6; lanesMaster: 4 | 6 };
  /** BPM/offset detected before any manual adjustment. */
  detected: { bpm: number; offsetMs: number };
}

export class UserSongError extends Error {
  constructor(
    message: string,
    readonly code: "quota" | "unsupported" | "not-found" | "io" = "io",
  ) {
    super(message);
    this.name = "UserSongError";
  }
}

export function isPersonalMeta(meta: Pick<SongMeta, "category"> | undefined): boolean {
  return (meta?.category as string | undefined) === "personal";
}

// ===========================================================================
// Pure helpers: names, ids
// ===========================================================================

/** "03 - Artista - Título (Official).mp3" → { title, artist }. */
export function parseFileName(name: string): { title: string; artist: string } {
  let base = name.replace(/\\/g, "/").split("/").pop() ?? name;
  base = base.replace(/\.[a-z0-9]{1,5}$/i, "");
  base = base.replace(/_/g, " ").replace(/\s+/g, " ").trim();
  base = base.replace(/^\d{1,3}\s*[-.)]\s*/, "").replace(/^\d{1,3}\s+(?=\D)/, "");
  const parts = base.split(/\s+[-–—]\s+/);
  if (parts.length >= 2) {
    const artist = parts[0]!.trim();
    const title = parts.slice(1).join(" - ").trim();
    if (artist && title) return { title, artist };
  }
  return { title: base || "Minha música", artist: "" };
}

export function slugify(s: string): string {
  return s
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "")
    .slice(0, 40)
    .replace(/-+$/g, "");
}

/** Unique song id "minha-<slug>[-n]" (matches song.json id rules). */
export function makeSongId(title: string, taken: ReadonlySet<string>): string {
  const base = `${USER_SONG_PREFIX}${slugify(title) || "musica"}`;
  if (!taken.has(base)) return base;
  for (let n = 2; ; n++) {
    const id = `${base}-${n}`;
    if (!taken.has(id)) return id;
  }
}

export function isAudioFileName(name: string): boolean {
  const ext = /\.([a-z0-9]+)$/i.exec(name)?.[1]?.toLowerCase();
  return !!ext && (AUDIO_EXTENSIONS as readonly string[]).includes(ext);
}

/** Map a few common genre tag words to the game's genres. */
export function guessGenre(tag: string | undefined): Genre | undefined {
  if (!tag) return undefined;
  const t = tag.toLowerCase();
  if (/anime|opening|\bop\b/.test(t)) return "anime-op";
  if (/ending|\bed\b/.test(t)) return "anime-ed";
  if (/vocaloid|miku/.test(t)) return "vocaloid";
  if (/j-?pop|j-?rock|japan/.test(t)) return "jpop";
  if (/mpb|sertanejo|funk|pagode|forr[oó]|brasil/.test(t)) return "pop-br";
  if (/edm|dubstep|house|trance|drum.?(and|&|n).?bass|dnb/.test(t)) return "edm";
  if (/electro|techno|synth|chiptune|game|soundtrack|vgm/.test(t)) return "electronic";
  if (/rock|metal|punk/.test(t)) return "rock";
  if (/classical|orchestr|cl[aá]ssic|score/.test(t)) return "orchestral";
  if (/instrumental|piano|lo-?fi|jazz|ambient/.test(t)) return "instrumental";
  if (/pop/.test(t)) return "pop";
  return undefined;
}

// ===========================================================================
// Pure helpers: tag readers
// ===========================================================================

export interface AudioTags {
  title?: string;
  artist?: string;
  genre?: string;
  picture?: { mime: string; data: Uint8Array };
}

function decodeText(bytes: Uint8Array, enc: number): string {
  try {
    if (enc === 1) {
      // UTF-16 with BOM
      if (bytes[0] === 0xfe && bytes[1] === 0xff) return new TextDecoder("utf-16be").decode(bytes.subarray(2));
      if (bytes[0] === 0xff && bytes[1] === 0xfe) return new TextDecoder("utf-16le").decode(bytes.subarray(2));
      return new TextDecoder("utf-16le").decode(bytes);
    }
    if (enc === 2) return new TextDecoder("utf-16be").decode(bytes);
    if (enc === 3) return new TextDecoder("utf-8").decode(bytes);
    let s = "";
    for (const b of bytes) s += String.fromCharCode(b);
    return s;
  } catch {
    return "";
  }
}

const clean = (s: string | undefined): string | undefined => {
  const v = s?.replace(/\0+/g, " ").replace(/\s+/g, " ").trim();
  return v ? v.slice(0, 120) : undefined;
};

/** Index of the text terminator for an ID3 encoding (1 or 2 zero bytes). */
function findTerm(b: Uint8Array, from: number, enc: number): number {
  if (enc === 1 || enc === 2) {
    for (let i = from; i + 1 < b.length; i += 2) if (b[i] === 0 && b[i + 1] === 0) return i;
    return b.length;
  }
  const i = b.indexOf(0, from);
  return i < 0 ? b.length : i;
}

function unsync(b: Uint8Array): Uint8Array {
  // typed output (never longer than the input): a JS number[] for a tag that claims
  // the whole 80 MB file would need ~10× that in memory
  const out = new Uint8Array(b.length);
  let n = 0;
  for (let i = 0; i < b.length; i++) {
    out[n++] = b[i]!;
    if (b[i] === 0xff && b[i + 1] === 0x00) i++;
  }
  return out.subarray(0, n);
}

const synchsafe = (b: Uint8Array, o: number): number => ((b[o]! & 0x7f) << 21) | ((b[o + 1]! & 0x7f) << 14) | ((b[o + 2]! & 0x7f) << 7) | (b[o + 3]! & 0x7f);
const be32 = (b: Uint8Array, o: number): number => ((b[o]! << 24) >>> 0) + (b[o + 1]! << 16) + (b[o + 2]! << 8) + b[o + 3]!;
const le32 = (b: Uint8Array, o: number): number => b[o]! + (b[o + 1]! << 8) + (b[o + 2]! << 16) + ((b[o + 3]! << 24) >>> 0);

/** ID3v2.2/2.3/2.4 (MP3, some AAC). */
export function readId3(bytes: Uint8Array): AudioTags | null {
  if (bytes.length < 10 || bytes[0] !== 0x49 || bytes[1] !== 0x44 || bytes[2] !== 0x33) return null;
  const ver = bytes[3]!;
  if (ver < 2 || ver > 4) return null;
  const flags = bytes[5]!;
  const size = synchsafe(bytes, 6);
  let tag = bytes.subarray(10, Math.min(bytes.length, 10 + size));
  if (flags & 0x80 && ver < 4) tag = unsync(tag);
  let p = 0;
  if (flags & 0x40 && ver >= 3) p = ver === 4 ? synchsafe(tag, 0) : be32(tag, 0) + 4;
  const out: AudioTags = {};
  const idLen = ver === 2 ? 3 : 4;
  const hdr = ver === 2 ? 6 : 10;
  while (p + hdr <= tag.length) {
    const id = String.fromCharCode(...tag.subarray(p, p + idLen));
    if (!/^[A-Z0-9]{3,4}$/.test(id)) break;
    const fsize = ver === 2 ? (tag[p + 3]! << 16) | (tag[p + 4]! << 8) | tag[p + 5]! : ver === 4 ? synchsafe(tag, p + 4) : be32(tag, p + 4);
    const fflags = ver === 2 ? 0 : tag[p + 9]!;
    let data = tag.subarray(p + hdr, Math.min(tag.length, p + hdr + fsize));
    p += hdr + fsize;
    if (fsize <= 0) continue;
    if (ver === 4 && fflags & 0x02) data = unsync(data);
    if (ver === 4 && fflags & 0x01) data = data.subarray(4); // data length indicator
    if (ver >= 3 && fflags & 0x0c) continue; // compressed / encrypted: skip
    const enc = data[0]!;
    if (id === "TIT2" || id === "TT2") out.title ??= clean(decodeText(data.subarray(1), enc));
    else if (id === "TPE1" || id === "TP1") out.artist ??= clean(decodeText(data.subarray(1), enc));
    else if (id === "TCON" || id === "TCO") out.genre ??= clean(decodeText(data.subarray(1), enc)?.replace(/^\(\d+\)/, ""));
    else if ((id === "APIC" || id === "PIC") && !out.picture) {
      let q = 1;
      let mime: string;
      if (id === "PIC") {
        const fmt = String.fromCharCode(...data.subarray(1, 4)).toLowerCase();
        mime = fmt === "png" ? "image/png" : "image/jpeg";
        q = 4;
      } else {
        const e = data.indexOf(0, 1);
        if (e < 0) continue;
        mime = decodeText(data.subarray(1, e), 0).toLowerCase() || "image/jpeg";
        if (!mime.includes("/")) mime = mime === "png" ? "image/png" : "image/jpeg";
        q = e + 1;
      }
      q += 1; // picture type
      const t = findTerm(data, q, enc);
      q = t + (enc === 1 || enc === 2 ? 2 : 1);
      if (q < data.length) out.picture = { mime, data: data.slice(q) };
    }
  }
  return out;
}

/** FLAC metadata blocks: VORBIS_COMMENT and PICTURE. */
export function readFlac(bytes: Uint8Array): AudioTags | null {
  if (bytes.length < 8 || String.fromCharCode(...bytes.subarray(0, 4)) !== "fLaC") return null;
  const out: AudioTags = {};
  let p = 4;
  for (let guard = 0; guard < 64 && p + 4 <= bytes.length; guard++) {
    const h = bytes[p]!;
    const type = h & 0x7f;
    const len = (bytes[p + 1]! << 16) | (bytes[p + 2]! << 8) | bytes[p + 3]!;
    const b = bytes.subarray(p + 4, Math.min(bytes.length, p + 4 + len));
    if (type === 4) Object.assign(out, vorbisComments(b, out));
    else if (type === 6 && !out.picture && b.length > 32) {
      let q = 4;
      const ml = be32(b, q);
      const mime = decodeText(b.subarray(q + 4, q + 4 + ml), 0) || "image/jpeg";
      q += 4 + ml;
      q += 4 + be32(b, q); // description
      q += 16; // width, height, depth, colours
      const dl = be32(b, q);
      q += 4;
      if (dl > 0 && q + dl <= b.length) out.picture = { mime, data: b.slice(q, q + dl) };
    }
    p += 4 + len;
    if (h & 0x80) break;
  }
  return out;
}

function vorbisComments(b: Uint8Array, prev: AudioTags): AudioTags {
  const out: AudioTags = {};
  if (b.length < 8) return out;
  let q = 4 + le32(b, 0);
  const n = le32(b, q);
  q += 4;
  const utf8 = new TextDecoder("utf-8");
  for (let i = 0; i < n && q + 4 <= b.length; i++) {
    const l = le32(b, q);
    const s = utf8.decode(b.subarray(q + 4, q + 4 + l));
    q += 4 + l;
    const eq = s.indexOf("=");
    if (eq < 0) continue;
    const k = s.slice(0, eq).toUpperCase();
    const v = clean(s.slice(eq + 1));
    if (k === "TITLE" && !prev.title) out.title ??= v;
    else if (k === "ARTIST" && !prev.artist) out.artist ??= v;
    else if (k === "GENRE" && !prev.genre) out.genre ??= v;
  }
  return out;
}

/** MP4/M4A: moov › udta › meta › ilst (©nam, ©ART, ©gen, covr). */
export function readMp4(bytes: Uint8Array): AudioTags | null {
  if (bytes.length < 12 || String.fromCharCode(...bytes.subarray(4, 8)) !== "ftyp") return null;
  const out: AudioTags = {};
  const walk = (start: number, end: number, path: string[]): void => {
    let p = start;
    while (p + 8 <= end) {
      let size = be32(bytes, p);
      const type = String.fromCharCode(...bytes.subarray(p + 4, p + 8));
      let hdr = 8;
      if (size === 1 && p + 16 <= end) {
        size = be32(bytes, p + 12) + be32(bytes, p + 8) * 2 ** 32;
        hdr = 16;
      } else if (size === 0) size = end - p;
      if (size < hdr || p + size > end) return;
      const body = p + hdr;
      const stop = p + size;
      if (type === "moov" || type === "udta" || type === "ilst") walk(body, stop, [...path, type]);
      else if (type === "meta") walk(body + 4, stop, [...path, type]);
      else if (path[path.length - 1] === "ilst") {
        // item → "data" atom: size, "data", type(4), locale(4), payload
        const d = body;
        if (d + 16 <= stop && String.fromCharCode(...bytes.subarray(d + 4, d + 8)) === "data") {
          const dsize = be32(bytes, d);
          const kind = be32(bytes, d + 8) & 0xffffff;
          const payload = bytes.subarray(d + 16, Math.min(stop, d + dsize));
          const txt = (): string | undefined => clean(new TextDecoder("utf-8").decode(payload));
          if (type === "\u00a9nam") out.title ??= txt();
          else if (type === "\u00a9ART" || type === "aART") out.artist ??= txt();
          else if (type === "\u00a9gen") out.genre ??= txt();
          else if (type === "covr" && !out.picture && payload.length > 0) out.picture = { mime: kind === 14 ? "image/png" : "image/jpeg", data: payload.slice() };
        }
      }
      p = stop;
    }
  };
  walk(0, bytes.length, []);
  return out;
}

/** Best-effort tags from the start/whole of an audio file; never throws. */
export function readTags(bytes: Uint8Array): AudioTags {
  try {
    return readId3(bytes) ?? readFlac(bytes) ?? readMp4(bytes) ?? {};
  } catch (err) {
    console.warn("[import] tags ilegíveis", err);
    return {};
  }
}

// ===========================================================================
// IndexedDB store
// ===========================================================================

const DB_NAME = "notex-user-songs";
const DB_VERSION = 1;

function req<T>(r: IDBRequest<T>): Promise<T> {
  return new Promise((resolve, reject) => {
    r.onsuccess = () => resolve(r.result);
    r.onerror = () => reject(r.error);
  });
}

function done(tx: IDBTransaction): Promise<void> {
  return new Promise((resolve, reject) => {
    tx.oncomplete = () => resolve();
    tx.onabort = () => reject(tx.error ?? new Error("transação abortada"));
    tx.onerror = () => reject(tx.error ?? new Error("erro no IndexedDB"));
  });
}

function friendly(err: unknown): UserSongError {
  if (err instanceof UserSongError) return err;
  const name = (err as { name?: string } | null)?.name ?? "";
  if (name === "QuotaExceededError" || /quota/i.test(String(err))) {
    return new UserSongError("Sem espaço para guardar a música neste aparelho. Apague algumas músicas importadas ou libere espaço e tente de novo.", "quota");
  }
  return new UserSongError(`Não foi possível acessar o armazenamento local (${name || String(err)}).`, "io");
}

export interface StorageUse {
  /** bytes used by imported songs (audio + covers) */
  songsBytes: number;
  usage?: number;
  quota?: number;
}

export interface SaveInput {
  record: Omit<UserSongRecord, "createdAt" | "updatedAt" | "audioBytes" | "coverBytes">;
  audio: Blob;
  cover: Blob | null;
  charts: ChartFile[];
}

export class UserSongStore {
  private dbp: Promise<IDBDatabase> | null = null;
  private listeners = new Set<() => void>();

  static available(): boolean {
    return typeof indexedDB !== "undefined";
  }

  /** Subscribe to changes (save/delete/rename). */
  onChange(fn: () => void): () => void {
    this.listeners.add(fn);
    return () => this.listeners.delete(fn);
  }

  private emit(): void {
    for (const f of this.listeners) {
      try {
        f();
      } catch (err) {
        console.error("[import] listener", err);
      }
    }
  }

  private db(): Promise<IDBDatabase> {
    if (!UserSongStore.available()) return Promise.reject(new UserSongError("Este navegador não permite guardar músicas (IndexedDB indisponível).", "unsupported"));
    if (!this.dbp) {
      this.dbp = new Promise<IDBDatabase>((resolve, reject) => {
        const r = indexedDB.open(DB_NAME, DB_VERSION);
        r.onupgradeneeded = () => {
          const db = r.result;
          if (!db.objectStoreNames.contains("songs")) db.createObjectStore("songs", { keyPath: "id" });
          if (!db.objectStoreNames.contains("blobs")) db.createObjectStore("blobs");
          if (!db.objectStoreNames.contains("charts")) db.createObjectStore("charts");
        };
        r.onsuccess = () => {
          const db = r.result;
          db.onversionchange = () => db.close();
          resolve(db);
        };
        r.onerror = () => reject(friendly(r.error));
        r.onblocked = () => reject(new UserSongError("O armazenamento está ocupado por outra aba do jogo.", "io"));
      }).catch((err: unknown) => {
        this.dbp = null;
        throw friendly(err);
      });
    }
    return this.dbp;
  }

  async list(): Promise<UserSongRecord[]> {
    const db = await this.db();
    const all = await req(db.transaction("songs").objectStore("songs").getAll() as IDBRequest<UserSongRecord[]>);
    return all.sort((a, b) => b.createdAt - a.createdAt || a.id.localeCompare(b.id));
  }

  async get(id: string): Promise<UserSongRecord | undefined> {
    const db = await this.db();
    return (await req(db.transaction("songs").objectStore("songs").get(id))) as UserSongRecord | undefined;
  }

  async ids(): Promise<Set<string>> {
    const db = await this.db();
    const keys = await req(db.transaction("songs").objectStore("songs").getAllKeys());
    return new Set(keys.map(String));
  }

  async audio(id: string): Promise<Blob | undefined> {
    const db = await this.db();
    return (await req(db.transaction("blobs").objectStore("blobs").get(`${id}:audio`))) as Blob | undefined;
  }

  async cover(id: string): Promise<Blob | undefined> {
    const db = await this.db();
    return (await req(db.transaction("blobs").objectStore("blobs").get(`${id}:cover`))) as Blob | undefined;
  }

  async chart(id: string, difficulty: Difficulty): Promise<ChartFile | undefined> {
    const db = await this.db();
    return (await req(db.transaction("charts").objectStore("charts").get(`${id}:${difficulty}`))) as ChartFile | undefined;
  }

  /** Throws a clear quota error when `bytes` will not fit. */
  async ensureSpace(bytes: number): Promise<void> {
    const est = await navigator.storage?.estimate?.().catch(() => undefined);
    if (est?.quota !== undefined && est.usage !== undefined && est.usage + bytes * 1.1 + 2e6 > est.quota) {
      const free = Math.max(0, est.quota - est.usage);
      throw new UserSongError(
        `Espaço insuficiente: a música tem ${mb(bytes)} e restam ${mb(free)} para o jogo. Apague músicas importadas ou libere espaço no aparelho.`,
        "quota",
      );
    }
  }

  async usage(): Promise<StorageUse> {
    let songsBytes = 0;
    try {
      for (const r of await this.list()) songsBytes += r.audioBytes + r.coverBytes;
    } catch {
      /* ignore */
    }
    const est = await navigator.storage?.estimate?.().catch(() => undefined);
    return { songsBytes, usage: est?.usage, quota: est?.quota };
  }

  async save(input: SaveInput): Promise<UserSongRecord> {
    const bytes = input.audio.size + (input.cover?.size ?? 0);
    await this.ensureSpace(bytes);
    // ask once for persistent storage so the browser does not evict the songs
    void navigator.storage?.persist?.().catch(() => false);
    const db = await this.db();
    const now = Date.now();
    const prev = await this.get(input.record.id);
    const rec: UserSongRecord = {
      ...input.record,
      audioBytes: input.audio.size,
      coverBytes: input.cover?.size ?? 0,
      createdAt: prev?.createdAt ?? now,
      updatedAt: now,
    };
    try {
      const tx = db.transaction(["songs", "blobs", "charts"], "readwrite");
      const blobs = tx.objectStore("blobs");
      blobs.put(input.audio, `${rec.id}:audio`);
      if (input.cover) blobs.put(input.cover, `${rec.id}:cover`);
      else blobs.delete(`${rec.id}:cover`);
      this.putCharts(tx, rec.id, input.charts);
      tx.objectStore("songs").put(rec);
      await done(tx);
    } catch (err) {
      throw friendly(err);
    }
    this.emit();
    return rec;
  }

  private putCharts(tx: IDBTransaction, id: string, charts: ChartFile[]): void {
    const store = tx.objectStore("charts");
    const keep = new Set(charts.map((c) => c.difficulty));
    for (const d of ["easy", "normal", "hard", "expert", "master"] as const) if (!keep.has(d)) store.delete(`${id}:${d}`);
    for (const c of charts) store.put(c, `${id}:${c.difficulty}`);
  }

  /** Replace the charts (regenerate) and the parts of the record that changed. */
  async replaceCharts(id: string, charts: ChartFile[], patch: Partial<Pick<UserSongRecord, "meta" | "options">>): Promise<UserSongRecord> {
    const db = await this.db();
    const prev = await this.get(id);
    if (!prev) throw new UserSongError("Música não encontrada.", "not-found");
    const rec: UserSongRecord = { ...prev, ...patch, updatedAt: Date.now() };
    try {
      const tx = db.transaction(["songs", "charts"], "readwrite");
      this.putCharts(tx, id, charts);
      tx.objectStore("songs").put(rec);
      await done(tx);
    } catch (err) {
      throw friendly(err);
    }
    this.emit();
    return rec;
  }

  async rename(id: string, title: string, artist: string): Promise<UserSongRecord> {
    const prev = await this.get(id);
    if (!prev) throw new UserSongError("Música não encontrada.", "not-found");
    const meta: SongMeta = { ...prev.meta, title: title.trim() || prev.meta.title, artist: artist.trim() };
    const db = await this.db();
    const rec: UserSongRecord = { ...prev, meta, updatedAt: Date.now() };
    try {
      const tx = db.transaction("songs", "readwrite");
      tx.objectStore("songs").put(rec);
      await done(tx);
    } catch (err) {
      throw friendly(err);
    }
    this.emit();
    return rec;
  }

  async delete(id: string): Promise<void> {
    const db = await this.db();
    try {
      const tx = db.transaction(["songs", "blobs", "charts"], "readwrite");
      tx.objectStore("songs").delete(id);
      tx.objectStore("blobs").delete(`${id}:audio`);
      tx.objectStore("blobs").delete(`${id}:cover`);
      for (const d of ["easy", "normal", "hard", "expert", "master"]) tx.objectStore("charts").delete(`${id}:${d}`);
      await done(tx);
    } catch (err) {
      throw friendly(err);
    }
    this.emit();
  }
}

export function mb(bytes: number): string {
  return `${(bytes / (1024 * 1024)).toFixed(bytes < 10 * 1024 * 1024 ? 1 : 0).replace(".", ",")} MB`;
}

/** The app-wide store (one IndexedDB connection). */
export const userSongs = new UserSongStore();
