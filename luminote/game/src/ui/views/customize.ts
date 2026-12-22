/** Customization: note shapes/colours/size, effects, play background and the menu colour, with a live preview. */
import type { HitEffectStyle, HitLineStyle, NoteColorScheme, ParticleLevel, SceneDef, Settings } from "../../contracts";
import type { NoteShape, NoteType } from "../../core/types";
import { FALLBACK_SCENES, menuScene, NOTE_TYPES, noteColors, SCHEMES } from "../components/colors";
import { button, chip, row, segmented, slider, toggle } from "../components/controls";
import { hexToHueBrightness, hexToRgb, hueBrightnessToHex, rgbToHex, SWATCHES } from "../components/accent";
import { h } from "../components/dom";
import { feedback } from "../components/feedback";
import { icon, shapeGlyph } from "../components/icons";
import { anim, dist } from "../components/motion";
import { toast } from "../components/overlay";
import { clearCustomBackground, getCustomBackgroundUrl, saveCustomBackground } from "../custom-bg";
import { tr } from "../strings";
import { BaseScreen } from "./base";

type Tab = "notes" | "colors" | "effects" | "scene" | "ui";
const TABS: { id: Tab; ico: "sparkle" | "palette" | "layers" | "image" | "grid" }[] = [
  { id: "notes", ico: "sparkle" },
  { id: "colors", ico: "palette" },
  { id: "effects", ico: "layers" },
  { id: "scene", ico: "image" },
  { id: "ui", ico: "grid" },
];
const SHAPES: NoteShape[] = ["circle", "square", "diamond", "hexagon", "bar"];
// preview: lane, type, delay (s) — a 2.4 s loop
const PREVIEW_NOTES: [number, NoteType, number][] = [
  [0, "tap", 0],
  [2, "alt", 0.3],
  [1, "small", 0.6],
  [3, "small", 0.75],
  [1, "big", 1.2],
  [3, "hold", 1.5],
  [0, "alt", 1.8],
  [2, "tap", 2.1],
];

export class CustomizeScreen extends BaseScreen {
  private tab: Tab = "notes";
  private body!: HTMLElement;
  private tabBtns = new Map<Tab, HTMLElement>();
  private prev: HTMLElement | null = null;
  private prevBg!: HTMLElement;
  private prevNotes: HTMLElement[] = [];
  private customUrl: string | null = null;
  private sample: HTMLElement | null = null;
  private prevTitle: HTMLElement | null = null;
  private swatchBtns: HTMLElement[] = [];
  private hueCtl: ReturnType<typeof slider> | null = null;
  private briCtl: ReturnType<typeof slider> | null = null;
  private customOrb: HTMLElement | null = null;

  protected async build(): Promise<void> {
    const ctx = this.ctx;
    this.el.classList.add("lm-vignette");
    this.customUrl = await getCustomBackgroundUrl();
    this.previewScene(ctx.settings.get());

    this.prevBg = h("div", { class: "lm-prev__bg" });
    this.prevNotes = PREVIEW_NOTES.map(([lane, type, delay]) =>
      h("span", { class: `lm-pnote lm-pnote--${type}`, style: `--l:${lane};animation-delay:${delay}s` }, h("i", { class: "lm-pnote__body" }), h("i", { class: "lm-pnote__fx" })),
    );
    this.prev = h(
      "div",
      { class: "lm-prev" },
      this.prevBg,
      h("div", { class: "lm-prev__dim" }),
      h("div", { class: "lm-prev__lanes" }, h("i"), h("i"), h("i"), h("i")),
      h("div", { class: "lm-prev__cover" }),
      h("div", { class: "lm-prev__line" }),
      h("div", { class: "lm-prev__notes" }, this.prevNotes),
    );
    this.sample = this.menuSample();
    this.prevTitle = h("span", null, tr("cust.preview"));
    const left = h("section", { class: "lm-cust__preview lm-panel lm-edge", "data-in": "left" }, h("div", { class: "lm-sectitle" }, this.prevTitle), this.prev, this.sample);

    const tabs = h(
      "div",
      { class: "lm-tabs", role: "tablist" },
      TABS.map((t) => {
        const b = h("button", { type: "button", role: "tab", class: "lm-tab lm-press lm-noripple" }, icon(t.ico), h("span", null, tr(`cust.tab.${t.id}`)));
        b.addEventListener("click", () => this.showTab(t.id));
        this.tabBtns.set(t.id, b);
        return b;
      }),
    );
    this.body = h("div", { class: "lm-cust__body lm-scroll" });
    const right = h("section", { class: "lm-cust__panel lm-panel lm-edge", "data-in": "right" }, tabs, this.body);

    this.el.append(this.topbar("cust.title", "cust.jp"), h("main", { class: "lm-cust" }, left, right));
    this.showTab(this.tab, false);
    this.syncPreview(ctx.settings.get());
    this.onDispose(ctx.settings.subscribe((s) => this.syncPreview(s)));
  }

