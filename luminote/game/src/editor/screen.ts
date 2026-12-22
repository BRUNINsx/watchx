/**
 * Chart editor screen (Agent 4 — Engenharia). Landscape, touch-first.
 *
 * Start view: catalog song (+ difficulty / new chart), imported audio (only
 * audio the player has rights to), .lnchart import, local drafts.
 * Edit view: horizontal timeline (waveform + beat grid + lanes as rows), side
 * panel (Notas · Tempo · Chart · Arquivo) and a transport bar.
 * Test: the real play path (ctx.createPlay + renderer.beginPlay) from the
 * playhead, using a WAV slice of the song so the controller can start there.
 */

import type { AppContext, LoadedSong, PlayController, PlayVisualOptions, Settings } from "@/contracts";
import { parseChart, serializeChart, validateChart, DIFFICULTIES, LEVEL_RANGES } from "@/core";
import type { ChartFile, Difficulty, GameEvent, LaneCount, NoteType, SongMeta } from "@/core/types";
import type { SynthName } from "@/audio";
import { noteColors, MENU_SCENE } from "@/ui/components/colors";
import { backButton, button, chip, iconButton, segmented, setChipActive, stepper, type Control } from "@/ui/components/controls";
import { h, setText } from "@/ui/components/dom";
import { icon } from "@/ui/components/icons";
import { closeAllOverlays, closeTopOverlay, openModal, toast } from "@/ui/components/overlay";
import { BaseScreen } from "@/ui/views/base";
import { encodeWav, Peaks } from "./audio-utils";
import { estimateBpm, mixToMono, TapTempo, type BpmEstimate } from "./bpm";
import { DraftStore, newId, type Draft, type DraftSummary } from "./drafts";
import editorCss from "./editor.css?inline";
import { blankChart, chartStats, ChartDoc, defaultLevel, EDIT_NOTE_TYPES, noteEnd, slugify, SNAPS, stepBeat, type ChartStats } from "./model";
import { EditorPlayer } from "./player";
import { Timeline } from "./timeline";

// ---------------------------------------------------------------------------
// Text (pt-BR)
// ---------------------------------------------------------------------------

const TYPE_LABEL: Record<NoteType, string> = { tap: "Toque", alt: "Alt", small: "Pequena", big: "Grande", hold: "Hold" };
const DIFF_LABEL: Record<Difficulty, string> = { easy: "Fácil", normal: "Normal", hard: "Difícil", expert: "Expert", master: "Mestre" };
const SNAP_LABEL: Record<number, string> = { 1: "1/1", 2: "1/2", 4: "1/4", 8: "1/8", 3: "1/3", 6: "1/6" };
const RIGHTS_NOTICE =
  "Use apenas áudio que você tem direito de usar (composição própria, licença livre ou autorização do artista). O arquivo fica só neste aparelho.";

let cssInstalled = false;
function installCss(): void {
  if (cssInstalled) return;
  cssInstalled = true;
  const s = document.createElement("style");
  s.id = "luminote-editor";
  s.textContent = editorCss;
  document.head.appendChild(s);
}

function fmtTime(ms: number): string {
  const neg = ms < 0;
  const t = Math.abs(ms);
  const m = Math.floor(t / 60000);
  const s = Math.floor((t % 60000) / 1000);
  const mm = Math.floor(t % 1000);
  return `${neg ? "−" : ""}${m}:${String(s).padStart(2, "0")}.${String(mm).padStart(3, "0")}`;
}

function fmtDate(t: number): string {
  try {
    return new Date(t).toLocaleString("pt-BR", { day: "2-digit", month: "2-digit", hour: "2-digit", minute: "2-digit" });
  } catch {
    return new Date(t).toISOString().slice(0, 16).replace("T", " ");
  }
}

function fmtNum(v: number, d = 1): string {
  return v.toLocaleString("pt-BR", { minimumFractionDigits: d, maximumFractionDigits: d });
}

function pickFile(accept: string): Promise<File | null> {
  return new Promise((resolve) => {
    const input = h("input", { type: "file", accept, style: "position:fixed;left:-9999px;opacity:0" });
    input.addEventListener("change", () => {
      resolve(input.files?.[0] ?? null);
      input.remove();
    });
    input.addEventListener("cancel", () => {
      resolve(null);
      input.remove();
    });
    document.body.appendChild(input);
    input.click();
  });
}

function bufferChannels(b: AudioBuffer): Float32Array[] {
  const out: Float32Array[] = [];
  for (let c = 0; c < b.numberOfChannels; c++) out.push(b.getChannelData(c));
  return out;
}

const HITSOUND: Record<Settings["audio"]["hitsoundSet"], SynthName> = {
  soft: "hit-soft",
  clap: "hit-clap",
  crystal: "hit-crystal",
  off: "hit-soft",
};

// ---------------------------------------------------------------------------
// Session
// ---------------------------------------------------------------------------

interface Session {
  draft: Draft;
  doc: ChartDoc;
  buffer: AudioBuffer;
  peaks: Peaks;
  mono: Float32Array;
  title: string;
  /** Catalog song when editing an official song. */
  song?: LoadedSong;
  savedRevision: number;
  autosavedRevision: number;
}

type Tab = "notes" | "tempo" | "chart" | "file";

export interface EditorDebug {
  screen: EditorScreen;
}

export class EditorScreen extends BaseScreen {
  private readonly drafts = new DraftStore();
  private player: EditorPlayer | null = null;
  private s: Session | null = null;
  private tl: Timeline | null = null;
  private tab: Tab = "notes";
  private metronome = false;
  private hitsounds = true;
  private rate = 1;
  private estimate: BpmEstimate | null = null;
  private readonly tapTempo = new TapTempo();
  private tapBpm: number | null = null;
  private autosaveTimer = 0;
  private statsTimer = 0;
  private lastStatsRev = -1;
  private stats: ChartStats | null = null;
  private refreshers: (() => void)[] = [];
  private baseRefreshers = 0;
  private test: {
    ctrl: PlayController;
    url: string;
    layer: HTMLElement;
    judge: HTMLElement;
    combo: HTMLElement;
    started: boolean;
  } | null = null;
  // start view state
  private pickSongId = "";
  private pickDiff: Difficulty = "normal";
  private pickLanes: LaneCount = 4;
  // edit view refs
  private ui: {
    time?: HTMLElement;
    beat?: HTMLElement;
    play?: HTMLButtonElement;
    undo?: HTMLButtonElement;
    redo?: HTMLButtonElement;
    dirty?: HTMLElement;
    panes?: Record<Tab, HTMLElement>;
  } = {};
  private lastTimeText = "";

  constructor(ctx: AppContext) {
    super("editor", ctx);
    this.el.classList.add("lme");
  }

  // ======================================================================
  // lifecycle
  // ======================================================================

  protected build(): void {
    installCss();
    this.el.classList.add("lm-vignette");
    this.ctx.renderer.setScene(MENU_SCENE, { fadeMs: 900 });
    this.ctx.renderer.setDim(0.62, 600);
    if (!this.player) {
      try {
        this.player = new EditorPlayer(this.ctx.audio.context);
      } catch (err) {
        console.error("[editor] player", err);
      }
    }
    this.applyVolumes();
    this.offs.push(this.ctx.settings.subscribe(() => this.applyVolumes()));
    this.listen(window, "keydown", this.onKey);
    this.listen(document, "visibilitychange", () => {
      if (document.hidden) {
        this.player?.pause();
        this.test?.ctrl.pause();
        void this.autosave();
      }
    });
    (window as unknown as { __luminoteEditor?: EditorDebug }).__luminoteEditor = { screen: this };
    if (this.s) this.renderEdit();
    else this.renderStart();
  }

  protected override teardown(): void {
    this.stopTest();
    this.player?.stop();
    void this.autosave();
    this.tl?.dispose();
    this.tl = null;
    clearTimeout(this.statsTimer);
    closeAllOverlays();
    this.ctx.renderer.setDim(0.3, 400);
  }

  private applyVolumes(): void {
    const a = this.ctx.settings.get().audio;
    this.player?.setVolumes(a.master * a.music, a.master * Math.max(0.35, a.sfx));
  }

  override onBack(): boolean {
    if (this.test) {
      this.stopTest();
      return true;
    }
    if (closeTopOverlay()) return true;
    if (this.s) {
      this.confirmClose(() => this.renderStart());
      return true;
    }
    void this.go("home", undefined, "slide-right");
    return true;
  }

