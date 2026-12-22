/** Settings: gameplay, audio, calibration, performance, haptics, accessibility. Changes apply live. */
import type { DisplayInfo, FpsTarget, PerformanceMode, QualityLevel, Settings, SongClock } from "../../contracts";
import { approachMs } from "../../core";
import { suspendMenuMusic } from "../components/catalog";
import { menuScene } from "../components/colors";
import { button, row, segmented, slider, stepper, toggle } from "../components/controls";
import { clamp, h, setText } from "../components/dom";
import { feedback, haptic, sfx } from "../components/feedback";
import { fmtInt, fmtSpeed } from "../components/format";
import { icon, type IconName } from "../components/icons";
import { anim, dist, motion } from "../components/motion";
import { openModal, toast } from "../components/overlay";
import { tr } from "../strings";
import { BaseScreen } from "./base";

type Section = "gameplay" | "audio" | "calibration" | "performance" | "haptics" | "accessibility";
const SECTIONS: { id: Section; ico: IconName; reset?: keyof Omit<Settings, "version"> }[] = [
  { id: "gameplay", ico: "lanes", reset: "gameplay" },
  { id: "audio", ico: "volume", reset: "audio" },
  { id: "calibration", ico: "target" },
  { id: "performance", ico: "gauge", reset: "performance" },
  { id: "haptics", ico: "vibrate", reset: "haptics" },
  { id: "accessibility", ico: "eye", reset: "accessibility" },
];

const CAL_BPM = 100;
const CAL_TAPS = 16;
const CAL_MIN = 8;
const FPS_STEPS: Exclude<FpsTarget, "auto">[] = [30, 60, 90, 120, 144, 165, 180];
const MODE_CAP: Record<PerformanceMode, number> = { battery: 60, balanced: 120, max: 1000 };

export class SettingsScreen extends BaseScreen<{ section?: Section } | undefined> {
  private sec: Section = "gameplay";
  private nav = new Map<Section, HTMLElement>();
  private content!: HTMLElement;
  private display: DisplayInfo | null = null;
  // calibration state
  private calClock: SongClock | null = null;
  private calTaps: number[] = [];
  private calRing: HTMLElement | null = null;
  private calBeatEl: HTMLElement | null = null;
  private calLastQ = -1;
  private calUi: { status: HTMLElement; dots: HTMLElement; result: HTMLElement; startBtn: HTMLButtonElement; apply: HTMLElement } | null = null;

  protected build(p?: { section?: Section }): void {
    this.ctx.renderer.setScene(menuScene(this.ctx.renderer), { fadeMs: 900 });
    this.ctx.renderer.setDim(0.25, 600);
    this.el.classList.add("lm-vignette");
    if (p?.section) this.sec = p.section;
    const nav = h(
      "nav",
      { class: "lm-set__nav lm-panel lm-edge", "data-in": "left" },
      SECTIONS.map((s) => {
        const b = h("button", { type: "button", class: "lm-navitem lm-press lm-noripple" }, icon(s.ico), h("span", null, tr(`set.sec.${s.id}`)));
        b.addEventListener("click", () => this.show(s.id));
        this.nav.set(s.id, b);
        return b;
      }),
    );
    this.content = h("div", { class: "lm-set__content lm-scroll" });
    this.el.append(this.topbar("set.title", "set.jp"), h("main", { class: "lm-set" }, nav, h("section", { class: "lm-set__panel lm-panel lm-edge", "data-in": "right" }, this.content)));
    this.show(this.sec, false);
    void this.ctx.platform
      .displayInfo()
      .then((d) => {
        this.display = d;
        if (this.alive && this.sec === "performance") this.show("performance", false);
      })
      .catch(() => undefined);
  }

