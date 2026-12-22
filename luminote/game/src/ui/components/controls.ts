/** Buttons, toggles, sliders, segmented controls, chips, steppers and setting rows. */
import { h, type Child } from "./dom";
import { feedback, hoverSound, tickSound, type FeedbackKind } from "./feedback";
import { icon, type IconName } from "./icons";
import { EASE, isReducedMotion } from "./motion";

// ---------------------------------------------------------------------------
// Press effect (scale + glow + ripple) — one delegated listener for the app.
// ---------------------------------------------------------------------------

let pressInstalled = false;

export function installPressEffects(): void {
  if (pressInstalled) return;
  pressInstalled = true;
  document.addEventListener(
    "pointerdown",
    (e) => {
      const t = (e.target as Element | null)?.closest?.(".lm-press") as HTMLElement | null;
      if (!t || (t as HTMLButtonElement).disabled || t.getAttribute("aria-disabled") === "true") return;
      t.classList.add("is-down");
      if (!t.classList.contains("lm-noripple")) ripple(t, e.clientX, e.clientY);
      const up = (): void => {
        t.classList.remove("is-down");
        window.removeEventListener("pointerup", up, true);
        window.removeEventListener("pointercancel", up, true);
      };
      window.addEventListener("pointerup", up, true);
      window.addEventListener("pointercancel", up, true);
    },
    { capture: true, passive: true },
  );
  // hover / keyboard focus: a soft "ui-hover" when the pointer enters a new control (mouse only)
  let hovered: Element | null = null;
  document.addEventListener(
    "pointerover",
    (e) => {
      if (e.pointerType !== "mouse") return;
      const t = (e.target as Element | null)?.closest?.(".lm-press:not(:disabled)") ?? null;
      if (t === hovered) return;
      hovered = t;
      if (t && !t.closest("[inert]")) hoverSound(e);
    },
    { passive: true },
  );
  document.addEventListener("focusin", (e) => {
    const t = e.target as Element | null;
    if (t?.matches?.(":focus-visible") && t.closest(".lm-screen, .lm-layer")) hoverSound();
  });
}

function ripple(t: HTMLElement, x: number, y: number): void {
  if (isReducedMotion()) return;
  const r = t.getBoundingClientRect();
  const size = Math.max(r.width, r.height) * 2.2;
  const el = document.createElement("span");
  el.className = "lm-ripple";
  el.style.cssText = `width:${size}px;height:${size}px;left:${x - r.left - size / 2}px;top:${y - r.top - size / 2}px`;
  t.appendChild(el);
  const a = el.animate(
    [
      { transform: "scale(0.05)", opacity: 0.5 },
      { transform: "scale(1)", opacity: 0 },
    ],
    { duration: 620, easing: EASE.out },
  );
  a.onfinish = () => el.remove();
  a.oncancel = () => el.remove();
}

// ---------------------------------------------------------------------------
// Buttons
// ---------------------------------------------------------------------------

export type ButtonVariant = "primary" | "secondary" | "ghost" | "danger" | "glass";

export interface ButtonOpts {
  label?: string;
  sub?: string;
  icon?: IconName;
  iconRight?: IconName;
  variant?: ButtonVariant;
  size?: "sm" | "md" | "lg" | "xl";
  sound?: FeedbackKind;
  cls?: string;
  title?: string;
  disabled?: boolean;
  onClick?: (e: MouseEvent) => void;
}

export function button(o: ButtonOpts): HTMLButtonElement {
  const b = h(
    "button",
    {
      type: "button",
      class: `lm-btn lm-btn--${o.variant ?? "secondary"} lm-btn--${o.size ?? "md"} lm-press ${o.cls ?? ""}`,
      "aria-label": o.title ?? null,
      title: o.title ?? null,
      disabled: o.disabled ?? false,
    },
    o.icon ? icon(o.icon, "lm-btn__ico") : null,
    o.label
      ? h("span", { class: "lm-btn__text" }, h("span", { class: "lm-btn__label" }, o.label), o.sub ? h("span", { class: "lm-btn__sub" }, o.sub) : null)
      : null,
    o.iconRight ? icon(o.iconRight, "lm-btn__ico lm-btn__ico--r") : null,
  );
  b.addEventListener("click", (e) => {
    if (b.disabled) return;
    feedback(o.sound ?? "tap");
    o.onClick?.(e);
  });
  return b;
}

