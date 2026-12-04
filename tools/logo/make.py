#!/usr/bin/env python3
"""Production candidates for each Sol logo direction.
python3 make.py  -> final/<dir>/*.svg  (then raster.py renders the PNGs)
Colours are Sol tokens only (game/scripts/ui.gd): RED, BG, TEXT, SKY.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build import *  # noqa

OUT = os.path.join(HERE, "final")

DIRS = {
    "A_tower_sun": tower_sun,
    "B_split_s": split_s,
    "C_seal": seal,
    "D_corner": corner,
}


def bounds_of(parts):
    u = Shape()
    for v in parts.values():
        u = u | v
    return u.bounds()


def place(parts, box, pad=0.0):
    """Fit all roles of a mark into box together (one transform)."""
    x0, y0, x1, y1 = bounds_of(parts)
    x, y, w, h = box
    s = min((w - 2 * pad) / (x1 - x0), (h - 2 * pad) / (y1 - y0))
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    return {k: v.translate(-cx, -cy).scale(s).translate(x + w / 2, y + h / 2) for k, v in parts.items()}


def paint(parts, ink, accent, mono=None):
    out = []
    if "ink" in parts:
        out.append((parts["ink"], mono or ink))
    if "accent" in parts:
        out.append((parts["accent"], mono or accent))
    return out


# ---------------------------------------------------------------- small, on whole pixels
def small(name, n):
    """Hand-tuned 16 and 32 px drawings (tile not included). Returns roles."""
    k = n // 16
    if name == "A_tower_sun":
        if n == 16:
            sun, tower, g = circle(8.5, 7, 5.5), rect(6, 6, 3, 9), 1
        else:
            sun, tower, g = circle(16.5, 13.5, 10.5), rect(12, 11, 6, 18), 1.5
        return {"accent": sun - tower.offset(g), "ink": tower}
    if name == "B_split_s":
        # whole-pixel cuts: 1 px gap at 16, 2 px at 32; >= 1 / 2 px to the tile edge
        if n == 16:
            r, ty, by, lx, rx = 5, 7, 8, 6, 10
        else:
            r, ty, by, lx, rx = 10, 15, 17, 12, 20
        top = circle(lx, ty, r) & rect(0, 0, n, ty)
        bot = circle(rx, by, r) & rect(0, by, n, n)
        return {"accent": top | bot}
    if name == "C_seal":
        if n == 16:   # disc with a pixel S only (SOL can't be read at 16)
            disc = circle(8, 8, 7)
            s_ = rect(6, 4, 4, 1) | rect(6, 4, 1, 4) | rect(6, 7, 4, 1) | rect(9, 7, 1, 4) | rect(6, 10, 4, 1)
            return {"accent": disc - s_}
        disc = circle(16, 16, 14.5)
        lt, lw = letters(0, 0, 10, 2)
        lt = lt.translate(16 - round(lw) / 2, 11)
        return {"accent": disc - lt}
    if name == "D_corner":
        if n == 16:
            return {"ink": rect(2, 2, 4, 12) | rect(2, 10, 12, 4), "accent": circle(10.5, 5.5, 3.5)}
        return {"ink": rect(4, 4, 8, 24) | rect(4, 20, 24, 8), "accent": circle(20.5, 11.5, 6.5)}


FG_BOX = {"D_corner": 176, "A_tower_sun": 200}   # keep every pixel inside the 66 dp circle (r 132 of 432)
ICON_INK = {"A_tower_sun": BG, "D_corner": TEXT}


def tile(n, r_share=0.18):
    return rect(0, 0, n, n, r=n * r_share, smooth=True)


def write_all(name, fn):
    d = os.path.join(OUT, name)
    os.makedirs(d, exist_ok=True)
    m = place(fn(), (0, 0, 240, 240), pad=14)
    t = f"Sol {name}"
    ii = ICON_INK.get(name, BG)
    # symbol masters
    write_svg(f"{d}/symbol-on-dark.svg", paint(m, TEXT, RED), (0, 0, 240, 240), t)
    write_svg(f"{d}/symbol-on-light.svg", paint(m, BG, RED), (0, 0, 240, 240), t)
    write_svg(f"{d}/symbol-black.svg", paint(m, BG, RED, mono=BG), (0, 0, 240, 240), t)
    write_svg(f"{d}/symbol-white.svg", paint(m, BG, RED, mono=TEXT), (0, 0, 240, 240), t)
    # horizontal lockup: symbol 1.3x cap height, gap = 0.4 cap
    cap = 120
    wm, ww = letters(0, 0, cap, 28)
    sh = cap * 1.3
    sym = place(fn(), (0, (cap - sh) / 2, sh, sh))
    gap = cap * 0.4
    wm = wm.translate(sh + gap, 0)
    vb = (-24, int(-(sh - cap) / 2) - 24, int(sh + gap + ww) + 48, int(sh) + 48)
    write_svg(f"{d}/lockup-on-dark.svg", paint(sym, TEXT, RED) + [(wm, TEXT)], vb, t)
    write_svg(f"{d}/lockup-on-light.svg", paint(sym, BG, RED) + [(wm, BG)], vb, t)
    write_svg(f"{d}/wordmark.svg", [(letters(0, 0, cap, 28)[0], BG)], (-12, -12, int(ww) + 24, cap + 24), "Sol wordmark")
    # store / launcher icon 512: full square SKY, symbol inside the 61% safe zone
    S = 512
    ic = place(fn(), (S * 0.21, S * 0.20, S * 0.58, S * 0.58))
    write_svg(f"{d}/icon-512.svg", [(rect(0, 0, S, S), SKY)] + paint(ic, ii, RED), (0, 0, S, S), t)
    # Android adaptive (432 = 108 dp): content in the 66 dp circle (264 px), a little margin
    A = 432
    fb = FG_BOX.get(name, 224)
    fg = place(fn(), (A / 2 - fb / 2, A / 2 - fb / 2 - 4, fb, fb))
    write_svg(f"{d}/adaptive-fg-432.svg", paint(fg, ii, RED), (0, 0, A, A), t + " foreground")
    write_svg(f"{d}/adaptive-bg-432.svg", [(rect(0, 0, A, A), SKY)], (0, 0, A, A), t + " background")
    write_svg(f"{d}/adaptive-mono-432.svg", paint(fg, BG, RED, mono="#FFFFFF"), (0, 0, A, A), t + " monochrome")
    # Windows tile master (64..256): rounded tile, symbol ~70%
    T = 256
    wi = place(fn(), (T * 0.15, T * 0.14, T * 0.70, T * 0.70))
    write_svg(f"{d}/win-tile-256.svg", [(tile(T), SKY)] + paint(wi, ii, RED), (0, 0, T, T), t)
    # hand-tuned small tiles
    for n in (16, 32):
        sm = small(name, n)
        write_svg(f"{d}/win-tile-{n}.svg", [(tile(n, 0.2), SKY)] + paint(sm, ii, RED), (0, 0, n, n), t + f" {n}px")
        write_svg(f"{d}/favicon-{n}.svg", paint(sm, TEXT, RED), (0, 0, n, n), t + f" {n}px")


if __name__ == "__main__":
    for k, f in DIRS.items():
        write_all(k, f)
    print("ok")
