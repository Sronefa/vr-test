#!/usr/bin/env python3
"""Makes props/filth_pictures.png: two more pictures for the living room of the dollhouse,
and the board behind her collection of nail clippings.

    python3 tools/draw_filth_pictures.py props/filth_pictures.png

The left half on top is a landscape, next to it a close-up, and below them the board."""
import math
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageFont

S = 3  # drawn this much larger, then scaled down
rng = random.Random(11)
LINE = (30, 18, 16)


def ellipse(cx, cy, rx, ry, turn=0.0, n=40, rough=0.0):
    c, s = math.cos(turn), math.sin(turn)
    out = []
    for i in range(n):
        a = i * math.tau / n
        r = 1.0 + rng.uniform(-rough, rough)
        x, y = rx * r * math.cos(a), ry * r * math.sin(a)
        out.append((cx + x * c - y * s, cy + x * s + y * c))
    return out


def vignette(img, power, colour):
    small = Image.new("L", (96, 96))
    small.putdata([int(255 * min(1.0, power * max(0.0, math.hypot(x / 47.5 - 1, y / 47.5 - 1) - 0.45))) for y in range(96) for x in range(96)])
    img.paste(Image.new("RGB", img.size, colour), (0, 0), small.resize(img.size, Image.BICUBIC))
    return img


def grime(img, mask, amount, ink, seed):
    """Blotches of dirt inside a mask."""
    r = random.Random(seed)
    w, h = img.size
    small = Image.new("L", (48, 32))
    small.putdata([r.randint(0, 255) for _ in range(48 * 32)])
    cloud = small.filter(ImageFilter.GaussianBlur(1.3)).resize((w, h), Image.BICUBIC)
    cloud = cloud.point(lambda v: 255 if v > 255 * (1.0 - amount) else 0)
    img.paste(Image.new("RGB", (w, h), ink), (0, 0), ImageChops.multiply(cloud, mask))


def crumb(d, x, y, r):
    d.polygon(ellipse(x + r * 0.25, y + r * 0.62, r * 1.25, r * 0.32), fill=(62, 38, 30))
    d.polygon(ellipse(x, y, r * 1.08, r * 0.86, rng.random(), 11, 0.14), fill=LINE)
    d.polygon(ellipse(x, y, r * 0.94, r * 0.73, 0.2, 11, 0.12), fill=(170, 122, 66))
    d.polygon(ellipse(x - r * 0.2, y - r * 0.24, r * 0.52, r * 0.34, 0.2, 9, 0.14), fill=(214, 170, 104))
    for _ in range(5):
        d.polygon(ellipse(x + rng.uniform(-0.5, 0.5) * r, y + rng.uniform(-0.3, 0.45) * r, r * 0.08, r * 0.06), fill=(108, 70, 40))


def hair(d, points, width, ink=(34, 22, 26)):
    pts = []
    for i in range(41):
        t = i / 40
        u = 1 - t
        pts.append(tuple(u ** 3 * a + 3 * u * u * t * b + 3 * u * t * t * c + t ** 3 * e for a, b, c, e in points))
    d.line(pts, fill=ink, width=int(width), joint="curve")


def shoe(img, x, y, size, turn):
    """A red shoe with a strap. Somebody your size wore it."""
    n = int(size * 3)
    layer = Image.new("RGBA", (n, n))
    d = ImageDraw.Draw(layer)
    c = n / 2

    def at(pts):
        return [(c + px * size, c + py * size) for px, py in pts]

    body = [(-0.5, 0.2), (-0.52, -0.16), (-0.42, -0.24), (-0.22, -0.2), (-0.1, 0.0), (0.12, -0.02), (0.36, 0.0), (0.5, 0.1), (0.52, 0.2)]
    d.line(at(body + body[:1]), fill=LINE, width=int(size * 0.13), joint="curve")
    d.polygon(at(body), fill=(206, 40, 48))
    d.polygon(at([(-0.44, -0.17), (-0.24, -0.15), (-0.12, 0.03), (-0.36, 0.0)]), fill=(70, 14, 24))
    d.polygon(at([(0.16, 0.03), (0.34, 0.05), (0.42, 0.11), (0.2, 0.09)]), fill=(255, 134, 122))
    d.line(at([(-0.27, -0.2), (-0.1, -0.2), (-0.02, -0.02)]), fill=(150, 24, 36), width=int(size * 0.07), joint="curve")
    d.rectangle(at([(-0.54, 0.18), (0.54, 0.27)]), fill=(240, 226, 206))
    layer = layer.rotate(turn, Image.BICUBIC)
    img.paste(layer, (int(x - c), int(y - c)), layer)


