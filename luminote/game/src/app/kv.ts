/**
 * Tiny, failure-proof key/value persistence over localStorage.
 * WebViews in private/locked-down modes can throw on access or on quota; in that
 * case we keep working from memory for the session instead of crashing.
 */

const memory = new Map<string, string>();
let available: boolean | null = null;

function hasLocalStorage(): boolean {
  if (available !== null) return available;
  try {
    const k = "__luminote_probe__";
    window.localStorage.setItem(k, "1");
    window.localStorage.removeItem(k);
    available = true;
  } catch {
    available = false;
  }
  return available;
}

export function kvGet(key: string): string | null {
  if (hasLocalStorage()) {
    try {
      return window.localStorage.getItem(key);
    } catch {
      /* fall through */
    }
  }
  return memory.get(key) ?? null;
}

/** Returns false when the value could only be kept in memory (quota, disabled storage). */
export function kvSet(key: string, value: string): boolean {
  memory.set(key, value);
  if (!hasLocalStorage()) return false;
  try {
    window.localStorage.setItem(key, value);
    return true;
  } catch (err) {
    console.warn(`[luminote] não foi possível salvar "${key}"`, err);
    return false;
  }
}

export function kvRemove(key: string): void {
  memory.delete(key);
  if (!hasLocalStorage()) return;
  try {
    window.localStorage.removeItem(key);
  } catch {
    /* ignore */
  }
}

export function kvPersistent(): boolean {
  return hasLocalStorage();
}

/** JSON.parse that never throws. */
export function safeParse(text: string | null): unknown {
  if (text == null || text === "") return undefined;
  try {
    return JSON.parse(text) as unknown;
  } catch {
    return undefined;
  }
}

export function isObject(v: unknown): v is Record<string, unknown> {
  return typeof v === "object" && v !== null && !Array.isArray(v);
}