  private set(patch: Parameters<CustomizeScreen["ctx"]["settings"]["update"]>[0]): void {
    this.ctx.settings.update(patch);
  }

  private showTab(t: Tab, animate = true): void {
    if (animate && t !== this.tab) feedback("select");
    this.tab = t;
    for (const [id, b] of this.tabBtns) {
      b.classList.toggle("is-on", id === t);
      b.setAttribute("aria-selected", String(id === t));
    }
    const s = this.ctx.settings.get();
    const content = t === "notes" ? this.notesTab(s) : t === "colors" ? this.colorsTab(s) : t === "effects" ? this.effectsTab(s) : t === "scene" ? this.sceneTab(s) : this.uiTab(s);
    this.el.dataset.tab = t;
    if (this.prevTitle) this.prevTitle.textContent = tr(t === "ui" ? "cust.accent.sample" : "cust.preview");
    const keep = this.body.scrollTop;
    this.body.replaceChildren(content);
    this.body.scrollTop = animate ? 0 : keep;
    if (animate) void anim(content, [{ opacity: 0, transform: `translate3d(${1 * dist(1)}rem,0,0)` }, { opacity: 1, transform: "none" }], { duration: 320 });
  }

  // ---------------------------------------------------------------- tabs
  private notesTab(s: Readonly<Settings>): HTMLElement {
    return h(
      "div",
      { class: "lm-cust__sec" },
      NOTE_TYPES.map((type) =>
        row(
          tr(`cust.note.${type}`),
          tr(`cust.note.${type}.desc`),
          segmented(
            SHAPES.map((sh) => ({ value: sh, label: tr(`cust.shape.${sh}`), glyph: shapeGlyph(sh) })),
            s.visuals.shapes[type],
            (v) => this.set({ visuals: { shapes: { [type]: v } as Record<NoteType, NoteShape> } }),
            "lm-seg--glyphs",
          ).el,
          { stack: true },
        ),
      ),
      row(
        tr("cust.noteScale"),
        null,
        slider({ min: 0.8, max: 1.3, step: 0.05, value: s.visuals.noteScale, format: (v) => `${Math.round(v * 100)}%`, onInput: (v) => this.set({ visuals: { noteScale: v } }) }).el,
      ),
    );
  }

  private colorsTab(s: Readonly<Settings>): HTMLElement {
    const schemes: NoteColorScheme[] = ["luminote", "sakura", "cyber", "mono", "colorblind", "custom"];
    const cards = h(
      "div",
      { class: "lm-cards lm-cards--6" },
      schemes.map((sc) => {
        const cols = sc === "custom" ? s.visuals.customColors : SCHEMES[sc];
        const b = h(
          "button",
          { type: "button", class: `lm-card lm-press lm-noripple ${s.visuals.colorScheme === sc ? "is-on" : ""}` },
          h("span", { class: "lm-card__dots" }, NOTE_TYPES.map((t) => h("i", { style: `--c:${cols[t]}` }))),
          h("span", { class: "lm-card__label" }, tr(`cust.scheme.${sc}`)),
        );
        b.addEventListener("click", () => {
          feedback("select");
          this.set({ visuals: { colorScheme: sc } });
          this.showTab("colors", false);
        });
        return b;
      }),
    );
    const custom =
      s.visuals.colorScheme === "custom"
        ? h(
            "div",
            { class: "lm-colors" },
            NOTE_TYPES.map((t) => {
              const input = h("input", { type: "color", value: s.visuals.customColors[t], "aria-label": tr(`cust.note.${t}`) });
              input.addEventListener("input", () => this.set({ visuals: { customColors: { [t]: input.value.toUpperCase() } as Record<NoteType, string> } }));
              return h("label", { class: "lm-color" }, input, h("span", null, tr(`cust.note.${t}`)));
            }),
          )
        : null;
    return h(
      "div",
      { class: "lm-cust__sec" },
      h("div", { class: "lm-sectitle" }, h("span", null, tr("cust.scheme"))),
      cards,
      custom ? h("div", { class: "lm-sectitle lm-sectitle--gap" }, h("span", null, tr("cust.customColors"))) : null,
      custom,
    );
  }