  private show(sec: Section, animate = true): void {
    if (sec !== this.sec && this.calClock) this.stopCalibration();
    if (animate && sec !== this.sec) feedback("select");
    this.sec = sec;
    for (const [id, b] of this.nav) {
      b.classList.toggle("is-on", id === sec);
      b.setAttribute("aria-current", id === sec ? "page" : "false");
    }
    const s = this.ctx.settings.get();
    const body =
      sec === "gameplay"
        ? this.gameplay(s)
        : sec === "audio"
          ? this.audio(s)
          : sec === "calibration"
            ? this.calibration(s)
            : sec === "performance"
              ? this.performance(s)
              : sec === "haptics"
                ? this.haptics(s)
                : this.accessibility(s);
    const def = SECTIONS.find((x) => x.id === sec)!;
    const wrap = h(
      "div",
      { class: "lm-set__sec" },
      h("h2", { class: "lm-set__title" }, icon(def.ico), tr(`set.sec.${sec}`)),
      body,
      def.reset ? h("div", { class: "lm-set__reset" }, button({ label: tr("ui.reset"), icon: "restart", variant: "ghost", size: "sm", onClick: () => this.confirmReset(def.reset!, sec) })) : null,
    );
    const keep = this.content.scrollTop;
    this.content.replaceChildren(wrap);
    this.content.scrollTop = animate ? 0 : keep;
    if (animate) void anim(wrap, [{ opacity: 0, transform: `translate3d(${1.2 * dist(1)}rem,0,0)` }, { opacity: 1, transform: "none" }], { duration: 340 });
  }

  private set(patch: Parameters<SettingsScreen["ctx"]["settings"]["update"]>[0]): void {
    this.ctx.settings.update(patch);
  }

  private confirmReset(key: keyof Omit<Settings, "version">, sec: Section): void {
    openModal({
      title: tr("ui.reset.title"),
      text: tr("ui.reset.text", { section: tr(`set.sec.${sec}`) }),
      actions: [
        { label: tr("ui.cancel"), variant: "glass", sound: "back" },
        {
          label: tr("ui.reset.ok"),
          variant: "primary",
          icon: "restart",
          onClick: () => {
            this.ctx.settings.reset(key);
            toast(tr("ui.reset.done"));
            this.show(sec, false);
          },
        },
      ],
    });
  }

  // ---------------------------------------------------------------- sections
  private gameplay(s: Readonly<Settings>): HTMLElement {
    const desc = h("div", { class: "lm-row__desc" });
    const paint = (v: number): void => setText(desc, tr("set.speed.desc", { ms: fmtInt(approachMs(v)) }));
    paint(s.gameplay.speed);
    const sp = slider({ min: 1, max: 12, step: 0.1, value: s.gameplay.speed, format: fmtSpeed, label: tr("set.speed"), onInput: paint, onChange: (v) => this.set({ gameplay: { speed: v } }) });
    const speedRow = h("div", { class: "lm-row lm-row--stack" }, h("div", { class: "lm-row__text" }, h("div", { class: "lm-row__label" }, icon("bolt"), tr("set.speed")), desc), h("div", { class: "lm-row__ctl" }, sp.el));
    return h(
      "div",
      null,
      speedRow,
      row(tr("set.useChartSpeed"), tr("set.useChartSpeed.desc"), toggle(s.gameplay.useChartSpeed, (v) => this.set({ gameplay: { useChartSpeed: v } })).el),
      row(tr("set.timingIndicator"), tr("set.timingIndicator.desc"), toggle(s.gameplay.showTimingIndicator, (v) => this.set({ gameplay: { showTimingIndicator: v } })).el),
      row(tr("set.hitsounds"), tr("set.hitsounds.desc"), toggle(s.gameplay.hitsounds, (v) => this.set({ gameplay: { hitsounds: v } })).el),
      row(tr("set.character"), tr("set.character.desc"), toggle(s.gameplay.showCharacter, (v) => this.set({ gameplay: { showCharacter: v } })).el),
      row(
        tr("set.laneCover"),
        tr("set.laneCover.desc"),
        slider({ min: 0, max: 0.5, step: 0.05, value: s.gameplay.laneCover, format: (v) => `${Math.round(v * 100)}%`, onChange: (v) => this.set({ gameplay: { laneCover: v } }) }).el,
      ),
    );
  }