  update(): void {
    const t = this.test;
    if (t) {
      if (!t.started) return;
      const f = t.ctrl.tick();
      this.ctx.renderer.setPlayFrame(f);
      setText(t.combo, f.score.combo > 1 ? `${f.score.combo} combo` : "");
      return;
    }
    const tl = this.tl;
    const s = this.s;
    if (!tl || !s) return;
    const p = this.player;
    if (p && p.playing) {
      const pos = p.positionMs();
      tl.cursorMs = pos;
      tl.follow(pos);
      tl.invalidate();
      p.pump();
      this.updateClock();
    }
    tl.draw();
  }

  // ======================================================================
  // start view
  // ======================================================================

  private renderStart(): void {
    this.player?.stop(true);
    this.tl?.dispose();
    this.tl = null;
    this.s = null;
    this.estimate = null;
    this.ui = {};
    this.refreshers = [];
    const ctx = this.ctx;
    const songs = ctx.library.songs();
    if (!this.pickSongId && songs[0]) this.pickSongId = songs[0].meta.id;

    const top = h(
      "header",
      { class: "lme-top", "data-in": "down" },
      backButton(() => this.onBack()),
      h("div", { class: "lme-top__title" }, h("span", { class: "lme-top__sub lm-jp" }, "編集"), h("h1", null, "Editor de charts")),
      h("div", { class: "lme-top__spacer" }),
    );

    // --- catalog
    const songList = h("div", { class: "lme-list lm-scroll" });
    const diffRow = h("div", { class: "lme-diffrow" });
    const lanesSeg = segmented<LaneCount>(
      [
        { value: 4, label: "4", title: "4 faixas (novo chart)" },
        { value: 6, label: "6", title: "6 faixas (novo chart)" },
      ],
      this.pickLanes,
      (v) => (this.pickLanes = v),
      "lme-seg-sm",
    );
    const editBtn = button({ label: "Editar", icon: "editor", variant: "primary", size: "sm", cls: "lme-edit-chart", title: "Editar o chart existente", onClick: () => void this.openCatalog(false) });
    const newBtn = button({ label: "Novo", icon: "plus", variant: "secondary", size: "sm", cls: "lme-new-chart", title: "Novo chart em branco", onClick: () => void this.openCatalog(true) });
    const refreshCatalog = (): void => {
      songList.replaceChildren(
        ...songs.map((s) =>
          h(
            "button",
            {
              type: "button",
              class: `lme-item lm-press ${s.meta.id === this.pickSongId ? "is-on" : ""}`,
              "data-song": s.meta.id,
              onclick: () => {
                this.pickSongId = s.meta.id;
                refreshCatalog();
              },
            },
            h(
              "span",
              { class: "lme-item__main" },
              h("span", { class: "lme-item__t" }, s.meta.title),
              h("span", { class: "lme-item__s" }, `${s.meta.artist} · ${s.meta.bpm} BPM · ${s.meta.charts.length} charts`),
            ),
          ),
        ),
      );
      if (!songs.length) songList.append(h("div", { class: "lme-empty" }, "Catálogo indisponível."));
      const song = ctx.library.byId(this.pickSongId);
      const has = new Set(song?.meta.charts.map((c) => c.difficulty) ?? []);
      if (!has.has(this.pickDiff) && song?.meta.charts[0]) this.pickDiff = song.meta.charts[0].difficulty;
      diffRow.replaceChildren(
        segmented<Difficulty>(
          DIFFICULTIES.map((d) => ({ value: d, label: `${DIFF_LABEL[d]}${has.has(d) ? "" : " +"}`, title: has.has(d) ? "Chart existente" : "Ainda não existe: crie um novo" })),
          this.pickDiff,
          (d) => {
            this.pickDiff = d;
            refreshCatalog();
          },
          "lme-seg-sm lme-diffs",
        ).el,
      );
      editBtn.disabled = !has.has(this.pickDiff);
    };
    refreshCatalog();

    const catalog = h(
      "section",
      { class: "lme-card lme-card--catalog lm-panel lm-edge", "data-in": "left" },
      h("h2", null, icon("library"), "Catálogo"),
      songList,
      diffRow,
      h("div", { class: "lme-row lme-row--2" }, lanesSeg.el, editBtn, newBtn),
    );

    // --- import
    const imp = h(
      "section",
      { class: "lme-card lm-panel lm-edge lm-scroll", "data-in": "up" },
      h("h2", null, icon("upload"), "Seu áudio"),
      h("p", null, "Crie um chart para um áudio do aparelho. O BPM é estimado automaticamente."),
      h("div", { class: "lme-notice", role: "note" }, icon("shield"), h("span", null, RIGHTS_NOTICE)),
      button({ label: "Escolher áudio", icon: "disc", variant: "primary", size: "sm", cls: "lme-import-audio", onClick: () => void this.importAudio() }),
      button({ label: "Importar .lnchart", icon: "code", variant: "glass", size: "sm", onClick: () => void this.importChart() }),
    );

    // --- drafts
    const draftList = h("div", { class: "lme-list lm-scroll" }, h("div", { class: "lme-empty" }, "Carregando…"));
    const drafts = h(
      "section",
      { class: "lme-card lm-panel lm-edge", "data-in": "right" },
      h("h2", null, icon("history"), "Rascunhos"),
      draftList,
    );
    const fillDrafts = (list: DraftSummary[]): void => {
      if (!list.length) {
        draftList.replaceChildren(h("div", { class: "lme-empty" }, "Nenhum rascunho ainda. Eles são salvos automaticamente enquanto você edita."));
        return;
      }
      draftList.replaceChildren(
        ...list.map((d) =>
          h(
            "div",
            { class: "lme-item", "data-draft": d.id },
            h(
              "button",
              { type: "button", class: "lme-item__main", style: "background:none;border:0;padding:0;text-align:left;cursor:pointer", onclick: () => void this.openDraft(d.id) },
              h("span", { class: "lme-item__t" }, d.name),
              h(
                "span",
                { class: "lme-item__s" },
                `${DIFF_LABEL[d.difficulty as Difficulty] ?? d.difficulty} · ${d.lanes} faixas · ${d.notes} notas · ${fmtDate(d.updatedAt)}${d.savedAt ? "" : " · auto"}`,
              ),
            ),
            iconButton("trash", "Apagar rascunho", () => {
              openModal({
                title: "Apagar rascunho?",
                text: `"${d.name}" será apagado deste aparelho.`,
                actions: [
                  { label: "Cancelar", variant: "glass" },
                  {
                    label: "Apagar",
                    variant: "danger",
                    icon: "trash",
                    onClick: () => {
                      void this.drafts.remove(d.id).then(() => this.drafts.list().then(fillDrafts));
                    },
                  },
                ],
              });
            }),
          ),
        ),
      );
    };
    void this.drafts.list().then((l) => {
      if (this.alive && !this.s) fillDrafts(l);
    });

    this.el.classList.remove("is-testing");
    this.el.replaceChildren(top, h("main", { class: "lme-start" }, catalog, imp, drafts));
  }

  // ======================================================================
  // opening sessions
  // ======================================================================

  private busy(text: string): { close: () => void } {
    return openModal({ title: text, jp: "読込中", text: "Aguarde um instante…", actions: [], dismissable: false });
  }

  private async openCatalog(fresh: boolean): Promise<void> {
    const song = this.ctx.library.byId(this.pickSongId);
    if (!song) return;
    const wait = this.busy("Carregando música");
    try {
      const buffer = await this.ctx.audio.load(song.audioUrl);
      let chart: ChartFile;
      if (!fresh && song.meta.charts.some((c) => c.difficulty === this.pickDiff)) {
        const parsed = await this.ctx.library.loadChart(song, this.pickDiff);
        chart = JSON.parse(JSON.stringify(parsed.def)) as ChartFile;
      } else {
        chart = blankChart(song.meta.id, song.meta.bpm, song.meta.offsetMs, this.pickLanes, this.pickDiff);
        chart.author = "";
      }
      const now = Date.now();
      const draft: Draft = {
        id: newId(),
        name: `${song.meta.title} — ${DIFF_LABEL[chart.difficulty]}${fresh ? " (novo)" : ""}`,
        source: { kind: "catalog", songId: song.meta.id },
        chart,
        createdAt: now,
        updatedAt: now,
        savedAt: 0,
      };
      this.startSession(draft, buffer, song.meta.title, song);
    } catch (err) {
      console.error("[editor] abrir música", err);
      toast("Não foi possível abrir a música.", "info", "warn");
    } finally {
      wait.close();
    }
  }

  private async decodeFile(blob: Blob): Promise<AudioBuffer> {
    const ab = await blob.arrayBuffer();
    return await this.ctx.audio.context.decodeAudioData(ab);
  }

