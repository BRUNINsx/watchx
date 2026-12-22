#!/usr/bin/env python3
"""NoteX — logo generator. Pure vector paths (no fonts needed at runtime).

Three directions (light + dark each), written to luminote/design/options/:
  A "Hikari"  rounded heavy letters, a comet sweeping over the word into a
              sparkle above the X; the O carries the tap-note dot.
  B "Lanes"   lowercase built from blocks with slot counters; a round tap note
              leads the word; the x kicks below the baseline.
  C "Slur"    high-contrast didone caps; a sparkle in the O and a musical slur
              (tie) drawn under the word.
Letter outlines for A and C start from OFL fonts (M PLUS Rounded 1c, Bodoni
Moda — subsets in tools/brand/fonts, licence: SIL OFL 1.1) and are then
modified; B is drawn by hand on a grid.

Run: python3 tools/brand/make_logo.py
"""
from __future__ import annotations

import math
import os

from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "design")
OPT = os.path.join(OUT, "options")

# Tokens
INK = "#1C1446"  # night ink (light version letters)
ICE = "#F3F6FF"  # ice (dark version letters, light bg)
NIGHT = "#0D0A24"
SAKURA = "#F0245A"
AMBER = "#FFC94D"
TEAL = "#5EE6D8"
LILAC = "#A89BE0"


# ---------------------------------------------------------------- helpers
class Font:
    def __init__(self, path: str):
        self.f = TTFont(path)
        self.gs = self.f.getGlyphSet()
        self.cmap = self.f.getBestCmap()
        self.upm = self.f["head"].unitsPerEm

    def glyph(self, ch: str, x: float, y: float, size: float) -> tuple[str, float]:
        """Path d for `ch` with baseline at y, em = size. Returns (d, advance)."""
        name = self.cmap[ord(ch)]
        s = size / self.upm
        pen = SVGPathPen(self.gs)
        self.gs[name].draw(TransformPen(pen, (s, 0, 0, -s, x, y)))
        return pen.getCommands(), self.f["hmtx"][name][0] * s

    def word(self, text: str, x: float, y: float, size: float, track: float = 0.0, kern: dict | None = None):
        ds, adv, xs = [], x, []
        for i, ch in enumerate(text):
            d, a = self.glyph(ch, adv, y, size)
            ds.append(d)
            xs.append((adv, a))
            adv += a + track * size + (kern or {}).get(text[i : i + 2], 0) * size
        return ds, adv - track * size, xs


def sparkle(cx: float, cy: float, r: float, fill: str, pinch: float = 0.16) -> str:
    k = r * pinch
    return (
        f'<path fill="{fill}" d="M{cx:.1f},{cy-r:.1f} Q{cx+k:.1f},{cy-k:.1f} {cx+r:.1f},{cy:.1f} '
        f"Q{cx+k:.1f},{cy+k:.1f} {cx:.1f},{cy+r:.1f} Q{cx-k:.1f},{cy+k:.1f} {cx-r:.1f},{cy:.1f} "
        f'Q{cx-k:.1f},{cy-k:.1f} {cx:.1f},{cy-r:.1f} Z"/>'
    )


def crescent(p0, c0, c1, p1, w: float, fill: str, taper_start: bool = True) -> str:
    """Filled stroke along a cubic, thickest near the middle/end (w), pointed at the ends."""
    def bez(t):
        u = 1 - t
        return tuple(u**3 * p0[i] + 3 * u * u * t * c0[i] + 3 * u * t * t * c1[i] + t**3 * p1[i] for i in (0, 1))

    n = 64
    pts = [bez(i / n) for i in range(n + 1)]
    top, bot = [], []
    for i, (x, y) in enumerate(pts):
        a = pts[max(i - 1, 0)]
        b = pts[min(i + 1, n)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        L = math.hypot(dx, dy) or 1
        nx, ny = -dy / L, dx / L
        t = i / n
        prof = math.sin(math.pi * t) ** 0.8 if taper_start else math.sin(math.pi * (0.5 + t / 2)) ** 0.6
        hw = w / 2 * prof
        top.append((x + nx * hw, y + ny * hw))
        bot.append((x - nx * hw, y - ny * hw))
    d = "M" + " L".join(f"{x:.1f},{y:.1f}" for x, y in top + bot[::-1]) + " Z"
    return f'<path fill="{fill}" d="{d}"/>'


def doc(vb: tuple[float, float, float, float], body: str, bg: str | None, defs: str = "") -> str:
    x, y, w, h = vb
    rect = f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" fill="{bg}"/>' if bg else ""
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{x:.1f} {y:.1f} {w:.1f} {h:.1f}" '
        f'width="{w:.0f}" height="{h:.0f}" role="img" aria-label="NoteX">'
        f"<defs>{defs}</defs>{rect}{body}</svg>"
    )


