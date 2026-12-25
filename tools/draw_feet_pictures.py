#!/usr/bin/env python3
"""Draws props/feet_pictures.png, the pictures in the living room of the dollhouse."""
import math
import random
import sys

from PIL import Image, ImageDraw, ImageFilter

S = 3  # drawn this much larger, then scaled down
W, H = 1152, 768
SKIN, PAD, LINE = (255, 214, 190), (255, 168, 156), (122, 62, 66)
DIRT = (92, 70, 58)
rng = random.Random(4)


def blob(draw, pts, fill):
    draw.polygon(pts, fill=fill)


def ellipse(cx, cy, rx, ry, turn=0.0, n=60):
    c, s = math.cos(turn), math.sin(turn)
    return [(cx + rx * math.cos(a) * c - ry * math.sin(a) * s, cy + rx * math.cos(a) * s + ry * math.sin(a) * c)
            for a in (i * math.tau / n for i in range(n))]


# In units of a foot 10 long, toes up, big toe on the left.
TOES = [(-1.25, -4.55, 0.78, 0.95, -0.1), (0.0, -4.75, 0.5, 0.72, 0.0), (0.85, -4.35, 0.44, 0.62, 0.1), (1.55, -3.8, 0.4, 0.54, 0.2), (2.1, -3.1, 0.36, 0.46, 0.35)]
OUTLINE = [(-1.0, 4.9), (0.2, 5.1), (1.15, 4.6), (1.5, 3.5), (1.55, 1.8), (1.85, 0.0), (2.3, -1.6), (2.2, -2.9), (1.2, -3.8), (-0.4, -4.1),
           (-1.7, -3.9), (-2.1, -2.8), (-1.9, -1.4), (-0.95, 0.2), (-0.75, 1.8), (-1.25, 3.2), (-1.5, 4.2)]


def smooth(pts, n=12):
    out = []
    for i in range(len(pts)):
        p = [pts[(i + k) % len(pts)] for k in (-1, 0, 1, 2)]
        for j in range(n):
            t = j / n
            out.append(tuple(0.5 * (2 * p[1][a] + (p[2][a] - p[0][a]) * t + (2 * p[0][a] - 5 * p[1][a] + 4 * p[2][a] - p[3][a]) * t * t
                                    + (3 * p[1][a] - p[0][a] - 3 * p[2][a] + p[3][a]) * t ** 3) for a in (0, 1)))
    return out