  private async importAudio(pending?: ChartFile): Promise<void> {
    const file = await pickFile("audio/*");
    if (!file) return;
    if (file.size > 40 * 1024 * 1024) {
      toast("Arquivo muito grande (máx. 40 MB).", "info", "warn");
      return;
    }
    const wait = this.busy("Analisando áudio");
    try {
      await this.ctx.audio.unlock().catch(() => undefined);
      const buffer = await this.decodeFile(file);
      const title = file.name.replace(/\.[^.]+$/, "") || "Minha música";
      const audioKey = newId("a");
      await this.drafts.putAudio(audioKey, file);
      let chart = pending;
      if (!chart) {
        const mono = mixToMono(bufferChannels(buffer));
        const est = estimateBpm(mono, buffer.sampleRate, { maxSeconds: 60, startSec: Math.min(20, buffer.duration / 4) });
        this.estimate = est;
        const bpm = est ? Math.round(est.bpm * 10) / 10 : 120;
        let off = est ? est.offsetMs : 0;
        const period = 60000 / bpm;
        if (est) off = ((off % period) + period) % period;
        chart = blankChart(slugify(title), bpm, Math.round(off), this.pickLanes, "normal");
      }
      const now = Date.now();
      const draft: Draft = {
        id: newId(),
        name: title,
        source: { kind: "import", audioKey, fileName: file.name, title },
        chart,
        createdAt: now,
        updatedAt: now,
        savedAt: 0,
      };
      const est = this.estimate;
      this.startSession(draft, buffer, title);
      if (est && !pending) {
        this.tab = "tempo";
        this.renderPanes();
        toast(`BPM estimado: ${fmtNum(est.bpm, 1)} (${Math.round(est.confidence * 100)}% de confiança)`, "sparkle", "info");
      }
    } catch (err) {
      console.error("[editor] importar áudio", err);
      toast("Não foi possível ler este áudio.", "info", "warn");
    } finally {
      wait.close();
    }
  }

  private async importChart(): Promise<void> {
    const file = await pickFile(".lnchart,application/json,.json");
    if (!file) return;
    let chart: ChartFile;
    try {
      const raw = JSON.parse(await file.text()) as unknown;
      const errs = validateChart(raw).filter((e) => !e.startsWith("notes"));
      const f = raw as ChartFile;
      if (!f || f.format !== "luminote-chart" || !Array.isArray(f.notes) || errs.some((e) => /^(format|version|lanes|timing)/.test(e))) {
        throw new Error(errs.join("; ") || "formato");
      }
      chart = f;
    } catch (err) {
      console.warn("[editor] .lnchart inválido", err);
      toast("Arquivo .lnchart inválido.", "info", "warn");
      return;
    }
    const song = this.ctx.library.byId(chart.songId);
    if (song) {
      const wait = this.busy("Carregando música");
      try {
        const buffer = await this.ctx.audio.load(song.audioUrl);
        const now = Date.now();
        this.startSession(
          { id: newId(), name: `${song.meta.title} — ${DIFF_LABEL[chart.difficulty] ?? chart.difficulty} (importado)`, source: { kind: "catalog", songId: song.meta.id }, chart, createdAt: now, updatedAt: now, savedAt: 0 },
          buffer,
          song.meta.title,
          song,
        );
      } catch (err) {
        console.error(err);
        toast("Não foi possível abrir a música.", "info", "warn");
      } finally {
        wait.close();
      }
      return;
    }
    openModal({
      title: "Escolha o áudio",
      text: `O chart é da música "${chart.songId}", que não está no catálogo. Escolha o arquivo de áudio dela. ${RIGHTS_NOTICE}`,
      actions: [
        { label: "Cancelar", variant: "glass" },
        { label: "Escolher áudio", variant: "primary", icon: "disc", onClick: () => void this.importAudio(chart) },
      ],
    });
  }

  private async openDraft(id: string): Promise<void> {
    const d = await this.drafts.get(id);
    if (!d) return;
    const wait = this.busy("Abrindo rascunho");
    try {
      if (d.source.kind === "catalog") {
        const song = this.ctx.library.byId(d.source.songId);
        if (!song) throw new Error("música do catálogo não encontrada");
        const buffer = await this.ctx.audio.load(song.audioUrl);
        this.startSession(d, buffer, song.meta.title, song);
      } else {
        const blob = await this.drafts.getAudio(d.source.audioKey);
        if (!blob) throw new Error("áudio do rascunho não encontrado");
        const buffer = await this.decodeFile(blob);
        this.startSession(d, buffer, d.source.title);
      }
    } catch (err) {
      console.error("[editor] abrir rascunho", err);
      toast("Não foi possível abrir o rascunho.", "info", "warn");
    } finally {
      wait.close();
    }
  }

  private startSession(draft: Draft, buffer: AudioBuffer, title: string, song?: LoadedSong): void {
    const mono = mixToMono(bufferChannels(buffer));
    const peaks = new Peaks(mono, buffer.sampleRate);
    const doc = new ChartDoc(draft.chart);
    this.s = { draft, doc, buffer, peaks, mono, title, song, savedRevision: draft.savedAt ? 0 : -1, autosavedRevision: 0 };
    this.tapTempo.reset();
    this.tapBpm = null;
    this.player?.setBuffer(buffer);
    if (this.player) this.player.provider = { events: (a, b, emit) => this.tickEvents(a, b, emit) };
    if (this.player) this.player.onEnded = () => this.refreshTransport();
    this.renderEdit();
  }

  // ======================================================================
  // edit view
  // ======================================================================

  private renderEdit(): void {
    const s = this.s;
    if (!s) return;
    this.refreshers = [];
    const top = h(
      "header",
      { class: "lme-top" },
      backButton(() => this.onBack()),
      h(
        "div",
        { class: "lme-top__title" },
        h("span", { class: "lme-top__sub", "data-ref": "sub" }, ""),
        h("h1", null, s.title),
      ),
      (this.ui.dirty = h("span", { class: "lme-dirty", title: "Alterações não salvas" })),
      h("div", { class: "lme-top__spacer" }),
      h(
        "div",
        { class: "lme-top__actions" },
        (this.ui.undo = iconButton("restart", "Desfazer (Ctrl+Z)", () => this.undo(), "lme-undo")),
        (this.ui.redo = iconButton("history", "Refazer (Ctrl+Shift+Z)", () => this.redo(), "lme-redo")),
        button({ label: "Salvar", icon: "check", variant: "glass", cls: "lme-save", onClick: () => void this.save() }),
        button({ label: "Testar", icon: "play", variant: "primary", cls: "lme-test-btn", onClick: () => this.askTest() }),
      ),
    );
    this.ui.redo.querySelector("svg")?.setAttribute("style", "transform:scaleX(-1)");
    const sub = top.querySelector<HTMLElement>("[data-ref=sub]")!;
    this.refreshers.push(() => {
      const m = s.doc.meta;
      setText(sub, `${DIFF_LABEL[m.difficulty]} ${m.level} · ${m.lanes} faixas · ${fmtNum(s.doc.bpm, s.doc.bpm % 1 ? 1 : 0)} BPM`);
    });

    // timeline
    const hint = h("div", { class: "lme-tl__hint" }, "Toque numa faixa: nota · arraste: rolar · pinça: zoom");
    const tlHost = h("div", { class: "lme-tl", "data-in": "left" }, hint);
    this.refreshers.push(() => (hint.hidden = s.doc.notes.length > 0));
    const side = h("aside", { class: "lme-side lm-panel lm-edge", "data-in": "right" });
    const transport = this.buildTransport();

    this.el.classList.remove("is-testing");
    this.el.replaceChildren(top, h("main", { class: "lme-main" }, tlHost, side), transport);

    this.tl?.dispose();
    const tl = new Timeline(tlHost, {
      onSeek: (ms) => this.seek(ms),
      onEdit: (kind, n) => {
        if (kind === "add") this.player?.click(n.type === "big" ? "hit-big" : HITSOUND[this.ctx.settings.get().audio.hitsoundSet], 0.8);
        this.changed();
      },
      onSelection: () => this.refresh(),
      onView: () => undefined,
    });
    this.tl = tl;
    tl.doc = s.doc;
    tl.peaks = s.peaks;
    tl.durationMs = s.buffer.duration * 1000;
    tl.colors = noteColors(this.ctx.settings.get());
    const firstNote = s.doc.notes[0];
    tl.cursorMs = this.player?.positionMs() ?? 0;
    tl.viewMs = firstNote && tl.cursorMs === 0 ? Math.max(-300, s.doc.timing.beatToMs(firstNote.beat) - 800) : tl.cursorMs - 600;
    // initial zoom: ~ 4 measures over the width (after layout)
    requestAnimationFrame(() => {
      tl.resize();
      const msPerBeat = 60000 / s.doc.bpm;
      tl.pxPerMs = Math.max(0.03, Math.min(1.2, (tlHost.clientWidth || 800) / (msPerBeat * 12)));
      tl.invalidate();
    });

    // side panel
    const tabs = segmented<Tab>(
      [
        { value: "notes", label: "Notas" },
        { value: "tempo", label: "Tempo" },
        { value: "chart", label: "Chart" },
        { value: "file", label: "Arquivo" },
      ],
      this.tab,
      (v) => {
        this.tab = v;
        this.showPane();
      },
      "lme-tabs",
    );
    const panes = {
      notes: h("div", { class: "lme-pane lm-scroll", "data-pane": "notes" }),
      tempo: h("div", { class: "lme-pane lm-scroll", "data-pane": "tempo" }),
      chart: h("div", { class: "lme-pane lm-scroll", "data-pane": "chart" }),
      file: h("div", { class: "lme-pane lm-scroll", "data-pane": "file" }),
    };
    this.ui.panes = panes;
    this.refreshers.push(() => tabs.set(this.tab));
    this.baseRefreshers = this.refreshers.length;
    side.append(tabs.el, panes.notes, panes.tempo, panes.chart, panes.file);
    this.renderPanes();
    this.refresh();
    this.updateClock();
  }

