#!/usr/bin/env python3
"""Put README screenshots in a plain phone frame with a soft shadow.

    python3 tools/frame_shots.py <2x shots dir> <2x sideways shots dir>
    python3 tools/frame_shots.py --desktop <desktop shots dir>   (the Windows build)
    either one with --out <dir> to write somewhere else (a trial run)

Render the shots first at twice the size (see docs/TESTING.md, "README
pictures"). Writes docs/screenshots/readme/*.png: each screen inside a dark
teal phone body with rounded corners, a thin edge and a shadow on a
transparent background, so it looks right on GitHub's light and dark pages.
Also writes hero.png: three phones side by side. The frame is plain (no
brand, no camera bump) on purpose.

--desktop frames shots of the Windows build (render them with
`tools/shots.sh --desktop <dir>` and pass <dir>/desk-1920) in a plain dark
monitor: a slim even bezel, a thin rim, a short neck and a flat foot, with a
soft shadow on a transparent background. Writes desktop_<screen>.png. No
brand, logo, camera or buttons.
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "docs", "screenshots", "readme")

BODY = (9, 30, 31, 255)       # a touch lighter than the game's BG (#001414)
EDGE = (60, 96, 95, 255)      # thin rim, close to the DIM token
SCALE = 0.62                  # final width of an upright phone: about 560 px

UPRIGHT = ["01c_earn_city", "15_goals", "03_taxi", "06_invest_shares", "36_casino", "33_rebirth_tree"]
SIDEWAYS = ["03_taxi"]
HERO = ["01c_earn_city", "03_taxi", "36_casino"]
DESKTOP = ["01_earn", "06_invest_shares", "36_casino", "33_rebirth_tree"]
DESK_WIDTH = 1280             # final width of a framed monitor, in px


def rounded(img, r):
    m = Image.new("L", img.size, 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, img.size[0] - 1, img.size[1] - 1), r, fill=255)
    out = img.convert("RGBA")
    out.putalpha(m)
    return out


def phone(shot):
    """The screen in a phone body with a rim, then a soft shadow around it."""
    w, h = shot.size
    short = min(w, h)
    bez = round(short * 0.035)          # body around the screen
    r_screen = round(short * 0.085)
    r_body = r_screen + bez
    bw, bh = w + 2 * bez, h + 2 * bez
    body = Image.new("RGBA", (bw, bh), (0, 0, 0, 0))
    d = ImageDraw.Draw(body)
    d.rounded_rectangle((0, 0, bw - 1, bh - 1), r_body, fill=EDGE)
    rim = max(2, round(short * 0.004))
    d.rounded_rectangle((rim, rim, bw - 1 - rim, bh - 1 - rim), r_body - rim, fill=BODY)
    body.alpha_composite(rounded(shot, r_screen), (bez, bez))
    pad = round(short * 0.09)           # room for the shadow
    canvas = Image.new("RGBA", (bw + 2 * pad, bh + 2 * pad), (0, 0, 0, 0))
    sh = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle((pad, pad + round(pad * 0.35), pad + bw, pad + bh + round(pad * 0.35)), r_body, fill=(0, 0, 0, 120))
    sh = sh.filter(ImageFilter.GaussianBlur(pad * 0.45))
    canvas.alpha_composite(sh)
    canvas.alpha_composite(body, (pad, pad))
    return canvas


def monitor(shot):
    """The screen in a plain monitor on a short stand, then a soft shadow."""
    w, h = shot.size
    bez = max(8, round(w * 0.012))      # even, slim bezel
    chin = bez                          # no logo strip: the bezel is the same all round
    r_body = max(6, round(w * 0.008))
    bw, bh = w + 2 * bez, h + bez + chin
    neck_w, neck_h = round(w * 0.11), round(h * 0.12)
    foot_w, foot_h = round(w * 0.30), max(10, round(h * 0.022))
    tall = bh + neck_h + foot_h
    unit = Image.new("RGBA", (bw, tall), (0, 0, 0, 0))
    d = ImageDraw.Draw(unit)
    cx = bw // 2
    # Stand first, so the screen body sits over the top of the neck.
    d.rectangle((cx - neck_w // 2, bh - 4, cx + neck_w // 2, bh + neck_h), fill=EDGE)
    d.rectangle((cx - neck_w // 2 + 2, bh - 4, cx + neck_w // 2 - 2, bh + neck_h), fill=BODY)
    d.rounded_rectangle((cx - foot_w // 2, bh + neck_h - 2, cx + foot_w // 2, tall - 1), foot_h // 2, fill=EDGE)
    d.rounded_rectangle((cx - foot_w // 2 + 2, bh + neck_h, cx + foot_w // 2 - 2, tall - 3), foot_h // 2, fill=BODY)
    d.rounded_rectangle((0, 0, bw - 1, bh - 1), r_body, fill=EDGE)
    rim = max(2, round(w * 0.0015))
    d.rounded_rectangle((rim, rim, bw - 1 - rim, bh - 1 - rim), r_body - rim, fill=BODY)
    unit.alpha_composite(rounded(shot, max(2, r_body // 3)), (bez, bez))
    pad = round(w * 0.05)
    canvas = Image.new("RGBA", (bw + 2 * pad, tall + 2 * pad), (0, 0, 0, 0))
    sh = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(sh)
    sd.rounded_rectangle((pad, pad + round(pad * 0.3), pad + bw, pad + bh + round(pad * 0.3)), r_body, fill=(0, 0, 0, 110))
    sd.ellipse((pad + cx - foot_w * 0.6, pad + tall - foot_h, pad + cx + foot_w * 0.6, pad + tall + foot_h * 1.2), fill=(0, 0, 0, 90))
    sh = sh.filter(ImageFilter.GaussianBlur(pad * 0.4))
    canvas.alpha_composite(sh)
    canvas.alpha_composite(unit, (pad, pad))
    return canvas


def desktop(src, out):
    os.makedirs(out, exist_ok=True)
    done = 0
    for n in DESKTOP:
        path = os.path.join(src, n + ".png")
        if not os.path.exists(path):
            print("missing", path)
            continue
        framed = monitor(Image.open(path).convert("RGB"))
        k = DESK_WIDTH / framed.size[0]
        framed.resize((DESK_WIDTH, round(framed.size[1] * k)), Image.LANCZOS).save(os.path.join(out, "desktop_" + n + ".png"), optimize=True)
        done += 1
    print("framed", done, "desktop shots in", os.path.relpath(out, ROOT) if out.startswith(ROOT) else out)


def shrink(img):
    return img.resize((round(img.size[0] * SCALE), round(img.size[1] * SCALE)), Image.LANCZOS)


def main():
    global OUT
    args = sys.argv[1:]
    if "--out" in args:
        i = args.index("--out")
        if i + 1 >= len(args):
            sys.exit(__doc__)
        OUT = os.path.abspath(args[i + 1])
        del args[i:i + 2]
    if args[:1] == ["--desktop"]:
        if len(args) < 2:
            sys.exit(__doc__)
        desktop(args[1], OUT)
        return
    if len(args) < 2:
        sys.exit(__doc__)
    up, side = args[0], args[1]
    os.makedirs(OUT, exist_ok=True)
    framed = {}
    for n in UPRIGHT:
        framed[n] = shrink(phone(Image.open(os.path.join(up, n + ".png"))))
        framed[n].save(os.path.join(OUT, n + ".png"), optimize=True)
    for n in SIDEWAYS:
        shrink(phone(Image.open(os.path.join(side, n + ".png")))).save(os.path.join(OUT, n + "_sideways.png"), optimize=True)
    # Hero: three phones, the middle one a little larger and in front.
    a, b, c = (framed[n] for n in HERO)
    big = b.resize((round(b.size[0] * 1.08), round(b.size[1] * 1.08)), Image.LANCZOS)
    overlap = round(a.size[0] * 0.16)
    w = a.size[0] + big.size[0] + c.size[0] - 2 * overlap
    h = big.size[1]
    hero = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    top = (h - a.size[1]) // 2
    hero.alpha_composite(a, (0, top))
    hero.alpha_composite(c, (w - c.size[0], top))
    hero.alpha_composite(big, (a.size[0] - overlap, 0))
    hero.save(os.path.join(OUT, "hero.png"), optimize=True)
    print("framed", len(UPRIGHT) + len(SIDEWAYS), "shots and a hero in", os.path.relpath(OUT, ROOT))


if __name__ == "__main__":
    main()
