/** Pure parts of app/user-songs.ts: tag readers, file names, ids, personal meta. */
import { describe, expect, it } from "vitest";
import { generateCharts, analyzeAudio } from "../src/app/autochart";
import { canExportAudio, isPersonalSong, isPlayableLicense } from "../src/app/library";
import {
  guessGenre,
  isAudioFileName,
  makeSongId,
  parseFileName,
  PERSONAL_LICENSE,
  readFlac,
  readId3,
  readMp4,
  readTags,
  slugify,
} from "../src/app/user-songs";
import { checkChartAgainstSong, parseChart, validateSongMeta } from "../src/core/chart";
import type { SongMeta } from "../src/core/types";
import { drumTrack } from "./synth-audio";

// ---------------------------------------------------------------- builders
const enc = new TextEncoder();
const cat = (...parts: (Uint8Array | number[])[]): Uint8Array => {
  const arrs = parts.map((p) => (p instanceof Uint8Array ? p : Uint8Array.from(p)));
  const out = new Uint8Array(arrs.reduce((n, a) => n + a.length, 0));
  let o = 0;
  for (const a of arrs) {
    out.set(a, o);
    o += a.length;
  }
  return out;
};
const be = (n: number, bytes = 4): number[] => Array.from({ length: bytes }, (_, i) => (n >>> (8 * (bytes - 1 - i))) & 0xff);
const le = (n: number): number[] => [n & 0xff, (n >>> 8) & 0xff, (n >>> 16) & 0xff, (n >>> 24) & 0xff];
const syncsafe = (n: number): number[] => [(n >> 21) & 0x7f, (n >> 14) & 0x7f, (n >> 7) & 0x7f, n & 0x7f];
const latin1 = (s: string): Uint8Array => Uint8Array.from([...s].map((c) => c.charCodeAt(0)));
const utf16 = (s: string): Uint8Array => {
  const out = [0xff, 0xfe];
  for (const c of s) {
    const v = c.charCodeAt(0);
    out.push(v & 0xff, v >> 8);
  }
  return Uint8Array.from(out);
};
const PNG = Uint8Array.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, ...new Array(80).fill(7)]);

function id3v23(frames: [string, Uint8Array][]): Uint8Array {
  const body = cat(...frames.map(([id, data]) => cat(latin1(id), be(data.length), [0, 0], data)));
  return cat(latin1("ID3"), [3, 0, 0], syncsafe(body.length), body, new Uint8Array(32));
}
function id3v24(frames: [string, Uint8Array][]): Uint8Array {
  const body = cat(...frames.map(([id, data]) => cat(latin1(id), syncsafe(data.length), [0, 0], data)));
  return cat(latin1("ID3"), [4, 0, 0], syncsafe(body.length), body);
}
function id3v22(frames: [string, Uint8Array][]): Uint8Array {
  const body = cat(...frames.map(([id, data]) => cat(latin1(id), be(data.length, 3), data)));
  return cat(latin1("ID3"), [2, 0, 0], syncsafe(body.length), body);
}
function atom(type: string, ...body: Uint8Array[]): Uint8Array {
  const b = cat(...body);
  return cat(be(b.length + 8), latin1(type), b);
}
const dataAtom = (kind: number, payload: Uint8Array): Uint8Array => atom("data", Uint8Array.from([...be(kind), 0, 0, 0, 0]), payload);