  private audio(s: Readonly<Settings>): HTMLElement {
    const pct = (v: number): string => `${Math.round(v * 100)}%`;
    const vol = (key: "master" | "music" | "sfx"): HTMLElement =>
      slider({ min: 0, max: 1, step: 0.01, value: s.audio[key], format: pct, onInput: (v) => this.set({ audio: { [key]: v } as Partial<Settings["audio"]> }), onChange: () => key === "sfx" && sfx("hit-soft") }).el;
    return h(
      "div",
      null,
      row(tr("set.master"), null, vol("master"), { ico: "volume" }),
      row(tr("set.music"), null, vol("music"), { ico: "library" }),
      row(tr("set.sfx"), null, vol("sfx"), { ico: "sparkle" }),
      row(
        tr("set.hitsoundSet"),
        null,
        segmented(
          (["soft", "clap", "crystal", "off"] as const).map((v) => ({ value: v, label: tr(`set.hs.${v}`) })),
          s.audio.hitsoundSet,
          (v) => {
            this.set({ audio: { hitsoundSet: v } });
            if (v !== "off") sfx(v === "soft" ? "hit-soft" : v === "clap" ? "hit-clap" : "hit-crystal");
          },
        ).el,
        { stack: true },
      ),
      row(tr("set.menuMusic"), tr("set.menuMusic.desc"), toggle(s.audio.menuMusic, (v) => this.set({ audio: { menuMusic: v } })).el),
    );
  }

  private calibration(s: Readonly<Settings>): HTMLElement {
    const dots = h("div", { class: "lm-cal__dots" }, Array.from({ length: CAL_TAPS }, () => h("i")));
    const status = h("div", { class: "lm-cal__status" }, tr("set.cal.tap"));
    const result = h("div", { class: "lm-cal__result lm-num" });
    const apply = h("div", { class: "lm-cal__apply" });
    this.calRing = h("span", { class: "lm-cal__ring" });
    this.calBeatEl = h("span", { class: "lm-cal__beat" });
    const pad = h("button", { type: "button", class: "lm-cal__pad", "aria-label": tr("set.cal.tap") }, this.calRing, this.calBeatEl, h("span", { class: "lm-cal__core" }, icon("hand")));
    pad.addEventListener("pointerdown", (e) => {
      e.preventDefault();
      this.calTap(e.timeStamp);
    });
    const startBtn = button({ label: tr("set.cal.start"), icon: "metronome", variant: "primary", sound: "confirm", onClick: () => (this.calClock ? this.stopCalibration() : this.startCalibration()) });
    this.calUi = { status, dots, result, startBtn, apply };

    const audioOff = stepper({ value: s.gameplay.audioOffsetMs, min: -500, max: 500, step: 1, bigStep: 10, format: (v) => `${v > 0 ? "+" : ""}${v} ms`, onChange: (v) => this.set({ gameplay: { audioOffsetMs: v } }), label: tr("set.audioOffset") });
    const visOff = stepper({ value: s.gameplay.visualOffsetMs, min: -500, max: 500, step: 1, bigStep: 10, format: (v) => `${v > 0 ? "+" : ""}${v} ms`, onChange: (v) => this.set({ gameplay: { visualOffsetMs: v } }), label: tr("set.visualOffset") });
    this.calAudioStepper = audioOff;
    let lat = "";
    try {
      const li = this.ctx.audio.latencyInfo();
      lat = tr("set.latency", { v: Math.round(li.baseLatencyMs + li.outputLatencyMs) });
    } catch {
      /* ignore */
    }
    return h(
      "div",
      null,
      h(
        "div",
        { class: "lm-cal" },
        pad,
        h(
          "div",
          { class: "lm-cal__side" },
          h("h3", { class: "lm-cal__title" }, tr("set.cal.title")),
          h("p", { class: "lm-row__desc" }, tr("set.cal.desc", { n: CAL_TAPS })),
          dots,
          status,
          result,
          h("div", { class: "lm-cal__btns" }, startBtn, apply),
        ),
      ),
      row(tr("set.audioOffset"), tr("set.audioOffset.desc"), audioOff.el, { stack: true }),
      row(tr("set.visualOffset"), tr("set.visualOffset.desc"), visOff.el, { stack: true }),
      lat ? h("p", { class: "lm-set__note" }, icon("info"), lat) : null,
    );
  }
  private calAudioStepper: { set(v: number): void } | null = null;

