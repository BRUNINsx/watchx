/**
 * Local drafts for the chart editor (IndexedDB; falls back to memory when the
 * WebView blocks storage). Imported audio is stored as a Blob next to the draft
 * so a draft made from the player's own file can be reopened later.
 */

import type { ChartFile } from "@/core/types";

export type DraftSource =
  | { kind: "catalog"; songId: string }
  | { kind: "import"; audioKey: string; fileName: string; title: string };

export interface Draft {
  id: string;
  name: string;
  source: DraftSource;
  chart: ChartFile;
  createdAt: number;
  updatedAt: number;
  /** Time of the last explicit "Salvar" (0 = never saved explicitly). */
  savedAt: number;
  /** Chart as of the last explicit save (for "descartar alterações"). */
  savedChart?: ChartFile;
}

export type DraftSummary = Pick<Draft, "id" | "name" | "source" | "updatedAt" | "savedAt"> & { notes: number; difficulty: string; lanes: number };

const DB_NAME = "luminote-editor";
const DB_VERSION = 1;

export class DraftStore {
  private dbp: Promise<IDBDatabase | null> | null = null;
  private memDrafts = new Map<string, Draft>();
  private memAudio = new Map<string, Blob>();

  private db(): Promise<IDBDatabase | null> {
    if (!this.dbp) {
      this.dbp = new Promise((resolve) => {
        try {
          if (typeof indexedDB === "undefined") return resolve(null);
          const req = indexedDB.open(DB_NAME, DB_VERSION);
          req.onupgradeneeded = () => {
            const db = req.result;
            if (!db.objectStoreNames.contains("drafts")) db.createObjectStore("drafts", { keyPath: "id" });
            if (!db.objectStoreNames.contains("audio")) db.createObjectStore("audio");
          };
          req.onsuccess = () => resolve(req.result);
          req.onerror = () => resolve(null);
          req.onblocked = () => resolve(null);
        } catch {
          resolve(null);
        }
      });
    }
    return this.dbp;
  }

  private async tx<T>(store: string, mode: IDBTransactionMode, fn: (s: IDBObjectStore) => IDBRequest<T> | void): Promise<T | undefined> {
    const db = await this.db();
    if (!db) throw new Error("no-db");
    return new Promise<T | undefined>((resolve, reject) => {
      const t = db.transaction(store, mode);
      const r = fn(t.objectStore(store));
      t.oncomplete = () => resolve(r ? r.result : undefined);
      t.onerror = () => reject(t.error);
      t.onabort = () => reject(t.error);
    });
  }

  async list(): Promise<DraftSummary[]> {
    let all: Draft[];
    try {
      all = ((await this.tx<Draft[]>("drafts", "readonly", (s) => s.getAll())) ?? []) as Draft[];
    } catch {
      all = [...this.memDrafts.values()];
    }
    return all
      .map((d) => ({
        id: d.id,
        name: d.name,
        source: d.source,
        updatedAt: d.updatedAt,
        savedAt: d.savedAt,
        notes: d.chart.notes.length,
        difficulty: d.chart.difficulty,
        lanes: d.chart.lanes,
      }))
      .sort((a, b) => b.updatedAt - a.updatedAt);
  }

  async get(id: string): Promise<Draft | undefined> {
    try {
      return (await this.tx<Draft>("drafts", "readonly", (s) => s.get(id))) ?? undefined;
    } catch {
      return this.memDrafts.get(id);
    }
  }

  async put(d: Draft): Promise<void> {
    const copy = JSON.parse(JSON.stringify(d)) as Draft;
    try {
      await this.tx("drafts", "readwrite", (s) => s.put(copy));
    } catch (err) {
      if (!noDb(err)) throw err; // quota/abort: let the caller report it instead of a fake "saved"
      this.memDrafts.set(d.id, copy);
    }
  }

  async remove(id: string): Promise<void> {
    const d = await this.get(id);
    try {
      await this.tx("drafts", "readwrite", (s) => s.delete(id));
    } catch {
      this.memDrafts.delete(id);
    }
    if (d?.source.kind === "import") {
      const key = d.source.audioKey;
      const others = (await this.list()).some((o) => o.source.kind === "import" && o.source.audioKey === key);
      if (!others) await this.removeAudio(key);
    }
  }

  async putAudio(key: string, blob: Blob): Promise<void> {
    try {
      await this.tx("audio", "readwrite", (s) => s.put(blob, key));
    } catch {
      this.memAudio.set(key, blob);
    }
  }

  async getAudio(key: string): Promise<Blob | undefined> {
    try {
      const b = await this.tx<Blob>("audio", "readonly", (s) => s.get(key));
      return b ?? this.memAudio.get(key);
    } catch {
      return this.memAudio.get(key);
    }
  }

  async removeAudio(key: string): Promise<void> {
    try {
      await this.tx("audio", "readwrite", (s) => s.delete(key));
    } catch {
      this.memAudio.delete(key);
    }
  }
}

/** Storage is unavailable (memory fallback is fine); any other error is a failed write. */
function noDb(err: unknown): boolean {
  return err instanceof Error && err.message === "no-db";
}

export function newId(prefix = "d"): string {
  return `${prefix}-${Date.now().toString(36)}-${Math.floor(Math.random() * 1e6).toString(36)}`;
}
