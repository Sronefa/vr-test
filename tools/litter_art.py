"""Draws props/litter.png (what is printed on the litter) and props/knit.png (one tile of knitting).
Needs Pillow, numpy and the Inter font. The cells are named again in scripts/litter.gd."""
import math, random, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

FONTS = "/usr/share/fonts/opentype/inter/"
S = 2  # drawn larger, then reduced
random.seed(4)
sheet = Image.new("RGB", (1024 * S, 1024 * S), "#ffffff")


def font(size, face="Inter-ExtraBold"):
    return ImageFont.truetype(FONTS + face + ".otf", int(size * S))


def cell(x, y, w, h, color):
    im = Image.new("RGB", (w * S, h * S), color)
    im.at = (x * S, y * S)
    return im, ImageDraw.Draw(im)


def put(im):
    sheet.paste(im, im.at)


def text(d, x, y, s, size, fill, edge=None, face="Inter-ExtraBold", width=4):
    d.text((x * S, y * S), s, font=font(size, face), fill=fill, anchor="mm", stroke_width=width * S if edge else 0, stroke_fill=edge)


def disc(d, x, y, r, fill, ry=None):
    ry = ry or r
    d.ellipse([(x - r) * S, (y - ry) * S, (x + r) * S, (y + ry) * S], fill=fill)


def star(d, x, y, r, fill, turn=0.0, inner=0.5):
    d.polygon([((x + math.cos(turn + i * math.pi / 5) * r * (1 if i % 2 == 0 else inner)) * S,
                (y + math.sin(turn + i * math.pi / 5) * r * (1 if i % 2 == 0 else inner)) * S) for i in range(10)], fill=fill)


def rays(d, w, h, x, y, color, n=14):
    for i in range(n):
        a = i * 2 * math.pi / n
        b = a + math.pi / n
        d.polygon([(x * S, y * S)] + [((x + math.cos(t) * 900) * S, (y + math.sin(t) * 900) * S) for t in (a, b)], fill=color)


# Cereal, 512 x 280
im, d = cell(0, 0, 512, 280, "#f5a623")
rays(d, 512, 280, 360, 175, "#ffbe45")
disc(d, 365, 215, 128, "#2b4c9b", 86)
disc(d, 365, 200, 128, "#3f6fd1", 76)
disc(d, 365, 194, 112, "#fff8ea", 60)
for i in range(34):
    a, r = random.random() * 6.28, math.sqrt(random.random())
    star(d, 365 + math.cos(a) * 95 * r, 190 + math.sin(a) * 46 * r, 15, random.choice(["#d98b2b", "#e8a13c", "#c97722", "#ff7f9e"]), random.random() * 6)
text(d, 150, 78, "STAR", 74, "#ffffff", "#c2392f", width=7)
text(d, 168, 152, "PUFFS", 66, "#fff2a8", "#c2392f", width=7)
text(d, 112, 222, "with real honey", 19, "#7a3b10", face="Inter-Bold")
text(d, 68, 256, "375 g", 16, "#7a3b10", face="Inter-Bold")
put(im)

# Chocolate, 512 x 280
im, d = cell(512, 0, 512, 280, "#5b2a86")
for i in range(9):
    d.polygon([((i * 74 - 60) * S, 280 * S), ((i * 74 - 20) * S, 280 * S), ((i * 74 + 80) * S, 0), ((i * 74 + 40) * S, 0)], fill="#663299")
d.rectangle([0, 18 * S, 512 * S, 24 * S], fill="#e8b45a")
d.rectangle([0, 256 * S, 512 * S, 262 * S], fill="#e8b45a")
for i, (x, y) in enumerate([(372, 168), (438, 140), (408, 206)]):
    d.rounded_rectangle([(x - 34) * S, (y - 26) * S, (x + 34) * S, (y + 26) * S], 8 * S, fill="#4a2616")
    d.rounded_rectangle([(x - 28) * S, (y - 21) * S, (x + 24) * S, (y + 15) * S], 6 * S, fill="#7a4326")
text(d, 200, 112, "Velvet", 82, "#ffe7b0", face="Inter-ExtraBoldItalic")
text(d, 176, 180, "MILK CHOCOLATE", 25, "#ffffff", face="Inter-Bold")
text(d, 120, 222, "100 g", 18, "#d8c0ee", face="Inter-Bold")
put(im)

