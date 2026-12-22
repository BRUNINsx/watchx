/**
 * "Importar minha música" (Import agent; route "import").
 *
 * The player picks audio files they own (mp3/m4a/aac/ogg/opus/wav/flac). For each:
 * read the file → copy the ORIGINAL compressed bytes (stored as-is) → decode
 * at 16 kHz for analysis (Web Audio, never kept as PCM) → tags (ID3/FLAC/MP4)
 * or the file name → analyse rhythm (app/autochart.ts, in slices with progress
 * and cancel) → review: title/artist/genre/scene, detected BPM/offset with fine
 * adjustment, metronome preview and tap-to-sync, 4/6 lanes for expert/master →
 * generate 5 charts → save in IndexedDB (app/user-songs.ts) → "Jogar agora".
 * The right column lists "Minhas músicas" (play, edit/regenerate, delete).
 *
 * Self-contained: pt-BR strings live here, CSS in styles/import.css (scoped).
 */
import importCss from "../styles/import.css?inline";
import type { LoadedSong, SceneDef } from "../../contracts";
import {
  analyzeAudioAsync,
  beatTimes,
  generateChartsAsync,
  gridFromTaps,
  suggestPreview,
  type Analysis,
  type GeneratedChart,
  type Grid,
} from "../../app/autochart";
import { HttpSongLibrary } from "../../app/library";
import {
  AUDIO_ACCEPT,
  guessGenre,
  makeSongId,
  MAX_AUDIO_BYTES,
  MAX_DURATION_MS,
  mb,
  parseFileName,
  PERSONAL_LICENSE,
  readTags,
  userSongs,
  UserSongError,
  type AudioTags,
  type UserSongRecord,
  type UserSongStore,
} from "../../app/user-songs";
import { checkChartAgainstSong, parseChart, validateSongMeta } from "../../core/chart";
import type { Difficulty, Genre, SongMeta } from "../../core/types";
import { suspendMenuMusic } from "../components/catalog";
import { menuScene } from "../components/colors";
import { button, iconButton, segmented } from "../components/controls";
import { append, cover, h, setText, type Child } from "../components/dom";
import { feedback } from "../components/feedback";
import { icon } from "../components/icons";
import { openModal, toast } from "../components/overlay";
import { BaseScreen } from "./base";

const GENRES: [Genre, string][] = [
  ["anime-op", "Anime OP"],
  ["anime-ed", "Anime ED"],
  ["jpop", "J-Pop"],
  ["vocaloid", "Vocaloid"],
  ["pop", "Pop"],
  ["pop-br", "Pop BR"],
  ["rock", "Rock"],
  ["electronic", "Eletrônica"],
  ["edm", "EDM"],
  ["instrumental", "Instrumental"],
  ["orchestral", "Orquestral"],
];
const DIFF_NAMES: Record<Difficulty, string> = { easy: "Fácil", normal: "Normal", hard: "Difícil", expert: "Expert", master: "Master" };
const ANALYSIS_RATE = 16000;
const PREVIEW_MS = 16000;

interface ImportParams {
  /** open the editor for an imported song */
  edit?: string;
}

/** Work on one song: a new file, or an imported song being edited. */
interface Job {
  file?: File;
  editId?: string;
  fileName: string;
  mime: string;
  audio?: Blob;
  tags: AudioTags;
  analysis?: Analysis;
  /** 16 kHz decoded audio for the metronome preview (dropped after the job) */
  buffer?: AudioBuffer;
  coverBlob?: Blob | null;
  coverUrl?: string;
  /** cover came from the file tags (kept when the scene changes) */
  coverFromTags: boolean;
  detected: Grid;
  grid: Grid;
  title: string;
  artist: string;
  genre: Genre;
  scene: string;
  lanesExpert: 4 | 6;
  lanesMaster: 4 | 6;
}

type Step = "read" | "decode" | "analyze" | "generate" | "save";
const STEPS: [Step, string][] = [
  ["read", "Lendo o arquivo"],
  ["decode", "Decodificando o áudio"],
  ["analyze", "Analisando o ritmo (BPM, batidas, seções)"],
  ["generate", "Criando os 5 charts"],
  ["save", "Guardando no aparelho"],
];

let cssInstalled = false;
function installCss(): void {
  if (cssInstalled || document.getElementById("lm-import-css")) return;
  cssInstalled = true;
  const s = document.createElement("style");
  s.id = "lm-import-css";
  s.textContent = importCss;
  document.head.appendChild(s);
}

class Cancelled extends Error {
  constructor() {
    super("cancelado");
    this.name = "AbortError";
  }
}

function isAbort(err: unknown): boolean {
  return (err as { name?: string } | null)?.name === "AbortError";
}

