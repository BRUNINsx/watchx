/**
 * The library publishes its changes: `loaded` + onChange after the first load, and a
 * personal pack that failed for a transient reason (network / WebView hiccup) is retried
 * and shows up later — so the home count and the library never stay stale.
 */
import { afterEach, describe, expect, it, vi } from "vitest";
import { HttpSongLibrary } from "../src/app/library";

const BASE = "http://test.local/app/";
const chart = (songId: string) => ({
  format: "luminote-chart",
  version: 1,
  songId,
  difficulty: "easy",
  level: 2,
  lanes: 4,
  author: "t",
  speedMultiplier: 1,
  timing: { offsetMs: 0, bpms: [{ beat: 0, bpm: 120 }] },
  notes: [{ beat: 4, lane: 0, type: "tap" }],
});
const song = (id: string) => ({
  format: "luminote-song",
  version: 1,
  id,
  title: id.toUpperCase(),
  artist: "A",
  genre: "pop",
  category: "official",
  bpm: 120,
  offsetMs: 0,
  durationMs: 60000,
  audio: "audio.ogg",
  cover: "cover.webp",
  preview: { startMs: 0, durationMs: 15000 },
  scene: "neon-city",
  palette: { primary: "#ffffff", secondary: "#000000", accent: "#ff0000" },
  license: { type: "original", verified: true, holder: "NoteX" },
  charts: [{ difficulty: "easy", level: 2, lanes: 4, file: "easy.lnchart", noteCount: 1, stars: 1 }],
});
const files: Record<string, unknown> = {
  "songs/index.json": { format: "luminote-catalog", version: 1, songs: ["alpha"] },
  "songs/alpha/song.json": song("alpha"),
  "songs/alpha/easy.lnchart": chart("alpha"),
  "songs-personal/index.json": { format: "luminote-catalog", version: 1, songs: ["mine", "ours"] },
  "songs-personal/mine/song.json": song("mine"),
  "songs-personal/ours/song.json": song("ours"),
};

/** Serves `files`; the pack index fails with a network error `failPack` times first. */
function serve(failPack: number) {
  let fails = failPack;
  vi.stubGlobal(
    "fetch",
    vi.fn(async (url: string) => {
      const path = String(url).replace(BASE, "");
      if (path === "songs-personal/index.json" && fails > 0) {
        fails--;
        throw new TypeError("Failed to fetch");
      }
      if (!(path in files)) return new Response("not found", { status: 404 });
      return new Response(JSON.stringify(files[path]), { status: 200 });
    }),
  );
}

afterEach(() => {
  vi.useRealTimers();
  vi.unstubAllGlobals();
});

describe("library live updates", () => {
  it("flags loaded and notifies once the first load finishes", async () => {
    serve(0);
    const lib = new HttpSongLibrary(BASE, null);
    const seen: number[] = [];
    lib.onChange(() => seen.push(lib.songs().length));
    expect(lib.loaded).toBe(false);
    const list = await lib.load();
    expect(list.map((s) => s.meta.id)).toEqual(["alpha", "mine", "ours"]);
    expect(lib.loaded).toBe(true);
    expect(seen).toEqual([3]);
    // a second load() does not re-announce an unchanged library
    await lib.load();
    expect(seen).toEqual([3]);
  });

  it("retries a pack that failed on a network hiccup and publishes the songs it brings", async () => {
    vi.useFakeTimers();
    serve(3); // index fails 3× in a row → the initial load gives up on the pack
    const lib = new HttpSongLibrary(BASE, null);
    const seen: string[][] = [];
    const off = lib.onChange(() => seen.push(lib.songs().map((s) => s.meta.id)));
    const p = lib.load();
    await vi.advanceTimersByTimeAsync(1000); // the two quick retries inside the first load
    expect((await p).map((s) => s.meta.id)).toEqual(["alpha"]);
    expect(seen).toEqual([["alpha"]]);
    await vi.advanceTimersByTimeAsync(2000); // scheduled pack retry
    expect(lib.songs().map((s) => s.meta.id)).toEqual(["alpha", "mine", "ours"]);
    expect(seen).toEqual([["alpha"], ["alpha", "mine", "ours"]]);
    off();
  });

  it("does not retry when the pack simply is not there", async () => {
    vi.useFakeTimers();
    vi.stubGlobal(
      "fetch",
      vi.fn(async (url: string) => {
        const path = String(url).replace(BASE, "");
        if (path.startsWith("songs-personal/")) return new Response("<!doctype html>", { status: 404 });
        return new Response(JSON.stringify(files[path]), { status: 200 });
      }),
    );
    const lib = new HttpSongLibrary(BASE, null);
    const p = lib.load();
    await vi.advanceTimersByTimeAsync(10);
    expect((await p).map((s) => s.meta.id)).toEqual(["alpha"]);
    await vi.advanceTimersByTimeAsync(10000);
    const calls = (fetch as unknown as { mock: { calls: unknown[][] } }).mock.calls.filter((c) => String(c[0]).includes("songs-personal/index.json"));
    expect(calls.length).toBe(1);
  });
});
