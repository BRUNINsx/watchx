/**
 * Personal pack loader (songs-personal/index.json): merged after the official
 * catalog as "personal" songs with the personal license, charts fetched over
 * HTTP, never exportable; a missing pack (404 / SPA fallback) is silent; the
 * official catalog keeps refusing "personal".
 */
import { afterEach, describe, expect, it, vi } from "vitest";
import { HttpSongLibrary, canExportAudio, isPersonalSong } from "../src/app/library";
import { PERSONAL_LICENSE } from "../src/app/user-songs";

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
  notes: [
    { beat: 4, lane: 0, type: "tap" },
    { beat: 5, lane: 2, type: "tap" },
  ],
});

const song = (id: string, extra: Record<string, unknown> = {}) => ({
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
  charts: [{ difficulty: "easy", level: 2, lanes: 4, file: "easy.lnchart", noteCount: 2, stars: 1 }],
  ...extra,
});

function serve(files: Record<string, unknown>) {
  const calls: string[] = [];
  vi.stubGlobal(
    "fetch",
    vi.fn(async (url: string) => {
      const path = String(url).replace(BASE, "");
      calls.push(path);
      if (!(path in files)) return new Response("<!doctype html><html></html>", { status: 404 });
      const v = files[path];
      return new Response(typeof v === "string" ? v : JSON.stringify(v), { status: 200 });
    }),
  );
  return calls;
}

const official = {
  "songs/index.json": { format: "luminote-catalog", version: 1, songs: ["alpha"] },
  "songs/alpha/song.json": song("alpha"),
  "songs/alpha/easy.lnchart": chart("alpha"),
};

afterEach(() => vi.unstubAllGlobals());

describe("personal pack (songs-personal)", () => {
  it("merges pack songs after the official ones as personal, non-exportable songs", async () => {
    const warn = vi.spyOn(console, "warn").mockImplementation(() => {});
    const calls = serve({
      ...official,
      "songs-personal/index.json": { format: "luminote-catalog", version: 1, songs: ["mine", "alpha", "broken"] },
      // whatever the file says, pack songs become personal with the personal license
      "songs-personal/mine/song.json": song("mine", { category: "official", license: { type: "original", verified: false, holder: "x" } }),
      "songs-personal/mine/easy.lnchart": chart("mine"),
      "songs-personal/alpha/song.json": song("alpha"), // id clash with the official catalog → skipped
    });
    const lib = new HttpSongLibrary(BASE, null);
    const list = await lib.load();
    expect(list.map((s) => s.meta.id)).toEqual(["alpha", "mine"]);
    const mine = lib.byId("mine")!;
    expect(mine.meta.category).toBe("personal");
    expect(mine.meta.license).toEqual(PERSONAL_LICENSE);
    expect(isPersonalSong(mine)).toBe(true);
    expect(canExportAudio(mine.meta)).toBe(false);
    expect(canExportAudio(lib.byId("alpha")!.meta)).toBe(true);
    expect(mine.audioUrl).toBe(`${BASE}songs-personal/mine/audio.ogg`);
    expect(mine.coverUrl).toBe(`${BASE}songs-personal/mine/cover.webp`);
    // pack charts are not pre-parsed at load, and come over HTTP (not IndexedDB) when played
    expect(calls).not.toContain("songs-personal/mine/easy.lnchart");
    const parsed = await lib.loadChart(mine, "easy");
    expect(parsed.notes.length).toBe(2);
    expect(calls).toContain("songs-personal/mine/easy.lnchart");
    expect(lib.issues.map((i) => i.songId).sort()).toEqual(["songs-personal/alpha", "songs-personal/broken"]);
    expect(warn).toHaveBeenCalledTimes(2);
    warn.mockRestore();
  });

  it("is silent when the pack does not exist (404 or SPA fallback HTML)", async () => {
    serve(official);
    const warn = vi.spyOn(console, "warn").mockImplementation(() => {});
    const err = vi.spyOn(console, "error").mockImplementation(() => {});
    const lib = new HttpSongLibrary(BASE, null);
    expect((await lib.load()).map((s) => s.meta.id)).toEqual(["alpha"]);
    expect(lib.issues).toEqual([]);
    expect(warn).not.toHaveBeenCalled();
    expect(err).not.toHaveBeenCalled();

    serve({ ...official, "songs-personal/index.json": "<!doctype html><html></html>" });
    const lib2 = new HttpSongLibrary(BASE, null);
    expect((await lib2.load()).map((s) => s.meta.id)).toEqual(["alpha"]);
    expect(lib2.issues).toEqual([]);
    warn.mockRestore();
    err.mockRestore();
  });

  it("keeps refusing personal songs in the official catalog", async () => {
    serve({
      "songs/index.json": { format: "luminote-catalog", version: 1, songs: ["alpha", "sneaky"] },
      "songs/alpha/song.json": song("alpha"),
      "songs/alpha/easy.lnchart": chart("alpha"),
      "songs/sneaky/song.json": song("sneaky", { category: "personal" }),
    });
    const lib = new HttpSongLibrary(BASE, null);
    expect((await lib.load()).map((s) => s.meta.id)).toEqual(["alpha"]);
    expect(lib.issues.some((i) => i.songId === "sneaky")).toBe(true);
  });
});
