/** Title: animated LUMINOTE logo reveal; the first tap unlocks audio and starts the menu music. */
import logoSvg from "../assets/logo.svg?raw";
import { menuScene } from "../components/colors";
import { h } from "../components/dom";
import { haptic, sfx } from "../components/feedback";
import { createIdolSafe, type IdolHandle } from "../components/idol";
import { anim, dist, EASE, motion } from "../components/motion";
import { tr } from "../strings";
import { BaseScreen } from "./base";

declare const __APP_VERSION__: string | undefined;

export class TitleScreen extends BaseScreen {
  private starting = false;
  private logo!: HTMLElement;
  private letters: HTMLElement[] = [];
  private sweep!: HTMLElement;
  private lines: HTMLElement[] = [];
  private kana!: HTMLElement;
  private tagline!: HTMLElement;
  private prompt!: HTMLElement;
  private foot!: HTMLElement;
  private sweepTimer = 0;
  private idol: IdolHandle | null = null;

  protected async build(): Promise<void> {
    this.starting = false;
    this.ctx.renderer.setScene(menuScene(this.ctx.renderer), { fadeMs: 1400 });
    this.ctx.renderer.setDim(0, 600);
    this.el.classList.add("lm-vignette");

    const art = h("span", { class: "lm-logo__ch lm-logo__art" });
    art.innerHTML = logoSvg;
    this.letters = [art];
    this.sweep = h("span", { class: "lm-logo__sweep", "aria-hidden": "true" });
    this.logo = h("h1", { class: "lm-logo", "aria-label": "NoteX" }, this.letters, this.sweep);
    this.lines = [h("span", { class: "lm-title__line lm-title__line--l" }), h("span", { class: "lm-title__line lm-title__line--r" })];
    this.kana = h("div", { class: "lm-title__kana lm-jp" }, tr("ui.brand.kana"));
    this.tagline = h(
      "div",
      { class: "lm-title__tagline" },
      h("span", { class: "lm-jp" }, tr("ui.tagline.jp")),
      h("i", { class: "lm-title__dot" }),
      h("span", null, tr("ui.tagline")),
    );
    this.prompt = h(
      "div",
      { class: "lm-title__start" },
      h("span", { class: "lm-title__start-ring", "aria-hidden": "true" }),
      h("span", { class: "lm-title__start-text" }, tr("title.start")),
      h("span", { class: "lm-title__hint" }, tr("title.hint")),
    );
    const version = typeof __APP_VERSION__ === "string" ? __APP_VERSION__ : "0.1.0";
    this.foot = h(
      "footer",
      { class: "lm-title__foot" },
      h("span", null, tr("ui.version", { v: version })),
      h("span", null, tr("title.studio")),
    );

    this.idol = createIdolSafe("title");
    if (this.idol) this.idol.el.classList.add("lm-title__idol");
    if (this.idol) {
      this.el.append(this.idol.el);
      this.el.classList.add("has-idol");
    }
    this.el.append(
      this.particles(),
      h("div", { class: "lm-title__halo", "aria-hidden": "true" }),
      h("div", { class: "lm-title__center" }, h("div", { class: "lm-title__logo-wrap" }, this.lines[0]!, this.logo, this.lines[1]!), this.tagline),
      this.prompt,
      this.foot,
    );

    this.listen(this.el, "pointerdown", (e) => this.start(e.clientX, e.clientY));
    this.listen(window, "keydown", (e) => {
      if (e.key === "Enter" || e.key === " ") this.start(innerWidth / 2, innerHeight / 2);
    });

    // Do not reveal with fallback fonts: wait briefly for the display font.
    try {
      await Promise.race([document.fonts.load('800 1em "Unbounded"'), new Promise((r) => setTimeout(r, 900))]);
    } catch {
      /* ignore */
    }
  }

  private particles(): HTMLElement {
    const n = Math.round(10 + 22 * motion());
    const wrap = h("div", { class: "lm-particles", "aria-hidden": "true" });
    for (let i = 0; i < n; i++) {
      const s = 0.4 + Math.random() * 1.1;
      const p = h("i", {
        style: `left:${(Math.random() * 100).toFixed(2)}%;--s:${s.toFixed(2)};--dx:${((Math.random() - 0.5) * 8).toFixed(1)}rem;--o:${(0.35 + Math.random() * 0.6).toFixed(2)};animation-duration:${(7 + Math.random() * 9).toFixed(1)}s;animation-delay:${(-Math.random() * 14).toFixed(1)}s`,
      });
      if (i % 4 === 0) p.className = "is-petal";
      else if (i % 3 === 0) p.className = "is-warm";
      wrap.appendChild(p);
    }
    return wrap;
  }

