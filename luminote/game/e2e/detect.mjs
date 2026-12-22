/**
 * In-page layout detector (runs inside the browser via page.evaluate(detectLayout, opts)).
 *
 * Reports, for the visible part of `opts.scope` (default: the active screen + open modals):
 *  - truncated : text that overflows its own box (ellipsis/clip); `vis` = visible fraction
 *  - clipped   : text/control cut by an ancestor with overflow != visible that cannot scroll to it
 *  - offscreen : text/control partially outside the viewport (and not inside a scroller)
 *  - overlap   : two unrelated text runs / controls whose boxes intersect (topmost-at-point check)
 *  - target    : interactive element smaller than 44×44 CSS px (min side reported)
 *
 * Must be self-contained (serialised by Playwright).
 */
export function detectLayout(opts = {}) {
  const vw = innerWidth;
  const vh = innerHeight;
  const MIN_TARGET = opts.minTarget ?? 44;
  const issues = [];
  const scopeSel = opts.scope ?? null;
  let roots;
  if (scopeSel) roots = [...document.querySelectorAll(scopeSel)];
  else {
    const modal = [...document.querySelectorAll("#overlay .lm-modal")].filter((m) => m.getBoundingClientRect().width > 0);
    roots = modal.length ? modal : [...document.querySelectorAll("#screens > *")];
  }
  const ignoreSel = [
    "[data-lm-ignore]",
    ".lm-particles",
    "canvas",
    "svg *",
    ...(opts.ignore ?? []),
  ].join(",");

  const csCache = new Map();
  const cs = (e) => {
    let c = csCache.get(e);
    if (!c) {
      c = getComputedStyle(e);
      csCache.set(e, c);
    }
    return c;
  };
  const opacityOf = (el) => {
    let o = 1;
    for (let e = el; e && e !== document.documentElement; e = e.parentElement) {
      const c = cs(e);
      if (c.display === "none" || c.visibility === "hidden") return 0;
      o *= parseFloat(c.opacity || "1");
      if (o < 0.08) return 0;
    }
    return o;
  };
  const inter = (a, b) => ({ l: Math.max(a.l, b.l), t: Math.max(a.t, b.t), r: Math.min(a.r, b.r), b: Math.min(a.b, b.b) });
  const area = (a) => Math.max(0, a.r - a.l) * Math.max(0, a.b - a.t);
  const R = (r) => ({ l: r.left, t: r.top, r: r.right, b: r.bottom });
  const isScroller = (c, axis) => {
    const v = axis === "x" ? c.overflowX : c.overflowY;
    return v === "auto" || v === "scroll";
  };
  /** visible clip of an element's ancestors; also tells whether a non-scrolling ancestor clips it. */
  const clipInfo = (el) => {
    let clip = { l: 0, t: 0, r: vw, b: vh };
    let hardClip = { l: -1e9, t: -1e9, r: 1e9, b: 1e9 };
    let inScroller = false;
    let freeX = false; // passed an ancestor that scrolls along x: outer clips on x no longer hide content
    let freeY = false;
    for (let e = el.parentElement; e && e !== document.body && e !== document.documentElement; e = e.parentElement) {
      const c = cs(e);
      if (c.position === "fixed") {
        // fixed ancestors are clipped by the viewport only (already in `clip`)
      }
      if (c.overflowX === "visible" && c.overflowY === "visible") continue;
      const b = e.getBoundingClientRect();
      const box = { l: b.left + e.clientLeft, t: b.top + e.clientTop, r: b.left + e.clientLeft + e.clientWidth, b: b.top + e.clientTop + e.clientHeight };
      clip = inter(clip, box);
      const sx = isScroller(c, "x") && e.scrollWidth > e.clientWidth + 1;
      const sy = isScroller(c, "y") && e.scrollHeight > e.clientHeight + 1;
      if (isScroller(c, "x") || isScroller(c, "y")) inScroller = true;
      // a hard clip along an axis that the ancestor cannot scroll
      const fx = sx || freeX;
      const fy = sy || freeY;
      hardClip = inter(hardClip, { l: fx ? -1e9 : box.l, r: fx ? 1e9 : box.r, t: fy ? -1e9 : box.t, b: fy ? 1e9 : box.b });
      if (sx) freeX = true;
      if (sy) freeY = true;
    }
    return { clip, hardClip, inScroller };
  };
  const label = (el) => {
    const cls = typeof el.className === "string" ? el.className.split(/\s+/).filter((c) => c && !c.startsWith("is-") && c !== "lm-press" && c !== "lm-noripple").slice(0, 2).join(".") : "";
    const txt = (el.getAttribute("aria-label") || el.textContent || "").replace(/\s+/g, " ").trim().slice(0, 40);
    return `${el.tagName.toLowerCase()}${cls ? "." + cls : ""}${txt ? ` "${txt}"` : ""}`;
  };
  const isInteractive = (el) =>
    el.matches("button, a[href], input:not([type=hidden]), select, textarea, [role=button], [role=tab], [role=switch], [role=slider], [role=checkbox], [role=radio], [tabindex]:not([tabindex='-1'])") &&
    !el.disabled;
  const ownTextRect = (el) => {
    let box = null;
    for (const n of el.childNodes) {
      if (n.nodeType !== 3 || !n.textContent.trim()) continue;
      const rg = document.createRange();
      rg.selectNodeContents(n);
      for (const r of rg.getClientRects()) {
        if (r.width < 0.5 || r.height < 0.5) continue;
        box = box ? { l: Math.min(box.l, r.left), t: Math.min(box.t, r.top), r: Math.max(box.r, r.right), b: Math.max(box.b, r.bottom) } : R(r);
      }
    }
    return box;
  };

  const items = [];
  const seen = new Set();
  for (const root of roots) {
    const all = [root, ...root.querySelectorAll("*")];
    for (const el of all) {
      if (seen.has(el)) continue;
      seen.add(el);
      if (el.closest(ignoreSel)) continue;
      const br = el.getBoundingClientRect();
      if (br.width < 1 || br.height < 1) continue;
      const interactive = isInteractive(el);
      const textBox = ownTextRect(el);
      if (!interactive && !textBox) continue;
      const op = opacityOf(el);
      if (op === 0) continue;
      if (el.closest("[aria-hidden=true]") && !interactive && cs(el).pointerEvents === "none" && op < 0.35) continue; // faint decoration
      const { clip, hardClip, inScroller } = clipInfo(el);
      // text cut by its own overflow (ellipsis) only occupies the element's box
      const ownClip = cs(el).overflowX !== "visible" || cs(el).overflowY !== "visible";
      const box = interactive ? R(br) : ownClip ? inter(textBox, R(br)) : textBox;
      const visBox = inter(box, clip);
      const visible = area(visBox) > 0;
      items.push({ el, interactive, textBox, box, visBox, visible, clip, hardClip, inScroller, op });
    }
  }

  for (const it of items) {
    const el = it.el;
    const c = cs(el);
    // 1) own text overflowing its box
    if (it.textBox && it.visible) {
      const ow = el.scrollWidth - el.clientWidth;
      const oh = el.scrollHeight - el.clientHeight;
      const clipsX = c.overflowX !== "visible" || c.textOverflow === "ellipsis";
      const clipsY = c.overflowY !== "visible" || (c.webkitLineClamp && c.webkitLineClamp !== "none");
      if (el.clientWidth > 0 && clipsX && ow > 1 && !isScroller(c, "x")) {
        issues.push({ type: "truncated", el: label(el), full: el.textContent.trim().slice(0, 60), vis: +(el.clientWidth / el.scrollWidth).toFixed(2), px: [el.clientWidth, el.scrollWidth] });
      } else if (el.clientHeight > 0 && clipsY && oh > 2 && !isScroller(c, "y")) {
        issues.push({ type: "truncated", el: label(el), full: el.textContent.trim().slice(0, 60), vis: +(el.clientHeight / el.scrollHeight).toFixed(2), axis: "y", px: [el.clientHeight, el.scrollHeight] });
      }
    }
    // 1b) input placeholder / value wider than the field
    if ((el.tagName === "INPUT" || el.tagName === "TEXTAREA") && it.visible) {
      const txt = el.value || el.placeholder || "";
      if (txt) {
        const cv = (detectLayout._cv ??= document.createElement("canvas")).getContext("2d");
        cv.font = `${c.fontWeight} ${c.fontSize} ${c.fontFamily}`;
        const need = cv.measureText(txt).width;
        const avail = el.clientWidth - parseFloat(c.paddingLeft) - parseFloat(c.paddingRight);
        // a typed/prefilled value scrolls inside the field: only flag when most of it is hidden
        if (need > avail + 1 && (!el.value || avail / need < 0.6)) issues.push({ type: "truncated", el: label(el), full: txt, vis: +(avail / need).toFixed(2), px: [Math.round(avail), Math.round(need)] });
      }
    }
    // 2) clipped by a non-scrolling ancestor
    const hb = inter(it.box, it.hardClip);
    const full = area(it.box);
    if (full > 4) {
      const frac = area(hb) / full;
      if (frac < 0.97) issues.push({ type: "clipped", el: label(el), vis: +frac.toFixed(2), box: [it.box.l, it.box.t, it.box.r, it.box.b].map(Math.round) });
    }
    // 3) outside the viewport (not reachable by scrolling)
    if (!it.inScroller) {
      const vb = inter(it.box, { l: 0, t: 0, r: vw, b: vh });
      const frac = full > 0 ? area(vb) / full : 1;
      if (frac < 0.97) issues.push({ type: "offscreen", el: label(el), vis: +frac.toFixed(2), box: [it.box.l, it.box.t, it.box.r, it.box.b].map(Math.round) });
    }
    // 4) touch target size (only visible ones)
    if (it.interactive && it.visible && opts.targets !== false) {
      const br = el.getBoundingClientRect();
      // partly scrolled out of its scroller: the user scrolls it into view first — not measurable here
      const cl = it.clip;
      const scrolledOut = it.inScroller && (br.top < cl.t - 0.5 || br.bottom > cl.b + 0.5 || br.left < cl.l - 0.5 || br.right > cl.r + 0.5);
      if (!scrolledOut && Math.min(br.width, br.height) < MIN_TARGET - 0.5) {
        // the hit area can be larger than the box (::after hit extenders) or smaller (clipped):
        // probe the real hit-test around the centre
        const cx = (br.left + br.right) / 2;
        const cy = (br.top + br.bottom) / 2;
        const hits = (x, y) => {
          if (x < 0 || y < 0 || x >= vw || y >= vh) return false;
          const t = document.elementFromPoint(x, y);
          return !!t && (t === el || el.contains(t));
        };
        const half = (MIN_TARGET - 1) / 2;
        const extent = (dx, dy) => {
          let e = 0;
          for (let k = 1; k <= half; k += 1) {
            if (!hits(cx + dx * k, cy + dy * k)) break;
            e = k;
          }
          return e;
        };
        if (hits(cx, cy)) {
          const w = extent(-1, 0) + extent(1, 0) + 1;
          const hh = extent(0, -1) + extent(0, 1) + 1;
          if (Math.min(w, hh) < MIN_TARGET - 1.5) issues.push({ type: "target", el: label(el), size: [Math.round(br.width), Math.round(br.height)], hit: [w, hh] });
        } else issues.push({ type: "target", el: label(el), size: [Math.round(br.width), Math.round(br.height)], hit: "covered" });
      }
    }
  }

  // 5) overlaps between unrelated items (visible parts), confirmed by hit-testing
  const vis = items.filter((i) => i.visible && i.op > 0.3);
  const topAt = (x, y) => document.elementsFromPoint(x, y);
  for (let i = 0; i < vis.length; i++) {
    for (let j = i + 1; j < vis.length; j++) {
      const a = vis[i];
      const b = vis[j];
      if (a.el.contains(b.el) || b.el.contains(a.el)) continue;
      // text inside an interactive vs the interactive itself handled by contains; compare boxes
      // text line boxes include the font's ascent/descent: shrink them a bit vertically
      const tight = (t) => {
        const d = (t.b - t.t) * 0.14;
        return { l: t.l, r: t.r, t: t.t + d, b: t.b - d };
      };
      const ab = a.interactive ? a.visBox : inter(tight(a.box), a.clip);
      const bb = b.interactive ? b.visBox : inter(tight(b.box), b.clip);
      const ov = inter(ab, bb);
      const w = ov.r - ov.l;
      const hgt = ov.b - ov.t;
      if (w <= 2 || hgt <= 2) continue;
      // both controls overlapping is only a problem when the area is meaningful
      if (a.interactive && b.interactive && w * hgt < 30) continue;
      // hit-test the centre: if neither element (nor descendants) is in the stack there, it is covered by something else
      const stack = topAt((ov.l + ov.r) / 2, (ov.t + ov.b) / 2);
      const inStack = (x) => stack.some((s) => x.contains(s) || s.contains(x));
      if (stack.length && !inStack(a.el) && !inStack(b.el)) {
        // elementsFromPoint skips pointer-events:none; only skip if something opaque covers both
        const top = stack[0];
        if (top && top.closest(".lm-modal, .lm-pause, .lm-layer") && !a.el.closest(".lm-modal, .lm-pause, .lm-layer")) continue;
      }
      issues.push({ type: "overlap", a: label(a.el), b: label(b.el), px: [Math.round(w), Math.round(hgt)] });
    }
  }
  return issues;
}

/** Checks that only one screen is mounted and nothing stale remains in #overlay. */
export function detectStaleDom() {
  const screens = [...document.querySelectorAll("#screens > *")];
  const overlays = [...document.querySelectorAll("#overlay .lm-modal")].filter((m) => m.getBoundingClientRect().width > 0);
  const tl = document.querySelector("#overlay [class*=transition], #overlay .lm-tl");
  return {
    screens: screens.length,
    screenIds: screens.map((s) => s.className),
    openModals: overlays.length,
    transitioning: !!document.querySelector("#screens[data-transitioning]"),
    transitionVisible: tl ? getComputedStyle(tl).opacity !== "0" && getComputedStyle(tl).visibility !== "hidden" && tl.getBoundingClientRect().width > 0 : false,
  };
}