  private showPane(): void {
    const p = this.ui.panes;
    if (!p) return;
    for (const k of Object.keys(p) as Tab[]) p[k].hidden = k !== this.tab;
    if (this.tab === "chart") this.computeStats(true);
  }

  private renderPanes(): void {
    const p = this.ui.panes;
    const s = this.s;
    if (!p || !s) return;
    this.refreshers = this.refreshers.slice(0, this.baseRefreshers); // keep top-bar refreshers
    p.notes.replaceChildren(...this.notesPane());
    p.tempo.replaceChildren(...this.tempoPane());
    p.chart.replaceChildren(...this.chartPane());
    p.file.replaceChildren(...this.filePane());
    this.showPane();
    this.refresh();
  }

  // ------------------------------------------------------------------ panes
  private notesPane(): HTMLElement[] {
    const s = this.s!;
    const tl = (): Timeline | null => this.tl;
    const tool = segmented<"place" | "select">(
      [
        { value: "place", label: "Colocar", icon: "plus" },
        { value: "select", label: "Selecionar", icon: "hand" },
      ],
      this.tl?.tool ?? "place",
      (v) => {
        const t = tl();
        if (t) {
          t.tool = v;
          t.pendingHold = null;
          t.invalidate();
        }
      },
      "lme-seg-sm",
    );
    const colors = noteColors(this.ctx.settings.get());
    const typeBtns = EDIT_NOTE_TYPES.map((t) =>
      h(
        "button",
        {
          type: "button",
          class: "lme-type lm-press lm-noripple",
          "data-t": t,
          style: `--c:${colors[t]}`,
          title: TYPE_LABEL[t],
          onclick: () => this.setType(t),
        },
        h("i"),
        TYPE_LABEL[t],
      ),
    );
    this.refreshers.push(() => {
      const cur = this.tl?.noteType ?? "tap";
      typeBtns.forEach((b) => b.classList.toggle("is-on", b.dataset.t === cur));
      tool.set(this.tl?.tool ?? "place");
    });
    const snap = segmented<number>(
      SNAPS.map((v) => ({ value: v, label: SNAP_LABEL[v]! })),
      this.tl?.snap ?? 4,
      (v) => {
        const t = tl();
        if (t) {
          t.snap = v;
          t.invalidate();
        }
      },
      "lme-seg-sm lme-snap",
    );
    const lanes = segmented<LaneCount>(
      [
        { value: 4, label: "4 faixas" },
        { value: 6, label: "6 faixas" },
      ],
      s.doc.meta.lanes,
      (v) => {
        const lost = s.doc.notes.filter((n) => n.lane >= v).length;
        const apply = (): void => {
          s.doc.setMeta({ lanes: v }, "Faixas");
          this.changed();
        };
        if (lost > 0) {
          openModal({
            title: "Reduzir para 4 faixas?",
            text: `${lost} nota(s) nas faixas 5 e 6 serão apagadas (dá para desfazer).`,
            actions: [
              { label: "Cancelar", variant: "glass", onClick: () => lanes.set(s.doc.meta.lanes) },
              { label: "Reduzir", variant: "danger", onClick: apply },
            ],
            onClose: () => lanes.set(s.doc.meta.lanes),
          });
        } else apply();
      },
      "lme-seg-sm",
    );
    this.refreshers.push(() => lanes.set(s.doc.meta.lanes));
    const selInfo = h("div", { class: "lme-readout" });
    const delBtn = button({ label: "Apagar seleção", icon: "trash", variant: "danger", size: "sm", onClick: () => this.deleteSelection() });
    const typeBtn = button({ label: "Mudar tipo", icon: "layers", variant: "glass", size: "sm", onClick: () => this.retypeSelection() });
    const clearBtn = button({ label: "Limpar", icon: "close", variant: "ghost", size: "sm", onClick: () => this.clearSelection() });
    this.refreshers.push(() => {
      const n = this.tl?.selection.size ?? 0;
      selInfo.innerHTML = n ? `<b>${n}</b> nota(s) selecionada(s)` : "Nenhuma nota selecionada. Use <b>Selecionar</b> e toque/arraste nas faixas.";
      delBtn.disabled = typeBtn.disabled = clearBtn.disabled = n === 0;
    });
    return [
      h("div", { class: "lme-label" }, "Ferramenta"),
      tool.el,
      h("div", { class: "lme-label" }, "Tipo de nota"),
      h("div", { class: "lme-types" }, typeBtns),
      h(
        "div",
        { class: "lme-readout" },
        "Hold: arraste na faixa ou toque no início e depois no fim. Toque numa nota para apagá-la.",
      ),
      h("div", { class: "lme-label" }, "Grade (snap)"),
      snap.el,
      h("div", { class: "lme-label" }, "Faixas"),
      lanes.el,
      h("div", { class: "lme-label" }, "Seleção"),
      selInfo,
      h("div", { class: "lme-row" }, delBtn, typeBtn, clearBtn),
    ];
  }

