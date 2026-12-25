#!/usr/bin/env python3
"""Makes props/tv_shows.png: what is on the television in the dollhouse, 4 by 3 small frames.

    python3 tools/draw_tv_shows.py props/tv_shows.png

Row by row: a cartoon (4), the news (2) and the shopping channel (4), and the face in the noise."""
import math
import sys

from PIL import Image, ImageDraw, ImageFont

S = 4
W, H = 192, 144
INK = (32, 24, 40)


def pen(w, h, colour):
    img = Image.new("RGB", (w * S, h * S), colour)
    return img, ImageDraw.Draw(img)


def sc(pts):
    return [(x * S, y * S) for x, y in pts]


def ball(d, x, y, rx, ry, fill, line=2):
    d.ellipse([(x - rx) * S, (y - ry) * S, (x + rx) * S, (y + ry) * S], fill=fill, outline=INK if line else None, width=line * S)


def box(d, x0, y0, x1, y1, fill, line=2):
    d.rectangle([x0 * S, y0 * S, x1 * S, y1 * S], fill=fill, outline=INK if line else None, width=max(line, 1) * S)


def text(d, x, y, what, size, fill, stroke=0):
    d.text((x * S, y * S), what, font=ImageFont.load_default(size * S), fill=fill, anchor="mm", stroke_width=stroke * S, stroke_fill=INK)


def cartoon(n):
    """The brave crumb runs from the broom, for ever."""
    img, d = pen(W, H, (122, 208, 236))
    for i in range(5):
        x = (i * 56 - n * 14) % 280 - 40
        ball(d, x, 34 + 9 * (i % 2), 19, 9, (240, 250, 255), 0)
        box(d, x - 4, 84, x + 26, 104, (246, 170, 120), 0)
    box(d, 0, 104, W, H, (240, 214, 130), 0)
    for i in range(6):
        x = (i * 44 - n * 11) % 264 - 30
        d.line(sc([(x, 122), (x + 18, 122)]), fill=(206, 170, 92), width=3 * S)
    up = [0, -7, 0, -4][n]
    # The broom, with teeth.
    lean = [0, 6, 10, 5][n]
    d.line(sc([(18 + lean, 0), (40 + lean, 66)]), fill=INK, width=11 * S)
    d.line(sc([(18 + lean, 0), (40 + lean, 66)]), fill=(196, 130, 74), width=7 * S)
    d.polygon(sc([(20 + lean, 62), (62 + lean, 62), (76 + lean, 114), (8 + lean, 114)]), fill=(232, 92, 92), outline=INK, width=2 * S)
    for s in (0, 1):
        ball(d, 34 + lean + 17 * s, 76, 6, 7, (255, 255, 255))
        ball(d, 36 + lean + 17 * s, 78, 2, 3, INK, 0)
    d.polygon(sc([(22 + lean, 92), (64 + lean, 92), (59 + lean, 108), (28 + lean, 108)]), fill=(70, 14, 30))
    for i in range(5):
        d.polygon(sc([(24 + lean + i * 8, 92), (31 + lean + i * 8, 92), (27 + lean + i * 8, 99)]), fill=(255, 255, 255))
    # The crumb, with legs.
    x, y = 134, 82 + up
    for s in (0, 1):
        a = math.sin(n * math.pi / 2 + s * math.pi) * 15
        d.line(sc([(x - 6 + 12 * s, y + 18), (x - 6 + 12 * s + a, y + 34 - abs(a) * 0.4)]), fill=INK, width=4 * S)
        ball(d, x - 3 + 12 * s + a, y + 35 - abs(a) * 0.4, 7, 4, (206, 40, 48))
        d.line(sc([(x - 20 + 40 * s, y), (x - 32 + 62 * s, y - 13 + up)]), fill=INK, width=3 * S)
    pts = [(x + (24 + 3 * (i % 3)) * math.cos(i * math.tau / 11), y + (21 + 2 * (i % 2)) * math.sin(i * math.tau / 11)) for i in range(11)]
    d.polygon(sc(pts), fill=(236, 184, 100), outline=INK, width=2 * S)
    for s in (0, 1):
        ball(d, x - 7 + 15 * s, y - 5, 6, 8, (255, 255, 255))
        ball(d, x - 9 + 15 * s, y - 4, 2.4, 3.4, INK, 0)
    ball(d, x + 1, y + 11, 6, 3 + 2 * (n % 2), (120, 30, 40))
    return img


def person(d, x, y, u, coat, line=2):
    box(d, x - 5 * u, y - 14 * u, x + 5 * u, y, coat, line)
    ball(d, x, y - 20 * u, 6 * u, 6.5 * u, (250, 220, 196), line)


