#!/usr/bin/env python3
"""Round 2: render both finalists's SVGs to the PNG sizes the game and stores need,
pack the Windows .ico, and build the contact sheet.
python3 raster.py
"""
import base64
import glob
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont
from playwright.sync_api import sync_playwright

HERE = os.path.dirname(os.path.abspath(__file__))
FIN = os.path.join(HERE, "final")


def svg_size(p):
    import re
    t = open(p).read()
    vb = re.search(r'viewBox="([^"]+)"', t).group(1).split()
    return float(vb[2]), float(vb[3])


class R:
    def __init__(self):
        self.pw = sync_playwright().start()
        try:
            self.b = self.pw.chromium.launch()
        except Exception:
            self.b = self.pw.chromium.launch(channel="chrome")
        self.pg = self.b.new_page()

    def png(self, svg, out, w, h=None):
        vw, vh = svg_size(svg)
        h = h or round(w * vh / vw)
        uri = "data:image/svg+xml;base64," + base64.b64encode(open(svg, "rb").read()).decode()
        self.pg.set_viewport_size({"width": w, "height": h})
        self.pg.set_content(f'<html><body style="margin:0;background:transparent">'
                            f'<img src="{uri}" style="display:block;width:{w}px;height:{h}px"></body></html>')
        self.pg.wait_for_timeout(30)
        self.pg.screenshot(path=out, omit_background=True)
        return out

    def close(self):
        self.b.close()
        self.pw.stop()


def build_pngs(r, d):
    p = os.path.join(d, "png")
    os.makedirs(p, exist_ok=True)
    f = lambda n: os.path.join(d, n)
    for s in (1024, 512, 192, 48):
        r.png(f("symbol-on-dark.svg"), f"{p}/symbol-on-dark-{s}.png", s)
        r.png(f("symbol-on-light.svg"), f"{p}/symbol-on-light-{s}.png", s)
    r.png(f("symbol-white.svg"), f"{p}/symbol-white-512.png", 512)
    r.png(f("symbol-black.svg"), f"{p}/symbol-black-512.png", 512)
    r.png(f("lockup-on-dark.svg"), f"{p}/lockup-on-dark-1200.png", 1200)
    r.png(f("lockup-on-light.svg"), f"{p}/lockup-on-light-1200.png", 1200)
    r.png(f("lockup-on-dark.svg"), f"{p}/lockup-on-dark-240.png", 240)
    r.png(f("icon-512.svg"), f"{p}/icon-512.png", 512)            # Play store listing
    r.png(f("icon-512.svg"), f"{p}/icon_192.png", 192)            # export_presets main_192x192
    for n in ("fg", "bg", "mono"):
        r.png(f(f"adaptive-{n}-432.svg"), f"{p}/icon_{n}_432.png", 432)
    for s in (256, 128, 64, 48):
        r.png(f("win-tile-256.svg"), f"{p}/win-{s}.png", s)
    r.png(f("win-tile-32.svg"), f"{p}/win-32.png", 32)
    r.png(f("win-tile-16.svg"), f"{p}/win-16.png", 16)
    r.png(f("favicon-16.svg"), f"{p}/favicon-16.png", 16)
    r.png(f("favicon-32.svg"), f"{p}/favicon-32.png", 32)
    r.png(f("favicon-16-dark.svg"), f"{p}/favicon-16-dark.png", 16)
    r.png(f("favicon-32-dark.svg"), f"{p}/favicon-32-dark.png", 32)
    # Windows .ico: the six sizes Godot 4.4 reads (16, 32, 48, 64, 128, 256)
    ims = [Image.open(f"{p}/win-{s}.png").convert("RGBA") for s in (256, 128, 64, 48, 32, 16)]
    ims[0].save(os.path.join(d, "icon.ico"), sizes=[(s, s) for s in (16, 32, 48, 64, 128, 256)],
                append_images=ims[1:])


# ---------------------------------------------------------------- contact sheet
BG, SKY, TEXT, RED = (0, 20, 20), (1, 43, 42), (216, 230, 227), (255, 26, 15)
LIGHT = (243, 244, 243)
FONT = "/home/user/MCG/game/assets/fonts/ext/Switzer-Semibold.ttf"


def font(s):
    try:
        return ImageFont.truetype(FONT, s)
    except Exception:
        return ImageFont.load_default()


