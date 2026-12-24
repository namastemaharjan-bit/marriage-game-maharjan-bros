#!/usr/bin/env python3
"""Generates the carpet table background.

Run from the project root:  python3 tools/gen_carpet.py
Output: assets/ui/carpet.png
"""
import os
import random
from PIL import Image, ImageChops, ImageDraw, ImageFilter

W, H = 1080, 1920
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "ui")

BASE = (104, 22, 28)        # deep maroon
BASE_DARK = (78, 14, 20)
CREAM = (196, 166, 120)
GOLD = (170, 132, 82)
DARK = (56, 8, 12)
ACCENT = (128, 34, 40)


def diamond(d, cx, cy, r, fill=None, outline=None, width=2):
    pts = [(cx, cy - r), (cx + r, cy), (cx, cy + r), (cx - r, cy)]
    d.polygon(pts, fill=fill, outline=outline, width=width)


def main():
    os.makedirs(OUT, exist_ok=True)
    random.seed(3)
    img = Image.new("RGB", (W, H), BASE)
    d = ImageDraw.Draw(img)

    # Field pattern: staggered diamond medallions.
    tile = 120
    for row, y in enumerate(range(-tile, H + tile, tile)):
        for x in range(-tile, W + tile, tile):
            cx = x + (tile // 2 if row % 2 else 0)
            cy = y
            diamond(d, cx, cy, 34, fill=ACCENT)
            diamond(d, cx, cy, 30, outline=GOLD, width=2)
            diamond(d, cx, cy, 14, fill=CREAM)
            diamond(d, cx, cy, 6, fill=BASE_DARK)
            # little dots between medallions
            d.ellipse([cx + 42, cy - 3, cx + 48, cy + 3], fill=GOLD)

    # Border frame like a woven rug.
    b1, b2, b3 = 34, 64, 96
    d.rectangle([b1, b1, W - b1, H - b1], outline=GOLD, width=3)
    d.rectangle([b2, b2, W - b2, H - b2], fill=BASE_DARK)
    d.rectangle([b3, b3, W - b3, H - b3], outline=CREAM, width=2)
    # border motif
    for x in range(b2 + 30, W - b2, 52):
        diamond(d, x, (b1 + b2) // 2, 14, fill=CREAM)
        diamond(d, x, H - (b1 + b2) // 2, 14, fill=CREAM)
    for y in range(b2 + 30, H - b2, 52):
        diamond(d, (b1 + b2) // 2, y, 14, fill=CREAM)
        diamond(d, W - (b1 + b2) // 2, y, 14, fill=CREAM)
    d.rectangle([b3, b3, W - b3, H - b3], outline=GOLD, width=2)

    # Wool texture: fine noise blended in.
    noise = Image.effect_noise((W // 4, H // 4), 28).convert("L").resize((W, H), Image.BILINEAR)
    noise_rgb = Image.merge("RGB", (noise, noise, noise))
    img = Image.blend(img, ImageChops.add(img, noise_rgb, scale=1.6), 0.35)

    # Soft vignette so the cards stand out in the middle.
    mask = Image.new("L", (W, H), 0)
    md = ImageDraw.Draw(mask)
    md.ellipse([-W * 0.35, -H * 0.2, W * 1.35, H * 1.2], fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(180))
    light = ImageChops.add(img, Image.new("RGB", (W, H), (18, 14, 12)))
    img = Image.composite(light, img, mask)

    img.save(os.path.join(OUT, "carpet.png"))
    print("wrote assets/ui/carpet.png", img.size)


if __name__ == "__main__":
    main()
