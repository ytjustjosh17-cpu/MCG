#!/usr/bin/env python3
"""Sol logo concepts. Every mark is built from exact primitives with real
booleans (skia-pathops via the logo skill's geom.py). Colour roles, not hex:
  ink    = the concrete (dark on light, pale on dark)
  accent = the one red sun
Run: python3 build.py   -> concepts/*.svg (black), plus colour masters later.
"""
import glob
import os
import sys

sys.path.insert(0, glob.glob("/root/.claude/skills/synced/*/logo/scripts")[0])
from geom import *  # noqa

HERE = os.path.dirname(os.path.abspath(__file__))
W = 240           # canvas, unit 8
C = 120

# Sol tokens (game/scripts/ui.gd)
RED, BG, TEXT, SKY, PANEL = "#FF1A0F", "#001414", "#D8E6E3", "#012B2A", "#092225"


# ---------------------------------------------------------------- concepts
def tower_sun():
    """A. One slab tower in front of one sun (the Earn screen in two shapes).
    Sun c(136,104) r76; tower x 56..112 from y 64 to the floor 208; gap 10."""
    sun = circle(128, 100, 80)
    tower = rect(86, 84, 42, 132)
    return {"accent": sun - tower.offset(10), "ink": tower}


def aperture():
    """B. A brutalist wall with one round window; the sun fills it.
    Block 40..200 x 32..216 (heavier base); hole r56 at (120,104); sun r44."""
    block = rect(40, 28, 160, 184)
    hole = circle(120, 100, 52)
    sun = circle(120, 100, 40)
    return {"ink": block - hole, "accent": sun}


def split_s():
    """C. Split sun S: a disc cut on its horizon; the top half slides left, the
    bottom half slides right. An S, a sun setting, a ledger moving."""
    r, gap, sh = 76, 14, 26
    top = circle(C, C - gap / 2, r) & rect(0, 0, W, C - gap / 2)
    bot = circle(C, C + gap / 2, r) & rect(0, C + gap / 2, W, W)
    return {"accent": top.translate(-sh, 0) | bot.translate(sh, 0)}


def horizon():
    """D0 (refinement of today's SunMark): the disc with ONE hard horizon cut,
    not two sunset stripes. Lower part kept as a thin sliver of ground."""
    sun = circle(C, 112, 88)
    cut = rect(0, 150, W, 12)
    return {"accent": sun - cut}


def letters(x, y, h, stem):
    """Custom block capitals S O L (Sol's own lettering, not a font): one stem,
    one outer radius, square inner corners like poured concrete."""
    w = round(h * 0.6)
    ov = h * 0.015              # round letters overshoot the flat L
    ro = stem * 1.1             # outer corner radius, shared by S and O
    h1 = (h + stem) / 2         # each S bowl, overlapping on the spine
    top = rect(x, y - ov, w, h1 + ov, r=ro) - rect(x + stem, y + stem, w - 2 * stem, h1 - 2 * stem)
    top = top - rect(x + w - stem - 1, y + h1 * 0.52, stem + 2, h1)          # open lower right
    bot = rect(x, y + h - h1, w, h1 + ov, r=ro) - rect(x + stem, y + h - h1 + stem, w - 2 * stem, h1 - 2 * stem)
    bot = bot - rect(x - 1, y + h - h1 - 1, stem + 2, h1 * 0.48 + 1)          # open upper left
    s = top | bot
    gap = stem * 0.55
    ox = x + w + gap
    o = rect(ox, y - ov, w, h + 2 * ov, r=ro) - rect(ox + stem, y + stem, w - 2 * stem, h - 2 * stem)
    lx = ox + w + gap
    lw = round(w * 0.86)
    l_ = rect(lx, y, stem, h) | rect(lx, y + h - stem, lw, stem)
    return s | o | l_, lx + lw - x


def seal_letters(x, y, h, stem):
    return letters(x, y, h, stem)


def seal():
    """E. The company chop of Red Sun Holdings: a red disc stamp, SOL reversed out."""
    disc = circle(C, C, 100)
    lt, lw = seal_letters(0, 0, 64, 15)
    lt = lt.translate(C - lw / 2, C - 32)
    return {"accent": disc - lt}


def corner():
    """F. The L of SOL as a building corner holding the sun in its crook."""
    l_ = rect(40, 40, 52, 168) | rect(40, 156, 160, 52)
    sun = circle(152, 96, 48)
    return {"ink": l_, "accent": sun}


def window():
    """G. A slab with one lit red window high up (the game's lit windows)."""
    slab = rect(64, 24, 112, 196)
    win = rect(132, 52, 28, 22)
    return {"ink": slab - win.offset(6), "accent": win}


def eclipse_tower():
    """H. Tower cut INTO the sun as negative space only (one colour)."""
    sun = circle(C, 112, 92)
    tower = rect(78, 60, 40, 200)
    return {"accent": sun - tower}


CONCEPTS = {
    "A_tower_sun": tower_sun, "B_aperture": aperture, "C_split_s": split_s,
    "D0_horizon_refine": horizon, "E_seal": seal, "F_corner": corner,
    "G_window": window, "H_eclipse_tower": eclipse_tower,
}


def layers(parts, ink, accent):
    out = []
    if "ink" in parts:
        out.append((parts["ink"], ink))
    if "accent" in parts:
        out.append((parts["accent"], accent))
    return out


if __name__ == "__main__":
    os.makedirs(os.path.join(HERE, "concepts"), exist_ok=True)
    for name, fn in CONCEPTS.items():
        p = fn()
        write_svg(os.path.join(HERE, "concepts", name + ".svg"), layers(p, "#111111", "#111111"),
                  (0, 0, W, W), "Sol concept " + name)
    print("ok")


def wordmark():
    lt, lw = letters(0, 0, 120, 28)
    return lt, lw