def mask(im, kind):
    n = im.size[0]
    m = Image.new("L", (n * 4, n * 4), 0)
    dr = ImageDraw.Draw(m)
    if kind == "circle":
        r = n * 4 * 72 / 108 / 2
        c = n * 2
        dr.ellipse((c - r, c - r, c + r, c + r), fill=255)
    else:
        a = n * 4 * 18 / 108
        dr.rounded_rectangle((a, a, n * 4 - a, n * 4 - a), radius=n * 4 * 0.2, fill=255)
    m = m.resize((n, n), Image.LANCZOS)
    out = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    out.paste(im, (0, 0), m)
    a = n * 18 // 108
    return out.crop((a, a, n - a, n - a))


def op(p):
    return Image.open(p).convert("RGBA")


def band(d, label):
    p = os.path.join(d, "png")
    H, HH = 440, 220
    W = 2300
    img = Image.new("RGBA", (W, H), LIGHT)
    dr = ImageDraw.Draw(img)
    dr.rectangle((0, 0, W, HH - 1), fill=BG)
    x = 20
    # label
    dr.text((x, 20), label, fill=TEXT, font=font(30))
    x = 140
    # lockups
    for y0, fn in ((0, "lockup-on-dark-1200.png"), (HH, "lockup-on-light-1200.png")):
        lk = op(f"{p}/{fn}"); lk.thumbnail((420, 150), Image.LANCZOS)
        img.alpha_composite(lk, (x + (420 - lk.size[0]) // 2, y0 + (HH - lk.size[1]) // 2))
    x += 450
    # 16 / 32 / 48 / 192 true size, tiles
    for y0 in (0, HH):
        xx = x
        for s, fn in ((16, "win-16.png"), (32, "win-32.png"), (48, "win-48.png"), (192, "icon_192.png")):
            img.alpha_composite(op(f"{p}/{fn}"), (xx, y0 + HH // 2 - s // 2)); xx += s + 22
    for y0, txt in ((0, TEXT), (HH, BG)):
        dr.text((x, y0 + HH - 26), "16   32   48   192", fill=txt, font=font(14))
    x += 16 + 32 + 48 + 192 + 4 * 22 + 10
    # zooms: 16 x8, 32 x4
    for y0 in (0, HH):
        xx = x
        for s, z in ((16, 8), (32, 4)):
            t = op(f"{p}/win-{s}.png").resize((s * z, s * z), Image.NEAREST)
            img.alpha_composite(t, (xx, y0 + HH // 2 - 64)); xx += 128 + 16
    x += 2 * 144 + 10
    # favicons: dark-ink on light, pale-ink on dark; true size + x6
    for y0, suf in ((0, "-dark"), (HH, "")):
        xx = x
        for s in (16, 32):
            img.alpha_composite(op(f"{p}/favicon-{s}{suf}.png"), (xx, y0 + HH // 2 - s // 2)); xx += s + 14
        for s, z in ((16, 6), (32, 3)):
            img.alpha_composite(op(f"{p}/favicon-{s}{suf}.png").resize((s * z, s * z), Image.NEAREST), (xx, y0 + HH // 2 - 48)); xx += 96 + 14
    x += 16 + 32 + 28 + 2 * 110 + 10
    # adaptive masks (top), mono + black symbol (bottom)
    comp = Image.alpha_composite(op(f"{p}/icon_bg_432.png"), op(f"{p}/icon_fg_432.png"))
    xx = x
    for k in ("circle", "squircle"):
        img.alpha_composite(mask(comp, k).resize((180, 180), Image.LANCZOS), (xx, 20)); xx += 200
    mono = op(f"{p}/icon_mono_432.png")
    mb = Image.new("RGBA", mono.size, (60, 70, 68, 255)); mb.alpha_composite(mono)
    img.alpha_composite(mask(mb, "circle").resize((180, 180), Image.LANCZOS), (x, HH + 20))
    img.alpha_composite(op(f"{p}/symbol-black-512.png").resize((180, 180), Image.LANCZOS), (x + 200, HH + 20))
    return img


def sheet(rows, out):
    ims = [band(d, l) for d, l in rows]
    W = ims[0].size[0]
    S = Image.new("RGBA", (W, sum(i.size[1] + 10 for i in ims) + 40), (40, 40, 40, 255))
    ImageDraw.Draw(S).text((20, 10), "lockups | 16 32 48 192 | 16 x8, 32 x4 | favicons (pale on dark, dark on light) | circle, squircle / mono, black",
                           fill=(200, 200, 200), font=font(16))
    y = 40
    for i in ims:
        S.alpha_composite(i, (0, y)); y += i.size[1] + 10
    S.convert("RGB").save(out)


if __name__ == "__main__":
    import sys
    r = R()
    dirs = [os.path.join(FIN, "B_split_s")]
    for d in dirs:
        build_pngs(r, d)
    r.close()
    sheet([(dirs[0], "B")], os.path.join(HERE, "contact.png"))
    print("ok")
