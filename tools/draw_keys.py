#!/usr/bin/env python3
"""Makes props/keys.png, what is written on the keys: python3 tools/draw_keys.py props/keys.png

12 by 12 cells: every ASCII sign from ! to ~, the accents, then backspace, enter, shift,
the two layouts and an empty one. scripts/keys.gd counts the same way."""
import sys
from PIL import Image, ImageDraw, ImageFont

CELL, SIDE, S = 48, 12, 4
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
signs = [chr(c) for c in range(33, 127)] + list("éèêàâçùûîô") + ["back", "enter", "shift", "AZ", "QW", ""]
big = CELL * S
img = Image.new("RGB", (big * SIDE, big * SIDE), "#3a3350")
d = ImageDraw.Draw(img)
ink = "#fff3dc"
for i, sign in enumerate(signs):
    x, y = (i % SIDE + 0.5) * big, (i // SIDE + 0.5) * big
    u = big / 10
    if sign == "back":
        d.polygon([(x - 3.4 * u, y), (x - 1.4 * u, y - 2 * u), (x + 3.2 * u, y - 2 * u), (x + 3.2 * u, y + 2 * u), (x - 1.4 * u, y + 2 * u)], fill=ink)
        for s in (-1, 1):
            d.line([(x + 0.1 * u, y - s * u), (x + 2.1 * u, y + s * u)], fill="#3a3350", width=int(0.6 * u))
    elif sign == "enter":
        d.line([(x + 2.8 * u, y - 2.2 * u), (x + 2.8 * u, y + 0.8 * u), (x - 1.5 * u, y + 0.8 * u)], fill=ink, width=int(0.9 * u))
        d.polygon([(x - 3.4 * u, y + 0.8 * u), (x - 1.2 * u, y - 1 * u), (x - 1.2 * u, y + 2.6 * u)], fill=ink)
    elif sign == "shift":
        d.polygon([(x, y - 3 * u), (x + 3 * u, y), (x + 1.4 * u, y), (x + 1.4 * u, y + 2.6 * u), (x - 1.4 * u, y + 2.6 * u), (x - 1.4 * u, y), (x - 3 * u, y)], fill=ink)
    elif sign:
        font = ImageFont.truetype(FONT, int((3.6 if len(sign) > 1 else 6.0) * u))
        # On one line, so that a comma stays low.
        d.text((x, y + 2.1 * u), sign, font=font, fill=ink, anchor="ms")
img.resize((CELL * SIDE, CELL * SIDE), Image.LANCZOS).save(sys.argv[1])