describe("tags: ID3v2", () => {
  it("reads v2.3 UTF-16 title/artist, genre and the APIC picture", () => {
    const apic = cat([0], latin1("image/png"), [0, 3], latin1("capa"), [0], PNG);
    const tag = id3v23([
      ["TIT2", cat([1], utf16("Canção do Herói"))],
      ["TPE1", cat([0], latin1("Banda X"))],
      ["TCON", cat([0], latin1("(24)Anime"))],
      ["APIC", apic],
    ]);
    const t = readId3(cat(tag, new Uint8Array(100)))!;
    expect(t.title).toBe("Canção do Herói");
    expect(t.artist).toBe("Banda X");
    expect(t.genre).toBe("Anime");
    expect(t.picture?.mime).toBe("image/png");
    expect(Array.from(t.picture!.data)).toEqual(Array.from(PNG));
  });

  it("reads v2.4 UTF-8 frames and v2.2 short frames", () => {
    const v4 = readId3(id3v24([["TIT2", cat([3], enc.encode("夜に駆ける"))], ["TPE1", cat([3], enc.encode("Duo"))]]))!;
    expect(v4.title).toBe("夜に駆ける");
    expect(v4.artist).toBe("Duo");
    const v2 = readId3(id3v22([["TT2", cat([0], latin1("Old"))], ["TP1", cat([0], latin1("Tag"))], ["PIC", cat([0], latin1("PNG"), [3, 0], PNG)]]))!;
    expect(v2.title).toBe("Old");
    expect(v2.artist).toBe("Tag");
    expect(v2.picture?.mime).toBe("image/png");
    expect(v2.picture?.data.length).toBe(PNG.length);
  });

  it("returns null for non-ID3 data and never throws on garbage", () => {
    expect(readId3(new Uint8Array([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]))).toBeNull();
    const broken = cat(latin1("ID3"), [3, 0, 0], syncsafe(5000), latin1("TIT2"), be(99999), [0, 0], [0, 65]);
    expect(() => readTags(broken)).not.toThrow();
    let seed = 7;
    for (let k = 0; k < 50; k++) {
      const junk = new Uint8Array(300).map(() => ((seed = (seed * 1103515245 + 12345) >>> 0) >>> 24) & 0xff);
      junk.set(latin1(k % 3 === 0 ? "ID3" : k % 3 === 1 ? "fLaC" : "xxxxftyp"), 0);
      if (k % 3 === 0) junk[3] = 3;
      expect(() => readTags(junk)).not.toThrow();
    }
  });

  it("undoes v2.3 unsynchronisation, also when the tag claims a huge size", () => {
    // "ÿ" (0xFF) is stored as FF 00 in an unsynchronised tag
    const frame = cat(latin1("TIT2"), be(4), [0, 0], [0], latin1("A"), [0xff, 0x00], latin1("B"));
    const head = cat(latin1("ID3"), [3, 0, 0x80], syncsafe(200 * 1024 * 1024), frame);
    const file = new Uint8Array(12 * 1024 * 1024); // the tag "covers" the whole file
    file.set(head, 0);
    const t0 = performance.now();
    expect(readTags(file).title).toBe("AÿB");
    expect(performance.now() - t0).toBeLessThan(2000);
  });
});

describe("tags: FLAC and MP4", () => {
  it("reads FLAC Vorbis comments and PICTURE", () => {
    const vendor = enc.encode("ref");
    const comments = ["TITLE=Faixa Um", "ARTIST=Grupo", "GENRE=J-Rock"].map((c) => enc.encode(c));
    const vc = cat(le(vendor.length), vendor, le(comments.length), ...comments.map((c) => cat(le(c.length), c)));
    const mime = latin1("image/png");
    const pic = cat(be(3), be(mime.length), mime, be(0), be(10), be(10), be(24), be(0), be(PNG.length), PNG);
    const streaminfo = new Uint8Array(34);
    const flac = cat(latin1("fLaC"), [0], be(34, 3), streaminfo, [4], be(vc.length, 3), vc, [0x86], be(pic.length, 3), pic);
    const t = readFlac(flac)!;
    expect(t).toMatchObject({ title: "Faixa Um", artist: "Grupo", genre: "J-Rock" });
    expect(t.picture?.data.length).toBe(PNG.length);
    expect(readTags(flac).title).toBe("Faixa Um");
  });

  it("reads MP4/M4A ilst atoms", () => {
    const ilst = atom(
      "ilst",
      atom("\u00a9nam", dataAtom(1, enc.encode("Abertura"))),
      atom("\u00a9ART", dataAtom(1, enc.encode("Cantora"))),
      atom("covr", dataAtom(14, PNG)),
    );
    const meta = atom("meta", new Uint8Array(4), atom("hdlr", new Uint8Array(25)), ilst);
    const file = cat(atom("ftyp", latin1("M4A "), new Uint8Array(4)), atom("moov", atom("mvhd", new Uint8Array(20)), atom("udta", meta)), atom("mdat", new Uint8Array(64)));
    const t = readMp4(file)!;
    expect(t.title).toBe("Abertura");
    expect(t.artist).toBe("Cantora");
    expect(t.picture?.mime).toBe("image/png");
    expect(readTags(file).artist).toBe("Cantora");
  });
});

