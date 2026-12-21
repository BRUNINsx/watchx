/** pt-BR number/time formatting helpers (no Intl in hot paths). */

/** 987654 → "987.654" */
export function fmtInt(n: number): string {
  const s = String(Math.max(0, Math.round(n)));
  let out = "";
  for (let i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 === 0) out += ".";
    out += s[i];
  }
  return out;
}

/**
 * Score padded to 7 digits split in a dim prefix (leading zeros) and the value:
 * 98765 → ["0.0", "98.765"].
 */
export function scoreParts(n: number): [string, string] {
  const v = Math.max(0, Math.min(9_999_999, Math.round(n)));
  const digits = String(v).padStart(7, "0");
  const padded = `${digits[0]}.${digits.slice(1, 4)}.${digits.slice(4)}`;
  if (v === 0) return [padded.slice(0, -1), "0"];
  const firstSig = padded.search(/[1-9]/);
  return [padded.slice(0, firstSig), padded.slice(firstSig)];
}

/** 98.5234 → "98,52%" */
export function fmtAcc(a: number, digits = 2): string {
  if (!Number.isFinite(a)) return "—";
  return `${a.toFixed(digits).replace(".", ",")}%`;
}

export function fmtDec(v: number, digits = 1): string {
  return v.toFixed(digits).replace(".", ",");
}

/** signed ms: -3.24 → "−3,2 ms" */
export function fmtMs(v: number, digits = 1, signed = true): string {
  if (!Number.isFinite(v)) return "—";
  const s = Math.abs(v).toFixed(digits).replace(".", ",");
  if (!signed) return `${s} ms`;
  return `${v > 0 ? "+" : v < 0 ? "−" : "±"}${s} ms`;
}

/** 125000 → "2:05" */
export function fmtDuration(ms: number): string {
  const t = Math.max(0, Math.round(ms / 1000));
  return `${Math.floor(t / 60)}:${String(t % 60).padStart(2, "0")}`;
}

export function timeAgo(epochMs: number, now = Date.now()): string {
  const d = Math.max(0, now - epochMs);
  const m = Math.floor(d / 60000);
  if (m < 1) return "agora";
  if (m < 60) return `há ${m} min`;
  const h = Math.floor(m / 60);
  if (h < 24) return `há ${h} h`;
  const days = Math.floor(h / 24);
  if (days === 1) return "ontem";
  if (days < 7) return `há ${days} dias`;
  const dt = new Date(epochMs);
  return `${String(dt.getDate()).padStart(2, "0")}/${String(dt.getMonth() + 1).padStart(2, "0")}/${dt.getFullYear()}`;
}

export function fmtSpeed(v: number): string {
  return v.toFixed(1).replace(".", ",");
}
