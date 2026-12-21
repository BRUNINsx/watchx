/** Tiny DOM builder (no framework). */

export type Child = Node | string | number | null | undefined | false | Child[];
type AttrValue = string | number | boolean | null | undefined | ((ev: never) => void);
export type Attrs = Record<string, AttrValue>;

export function h<K extends keyof HTMLElementTagNameMap>(
  tag: K,
  attrs?: Attrs | null,
  ...children: Child[]
): HTMLElementTagNameMap[K] {
  const el = document.createElement(tag);
  if (attrs) {
    for (const k in attrs) {
      const v = attrs[k];
      if (v == null || v === false) continue;
      if (typeof v === "function") {
        el.addEventListener(k.startsWith("on") ? k.slice(2) : k, v as unknown as EventListener);
      } else if (k === "class") el.className = String(v);
      else if (k === "style") el.style.cssText = String(v);
      else if (k === "html") el.innerHTML = String(v);
      else if (v === true) el.setAttribute(k, "");
      else el.setAttribute(k, String(v));
    }
  }
  append(el, children);
  return el;
}

export function append(el: Node, children: Child[]): void {
  for (const c of children) {
    if (c == null || c === false) continue;
    if (Array.isArray(c)) append(el, c);
    else el.appendChild(typeof c === "object" ? c : document.createTextNode(String(c)));
  }
}

/** Set text only when it changed (avoids needless layout/paint). */
export function setText(el: Node, text: string): void {
  if (el.textContent !== text) el.textContent = text;
}

export function clamp(v: number, lo: number, hi: number): number {
  return v < lo ? lo : v > hi ? hi : v;
}

export function wait(ms: number): Promise<void> {
  return new Promise((r) => setTimeout(r, ms));
}

/** Image element that fades in when loaded and falls back to a gradient tile on error. */
export function cover(url: string, cls = "", alt = ""): HTMLElement {
  const wrap = h("span", { class: `lm-cover ${cls}` });
  const img = h("img", { alt, decoding: "async", draggable: "false" });
  img.addEventListener("load", () => wrap.classList.add("is-loaded"), { once: true });
  img.addEventListener("error", () => wrap.classList.add("is-broken"), { once: true });
  img.src = url;
  wrap.appendChild(img);
  return wrap;
}
