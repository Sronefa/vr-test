"""Draws props/snot.png: what a sneeze leaves where it lands, four shapes in one picture.

Upper row: on a floor. Lower row: on a wall, running down. Red is how thick it is, green
when it gets there (it spreads and runs), blue its clots, alpha its bubbles.

    python3 tools/draw_snot.py
"""
import os

import numpy as np
from PIL import Image, ImageFilter

S = 512
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "props", "snot.png")
Y, X = np.mgrid[0:S, 0:S].astype(np.float32) / S * 2.0 - 1.0


def noise(luck, cells):
    small = luck.random((cells, cells), dtype=np.float32)
    small = Image.fromarray((small * 255).astype(np.uint8)).resize((S, S), Image.BICUBIC)
    return np.asarray(small, np.float32) / 255.0


def cloud(luck, cells):
    return sum(noise(luck, cells * 2 ** i) * 0.5 ** (i + 1) for i in range(4)) / 0.9375


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


class Splat:
    def __init__(self, seed):
        self.luck = np.random.default_rng(seed)
        self.field = np.zeros((S, S), np.float32)
        self.when = np.full((S, S), 1.0, np.float32)
        wx, wy = cloud(self.luck, 5) - 0.5, cloud(self.luck, 5) - 0.5
        self.x, self.y = X + wx * 0.2, Y + wy * 0.2

    def lump(self, x, y, r, when, flat=1.0):
        d = ((self.x - x) ** 2 + ((self.y - y) / flat) ** 2) / (r * r)
        near = np.clip(1.0 - d / 2.6, 0.0, 1.0) ** 2 * 1.65
        self.when = np.where(near > self.field, when, self.when)
        self.field = np.where(near > 0.0, (self.field ** 2 + near ** 2) ** 0.5, self.field)

    def line(self, points, r0, r1, t0, t1):
        n = len(points)
        for i, (x, y) in enumerate(points):
            s = i / (n - 1)
            self.lump(x, y, r0 + (r1 - r0) * s, t0 + (t1 - t0) * s)

    def arms(self, x, y, count, near, far):
        """Fingers thrown out from the middle, thin, with a bead at the end."""
        L = self.luck
        start = L.random() * 6.28
        for i in range(count):
            a = start + 6.28 * (i + L.random() * 0.7) / count
            long = L.uniform(near, far)
            bend = L.uniform(-0.5, 0.5)
            pts = [(x + np.cos(a + bend * s) * long * s, y + np.sin(a + bend * s) * long * s) for s in np.linspace(0.3, 1, 26)]
            self.line(pts, L.uniform(0.05, 0.1), L.uniform(0.012, 0.022), 0.05, 0.3)
            self.lump(*pts[-1], L.uniform(0.025, 0.055), 0.32)
            if L.random() < 0.6:  # and what flew on
                self.lump(x + np.cos(a + bend) * long * 1.16, y + np.sin(a + bend) * long * 1.16, L.uniform(0.012, 0.028), 0.34)

    def paint(self, tall=1.0):
        L = self.luck
        # Rounded edges, like anything thick and wet, with clots and threads inside.
        inside = np.clip(self.field - 0.3, 0.0, None)
        body = np.clip(inside / 1.1, 0.0, 1.0) ** 0.5
        clots = cloud(L, 9)
        folds = np.abs(cloud(L, 6) - 0.5) * 2.0
        thick = body * (0.5 + 0.25 * smooth(0.25, 0.8, clots) + 0.14 * smooth(0.16, 0.02, folds))
        bubbles = np.zeros((S, S), np.float32)
        spots = np.argwhere(body > 0.45)
        for _ in range(14):  # in clusters, large and small
            cy, cx = spots[L.integers(len(spots))]
            for _ in range(L.integers(3, 12)):
                r = L.uniform(0.008, 0.02) if L.random() < 0.75 else L.uniform(0.02, 0.046)
                x, y = cx / S * 2 - 1 + L.normal(0, 0.05), cy / S * 2 - 1 + L.normal(0, 0.05)
                d = np.hypot(X - x, Y - y) / r
                held = body[min(S - 1, max(0, int((y + 1) / 2 * S))), min(S - 1, max(0, int((x + 1) / 2 * S)))]
                if held < 0.3:
                    continue
                dome = np.sqrt(np.clip(1.0 - d * d, 0.0, 1.0))
                thick = np.where(d < 1.0, np.maximum(thick, held * 0.5 + dome * r * 4.0), thick)
                bubbles = np.where(d < 1.0, 0.4 + 0.6 * smooth(0.6, 0.95, d), bubbles)
        clot = smooth(0.45, 0.72, clots) * smooth(0.3, 0.7, body)
        edge = smooth(0.98, 0.9, np.maximum(np.abs(X), np.abs(Y)))
        when = np.asarray(Image.fromarray((self.when * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(5)))
        thick = np.asarray(Image.fromarray((np.clip(thick * edge * tall, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.6)))
        return np.dstack([thick, when, (clot * 255).astype(np.uint8), (np.clip(bubbles, 0, 1) * 255).astype(np.uint8)])


def on_floor(seed, arms):
    s = Splat(seed)
    L = s.luck
    for i in range(16):
        a, far = L.random() * 6.28, L.random() ** 0.7 * 0.34
        s.lump(np.cos(a) * far, np.sin(a) * far, L.uniform(0.09, 0.2), far * 0.3)
    s.arms(0, 0, arms, 0.45, 0.82)
    for i in range(26):
        a, far = L.random() * 6.28, L.uniform(0.45, 0.92)
        s.lump(np.cos(a) * far, np.sin(a) * far, L.uniform(0.008, 0.024), 0.33)
    return s.paint()


def on_wall(seed, runs):
    s = Splat(seed)
    L = s.luck
    for i in range(14):
        a, far = L.random() * 6.28, L.random() ** 0.7 * 0.24
        s.lump(np.cos(a) * far * 1.3, -0.44 + np.sin(a) * far, L.uniform(0.07, 0.15), far * 0.3)
    s.arms(0, -0.44, 9, 0.28, 0.42)
    for i in range(runs):
        x = -0.36 + 0.72 * (i + L.uniform(0.2, 0.8)) / runs
        end = L.uniform(-0.1, 0.82)
        sway = L.uniform(-0.05, 0.05)
        pts = [(x + sway * np.sin(3 * t), -0.42 + (end + 0.42) * t) for t in np.linspace(0, 1, 60)]
        wide = L.uniform(0.035, 0.06)
        s.line(pts, wide * 1.3, wide * 0.55, 0.25, 0.95)
        s.lump(pts[-1][0], end, wide * 1.35, 0.97, 1.5)  # the heavy drop that pulls it down
    return s.paint()


if __name__ == "__main__":
    picture = np.vstack([np.hstack([on_floor(5, 13), on_floor(12, 9)]), np.hstack([on_wall(21, 5), on_wall(34, 4)])])
    Image.fromarray(picture.astype(np.uint8)).save(OUT)
