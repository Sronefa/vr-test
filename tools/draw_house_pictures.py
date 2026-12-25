#!/usr/bin/env python3
"""Makes props/house_pictures.png, the pictures in the living room of the dollhouse.

    python3 tools/draw_house_pictures.py props/house_pictures.png

The scenes with her in them are taken in the game itself (tools/house_pictures/) and
graded here. The footprints and the boots are drawn."""
import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageOps

S = 3  # drawn this much larger, then scaled down
W, H = 1152, 1152
SHOTS = Path(__file__).parent / "house_pictures"
rng = random.Random(4)


def ellipse(cx, cy, rx, ry, turn=0.0, n=48):
    c, s = math.cos(turn), math.sin(turn)
    return [(cx + rx * math.cos(a) * c - ry * math.sin(a) * s, cy + rx * math.cos(a) * s + ry * math.sin(a) * c)
            for a in (i * math.tau / n for i in range(n))]


def vignette(img, power, colour=(8, 2, 12)):
    small = Image.new("L", (96, 96))
    small.putdata([int(255 * min(1.0, power * max(0.0, math.hypot(x / 47.5 - 1, y / 47.5 - 1) - 0.45))) for y in range(96) for x in range(96)])
    out = img.copy()
    out.paste(Image.new("RGB", img.size, colour), (0, 0), small.resize(img.size, Image.BICUBIC))
    return out


def graded(name, box, size, dark, mid, light, keep=0.35):
    """Three inks over the shades of a shot, with some of its own colour left."""
    shot = Image.open(SHOTS / (name + ".jpg")).convert("RGB").crop(box).resize(size, Image.LANCZOS)
    inks = ImageOps.colorize(ImageOps.autocontrast(shot.convert("L"), 1), dark, light, mid)
    return ImageOps.posterize(Image.blend(inks, ImageChops.multiply(shot, inks), keep), 5)


def footprint(d, cx, cy, size, mirror, ink):
    """Its toes point at you."""
    u = size / 10.0

    def at(pts):  # seen from low down, so squashed
        return [(cx + x * mirror * u, cy - y * 0.62 * u) for x, y in pts]

    d.polygon(at(ellipse(0.1, -2.6, 2.0, 1.25, 0.15)), fill=ink)
    d.polygon(at(ellipse(0.0, 3.7, 1.15, 1.25)), fill=ink)
    d.polygon(at(ellipse(1.15, 0.7, 0.5, 2.6, 0.08)), fill=ink)
    for x, y, rx, ry in ((-1.25, -4.8, 0.66, 0.76), (0.0, -4.95, 0.42, 0.57), (0.85, -4.6, 0.37, 0.5), (1.55, -4.0, 0.34, 0.43), (2.1, -3.3, 0.3, 0.37)):
        d.polygon(at(ellipse(x, y, rx, ry)), fill=ink)


def prints(w, h):
    """Black prints down a red hall. They stop right in front of you."""
    img = Image.new("RGB", (w, h), (70, 16, 30))
    d = ImageDraw.Draw(img)
    far, top = w * 0.5, h * 0.3
    d.polygon([(0, h), (w, h), (far + w * 0.09, top), (far - w * 0.09, top)], fill=(176, 58, 52))
    for i in range(-7, 8):
        d.line([(far + i * w * 0.0129, top), (far + i * w * 0.16, h)], fill=(140, 40, 44), width=S)
    d.polygon([(0, 0), (w, 0), (far + w * 0.09, h * 0.1), (far - w * 0.09, h * 0.1)], fill=(38, 8, 20))
    d.rectangle([far - w * 0.09, h * 0.1, far + w * 0.09, top], fill=(14, 3, 10))
    # A door that stands open, and what is behind it.
    for s in (-1, 1):
        d.polygon(ellipse(far + s * w * 0.013, h * 0.155, w * 0.006, h * 0.008), fill=(255, 226, 120))
    for i in range(7):
        t = (i / 6) ** 1.9
        y = top + h * 0.02 + t * (h * 0.56)
        footprint(d, far + (-1 if i % 2 else 1) * w * (0.018 + 0.13 * t), y, h * (0.05 + 0.62 * t), -1 if i % 2 else 1, (18, 4, 10))
    # Someone your size, with nowhere left to go.
    x, y = w * 0.5, h * 0.965
    d.polygon(ellipse(x, y, h * 0.035, h * 0.008), fill=(60, 12, 20))
    d.polygon([(x - h * 0.016, y), (x + h * 0.016, y), (x + h * 0.01, y - h * 0.05), (x - h * 0.01, y - h * 0.05)], fill=(240, 226, 214))
    d.polygon(ellipse(x, y - h * 0.062, h * 0.014, h * 0.014), fill=(240, 226, 214))
    return vignette(img, 0.7)