def ridges(img, mask, cx, cy, step, ink, squash=0.6, width=S):
    """The lines of a skin, seen from very near."""
    lines = Image.new("L", img.size)
    d = ImageDraw.Draw(lines)
    far = int(math.hypot(*img.size) / step) + 2
    for i in range(1, far):
        r = i * step
        d.polygon(ellipse(cx, cy, r, r * squash, 0.1, 64, 0.004), outline=190, width=width)
    for _ in range(int(far * 9)):  # worn away here and there
        x, y = rng.uniform(0, img.size[0]), rng.uniform(0, img.size[1])
        d.polygon(ellipse(x, y, step * 1.1, step * 0.6), fill=0)
    img.paste(Image.new("RGB", img.size, ink), (0, 0), ImageChops.multiply(lines, mask))


def landscape(w, h):
    """Hills under a brown sky. Then you see what the hills are."""
    img = Image.new("RGB", (w, h), (150, 118, 62))
    d = ImageDraw.Draw(img)
    for i in range(6):
        d.rectangle([0, h * 0.07 * i, w, h * 0.07 * (i + 1)], fill=(84 + 15 * i, 62 + 13 * i, 44 + 5 * i))
    hills = [  # height of its edge at the left, middle and right, and its skin
        ((0.34, 0.2, 0.4), (150, 104, 82), (118, 76, 62), 0.5),
        ((0.3, 0.52, 0.36), (178, 126, 98), (130, 84, 66), 0.56),
        ((0.66, 0.5, 0.62), (204, 150, 118), (150, 98, 76), 0.52),
        ((0.72, 0.84, 0.7), (222, 170, 134), (166, 112, 86), 0.5),
    ]
    for n, (edge, skin, ink, dirt) in enumerate(hills):
        a, b, c = edge
        top = []
        for i in range(241):
            t = i / 240
            y = (1 - t) ** 2 * a + 2 * t * (1 - t) * (2 * b - (a + c) / 2) + t * t * c
            y += 0.012 * math.sin(t * 19 + n * 2)
            if n == 0:  # five round ones in a row, on the horizon
                y = 0.42
                for x, r, up in ((0.17, 0.115, 0.3), (0.37, 0.085, 0.25), (0.53, 0.075, 0.22), (0.67, 0.065, 0.19), (0.79, 0.055, 0.15)):
                    y = min(y, 0.42 - up * math.sqrt(max(0.0, 1 - ((t - x) / r) ** 2)))
            top.append((t * w, h * y))
        mask = Image.new("L", (w, h))
        ImageDraw.Draw(mask).polygon(top + [(w, h), (0, h)], fill=255)
        img.paste(Image.new("RGB", (w, h), skin), (0, 0), mask)
        ridges(img, mask, w * (0.25 + 0.5 * (n % 2)), h * (1.0 + 0.1 * n), S * (5 + 2 * n), ink)
        grime(img, mask, dirt, (92, 66, 54), 20 + n)
        grime(img, mask, dirt * 0.62, (58, 40, 36), 40 + n)
        d = ImageDraw.Draw(img)
        d.line(top, fill=LINE, width=2 * S, joint="curve")
        for _ in range(3 + 2 * n):
            t = rng.random()
            y = top[int(t * 240)][1] + h * rng.uniform(0.02, 0.16)
            crumb(d, t * w, y, h * rng.uniform(0.008, 0.016) * (1 + n))
    # Cracks as deep as canyons.
    for x, y, long in ((0.12, 0.8, 0.2), (0.3, 0.93, 0.16), (0.76, 0.86, 0.2)):
        pts = [(w * (x + long * i / 9), h * (y + 0.03 * math.sin(i * 1.7) + 0.01 * i)) for i in range(10)]
        d.line(pts, fill=(84, 40, 36), width=6 * S, joint="curve")
        d.line(pts, fill=(28, 12, 14), width=3 * S, joint="curve")
    hair(d, ((w * 0.02, w * 0.3, w * 0.36, w * 0.63), (h * 0.62, h * 0.36, h * 0.92, h * 0.6)), 2.4 * S)
    hair(d, ((w * 0.98, w * 0.72, w * 0.9, w * 0.52), (h * 0.5, h * 0.44, h * 0.86, h * 0.97)), 3 * S)
    # Lint, and what somebody lost there.
    for _ in range(26):
        x, y = w * 0.86 + rng.gauss(0, w * 0.03), h * 0.77 + rng.gauss(0, h * 0.03)
        hair(d, ((x, x + 40, x - 50, x + 30), (y, y - 40, y + 30, y + 20)), S, rng.choice([(126, 134, 156), (92, 98, 122), (160, 160, 176)]))
    d.polygon(ellipse(w * 0.44, h * 0.8, w * 0.062, h * 0.032, 0.0, 24, 0.08), fill=(44, 28, 28))
    shoe(img, w * 0.44, h * 0.758, h * 0.135, 14)
    return vignette(img, 0.75, (24, 12, 14))


