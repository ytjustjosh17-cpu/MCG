#!/usr/bin/env python3
"""Round 3 production files for B (split sun).
python3 make.py -> final/<dir>/*.svg ; raster.py renders PNGs, the .ico and the sheet."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build import *  # noqa

OUT = os.path.join(HERE, "final")
DIRS = {"B_split_s": "split"}
FNS = {"corner": corner, "split": split}
T = "Sol"


def bounds_of(parts):
    u = Shape()
    for v in parts.values():
        u = u | v
    return u.bounds()


def scaled(parts, s, cx_to, cy_to):
    x0, y0, x1, y1 = bounds_of(parts)
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    return {k: v.translate(-cx, -cy).scale(s).translate(cx_to, cy_to) for k, v in parts.items()}


def place(parts, box, pad=0.0):
    x0, y0, x1, y1 = bounds_of(parts)
    x, y, w, h = box
    s = min((w - 2 * pad) / (x1 - x0), (h - 2 * pad) / (y1 - y0))
    return scaled(parts, s, x + w / 2, y + h / 2)


def paint(parts, ink, accent, mono=None, bar=True):
    """bar=False on light grounds: pale bar is ~1.2:1 there, so leave the gap open."""
    out = []
    if "ink" in parts:
        out.append((parts["ink"], mono or ink))
    if "light" in parts and not mono and bar:
        out.append((parts["light"], TEXT))   # one pale horizon in every colour version
    if "accent" in parts:
        out.append((parts["accent"], mono or accent))
    return out


def tile(n, r_share=0.18):
    return rect(0, 0, n, n, r=n * r_share, smooth=True)


# adaptive foreground: max radius of the mark from its bbox centre, in mark units
R_MAX = {"corner": math.hypot(80, 84), "split": SPLIT_R + math.hypot(SPLIT_DX, SPLIT_GAP / 2)}
FG_R = {"corner": 129.5, "split": 110.0}   # px at 432; safe circle is r 132


def write_all(dname, key):
    fn = FNS[key]
    d = os.path.join(OUT, dname)
    os.makedirs(d, exist_ok=True)
    m = fn()   # literal 240 grid, no rescale (centres 88/152, bar 14..226)
    write_svg(f"{d}/symbol-on-dark.svg", paint(m, TEXT, RED), (0, 0, 240, 240), T)
    write_svg(f"{d}/symbol-on-light.svg", paint(m, BG, RED, bar=False), (0, 0, 240, 240), T)
    write_svg(f"{d}/symbol-black.svg", paint(m, BG, RED, mono=BG), (0, 0, 240, 240), T)
    write_svg(f"{d}/symbol-white.svg", paint(m, BG, RED, mono=TEXT), (0, 0, 240, 240), T)
    # lockup: symbol HEIGHT ~1.1 cap+overshoot (136), gap 40
    wm, ww = letters(0, 0, CAP, STEM)
    x0, y0, x1, y1 = bounds_of(fn())
    sh = 136.0
    s = sh / (y1 - y0)
    sw = (x1 - x0) * s
    sym = scaled(fn(), s, sw / 2, CAP / 2)
    gap = 40.0
    wm = wm.translate(sw + gap, 0)
    pad = 24
    vb = (-pad, round(-(sh - CAP) / 2 - pad), round(sw + gap + ww + 2 * pad), round(sh + 2 * pad))
    write_svg(f"{d}/lockup-on-dark.svg", paint(sym, TEXT, RED) + [(wm, TEXT)], vb, T)
    write_svg(f"{d}/lockup-on-light.svg", paint(sym, BG, RED, bar=False) + [(wm, BG)], vb, T)
    write_svg(f"{d}/wordmark.svg", [(letters(0, 0, CAP, STEM)[0], BG)], (-12, -12, round(ww) + 24, CAP + 24), T)
    # store icon 512
    S = 512
    ic = place(fn(), (S * 0.21, S * 0.21, S * 0.58, S * 0.58))
    write_svg(f"{d}/icon-512.svg", [(rect(0, 0, S, S), SKY)] + paint(ic, TEXT, RED), (0, 0, S, S), T)
    # Android adaptive 432: centred on (216,216), farthest point at FG_R
    A = 432
    fg = scaled(fn(), FG_R[key] / R_MAX[key], A / 2, A / 2)
    write_svg(f"{d}/adaptive-fg-432.svg", paint(fg, TEXT, RED), (0, 0, A, A), T)
    write_svg(f"{d}/adaptive-bg-432.svg", [(rect(0, 0, A, A), SKY)], (0, 0, A, A), T)
    write_svg(f"{d}/adaptive-mono-432.svg", paint(fg, BG, RED, mono="#FFFFFF"), (0, 0, A, A), T)
    # Windows tile master 256 (64..256)
    TT = 256
    wi = place(fn(), (TT * 0.15, TT * 0.15, TT * 0.70, TT * 0.70))
    write_svg(f"{d}/win-tile-256.svg", [(tile(TT), SKY)] + paint(wi, TEXT, RED), (0, 0, TT, TT), T)
    for n in (16, 32):
        sm = small(key, n)
        write_svg(f"{d}/win-tile-{n}.svg", [(tile(n, 0.2), SKY)] + paint(sm, TEXT, RED), (0, 0, n, n), T)
        write_svg(f"{d}/favicon-{n}.svg", paint(sm, BG, RED, bar=False), (0, 0, n, n), T)  # light tabs: no bar
        write_svg(f"{d}/favicon-{n}-dark.svg", paint(sm, TEXT, RED), (0, 0, n, n), T)    # dark tabs
    return d


if __name__ == "__main__":
    for k, v in DIRS.items():
        write_all(k, v)
    print("ok")