  private startCalibration(): void {
    suspendMenuMusic(true);
    try {
      this.ctx.audio.setMenuDuck(1);
    } catch {
      /* ignore */
    }
    this.calTaps = [];
    try {
      this.calClock = this.ctx.audio.startMetronome(CAL_BPM);
    } catch (err) {
      console.warn("[ui] metrônomo", err);
      this.calClock = null;
      suspendMenuMusic(false);
      return;
    }
    const ui = this.calUi;
    if (!ui) return;
    ui.apply.replaceChildren();
    setText(ui.result, "");
    setText(ui.status, tr("set.cal.listen"));
    for (const d of ui.dots.children) d.classList.remove("is-on", "is-late", "is-early");
    const lbl = ui.startBtn.querySelector(".lm-btn__label");
    if (lbl) lbl.textContent = tr("set.cal.stop");
    this.el.classList.add("is-calibrating");
  }

  private stopCalibration(finished = false): void {
    try {
      this.ctx.audio.stopMetronome();
    } catch {
      /* ignore */
    }
    this.calClock = null;
    suspendMenuMusic(false);
    try {
      this.ctx.audio.setMenuDuck(0);
    } catch {
      /* ignore */
    }
    this.el.classList.remove("is-calibrating");
    const ui = this.calUi;
    if (!ui) return;
    const lbl = ui.startBtn.querySelector(".lm-btn__label");
    if (lbl) lbl.textContent = tr("set.cal.start");
    if (!finished) setText(ui.status, tr("set.cal.tap"));
  }

  private calTap(perfMs: number): void {
    const clock = this.calClock;
    const ui = this.calUi;
    if (!clock || !ui) return;
    haptic(6, 0.3);
    const beatMs = 60000 / CAL_BPM;
    const t = clock.perfToSongMs(perfMs);
    const n = Math.round(t / beatMs);
    if (n < 1) return; // before the 2nd click
    const err = t - n * beatMs;
    this.calTaps.push(err);
    const dot = ui.dots.children[this.calTaps.length - 1];
    if (dot) {
      dot.classList.add("is-on", Math.abs(err) < 25 ? "is-ok" : err < 0 ? "is-early" : "is-late");
      void anim(dot, [{ transform: "scale(1.8)" }, { transform: "scale(1)" }], { duration: 300 });
    }
    setText(ui.status, tr("set.cal.progress", { n: this.calTaps.length, total: CAL_TAPS }));
    if (this.calTaps.length >= CAL_TAPS) this.finishCalibration();
  }

  private finishCalibration(): void {
    const ui = this.calUi;
    const taps = this.calTaps.slice();
    this.stopCalibration(true);
    if (!ui || taps.length < CAL_MIN) return;
    const sorted = taps.slice().sort((a, b) => a - b);
    const med = sorted[Math.floor(sorted.length / 2)]!;
    const kept = taps.filter((x) => Math.abs(x - med) <= 80);
    const mean = kept.reduce((s, x) => s + x, 0) / Math.max(1, kept.length);
    const std = Math.sqrt(kept.reduce((s, x) => s + (x - mean) ** 2, 0) / Math.max(1, kept.length));
    const v = Math.round(mean);
    setText(ui.result, tr("set.cal.result", { mean: v > 0 ? `+${v}` : String(v), std: Math.round(std) }));
    if (kept.length < CAL_MIN || std > 45) {
      setText(ui.status, tr("set.cal.unstable"));
      return;
    }
    setText(ui.status, "");
    // The metronome clock is raw (no user offset): the mean error IS the device offset.
    const applyBtn = button({
      label: tr("set.cal.apply", { v: v > 0 ? `+${v}` : String(v) }),
      icon: "check",
      variant: "glass",
      sound: "confirm",
      onClick: () => {
        this.set({ gameplay: { audioOffsetMs: clamp(v, -500, 500) } });
        this.calAudioStepper?.set(v);
        toast(tr("set.cal.applied", { v: v > 0 ? `+${v}` : String(v) }), "target");
        ui.apply.replaceChildren();
      },
    });
    ui.apply.replaceChildren(applyBtn);
  }

