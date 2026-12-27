#!/usr/bin/env python3
"""Makes props/clock_dial.png, the face of every clock in the house, without its hands.

    python3 tools/draw_clock.py props/clock_dial.png"""
import math
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

S, SIZE = 4, 512
N = S * SIZE
C = N / 2
INK, SOFT, RED = "#3a2c44", "#a894a8", "#e0405a"
BOLD = "/usr/share/fonts/opentype/inter/InterDisplay-ExtraBold.otf"
THIN = "/usr/share/fonts/opentype/inter/InterDisplay-MediumItalic.otf"


def at(turn, out):
    return C + math.sin(turn * math.tau) * out * C, C - math.cos(turn * math.tau) * out * C


def ring(d, out, width, ink):
    r = out * C
    d.ellipse([C - r, C - r, C + r, C + r], outline=ink, width=int(width * C))


img = Image.new("RGB", (N, N), "#fff7e8")
d = ImageDraw.Draw(img)
# The middle is a little darker, with fine rings pressed into the card.
d.ellipse([C * 0.5, C * 0.5, C * 1.5, C * 1.5], fill="#fbeeda")
for i in range(12):
    ring(d, 0.5 - i * 0.035, 0.004, "#f1e0c8")
ring(d, 0.5, 0.012, "#e3cdb4")
ring(d, 0.97, 0.012, SOFT)
ring(d, 0.87, 0.006, SOFT)
for m in range(60):
    five = m % 5 == 0
    d.line([at(m / 60, 0.87), at(m / 60, 0.965)], fill=INK if five else SOFT, width=int((0.03 if five else 0.012) * C))
font = ImageFont.truetype(BOLD, int(0.2 * C))
for h in range(1, 13):
    x, y = at(h / 12, 0.715)
    d.text((x, y), str(h), font=font, fill=RED if h == 12 else INK, anchor="mm")
d.text((C, C * 0.66), "BigShop", font=ImageFont.truetype(THIN, int(0.09 * C)), fill="#8d7488", anchor="mm")
d.text((C, C * 1.31), "QUARTZ", font=ImageFont.truetype(BOLD, int(0.042 * C)), fill=SOFT, anchor="mm")
# The rim throws a shadow on it from above, and it has yellowed towards the edge.
shade = Image.new("L", (N, N), 0)
s = ImageDraw.Draw(shade)
s.ellipse([0, 0.05 * C, N, N + 0.05 * C], fill=255)
shade = shade.filter(ImageFilter.GaussianBlur(0.035 * C))
img = Image.composite(img, ImageChops.multiply(img, Image.new("RGB", (N, N), "#c3a5b4")), shade)
img.resize((SIZE, SIZE), Image.LANCZOS).save(sys.argv[1])