export function iconButton(name: IconName, title: string, onClick: () => void, cls = "", sound: FeedbackKind = "tap"): HTMLButtonElement {
  return button({ icon: name, title, onClick, cls: `lm-btn--icon ${cls}`, variant: "glass", sound });
}

export function backButton(onClick: () => void): HTMLButtonElement {
  return iconButton("back", "Voltar", onClick, "lm-back", "back");
}

// ---------------------------------------------------------------------------
// Toggle
// ---------------------------------------------------------------------------

export interface Control<T> {
  el: HTMLElement;
  set(v: T): void;
  get(): T;
}

export function toggle(value: boolean, onChange: (v: boolean) => void, label?: string): Control<boolean> {
  let v = value;
  const el = h(
    "button",
    { type: "button", role: "switch", class: "lm-toggle lm-press lm-noripple", "aria-label": label ?? null },
    h("span", { class: "lm-toggle__track" }, h("span", { class: "lm-toggle__knob" })),
  );
  const set = (nv: boolean): void => {
    v = nv;
    el.setAttribute("aria-checked", String(nv));
    el.classList.toggle("is-on", nv);
  };
  set(value);
  el.addEventListener("click", () => {
    set(!v);
    feedback(v ? "toggleOn" : "toggleOff");
    onChange(v);
  });
  return { el, set, get: () => v };
}

// ---------------------------------------------------------------------------
// Slider (native range, styled; touch friendly)
// ---------------------------------------------------------------------------

export interface SliderOpts {
  min: number;
  max: number;
  step: number;
  value: number;
  format?: (v: number) => string;
  /** Fires while dragging. */
  onInput?: (v: number) => void;
  /** Fires when released. */
  onChange?: (v: number) => void;
  label?: string;
  cls?: string;
}

export function slider(o: SliderOpts): Control<number> & { input: HTMLInputElement } {
  const input = h("input", {
    type: "range",
    min: o.min,
    max: o.max,
    step: o.step,
    class: "lm-range",
    "aria-label": o.label ?? null,
  });
  const out = h("output", { class: "lm-slider__val" });
  const el = h("div", { class: `lm-slider ${o.cls ?? ""}` }, input, out);
  const paint = (v: number): void => {
    const p = (v - o.min) / (o.max - o.min || 1);
    input.style.setProperty("--p", `${(p * 100).toFixed(2)}%`);
    out.textContent = o.format ? o.format(v) : String(v);
  };
  const set = (v: number): void => {
    input.value = String(v);
    paint(Number(input.value));
  };
  set(o.value);
  let lastStep = Math.round(o.value / o.step);
  input.addEventListener("input", () => {
    const v = Number(input.value);
    paint(v);
    // one soft tick per ~5 % of travel (or per step on coarse sliders)
    const detent = Math.max(o.step, (o.max - o.min) / 20);
    const st = Math.round(v / detent);
    if (st !== lastStep) {
      lastStep = st;
      tickSound();
    }
    o.onInput?.(v);
  });
  input.addEventListener("change", () => {
    feedback("select");
    o.onChange?.(Number(input.value));
  });
  return { el, input, set, get: () => Number(input.value) };
}

// ---------------------------------------------------------------------------
// Segmented control (equal-width options, sliding indicator)
// ---------------------------------------------------------------------------

export interface SegOption<T> {
  value: T;
  label: string;
  icon?: IconName;
  glyph?: Node;
  disabled?: boolean;
  title?: string;
}

export function segmented<T extends string | number>(
  options: SegOption<T>[],
  value: T,
  onChange: (v: T) => void,
  cls = "",
): Control<T> {
  let v = value;
  const ind = h("span", { class: "lm-seg__ind", "aria-hidden": "true" });
  const btns = options.map((o) => {
    const b = h(
      "button",
      {
        type: "button",
        role: "radio",
        class: "lm-seg__opt lm-press lm-noripple",
        disabled: o.disabled ?? false,
        title: o.title ?? null,
      },
      o.glyph ?? (o.icon ? icon(o.icon) : null),
      h("span", null, o.label),
    );
    b.addEventListener("click", () => {
      if (o.value === v) return;
      set(o.value);
      feedback("select");
      onChange(o.value);
    });
    return b;
  });
  const el = h("div", { class: `lm-seg ${cls}`, role: "radiogroup", style: `--n:${options.length}` }, ind, btns);
  const set = (nv: T): void => {
    v = nv;
    const i = Math.max(0, options.findIndex((o) => o.value === nv));
    ind.style.transform = `translateX(${i * 100}%)`;
    btns.forEach((b, k) => {
      b.setAttribute("aria-checked", String(k === i));
      b.classList.toggle("is-on", k === i);
    });
  };
  set(value);
  return { el, set, get: () => v };
}

