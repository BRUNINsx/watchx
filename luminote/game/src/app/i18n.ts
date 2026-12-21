/**
 * i18n (Agent 4): `t(key, vars)` over the app strings below plus `uiStrings`
 * from src/ui/strings.ts (Agent 3). pt-BR is the only locale for now; the table
 * layout is ready for more (add a locale map and pick it from navigator.language).
 *
 * Interpolation: "Olá, {name}" + { name: "Ana" } → "Olá, Ana".
 * Missing keys return the key itself (and warn once in dev builds).
 */

import { uiStrings } from "@/ui/strings";

/** Strings owned by the app shell (router, platform, diagnostics, errors). */
export const appStrings: Record<string, string> = {
  "app.name": "Luminote",
  "app.loading": "Carregando…",
  "app.rotate": "Gire o aparelho para a horizontal",
  "app.exitHint": "Pressione voltar novamente para sair",
  "app.error.fatal": "Algo deu errado ao iniciar o Luminote.",
  "app.error.catalog": "Não foi possível carregar as músicas.",
  "app.error.screen": "Não foi possível abrir esta tela.",
  "app.error.webgl": "Seu aparelho não oferece WebGL2; os cenários ficarão simplificados.",
  "app.saved": "Arquivo salvo: {name}",
  "app.saveFailed": "Não foi possível salvar o arquivo.",

  "difficulty.easy": "Fácil",
  "difficulty.normal": "Normal",
  "difficulty.hard": "Difícil",
  "difficulty.expert": "Expert",
  "difficulty.master": "Master",

  "judgement.perfect": "Perfect",
  "judgement.great": "Great",
  "judgement.good": "Good",
  "judgement.bad": "Bad",
  "judgement.miss": "Miss",

  "perf.mode.battery": "Economia de bateria",
  "perf.mode.balanced": "Equilibrado",
  "perf.mode.max": "Desempenho máximo",
  "perf.fps.auto": "Automático",
  "perf.quality.low": "Baixa",
  "perf.quality.medium": "Média",
  "perf.quality.high": "Alta",
  "perf.quality.ultra": "Ultra",

  "diag.title": "Diagnóstico",
  "diag.fps": "FPS",
  "diag.low": "1% low",
  "diag.display": "Tela",
  "diag.target": "Alvo",
  "diag.cpu": "CPU/quadro",
  "diag.interval": "Intervalo",
  "diag.drops": "Quedas",
  "diag.heap": "Memória JS",
  "diag.scale": "Escala",
  "diag.audio": "Latência",
  "diag.gpu": "Render",
};

const merged: Record<string, string> = { ...appStrings };
let mergedFrom: Record<string, string> | null = null;
const warned = new Set<string>();

function table(): Record<string, string> {
  // uiStrings may be hot-replaced in dev; re-merge when the object identity changes.
  if (mergedFrom !== uiStrings) {
    for (const k of Object.keys(merged)) delete merged[k];
    Object.assign(merged, appStrings, uiStrings);
    mergedFrom = uiStrings;
  }
  return merged;
}

export function t(key: string, vars?: Record<string, string | number>): string {
  const s = table()[key];
  if (s === undefined) {
    if (import.meta.env.DEV && !warned.has(key)) {
      warned.add(key);
      console.warn(`[i18n] chave ausente: ${key}`);
    }
    return key;
  }
  if (!vars) return s;
  return s.replace(/\{(\w+)\}/g, (m, name: string) => (name in vars ? String(vars[name]) : m));
}

export function hasString(key: string): boolean {
  return key in table();
}