# ---------------------------------------------------------------- A · Hikari
def option_a(dark: bool, bg: bool = True, kana: bool = True) -> str:
    f = Font(os.path.join(HERE, "fonts", "MPLUSRounded1c-sub.ttf"))
    ink = ICE if dark else INK
    size = 150
    ds, end, xs = f.word("NoteX", 0, 0, size, track=-0.03)
    letters = "".join(f'<path fill="{ink}" d="{d}"/>' for d in ds)
    ox = xs[1][0] + xs[1][1] / 2
    dot = f'<circle cx="{ox:.1f}" cy="{-0.27*size:.1f}" r="{0.06*size:.1f}" fill="{SAKURA}"/>'
    # comet: rises from behind the N, arcs over the word, ends in a sparkle above the X
    sx, sy = xs[4][0] + xs[4][1] * 0.78, -0.98 * size
    comet = crescent(
        (-0.18 * size, -0.42 * size),
        (0.05 * size, -1.00 * size),
        (end * 0.50, -1.10 * size),
        (sx - 0.10 * size, sy + 0.02 * size),
        0.15 * size,
        "url(#trail)",
    )
    dashes = "".join(
        f'<rect x="{sx - 0.62*size - i*0.2*size:.1f}" y="{sy - 0.17*size:.1f}" width="{(0.11-0.025*i)*size:.1f}" '
        f'height="{0.032*size:.1f}" rx="{0.016*size:.1f}" fill="{AMBER}" opacity="{0.9-0.28*i:.2f}"/>'
        for i in range(3)
    )
    stars = (
        sparkle(sx, sy, 0.15 * size, AMBER)
        + sparkle(sx + 0.21 * size, sy + 0.26 * size, 0.05 * size, AMBER)
        + sparkle(xs[2][0] + xs[2][1] * 0.5, -0.95 * size, 0.045 * size, TEAL if dark else "#2FB8AA")
        + sparkle(-0.30 * size, -0.58 * size, 0.05 * size, LILAC)
    )
    defs = (
        '<linearGradient id="trail" x1="0" y1="0" x2="1" y2="0">'
        f'<stop offset="0" stop-color="{TEAL}" stop-opacity="0"/>'
        f'<stop offset="0.6" stop-color="{TEAL}" stop-opacity="{0.9 if dark else 0.8}"/>'
        f'<stop offset="1" stop-color="{AMBER}"/></linearGradient>'
    )
    sub = ""
    bottom = 0.08 * size
    if kana:
        kd, kend, _ = f.word("ノーテックス", 0, 0, 0.19 * size, track=0.5)
        kx = (end - kend) / 2
        sub = f'<g transform="translate({kx:.1f},{0.36*size:.1f})" fill="{LILAC if dark else "#7B6CC4"}">' + "".join(
            f'<path d="{d}"/>' for d in kd
        ) + "</g>"
        bottom = 0.42 * size
    pad = 0.3 * size
    top = -1.2 * size
    vb = (-0.45 * size - pad, top - pad, end + 0.45 * size + 2 * pad + 0.1 * size, bottom - top + 2 * pad)
    return doc(vb, comet + letters + dot + dashes + stars + sub, (NIGHT if dark else ICE) if bg else None, defs)


