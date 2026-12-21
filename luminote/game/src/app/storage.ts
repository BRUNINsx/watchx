/**
 * RecordsStore (Agent 4): personal bests per song × difficulty, recent-play
 * history and favourites, persisted locally.
 *
 * Corruption safety:
 *  - Every successful save first copies the previous good payload to a backup key.
 *  - On load, an unreadable/invalid main payload falls back to the backup, and the
 *    broken text is parked under a "corrupt" key for diagnosis instead of being lost.
 *  - Every entry is validated individually: one bad record never wipes the rest.
 * Autoplay results are never recorded (guarded here even though the play screen
 * already avoids submitting them).
 */

import type { RecordsStore } from "@/contracts";
import { DIFFICULTIES, JUDGEMENTS, RANKS } from "@/core/types";
import type { Difficulty, JudgementCounts, LaneCount, PlayResult, Rank, RecordEntry } from "@/core/types";
import { isObject, kvGet, kvRemove, kvSet, safeParse } from "./kv";

export const RECORDS_KEY = "luminote.records.v1";
export const RECORDS_BACKUP_KEY = "luminote.records.v1.bak";
export const RECORDS_CORRUPT_KEY = "luminote.records.corrupt";
export const RECORDS_SCHEMA = 1;
export const HISTORY_CAP = 200;

interface RecordsPayload {
  schema: number;
  savedAt: number;
  records: Record<string, RecordEntry>;
  history: PlayResult[];
  favorites: string[];
}

const recordKey = (songId: string, difficulty: Difficulty): string => `${songId}::${difficulty}`;

// ---------------------------------------------------------------------------
// Validation
// ---------------------------------------------------------------------------

const fin = (v: unknown, def = 0): number => (typeof v === "number" && Number.isFinite(v) ? v : def);
/** NaN survives JSON as null; restore it for fields documented as "NaN when …". */
const finOrNaN = (v: unknown): number => (typeof v === "number" && Number.isFinite(v) ? v : Number.NaN);
const isDifficulty = (v: unknown): v is Difficulty => DIFFICULTIES.includes(v as Difficulty);
const isRank = (v: unknown): v is Rank => RANKS.includes(v as Rank);
const rankIndex = (r: Rank): number => RANKS.indexOf(r);

function validCounts(v: unknown): JudgementCounts | null {
  if (!isObject(v)) return null;
  const out = {} as JudgementCounts;
  for (const j of JUDGEMENTS) out[j] = Math.max(0, Math.round(fin(v[j])));
  return out;
}

function validRecord(v: unknown): RecordEntry | null {
  if (!isObject(v) || typeof v.songId !== "string" || !isDifficulty(v.difficulty) || !isRank(v.bestRank)) return null;
  return {
    songId: v.songId,
    difficulty: v.difficulty,
    bestScore: Math.max(0, Math.min(1_000_000, Math.round(fin(v.bestScore)))),
    bestAccuracy: Math.max(0, Math.min(100, fin(v.bestAccuracy))),
    bestRank: v.bestRank,
    bestMaxCombo: Math.max(0, Math.round(fin(v.bestMaxCombo))),
    bestStars: Math.max(0, Math.min(5, Math.round(fin(v.bestStars)))),
    fullCombo: v.fullCombo === true,
    allPerfect: v.allPerfect === true,
    plays: Math.max(0, Math.round(fin(v.plays))),
    lastPlayedAt: fin(v.lastPlayedAt),
  };
}

export function validPlayResult(v: unknown): PlayResult | null {
  if (!isObject(v) || typeof v.songId !== "string" || !isDifficulty(v.difficulty) || !isRank(v.rank)) return null;
  const counts = validCounts(v.counts);
  if (!counts) return null;
  const lanes: LaneCount = v.lanes === 6 ? 6 : 4;
  return {
    songId: v.songId,
    difficulty: v.difficulty,
    lanes,
    score: Math.max(0, Math.min(1_000_000, Math.round(fin(v.score)))),
    accuracy: Math.max(0, Math.min(100, fin(v.accuracy))),
    maxCombo: Math.max(0, Math.round(fin(v.maxCombo))),
    counts,
    total: Math.max(0, Math.round(fin(v.total))),
    rank: v.rank,
    stars: Math.max(0, Math.min(5, Math.round(fin(v.stars)))),
    fullCombo: v.fullCombo === true,
    allPerfect: v.allPerfect === true,
    meanOffsetMs: finOrNaN(v.meanOffsetMs),
    hitErrorStdMs: finOrNaN(v.hitErrorStdMs),
    playedAt: fin(v.playedAt, Date.now()),
    autoplay: v.autoplay === true,
    speed: fin(v.speed, 0),
  };
}

function parsePayload(text: string | null): RecordsPayload | null {
  const raw = safeParse(text);
  if (!isObject(raw) || typeof raw.schema !== "number" || raw.schema > RECORDS_SCHEMA) return null;
  const records: Record<string, RecordEntry> = {};
  if (isObject(raw.records)) {
    for (const v of Object.values(raw.records)) {
      const r = validRecord(v);
      if (r) records[recordKey(r.songId, r.difficulty)] = r;
    }
  }
  const history: PlayResult[] = [];
  if (Array.isArray(raw.history)) {
    for (const h of raw.history) {
      const r = validPlayResult(h);
      if (r) history.push(r);
      if (history.length >= HISTORY_CAP) break;
    }
  }
  const favorites = Array.isArray(raw.favorites) ? raw.favorites.filter((f): f is string => typeof f === "string") : [];
  return { schema: RECORDS_SCHEMA, savedAt: fin(raw.savedAt), records, history, favorites };
}

