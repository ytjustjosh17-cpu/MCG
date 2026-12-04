#!/usr/bin/env python3
# Makes the Windows app icon (game/assets/icon.ico) from the Split sun tile
# masters in tools/logo/split_sun, and the boot splash (game/assets/splash.png,
# 1024 px, from splash.svg: the symbol at 30% of the width, transparent round
# it, over project.godot's boot_splash/bg_color):
#   python3 tools/windows_icon.py            (Godot from PATH)
#   G=/path/to/godot python3 tools/windows_icon.py
# 48, 64, 128 and 256 are win-tile-256.svg drawn at that size; 32 and 16 are
# their own hand-drawn masters (win-tile-32.svg with a 2 px bar, win-tile-16.svg
# with no bar and a 1 px gap), so the smallest sizes stay crisp instead of a
# blurred copy of the big one. Godot draws every SVG (ThorVG) and Pillow packs
# the six sizes Godot 4.4's Windows export reads from an .ico: 16, 32, 48, 64,
# 128, 256 (it drops any other size and warns about a missing one).
# smoke_test checks the sizes, and that the 16 px frame has no pale bar.
import os
import shutil
import subprocess
import sys
import tempfile

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "tools", "logo", "split_sun")
OUT = os.path.join(ROOT, "game", "assets", "icon.ico")
# size -> (master SVG, its viewBox side)
MASTERS = {16: ("win-tile-16.svg", 16), 32: ("win-tile-32.svg", 32)}
BIG = ("win-tile-256.svg", 256)
SIZES = [16, 32, 48, 64, 128, 256]
SPLASH = os.path.join(ROOT, "game", "assets", "splash.png")
SPLASH_PX = 1024


def godot() -> str:
    g = os.environ.get("G") or shutil.which("godot") or ""
    if not g or not os.path.exists(g):
        sys.exit("Godot not found: set G=/path/to/godot")
    return g


def render(svg: str, png: str, scale: float, tmp: str) -> None:
    gd = os.path.join(tmp, "render.gd")
    with open(gd, "w") as f:
        f.write(
            "extends SceneTree\n"
            "func _init() -> void:\n"
            "\tvar a := OS.get_cmdline_user_args()\n"
            "\tvar img := Image.new()\n"
            "\tvar svg := FileAccess.get_file_as_string(a[0])\n"
            "\tvar err := img.load_svg_from_string(svg, float(a[2]))\n"
            "\tif err != OK:\n\t\tquit(1)\n\t\treturn\n"
            "\tquit(img.save_png(a[1]))\n"
        )
    subprocess.run([godot(), "--headless", "--script", gd, "--", svg, png, str(scale)],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def main() -> None:
    frames = {}
    with tempfile.TemporaryDirectory() as tmp:
        for s in SIZES:
            name, side = MASTERS.get(s, BIG)
            png = os.path.join(tmp, f"{s}.png")
            render(os.path.join(SRC, name), png, s / side, tmp)
            img = Image.open(png).convert("RGBA")
            if img.size != (s, s):
                sys.exit(f"{name} drew at {img.size}, wanted {s} px")
            frames[s] = img
        png = os.path.join(tmp, "splash.png")
        render(os.path.join(SRC, "splash.svg"), png, SPLASH_PX / 706.67, tmp)
        img = Image.open(png).convert("RGBA")
        if img.size != (SPLASH_PX, SPLASH_PX):
            img = img.resize((SPLASH_PX, SPLASH_PX), Image.LANCZOS)
        img.save(SPLASH, optimize=True)
    big = frames[256]
    big.save(OUT, format="ICO", sizes=[(s, s) for s in SIZES],
             append_images=[frames[s] for s in SIZES if s != 256])
    print("Wrote", os.path.relpath(OUT, ROOT), [f"{s}px" for s in SIZES], "and", os.path.relpath(SPLASH, ROOT))


if __name__ == "__main__":
    main()