# ---------------------------------------------------------------- B · Lanes
def option_b(dark: bool, bg: bool = True) -> str:
    """Hand-drawn blocks on a 100-unit x-height grid, stroke 30."""
    s = 30
    g = 16
    shapes = []
    x = 0
    shapes.append(("c", x + 22, 64, 22))  # leading tap note
    x += 44 + g + 8
    shapes.append(("p", f"M{x},100 V0 H{x+76} V100 H{x+76-s} V{s} H{x+s} V100 Z"))  # n
    x += 76 + g
    shapes.append(("p", f"M{x},0 H{x+80} V100 H{x} Z M{x+s},40 V60 H{x+80-s} V40 Z"))  # o
    x += 80 + g
    shapes.append(("p", f"M{x+10},-46 H{x+10+s} V0 H{x+66} V{s} H{x+10+s} V100 H{x+10} V{s} H{x-6} V0 H{x+10} Z"))  # t
    x += 66 + g
    shapes.append(("p", f"M{x},0 H{x+80} V62 H{x+s} V72 H{x+80} V100 H{x} Z M{x+s},30 V40 H{x+80-s} V30 Z"))  # e
    x += 80 + g
    a = f"M{x},0 H{x+s+4} L{x+88},100 H{x+88-s-4} Z"
    b = f"M{x+88-s-4},0 H{x+88} L{x+s+4-20},128 H{x-20} Z"
    shapes.append(("p", a))
    shapes.append(("p", b))  # x
    x += 88
    fg = ICE if dark else SAKURA
    note = AMBER if dark else INK
    body = []
    for sh in shapes:
        if sh[0] == "c":
            body.append(f'<circle cx="{sh[1]}" cy="{sh[2]}" r="{sh[3]}" fill="{note}"/>')
        else:
            body.append(f'<path fill="{fg}" d="{sh[1]}" fill-rule="evenodd"/>')
    pad = 60
    vb = (-pad, -46 - pad, x + 2 * pad, 128 + 46 + 2 * pad)
    return doc(vb, "".join(body), (SAKURA if dark else ICE) if bg else None)


# ---------------------------------------------------------------- C · Slur
def option_c(dark: bool, bg: bool = True) -> str:
    f = Font(os.path.join(HERE, "fonts", "BodoniModa-sub.ttf"))
    ink = ICE if dark else INK
    size = 160
    ds, end, xs = f.word("NOTEX", 0, 0, size, track=-0.015)
    letters = "".join(f'<path fill="{ink}" d="{d}"/>' for d in ds)
    ox = xs[1][0] + xs[1][1] / 2
    cap = 0.70 * size
    star = sparkle(ox, -cap / 2, 0.16 * size, SAKURA, pinch=0.1)
    y0 = 0.14 * size
    slur = crescent((0.06 * size, y0), (end * 0.28, y0 + 0.30 * size), (end * 0.72, y0 + 0.30 * size), (end - 0.06 * size, y0), 0.055 * size, ink)
    hx = end - 0.06 * size
    head = (
        f'<ellipse cx="{hx:.1f}" cy="{y0:.1f}" rx="{0.05*size:.1f}" ry="{0.034*size:.1f}" '
        f'transform="rotate(-22 {hx:.1f} {y0:.1f})" fill="{SAKURA}"/>'
    )
    pad = 0.3 * size
    top = -cap - 0.02 * size
    bottom = y0 + 0.32 * size
    vb = (-pad, top - pad, end + 2 * pad, bottom - top + 2 * pad)
    return doc(vb, letters + star + slur + head, (NIGHT if dark else ICE) if bg else None)


OPTIONS = {"a": option_a, "b": option_b, "c": option_c}


