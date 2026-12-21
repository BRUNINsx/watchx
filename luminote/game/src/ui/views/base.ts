/** Base class for every screen: lifecycle, listeners, entrance/exit animations. */
import type { AppContext, Screen, ScreenId, TransitionKind } from "../../contracts";
import { backButton } from "../components/controls";
import { h } from "../components/dom";
import { fadeOutScreen, staggerIn } from "../components/motion";
import { closeTopOverlay } from "../components/overlay";
import { tr } from "../strings";

export abstract class BaseScreen<P = unknown> implements Screen<P> {
  readonly el: HTMLElement;
  protected offs: Array<() => void> = [];
  protected alive = false;

  constructor(
    readonly id: ScreenId,
    protected readonly ctx: AppContext,
  ) {
    this.el = h("section", { class: `lm-screen lm-screen--${id}`, "data-screen": id });
  }

  async mount(params: P): Promise<void> {
    this.alive = true;
    for (const a of this.el.getAnimations()) a.cancel();
    this.el.classList.add("is-pre");
    this.el.replaceChildren();
    await this.build(params);
  }

  protected abstract build(params: P): void | Promise<void>;

  async enter(from: ScreenId | null): Promise<void> {
    this.el.classList.remove("is-pre");
    await this.animateIn(from);
  }

  protected animateIn(_from: ScreenId | null): Promise<void> {
    return staggerIn(this.el);
  }

  exit(_to: ScreenId): Promise<void> {
    return fadeOutScreen(this.el);
  }

  unmount(): void {
    this.alive = false;
    for (const f of this.offs.splice(0)) {
      try {
        f();
      } catch (err) {
        console.warn("[ui] cleanup", err);
      }
    }
    this.teardown();
    for (const a of this.el.getAnimations()) a.cancel();
    this.el.replaceChildren();
  }

  /** Screen-specific cleanup (listeners registered with `listen` are removed automatically). */
  protected teardown(): void {}

  onBack(): boolean {
    if (closeTopOverlay()) return true;
    return this.back();
  }

  /** Default back: return to home. */
  protected back(): boolean {
    void this.go("home", undefined, "slide-right");
    return true;
  }

  protected go(id: ScreenId, params?: unknown, kind: TransitionKind = "slide-left"): Promise<void> {
    return this.ctx.router.go(id, params, kind);
  }

  protected listen<K extends keyof WindowEventMap>(target: Window, type: K, fn: (e: WindowEventMap[K]) => void, opts?: AddEventListenerOptions): void;
  protected listen<K extends keyof DocumentEventMap>(target: Document, type: K, fn: (e: DocumentEventMap[K]) => void, opts?: AddEventListenerOptions): void;
  protected listen<K extends keyof HTMLElementEventMap>(target: HTMLElement, type: K, fn: (e: HTMLElementEventMap[K]) => void, opts?: AddEventListenerOptions): void;
  protected listen(target: EventTarget, type: string, fn: (e: never) => void, opts?: AddEventListenerOptions): void {
    const l = fn as unknown as EventListener;
    target.addEventListener(type, l, opts);
    this.offs.push(() => target.removeEventListener(type, l, opts));
  }

  protected onDispose(fn: () => void): void {
    this.offs.push(fn);
  }

  /** Standard top bar: back button + title + Japanese accent + optional right slot. */
  protected topbar(titleKey: string, jpKey: string, right?: HTMLElement | HTMLElement[] | null): HTMLElement {
    return h(
      "header",
      { class: "lm-topbar", "data-in": "down" },
      backButton(() => this.onBack()),
      h("div", { class: "lm-topbar__title" }, h("span", { class: "lm-jp" }, tr(jpKey)), h("h1", null, tr(titleKey))),
      h("div", { class: "lm-topbar__spacer" }),
      right ?? null,
    );
  }
}
