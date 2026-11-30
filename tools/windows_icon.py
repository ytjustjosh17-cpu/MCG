#!/usr/bin/env python3
# Makes the Windows app icon (game/assets/icon.ico) from the phone icon's
# launcher crop (game/android/icon_src/icon_legacy.svg), so both apps wear
# the same sun:
#   python3 tools/windows_icon.py            (Godot from PATH)
#   G=/path/to/godot python3 tools/windows_icon.py
# Godot draws the SVG at 1024 px; Pillow rounds the corners (a square tile
# with soft corners, like other Windows 11 icons) and packs the six sizes
# Godot 4.4's Windows export reads from an .ico: 16, 32, 48, 64, 128, 256
# (it drops any other size and warns about a missing one).
import os
import shutil
import subprocess
import sys
import tempfile

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "game", "android", "icon_src", "icon_legacy.svg")
OUT = os.path.join(ROOT, "game", "assets", "icon.ico")
SIZES = [16, 32, 48, 64, 128, 256]
BIG = 1024
RADIUS = 0.18   # corner radius as a share of the side


def godot() -> str:
    g = os.environ.get("G") or shutil.which("godot") or ""
    if not g or not os.path.exists(g):
        sys.exit("Godot not found: set G=/path/to/godot")
    return g


def render(svg: str, png: str) -> None:
    gd = os.path.join(os.path.dirname(png), "render.gd")
    with open(gd, "w") as f:
        f.write(
            "extends SceneTree\n"
            "func _init() -> void:\n"
            "\tvar a := OS.get_cmdline_user_args()\n"
            "\tvar img := Image.new()\n"
            "\tvar svg := FileAccess.get_file_as_string(a[0])\n"
            "\tvar err := img.load_svg_from_string(svg, float(a[2]) / 288.0)\n"
            "\tif err != OK:\n\t\tquit(1)\n\t\treturn\n"
            "\tquit(img.save_png(a[1]))\n"
        )
    subprocess.run([godot(), "--headless", "--script", gd, "--", svg, png, str(BIG)],
                   check=True, stdout=subprocess.DEVNULL)


def main() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        png = os.path.join(tmp, "icon.png")
        render(SRC, png)
        img = Image.open(png).convert("RGBA")
        if img.size != (BIG, BIG):
            img = img.resize((BIG, BIG), Image.LANCZOS)
        # Rounded corners, drawn at 4x and scaled down for a smooth edge.
        mask = Image.new("L", (BIG * 4, BIG * 4), 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, BIG * 4 - 1, BIG * 4 - 1), radius=int(BIG * 4 * RADIUS), fill=255)
        img.putalpha(mask.resize((BIG, BIG), Image.LANCZOS))
        frames = [img.resize((s, s), Image.LANCZOS) for s in SIZES]
        frames[-1].save(OUT, format="ICO", sizes=[(s, s) for s in SIZES], append_images=frames[:-1])
    print("Wrote", os.path.relpath(OUT, ROOT), [f"{s}px" for s in SIZES])


if __name__ == "__main__":
    main()