# Tea, 256 x 352
im, d = cell(0, 280, 256, 352, "#2f8f6b")
d.rectangle([12 * S, 12 * S, 244 * S, 340 * S], fill="#eaf5df")
d.rectangle([18 * S, 18 * S, 238 * S, 334 * S], fill="#2f8f6b")
disc(d, 128, 218, 82, "#f7f2df")
disc(d, 128, 214, 62, "#c97a2e", 40)
for a in (-0.5, 0.45):
    leaf = [(128 + math.cos(a) * u * 34 - math.sin(a) * v * 15, 208 + math.sin(a) * u * 34 + math.cos(a) * v * 15)
            for u, v in [(math.cos(i / 20 * math.tau), math.sin(i / 20 * math.tau) * (1 - 0.3 * math.cos(i / 20 * math.tau))) for i in range(20)]]
    d.polygon([(x * S, y * S) for x, y in leaf], fill="#4fbf6a")
    d.line([((128 - math.cos(a) * 30) * S, (208 - math.sin(a) * 30) * S), ((128 + math.cos(a) * 30) * S, (208 + math.sin(a) * 30) * S)], fill="#2f8f4a", width=3 * S)
text(d, 128, 66, "Mint", 64, "#ffffff")
text(d, 128, 112, "GREEN TEA", 20, "#d5f0c4", face="Inter-Bold")
text(d, 128, 316, "20 bags", 16, "#d5f0c4", face="Inter-Bold")
put(im)

# Crisps, 384 x 256
im, d = cell(256, 280, 384, 256, "#e23b3b")
rays(d, 384, 256, 192, 128, "#ef5148", 18)
for i in range(8):
    a = i * 0.8
    x, y = 268 + math.cos(a) * 54, 176 + math.sin(a) * 34
    disc(d, x, y, 33, "#d99a2b", 23)
    disc(d, x - 2, y - 2, 29, "#ffd45e", 19)
text(d, 160, 80, "KRUNCH", 62, "#ffffff", "#7d1420", width=6)
text(d, 116, 140, "SEA SALT", 23, "#ffe08a", face="Inter-ExtraBold")
text(d, 88, 206, "150 g", 17, "#ffd0c8", face="Inter-Bold")
put(im)

# Birthday card, 384 x 256
im, d = cell(640, 280, 384, 256, "#7fc8f2")
for i in range(46):
    disc(d, random.random() * 384, random.random() * 256, 4 + random.random() * 4, random.choice(["#ffffff", "#ffd45e", "#ff8fb0", "#a8e6b0"]))
d.rounded_rectangle([116 * S, 150 * S, 268 * S, 226 * S], 12 * S, fill="#fff4e2")
d.rounded_rectangle([116 * S, 150 * S, 268 * S, 180 * S], 12 * S, fill="#ff8fb0")
for i in range(6):
    disc(d, 128 + i * 25.6, 180, 12.8, "#ff8fb0", 11)
for x in (152, 192, 232):
    d.rectangle([(x - 4) * S, 118 * S, (x + 4) * S, 152 * S], fill="#5f7de0")
    disc(d, x, 108, 7, "#ffb52e", 11)
text(d, 192, 60, "Happy Birthday!", 40, "#ffffff", "#3269a8", width=5)
put(im)

# Receipt, 128 x 392
im, d = cell(896, 536, 128, 392, "#fbfaf4")
text(d, 64, 24, "MINI MART", 15, "#4a4a55")
y = 48
for name, price in [("Milk", "1.29"), ("Bread", "2.40"), ("Socks", "4.99"), ("Grapes", "3.10"), ("Cheese", "5.25"), ("Biscuits", "1.95"), ("Tissues", "0.99"), ("Tea", "2.75"), ("Star Puffs", "3.49"), ("Crisps", "1.79")]:
    d.text((12 * S, y * S), name, font=font(10.5, "Inter-Medium"), fill="#5a5a66")
    d.text((116 * S, y * S), price, font=font(10.5, "Inter-Medium"), fill="#5a5a66", anchor="ra")
    y += 21
d.line([(12 * S, (y + 4) * S), (116 * S, (y + 4) * S)], fill="#5a5a66", width=2 * S)
d.text((12 * S, (y + 12) * S), "TOTAL", font=font(13), fill="#3c3c46")
d.text((116 * S, (y + 12) * S), "28.00", font=font(13), fill="#3c3c46", anchor="ra")
x = 14
while x < 112:
    w = random.choice([1, 2, 3])
    d.rectangle([x * S, 322 * S, (x + w) * S, 366 * S], fill="#3c3c46")
    x += w + random.choice([1, 2, 3])
