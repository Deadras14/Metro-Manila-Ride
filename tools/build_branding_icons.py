#!/usr/bin/env python3
"""Metro Manila Ride - branding icon builder.

Derives square icons from the supplied original logo artwork without altering
the artwork itself. Deep-navy (#0A1020) padding matches the artwork backdrop.

Usage:
    python3 tools/build_branding_icons.py           # Android extras (192 + adaptive 432)
    python3 tools/build_branding_icons.py --all     # rebuild 1024/512/256/128 too
"""
import argparse
import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIR = os.path.join(ROOT, "assets", "UI", "branding")
SOURCE = os.path.join(DIR, "Metro Manila Ride_ Skyline Drive.png")
NAVY = (10, 16, 32, 255)
SIZES = (1024, 512, 256, 128)


def fit_square(src, size, background=NAVY):
    w, h = src.size
    scale = min(size / w, size / h)
    nw, nh = round(w * scale), round(h * scale)
    canvas = Image.new("RGBA", (size, size), background)
    canvas.alpha_composite(src.resize((nw, nh), Image.LANCZOS), ((size - nw) // 2, (size - nh) // 2))
    return canvas


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--all", action="store_true", help="rebuild all primary icon sizes")
    args = parser.parse_args()
    src = Image.open(SOURCE).convert("RGBA")
    if args.all:
        for size in SIZES:
            fit_square(src, size).save(os.path.join(DIR, "app_icon_%d.png" % size))
            print("wrote app_icon_%d.png" % size)
    base = os.path.join(DIR, "app_icon_1024.png")
    Image.open(base).convert("RGBA").resize((192, 192), Image.LANCZOS).save(
        os.path.join(DIR, "app_icon_192.png"))
    Image.new("RGBA", (432, 432), NAVY).save(
        os.path.join(DIR, "app_icon_adaptive_background_432.png"))
    w, h = src.size
    scale = min(288 / w, 288 / h)
    nw, nh = round(w * scale), round(h * scale)
    fg = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
    fg.alpha_composite(src.resize((nw, nh), Image.LANCZOS), ((432 - nw) // 2, (432 - nh) // 2))
    fg.save(os.path.join(DIR, "app_icon_adaptive_foreground_432.png"))
    print("wrote Android extras (192, adaptive foreground/background 432)")


if __name__ == "__main__":
    main()