  private effectsTab(s: Readonly<Settings>): HTMLElement {
    const fx: HitEffectStyle[] = ["burst", "ring", "spark", "minimal"];
    const lines: HitLineStyle[] = ["glow", "solid", "dashed", "minimal"];
    const parts: ParticleLevel[] = ["off", "low", "normal", "high"];
    return h(
      "div",
      { class: "lm-cust__sec" },
      row(tr("cust.hitEffect"), null, segmented(fx.map((v) => ({ value: v, label: tr(`cust.hitEffect.${v}`) })), s.visuals.hitEffect, (v) => this.set({ visuals: { hitEffect: v } })).el, { stack: true }),
      row(tr("cust.hitLine"), null, segmented(lines.map((v) => ({ value: v, label: tr(`cust.hitLine.${v}`) })), s.visuals.hitLine, (v) => this.set({ visuals: { hitLine: v } })).el, { stack: true }),
      row(tr("cust.particles"), null, segmented(parts.map((v) => ({ value: v, label: tr(`cust.particles.${v}`) })), s.visuals.particles, (v) => this.set({ visuals: { particles: v } })).el, { stack: true }),
    );
  }

  private scenes(): { id: string; name: string; palette: SceneDef["palette"] }[] {
    const list = this.ctx.renderer.scenes?.length ? this.ctx.renderer.scenes : null;
    if (list) return list.filter((sc) => sc.id !== "custom").map((sc) => ({ id: sc.id, name: sc.name, palette: sc.palette }));
    return FALLBACK_SCENES.map((sc) => ({ id: sc.id, name: tr(`scene.${sc.id}`), palette: sc.palette }));
  }

  private sceneTab(s: Readonly<Settings>): HTMLElement {
    const cur = s.visuals.background;
    const fileInput = h("input", { type: "file", accept: "image/*", class: "lm-hidden-input" });
    const pick = (v: string): void => {
      if (v === "custom" && !this.customUrl) {
        fileInput.click();
        return;
      }
      feedback("select");
      this.set({ visuals: { background: v } });
      this.previewScene(this.ctx.settings.get());
      this.showTab("scene", false);
    };
    const card = (v: string, label: string, sub: string | null, art: HTMLElement): HTMLElement => {
      const b = h("button", { type: "button", class: `lm-card lm-card--scene lm-press lm-noripple ${cur === v ? "is-on" : ""}` }, art, h("span", { class: "lm-card__label" }, label), sub ? h("span", { class: "lm-card__sub" }, sub) : null);
      b.addEventListener("click", () => pick(v));
      return b;
    };
    fileInput.addEventListener("change", async () => {
      const f = fileInput.files?.[0];
      if (!f) return;
      try {
        this.customUrl = await saveCustomBackground(f);
        toast(tr("cust.bg.saved"), "image");
        pick("custom");
      } catch (err) {
        console.warn("[ui] fundo personalizado", err);
        toast(tr("cust.bg.error"), "info", "warn");
      }
    });
    const customArt = h("span", { class: "lm-card__art lm-card__art--custom" }, this.customUrl ? h("img", { src: this.customUrl, alt: "" }) : icon("upload"));
    const tools = h(
      "div",
      { class: "lm-cust__bgtools" },
      button({ label: this.customUrl ? tr("cust.bg.replace") : tr("cust.bg.upload"), icon: "upload", variant: "glass", size: "sm", onClick: () => fileInput.click() }),
      this.customUrl
        ? button({
            label: tr("cust.bg.remove"),
            icon: "trash",
            variant: "ghost",
            size: "sm",
            onClick: async () => {
              await clearCustomBackground();
              this.customUrl = null;
              if (this.ctx.settings.get().visuals.background === "custom") this.set({ visuals: { background: "song" } });
              this.previewScene(this.ctx.settings.get());
              this.showTab("scene", false);
            },
          })
        : null,
      fileInput,
    );
    return h(
      "div",
      { class: "lm-cust__sec" },
      h("div", { class: "lm-sectitle" }, h("span", null, tr("cust.background"))),
      h(
        "div",
        { class: "lm-cards lm-cards--scenes" },
        card("song", tr("cust.bg.song"), tr("cust.bg.song.desc"), h("span", { class: "lm-card__art lm-card__art--song" }, icon("library"))),
        this.scenes().map((sc) =>
          card(sc.id, sc.name, null, h("span", { class: "lm-card__art", style: `background:radial-gradient(120% 90% at 50% 110%, ${sc.palette.glow}88, transparent 60%), linear-gradient(160deg, ${sc.palette.accent}55, ${sc.palette.sky} 70%)` })),
        ),
        card("custom", tr("cust.bg.custom"), null, customArt),
      ),
      tools,
      row(tr("cust.bgDim"), null, slider({ min: 0, max: 0.9, step: 0.05, value: s.visuals.backgroundDim, format: (v) => `${Math.round(v * 100)}%`, onInput: (v) => this.set({ visuals: { backgroundDim: v } }) }).el),
    );
  }