  private tempoPane(): HTMLElement[] {
    const s = this.s!;
    const doc = s.doc;
    const bpmInput = h("input", { class: "lme-input lme-input--num lme-bpm", type: "number", inputmode: "decimal", step: "0.01", min: "10", max: "1000", "aria-label": "BPM" });
    const applyBpm = (v: number): void => {
      if (!(v >= 10 && v <= 1000)) {
        toast("BPM entre 10 e 1000.", "info", "warn");
        return;
      }
      doc.setBpm(v);
      this.changed();
    };
    bpmInput.addEventListener("change", () => applyBpm(Number(bpmInput.value.replace(",", "."))));
    bpmInput.addEventListener("keydown", (e) => {
      e.stopPropagation();
      if (e.key === "Enter") bpmInput.blur();
    });
    const multi = h("div", { class: "lme-readout" });
    this.refreshers.push(() => {
      if (document.activeElement !== bpmInput) bpmInput.value = String(Math.round(doc.bpm * 1000) / 1000);
      multi.textContent = doc.meta.bpms.length > 1 ? `Este chart tem ${doc.meta.bpms.length} mudanças de BPM; o campo edita o primeiro trecho.` : "";
    });

    // tap tempo
    const tapOut = h("div", { class: "lme-readout" });
    const useTap = button({ label: "Usar", variant: "glass", size: "sm", onClick: () => this.tapBpm && applyBpm(Math.round(this.tapBpm * 10) / 10) });
    const tapBtn = button({
      label: "Tap",
      sub: "toque no ritmo",
      icon: "hand",
      variant: "secondary",
      cls: "lme-tap",
      sound: "none",
      onClick: () => undefined,
    });
    tapBtn.addEventListener("pointerdown", (e) => {
      this.tapBpm = this.tapTempo.tap(e.timeStamp);
      this.player?.click("click-hi", 0.6);
      this.refresh();
    });
    this.refreshers.push(() => {
      tapOut.innerHTML = this.tapBpm ? `Tap: <b>${fmtNum(this.tapBpm, 1)}</b> BPM (${this.tapTempo.count} toques)` : "Toque no botão acompanhando a música (tocando) para medir o BPM.";
      useTap.disabled = !this.tapBpm;
    });

    // auto estimate
    const estOut = h("div", { class: "lme-readout" });
    const conf = h("div", { class: "lme-conf" }, h("i"));
    const useEst = button({
      label: "Aplicar BPM + offset",
      variant: "glass",
      size: "sm",
      onClick: () => {
        const e = this.estimate;
        if (!e) return;
        const bpm = Math.round(e.bpm * 10) / 10;
        const period = 60000 / bpm;
        const off = Math.round(((e.offsetMs % period) + period) % period);
        doc.setMeta({ bpms: [{ beat: 0, bpm }], offsetMs: off }, "BPM automático");
        this.changed();
      },
    });
    const detect = button({
      label: "Detectar BPM",
      icon: "sparkle",
      variant: "secondary",
      size: "sm",
      cls: "lme-detect",
      onClick: () => {
        const b = s.buffer;
        const t0 = performance.now();
        this.estimate = estimateBpm(s.mono, b.sampleRate, { maxSeconds: 60, startSec: Math.min(20, b.duration / 4) });
        console.info(`[editor] BPM estimado em ${Math.round(performance.now() - t0)} ms`, this.estimate);
        if (!this.estimate) toast("Não deu para estimar o BPM deste áudio.", "info", "warn");
        this.refresh();
      },
    });
    this.refreshers.push(() => {
      const e = this.estimate;
      if (e) {
        const alt = e.alternatives.length ? ` · outros: ${e.alternatives.map((a) => fmtNum(a, 1)).join(", ")}` : "";
        estOut.innerHTML = `Estimativa: <b>${fmtNum(e.bpm, 1)}</b> BPM · confiança <b>${Math.round(e.confidence * 100)}%</b>${alt}`;
        conf.style.setProperty("--p", `${Math.round(e.confidence * 100)}%`);
      } else {
        estOut.textContent = "Analisa as batidas do áudio (60–200 BPM). Confira sempre com o metrônomo.";
        conf.style.setProperty("--p", "0%");
      }
      useEst.disabled = !e;
    });

    // offset
    const off = stepper({
      value: doc.meta.offsetMs,
      min: -10000,
      max: 60000,
      step: 1,
      bigStep: 10,
      format: (v) => `${v} ms`,
      label: "Offset",
      onChange: (v) => {
        doc.setMeta({ offsetMs: v }, "Offset");
        this.changed();
      },
    });
    this.refreshers.push(() => off.set(doc.meta.offsetMs));
    const beatHere = button({
      label: "Beat 0 no cursor",
      icon: "target",
      variant: "glass",
      size: "sm",
      onClick: () => {
        doc.setMeta({ offsetMs: Math.round(this.cursor()) }, "Offset");
        this.changed();
      },
    });
    const align = button({
      label: "Alinhar 1º beat",
      icon: "sparkle",
      variant: "glass",
      size: "sm",
      title: "Coloca o beat 0 no primeiro ataque forte do áudio",
      onClick: () => {
        const ms = this.firstOnsetMs();
        if (ms === null) return toast("Nenhum ataque encontrado.", "info", "warn");
        doc.setMeta({ offsetMs: Math.round(ms) }, "Offset");
        this.seek(ms);
        this.changed();
      },
    });

    return [
      h("div", { class: "lme-label" }, "BPM"),
      h(
        "div",
        { class: "lme-field" },
        bpmInput,
        button({ label: "÷2", variant: "glass", size: "sm", onClick: () => applyBpm(doc.bpm / 2) }),
        button({ label: "×2", variant: "glass", size: "sm", onClick: () => applyBpm(doc.bpm * 2) }),
      ),
      multi,
      tapBtn,
      h("div", { class: "lme-field" }, tapOut, useTap),
      h("div", { class: "lme-label" }, "Detecção automática"),
      h("div", { class: "lme-row" }, detect, useEst),
      estOut,
      conf,
      h("div", { class: "lme-label" }, "Offset (beat 0)"),
      off.el,
      h("div", { class: "lme-row" }, align, beatHere),
      h("div", { class: "lme-readout" }, "Ligue o metrônomo e toque a música para conferir o alinhamento da grade."),
    ];
  }

  private chartPane(): HTMLElement[] {
    const s = this.s!;
    const doc = s.doc;
    const setDiff = (v: Difficulty): void => {
      const [lo, hi] = LEVEL_RANGES[v];
      const level = doc.meta.level < lo || doc.meta.level > hi ? defaultLevel(v) : doc.meta.level;
      doc.setMeta({ difficulty: v, level }, "Dificuldade");
      this.changed();
    };
    const diffChips = DIFFICULTIES.map((d) => {
      const c = chip(DIFF_LABEL[d], d === doc.meta.difficulty, () => setDiff(d));
      c.dataset.d = d;
      return c;
    });
    const diff = { el: h("div", { class: "lme-chips" }, diffChips), set: (v: Difficulty) => diffChips.forEach((c) => setChipActive(c, c.dataset.d === v)) };
    const level: Control<number> = stepper({
      value: doc.meta.level,
      min: 1,
      max: 15,
      step: 1,
      format: (v) => `Nível ${v}`,
      label: "Nível",
      onChange: (v) => {
        doc.setMeta({ level: v }, "Nível");
        this.changed();
      },
    });
    const levelHint = h("div", { class: "lme-readout" });
    const author = h("input", { class: "lme-input", type: "text", maxlength: "60", placeholder: "Seu nome", "aria-label": "Autor" });
    author.addEventListener("keydown", (e) => e.stopPropagation());
    author.addEventListener("change", () => {
      doc.setMeta({ author: author.value.trim() }, "Autor");
      this.changed();
    });
    const speed = stepper({
      value: doc.meta.speedMultiplier,
      min: 0.25,
      max: 4,
      step: 0.05,
      format: (v) => `${fmtNum(v, 2)}×`,
      label: "Velocidade do chart",
      onChange: (v) => {
        doc.setMeta({ speedMultiplier: v }, "Velocidade");
        this.changed();
      },
    });
    const statsEl = h("div", { class: "lme-stats" });
    const valid = h("ul", { class: "lme-valid" });
    this.refreshers.push(() => {
      diff.set(doc.meta.difficulty);
      level.set(doc.meta.level);
      const [lo, hi] = LEVEL_RANGES[doc.meta.difficulty];
      levelHint.textContent = `Faixa de nível para ${DIFF_LABEL[doc.meta.difficulty]}: ${lo}–${hi}.`;
      if (document.activeElement !== author) author.value = doc.meta.author;
      speed.set(doc.meta.speedMultiplier);
      const st = this.stats;
      if (!st) return;
      const cell = (v: string, l: string): HTMLElement => h("div", { class: "lme-stat" }, h("b", null, v), h("span", null, l));
      statsEl.replaceChildren(
        cell(String(st.notes), "notas"),
        cell(String(st.holds), "holds"),
        cell(st.stars === null ? "—" : fmtNum(st.stars, 1), "estrelas"),
        cell(fmtNum(st.nps, 2), "notas/s"),
        cell(String(st.peakNps), "pico/s"),
        cell(fmtTime(st.durationSec * 1000).slice(0, -4), "duração"),
      );
      valid.classList.toggle("is-bad", st.errors.length > 0);
      valid.replaceChildren(
        ...(st.errors.length
          ? st.errors.slice(0, 8).map((e) => h("li", null, e)).concat(st.errors.length > 8 ? [h("li", null, `+${st.errors.length - 8} problema(s)`)] : [])
          : [h("li", null, "Chart válido — pronto para exportar.")]),
      );
    });
    return [
      h("div", { class: "lme-label" }, "Dificuldade"),
      diff.el,
      level.el,
      levelHint,
      h("div", { class: "lme-label" }, "Autor"),
      author,
      h("div", { class: "lme-label" }, "Multiplicador de velocidade"),
      speed.el,
      h("div", { class: "lme-label" }, "Estatísticas"),
      statsEl,
      h("div", { class: "lme-label" }, "Validação"),
      valid,
    ];
  }

