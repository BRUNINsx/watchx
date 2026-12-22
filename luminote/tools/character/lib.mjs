// Tiny vector toolkit for the idol art: smooth paths from point lists
// (Catmull-Rom -> cubic Bezier), tapered "brush" strokes as filled crescents,
// and number formatting that keeps the SVG small.

export const f = (n) => {
  const r = Math.round(n * 10) / 10;
  if (Object.is(r, -0) || r === 0) return "0";
  return String(r).replace(/^(-?)0\./, "$1.");
};
/** join numbers compactly: "1 -2 .5" -> "1-2 .5" */
export const nums = (arr) => {
  let s = "";
  for (const v of arr) {
    const t = f(v);
    if (s && !(t[0] === "-" || (t[0] === "." && /\.\d*$/.test(s.slice(s.lastIndexOf(" ") + 1)) ))) s += " ";
    s += t;
  }
  return s;
};

/** pts: [[x,y], [x,y,1 (corner)], ...] -> array of cubic segments {p0,c0,c1,p1}. */
export function segs(pts, closed = false, tension = 1) {
  const n = pts.length;
  const P = (i) => {
    if (closed) return pts[((i % n) + n) % n];
    return pts[Math.max(0, Math.min(n - 1, i))];
  };
  const out = [];
  const last = closed ? n : n - 1;
  for (let i = 0; i < last; i++) {
    const p0 = P(i), p1 = P(i + 1);
    const pm = P(i - 1), p2 = P(i + 2);
    const k = tension / 6;
    let c0 = [p0[0] + (p1[0] - pm[0]) * k, p0[1] + (p1[1] - pm[1]) * k];
    let c1 = [p1[0] - (p2[0] - p0[0]) * k, p1[1] - (p2[1] - p0[1]) * k];
    if (p0[2]) c0 = [p0[0] + (p1[0] - p0[0]) * 0.3, p0[1] + (p1[1] - p0[1]) * 0.3];
    if (p1[2]) c1 = [p1[0] + (p0[0] - p1[0]) * 0.3, p1[1] + (p0[1] - p1[1]) * 0.3];
    if (!closed && i === 0 && !p0[2]) c0 = [p0[0] + (c1[0] - p0[0]) * 0.5, p0[1] + (c1[1] - p0[1]) * 0.5];
    if (!closed && i === last - 1 && !p1[2]) c1 = [p1[0] + (c0[0] - p1[0]) * 0.5, p1[1] + (c0[1] - p1[1]) * 0.5];
    out.push({ p0: [p0[0], p0[1]], c0, c1, p1: [p1[0], p1[1]] });
  }
  return out;
}

export function d(sg, closed = true) {
  if (!sg.length) return "";
  const R = (v) => Math.round(v * 10) / 10;
  let cx = R(sg[0].p0[0]), cy = R(sg[0].p0[1]);
  const parts = [];
  for (const g of sg) {
    const a = [R(g.c0[0]), R(g.c0[1]), R(g.c1[0]), R(g.c1[1]), R(g.p1[0]), R(g.p1[1])];
    parts.push(a[0] - cx, a[1] - cy, a[2] - cx, a[3] - cy, a[4] - cx, a[5] - cy);
    cx = a[4]; cy = a[5];
  }
  return `M${nums([R(sg[0].p0[0]), R(sg[0].p0[1])])}c${nums(parts)}${closed ? "z" : ""}`;
}

const norm = (x, y) => {
  const l = Math.hypot(x, y) || 1;
  return [-y / l, x / l];
};

function bez(g, t) {
  const u = 1 - t;
  return [0, 1].map((i) => u * u * u * g.p0[i] + 3 * u * u * t * g.c0[i] + 3 * u * t * t * g.c1[i] + t * t * t * g.p1[i]);
}
function tan(g, t) {
  const u = 1 - t;
  return [0, 1].map(
    (i) => 3 * u * u * (g.c0[i] - g.p0[i]) + 6 * u * t * (g.c1[i] - g.c0[i]) + 3 * t * t * (g.p1[i] - g.c1[i]),
  );
}

/**
 * Tapered stroke around a smooth path. w = max width; a/b = fraction of the
 * length over which the start/end taper (0 = blunt). min = width at the tips.
 * Sampled & re-fitted as a polygon of quadratic-ish points for robust offsets.
 */