def boots(w, h):
    """A family portrait: her boots, and the smallest of the family."""
    img = Image.new("RGB", (w, h), (206, 166, 104))
    d = ImageDraw.Draw(img)
    for i in range(12):
        d.rectangle([i * w / 12, 0, (i + 0.5) * w / 12, h * 0.78], fill=(194, 150, 92))
    d.rectangle([0, h * 0.78, w, h], fill=(108, 60, 46))
    d.polygon([(w * 0.02, h * 0.99), (w * 0.98, h * 0.99), (w * 0.86, h * 0.8), (w * 0.12, h * 0.8)], fill=(58, 28, 32))
    leather, shine, sole, line = (52, 44, 62), (98, 86, 116), (26, 20, 30), (16, 10, 18)
    for s in (-1, 1):
        def at(pts, grow=0.0):
            return [(w * (0.5 + s * (0.235 + x + (grow if x > 0 else -grow))), h * y) for x, y in pts]
        shaft = [(-0.12, -0.02), (0.13, -0.02), (0.12, 0.5), (0.15, 0.68), (0.2, 0.8), (0.19, 0.88), (-0.13, 0.88), (-0.14, 0.72), (-0.1, 0.5)]
        d.polygon(at(shaft, 0.014), fill=line)
        d.polygon(at(shaft), fill=leather)
        d.polygon(at([(0.05, 0), (0.09, 0), (0.08, 0.5), (0.12, 0.7), (0.08, 0.72), (0.045, 0.5)]), fill=shine)
        d.polygon(at([(-0.15, 0.87), (0.215, 0.87), (0.21, 0.93), (-0.145, 0.93)]), fill=sole)
        for i in range(7):
            y = 0.1 + 0.085 * i
            d.line(at([(-0.075, y), (0.03, y + 0.045)]), fill=(214, 196, 160), width=3 * S)
            d.line(at([(0.03, y), (-0.075, y + 0.045)]), fill=(214, 196, 160), width=3 * S)
        for _ in range(26):
            x, y = rng.uniform(-0.13, 0.19), rng.uniform(0.8, 0.92)
            d.polygon(ellipse(w * (0.5 + s * (0.235 + x)), h * y, w * rng.uniform(0.004, 0.016), h * rng.uniform(0.002, 0.007)), fill=(120, 88, 62))
    x, y = w * 0.5, h * 0.945
    d.rectangle([x - w * 0.022, y - h * 0.055, x + w * 0.022, y], fill=(238, 120, 132))
    d.polygon(ellipse(x, y - h * 0.072, w * 0.024, h * 0.019), fill=(250, 220, 196))
    for s in (-1, 1):
        d.polygon(ellipse(x + s * w * 0.009, y - h * 0.072, w * 0.004, h * 0.004), fill=line)
    return vignette(img, 0.8, (30, 12, 16))


def main(out):
    sheet = Image.new("RGB", (W, H))
    red = ((16, 2, 14), (128, 22, 44), (255, 170, 120))
    night = ((8, 6, 26), (58, 54, 120), (214, 206, 240))
    wide, tall = (576, 384), (288, 384)
    stomp = vignette(graded("stomp", (190, 200, 1090, 800), wide, *red, keep=0.25), 0.7)
    d = ImageDraw.Draw(stomp)
    for x in (196, 249, 310):  # somebody is at home
        for i in range(3):
            d.rectangle([x + 7 * i, 364, x + 7 * i + 4, 381], fill=(255, 208, 104))
    sheet.paste(stomp, (0, 0))
    sheet.paste(boots(288 * S, 384 * S).resize(tall, Image.LANCZOS), (576, 0))
    sheet.paste(vignette(graded("face", (365, 90, 845, 730), tall, *night), 0.9), (864, 0))
    sheet.paste(prints(576 * S, 384 * S).resize(wide, Image.LANCZOS), (0, 384))
    for i, corner in enumerate(((576, 384), (0, 768), (576, 768))):
        shot = Image.open(SHOTS / f"window_{i}.jpg").convert("RGB").crop((290, 200, 910, 613)).resize(wide, Image.LANCZOS)
        dim = ImageChops.multiply(shot, Image.new("RGB", wide, (150, 130, 190)))
        sheet.paste(vignette(dim, 0.8), corner)
    # The light in that room swallows a third of it.
    ImageEnhance.Brightness(sheet).enhance(1.45).save(out)


main(sys.argv[1])