  private filePane(): HTMLElement[] {
    const s = this.s!;
    const name = h("input", { class: "lme-input lme-name", type: "text", maxlength: "80", "aria-label": "Nome do rascunho" });
    name.value = s.draft.name;
    name.addEventListener("keydown", (e) => e.stopPropagation());
    name.addEventListener("change", () => {
      s.draft.name = name.value.trim() || s.draft.name;
      this.scheduleAutosave();
    });
    const info = h("div", { class: "lme-readout" });
    this.refreshers.push(() => {
      const src = s.draft.source.kind === "catalog" ? "música do catálogo" : `áudio importado (${s.draft.source.fileName})`;
      // Text nodes only: the imported file name is user-controlled.
      info.replaceChildren(
        `Fonte: ${src}.`,
        h("br"),
        ...(s.draft.savedAt ? ["Salvo em ", h("b", null, fmtDate(s.draft.savedAt)), "."] : ["Ainda não salvo (há salvamento automático)."]),
      );
    });
    return [
      h("div", { class: "lme-label" }, "Nome do rascunho"),
      name,
      info,
      button({ label: "Salvar rascunho", icon: "check", variant: "primary", onClick: () => void this.save() }),
      h("div", { class: "lme-label" }, "Arquivo .lnchart"),
      button({ label: "Exportar .lnchart", icon: "upload", variant: "secondary", cls: "lme-export", onClick: () => void this.exportChart() }),
      button({ label: "Importar .lnchart", icon: "code", variant: "glass", onClick: () => void this.importInto() }),
      h("div", { class: "lme-readout" }, "Exporta no formato oficial (serializeChart). Importar substitui as notas e o tempo deste chart (dá para desfazer)."),
      h("div", { class: "lme-label" }, "Sessão"),
      button({ label: "Fechar chart", icon: "exit", variant: "ghost", onClick: () => this.confirmClose(() => this.renderStart()) }),
    ];
  }

  private buildTransport(): HTMLElement {
    const play = iconButton("play", "Tocar / pausar (espaço)", () => this.togglePlay(), "lme-play");
    this.ui.play = play;
    const time = h("b", null, "0:00.000");
    const beat = h("span", null, "");
    this.ui.time = time;
    this.ui.beat = beat;
    const rate = segmented<number>(
      [
        { value: 0.5, label: "0,5×" },
        { value: 0.75, label: "0,75×" },
        { value: 1, label: "1×" },
      ],
      this.rate,
      (v) => {
        this.rate = v;
        this.player?.setRate(v);
      },
      "lme-rate",
    );
    const metro = chip("Metrônomo", this.metronome, () => {
      this.metronome = !this.metronome;
      setChipActive(metro, this.metronome);
      this.player?.resync();
    }, "metronome", "lme-metro");
    const hits = chip("Hitsounds", this.hitsounds, () => {
      this.hitsounds = !this.hitsounds;
      setChipActive(hits, this.hitsounds);
      this.player?.resync();
    }, "volume", "lme-hits lme-hide-sm");
    return h(
      "footer",
      { class: "lme-transport lm-panel lm-edge", "data-in": "up" },
      iconButton("back", "Voltar uma divisão (←)", () => this.stepCursor(-1), "lme-step"),
      play,
      iconButton("next", "Avançar uma divisão (→)", () => this.stepCursor(1), "lme-step"),
      h("div", { class: "lme-time" }, time, beat),
      h("div", { class: "lme-grow" }),
      rate.el,
      metro,
      hits,
      h(
        "div",
        { class: "lme-zoom", title: "Zoom (pinça ou Ctrl+roda)" },
        icon("search", "lme-zoom__ico"),
        iconButton("minus", "Menos zoom (−)", () => this.zoom(1 / 1.5), "lme-zoom-out"),
        iconButton("plus", "Mais zoom (+)", () => this.zoom(1.5), "lme-zoom-in"),
      ),
    );
  }

  // ======================================================================
  // actions
  // ======================================================================

  private refresh(): void {
    for (const f of this.refreshers) {
      try {
        f();
      } catch (err) {
        console.warn("[editor] refresh", err);
      }
    }
    this.refreshTransport();
  }

  private refreshTransport(): void {
    const s = this.s;
    if (!s) return;
    if (this.ui.undo) this.ui.undo.disabled = !s.doc.history.canUndo;
    if (this.ui.redo) this.ui.redo.disabled = !s.doc.history.canRedo;
    this.ui.dirty?.classList.toggle("is-on", this.isDirty());
    const p = this.ui.play;
    if (p) {
      const playing = !!this.player?.playing;
      const ic = p.querySelector("svg");
      const want = playing ? "pause" : "play";
      if (p.dataset.ico !== want) {
        p.dataset.ico = want;
        ic?.replaceWith(icon(want, "lm-btn__ico"));
      }
    }
    this.updateClock();
  }

  private isDirty(): boolean {
    const s = this.s;
    return !!s && s.doc.revision !== s.savedRevision && s.doc.revision > 0;
  }

  /** After any doc change. */
  private changed(): void {
    this.tl?.invalidate();
    this.player?.resync();
    this.scheduleAutosave();
    this.computeStats(false);
    this.refresh();
  }

  private computeStats(now: boolean): void {
    const s = this.s;
    if (!s) return;
    clearTimeout(this.statsTimer);
    const run = (): void => {
      if (!this.s || this.lastStatsRev === this.s.doc.revision + this.s.doc.notes.length * 1e6) return;
      this.lastStatsRev = this.s.doc.revision + this.s.doc.notes.length * 1e6;
      this.stats = chartStats(this.s.doc.toChartFile());
      this.refresh();
    };
    if (now || !this.stats) run();
    else this.statsTimer = window.setTimeout(run, 350);
  }

  private cursor(): number {
    return this.player?.positionMs() ?? this.tl?.cursorMs ?? 0;
  }

  private seek(ms: number): void {
    const s = this.s;
    if (!s) return;
    const t = Math.max(0, Math.min(ms, s.buffer.duration * 1000));
    this.player?.seek(t);
    if (this.tl) {
      this.tl.cursorMs = t;
      if (!this.player?.playing) this.tl.reveal(t);
      this.tl.invalidate();
    }
    this.updateClock();
  }

  private stepCursor(dir: 1 | -1): void {
    const s = this.s;
    if (!s || !this.tl) return;
    const b = s.doc.timing.msToBeat(this.cursor());
    this.seek(s.doc.timing.beatToMs(stepBeat(b, this.tl.snap, dir)));
  }

  private togglePlay(): void {
    const p = this.player;
    if (!p || !this.s) return;
    if (p.playing) p.pause();
    else {
      void this.ctx.audio.unlock().catch(() => undefined);
      if (p.positionMs() >= p.durationMs - 5) p.seek(0);
      p.play();
    }
    this.refreshTransport();
  }

  private zoom(f: number): void {
    const tl = this.tl;
    if (!tl) return;
    tl.setZoom(tl.pxPerMs * f);
  }

  private updateClock(): void {
    const s = this.s;
    if (!s || !this.ui.time) return;
    const ms = this.tl?.cursorMs ?? 0;
    const text = fmtTime(ms);
    if (text === this.lastTimeText) return;
    this.lastTimeText = text;
    setText(this.ui.time, text);
    const b = s.doc.timing.msToBeat(ms);
    const measure = Math.floor(b / 4) + 1;
    const inBeat = (((b % 4) + 4) % 4) + 1;
    if (this.ui.beat) setText(this.ui.beat, b < 0 ? "antes do beat 0" : `compasso ${measure} · ${fmtNum(inBeat, 2)}`);
  }

  private setType(t: NoteType): void {
    if (!this.tl) return;
    this.tl.noteType = t;
    this.tl.pendingHold = null;
    this.tl.invalidate();
    this.refresh();
  }

  private undo(): void {
    const s = this.s;
    if (!s) return;
    const e = s.doc.undo();
    if (!e) return;
    this.tl?.selection.clear();
    toast(`Desfeito: ${e.label}`, "restart", "info");
    this.changed();
  }

  private redo(): void {
    const s = this.s;
    if (!s) return;
    const e = s.doc.redo();
    if (!e) return;
    this.tl?.selection.clear();
    this.changed();
  }

  private deleteSelection(): void {
    const s = this.s;
    const tl = this.tl;
    if (!s || !tl || !tl.selection.size) return;
    s.doc.removeNotes([...tl.selection], "Apagar seleção");
    tl.selection.clear();
    this.changed();
  }

  private clearSelection(): void {
    this.tl?.selection.clear();
    this.tl?.invalidate();
    this.refresh();
  }

  /** Change the selected notes to the current note type (holds keep/gain a length). */
  private retypeSelection(): void {
    const s = this.s;
    const tl = this.tl;
    if (!s || !tl || !tl.selection.size) return;
    const type = tl.noteType;
    const old = [...tl.selection];
    const next = old.map((n) => {
      const o = { beat: n.beat, lane: n.lane, type } as (typeof old)[number];
      if (type === "hold") o.endBeat = n.type === "hold" && n.endBeat ? n.endBeat : n.beat + 1 / tl.snap;
      return o;
    });
    s.doc.replaceNotes(old, next, "Mudar tipo");
    tl.selection.clear();
    for (const n of next) tl.selection.add(n);
    this.changed();
  }