export function inkD(pts, w, o = {}) {
  const { a = 0.35, b = 0.35, min = 0.08, tension = 1, steps = 6, closed = false, pow = 0.8 } = o;
  const sg = segs(pts, closed, tension);
  const samples = [];
  for (let si = 0; si < sg.length; si++) {
    const g = sg[si];
    const len = Math.hypot(g.c0[0] - g.p0[0], g.c0[1] - g.p0[1]) + Math.hypot(g.c1[0] - g.c0[0], g.c1[1] - g.c0[1]) + Math.hypot(g.p1[0] - g.c1[0], g.p1[1] - g.c1[1]);
    const st = Math.max(2, Math.min(steps * 2, Math.round(len / 9)));
    for (let k = 0; k < st; k++) {
      const t = k / st;
      samples.push({ p: bez(sg[si], t), t: tan(sg[si], t) });
    }
  }
  const lastSeg = sg[sg.length - 1];
  samples.push({ p: bez(lastSeg, 1), t: tan(lastSeg, 1) });
  // arc length
  let L = 0;
  const acc = [0];
  for (let i = 1; i < samples.length; i++) {
    L += Math.hypot(samples[i].p[0] - samples[i - 1].p[0], samples[i].p[1] - samples[i - 1].p[1]);
    acc.push(L);
  }
  const width = (u) => {
    let k = 1;
    if (a > 0 && u < a) k = Math.pow(u / a, pow);
    if (b > 0 && u > 1 - b) k = Math.min(k, Math.pow((1 - u) / b, pow));
    return w * (min + (1 - min) * k);
  };
  const left = [], right = [];
  for (let i = 0; i < samples.length; i++) {
    const s = samples[i];
    const nn = norm(s.t[0], s.t[1]);
    const hw = width(L ? acc[i] / L : 0) / 2;
    left.push([s.p[0] + nn[0] * hw, s.p[1] + nn[1] * hw]);
    right.push([s.p[0] - nn[0] * hw, s.p[1] - nn[1] * hw]);
  }
  const poly = [...left, ...right.reverse()];
  return polyD(poly, true);
}

/** Smooth closed path through polygon points using quadratic midpoints (compact). */
export function polyD(poly, closed = true) {
  const n = poly.length;
  if (n < 3) return "";
  const mid = (a, b) => [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2];
  const R = (v) => Math.round(v * 10) / 10;
  let m0 = mid(poly[n - 1], poly[0]);
  let cx = R(m0[0]), cy = R(m0[1]);
  let s = `M${nums([cx, cy])}q`;
  const parts = [];
  for (let i = 0; i < n; i++) {
    const p = poly[i], m = mid(p, poly[(i + 1) % n]);
    const px = R(p[0]), py = R(p[1]), mx = R(m[0]), my = R(m[1]);
    parts.push(px - cx, py - cy, mx - cx, my - cy);
    cx = mx; cy = my;
  }
  return s + nums(parts) + (closed ? "z" : "");
}

/** Simple ellipse path. */
export function ellD(cx, cy, rx, ry, rot = 0) {
  const pts = [];
  const N = 12;
  const c = Math.cos((rot * Math.PI) / 180), s = Math.sin((rot * Math.PI) / 180);
  for (let i = 0; i < N; i++) {
    const t = (i / N) * Math.PI * 2;
    const x = Math.cos(t) * rx, y = Math.sin(t) * ry;
    pts.push([cx + x * c - y * s, cy + x * s + y * c]);
  }
  return d(segs(pts, true));
}

/** 4-point star (sparkle) like the NoteX logo. */
export function starD(cx, cy, r, pinch = 0.2, rot = 0) {
  const k = r * pinch;
  const R = (x, y) => {
    const c = Math.cos((rot * Math.PI) / 180), s = Math.sin((rot * Math.PI) / 180);
    return [cx + x * c - y * s, cy + x * s + y * c];
  };
  const P = [R(0, -r), R(k, -k), R(r, 0), R(k, k), R(0, r), R(-k, k), R(-r, 0), R(-k, -k)];
  let s = `M${f(P[0][0])} ${f(P[0][1])}`;
  for (let i = 0; i < 8; i += 2) {
    const c = P[i + 1], e = P[(i + 2) % 8];
    s += `Q${f(c[0])} ${f(c[1])} ${f(e[0])} ${f(e[1])}`;
  }
  return s + "Z";
}
