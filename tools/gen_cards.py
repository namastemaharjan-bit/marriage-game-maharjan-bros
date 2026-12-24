#!/usr/bin/env python3
"""Generates the card face textures for the Marriage game.

Run from the project root:  python3 tools/gen_cards.py
Output: assets/cards/*.png  (52 faces, joker, back)
"""
import os
from PIL import Image, ImageDraw, ImageFont

W, H = 200, 290
RADIUS = 18
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "cards")
DEJAVU = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
DEJAVU_BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"

SUITS = [("S", "\u2660", "black"), ("H", "\u2665", "red"),
         ("D", "\u2666", "red"), ("C", "\u2663", "black")]
RANKS = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]

RED = (178, 28, 34, 255)
BLACK = (24, 24, 28, 255)
PAPER = (250, 248, 241, 255)


def font(size, bold=False):
    return ImageFont.truetype(DEJAVU_BOLD if bold else DEJAVU, size)


def base_card():
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # soft border and paper
    d.rounded_rectangle([0, 0, W - 1, H - 1], RADIUS, fill=PAPER, outline=(200, 196, 185, 255), width=2)
    return img, d


def draw_corner(d, rank, suit, color):
    f_rank = font(34, bold=True)
    f_suit = font(30)
    d.text((12, 6), rank, font=f_rank, fill=color)
    d.text((13, 44), suit, font=f_suit, fill=color)
    # bottom-right, rotated by drawing on a flipped copy is more work than
    # it is worth; draw upright at the opposite corner like many digital decks.
    w_rank = d.textlength(rank, font=f_rank)
    d.text((W - 14 - w_rank, H - 46), rank, font=f_rank, fill=color)
    w_suit = d.textlength(suit, font=f_suit)
    d.text((W - 14 - w_suit, H - 82), suit, font=f_suit, fill=color)


def draw_center(d, rank, suit, color):
    big = font(110)
    # centre glyph or letter
    glyph = suit if rank in ("A", "J", "Q", "K") else rank
    f = big if rank in ("A", "J", "Q", "K") else font(84, bold=True)
    w = d.textlength(glyph, font=f)
    d.text(((W - w) / 2, H / 2 - 62), glyph, font=f, fill=color)
    if rank not in ("A", "J", "Q", "K"):
        fs = font(44)
        ws = d.textlength(suit, font=fs)
        d.text(((W - ws) / 2, H / 2 + 28), suit, font=fs, fill=color)


def make_face(rank, suit_symbol, color):
    img, d = base_card()
    draw_corner(d, rank, suit_symbol, color)
    draw_center(d, rank, suit_symbol, color)
    return img


def make_back():
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([0, 0, W - 1, H - 1], RADIUS, fill=(16, 62, 34, 255), outline=(8, 40, 20, 255), width=3)
    # double frame
    d.rounded_rectangle([8, 8, W - 9, H - 9], RADIUS - 6, outline=(212, 178, 82, 255), width=2)
    d.rounded_rectangle([14, 14, W - 15, H - 15], RADIUS - 10, outline=(150, 120, 60, 255), width=1)
    # diamond lattice inside the frame
    step = 24
    for y in range(20, H - 20, step):
        for x in range(20, W - 20, step):
            if (x + y) % (2 * step) == 0:
                d.polygon([(x, y - 4), (x + 4, y), (x, y + 4), (x - 4, y)], fill=(190, 160, 80, 200))
    # central rosette medallion (no letters)
    cx, cy = W / 2, H / 2
    d.ellipse([cx - 40, cy - 40, cx + 40, cy + 40], fill=(16, 62, 34, 255), outline=(212, 178, 82, 255), width=3)
    d.ellipse([cx - 30, cy - 30, cx + 30, cy + 30], outline=(150, 120, 60, 255), width=1)
    for r, colour in ((24, (212, 178, 82, 255)), (14, (190, 160, 80, 255)), (5, (212, 178, 82, 255))):
        d.polygon([(cx, cy - r), (cx + r, cy), (cx, cy + r), (cx - r, cy)], outline=colour, width=2)
    d.polygon([(cx, cy - 8), (cx + 8, cy), (cx, cy + 8), (cx - 8, cy)], fill=(212, 178, 82, 255))
    # corner flourishes
    for ox, oy in ((20, 20), (W - 20, 20), (20, H - 20), (W - 20, H - 20)):
        for r in (10, 5):
            d.ellipse([ox - r, oy - r, ox + r, oy + r], outline=(190, 160, 80, 255), width=1)
    return img


def make_joker():
    img, d = base_card()
    f = font(28, bold=True)
    d.text((10, 8), "JOKER", font=f, fill=(120, 30, 110, 255))
    big = font(96)
    w = d.textlength("\u2605", font=big)
    d.text(((W - w) / 2, H / 2 - 60), "\u2605", font=big, fill=(120, 30, 110, 255))
    f2 = font(24)
    w2 = d.textlength("WILD", font=f2)
    d.text(((W - w2) / 2, H - 52), "WILD", font=f2, fill=(120, 30, 110, 255))
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    for s_code, s_sym, color_name in SUITS:
        color = RED if color_name == "red" else BLACK
        for rank in RANKS:
            make_face(rank, s_sym, color).save(os.path.join(OUT, f"{rank}_{s_code}.png"))
    make_joker().save(os.path.join(OUT, "joker.png"))
    make_back().save(os.path.join(OUT, "back.png"))
    print(f"wrote {len(os.listdir(OUT))} card textures to {os.path.normpath(OUT)}")


if __name__ == "__main__":
    main()