put(im)

# Water bottle label, 256 x 352
im, d = cell(256, 536, 256, 352, "#d8f2ff")
for k, c in enumerate(["#9fdcf7", "#5cb9ea", "#2f86cf"]):
    d.polygon([(0, 352 * S)] + [(x * S, (190 + k * 46 + 16 * math.sin(x / 26 + k * 1.7)) * S) for x in range(0, 257, 4)] + [(256 * S, 352 * S)], fill=c)
d.polygon([(70 * S, 206 * S), (128 * S, 112 * S), (186 * S, 212 * S)], fill="#6f8fc4")
d.polygon([(108 * S, 145 * S), (128 * S, 112 * S), (149 * S, 147 * S), (134 * S, 156 * S), (122 * S, 148 * S)], fill="#ffffff")
text(d, 128, 60, "Alpina", 54, "#1f5fae", face="Inter-ExtraBoldItalic")
text(d, 128, 306, "SPRING WATER", 21, "#ffffff", face="Inter-Bold")
put(im)

# Magazine, 384 x 256: the back cover and the front one
im, d = cell(512, 536, 384, 256, "#ffd9e6")
d.rectangle([0, 0, 192 * S, 256 * S], fill="#2a2440")
text(d, 96, 60, "GLOW", 46, "#ffd45e")
text(d, 96, 96, "the new scent", 15, "#ffffff", face="Inter-Medium")
d.rounded_rectangle([70 * S, 132 * S, 122 * S, 216 * S], 10 * S, fill="#ff9ec4")
d.rectangle([84 * S, 116 * S, 108 * S, 134 * S], fill="#e8b45a")
disc(d, 288, 168, 60, "#ff7fa6")
star(d, 288, 168, 46, "#ffffff", -math.pi / 2)
text(d, 288, 40, "NOVA", 56, "#d6336c")
text(d, 288, 240, "50 outfits for less", 14, "#7a2348", face="Inter-Bold")
put(im)

# Paperback, 384 x 256: back, front
im, d = cell(512, 792, 384, 232, "#1f3a5f")
disc(d, 300, 74, 34, "#ffe9a8")
d.polygon([(196 * S, 232 * S), (196 * S, 170 * S), (240 * S, 130 * S), (290 * S, 178 * S), (340 * S, 140 * S), (384 * S, 176 * S), (384 * S, 232 * S)], fill="#14263f")
text(d, 290, 150, "The", 22, "#ffffff", face="Inter-Bold")
text(d, 290, 182, "Small Hours", 28, "#ffffff")
for i in range(9):
    d.rectangle([24 * S, (40 + i * 15) * S, (168 - (i * 37) % 40) * S, (45 + i * 15) * S], fill="#7d97b8")
put(im)

# Plain colours for sides and linings: each is 32 px square, along the bottom left
for i, c in enumerate(["#e0912a", "#4a2170", "#267a5a", "#b9a48a", "#d8dbe6", "#fbfaf4", "#fff7ea", "#c9e9f8",
                       "#8fd9b6", "#7a6bd0", "#b8322f", "#d6c3a0"]):
    im, d = cell(i % 8 * 32, 960 + i // 8 * 32, 32, 32, c)
    put(im)
sheet.resize((1024, 1024), Image.LANCZOS).save(sys.argv[1] + "/litter.png")

# Knitting: two columns of slanted loops make a V. Red is how high the yarn lies.
N = 128
y, x = np.mgrid[0:N, 0:N] / N
high = np.zeros((N, N))
for side in (0, 1):
    for up in range(-2, 4):
        cx, cy = 0.27 if side == 0 else 0.73, up / 2.0
        for wrap in (-1, 0, 1):
            u, v = x - cx - wrap, y - cy - 0.25
            t = 0.95 * (1 if side == 0 else -1)
            along, across = u * math.sin(t) + v * math.cos(t), u * math.cos(t) - v * math.sin(t)
            r = (along / 0.36) ** 2 + (across / 0.175) ** 2
            yarn = np.sqrt(np.clip(1 - r, 0, 1)) * (0.93 + 0.07 * np.sin(along * 60 + across * 45))
            high = np.maximum(high, yarn)
Image.fromarray((high * 255).astype("uint8")).save(sys.argv[1] + "/knit.png")
