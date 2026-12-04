#!/usr/bin/env python3
"""Sol logo, round 2: the two finalists and the shared wordmark.
Exact primitives with real booleans (logo skill geom.py). Colour roles:
  ink    = concrete (pale on dark, dark on light)
  accent = the one red sun
  light  = a thin horizon in the ink colour (colour versions only; mono leaves the gap open)
"""
import glob
import os
import sys

sys.path.insert(0, glob.glob("/root/.claude/skills/synced/*/logo/scripts")[0])
from geom import *  # noqa

HERE = os.path.dirname(os.path.abspath(__file__))
W = 240
C = 120

# Sol tokens (game/scripts/ui.gd)
RED, BG, TEXT, SKY = "#FF1A0F", "#001414", "#D8E6E3", "#012B2A"


def corner():
    """P. A building corner holding the sun. Stem 44, ground slab 60 (thicker:
    it reads as ground, not a letter). Sun r46 tops out level with the stem;
    gap to the stem 24, to the ground 16 (both >= 16 at 432 scale)."""
    stem = rect(40, 40, 44, 168)
    ground = rect(40, 148, 160, 60)
    sun = circle(154, 86, 46)
    return {"ink": stem | ground, "accent": sun}


SPLIT_R, SPLIT_DX, SPLIT_GAP = 74, 32, 12   # 240 grid: centres (88,114) and (152,126)


def split():
    """Round 3. One sun cut on its horizon; the halves step apart 64 (0.865 r)
    so the cut reads as an S and as sun + reflection. One pale bar fills the
    cut and ends level with the halves' outer edges (14..226)."""
    r, dx, g = SPLIT_R, SPLIT_DX, SPLIT_GAP
    top = circle(C - dx, C - g / 2, r) & rect(0, 0, W, C - g / 2)
    bot = circle(C + dx, C + g / 2, r) & rect(0, C + g / 2, W, W)
    bar = rect(C - dx - r, C - g / 2, 2 * (r + dx), g)
    return {"accent": top | bot, "light": bar}


STEM, CAP = 24, 120


def letters(x, y, h, stem):
    """Block capitals S O L. One stem, one outer radius on every outer corner,
    square inner corners and square terminals. O counter = w - 2*stem = 24."""
    w = round(h * 0.6)
    ov = h * 0.015
    ro = stem * 1.1
    h1 = (h + stem) / 2
    top = rect(x, y - ov, w, h1 + ov, r=ro) - rect(x + stem, y + stem, w - 2 * stem, h1 - 2 * stem)
    top = top - rect(x + w - stem - 1, y + h1 * 0.52, stem + 2, h1)
    bot = rect(x, y + h - h1, w, h1 + ov, r=ro) - rect(x + stem, y + h - h1 + stem, w - 2 * stem, h1 - 2 * stem)
    bot = bot - rect(x - 1, y + h - h1 - 1, stem + 2, h1 * 0.48 + 1)
    s = top | bot
    gap = stem * 0.6
    ox = x + w + gap
    o = rect(ox, y - ov, w, h + 2 * ov, r=ro) - rect(ox + stem, y + stem, w - 2 * stem, h - 2 * stem)
    lx = ox + w + 11          # O-L tighter than S-O: the L's open side adds air
    lw = 66
    # L: rounded outer corner (same ro as S and O), square terminals
    body = rect(lx, y, lw, h + ov, r=ro) - rect(lx + stem, y - 1, lw, h - stem + 1)
    l_ = body | rect(lx, y, stem, ro)      # square top terminal; bottom-right keeps ro
    return s | o | l_, lx + lw - x


def small(name, n):
    """Hand-drawn 16 and 32 px masters on whole pixels."""
    if name == "corner":
        if n == 16:   # stem 3, ground 4; sun top level with stem; gaps 2 / 1
            return {"ink": rect(2, 2, 3, 12) | rect(2, 10, 12, 4), "accent": circle(10.5, 5.5, 3.5)}
        return {"ink": rect(4, 4, 6, 24) | rect(4, 20, 24, 8), "accent": circle(21, 11, 7)}
    if n == 16:       # no bar: two half discs, 1 px gap on row 7
        top = circle(6, 7, 5) & rect(0, 0, 16, 7)     # x 1..11, y 2..7
        bot = circle(10, 8, 5) & rect(0, 8, 16, 16)   # x 5..15, y 8..13
        return {"accent": top | bot}
    top = circle(12, 15, 9) & rect(0, 0, 32, 15)     # x 3..21, y 6..15
    bot = circle(20, 17, 9) & rect(0, 17, 32, 32)    # x 11..29, y 17..26
    return {"accent": top | bot, "light": rect(3, 15, 26, 2)}
