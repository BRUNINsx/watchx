/**
 * Luminote — shared gameplay data types (CONTRACT FILE).
 *
 * This module is platform-agnostic: no DOM, no WebAudio, no WebGL.
 * Everything in src/core must stay that way so the same gameplay logic can
 * run on Android (WebView), a future Windows shell (Electron/Tauri) and in
 * Node unit tests.
 *
 * Changing a type here affects every module. Coordinate before editing.
 */

// ---------------------------------------------------------------------------
// Difficulties & lanes
// ---------------------------------------------------------------------------

export const DIFFICULTIES = ["easy", "normal", "hard", "expert", "master"] as const;
export type Difficulty = (typeof DIFFICULTIES)[number];

export type LaneCount = 4 | 6;

// ---------------------------------------------------------------------------
// Notes
// ---------------------------------------------------------------------------

/**
 * Gameplay note kinds.
 *  - tap   : regular note (default look: circle)
 *  - alt   : alternative tap (default look: square). Same timing rules as tap.
 *  - small : compact note used in fast streams. Same timing rules as tap.
 *  - big   : large accent note; counts double for score and fires a bigger effect.
 *  - hold  : glowing bar from `beat` to `endBeat`. Head judged on press,
 *            tail judged on release (see timing.ts). Counts as 2 judgements.
 */
export type NoteType = "tap" | "alt" | "small" | "big" | "hold";

/** Visual shapes a player (or chart) can assign to a note type. */
export type NoteShape = "circle" | "square" | "diamond" | "hexagon" | "bar";

/** A note exactly as written in a chart file (musical time, in beats). */
export interface ChartNoteDef {
  beat: number;
  lane: number; // 0-based, < lanes
  type: NoteType;
  /** Only for holds: beat where the hold ends (> beat). */
  endBeat?: number;
  /** Optional per-note visual override. Players can still override by type in settings. */
  shape?: NoteShape;
}

/** Tempo point. Charts may change BPM; the song's sync always comes from this map. */
export interface BpmPoint {
  beat: number;
  bpm: number;
}

/** Optional scroll-speed change (visual only, never affects judgement timing). */
export interface SpeedPoint {
  beat: number;
  multiplier: number;
}

/** File format: `<difficulty>.lnchart` (JSON). See docs/CHART_FORMAT.md. */
export interface ChartFile {
  format: "luminote-chart";
  version: 1;
  songId: string;
  difficulty: Difficulty;
  /** Human-facing level, 1..15. */
  level: number;
  lanes: LaneCount;
  author: string;
  /** Chart-specific scroll multiplier applied on top of the player's speed (default 1). */
  speedMultiplier?: number;
  timing: {
    /** Milliseconds from the start of the audio file to beat 0. */
    offsetMs: number;
    bpms: BpmPoint[];
  };
  speedChanges?: SpeedPoint[];
  notes: ChartNoteDef[];
}

/** A note after the chart has been resolved to absolute milliseconds. Immutable during play. */
export interface Note {
  id: number; // index in the sorted chart, stable
  lane: number;
  type: NoteType;
  shape?: NoteShape;
  /** Song time (ms, audio timeline) at which the note should be hit. */
  timeMs: number;
  /** Holds only: song time of the tail. */
  endTimeMs?: number;
  beat: number;
  endBeat?: number;
}

/** A chart ready for play: notes in ms, sorted by time then lane. */
export interface ParsedChart {
  def: ChartFile;
  notes: Note[];
  lanes: LaneCount;
  /** Number of judgement objects (taps + 2 per hold). */
  judgementCount: number;
  firstNoteMs: number;
  lastNoteMs: number;
}

// ---------------------------------------------------------------------------
// Judgements
// ---------------------------------------------------------------------------

export const JUDGEMENTS = ["perfect", "great", "good", "bad", "miss"] as const;
export type Judgement = (typeof JUDGEMENTS)[number];

/** Symmetric hit windows in ms (± around the note time). */
export interface HitWindows {
  perfect: number;
  great: number;
  good: number;
  bad: number;
}

export type JudgementCounts = Record<Judgement, number>;

// ---------------------------------------------------------------------------
// Runtime events emitted by the gameplay session (consumed by render/UI/audio)
// ---------------------------------------------------------------------------

export type GameEvent =
  | {
      kind: "judge";
      noteId: number;
      lane: number;
      noteType: NoteType;
      judgement: Judgement;
      /** hit time - note time (negative = early). NaN for misses without input. */
      deltaMs: number;
      /** true when this judgement is the tail of a hold. */
      tail: boolean;
      combo: number;
      songTimeMs: number;
    }
  | { kind: "holdStart"; noteId: number; lane: number; songTimeMs: number }
  | { kind: "holdEnd"; noteId: number; lane: number; songTimeMs: number; completed: boolean }
  | { kind: "comboBreak"; previousCombo: number; songTimeMs: number }
  | { kind: "emptyTap"; lane: number; songTimeMs: number };

