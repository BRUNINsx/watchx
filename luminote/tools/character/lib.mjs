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
 * Tapered stroke around a smooth path, as two offset cubic chains (compact).
 * w = max width; a/b = fraction of the length over which the start/end taper
 * (0 = blunt); min = width factor at the tips.
 */
export function inkD(pts, w, o = {}) {
  const { a = 0.35, b = 0.35, min = 0.08, tension = 1, pow = 0.8 } = o;
  const sg = segs(pts, false, tension);
  const lens = sg.map((g) => {
    let l = 0, prev = g.p0;
    for (let k = 1; k <= 8; k++) {
      const q = bez(g, k / 8);
      l += Math.hypot(q[0] - prev[0], q[1] - prev[1]);
      prev = q;
    }
    return l;
  });
  const L = lens.reduce((x, y) => x + y, 0) || 1;
  const width = (u) => {
    let k = 1;
    if (a > 0 && u < a) k = Math.pow(Math.max(0, u) / a, pow);
    if (b > 0 && u > 1 - b) k = Math.min(k, Math.pow(Math.max(0, 1 - u) / b, pow));
    return (w * (min + (1 - min) * k)) / 2;
  };
  const nrm = (g, t) => {
    let tg = tan(g, t);
    if (Math.hypot(tg[0], tg[1]) < 1e-6) tg = [g.p1[0] - g.p0[0], g.p1[1] - g.p0[1]];
    return norm(tg[0], tg[1]);
  };
  const L1 = [], R1 = [];
  let u0 = 0;
  sg.forEach((g, i) => {
    const du = lens[i] / L;
    const n0 = nrm(g, 0), n1 = nrm(g, 1);
    const ws = [width(u0), width(u0 + du / 3), width(u0 + (2 * du) / 3), width(u0 + du)];
    // control points bulge a bit so the middle of the segment reaches its width
    const off = (p, n, h, sgn) => [p[0] + n[0] * h * sgn, p[1] + n[1] * h * sgn];
    for (const [arr, sgn] of [[L1, 1], [R1, -1]]) {
      arr.push({
        p0: off(g.p0, n0, ws[0], sgn),
        c0: off(g.c0, n0, ws[1], sgn),
        c1: off(g.c1, n1, ws[2], sgn),
        p1: off(g.p1, n1, ws[3], sgn),
      });
    }
    u0 += du;
  });
  const rev = R1.reverse().map((g) => ({ p0: g.p1, c0: g.c1, c1: g.c0, p1: g.p0 }));
  const all = [...L1, { p0: L1[L1.length - 1].p1, c0: L1[L1.length - 1].p1, c1: rev[0].p0, p1: rev[0].p0 }, ...rev];
  return d(all, true);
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