function fmtTime(ms: number): string {
  const s = Math.round(ms / 1000);
  return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`;
}

const fmtBpm = (v: number): string => (Math.round(v * 100) / 100).toFixed(2).replace(/\.?0+$/, "").replace(".", ",");

// ---------------------------------------------------------------------------
// Audio decoding (analysis copy at 16 kHz mono; the stored file stays compressed)
// ---------------------------------------------------------------------------

async function decodeForAnalysis(bytes: ArrayBuffer, fallback: BaseAudioContext): Promise<AudioBuffer> {
  let buf: AudioBuffer | null = null;
  try {
    const Off = window.OfflineAudioContext ?? (window as unknown as { webkitOfflineAudioContext?: typeof OfflineAudioContext }).webkitOfflineAudioContext;
    if (Off) {
      const oc = new Off(1, 1, ANALYSIS_RATE);
      buf = await oc.decodeAudioData(bytes.slice(0));
    }
  } catch (err) {
    console.warn("[import] decodificação a 16 kHz falhou; tentando na taxa do aparelho", err);
  }
  if (!buf) buf = await fallback.decodeAudioData(bytes.slice(0));
  if (buf.numberOfChannels === 1) return buf;
  // mix to mono into a 1-channel buffer (the stereo one is released)
  const mono = new AudioBuffer({ numberOfChannels: 1, length: buf.length, sampleRate: buf.sampleRate });
  const out = mono.getChannelData(0);
  const k = 1 / buf.numberOfChannels;
  for (let c = 0; c < buf.numberOfChannels; c++) {
    const d = buf.getChannelData(c);
    for (let i = 0; i < d.length; i++) out[i]! += d[i]! * k;
  }
  return mono;
}

// ---------------------------------------------------------------------------
// Covers & palettes
// ---------------------------------------------------------------------------

function canvasBlob(c: HTMLCanvasElement): Promise<Blob | null> {
  return new Promise((resolve) => {
    c.toBlob((b) => {
      if (b && b.type === "image/webp") resolve(b);
      else c.toBlob((j) => resolve(j), "image/jpeg", 0.86);
    }, "image/webp", 0.86);
  });
}

/** Downscale a tag picture to ≤ 512 px (keeps storage small); null when unreadable. */
async function coverFromPicture(pic: AudioTags["picture"]): Promise<Blob | null> {
  if (!pic || pic.data.length < 64) return null;
  try {
    const bmp = await createImageBitmap(new Blob([pic.data as BlobPart], { type: pic.mime }));
    const s = Math.min(512, Math.max(bmp.width, bmp.height));
    const c = document.createElement("canvas");
    c.width = c.height = s;
    const g = c.getContext("2d")!;
    // cover-fit square crop
    const k = Math.max(s / bmp.width, s / bmp.height);
    g.drawImage(bmp, (s - bmp.width * k) / 2, (s - bmp.height * k) / 2, bmp.width * k, bmp.height * k);
    bmp.close?.();
    return await canvasBlob(c);
  } catch (err) {
    console.warn("[import] capa ilegível", err);
    return null;
  }
}

/** Original generated cover: gradient from the scene palette, rings and the title. */
async function generatedCover(title: string, artist: string, pal: SongMeta["palette"]): Promise<Blob | null> {
  const s = 512;
  const c = document.createElement("canvas");
  c.width = c.height = s;
  const g = c.getContext("2d");
  if (!g) return null;
  const bg = g.createLinearGradient(0, 0, s, s);
  bg.addColorStop(0, pal.secondary);
  bg.addColorStop(1, "#0b0820");
  g.fillStyle = bg;
  g.fillRect(0, 0, s, s);
  const glow = g.createRadialGradient(s * 0.72, s * 0.3, 10, s * 0.72, s * 0.3, s * 0.7);
  glow.addColorStop(0, pal.primary);
  glow.addColorStop(1, "rgba(0,0,0,0)");
  g.globalAlpha = 0.75;
  g.fillStyle = glow;
  g.fillRect(0, 0, s, s);
  g.globalAlpha = 1;
  g.lineWidth = 6;
  for (let i = 0; i < 4; i++) {
    g.strokeStyle = i % 2 ? pal.accent : pal.primary;
    g.globalAlpha = 0.5 - i * 0.1;
    g.beginPath();
    g.arc(s * 0.72, s * 0.3, 60 + i * 46, 0, Math.PI * 2);
    g.stroke();
  }
  g.globalAlpha = 1;
  // a note glyph
  g.fillStyle = "#ffffff";
  g.beginPath();
  g.ellipse(s * 0.67, s * 0.36, 34, 26, -0.4, 0, Math.PI * 2);
  g.fill();
  g.fillRect(s * 0.67 + 24, s * 0.12, 10, s * 0.24);
  // title
  g.fillStyle = "#ffffff";
  g.textBaseline = "alphabetic";
  const words = title.trim().split(/\s+/);
  const lines: string[] = [];
  let cur = "";
  g.font = '800 58px "Unbounded", "Manrope", sans-serif';
  for (const w of words) {
    const t = cur ? `${cur} ${w}` : w;
    if (g.measureText(t).width > s - 72 && cur) {
      lines.push(cur);
      cur = w;
    } else cur = t;
  }
  if (cur) lines.push(cur);
  const shown = lines.slice(0, 3);
  shown.forEach((l, i) => g.fillText(l.length > 18 ? `${l.slice(0, 17)}…` : l, 36, s - 64 - (shown.length - 1 - i) * 64));
  g.globalAlpha = 0.8;
  g.font = '600 26px "Manrope", sans-serif';
  g.fillText((artist || "Minhas músicas").slice(0, 32), 38, s - 26);
  return canvasBlob(c);
}

function sceneList(scenes: readonly SceneDef[]): SceneDef[] {
  return scenes.filter((s) => s.id !== "custom");
}

function paletteFor(scene: SceneDef | undefined): SongMeta["palette"] {
  const p = scene?.palette;
  return { primary: p?.glow ?? "#3CF2FF", secondary: p?.sky ?? "#2A1B5C", accent: p?.accent ?? "#FF4FA3" };
}

function hashStr(s: string): number {
  let x = 2166136261;
  for (let i = 0; i < s.length; i++) x = Math.imul(x ^ s.charCodeAt(i), 16777619);
  return x >>> 0;
}

// ---------------------------------------------------------------------------
// Screen
// ---------------------------------------------------------------------------

export class ImportScreen extends BaseScreen<ImportParams | undefined> {
  private mainEl!: HTMLElement;
  private listEl!: HTMLElement;
  private usageEl!: HTMLElement;
  private input!: HTMLInputElement;
  private queue: File[] = [];
  private queueTotal = 0;
  private job: Job | null = null;
  private abort: AbortController | null = null;
  private auto = false;
  private busy = false;
  private highlight = "";
  private state: "idle" | "work" | "review" | "done" = "idle";
  // metronome preview
  private pv: { src: AudioBufferSourceNode; nodes: AudioScheduledSourceNode[]; ctxStart: number; songStart: number; gain: GainNode } | null = null;
  private pvTimer = 0;
  private taps: number[] = [];
  private beatDot: HTMLElement | null = null;
  private beatRaf = 0;

  private setMain(...children: Child[]): void {
    this.mainEl.replaceChildren();
    append(this.mainEl, children);
  }

  private get store(): UserSongStore {
    const lib = this.ctx.library;
    return (lib instanceof HttpSongLibrary ? lib.userSongs : null) ?? userSongs;
  }

  protected async build(params: ImportParams | undefined): Promise<void> {
    installCss();
    this.el.classList.add("lm-vignette");
    this.ctx.renderer.setScene(menuScene(this.ctx.renderer), { fadeMs: 900 });
    this.ctx.renderer.setDim(0.35, 600);
    this.state = "idle";
    this.job = null;
    this.queue = [];

    this.input = h("input", { type: "file", accept: AUDIO_ACCEPT, multiple: true, class: "lm-imp__input-file", hidden: true, "aria-hidden": "true", tabindex: "-1" });
    this.input.addEventListener("change", () => {
      const files = Array.from(this.input.files ?? []);
      this.input.value = "";
      if (files.length) void this.startQueue(files);
    });

    const top = h(
      "header",
      { class: "lm-topbar", "data-in": "down" },
      iconButton("back", "Voltar", () => this.onBack(), "lm-back", "back"),
      h("div", { class: "lm-topbar__title" }, h("span", { class: "lm-jp" }, "マイミュージック"), h("h1", null, "Importar minha música")),
      h("div", { class: "lm-topbar__spacer" }),
    );
    this.mainEl = h("div", { class: "lm-imp__main lm-panel lm-edge", "data-in": "left" });
    this.usageEl = h("div", { class: "lm-imp__usage" });
    this.listEl = h("div", { class: "lm-imp__list" });
    const side = h(
      "aside",
      { class: "lm-imp__side lm-panel lm-edge", "data-in": "right" },
      h("h2", { class: "lm-imp__h" }, "Minhas músicas", h("small", { class: "lm-imp__count" })),
      h("div", { class: "lm-imp__scroll lm-scroll" }, this.listEl),
      this.usageEl,
    );
    this.el.append(top, h("div", { class: "lm-imp__body" }, this.mainEl, side), this.input);

    // drag & drop (desktop)
    this.listen(this.el, "dragover", (e) => {
      e.preventDefault();
      this.mainEl.querySelector(".lm-imp__drop")?.classList.add("is-over");
    });
    this.listen(this.el, "dragleave", () => this.mainEl.querySelector(".lm-imp__drop")?.classList.remove("is-over"));
    this.listen(this.el, "drop", (e) => {
      e.preventDefault();
      const files = Array.from(e.dataTransfer?.files ?? []);
      if (files.length && this.state === "idle") void this.startQueue(files);
    });
    this.onDispose(this.store.onChange(() => void this.renderList()));

    this.renderIdle();
    await this.renderList();
    if (params?.edit) void this.openEdit(params.edit);
  }

  protected override teardown(): void {
    this.abort?.abort();
    this.abort = null;
    this.stopPreview();
    this.releaseJob();
    this.queue = [];
  }

  protected override back(): boolean {
    if (this.state === "work") {
      this.confirmCancel();
      return true;
    }
    if (this.state === "review") {
      this.stopPreview();
      this.queue = [];
      this.releaseJob();
      this.renderIdle();
      return true;
    }
    void this.go("home", undefined, "slide-right");
    return true;
  }

  // ======================================================================
  // idle
  // ======================================================================

  private renderIdle(): void {
    this.state = "idle";
    const drop = h(
      "button",
      { type: "button", class: "lm-imp__drop lm-press", "data-testid": "import-pick" },
      h("span", { class: "lm-imp__drop-ico" }, icon("upload")),
      h(
        "span",
        { class: "lm-imp__drop-text" },
        h("strong", null, "Escolher músicas do aparelho"),
        h("span", { class: "lm-imp__drop-sub" }, "MP3, M4A, AAC, OGG, Opus, WAV ou FLAC · pode escolher várias de uma vez"),
      ),
    );
    drop.addEventListener("click", () => {
      feedback("open");
      this.input.click();
    });
    this.setMain(
      h("h2", { class: "lm-imp__h" }, "Jogue as suas músicas"),
      h(
        "p",
        { class: "lm-imp__p" },
        "Escolha arquivos de música que você tem no celular. O NoteX detecta o ritmo e cria charts nas 5 dificuldades automaticamente — depois é só jogar.",
      ),
      drop,
      h(
        "div",
        { class: "lm-imp__note" },
        icon("shield"),
        h(
          "span",
          null,
          h("b", null, "Uso pessoal. "),
          "Importe apenas músicas que você tem o direito de ouvir. Elas ficam guardadas só neste aparelho: não são enviadas, exportadas nem compartilhadas pelo jogo.",
        ),
      ),
    );
  }

  // ======================================================================
  // my songs list
  // ======================================================================

  private async renderList(): Promise<void> {
    let recs: UserSongRecord[] = [];
    let err: string | null = null;
    try {
      recs = await this.store.list();
    } catch (e) {
      err = e instanceof Error ? e.message : String(e);
    }
    if (!this.alive) return;
    const count = this.el.querySelector(".lm-imp__count");
    if (count) setText(count, recs.length ? String(recs.length) : "");
    const lib = this.ctx.library;
    if (err) {
      this.listEl.replaceChildren(h("div", { class: "lm-imp__err" }, err));
      return;
    }
    if (!recs.length) {
      this.listEl.replaceChildren(h("div", { class: "lm-imp__empty" }, icon("library"), "Nenhuma música importada ainda."));
    } else {
      this.listEl.replaceChildren(
        ...recs.map((r) => {
          const loaded = lib.byId(r.id);
          const row = h(
            "div",
            { class: `lm-imp__song${r.id === this.highlight ? " is-new" : ""}`, "data-song": r.id },
            loaded ? cover(loaded.coverUrl, "", r.meta.title) : h("span", { class: "lm-cover" }),
            h(
              "div",
              { class: "lm-imp__song-text" },
              h("b", null, r.meta.title),
              h("span", null, [r.meta.artist, `${fmtBpm(r.meta.bpm)} BPM`, fmtTime(r.meta.durationMs), mb(r.audioBytes)].filter(Boolean).join(" · ")),
            ),
            iconButton("play", "Jogar", () => this.playSong(r.id), "lm-imp__play", "confirm"),
            iconButton("sliders", "Editar / regerar charts", () => void this.openEdit(r.id), "lm-imp__edit"),
            iconButton("trash", "Apagar", () => this.confirmDelete(r), "lm-imp__del"),
          );
          return row;
        }),
      );
    }
    try {
      const u = await this.store.usage();
      if (!this.alive) return;
      const free = u.quota !== undefined && u.usage !== undefined ? ` · livre para o jogo: ${mb(Math.max(0, u.quota - u.usage))}` : "";
      setText(this.usageEl, `Ocupado pelas suas músicas: ${mb(u.songsBytes)}${free}`);
    } catch {
      /* ignore */
    }
  }

  private playSong(id: string, difficulty: Difficulty = "normal"): void {
    const song = this.ctx.library.byId(id);
    if (!song) {
      toast("Música ainda carregando, tente de novo.", "info", "warn");
      return;
    }
    const diff = song.meta.charts.some((c) => c.difficulty === difficulty) ? difficulty : song.meta.charts[0]!.difficulty;
    this.ctx.session.selectedSongId = id;
    this.ctx.session.selectedDifficulty = diff;
    void this.go("play", { songId: id, difficulty: diff, autoplay: false }, "zoom");
  }

  private confirmDelete(r: UserSongRecord): void {
    openModal({
      title: "Apagar música?",
      jp: "削除",
      text: `"${r.meta.title}" e os charts dela serão apagados deste aparelho. Seus recordes continuam salvos caso você importe de novo.`,
      actions: [
        { label: "Cancelar", variant: "ghost" },
        {
          label: "Apagar",
          variant: "danger",
          icon: "trash",
          onClick: () => {
            void (async () => {
              try {
                await this.store.delete(r.id);
                await this.refreshLibrary();
                toast("Música apagada.", "trash", "info");
              } catch (err) {
                toast(err instanceof Error ? err.message : String(err), "info", "warn");
              }
            })();
          },
        },
      ],
    });
  }

  private async refreshLibrary(): Promise<void> {
    const lib = this.ctx.library;
    if (lib instanceof HttpSongLibrary) await lib.refreshUserSongs();
    if (this.alive) await this.renderList();
  }

  // ======================================================================
  // queue / processing
  // ======================================================================

  private async startQueue(files: File[]): Promise<void> {
    if (this.busy) return;
    this.queue = files.slice();
    this.queueTotal = files.length;
    this.auto = false;
    await this.next();
  }

  private async next(): Promise<void> {
    this.stopPreview();
    this.releaseJob();
    const file = this.queue.shift();
    if (!file) {
      if (this.state !== "done") this.renderIdle();
      return;
    }
    await this.process(file);
  }

  private queueLabel(): string {
    if (this.queueTotal <= 1) return "";
    return `${this.queueTotal - this.queue.length} de ${this.queueTotal}`;
  }

  private renderWork(job: Pick<Job, "fileName" | "coverUrl">, step: Step, progress = 0, sub = ""): void {
    this.state = "work";
    let wrap = this.mainEl.querySelector<HTMLElement>(".lm-imp__work");
    if (!wrap) {
      wrap = h(
        "div",
        { class: "lm-imp__work", style: "display:contents" },
        h("h2", { class: "lm-imp__h" }, "Preparando a música", h("small", { class: "lm-imp__q" })),
        h(
          "div",
          { class: "lm-imp__file" },
          h("span", { class: "lm-imp__art" }),
          h("div", { style: "min-width:0" }, h("b", { class: "lm-imp__fname" }), h("span", { class: "lm-imp__fsub" })),
        ),
        h("ol", { class: "lm-imp__steps" }, STEPS.map(([id, label]) => h("li", { "data-step": id }, label))),
        h("div", { class: "lm-imp__bar", role: "progressbar", "aria-valuemin": "0", "aria-valuemax": "100" }, h("i")),
        h("div", { class: "lm-imp__row lm-imp__row--end" }, button({ label: "Cancelar", icon: "close", variant: "ghost", sound: "back", cls: "lm-imp__cancel", onClick: () => this.confirmCancel() })),
      );
      this.setMain(wrap);
    }
    setText(wrap.querySelector(".lm-imp__q")!, this.queueLabel());
    setText(wrap.querySelector(".lm-imp__fname")!, job.fileName);
    setText(wrap.querySelector(".lm-imp__fsub")!, sub);
    const art = wrap.querySelector<HTMLElement>(".lm-imp__art")!;
    if (job.coverUrl && art.dataset.url !== job.coverUrl) {
      art.dataset.url = job.coverUrl;
      art.replaceChildren(h("img", { src: job.coverUrl, alt: "" }));
    }
    const at = STEPS.findIndex(([id]) => id === step);
    wrap.querySelectorAll<HTMLElement>("[data-step]").forEach((li, i) => {
      li.classList.toggle("is-done", i < at);
      li.classList.toggle("is-on", i === at);
    });
    const total = (at + Math.max(0, Math.min(1, progress))) / STEPS.length;
    const bar = wrap.querySelector<HTMLElement>(".lm-imp__bar")!;
    bar.style.setProperty("--p", total.toFixed(3));
    bar.setAttribute("aria-valuenow", String(Math.round(total * 100)));
  }

  private confirmCancel(): void {
    openModal({
      title: "Cancelar a importação?",
      text: this.queue.length ? "A música atual e as próximas da fila não serão importadas." : "A música atual não será importada.",
      actions: [
        { label: "Continuar", variant: "ghost" },
        {
          label: "Cancelar importação",
          variant: "danger",
          onClick: () => {
            this.queue = [];
            this.abort?.abort();
          },
        },
      ],
    });
  }

  private check(signal: AbortSignal): void {
    if (signal.aborted || !this.alive) throw new Cancelled();
  }

  private async process(file: File): Promise<void> {
    this.busy = true;
    const ac = new AbortController();
    this.abort = ac;
    const signal = ac.signal;
    const base = { fileName: file.name || "arquivo de áudio", coverUrl: undefined as string | undefined };
    try {
      this.renderWork(base, "read", 0, mb(file.size));
      if (file.size > MAX_AUDIO_BYTES) throw new UserSongError(`Arquivo grande demais (${mb(file.size)}; máximo ${mb(MAX_AUDIO_BYTES)}).`, "unsupported");
      if (file.size < 1024) throw new UserSongError("Este arquivo está vazio ou incompleto.", "unsupported");
      await this.store.ensureSpace(file.size);
      const bytes = await file.arrayBuffer();
      this.check(signal);
      // the stored copy is the original compressed file
      const audio = new Blob([bytes], { type: file.type || "application/octet-stream" });
      const tags = readTags(new Uint8Array(bytes));
      const fromName = parseFileName(file.name || "");
      const title = tags.title ?? fromName.title;
      const artist = tags.artist ?? fromName.artist;
      const coverBlob = await coverFromPicture(tags.picture);
      tags.picture = undefined; // free the bytes
      const coverUrl = coverBlob ? URL.createObjectURL(coverBlob) : undefined;
      base.coverUrl = coverUrl;
      this.renderWork(base, "decode", 0, [artist, title].filter(Boolean).join(" — "));
      let buffer: AudioBuffer;
      try {
        buffer = await decodeForAnalysis(bytes, this.ctx.audio.context);
      } catch (err) {
        console.warn("[import] decodeAudioData falhou", err);
        throw new UserSongError(
          "Não foi possível ler este áudio. O formato pode não ser suportado por este aparelho ou o arquivo pode estar corrompido/protegido (DRM). Tente MP3, M4A, OGG ou WAV.",
          "unsupported",
        );
      }
      this.check(signal);
      const durationMs = (buffer.length / buffer.sampleRate) * 1000;
      if (durationMs < 20000) throw new UserSongError("A música é curta demais (mínimo de 20 segundos).", "unsupported");
      if (durationMs > MAX_DURATION_MS) throw new UserSongError("A música é longa demais (máximo de 15 minutos).", "unsupported");
      this.renderWork(base, "analyze", 0, `${fmtTime(durationMs)} · ${mb(file.size)}`);
      const analysis = await analyzeAudioAsync(buffer.getChannelData(0), buffer.sampleRate, {
        signal,
        onProgress: (p) => this.alive && this.renderWork(base, "analyze", p, `${fmtTime(durationMs)} · ${Math.round(p * 100)}%`),
      });
      this.check(signal);
      const scenes = sceneList(this.ctx.renderer.scenes);
      const sceneId = scenes.length ? scenes[hashStr(title) % scenes.length]!.id : menuScene(this.ctx.renderer);
      const grid = { bpm: analysis.tempo.bpm, offsetMs: analysis.tempo.offsetMs };
      this.job = {
        file,
        fileName: base.fileName,
        mime: file.type || "",
        audio,
        tags,
        analysis,
        buffer,
        coverBlob,
        coverUrl,
        coverFromTags: !!coverBlob,
        detected: { ...grid },
        grid,
        title,
        artist,
        genre: guessGenre(tags.genre) ?? "pop",
        scene: sceneId,
        lanesExpert: 4,
        lanesMaster: 6,
      };
      this.abort = null;
      this.busy = false;
      if (this.auto) await this.generate();
      else this.renderReview();
    } catch (err) {
      this.busy = false;
      this.abort = null;
      if (base.coverUrl && !this.job) URL.revokeObjectURL(base.coverUrl);
      if (isAbort(err)) {
        toast("Importação cancelada.", "close", "info");
        this.queue = [];
        this.releaseJob();
        if (this.alive) this.renderIdle();
        return;
      }
      this.showError(base.fileName, err);
    }
  }

  private showError(fileName: string, err: unknown): void {
    console.warn("[import] falha", err);
    if (!this.alive) return;
    this.state = "done";
    const msg = err instanceof Error ? err.message : String(err);
    const hasNext = this.queue.length > 0;
    this.setMain(
      h("h2", { class: "lm-imp__h" }, "Não deu para importar", h("small", null, this.queueLabel())),
      h("div", { class: "lm-imp__file" }, h("span", { class: "lm-imp__art" }, icon("info")), h("div", { style: "min-width:0" }, h("b", null, fileName))),
      h("div", { class: "lm-imp__err", role: "alert", "data-testid": "import-error" }, msg),
      h(
        "div",
        { class: "lm-imp__row lm-imp__row--end" },
        hasNext
          ? button({ label: "Próxima música", icon: "next", variant: "primary", onClick: () => void this.next() })
          : button({ label: "Escolher outro arquivo", icon: "upload", variant: "primary", onClick: () => (this.renderIdle(), this.input.click()) }),
        button({ label: "Voltar", variant: "ghost", sound: "back", onClick: () => ((this.queue = []), this.renderIdle()) }),
      ),
    );
  }

  // ======================================================================
  // review
  // ======================================================================

  private async openEdit(id: string): Promise<void> {
    if (this.busy || this.state === "work") return;
    this.stopPreview();
    this.releaseJob();
    const rec = await this.store.get(id).catch(() => undefined);
    if (!rec || !this.alive) {
      toast("Música não encontrada.", "info", "warn");
      return;
    }
    const lib = this.ctx.library.byId(id);
    const m = rec.meta;
    this.queue = [];
    this.queueTotal = 1;
    this.job = {
      editId: id,
      fileName: rec.fileName,
      mime: rec.mime,
      tags: {},
      analysis: rec.analysis as Analysis,
      coverUrl: lib?.coverUrl,
      coverFromTags: true, // keep the stored cover
      detected: { ...rec.detected },
      grid: { bpm: m.bpm, offsetMs: m.offsetMs },
      title: m.title,
      artist: m.artist === "Artista desconhecido" ? "" : m.artist,
      genre: m.genre,
      scene: m.scene,
      lanesExpert: rec.options.lanesExpert,
      lanesMaster: rec.options.lanesMaster,
    };
    this.renderReview();
  }

  private renderReview(): void {
    const job = this.job;
    if (!job || !job.analysis) return;
    this.state = "review";
    this.taps = [];
    const a = job.analysis;
    const edit = !!job.editId;

    const field = (label: string, control: HTMLElement, wide = false): HTMLElement =>
      h("label", { class: `lm-imp__field${wide ? " lm-imp__field--wide" : ""}` }, h("span", null, label), control);

    const titleIn = h("input", { class: "lm-imp__input", type: "text", value: job.title, maxlength: "100", autocomplete: "off", spellcheck: "false", "data-testid": "import-title" });
    titleIn.addEventListener("input", () => (job.title = titleIn.value));
    const artistIn = h("input", { class: "lm-imp__input", type: "text", value: job.artist, maxlength: "100", autocomplete: "off", spellcheck: "false", placeholder: "Artista" });
    artistIn.addEventListener("input", () => (job.artist = artistIn.value));
    const genreSel = h("select", { class: "lm-imp__input" }, GENRES.map(([g, n]) => h("option", { value: g, selected: g === job.genre }, n)));
    genreSel.addEventListener("change", () => (job.genre = genreSel.value as Genre));
    const scenes = sceneList(this.ctx.renderer.scenes);
    const sceneSel = h("select", { class: "lm-imp__input" }, scenes.map((s) => h("option", { value: s.id, selected: s.id === job.scene }, s.name)));
    if (!scenes.some((s) => s.id === job.scene) && scenes[0]) job.scene = scenes[0].id;
    sceneSel.addEventListener("change", () => {
      job.scene = sceneSel.value;
      this.ctx.renderer.setScene(job.scene, { fadeMs: 700 });
    });
    this.ctx.renderer.setScene(job.scene, { fadeMs: 900 });

    // ---- tempo
    const bpmOut = h("output", { class: "lm-num", "data-testid": "import-bpm" });
    const offOut = h("output", { class: "lm-num" });
    const conf = h("div", { class: "lm-imp__conf" });
    const showGrid = (): void => {
      setText(bpmOut, fmtBpm(job.grid.bpm));
      setText(offOut, `${Math.round(job.grid.offsetMs)} ms`);
      const c = a.tempo.confidence;
      const changed = Math.abs(job.grid.bpm - job.detected.bpm) > 0.001 || Math.abs(job.grid.offsetMs - job.detected.offsetMs) > 0.05;
      conf.replaceChildren();
      append(conf, [
        h("span", null, "Ritmo detectado: ", h("b", null, `${fmtBpm(job.detected.bpm)} BPM`), ` · confiança ${c >= 0.7 ? "alta" : c >= 0.45 ? "média" : "baixa"}`),
        changed ? h("span", { class: "lm-imp__warn" }, "· ajustado por você") : null,
        changed ? button({ label: "Restaurar", size: "sm", variant: "ghost", onClick: () => ((job.grid = { ...job.detected }), showGrid(), this.restartPreview()) }) : null,
      ]);
    };
    const setGrid = (g: Grid): void => {
      const bar = (4 * 60000) / g.bpm;
      job.grid = { bpm: Math.max(40, Math.min(300, Math.round(g.bpm * 1000) / 1000)), offsetMs: Math.round((((g.offsetMs % bar) + bar) % bar) * 10) / 10 };
      showGrid();
      this.restartPreview();
    };
    const adj = (label: string, fn: () => void, title?: string): HTMLButtonElement => button({ label, size: "sm", variant: "glass", title, sound: "tap", onClick: fn });
    const bpmRow = h(
      "div",
      { class: "lm-imp__adj" },
      adj("÷2", () => setGrid({ ...job.grid, bpm: job.grid.bpm / 2 }), "Metade do BPM"),
      adj("−0,1", () => setGrid({ ...job.grid, bpm: job.grid.bpm - 0.1 })),
      bpmOut,
      adj("+0,1", () => setGrid({ ...job.grid, bpm: job.grid.bpm + 0.1 })),
      adj("×2", () => setGrid({ ...job.grid, bpm: job.grid.bpm * 2 }), "Dobro do BPM"),
    );
    const offRow = h(
      "div",
      { class: "lm-imp__adj" },
      adj("−10", () => setGrid({ ...job.grid, offsetMs: job.grid.offsetMs - 10 })),
      adj("−1", () => setGrid({ ...job.grid, offsetMs: job.grid.offsetMs - 1 })),
      offOut,
      adj("+1", () => setGrid({ ...job.grid, offsetMs: job.grid.offsetMs + 1 })),
      adj("+10", () => setGrid({ ...job.grid, offsetMs: job.grid.offsetMs + 10 })),
    );
    this.beatDot = h("span", { class: "lm-imp__beat", "aria-hidden": "true" });
    const listenBtn = button({
      label: "Ouvir com metrônomo",
      icon: "metronome",
      variant: "secondary",
      cls: "lm-imp__listen",
      onClick: () => (this.pv ? this.stopPreview() : void this.startPreview(job)),
    });
    const tapPad = button({ label: "Toque no ritmo", icon: "hand", variant: "glass", cls: "lm-imp__pad lm-noripple", sound: "none" });
    tapPad.addEventListener("pointerdown", (e) => {
      e.preventDefault();
      if (!this.pv) {
        toast("Toque em \u201cOuvir com metrônomo\u201d e depois toque no ritmo.", "metronome", "info");
        return;
      }
      const t = this.previewSongMs();
      this.taps.push(t);
      if (this.taps.length > 16) this.taps.shift();
      this.beatDot?.classList.add("is-hit");
      setTimeout(() => this.beatDot?.classList.remove("is-hit"), 90);
      if (this.taps.length >= 4 && this.taps.length % 4 === 0) {
        const g = gridFromTaps(this.taps, job.grid);
        job.grid = g;
        showGrid();
        toast(`Ajustado pelos seus toques: ${fmtBpm(g.bpm)} BPM`, "metronome", "ok");
      }
    });
    showGrid();

    const lanesE = segmented<4 | 6>([{ value: 4, label: "4 faixas" }, { value: 6, label: "6 faixas" }], job.lanesExpert, (v) => (job.lanesExpert = v));
    const lanesM = segmented<4 | 6>([{ value: 4, label: "4 faixas" }, { value: 6, label: "6 faixas" }], job.lanesMaster, (v) => (job.lanesMaster = v));

    const art = h("span", { class: "lm-imp__art" }, job.coverUrl ? h("img", { src: job.coverUrl, alt: "" }) : icon("disc"));
    const hasNext = this.queue.length > 0;
    const actions = h(
      "div",
      { class: "lm-imp__row lm-imp__row--end" },
      hasNext && !edit
        ? button({
            label: "Gerar todas sem revisar",
            variant: "ghost",
            title: "Usa o ritmo detectado nesta e nas próximas músicas da fila",
            onClick: () => {
              this.auto = true;
              void this.generate();
            },
          })
        : null,
      button({ label: edit ? "Cancelar" : "Descartar", variant: "ghost", sound: "back", onClick: () => (edit ? (this.releaseJob(), this.renderIdle()) : void this.next()) }),
      button({ label: edit ? "Salvar e regerar charts" : "Gerar charts", icon: "sparkle", variant: "primary", sound: "confirm", cls: "lm-imp__generate", onClick: () => void this.generate() }),
    );

    this.setMain(
      h("h2", { class: "lm-imp__h" }, edit ? "Editar música" : "Revise e gere os charts", h("small", null, this.queueLabel())),
      h(
        "div",
        { class: "lm-imp__scroll lm-scroll" },
        h(
          "div",
          { class: "lm-imp__form" },
          h(
            "div",
            { class: "lm-imp__file lm-imp__field--wide" },
            art,
            h("div", { style: "min-width:0" }, h("b", null, job.fileName), h("span", null, `${fmtTime(a.durationMs)} · ${a.onsets.t.length} batidas detectadas`)),
          ),
          field("Título", titleIn),
          field("Artista", artistIn),
          field("Gênero", genreSel),
          field("Cenário", sceneSel),
          h(
            "div",
            { class: "lm-imp__tempo" },
            field("BPM", bpmRow),
            field("Início do compasso (offset)", offRow),
            conf,
            h("div", { class: "lm-imp__tap" }, listenBtn, tapPad, this.beatDot),
            h("p", { class: "lm-imp__p lm-imp__field--wide" }, "Ouça: o clique agudo deve cair no primeiro tempo de cada compasso. Se estiver adiantado ou atrasado, ajuste o offset ou toque no ritmo por alguns compassos."),
          ),
          field("Expert", lanesE.el),
          field("Master", lanesM.el),
        ),
      ),
      actions,
    );
  }

  // ======================================================================
  // metronome preview + tap
  // ======================================================================

  private async ensureBuffer(job: Job): Promise<AudioBuffer | null> {
    if (job.buffer) return job.buffer;
    if (!job.editId) return null;
    const blob = await this.store.audio(job.editId);
    if (!blob) return null;
    try {
      job.buffer = await decodeForAnalysis(await blob.arrayBuffer(), this.ctx.audio.context);
    } catch (err) {
      console.warn("[import] não foi possível decodificar para a prévia", err);
      return null;
    }
    return job.buffer;
  }

  private async startPreview(job: Job, fromMs?: number): Promise<void> {
    this.stopPreview();
    const buffer = await this.ensureBuffer(job);
    if (!buffer || !this.alive || this.job !== job) {
      if (!buffer) toast("Não foi possível tocar a prévia.", "info", "warn");
      return;
    }
    const ac = this.ctx.audio.context;
    try {
      await ac.resume();
    } catch {
      /* ignore */
    }
    try {
      this.ctx.audio.stopPreview(150);
    } catch {
      /* ignore */
    }
    suspendMenuMusic(true);
    const a = job.analysis!;
    const songStart = fromMs ?? suggestPreview(a, PREVIEW_MS).startMs;
    const len = Math.min(PREVIEW_MS, a.durationMs - songStart);
    const s = this.ctx.settings.get().audio;
    const gain = ac.createGain();
    gain.gain.value = Math.max(0.05, s.master) * Math.max(0.2, s.music);
    gain.connect(ac.destination);
    const src = ac.createBufferSource();
    src.buffer = buffer;
    src.connect(gain);
    const t0 = ac.currentTime + 0.08;
    src.start(t0, songStart / 1000, len / 1000);
    const nodes: AudioScheduledSourceNode[] = [src];
    const spb = 60000 / job.grid.bpm;
    for (const bt of beatTimes(job.grid, songStart, songStart + len)) {
      const down = Math.round((bt - job.grid.offsetMs) / spb) % 4 === 0;
      const at = t0 + (bt - songStart) / 1000;
      const o = ac.createOscillator();
      const g = ac.createGain();
      o.frequency.value = down ? 1760 : 1180;
      g.gain.setValueAtTime(0, at);
      g.gain.linearRampToValueAtTime(down ? 0.45 : 0.3, at + 0.002);
      g.gain.exponentialRampToValueAtTime(0.001, at + 0.06);
      o.connect(g).connect(gain);
      o.start(at);
      o.stop(at + 0.07);
      nodes.push(o);
    }
    this.pv = { src, nodes, ctxStart: t0, songStart, gain };
    this.mainEl.querySelector(".lm-imp__listen .lm-btn__label")?.replaceChildren("Parar");
    this.pvTimer = window.setTimeout(() => this.stopPreview(), len + 200);
    const tick = (): void => {
      if (!this.pv || !this.beatDot) return;
      const ms = this.previewSongMs();
      const k = Math.floor((ms - job.grid.offsetMs) / spb);
      const phase = (ms - job.grid.offsetMs) / spb - k;
      this.beatDot.classList.toggle("is-down", phase < 0.18 && ((k % 4) + 4) % 4 === 0);
      this.beatDot.style.opacity = String(1 - 0.7 * phase);
      this.beatRaf = requestAnimationFrame(tick);
    };
    this.beatRaf = requestAnimationFrame(tick);
  }

  /** Song position (ms) currently heard in the preview. */
  private previewSongMs(): number {
    const pv = this.pv;
    if (!pv) return 0;
    const ac = this.ctx.audio.context;
    const lat = (ac.outputLatency || 0) + (ac.baseLatency || 0);
    return pv.songStart + (ac.currentTime - lat - pv.ctxStart) * 1000;
  }

  private restartPreview(): void {
    if (!this.pv || !this.job) return;
    const at = Math.max(0, this.previewSongMs());
    void this.startPreview(this.job, at);
  }

  private stopPreview(): void {
    clearTimeout(this.pvTimer);
    cancelAnimationFrame(this.beatRaf);
    const pv = this.pv;
    this.pv = null;
    if (pv) {
      for (const n of pv.nodes) {
        try {
          n.stop();
        } catch {
          /* already stopped */
        }
        n.disconnect();
      }
      pv.gain.disconnect();
      suspendMenuMusic(false);
    }
    this.mainEl?.querySelector(".lm-imp__listen .lm-btn__label")?.replaceChildren("Ouvir com metrônomo");
    this.beatDot?.classList.remove("is-down");
  }

  private releaseJob(): void {
    const job = this.job;
    this.job = null;
    if (job?.coverUrl && !job.editId) URL.revokeObjectURL(job.coverUrl);
    if (job) job.buffer = undefined;
  }

  // ======================================================================
  // generate + save
  // ======================================================================

  private async generate(): Promise<void> {
    const job = this.job;
    if (!job || !job.analysis || this.busy) return;
    this.stopPreview();
    this.busy = true;
    const ac = new AbortController();
    this.abort = ac;
    const base = { fileName: job.fileName, coverUrl: job.coverUrl };
    const a = job.analysis;
    try {
      const edit = job.editId;
      const taken = await this.store.ids();
      const id = edit ?? makeSongId(job.title || "musica", new Set([...taken, ...this.ctx.library.songs().map((s) => s.meta.id)]));
      this.renderWork(base, "generate", 0, job.title);
      const charts: GeneratedChart[] = await generateChartsAsync(
        a,
        job.grid,
        { songId: id, author: "NoteX Auto-Chart", lanesExpert: job.lanesExpert, lanesMaster: job.lanesMaster },
        { signal: ac.signal, onProgress: (p) => this.alive && this.renderWork(base, "generate", p, job.title) },
      );
      this.check(ac.signal);
      const scene = sceneList(this.ctx.renderer.scenes).find((s) => s.id === job.scene);
      const palette = paletteFor(scene);
      const title = job.title.trim() || parseFileName(job.fileName).title;
      const artist = job.artist.trim() || "Artista desconhecido";
      const meta: SongMeta = {
        format: "luminote-song",
        version: 1,
        id,
        title,
        artist,
        genre: job.genre,
        category: "personal",
        bpm: Math.round(job.grid.bpm * 1000) / 1000,
        ...(Math.abs(job.grid.bpm - Math.round(job.grid.bpm)) > 0.004 ? { bpmDisplay: String(Math.round(job.grid.bpm)) } : {}),
        offsetMs: charts[0]!.chart.timing.offsetMs,
        durationMs: a.durationMs,
        audio: "audio",
        cover: "cover",
        preview: suggestPreview(a),
        scene: job.scene,
        palette,
        license: { ...PERSONAL_LICENSE },
        charts: charts.map((c) => c.ref),
        tags: ["minhas músicas"],
        description: `Importada de ${job.fileName}`,
      };
      const errs = validateSongMeta(meta);
      for (const c of charts) errs.push(...checkChartAgainstSong(meta, c.ref, parseChart(c.chart)));
      if (errs.length) throw new Error(`Os charts gerados não passaram na validação: ${errs[0]}`);
      this.renderWork(base, "save", 0.3, title);
      const options = { lanesExpert: job.lanesExpert, lanesMaster: job.lanesMaster };
      if (edit) {
        await this.store.replaceCharts(
          edit,
          charts.map((c) => c.chart),
          { meta, options },
        );
      } else {
        let coverBlob = job.coverBlob ?? null;
        if (!coverBlob) coverBlob = await generatedCover(title, job.artist.trim(), palette);
        await this.store.save({
          record: {
            id,
            meta,
            analysis: a,
            fileName: job.fileName,
            mime: job.mime,
            options,
            detected: { ...job.detected },
          },
          audio: job.audio!,
          cover: coverBlob,
          charts: charts.map((c) => c.chart),
        });
      }
      this.highlight = id;
      await this.refreshLibrary();
      this.busy = false;
      this.abort = null;
      if (!this.alive) return;
      if (this.auto && this.queue.length) {
        toast(`"${title}" importada.`, "check", "ok");
        await this.next();
        return;
      }
      this.renderDone(id, charts, !!edit);
    } catch (err) {
      this.busy = false;
      this.abort = null;
      if (isAbort(err)) {
        toast("Importação cancelada.", "close", "info");
        this.queue = [];
        this.releaseJob();
        if (this.alive) this.renderIdle();
        return;
      }
      this.showError(job.fileName, err);
    }
  }

  private renderDone(id: string, charts: GeneratedChart[], edited: boolean): void {
    this.state = "done";
    const song: LoadedSong | undefined = this.ctx.library.byId(id);
    const warnings = charts.flatMap((c) => c.warnings.map((w) => `${DIFF_NAMES[c.chart.difficulty]}: ${w}`));
    const hasNext = this.queue.length > 0;
    this.releaseJob();
    this.setMain(
      h("h2", { class: "lm-imp__h" }, edited ? "Charts atualizados!" : "Pronto para jogar!", h("small", null, this.queueLabel())),
      h(
        "div",
        { class: "lm-imp__scroll lm-scroll lm-imp__done" },
      h(
        "div",
        { class: "lm-imp__file" },
        song ? cover(song.coverUrl, "", song.meta.title) : h("span", { class: "lm-imp__art" }),
        h("div", { style: "min-width:0" }, h("b", { "data-testid": "import-done-title" }, song?.meta.title ?? id), h("span", null, song ? `${song.meta.artist} · ${fmtBpm(song.meta.bpm)} BPM · ${fmtTime(song.meta.durationMs)}` : "")),
      ),
      h(
        "div",
        { class: "lm-imp__diffs" },
        charts.map((c) =>
          h(
            "div",
            { class: `lm-imp__diff lm-imp__diff--${c.chart.difficulty}` },
            h("span", null, DIFF_NAMES[c.chart.difficulty]),
            h("b", { class: "lm-num" }, String(c.ref.level)),
            h("span", null, `${(c.ref.stars ?? 0).toFixed(1).replace(".", ",")}★`),
            h("span", null, `${c.ref.noteCount} notas`),
            h("span", null, `${c.chart.lanes} faixas`),
          ),
        ),
      ),
      warnings.length ? h("p", { class: "lm-imp__warn" }, "Esta música tem poucas batidas marcadas em algumas partes; as dificuldades mais altas ficaram um pouco mais leves que o normal.") : null,
      h("p", { class: "lm-imp__p" }, "Você encontra esta música em \u201cMinhas músicas\u201d na biblioteca. Recordes e resultados funcionam como nas músicas oficiais."),
      ),
      h(
        "div",
        { class: "lm-imp__row lm-imp__row--end" },
        hasNext ? button({ label: "Próxima música", icon: "next", variant: "secondary", onClick: () => void this.next() }) : button({ label: "Importar outra", icon: "upload", variant: "ghost", onClick: () => (this.renderIdle(), this.input.click()) }),
        button({ label: "Biblioteca", icon: "library", variant: "ghost", onClick: () => void this.go("library", { songId: id }, "slide-left") }),
        button({ label: "Jogar agora", icon: "play", variant: "primary", sound: "confirm", cls: "lm-imp__playnow", onClick: () => this.playSong(id) }),
      ),
    );
  }

}

export function createImportScreen(ctx: ConstructorParameters<typeof ImportScreen>[1]): ImportScreen {
  return new ImportScreen("import", ctx);
}