  /** Sounds for the editor playback: hitsounds on notes + metronome. */
  private tickEvents(from: number, to: number, emit: (ms: number, sound: SynthName, vol: number) => void): void {
    const s = this.s;
    if (!s) return;
    const tm = s.doc.timing;
    if (this.hitsounds) {
      const hs = HITSOUND[this.ctx.settings.get().audio.hitsoundSet];
      const b0 = tm.msToBeat(from) - 1e-6;
      const b1 = tm.msToBeat(to);
      for (const n of s.doc.notes) {
        if (n.beat >= b1) break;
        if (n.beat < b0) continue;
        emit(tm.beatToMs(n.beat), n.type === "big" ? "hit-big" : hs, 0.9);
      }
    }
    if (this.metronome) {
      let b = Math.ceil(tm.msToBeat(from) - 1e-6);
      for (let ms = tm.beatToMs(b); ms < to; ms = tm.beatToMs(++b)) {
        if (ms >= from && ms >= 0) emit(ms, b % 4 === 0 ? "click-hi" : "click-lo", 0.8);
      }
    }
  }

  /** First strong onset in the audio (ms) for "align first beat". */
  private firstOnsetMs(): number | null {
    const s = this.s;
    if (!s) return null;
    const sr = s.buffer.sampleRate;
    const mono = s.mono;
    const win = Math.round(sr * 0.01);
    let peak = 0;
    for (let i = 0; i < mono.length; i += 4) peak = Math.max(peak, Math.abs(mono[i]!));
    if (peak <= 0) return null;
    const thr = peak * 0.25;
    for (let i = 0; i + win < mono.length; i += win) {
      let m = 0;
      for (let k = i; k < i + win; k++) m = Math.max(m, Math.abs(mono[k]!));
      if (m >= thr) {
        // refine to the first sample above half the threshold inside the window
        for (let k = Math.max(0, i - win); k < i + win; k++) if (Math.abs(mono[k]!) >= thr * 0.5) return (k / sr) * 1000;
        return (i / sr) * 1000;
      }
    }
    return null;
  }

  // ------------------------------------------------------------------ save / export
  private scheduleAutosave(): void {
    clearTimeout(this.autosaveTimer);
    this.autosaveTimer = window.setTimeout(() => void this.autosave(), 1500);
  }

  private async autosave(): Promise<void> {
    clearTimeout(this.autosaveTimer);
    const s = this.s;
    if (!s || s.doc.revision === s.autosavedRevision) return;
    s.autosavedRevision = s.doc.revision;
    s.draft.chart = s.doc.toChartFile();
    s.draft.updatedAt = Date.now();
    try {
      await this.drafts.put(s.draft);
    } catch (err) {
      console.warn("[editor] autosave", err);
    }
  }

  private async save(): Promise<void> {
    const s = this.s;
    if (!s) return;
    s.draft.chart = s.doc.toChartFile();
    s.draft.savedChart = s.draft.chart;
    s.draft.savedAt = s.draft.updatedAt = Date.now();
    s.savedRevision = s.autosavedRevision = s.doc.revision;
    try {
      await this.drafts.put(s.draft);
      toast("Rascunho salvo neste aparelho.", "check", "ok");
    } catch (err) {
      console.error(err);
      toast("Falha ao salvar o rascunho.", "info", "warn");
    }
    this.refresh();
  }

  private async exportChart(): Promise<void> {
    const s = this.s;
    if (!s) return;
    const file = s.doc.toChartFile();
    const st = chartStats(file);
    const doExport = async (): Promise<void> => {
      const name = `${slugify(file.songId)}-${file.difficulty}.lnchart`;
      const ok = await this.ctx.platform.saveFile(name, "application/json", serializeChart(file));
      toast(ok ? `Exportado: ${name}` : "Não foi possível exportar.", ok ? "upload" : "info", ok ? "ok" : "warn");
    };
    if (st.errors.length) {
      openModal({
        title: "Chart com problemas",
        text: `${st.errors.length} problema(s) de validação, por exemplo: ${st.errors[0]}. Exportar mesmo assim?`,
        actions: [
          { label: "Cancelar", variant: "glass" },
          { label: "Exportar assim mesmo", variant: "secondary", onClick: () => void doExport() },
        ],
      });
      return;
    }
    await doExport();
  }

  /** Import a .lnchart into the open session (replaces timing + notes as undoable steps). */
  private async importInto(): Promise<void> {
    const s = this.s;
    if (!s) return;
    const f = await pickFile(".lnchart,application/json,.json");
    if (!f) return;
    try {
      const raw = JSON.parse(await f.text()) as ChartFile;
      if (raw?.format !== "luminote-chart" || !Array.isArray(raw.notes)) throw new Error("formato");
      const doc = s.doc;
      doc.setMeta(
        {
          lanes: raw.lanes === 6 ? 6 : 4,
          offsetMs: Number(raw.timing?.offsetMs) || 0,
          bpms: Array.isArray(raw.timing?.bpms) && raw.timing.bpms.length ? raw.timing.bpms.map((p) => ({ beat: p.beat, bpm: p.bpm })) : doc.meta.bpms,
          difficulty: (DIFFICULTIES as readonly string[]).includes(raw.difficulty) ? raw.difficulty : doc.meta.difficulty,
          level: Number.isInteger(raw.level) ? raw.level : doc.meta.level,
          author: typeof raw.author === "string" ? raw.author : doc.meta.author,
          speedMultiplier: typeof raw.speedMultiplier === "number" ? raw.speedMultiplier : 1,
        },
        "Importar",
      );
      const lanes = doc.meta.lanes;
      const fresh = raw.notes
        .filter((n) => n && Number.isFinite(n.beat) && Number.isInteger(n.lane) && n.lane >= 0 && n.lane < lanes)
        .map((n) => ({ ...n }));
      doc.replaceNotes([...doc.notes], fresh, "Importar notas");
      this.tl?.selection.clear();
      toast(`${fresh.length} notas importadas.`, "check", "ok");
      this.changed();
    } catch (err) {
      console.warn(err);
      toast("Arquivo .lnchart inválido.", "info", "warn");
    }
  }

  private confirmClose(then: () => void): void {
    const s = this.s;
    if (!s) return then();
    this.player?.pause();
    this.refreshTransport();
    if (!this.isDirty()) {
      void this.autosave().then(then);
      return;
    }
    openModal({
      title: "Alterações não salvas",
      jp: "保存",
      text: "Quer manter as alterações deste chart? Elas ficam na lista de rascunhos.",
      actions: [
        { label: "Cancelar", variant: "glass" },
        {
          label: "Descartar",
          variant: "danger",
          icon: "trash",
          onClick: () => {
            void this.discard().then(then);
          },
        },
        {
          label: "Manter",
          variant: "primary",
          icon: "check",
          onClick: () => {
            void this.save().then(then);
          },
        },
      ],
    });
  }

  private async discard(): Promise<void> {
    const s = this.s;
    if (!s) return;
    clearTimeout(this.autosaveTimer);
    s.autosavedRevision = s.doc.revision; // block further autosaves of this session
    if (s.draft.savedChart) {
      s.draft.chart = s.draft.savedChart;
      s.draft.updatedAt = s.draft.savedAt;
      await this.drafts.put(s.draft).catch((err: unknown) => console.warn("[editor] descartar", err));
    } else {
      await this.drafts.remove(s.draft.id);
    }
  }

  // ======================================================================
  // test play (real PlayController + renderer)
  // ======================================================================

  private askTest(): void {
    const s = this.s;
    if (!s) return;
    if (!s.doc.notes.length) {
      toast("Coloque algumas notas antes de testar.", "info", "info");
      return;
    }
    const from = this.cursor();
    const hasAhead = s.doc.notes.some((n) => s.doc.timing.beatToMs(n.beat) >= from - 1);
    const startMs = hasAhead ? from : 0;
    openModal({
      title: "Testar chart",
      jp: "テスト",
      text: `A partir de ${fmtTime(startMs)}${hasAhead ? " (cursor)" : " (início — não há notas depois do cursor)"}. Use "Voltar" para encerrar o teste.`,
      actions: [
        { label: "Cancelar", variant: "glass" },
        { label: "Prévia automática", variant: "secondary", icon: "robot", onClick: () => void this.startTest(startMs, true) },
        { label: "Jogar", variant: "primary", icon: "play", onClick: () => void this.startTest(startMs, false) },
      ],
    });
  }