  private uiTab(s: Readonly<Settings>): HTMLElement {
    const cur = s.visuals.accentColor.toUpperCase();
    this.swatchBtns = SWATCHES.map((sw) => {
      const b = h(
        "button",
        {
          type: "button",
          role: "radio",
          class: "lm-swatch lm-press lm-noripple",
          style: `--c:${sw.hex}`,
          "data-hex": sw.hex,
          "aria-label": tr(`accent.${sw.id}`),
        },
        h("span", { class: "lm-swatch__gem", "aria-hidden": "true" }),
        h("span", { class: "lm-swatch__name" }, tr(`accent.${sw.id}`)),
      );
      b.addEventListener("click", () => {
        feedback("select");
        this.setAccent(sw.hex, true);
      });
      return b;
    });
    const hb = hexToHueBrightness(cur);
    this.customOrb = h("span", { class: "lm-accent__orb", "aria-hidden": "true" });
    const fromSliders = (): void => this.setAccent(hueBrightnessToHex(this.hueCtl?.get() ?? 0, this.briCtl?.get() ?? 0.5), false);
    this.hueCtl = slider({ min: 0, max: 359, step: 1, value: hb.hue, label: tr("cust.accent.hue"), cls: "lm-slider--hue", format: (v) => `${Math.round(v)}°`, onInput: fromSliders });
    this.briCtl = slider({ min: 0, max: 1, step: 0.01, value: hb.bright, label: tr("cust.accent.bright"), cls: "lm-slider--bright", format: (v) => `${Math.round(v * 100)}%`, onInput: fromSliders });
    const custom = h(
      "div",
      { class: "lm-accent__custom" },
      this.customOrb,
      h(
        "div",
        { class: "lm-accent__sliders" },
        h("div", { class: "lm-accent__sl" }, h("span", { class: "lm-accent__lab" }, tr("cust.accent.hue")), this.hueCtl.el),
        h("div", { class: "lm-accent__sl" }, h("span", { class: "lm-accent__lab" }, tr("cust.accent.bright")), this.briCtl.el),
      ),
    );
    const sec = h(
      "div",
      { class: "lm-cust__sec lm-accent" },
      h("div", { class: "lm-accent__head" }, h("h3", { class: "lm-accent__title" }, tr("cust.accent")), h("p", { class: "lm-accent__desc" }, tr("cust.accent.desc"))),
      h("div", { class: "lm-swatches", role: "radiogroup", "aria-label": tr("cust.accent") }, this.swatchBtns),
      h("div", { class: "lm-sectitle lm-sectitle--gap" }, h("span", null, tr("cust.accent.custom"))),
      custom,
      row(tr("cust.intensity"), null, slider({ min: 0, max: 1, step: 0.05, value: s.visuals.animationIntensity, format: (v) => `${Math.round(v * 100)}%`, onChange: (v) => this.set({ visuals: { animationIntensity: v } }) }).el),
    );
    this.paintAccentUi(cur);
    return sec;
  }