def sole(img, cx, cy, size, turn=0.0, mirror=1, dirt=0.0, ink=None):
    """`ink` prints it in one colour instead, like a footprint."""
    u = size / 10.0
    c, s = math.cos(turn), math.sin(turn)

    def at(pts):
        return [(cx + (x * mirror * c - y * s) * u, cy + (x * mirror * s + y * c) * u) for x, y in pts]

    d = ImageDraw.Draw(img)
    if ink:
        d.polygon(at(ellipse(0.1, -2.6, 2.0, 1.25, 0.15)), fill=ink)
        d.polygon(at(ellipse(0.0, 3.7, 1.15, 1.25)), fill=ink)
        d.polygon(at(ellipse(1.15, 0.7, 0.5, 2.6, 0.08)), fill=ink)
        for x, y, rx, ry, a in TOES:
            d.polygon(at(ellipse(x, y - 0.25, rx * 0.85, ry * 0.8, a)), fill=ink)
        return
    grow = 1.0 + 0.9 / 10
    d.polygon(at([(x * grow, y * 1.035) for x, y in smooth(OUTLINE)]), fill=LINE)
    for x, y, rx, ry, a in TOES:
        d.polygon(at(ellipse(x, y, rx + 0.16, ry + 0.16, a)), fill=LINE)
    d.polygon(at(smooth(OUTLINE)), fill=SKIN)
    for x, y, rx, ry, a in TOES:
        d.polygon(at(ellipse(x, y, rx, ry, a)), fill=SKIN)
        d.polygon(at(ellipse(x, y - 0.1, rx * 0.68, ry * 0.62, a)), fill=PAD)
    d.polygon(at(ellipse(0.1, -2.5, 1.75, 0.95, 0.15)), fill=PAD)
    d.polygon(at(ellipse(0.0, 3.75, 0.95, 0.95)), fill=PAD)
    for y, w in ((-1.0, 1.2), (0.3, 0.8)):
        d.line(at([(-w + 0.4 + i * 0.2 * w, y + 0.22 * math.sin(i * 0.5)) for i in range(9)]), fill=(226, 150, 140), width=int(0.09 * u))
    if dirt:
        mask = Image.new("L", img.size)
        m = ImageDraw.Draw(mask)
        places = [(0.1, -2.6, 1.9, 1.1), (0.0, 3.8, 1.1, 1.1), (1.2, 0.6, 0.35, 2.4)] + [(x, y, rx * 0.8, ry * 0.8) for x, y, rx, ry, _ in TOES]
        for x, y, rx, ry in places:
            for _ in range(int(26 * dirt)):
                a, r = rng.random() * math.tau, math.sqrt(rng.random())
                q = rng.uniform(0.05, 0.3)
                m.polygon(at(ellipse(x + math.cos(a) * r * rx, y + math.sin(a) * r * ry, q, q * rng.uniform(0.5, 1), rng.random() * 3)), fill=int(90 + 110 * dirt))
        mask = mask.filter(ImageFilter.GaussianBlur(0.06 * u))
        img.paste(Image.new("RGB", img.size, DIRT), (0, 0), mask)


def rays(img, a, b, n=14):
    img.paste(a, (0, 0) + img.size)
    d = ImageDraw.Draw(img)
    cx, cy, r = img.width / 2, img.height * 0.55, img.width
    for i in range(n):
        t = i * math.tau / n
        d.polygon([(cx, cy), (cx + r * math.cos(t), cy + r * math.sin(t)), (cx + r * math.cos(t + math.pi / n), cy + r * math.sin(t + math.pi / n))], fill=b)


def panel(w, h, colour):
    return Image.new("RGB", (w * S, h * S), colour)


def main(out):
    sheet = Image.new("RGB", (W, H))

    def add(img, x, y):
        sheet.paste(img.resize((img.width // S, img.height // S), Image.LANCZOS), (x, y))

    # The biggest: both soles, right in your face.
    p = panel(576, 384, (0, 0, 0))
    rays(p, (122, 60, 104), (150, 78, 124))
    sole(p, 190 * S, 205 * S, 330 * S, -0.12, -1, 0.45)
    sole(p, 386 * S, 205 * S, 330 * S, 0.12, 1, 0.45)
    add(p, 0, 0)
    # One after a day on the kitchen floor.
    p = panel(288, 384, (238, 200, 120))
    sole(p, 140 * S, 200 * S, 320 * S, 0.06, 1, 1.0)
    add(p, 576, 0)
    # A print on paper.
    p = panel(288, 384, (246, 238, 220))
    sole(p, 146 * S, 206 * S, 310 * S, -0.08, -1, ink=(84, 60, 58))
    add(p, 864, 0)
    # A row of footprints, coming closer.
    p = panel(576, 384, (196, 222, 226))
    for i, (x, y, size) in enumerate(((70, 262, 105), (185, 128, 140), (330, 280, 180), (482, 122, 220))):
        sole(p, x * S, y * S, size * S, math.pi / 2, -1 if i % 2 else 1, ink=(118, 84, 74))
    add(p, 0, 384)
    # Toes only, far too close.
    p = panel(576, 384, (92, 128, 160))
    sole(p, 300 * S, 520 * S, 900 * S, 0.1, 1, 0.6)
    add(p, 576, 384)
    sheet.save(out)


main(sys.argv[1])