// ---------------------------------------------------------------------------
// Chips
// ---------------------------------------------------------------------------

export function chip(label: string, active: boolean, onClick: () => void, ico?: IconName, cls = ""): HTMLButtonElement {
  const b = h(
    "button",
    { type: "button", class: `lm-chip lm-press lm-noripple ${active ? "is-on" : ""} ${cls}`, "aria-pressed": String(active) },
    ico ? icon(ico) : null,
    h("span", null, label),
  );
  b.addEventListener("click", () => {
    feedback("select");
    onClick();
  });
  return b;
}

export function setChipActive(b: HTMLElement, on: boolean): void {
  b.classList.toggle("is-on", on);
  b.setAttribute("aria-pressed", String(on));
}

// ---------------------------------------------------------------------------
// Stepper (− value +) with press-and-hold repeat
// ---------------------------------------------------------------------------

export interface StepperOpts {
  value: number;
  min: number;
  max: number;
  step: number;
  /** Optional bigger step buttons (e.g. ±10 ms). */
  bigStep?: number;
  format: (v: number) => string;
  onChange: (v: number) => void;
  cls?: string;
  label?: string;
}

export function stepper(o: StepperOpts): Control<number> {
  let v = o.value;
  const val = h("output", { class: "lm-stepper__val" });
  const snap = (x: number): number => {
    const s = Math.round(x / o.step) * o.step;
    return Number(Math.min(o.max, Math.max(o.min, s)).toFixed(4));
  };
  const set = (nv: number): void => {
    v = snap(nv);
    val.textContent = o.format(v);
  };
  const bump = (d: number): void => {
    const nv = snap(v + d);
    if (nv === v) return;
    set(nv);
    o.onChange(v);
  };
  const mk = (ico: IconName, d: number, title: string, text?: string): HTMLButtonElement => {
    const b = h(
      "button",
      { type: "button", class: `lm-stepper__btn lm-press ${text ? "lm-stepper__btn--txt" : ""}`, "aria-label": title, title },
      text ? h("span", null, text) : icon(ico),
    );
    let timer = 0;
    let rep = 0;
    const stop = (): void => {
      clearTimeout(timer);
      clearInterval(rep);
    };
    b.addEventListener("pointerdown", () => {
      feedback("tap");
      bump(d);
      stop();
      timer = window.setTimeout(() => {
        rep = window.setInterval(() => bump(d), 70);
      }, 380);
    });
    b.addEventListener("pointerup", stop);
    b.addEventListener("pointerleave", stop);
    b.addEventListener("pointercancel", stop);
    b.addEventListener("keydown", (e) => {
      if (e.key === "Enter" || e.key === " ") {
        e.preventDefault();
        bump(d);
      }
    });
    return b;
  };
  const kids: Child[] = [];
  if (o.bigStep) kids.push(mk("minus", -o.bigStep, `−${o.bigStep}`, `−${o.bigStep}`));
  kids.push(mk("minus", -o.step, "Diminuir"), val, mk("plus", o.step, "Aumentar"));
  if (o.bigStep) kids.push(mk("plus", o.bigStep, `+${o.bigStep}`, `+${o.bigStep}`));
  const el = h("div", { class: `lm-stepper ${o.cls ?? ""}`, role: "group", "aria-label": o.label ?? null }, kids);
  set(o.value);
  return { el, set, get: () => v };
}

// ---------------------------------------------------------------------------
// Setting row & section helpers
// ---------------------------------------------------------------------------

export function row(label: string, desc: string | null, control: HTMLElement | null, opts: { stack?: boolean; ico?: IconName } = {}): HTMLElement {
  return h(
    "div",
    { class: `lm-row ${opts.stack ? "lm-row--stack" : ""}` },
    h(
      "div",
      { class: "lm-row__text" },
      h("div", { class: "lm-row__label" }, opts.ico ? icon(opts.ico) : null, label),
      desc ? h("div", { class: "lm-row__desc" }, desc) : null,
    ),
    control ? h("div", { class: "lm-row__ctl" }, control) : null,
  );
}
