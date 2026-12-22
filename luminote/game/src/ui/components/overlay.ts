/** Modals and toasts, rendered in #overlay (below the transition layer). */
import { button, type ButtonVariant } from "./controls";
import { h } from "./dom";
import { sfx, type FeedbackKind } from "./feedback";
import { icon, type IconName } from "./icons";
import { anim, dist, EASE } from "./motion";

let layer: HTMLElement | null = null;

export function overlayLayer(): HTMLElement {
  if (layer && layer.isConnected) return layer;
  const host = document.getElementById("overlay") ?? document.body;
  layer = h("div", { class: "lm-layer" });
  // keep the transition layer (if any) on top
  host.insertBefore(layer, host.firstChild);
  return layer;
}

// ---------------------------------------------------------------------------
// Modal
// ---------------------------------------------------------------------------

export interface ModalAction {
  label: string;
  variant?: ButtonVariant;
  icon?: IconName;
  sound?: FeedbackKind;
  /** Return false to keep the modal open. */
  onClick?: () => void | boolean;
}

export interface ModalOpts {
  title: string;
  jp?: string;
  text?: string;
  body?: HTMLElement;
  actions: ModalAction[];
  /** Tap on the backdrop / back button closes (default true). */
  dismissable?: boolean;
  cls?: string;
  onClose?: () => void;
}

interface OpenModal {
  close: () => void;
  dismissable: boolean;
}
const stack: OpenModal[] = [];

export function openModal(o: ModalOpts): { close: () => void } {
  const root = overlayLayer();
  const panel = h(
    "div",
    { class: `lm-modal__panel lm-panel lm-edge ${o.cls ?? ""}`, role: "dialog", "aria-modal": "true", "aria-label": o.title },
    h("div", { class: "lm-modal__head" }, o.jp ? h("span", { class: "lm-jp lm-modal__jp" }, o.jp) : null, h("h2", { class: "lm-modal__title" }, o.title)),
    o.text ? h("p", { class: "lm-modal__text" }, o.text) : null,
    o.body ?? null,
    h(
      "div",
      { class: "lm-modal__actions" },
      o.actions.map((a) =>
        button({
          label: a.label,
          icon: a.icon,
          variant: a.variant ?? "secondary",
          sound: a.sound ?? (a.variant === "primary" ? "confirm" : "tap"),
          onClick: () => {
            if (a.onClick?.() === false) return;
            viaAction = true;
            close();
          },
        }),
      ),
    ),
  );
  const backdrop = h("div", { class: "lm-modal__backdrop" });
  const wrap = h("div", { class: "lm-modal" }, backdrop, panel);
  root.appendChild(wrap);
  const dismissable = o.dismissable !== false;
  if (dismissable) backdrop.addEventListener("click", () => close());
  void anim(backdrop, [{ opacity: 0 }, { opacity: 1 }], { duration: 240 });
  void anim(panel, [{ opacity: 0, transform: `translate3d(0,${1.6 * dist(1)}rem,0) scale(.97)` }, { opacity: 1, transform: "none" }], {
    duration: 420,
    easing: EASE.out,
  });
  sfx("ui-open");
  let closed = false;
  let viaAction = false;
  const entry: OpenModal = { close: () => close(), dismissable };
  stack.push(entry);
  function close(): void {
    if (closed) return;
    closed = true;
    if (!viaAction) sfx("ui-close"); // dismissed (backdrop / back); actions play their own sound
    const i = stack.indexOf(entry);
    if (i >= 0) stack.splice(i, 1);
    void anim(backdrop, [{ opacity: 1 }, { opacity: 0 }], { duration: 180, fill: "forwards" });
    void anim(panel, [{ opacity: 1, transform: "none" }, { opacity: 0, transform: "scale(.97)" }], {
      duration: 180,
      easing: EASE.in,
      fill: "forwards",
    }).then(() => wrap.remove());
    o.onClose?.();
  }
  (panel.querySelector(".lm-btn--primary") as HTMLElement | null)?.focus({ preventScroll: true });
  return { close };
}

/** Back button handling: closes the top-most modal. Returns true if handled. */
export function closeTopOverlay(): boolean {
  const top = stack[stack.length - 1];
  if (!top) return false;
  if (top.dismissable) top.close();
  return true;
}

export function closeAllOverlays(): void {
  for (const m of stack.slice()) m.close();
}

// ---------------------------------------------------------------------------
// Toast
// ---------------------------------------------------------------------------

let toastEl: HTMLElement | null = null;
let toastTimer = 0;

export function toast(text: string, ico: IconName = "check", tone: "ok" | "info" | "warn" = "ok"): void {
  const root = overlayLayer();
  toastEl?.remove();
  clearTimeout(toastTimer);
  if (tone === "warn") sfx("ui-error");
  const el = h("div", { class: `lm-toast lm-toast--${tone}`, role: "status" }, icon(ico), h("span", null, text));
  toastEl = el;
  root.appendChild(el);
  void anim(el, [{ opacity: 0, transform: `translate3d(-50%,${1.2 * dist(1)}rem,0)` }, { opacity: 1, transform: "translate3d(-50%,0,0)" }], {
    duration: 360,
    easing: EASE.out,
  });
  toastTimer = window.setTimeout(() => {
    void anim(el, [{ opacity: 1 }, { opacity: 0 }], { duration: 260, fill: "forwards" }).then(() => el.remove());
  }, 2200);
}