def news(n):
    img, d = pen(W, H, (44, 70, 128))
    for i in range(9):
        d.line(sc([(0, i * 16), (W, i * 16 - 30)]), fill=(56, 88, 154), width=4 * S)
    # What they are looking for, next to a ruler.
    box(d, 104, 14, 180, 84, (232, 224, 204))
    person(d, 136, 74, 1.5, (206, 40, 48))
    text(d, 136, 43, "?", 16, INK)
    box(d, 160, 20, 172, 78, (255, 214, 92))
    for i in range(8):
        d.line(sc([(160, 24 + i * 7), (165 + 3 * (i % 2), 24 + i * 7)]), fill=INK, width=S)
    # The newsreader has buttons for eyes.
    d.pieslice([20 * S, 66 * S, 88 * S, 150 * S], 180, 360, fill=(126, 74, 154), outline=INK, width=2 * S)
    ball(d, 54, 45, 24, 25, (122, 74, 44))
    ball(d, 54, 50, 20, 21, (243, 217, 189))
    for s in (0, 1):
        ball(d, 46 + 16 * s, 47, 4.4, 4.4, INK, 0)
        ball(d, 45 + 16 * s, 46, 1.1, 1.1, (243, 217, 189), 0)
        ball(d, 47 + 16 * s, 48, 1.1, 1.1, (243, 217, 189), 0)
    ball(d, 54, 61, 6, 1 + 4 * n, (120, 30, 40))
    box(d, 0, 98, W, H, (120, 70, 48))
    box(d, 0, 94, W, 116, (214, 36, 48))
    text(d, W / 2, 105, "MISSING", 15, (255, 255, 255))
    return img


def star(d, x, y, r, fill):
    d.polygon(sc([(x + r * (1 if i % 2 else 0.74) * math.cos(i * math.tau / 24), y + r * (1 if i % 2 else 0.74) * math.sin(i * math.tau / 24)) for i in range(24)]), fill=fill, outline=INK, width=S)


def shop(n):
    img, d = pen(W, H, [(255, 158, 186), (150, 214, 200), (255, 208, 110), (40, 20, 48)][n])
    for i in range(16):
        a, b = i * math.tau / 16, (i + 0.5) * math.tau / 16
        d.polygon(sc([(84, 78), (84 + 200 * math.cos(a), 78 + 200 * math.sin(a)), (84 + 200 * math.cos(b), 78 + 200 * math.sin(b))]),
                  fill=[(255, 178, 202), (172, 228, 216), (255, 222, 142), (86, 24, 52)][n])
    ball(d, 84, 116, 66, 13, (250, 244, 236))
    if n == 0:  # a bed
        box(d, 40, 62, 48, 112, (196, 130, 74))
        box(d, 44, 90, 128, 106, (196, 130, 74))
        box(d, 46, 80, 126, 94, (232, 92, 130))
        box(d, 50, 72, 72, 84, (255, 250, 240))
    elif n == 1:  # a bucket and a toothbrush, for cleaning up after her
        d.polygon(sc([(50, 66), (94, 66), (88, 114), (56, 114)]), fill=(232, 92, 92), outline=INK, width=2 * S)
        d.arc([50 * S, 44 * S, 94 * S, 88 * S], 180, 360, fill=INK, width=2 * S)
        box(d, 108, 50, 114, 114, (90, 140, 220))
        box(d, 114, 50, 124, 68, (255, 255, 255))
    elif n == 2:  # a cage
        box(d, 52, 104, 116, 112, (150, 156, 176))
        d.pieslice([52 * S, 40 * S, 116 * S, 104 * S], 180, 360, fill=None, outline=INK, width=3 * S)
        for i in range(7):
            x = 53 + i * 10.4
            d.line(sc([(x, 72 - 26 * math.sqrt(max(0, 1 - ((x - 84) / 32) ** 2))), (x, 104)]), fill=INK, width=2 * S)
    else:  # you
        person(d, 84, 112, 2.3, (90, 140, 220))
        for s in (0, 1):
            ball(d, 79 + 10 * s, 65, 2, 3, INK, 0)
        ball(d, 84, 74, 3, 3, (120, 30, 40), 0)
    star(d, 154, 40, 32, (255, 240, 90))
    text(d, 154, 40, ["9 crumbs", "3 crumbs", "5 crumbs", "FREE"][n], [11, 11, 11, 17][n], (206, 40, 48))
    return img


def face():
    """Only in grey: the shader hides it in the noise."""
    img, d = pen(W, H, (0, 0, 0))
    for r in range(56, 20, -4):
        v = int((56 - r) * 2.6)
        ball(d, 96, 74, r, r * 1.18, (v, v, v), 0)
    for s in (0, 1):
        ball(d, 76 + 40 * s, 62, 12, 8, (250, 250, 250), 0)
        ball(d, 76 + 40 * s, 62, 4.5, 7, (0, 0, 0), 0)
    d.pieslice([60 * S, 62 * S, 132 * S, 120 * S], 8, 172, fill=(250, 250, 250))
    for i in range(9):
        d.line(sc([(64 + i * 8, 84), (64 + i * 8, 122)]), fill=(0, 0, 0), width=S)
    return img


sheet = Image.new("RGB", (W * 4, H * 3))
for i, img in enumerate([cartoon(n) for n in range(4)] + [news(0), news(1), shop(0), shop(1), shop(2), shop(3), face()]):
    sheet.paste(img.resize((W, H), Image.LANCZOS), (i % 4 * W, i // 4 * H))
sheet.save(sys.argv[1])