describe("file names, ids, genres", () => {
  it("parses common file name patterns", () => {
    expect(parseFileName("03 - Artista Legal - Música Boa.mp3")).toEqual({ artist: "Artista Legal", title: "Música Boa" });
    expect(parseFileName("Banda – Título.flac")).toEqual({ artist: "Banda", title: "Título" });
    expect(parseFileName("01. so_o_titulo.m4a")).toEqual({ artist: "", title: "so o titulo" });
    expect(parseFileName("/storage/emulated/0/Music/Track.ogg")).toEqual({ artist: "", title: "Track" });
    expect(parseFileName(".mp3").title).toBe("Minha música");
  });

  it("makes unique, valid song ids", () => {
    expect(slugify("Ação Épica!! (TV Size)")).toBe("acao-epica-tv-size");
    const taken = new Set(["minha-tema", "minha-tema-2"]);
    expect(makeSongId("Tema", taken)).toBe("minha-tema-3");
    expect(makeSongId("夜に駆ける", new Set())).toBe("minha-musica");
    expect(makeSongId("x".repeat(200), new Set())).toMatch(/^minha-x{1,40}$/);
  });

  it("recognises audio extensions and genre words", () => {
    for (const n of ["a.mp3", "b.M4A", "c.aac", "d.ogg", "e.opus", "f.wav", "g.flac"]) expect(isAudioFileName(n)).toBe(true);
    expect(isAudioFileName("capa.jpg")).toBe(false);
    expect(guessGenre("Anime")).toBe("anime-op");
    expect(guessGenre("Video Game Soundtrack")).toBe("electronic");
    expect(guessGenre("Heavy Metal")).toBe("rock");
    expect(guessGenre("Sertanejo")).toBe("pop-br");
    expect(guessGenre(undefined)).toBeUndefined();
  });
});

describe("personal songs in the library", () => {
  it("personal meta + generated charts pass the same validation as official songs", () => {
    const sr = 22050;
    const { samples } = drumTrack({ bpm: 132, seconds: 40, sampleRate: sr, offsetMs: 250 });
    const a = analyzeAudio(samples, sr);
    const charts = generateCharts(a, a.tempo, { songId: "minha-teste" });
    const meta: SongMeta = {
      format: "luminote-song",
      version: 1,
      id: "minha-teste",
      title: "Teste",
      artist: "Eu",
      genre: "pop",
      category: "personal",
      bpm: a.tempo.bpm,
      offsetMs: charts[0]!.chart.timing.offsetMs,
      durationMs: a.durationMs,
      audio: "audio",
      cover: "cover",
      preview: { startMs: 5000, durationMs: 15000 },
      scene: "neon-city",
      palette: { primary: "#3CF2FF", secondary: "#2A1B5C", accent: "#FF4FA3" },
      license: { ...PERSONAL_LICENSE },
      charts: charts.map((c) => c.ref),
    };
    expect(validateSongMeta(meta)).toEqual([]);
    for (const c of charts) expect(checkChartAgainstSong(meta, c.ref, parseChart(c.chart))).toEqual([]);
    expect(isPlayableLicense(meta)).toBe(true);
    expect(isPersonalSong({ meta })).toBe(true);
    expect(canExportAudio(meta)).toBe(false);
    expect(canExportAudio({ category: "official" })).toBe(true);
    expect(isPlayableLicense({ license: { ...PERSONAL_LICENSE, verified: false } })).toBe(false);
    expect(PERSONAL_LICENSE).toEqual({
      type: "personal",
      verified: true,
      holder: "Arquivo pessoal do usuário",
      terms: "Uso pessoal neste aparelho; não é exportado nem redistribuído.",
    });
  });
});