# ---------------------------------------------------------------- icon (from A)
def _x_mark(cx: float, cy: float, size: float, ink: str, mono: bool = False) -> tuple[str, list[str]]:
    """Rounded X glyph centred at (cx, cy) + comet into a sparkle. Returns (svg, mono path list)."""
    f = Font(os.path.join(HERE, "fonts", "MPLUSRounded1c-sub.ttf"))
    _, adv = f.glyph("X", 0, 0, size)
    cap = 0.73 * size
    xd, _ = f.glyph("X", cx - adv / 2, cy + cap / 2, size)
    sx, sy = cx + 0.42 * size, cy - 0.47 * size
    comet = crescent((cx - 0.62 * size, cy + 0.30 * size), (cx - 0.60 * size, cy - 0.30 * size),
                     (cx - 0.10 * size, sy - 0.04 * size), (sx - 0.06 * size, sy + 0.01 * size), 0.13 * size, "url(#trail)")
    star = sparkle(sx, sy, 0.17 * size, AMBER)
    small = sparkle(sx + 0.17 * size, sy + 0.24 * size, 0.055 * size, AMBER)
    dot = f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="{0.075*size:.1f}" fill="{SAKURA}"/>'
    svg = comet + f'<path fill="{ink}" d="{xd}"/>' + dot + star + small
    import re
    mono_paths = [xd] + [re.search(r'd="([^"]+)"', star).group(1)]
    return svg, mono_paths


TRAIL = (
    '<linearGradient id="trail" x1="0" y1="1" x2="1" y2="0">'
    f'<stop offset="0" stop-color="{TEAL}" stop-opacity="0"/><stop offset="0.6" stop-color="{TEAL}" stop-opacity="0.9"/>'
    f'<stop offset="1" stop-color="{AMBER}"/></linearGradient>'
)
BGMARK = (
    '<radialGradient id="bgm" cx="0.5" cy="0.15" r="1"><stop offset="0" stop-color="#2B1F66"/>'
    f'<stop offset="1" stop-color="{NIGHT}"/></radialGradient>'
)


def mark(bg: bool = True) -> str:
    body, _ = _x_mark(120, 128, 150, ICE)
    rect = '<rect width="240" height="240" rx="54" fill="url(#bgm)"/>' if bg else ""
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 240 240" width="240" height="240" role="img" aria-label="NoteX"><defs>{TRAIL}{BGMARK}</defs>{rect}{body}</svg>'


def icon_foreground() -> str:
    body, _ = _x_mark(54, 57, 58, ICE)  # inside the 66 dp safe circle
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 108 108" width="108" height="108"><defs>{TRAIL}</defs>{body}</svg>'


def icon_monochrome() -> str:
    _, paths = _x_mark(54, 57, 58, "#FFFFFF")
    return (
        '<?xml version="1.0" encoding="utf-8"?>\n<!-- Generated by tools/brand/make_logo.py (NoteX mark, monochrome layer). -->\n'
        '<vector xmlns:android="http://schemas.android.com/apk/res/android" android:width="108dp" android:height="108dp" '
        'android:viewportWidth="108" android:viewportHeight="108">\n'
        + "".join(f'  <path android:fillColor="#FFFFFFFF" android:pathData="{d}"/>\n' for d in paths)
        + "</vector>\n"
    )


def write(path: str, text: str) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as fh:
        fh.write(text)


def main() -> None:
    os.makedirs(OPT, exist_ok=True)
    for name, fn in OPTIONS.items():
        for mode in ("dark", "light"):
            with open(os.path.join(OPT, f"option-{name}-{mode}.svg"), "w") as fh:
                fh.write(fn(mode == "dark"))
    # Chosen direction: A · Hikari
    write(os.path.join(OUT, "logo-dark.svg"), option_a(True, bg=False))
    write(os.path.join(OUT, "logo-light.svg"), option_a(False, bg=False))
    write(os.path.join(OUT, "logo-mark.svg"), mark())
    write(os.path.join(OUT, "icons", "notex-foreground.svg"), icon_foreground())
    ui = os.path.join(ROOT, "game", "src", "ui", "assets")
    write(os.path.join(ui, "logo.svg"), option_a(True, bg=False, kana=True))
    write(os.path.join(ui, "logo-word.svg"), option_a(True, bg=False, kana=False))
    write(os.path.join(ROOT, "android", "app", "src", "main", "res", "drawable", "ic_launcher_monochrome.xml"), icon_monochrome())
    print("ok:", OUT)


if __name__ == "__main__":
    main()