  private performance(s: Readonly<Settings>): HTMLElement {
    const d = this.display;
    const maxHz = d ? Math.max(d.refreshRate, ...(d.supportedRates.length ? d.supportedRates : [d.refreshRate])) : 60;
    const supported = d?.supportedRates?.length ? d.supportedRates : [maxHz];
    const offered = FPS_STEPS.filter((r) => r <= maxHz + 1 && (r === 30 || r === 60 || supported.some((x) => Math.abs(x - r) <= 2)));
    const fpsDesc = h("div", { class: "lm-row__desc" });
    const fpsWrap = h("div", { class: "lm-fps" });
    const renderFps = (mode: PerformanceMode, target: FpsTarget): void => {
      const c = Math.min(MODE_CAP[mode], maxHz);
      const opts: FpsTarget[] = ["auto", ...offered];
      fpsWrap.replaceChildren(
        ...opts.map((o) => {
          const disabled = o !== "auto" && o > c;
          const b = h("button", { type: "button", class: `lm-chip lm-press lm-noripple ${target === o ? "is-on" : ""}`, disabled }, o === "auto" ? tr("set.fps.auto") : `${o}`);
          b.addEventListener("click", () => {
            feedback("select");
            this.set({ performance: { fpsTarget: o } });
            renderFps(this.ctx.settings.get().performance.mode, o);
          });
          return b;
        }),
      );
      setText(fpsDesc, tr("set.fps.desc", { cap: c < maxHz ? tr("set.fps.cap", { hz: c }) : "" }).trim());
    };
    renderFps(s.performance.mode, s.performance.fpsTarget);
    const modeDesc = h("div", { class: "lm-row__desc" }, tr(`set.mode.desc.${s.performance.mode}`));
    const displayLine = d
      ? h(
          "p",
          { class: "lm-set__display" },
          icon("gauge"),
          tr("set.display", { hz: Math.round(d.refreshRate), rates: supported.map((x) => Math.round(x)).join(" / ") + " Hz" }),
          d.source === "estimated" ? h("span", { class: "lm-muted" }, ` ${tr("set.display.est")}`) : null,
          h("span", { class: "lm-muted" }, ` · ${d.widthPx}×${d.heightPx}`),
        )
      : h("p", { class: "lm-set__display" }, icon("gauge"), tr("ui.loading"));
    return h(
      "div",
      null,
      displayLine,
      h(
        "div",
        { class: "lm-row lm-row--stack" },
        h("div", { class: "lm-row__text" }, h("div", { class: "lm-row__label" }, tr("set.mode")), modeDesc),
        h(
          "div",
          { class: "lm-row__ctl" },
          segmented(
            (["battery", "balanced", "max"] as const).map((m) => ({ value: m, label: tr(`set.mode.${m}`) })),
            s.performance.mode,
            (m) => {
              this.set({ performance: { mode: m } });
              setText(modeDesc, tr(`set.mode.desc.${m}`));
              renderFps(m, this.ctx.settings.get().performance.fpsTarget);
            },
          ).el,
        ),
      ),
      h("div", { class: "lm-row lm-row--stack" }, h("div", { class: "lm-row__text" }, h("div", { class: "lm-row__label" }, tr("set.fps")), fpsDesc), h("div", { class: "lm-row__ctl" }, fpsWrap)),
      row(
        tr("set.quality"),
        null,
        segmented((["low", "medium", "high", "ultra"] as QualityLevel[]).map((q) => ({ value: q, label: tr(`set.q.${q}`) })), s.performance.quality, (q) => this.set({ performance: { quality: q } })).el,
        { stack: true },
      ),
      row(tr("set.renderScale"), tr("set.renderScale.desc"), slider({ min: 0.5, max: 1, step: 0.05, value: s.performance.renderScale, format: (v) => `${Math.round(v * 100)}%`, onChange: (v) => this.set({ performance: { renderScale: v } }) }).el),
      row(tr("set.reduceParticles"), null, toggle(s.performance.reduceParticles, (v) => this.set({ performance: { reduceParticles: v } })).el),
      row(tr("set.reduceEffects"), tr("set.reduceEffects.desc"), toggle(s.performance.reduceEffects, (v) => this.set({ performance: { reduceEffects: v } })).el),
      row(tr("set.diagnostics"), tr("set.diagnostics.desc"), toggle(s.performance.showDiagnostics, (v) => this.set({ performance: { showDiagnostics: v } })).el),
    );
  }