def between(w, h):
    """Much too near. Two toes, and what got stuck between them."""
    img = Image.new("RGB", (w, h), (22, 10, 14))
    for n, (x, y, rx, ry, turn, skin) in enumerate((
            (0.99, 0.16, 0.44, 0.3, 0.3, (138, 92, 76)), (0.05, 0.3, 0.55, 0.42, -0.2, (180, 126, 102)),
            (1.02, 0.68, 0.53, 0.42, 0.15, (192, 136, 108)), (0.12, 1.12, 0.62, 0.36, 0.1, (150, 100, 82)))):
        mask = Image.new("L", (w, h))
        shape = ellipse(w * x, h * y, w * rx, h * ry, turn, 60)
        ImageDraw.Draw(mask).polygon(shape, fill=255)
        img.paste(Image.new("RGB", (w, h), skin), (0, 0), mask)
        ridges(img, mask, w * x, h * y, S * 8, tuple(int(v * 0.72) for v in skin), 1.0)
        grime(img, mask, 0.56, (98, 70, 58), 70 + n)
        grime(img, mask, 0.4, (54, 38, 36), 80 + n)
        d = ImageDraw.Draw(img)
        # A black crust along the edge.
        for px, py in shape:
            for _ in range(3):
                d.polygon(ellipse(px + rng.gauss(0, 10), py + rng.gauss(0, 10), rng.uniform(4, 22), rng.uniform(4, 15), rng.random(), 9, 0.2), fill=rng.choice([(34, 22, 22), (50, 34, 30), (70, 50, 38)]))
    for _ in range(60):
        x, y = w * 0.55 + rng.gauss(0, w * 0.06), h * 0.72 + rng.gauss(0, h * 0.06)
        hair(d, ((x, x + 50, x - 60, x + 30), (y, y - 50, y + 40, y + 30)), S, rng.choice([(110, 116, 138), (76, 80, 102), (146, 146, 160)]))
    for x, y, r in ((0.6, 0.27, 0.05), (0.42, 0.79, 0.035), (0.2, 0.5, 0.028), (0.84, 0.86, 0.04), (0.3, 0.17, 0.022)):
        crumb(d, w * x, h * y, w * r)
    shoe(img, w * 0.545, h * 0.545, w * 0.2, 68)
    d = ImageDraw.Draw(img)
    hair(d, ((w * 0.1, w * 0.7, w * 0.3, w * 0.95), (h * 0.02, h * 0.3, h * 0.6, h * 0.95)), 2.6 * S)
    return vignette(img, 0.8, (12, 4, 8))


DATES = ["3 Jan", "19 Jan", "8 Feb", "24 Feb", "15 Mar", "2 Apr", "27 Apr", "11 May", "6 Jun", "30 Jun", "21 Jul", "you?"]


def board(w, h):
    """Four by three places with a date under each, in her handwriting. The last one is free."""
    img = Image.new("RGB", (w, h), (150, 136, 110))
    d = ImageDraw.Draw(img)
    for _ in range(900):
        x, y = rng.uniform(0, w), rng.uniform(0, h)
        d.line([(x, y), (x + rng.uniform(-30, 30), y + rng.uniform(-5, 5))], fill=rng.choice([(160, 146, 116), (182, 170, 144)]), width=S)
    font = ImageFont.load_default(15 * S)
    for i, date in enumerate(DATES):
        x, y = w * (i % 4 + 0.5) / 4, h * (i // 4 + 0.5) / 3
        for r in (30, 20, 12):  # what they sweated into the paper
            if date != "you?":
                v = 30 - r
                d.polygon(ellipse(x, y - h * 0.03, r * 1.5 * S, r * 0.9 * S, 0.0, 24, 0.06), fill=(164 - v, 140 - v, 92 - v))
        slip = Image.new("RGBA", (76 * S, 24 * S), (206, 200, 184))
        s = ImageDraw.Draw(slip)
        s.rectangle([0, 0, 76 * S - 1, 24 * S - 1], outline=(150, 128, 96), width=S)
        s.text((38 * S, 12 * S), date, font=font, fill=(176, 30, 44) if date == "you?" else (52, 44, 84), anchor="mm")
        slip = slip.rotate(rng.uniform(-4, 4), Image.BICUBIC, expand=True)
        img.paste(slip, (int(x - slip.width / 2), int(y + h * 0.075)), slip)
    return vignette(img, 0.35, (96, 68, 40))


def main(out):
    sheet = Image.new("RGB", (1152, 768))
    for draw, w, h, at in ((landscape, 576, 384, (0, 0)), (between, 288, 384, (576, 0)), (board, 576, 384, (0, 384))):
        sheet.paste(draw(w * S, h * S).resize((w, h), Image.LANCZOS), at)
    # The light in that room swallows a third of it.
    ImageEnhance.Brightness(sheet).enhance(1.6).save(out)


main(sys.argv[1])