function emptyPayload(): RecordsPayload {
  return { schema: RECORDS_SCHEMA, savedAt: 0, records: {}, history: [], favorites: [] };
}

// ---------------------------------------------------------------------------
// Store
// ---------------------------------------------------------------------------

export class LocalRecordsStore implements RecordsStore {
  private data: RecordsPayload;
  /** Where the data came from on startup (diagnostics/tests). */
  readonly loadedFrom: "main" | "backup" | "empty";

  constructor() {
    const mainText = kvGet(RECORDS_KEY);
    const main = parsePayload(mainText);
    if (main) {
      this.data = main;
      this.loadedFrom = "main";
      return;
    }
    if (mainText) {
      console.warn("[luminote] recordes corrompidos; tentando a cópia de segurança");
      kvSet(RECORDS_CORRUPT_KEY, mainText);
    }
    const backup = parsePayload(kvGet(RECORDS_BACKUP_KEY));
    if (backup) {
      this.data = backup;
      this.loadedFrom = "backup";
      this.persist();
    } else {
      this.data = emptyPayload();
      this.loadedFrom = "empty";
    }
  }

  get(songId: string, difficulty: Difficulty): RecordEntry | undefined {
    const r = this.data.records[recordKey(songId, difficulty)];
    return r ? { ...r } : undefined;
  }

  all(): RecordEntry[] {
    return Object.values(this.data.records)
      .map((r) => ({ ...r }))
      .sort((a, b) => b.lastPlayedAt - a.lastPlayedAt);
  }

  submit(result: PlayResult): { previous?: RecordEntry; current: RecordEntry; newBest: boolean } {
    const previous = this.get(result.songId, result.difficulty);
    const fromResult: RecordEntry = {
      songId: result.songId,
      difficulty: result.difficulty,
      bestScore: result.score,
      bestAccuracy: result.accuracy,
      bestRank: result.rank,
      bestMaxCombo: result.maxCombo,
      bestStars: result.stars,
      fullCombo: result.fullCombo,
      allPerfect: result.allPerfect,
      plays: 1,
      lastPlayedAt: result.playedAt,
    };

    // Guard: autoplay never touches records or history.
    if (result.autoplay) return { previous, current: previous ?? fromResult, newBest: false };

    const valid = validPlayResult(result);
    if (!valid) {
      console.warn("[luminote] resultado inválido ignorado", result);
      return { previous, current: previous ?? fromResult, newBest: false };
    }

    const current: RecordEntry = previous
      ? {
          songId: previous.songId,
          difficulty: previous.difficulty,
          bestScore: Math.max(previous.bestScore, valid.score),
          bestAccuracy: Math.max(previous.bestAccuracy, valid.accuracy),
          bestRank: rankIndex(valid.rank) > rankIndex(previous.bestRank) ? valid.rank : previous.bestRank,
          bestMaxCombo: Math.max(previous.bestMaxCombo, valid.maxCombo),
          bestStars: Math.max(previous.bestStars, valid.stars),
          fullCombo: previous.fullCombo || valid.fullCombo,
          allPerfect: previous.allPerfect || valid.allPerfect,
          plays: previous.plays + 1,
          lastPlayedAt: valid.playedAt,
        }
      : fromResult;
    const newBest = !previous || valid.score > previous.bestScore;

    this.data.records[recordKey(current.songId, current.difficulty)] = current;
    this.data.history.unshift(valid);
    if (this.data.history.length > HISTORY_CAP) this.data.history.length = HISTORY_CAP;
    this.persist();
    return { previous, current: { ...current }, newBest };
  }

  history(limit = HISTORY_CAP): PlayResult[] {
    return this.data.history.slice(0, Math.max(0, limit)).map((r) => ({ ...r, counts: { ...r.counts } }));
  }

  favorites(): Set<string> {
    return new Set(this.data.favorites);
  }

  toggleFavorite(songId: string): boolean {
    const i = this.data.favorites.indexOf(songId);
    if (i >= 0) this.data.favorites.splice(i, 1);
    else this.data.favorites.push(songId);
    this.persist();
    return i < 0;
  }

  // --- extras (not in the contract) -------------------------------------

  /** Full backup as JSON text (for export via platform.saveFile). */
  exportJson(): string {
    return JSON.stringify(this.data);
  }

  /** Replace everything with an exported backup. Returns false if the text is invalid. */
  importJson(text: string): boolean {
    const parsed = parsePayload(text);
    if (!parsed) return false;
    this.data = parsed;
    this.persist();
    return true;
  }

  /** Erase records, history and favourites (the previous state stays in the backup key). */
  clearAll(): void {
    this.data = emptyPayload();
    this.persist();
  }

  private persist(): void {
    this.data.savedAt = Date.now();
    const text = JSON.stringify(this.data);
    const prev = kvGet(RECORDS_KEY);
    if (prev && prev !== text && parsePayload(prev)) kvSet(RECORDS_BACKUP_KEY, prev);
    if (!kvSet(RECORDS_KEY, text)) {
      // Quota: trim history (the least valuable data) and retry once.
      this.data.history.length = Math.min(this.data.history.length, 50);
      kvRemove(RECORDS_BACKUP_KEY);
      kvSet(RECORDS_KEY, JSON.stringify(this.data));
    }
  }
}
