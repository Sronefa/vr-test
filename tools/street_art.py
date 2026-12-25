"""Paints the street outside the kitchen window: python3 tools/street_art.py"""
import random
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 1024, 640
OUT = "props/light/street_%s.png"
FONT = "/usr/share/fonts/opentype/ipafont-gothic/ipag.ttf"


def sky(stops):
    im = Image.new("RGB", (1, H))
    for y in range(H):
        t = y / (H - 1)
        for (a, ca), (b, cb) in zip(stops, stops[1:]):
            if a <= t <= b:
                k = (t - a) / (b - a)
                im.putpixel((0, y), tuple(round(p + (q - p) * k) for p, q in zip(ca, cb)))
    return im.resize((W, H))


def cloud(d, rng, x, y, size, light, shade):
    """Heaped rounds with a flat base: shade first, light on top and to the left."""
    puffs = []
    for i in range(16):
        a = i / 15 * 2 - 1
        r = size * (0.42 - 0.24 * abs(a)) * rng.uniform(0.75, 1.2)
        puffs.append((x + a * size * 1.25, y - r * 0.55 - size * 0.4 * (1 - a * a) * rng.uniform(0.3, 1.0), r))
    for px, py, r in puffs:
        d.ellipse((px - r, py - r, px + r, py + r), fill=shade)
    for px, py, r in puffs:
        q = r * 0.84
        d.ellipse((px - r * 0.14 - q, py - r * 0.2 - q, px - r * 0.14 + q, py - r * 0.2 + q), fill=light)


def houses(d, rng, base, tall, tones, lit=None, chance=0.0):
    x = -20
    while x < W:
        w = rng.randint(60, 130)
        top = base - rng.randint(*tall)
        d.rectangle((x, top, x + w, H), fill=rng.choice(tones))
        d.rectangle((x + w * 0.2, top - 14, x + w * 0.35, top), fill=tones[0])
        for wy in range(top + 14, H, 26):
            for wx in range(x + 10, x + w - 14, 22):
                if lit and rng.random() < chance:
                    d.rectangle((wx, wy, wx + 11, wy + 14), fill=rng.choice(lit))
                elif not lit:
                    d.rectangle((wx, wy, wx + 11, wy + 14), fill=(122, 156, 204))
        x += w + rng.randint(-4, 14)


def glowing(im, paint, blur=16, strength=1.0):
    """Paints something twice: blurred and added for the glow, then sharp."""
    layer = Image.new("RGB", (W, H))
    paint(ImageDraw.Draw(layer))
    soft = layer.filter(ImageFilter.GaussianBlur(blur)).point(lambda v: min(255, int(v * 1.6 * strength)))
    from PIL import ImageChops
    im.paste(ImageChops.add(im, soft))
    paint(ImageDraw.Draw(im))


def day():
    rng = random.Random(5)
    im = sky([(0, (38, 108, 226)), (0.45, (104, 186, 250)), (0.72, (206, 240, 255)), (1, (240, 250, 255))])
    d = ImageDraw.Draw(im)
    cloud(d, rng, 700, 330, 190, (255, 255, 255), (178, 206, 246))
    cloud(d, rng, 250, 390, 130, (255, 255, 255), (178, 206, 246))
    cloud(d, rng, 420, 170, 60, (240, 249, 255), (190, 216, 250))
    houses(d, rng, 500, (10, 90), [(150, 178, 222), (166, 192, 230), (138, 168, 216)])
    houses(d, rng, 600, (30, 110), [(206, 132, 122), (232, 190, 160), (120, 150, 200)])
    for i in range(26):
        x, r = i * 42 + rng.randint(-10, 10), rng.randint(26, 48)
        d.ellipse((x - r, 606 - r, x + r, 606 + r), fill=(38, 128, 108))
        d.ellipse((x - r * 0.9, 596 - r, x + r * 0.6, 596 + r * 0.6), fill=(86, 190, 122))
    im.save(OUT % "day")


def night():
    rng = random.Random(8)
    im = sky([(0, (16, 12, 58)), (0.5, (54, 28, 122)), (0.8, (150, 48, 160)), (1, (232, 88, 160))])
    d = ImageDraw.Draw(im)
    for _ in range(90):
        x, y = rng.randint(0, W), rng.randint(0, 300)
        d.point((x, y), fill=(200, 200, 255))
    d.ellipse((770, 60, 850, 140), fill=(236, 232, 255))
    windows = [(255, 214, 130), (255, 170, 110), (120, 220, 255), (255, 130, 200)]
    houses(d, rng, 460, (30, 190), [(44, 28, 104), (54, 34, 118), (38, 24, 92)], windows, 0.22)
    houses(d, rng, 600, (60, 250), [(22, 14, 58), (28, 18, 70), (18, 12, 48)], windows, 0.3)
    font = ImageFont.truetype(FONT, 62)
    small = ImageFont.truetype(FONT, 40)

    def pink(p):
        p.rounded_rectangle((384, 214, 468, 506), 12, outline=(255, 70, 170), width=7)
        for i, c in enumerate("ラーメン"):
            p.text((395, 226 + i * 68), c, font=font, fill=(255, 170, 220))

    def cyan(p):
        p.rounded_rectangle((604, 300, 800, 366), 10, outline=(60, 230, 255), width=6)
        p.text((622, 312), "OPEN 24", font=small, fill=(190, 250, 255))
        p.arc((560, 400, 640, 480), 0, 360, fill=(60, 230, 255), width=6)

    def yellow(p):
        p.polygon([(212, 330), (296, 330), (320, 356), (296, 382), (212, 382)], outline=(255, 214, 60), width=6)

    for paint in (pink, cyan, yellow):
        glowing(im, paint)
    im.save(OUT % "night")


day()
night()
