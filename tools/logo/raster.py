#!/usr/bin/env python3
"""Render every direction's SVGs to the PNG sizes the game and stores need,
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
    # Windows .ico: the six sizes Godot 4.4 reads (16, 32, 48, 64, 128, 256)
    ims = [Image.open(f"{p}/win-{s}.png").convert("RGBA") for s in (256, 128, 64, 48, 32, 16)]
    ims[0].save(os.path.join(d, "icon.ico"), sizes=[(s, s) for s in (16, 32, 48, 64, 128, 256)],
                append_images=ims[1:])


# ---------------------------------------------------------------- contact sheet
BG, SKY, TEXT, RED, PANEL, SIDE = (0, 20, 20), (1, 43, 42), (216, 230, 227), (255, 26, 15), (9, 34, 37), (2, 17, 17)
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
    if kind == "circle":   # 72 dp viewport circle of a 108 dp layer
        r = n * 4 * 72 / 108 / 2
        c = n * 2
        dr.ellipse((c - r, c - r, c + r, c + r), fill=255)
    else:                  # squircle-ish rounded square on the same viewport
        a = n * 4 * 18 / 108
        dr.rounded_rectangle((a, a, n * 4 - a, n * 4 - a), radius=n * 4 * 0.2, fill=255)
    m = m.resize((n, n), Image.LANCZOS)
    out = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    out.paste(im, (0, 0), m)
    a = n * 18 // 108
    return out.crop((a, a, n - a, n - a))


def row(d, label, sidebar):
    p = os.path.join(d, "png")
    H = 300
    W = 2250
    img = Image.new("RGBA", (W, H), (60, 60, 60, 255))
    dr = ImageDraw.Draw(img)
    x = 0
    # 1 lockup on dark / light
    for bgc, fn in ((BG, "lockup-on-dark-1200.png"), ((242, 244, 243), "lockup-on-light-1200.png")):
        dr.rectangle((x, 0, x + 380, 140 if bgc == BG else 280), fill=bgc) if False else None
    dr.rectangle((0, 0, 400, 149), fill=BG)
    dr.rectangle((0, 150, 400, 299), fill=(242, 244, 243))
    for y0, fn in ((0, "lockup-on-dark-1200.png"), (150, "lockup-on-light-1200.png")):
        lk = Image.open(f"{p}/{fn}").convert("RGBA")
        lk.thumbnail((360, 120), Image.LANCZOS)
        img.alpha_composite(lk, (20 + (360 - lk.size[0]) // 2, y0 + (150 - lk.size[1]) // 2))
    x = 410
    # 2 store icon 512 shown at 200, and adaptive circle + squircle masks
    ic = Image.open(f"{p}/icon-512.png").convert("RGBA").resize((200, 200), Image.LANCZOS)
    img.alpha_composite(ic, (x, 50)); x += 215
    comp = Image.alpha_composite(Image.open(f"{p}/icon_bg_432.png").convert("RGBA"),
                                 Image.open(f"{p}/icon_fg_432.png").convert("RGBA"))
    for k in ("circle", "squircle"):
        mm = mask(comp, k).resize((150, 150), Image.LANCZOS)
        img.alpha_composite(mm, (x, 75)); x += 165
    mono = Image.open(f"{p}/icon_mono_432.png").convert("RGBA")
    mono_bg = Image.new("RGBA", mono.size, (60, 70, 68, 255)); mono_bg.alpha_composite(mono)
    mm = mask(mono_bg, "circle").resize((110, 110), Image.LANCZOS)
    img.alpha_composite(mm, (x, 95)); x += 125
    # 3 taskbar strips dark/light with true-size 16/24/32/48 and 3x zoom of 16 and 32
    dr.rectangle((x, 0, x + 520, 149), fill=(32, 32, 32))
    dr.rectangle((x, 150, x + 520, 299), fill=(243, 243, 243))
    for y0 in (0, 150):
        xx = x + 14
        for s in (16, 24, 32, 48):
            src = f"{p}/win-{16 if s == 16 else 32 if s in (24, 32) else 48}.png"
            t = Image.open(src).convert("RGBA").resize((s, s), Image.LANCZOS)
            img.alpha_composite(t, (xx, y0 + 75 - s // 2)); xx += s + 18
        for s, z in ((16, 6), (32, 3)):
            t = Image.open(f"{p}/win-{s}.png").convert("RGBA").resize((s * z, s * z), Image.NEAREST)
            img.alpha_composite(t, (xx, y0 + 75 - s * z // 2)); xx += s * z + 18
    x += 535
    # 4 in context: the sidebar crop with the mark at 20 px and the wordmark
    sb = sidebar.copy()
    dd = ImageDraw.Draw(sb)
    dd.rectangle((0, 0, 210, 54), fill=SIDE)
    sym = Image.open(f"{p}/symbol-on-dark-1024.png").convert("RGBA").resize((22, 22), Image.LANCZOS)
    sb.alpha_composite(sym, (20, 16))
    wm = Image.open(f"{p}/lockup-on-dark-1200.png").convert("RGBA")
    # crop wordmark part of the lockup: right of the symbol
    wmc = wm.crop((int(wm.size[0] * 0.36), 0, wm.size[0], wm.size[1]))
    wmc.thumbnail((200, 20), Image.LANCZOS)
    sb.alpha_composite(wmc, (52, 17))
    sb2 = sb.crop((0, 0, 330, 160)).resize((330, 160))
    img.alpha_composite(sb2, (x, 10))
    # 20 px drawn sun used in game + 2x zoom
    z = sym.resize((88, 88), Image.NEAREST)
    img.alpha_composite(z, (x + 340, 30))
    dr.text((x, 190), label, fill=(240, 240, 240), font=font(26))
    dr.text((x, 230), "lockup dark/light | 512 | circle | squircle | mono | taskbar 16-48 + zoom | sidebar", fill=(170, 170, 170), font=font(14))
    return img


def sheet(rows, out, sidebar):
    ims = [row(d, l, sidebar) for d, l in rows]
    W = ims[0].size[0]
    S = Image.new("RGBA", (W, sum(i.size[1] + 12 for i in ims)), (40, 40, 40, 255))
    y = 0
    for i in ims:
        S.alpha_composite(i, (0, y)); y += i.size[1] + 12
    S.convert("RGB").save(out)


if __name__ == "__main__":
    r = R()
    dirs = sorted(glob.glob(os.path.join(FIN, "*/")))
    for d in dirs:
        build_pngs(r, d)
    r.close()
    side = Image.open("/tmp/claude-0/-home-user/2c13f5e9-f1c0-5d55-b5bb-c13334f85704/scratchpad/r152/desk/desk-1366/01_earn.png").convert("RGBA")
    labels = {"A_tower_sun": "A  Tower and sun", "B_split_s": "B  Split sun S",
              "C_seal": "C  Red Sun seal", "D_corner": "D  Corner"}
    sheet([(d, labels.get(os.path.basename(d.rstrip("/")), d)) for d in dirs],
          os.path.join(HERE, "contact_sheet.png"), side)
    print("ok")