// ---------------------------------------------------------------------------
// Results, ranks & records
// ---------------------------------------------------------------------------

export const RANKS = ["D", "C", "B", "A", "S", "SS", "SSS"] as const;
export type Rank = (typeof RANKS)[number];

export interface ScoreState {
  score: number; // 0..1_000_000
  accuracy: number; // 0..100 (percent), over judged objects so far
  combo: number;
  maxCombo: number;
  counts: JudgementCounts;
  judged: number; // judgement objects processed so far
  total: number; // judgement objects in the chart
}

export interface PlayResult {
  songId: string;
  difficulty: Difficulty;
  lanes: LaneCount;
  score: number;
  accuracy: number;
  maxCombo: number;
  counts: JudgementCounts;
  total: number;
  rank: Rank;
  /** 0..5 performance stars: 1 clear, 2 A, 3 S, 4 Full Combo, 5 All Perfect. */
  stars: number;
  fullCombo: boolean;
  allPerfect: boolean;
  /** Mean signed hit error in ms (negative = early). NaN when there were no hits. */
  meanOffsetMs: number;
  /** Standard deviation of hit error (unstable rate / 10, osu! style). */
  hitErrorStdMs: number;
  playedAt: number; // epoch ms
  autoplay: boolean;
  speed: number;
}

export interface RecordEntry {
  songId: string;
  difficulty: Difficulty;
  bestScore: number;
  bestAccuracy: number;
  bestRank: Rank;
  bestMaxCombo: number;
  bestStars: number;
  fullCombo: boolean;
  allPerfect: boolean;
  plays: number;
  lastPlayedAt: number;
}

// ---------------------------------------------------------------------------
// Song package metadata (song.json)
// ---------------------------------------------------------------------------

export type Genre =
  | "anime-op"
  | "anime-ed"
  | "jpop"
  | "vocaloid"
  | "pop"
  | "pop-br"
  | "rock"
  | "electronic"
  | "edm"
  | "instrumental"
  | "orchestral";

/** "personal" = imported by the player from their own files (app/user-songs.ts); never exported. */
export type CatalogCategory = "official" | "community" | "personal";

export interface LicenseInfo {
  /** e.g. "original", "CC0-1.0", "CC-BY-4.0", "CC-BY-SA-4.0", "artist-agreement", "publisher-license". Never NC/ND. See docs/LICENSING.md */
  type: string;
  holder: string;
  /** Link to the license text or agreement record. */
  url?: string;
  /** What is allowed (redistribution in-app, commercial use, modifications...). */
  terms: string;
  /** Whether a human verified the rights. Only verified songs may ship. */
  verified: boolean;
  attribution?: string;
}

export interface ChartRef {
  difficulty: Difficulty;
  level: number;
  lanes: LaneCount;
  file: string; // relative to the song folder
  noteCount: number;
  /** Computed difficulty rating (0..10+, one decimal), see core/rating.ts */
  stars?: number;
}

/** File format: `song.json` inside a song folder. See docs/CHART_FORMAT.md. */
export interface SongMeta {
  format: "luminote-song";
  version: 1;
  id: string;
  title: string;
  /** Optional native-script title, e.g. Japanese. */
  titleAlt?: string;
  artist: string;
  genre: Genre;
  category: CatalogCategory;
  bpm: number;
  /** Display string for songs with BPM changes, e.g. "120-180". */
  bpmDisplay?: string;
  /** ms from audio start to beat 0 (must match the charts' timing.offsetMs). */
  offsetMs: number;
  durationMs: number;
  audio: string; // relative file name, e.g. "audio.ogg"
  cover: string; // relative file name, e.g. "cover.webp"
  preview: { startMs: number; durationMs: number };
  /** Background scene id (see render/scenes). */
  scene: string;
  /** Accent colours used by UI and scene tinting. */
  palette: { primary: string; secondary: string; accent: string };
  license: LicenseInfo;
  charts: ChartRef[];
  tags?: string[];
  description?: string;
}

/** public/songs/index.json — the catalog manifest. */
export interface CatalogManifest {
  format: "luminote-catalog";
  version: 1;
  songs: string[]; // folder names under songs/
  /** Optional menu music (relative to songs/). */
  menuMusic?: { file: string; bpm: number; offsetMs: number; loopStartMs?: number; loopEndMs?: number };
}
