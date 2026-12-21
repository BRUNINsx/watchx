/**
 * Luminote gameplay core — platform-agnostic (no DOM, no WebAudio).
 * Runs unchanged in the Android WebView, a desktop shell and Node tests.
 */

export * from "./types";
export { TimingMap, type TimingInput } from "./timing-map";
export {
  parseChart,
  serializeChart,
  validateChart,
  validateSongMeta,
  checkChartAgainstSong,
  ChartError,
  NOTE_TYPES,
  NOTE_SHAPES,
  LEVEL_RANGES,
  type ParseOptions,
} from "./chart";
export {
  DEFAULT_WINDOWS,
  TAIL_WINDOWS,
  TAIL_WINDOW_SCALE,
  JUDGEMENT_VALUE,
  judgeOffset,
  judgeTailRelease,
  isTooEarly,
  isTooLate,
  breaksCombo,
  normalizeWindows,
  scaleWindows,
} from "./timing";
export {
  ScoreKeeper,
  HitErrorStats,
  computeRank,
  computeStars,
  scoreFormula,
  buildResult,
  isFullCombo,
  isAllPerfect,
  rankAtLeast,
  emptyCounts,
  MAX_SCORE,
  RANK_THRESHOLDS,
  HIT_HIST_BIN_MS,
  HIT_HIST_RANGE_MS,
  type BuildResultInput,
} from "./scoring";
export { GameSession, type SessionOptions } from "./session";
export {
  approachMs,
  clampSpeed,
  noteProgress,
  leadInBeforeAudio,
  ScrollMap,
  SPEED_MIN,
  SPEED_MAX,
  DEFAULT_SPEED,
  MIN_LEAD_IN_MS,
  LEAD_IN_MARGIN_MS,
} from "./speed";
export { rateChart, rateChartDetailed, type RatingBreakdown } from "./rating";
