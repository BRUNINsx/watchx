/**
 * Transition layer (#overlay). run(kind, swap): the cover animates in while the
 * old screen plays its exit animation (inside swap); once both are done the
 * cover is revealed and run() resolves right away, so the router's
 * `next.enter()` plays together with the reveal. Only transform/opacity.
 */
import type { TransitionKind, TransitionLayer } from "../contracts";
import { currentAccent, hexToRgb, rgbToLch } from "./components/accent";
import { h } from "./components/dom";
import { EASE, isReducedMotion, noFlash } from "./components/motion";

const pause = (ms: number): Promise<void> => new Promise((r) => setTimeout(r, ms));

export function createTransitionLayer(host: HTMLElement): TransitionLayer {
  const root = h("div", { class: "lm-tx", "aria-hidden": "true" });
  host.appendChild(root);
  let gen = 0;

  const play = (el: Element, frames: Keyframe[], duration: number, easing: string = EASE.inOut, delay = 0): Animation =>
    el.animate(frames, { duration, easing, delay, fill: "both" });
  const done = (as: Animation[]): Promise<void> => Promise.all(as.map((a) => a.finished.catch(() => undefined))).then(() => undefined);
  const screensEl = (): HTMLElement | null => document.getElementById("screens");

  async function run(kind: TransitionKind, swap: () => Promise<void>): Promise<void> {
    const my = ++gen;
    for (const a of root.getAnimations({ subtree: true })) a.cancel();
    root.replaceChildren();
    root.classList.add("is-active");
    const reduce = isReducedMotion();
    const calm = noFlash();
    const k: TransitionKind = reduce ? "fade" : kind;
    root.dataset.kind = k;

    let coverIn: Animation[] = [];
    let reveal: () => Animation[];

    if (k === "fade") {
      const veil = h("div", { class: "lm-tx__veil" });
      root.append(veil);
      coverIn = [play(veil, [{ opacity: 0 }, { opacity: 1 }], reduce ? 160 : 240, EASE.inOut)];
      reveal = () => [play(veil, [{ opacity: 1 }, { opacity: 0 }], reduce ? 200 : 320, EASE.out)];
    } else if (k === "slide-left" || k === "slide-right") {
      const dir = k === "slide-left" ? 1 : -1;
      const panels = [h("div", { class: "lm-tx__shutter lm-tx__shutter--a" }), h("div", { class: "lm-tx__shutter lm-tx__shutter--b" }), h("div", { class: "lm-tx__shutter lm-tx__shutter--c" })];
      root.append(...panels);
      coverIn = panels.map((p, i) => play(p, [{ transform: `translateX(${dir * 130}%) skewX(${-dir * 14}deg)` }, { transform: `translateX(0) skewX(${-dir * 14}deg)` }], 380, EASE.out, i * 55));
      reveal = () => panels.map((p, i) => play(p, [{ transform: `translateX(0) skewX(${-dir * 14}deg)` }, { transform: `translateX(${-dir * 130}%) skewX(${-dir * 14}deg)` }], 420, EASE.inOut, (2 - i) * 45));
    } else if (k === "zoom") {
      const iris = h("div", { class: "lm-tx__iris" });
      const glow = h("div", { class: `lm-tx__glow ${calm ? "is-calm" : ""}` });
      root.append(iris, glow);
      const sc = screensEl();
      const scr = sc ? [play(sc, [{ transform: "scale(1)", opacity: 1 }, { transform: "scale(1.08)", opacity: 0 }], 380, EASE.in)] : [];
      coverIn = [play(iris, [{ transform: "translate(-50%,-50%) scale(0)", opacity: 1 }, { transform: "translate(-50%,-50%) scale(1)", opacity: 1 }], 420, EASE.in), play(glow, [{ opacity: 0, transform: "translate(-50%,-50%) scale(.3)" }, { opacity: calm ? 0.25 : 0.85, transform: "translate(-50%,-50%) scale(1)" }], 420, EASE.out), ...scr];
      reveal = () => {
        const out = [
          play(iris, [{ opacity: 1, transform: "translate(-50%,-50%) scale(1)" }, { opacity: 0, transform: "translate(-50%,-50%) scale(1.25)" }], 460, EASE.out),
          play(glow, [{ opacity: calm ? 0.25 : 0.85 }, { opacity: 0 }], 380, EASE.out),
        ];
        if (sc) {
          for (const a of sc.getAnimations()) a.cancel();
          out.push(play(sc, [{ transform: "scale(.94)", opacity: 0 }, { transform: "scale(1)", opacity: 1 }], 520, EASE.out));
        }
        return out;
      };
    } else {
      // particles: diagonal light shards (petals when the menu colour is a sakura pink)
      const petals = isSakuraAccent();
      const veil = h("div", { class: "lm-tx__veil lm-tx__veil--soft" });
      const shards: HTMLElement[] = [];
      const n = 22;
      for (let i = 0; i < n; i++) {
        const s = h("i", { class: `lm-tx__shard ${petals ? "is-petal" : ""} ${calm ? "is-calm" : ""}` });
        const y = -10 + Math.random() * 120;
        const len = 8 + Math.random() * 22;
        s.style.cssText = `top:${y.toFixed(1)}%;width:${len.toFixed(1)}rem;--h:${(0.25 + Math.random() * 0.6).toFixed(2)}rem;--o:${(0.45 + Math.random() * 0.55).toFixed(2)}`;
        shards.push(s);
      }
      root.append(veil, ...shards);
      coverIn = [
        play(veil, [{ opacity: 0 }, { opacity: 1 }], 520, EASE.inOut, 80),
        ...shards.map((s, i) =>
          play(s, [{ transform: "translate3d(-40vw,40vh,0) rotate(-32deg) scaleX(.2)", opacity: 0 }, { opacity: 1, offset: 0.3 }, { transform: "translate3d(120vw,-40vh,0) rotate(-32deg) scaleX(1)", opacity: 0 }], 900 + (i % 5) * 80, EASE.out, (i * 23) % 260),
        ),
      ];
      reveal = () => [play(veil, [{ opacity: 1 }, { opacity: 0 }], 520, EASE.out)];
    }

    let err: unknown = null;
    try {
      await Promise.all([done(k === "particles" ? coverIn.slice(0, 1) : coverIn), swap()]);
    } catch (e) {
      err = e;
    }
    if (k === "particles") await pause(40);
    if (my !== gen) {
      if (err) throw err;
      return;
    }
    const out = reveal();
    void done(out).then(() => {
      if (my !== gen) return;
      for (const a of root.getAnimations({ subtree: true })) a.cancel();
      root.replaceChildren();
      root.classList.remove("is-active");
      const s2 = screensEl();
      if (s2) for (const a of s2.getAnimations()) a.cancel();
    });
    if (err) throw err;
  }

  return { run };
}

function isSakuraAccent(): boolean {
  const x = rgbToLch(hexToRgb(currentAccent()));
  return x.c > 0.08 && (x.h >= 330 || x.h <= 10);
}