  private async startTest(fromMs: number, autoplay: boolean): Promise<void> {
    const s = this.s;
    if (!s || this.test) return;
    this.player?.pause();
    this.refreshTransport();
    const ctx = this.ctx;
    const file = s.doc.toChartFile();
    const tm = s.doc.timing;
    // audio slice starts a little before the first tested note
    const cutMs = Math.max(0, fromMs - 600);
    const notes = file.notes.filter((n) => tm.beatToMs(n.beat) >= fromMs - 1);
    if (!notes.length) {
      toast("Nenhuma nota para testar.", "info", "info");
      return;
    }
    const sub: ChartFile = { ...file, timing: { ...file.timing, offsetMs: file.timing.offsetMs - cutMs }, notes };
    let parsed;
    try {
      parsed = parseChart(sub, { validate: false });
    } catch (err) {
      console.error(err);
      toast("O chart tem erros que impedem o teste.", "info", "warn");
      return;
    }
    const b = s.buffer;
    const sr = b.sampleRate;
    const wav = encodeWav(bufferChannels(b), sr, (cutMs / 1000) * sr, b.length);
    const url = URL.createObjectURL(new Blob([wav as BlobPart], { type: "audio/wav" }));
    const meta: SongMeta = {
      ...(s.song?.meta ??
        ({
          format: "luminote-song",
          version: 1,
          id: file.songId,
          title: s.title,
          artist: "",
          genre: "electronic",
          category: "community",
          bpm: s.doc.bpm,
          offsetMs: file.timing.offsetMs,
          durationMs: b.duration * 1000,
          audio: "",
          cover: "",
          preview: { startMs: 0, durationMs: 0 },
          scene: MENU_SCENE,
          palette: { primary: "#FF4FA3", secondary: "#2A1B5C", accent: "#3CF2FF" },
          license: { type: "local", holder: "", terms: "teste local no editor", verified: false },
          charts: [],
        } satisfies SongMeta)),
    };
    const song: LoadedSong = { meta, baseUrl: "", coverUrl: "", audioUrl: url };
    const st = ctx.settings.get();
    const speed = Math.min(12, Math.max(1, st.gameplay.speed * (st.gameplay.useChartSpeed ? file.speedMultiplier ?? 1 : 1)));
    let ctrl: PlayController;
    try {
      ctrl = ctx.createPlay({
        song,
        chart: parsed,
        speed,
        audioOffsetMs: st.gameplay.audioOffsetMs,
        visualOffsetMs: st.gameplay.visualOffsetMs,
        autoplay,
        hitsounds: true,
        hitsoundSet: st.audio.hitsoundSet === "off" ? "soft" : st.audio.hitsoundSet,
        leadInMs: 1200,
      });
    } catch (err) {
      URL.revokeObjectURL(url);
      console.error(err);
      toast("Não foi possível iniciar o teste.", "info", "warn");
      return;
    }
    const surface = h("div", { class: "lme-test__surface" });
    const judge = h("div", { class: "lme-test__judge" });
    const combo = h("div", { class: "lme-test__combo" });
    const stop = button({ label: "Voltar ao editor", icon: "back", variant: "glass", size: "sm", sound: "back", cls: "lme-test-stop", onClick: () => this.stopTest() });
    stop.addEventListener("pointerdown", (e) => e.stopPropagation());
    const layer = h(
      "div",
      { class: "lme-test" },
      surface,
      judge,
      h("div", { class: "lme-test__bar" }, stop, h("span", { class: "lme-test__tag" }, autoplay ? "Prévia automática" : "Teste"), h("div", { style: "flex:1" }), combo),
    );
    this.el.append(layer);
    this.el.classList.add("is-testing");
    this.test = { ctrl, url, layer, judge, combo, started: false };
    ctx.renderer.setDim(st.visuals.backgroundDim, 500);
    ctx.renderer.beginPlay(ctrl, this.visualOptions(st));
    ctrl.attachInput(surface, () => ctx.renderer.laneLayout());
    const colors: Record<string, string> = { perfect: "#ffe17a", great: "#3cf2ff", good: "#74ffbf", bad: "#ff9a4d", miss: "#b97a8a" };
    const label: Record<string, string> = { perfect: "Perfect", great: "Great", good: "Good", bad: "Bad", miss: "Miss" };
    ctrl.onEvent((e: GameEvent) => {
      ctx.renderer.effect(e);
      if (e.kind === "judge") {
        judge.textContent = label[e.judgement] ?? "";
        judge.style.color = colors[e.judgement] ?? "#fff";
      }
    });
    ctrl.onFinish(() => {
      window.setTimeout(() => {
        if (this.test?.ctrl === ctrl) this.stopTest();
      }, 600);
    });
    try {
      await ctrl.start();
      if (this.test?.ctrl === ctrl) this.test.started = true;
    } catch (err) {
      console.error("[editor] teste", err);
      toast("Falha ao tocar o áudio do teste.", "info", "warn");
      this.stopTest();
    }
  }

  private visualOptions(st: Readonly<Settings>): PlayVisualOptions {
    return {
      shapes: { ...st.visuals.shapes },
      colors: noteColors(st),
      hitEffect: st.visuals.hitEffect,
      hitLine: st.visuals.hitLine,
      noteScale: st.visuals.noteScale,
      laneCover: 0,
      intensity: st.accessibility.reduceMotion ? Math.min(0.25, st.visuals.animationIntensity) : st.visuals.animationIntensity,
    };
  }

  private stopTest(): void {
    const t = this.test;
    if (!t) return;
    this.test = null;
    try {
      this.ctx.renderer.endPlay();
    } catch (err) {
      console.warn("[editor] endPlay", err);
    }
    t.ctrl.dispose();
    t.layer.remove();
    this.el.classList.remove("is-testing");
    this.ctx.renderer.setDim(0.62, 400);
    window.setTimeout(() => URL.revokeObjectURL(t.url), 2000);
    this.tl?.resize();
    this.tl?.invalidate();
  }

  // ======================================================================
  // keyboard
  // ======================================================================

  private onKey = (e: KeyboardEvent): void => {
    if (!this.s || this.test) return;
    const tgt = e.target as HTMLElement | null;
    if (tgt && (tgt.tagName === "INPUT" || tgt.tagName === "TEXTAREA")) return;
    const mod = e.ctrlKey || e.metaKey;
    const k = e.key.toLowerCase();
    if (mod && k === "z") {
      e.preventDefault();
      if (e.shiftKey) this.redo();
      else this.undo();
    } else if (mod && k === "y") {
      e.preventDefault();
      this.redo();
    } else if (mod && k === "s") {
      e.preventDefault();
      void this.save();
    } else if (e.key === " ") {
      e.preventDefault();
      this.togglePlay();
    } else if (e.key === "Delete" || e.key === "Backspace") {
      this.deleteSelection();
    } else if (e.key === "ArrowLeft") {
      e.preventDefault();
      this.stepCursor(-1);
    } else if (e.key === "ArrowRight") {
      e.preventDefault();
      this.stepCursor(1);
    } else if (e.key === "Home") {
      e.preventDefault();
      this.seek(0);
    } else if (e.key === "+" || e.key === "=") this.zoom(1.5);
    else if (e.key === "-") this.zoom(1 / 1.5);
    else if (/^[1-5]$/.test(e.key) && !mod) this.setType(EDIT_NOTE_TYPES[Number(e.key) - 1]!);
  };

  // ======================================================================
  // test hooks (e2e)
  // ======================================================================

  /** Debug/e2e: state snapshot. */
  debugState(): { mode: "start" | "edit" | "test"; notes: number; revision: number; bpm: number; offsetMs: number; cursorMs: number; playing: boolean; canUndo: boolean; errors: string[] } {
    const s = this.s;
    return {
      mode: this.test ? "test" : s ? "edit" : "start",
      notes: s?.doc.notes.length ?? 0,
      revision: s?.doc.revision ?? 0,
      bpm: s?.doc.bpm ?? 0,
      offsetMs: s?.doc.meta.offsetMs ?? 0,
      cursorMs: this.tl?.cursorMs ?? 0,
      playing: !!this.player?.playing,
      canUndo: !!s?.doc.history.canUndo,
      errors: s ? chartStats(s.doc.toChartFile()).errors : [],
    };
  }

  /** Debug/e2e: client point of (beat, lane) in the timeline. */
  debugPoint(beat: number, lane: number): { x: number; y: number } | null {
    const s = this.s;
    if (!s || !this.tl) return null;
    return this.tl.pointFor(s.doc.timing.beatToMs(beat), lane);
  }

  /** Debug/e2e: last test controller (null when not testing). */
  debugTest(): PlayController | null {
    return this.test?.ctrl ?? null;
  }

  /** Debug/e2e: serialized chart of the open session. */
  debugSerialize(): string {
    return this.s ? serializeChart(this.s.doc.toChartFile()) : "";
  }

  /** Debug/e2e: the highest note end (beats). */
  debugLastBeat(): number {
    const s = this.s;
    return s ? Math.max(0, ...s.doc.notes.map(noteEnd)) : 0;
  }
}
