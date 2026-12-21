/**
 * Custom play background: the user's image is stored as a Blob in IndexedDB
 * (db "luminote-ui", store "blobs", key "custom-bg") and handed to the renderer
 * as an object URL: renderer.setScene("custom", { customImageUrl }).
 */

const DB = "luminote-ui";
const STORE = "blobs";
const KEY = "custom-bg";
const MAX_BYTES = 12 * 1024 * 1024;

let cachedUrl: string | null = null;

function openDb(): Promise<IDBDatabase> {
  return new Promise((resolve, reject) => {
    if (typeof indexedDB === "undefined") return reject(new Error("IndexedDB indisponível"));
    const req = indexedDB.open(DB, 1);
    req.onupgradeneeded = () => req.result.createObjectStore(STORE);
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error);
  });
}

async function tx<T>(mode: IDBTransactionMode, fn: (s: IDBObjectStore) => IDBRequest<T>): Promise<T> {
  const db = await openDb();
  try {
    return await new Promise<T>((resolve, reject) => {
      const t = db.transaction(STORE, mode);
      const r = fn(t.objectStore(STORE));
      r.onsuccess = () => resolve(r.result);
      r.onerror = () => reject(r.error);
    });
  } finally {
    db.close();
  }
}

/** Downscale very large photos so the GPU texture stays reasonable (max 2560 px). */
async function normalize(file: Blob): Promise<Blob> {
  try {
    const bmp = await createImageBitmap(file);
    const max = 2560;
    const k = Math.min(1, max / Math.max(bmp.width, bmp.height));
    if (k >= 1 && file.size <= 4 * 1024 * 1024) {
      bmp.close();
      return file;
    }
    const w = Math.round(bmp.width * k);
    const hgt = Math.round(bmp.height * k);
    const c = document.createElement("canvas");
    c.width = w;
    c.height = hgt;
    c.getContext("2d")!.drawImage(bmp, 0, 0, w, hgt);
    bmp.close();
    return await new Promise<Blob>((res, rej) => c.toBlob((b) => (b ? res(b) : rej(new Error("toBlob"))), "image/jpeg", 0.9));
  } catch {
    return file;
  }
}

export async function saveCustomBackground(file: Blob): Promise<string> {
  if (!file.type.startsWith("image/")) throw new Error("arquivo não é imagem");
  if (file.size > MAX_BYTES * 3) throw new Error("imagem grande demais");
  const blob = await normalize(file);
  await tx("readwrite", (s) => s.put(blob, KEY));
  if (cachedUrl) URL.revokeObjectURL(cachedUrl);
  cachedUrl = URL.createObjectURL(blob);
  return cachedUrl;
}

export async function getCustomBackgroundUrl(): Promise<string | null> {
  if (cachedUrl) return cachedUrl;
  try {
    const blob = await tx<Blob | undefined>("readonly", (s) => s.get(KEY) as IDBRequest<Blob | undefined>);
    if (!blob) return null;
    cachedUrl = URL.createObjectURL(blob);
    return cachedUrl;
  } catch {
    return null;
  }
}

export async function clearCustomBackground(): Promise<void> {
  if (cachedUrl) URL.revokeObjectURL(cachedUrl);
  cachedUrl = null;
  try {
    await tx("readwrite", (s) => s.delete(KEY));
  } catch {
    /* ignore */
  }
}
