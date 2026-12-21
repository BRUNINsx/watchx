/** UI-only state shared between screens (not part of the AppContext contract). */
import type { Difficulty } from "../../core/types";

export const HIST_BIN_MS = 10;
export const HIST_RANGE_MS = 150;

export interface HitStatsSnapshot {
  songId: string;
  playedAt: number;
  count: number;
  mean: number;
  std: number;
  fast: number;
  slow: number;
  /** bins of HIST_BIN_MS from -HIST_RANGE_MS to +HIST_RANGE_MS */
  histogram: Uint16Array;
}

export const uiState: {
  lastPlay?: { songId: string; difficulty: Difficulty; autoplay: boolean };
  hitStats?: HitStatsSnapshot;
  /** Song to preselect when the library opens. */
  librarySong?: string;
} = {};