  protected override async animateIn(): Promise<void> {
    const d = dist(1);
    const ps: Promise<void>[] = [];
    ps.push(anim(this.kana, [{ opacity: 0, transform: `translate3d(0,${0.8 * d}rem,0) scaleX(${1 + 0.25 * d})` }, { opacity: 1, transform: "none" }], { duration: 1200, delay: 150 }));
    this.letters.forEach((l, i) => {
      ps.push(
        anim(
          l,
          [
            { opacity: 0, transform: `translate3d(0,${0.35 * d}em,0) scale(${1 - 0.18 * d})` },
            { opacity: 1, transform: "none" },
          ],
          { duration: 900, delay: 260 + i * 70, easing: EASE.out },
        ),
      );
    });
    this.lines.forEach((l, i) => {
      ps.push(anim(l, [{ opacity: 0, transform: "scaleX(0)" }, { opacity: 1, transform: "scaleX(1)" }], { duration: 1100, delay: 700 + i * 60, easing: EASE.out, essential: true }));
    });
    ps.push(anim(this.tagline, [{ opacity: 0, transform: `translate3d(0,${0.8 * d}rem,0)` }, { opacity: 1, transform: "none" }], { duration: 900, delay: 1000 }));
    ps.push(anim(this.prompt, [{ opacity: 0 }, { opacity: 1 }], { duration: 900, delay: 1350 }));
    ps.push(anim(this.foot, [{ opacity: 0 }, { opacity: 1 }], { duration: 900, delay: 1500 }));
    this.runSweep(950);
    void Promise.all(ps);
    await new Promise((r) => setTimeout(r, 500));
  }

  private runSweep(delay: number): void {
    if (!this.alive) return;
    this.sweepTimer = window.setTimeout(() => {
      if (!this.alive || motion() <= 0.02) return;
      void anim(this.sweep, [{ transform: "translateX(-30%) skewX(-20deg)", opacity: 0 }, { opacity: 1, offset: 0.25 }, { opacity: 1, offset: 0.75 }, { transform: "translateX(560%) skewX(-20deg)", opacity: 0 }], {
        duration: 1500,
        easing: EASE.inOut,
      });
      this.runSweep(5200);
    }, delay);
  }

  private start(x: number, y: number): void {
    if (this.starting) return;
    this.starting = true;
    // unlock() must start synchronously inside the gesture
    const unlock = this.ctx.audio.unlock().catch((err: unknown) => console.warn("[ui] unlock", err));
    this.burst(x, y);
    try {
      this.idol?.react("select");
    } catch {
      /* ignore */
    }
    void unlock.then(() => {
      sfx("ui-confirm");
      haptic(14, 0.7);

    });
    window.setTimeout(() => void this.go("home", undefined, "zoom"), 260);
  }

  private burst(x: number, y: number): void {
    const b = h("span", { class: "lm-title__burst", style: `left:${x}px;top:${y}px` });
    this.el.appendChild(b);
    void anim(b, [{ transform: "translate(-50%,-50%) scale(0.1)", opacity: 0.9 }, { transform: "translate(-50%,-50%) scale(1)", opacity: 0 }], { duration: 700, easing: EASE.out, essential: true, fill: "forwards" });
    this.prompt.classList.add("is-go");
  }

  update(): void {
    if (!this.idol) return;
    try {
      const mb = this.ctx.audio.menuBeat();
      if (mb && mb.bpm > 0) this.idol.setBeat(mb.beat - Math.floor(mb.beat), mb.bpm);
    } catch {
      /* ignore */
    }
  }

  protected override teardown(): void {
    try {
      this.idol?.destroy();
    } catch {
      /* ignore */
    }
    this.idol = null;
    clearTimeout(this.sweepTimer);
  }

  override onBack(): boolean {
    return false; // let the platform close the app
  }
}