  /** Live recolour: settings → applyAccent tween (theme.ts); keep this tab's controls in step. */
  private setAccent(hex: string, syncSliders: boolean): void {
    const norm = rgbToHex(hexToRgb(hex));
    this.set({ visuals: { accentColor: norm } });
    if (syncSliders) {
      const hb = hexToHueBrightness(norm);
      this.hueCtl?.set(hb.hue);
      this.briCtl?.set(hb.bright);
    }
    this.paintAccentUi(norm);
  }

  private paintAccentUi(hex: string): void {
    let any = false;
    for (const b of this.swatchBtns) {
      const on = b.dataset.hex === hex;
      any ||= on;
      b.classList.toggle("is-on", on);
      b.setAttribute("aria-checked", String(on));
    }
    this.customOrb?.style.setProperty("--c", hex);
    this.customOrb?.classList.toggle("is-on", !any);
    const hue = this.hueCtl?.get() ?? 0;
    this.briCtl?.el.style.setProperty("--h0", hueBrightnessToHex(hue, 0));
    this.briCtl?.el.style.setProperty("--h1", hueBrightnessToHex(hue, 1));
  }

  /** Non-interactive sample of menu parts, shown on the "Cor do menu" tab. */
  private menuSample(): HTMLElement {
    const t = toggle(true, () => undefined);
    const sl = slider({ min: 0, max: 1, step: 0.01, value: 0.62, format: (v) => `${Math.round(v * 100)}%` });
    return h(
      "div",
      { class: "lm-msample", "aria-hidden": "true", inert: "", "data-lm-ignore": "" },
      h("div", { class: "lm-msample__row" }, button({ label: tr("cust.accent.sample.play"), icon: "play", variant: "primary", cls: "lm-msample__play" }), t.el),
      h("div", { class: "lm-msample__row" }, chip(tr("lib.filter.all"), true, () => undefined), chip(tr("cust.accent.sample.chip"), false, () => undefined, "starFill")),
      sl.el,
      h(
        "div",
        { class: "lm-msample__tile lm-panel lm-edge" },
        h("span", { class: "lm-tile__ico" }, icon("library")),
        h("span", { class: "lm-msample__lines" }, h("i"), h("i")),
      ),
    );
  }

  // ---------------------------------------------------------------- preview
  private previewScene(s: Readonly<Settings>): void {
    const bg = s.visuals.background;
    if (bg === "custom" && this.customUrl) this.ctx.renderer.setScene("custom", { fadeMs: 700, customImageUrl: this.customUrl });
    else if (bg !== "song" && bg !== "custom") this.ctx.renderer.setScene(bg, { fadeMs: 700 });
    else {
      const sel = this.ctx.session.selectedSongId ? this.ctx.library.byId(this.ctx.session.selectedSongId) : undefined;
      this.ctx.renderer.setScene(sel?.meta.scene ?? menuScene(this.ctx.renderer), { fadeMs: 700 });
    }
  }

  private syncPreview(s: Readonly<Settings>): void {
    const prev = this.prev;
    if (!prev) return;
    const cols = noteColors(s);
    prev.dataset.effect = s.visuals.hitEffect;
    prev.dataset.line = s.visuals.hitLine;
    prev.dataset.particles = s.visuals.particles;
    prev.style.setProperty("--ns", String(s.visuals.noteScale));
    prev.style.setProperty("--dim", String(s.visuals.backgroundDim));
    prev.style.setProperty("--cover", String(s.gameplay.laneCover));
    PREVIEW_NOTES.forEach(([, type], i) => {
      const n = this.prevNotes[i];
      if (!n) return;
      n.dataset.shape = s.visuals.shapes[type];
      n.style.setProperty("--c", cols[type]);
    });
    const bg = s.visuals.background;
    const sc = this.scenes().find((x) => x.id === bg);
    if (bg === "custom" && this.customUrl) this.prevBg.style.background = `center / cover no-repeat url("${this.customUrl}")`;
    else if (sc) this.prevBg.style.background = `radial-gradient(120% 90% at 50% 110%, ${sc.palette.glow}66, transparent 60%), linear-gradient(170deg, ${sc.palette.accent}44, ${sc.palette.sky} 75%)`;
    else this.prevBg.style.background = "";
  }

  protected override teardown(): void {
    this.tabBtns.clear();
    this.swatchBtns = [];
    this.hueCtl = this.briCtl = null;
    this.customOrb = this.sample = this.prevTitle = null;
    this.prevNotes = [];
    this.prev = null;
  }
}