  private haptics(s: Readonly<Settings>): HTMLElement {
    return h(
      "div",
      null,
      row(tr("set.haptics"), tr("set.haptics.desc"), toggle(s.haptics.enabled, (v) => this.set({ haptics: { enabled: v } })).el, { ico: "vibrate" }),
      row(
        tr("set.hapticsIntensity"),
        null,
        h(
          "div",
          { class: "lm-inline" },
          slider({ min: 0.1, max: 1, step: 0.05, value: s.haptics.intensity, format: (v) => `${Math.round(v * 100)}%`, onChange: (v) => this.set({ haptics: { intensity: v } }) }).el,
          button({ label: tr("set.hapticsTest"), icon: "vibrate", variant: "glass", size: "sm", sound: "none", onClick: () => haptic(40, 1) }),
        ),
      ),
    );
  }

  private accessibility(s: Readonly<Settings>): HTMLElement {
    const t = (key: keyof Settings["accessibility"], label: string): HTMLElement =>
      row(tr(label), tr(`${label}.desc`), toggle(s.accessibility[key], (v) => this.set({ accessibility: { [key]: v } as Partial<Settings["accessibility"]> })).el);
    return h("div", null, t("reduceMotion", "set.reduceMotion"), t("reduceFlashing", "set.reduceFlashing"), t("highContrast", "set.highContrast"), t("largeText", "set.largeText"));
  }

  // ---------------------------------------------------------------- frame
  update(): void {
    const clock = this.calClock;
    if (!clock || !this.calRing) return;
    const beatMs = 60000 / CAL_BPM;
    // Same sign as gameplay (visualMs = clock + visualOffsetMs): positive pulses earlier.
    const now = clock.nowMs() + this.ctx.settings.get().gameplay.visualOffsetMs;
    if (now < -beatMs) return;
    const ph = (((now % beatMs) + beatMs) % beatMs) / beatMs;
    const pulse = Math.pow(1 - ph, 3);
    const q = Math.round(pulse * 40) / 40;
    if (q !== this.calLastQ) {
      this.calLastQ = q;
      this.calRing.style.transform = `scale(${(1 + 0.22 * q * (0.4 + 0.6 * motion())).toFixed(3)})`;
      this.calRing.style.opacity = (0.25 + 0.75 * q).toFixed(2);
      if (this.calBeatEl) this.calBeatEl.style.opacity = q.toFixed(2);
    }
  }

  protected override teardown(): void {
    if (this.calClock) this.stopCalibration();
    this.calUi = null;
    this.calRing = this.calBeatEl = null;
    this.calAudioStepper = null;
    this.nav.clear();
  }
}
