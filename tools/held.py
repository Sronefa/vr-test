"""Sculpts what you carry, and popcorn: props/held.glb, props/held_colors.png and
props/held_normals.png. Same method and same needs as tools/scraps.py.
Run: python3 tools/held.py [name ...]"""
import os
import numpy as np
import scraps as s
from scraps import ball, cells, curve, fbm, flat, mix, ramp, rgb, scrap, sheet, smax, smin, step, tube, xyz

s.SCRAPS.clear()
s.CACHE = os.environ.get("HELD_CACHE", "/tmp/held")
s.PER_ROW = 4


def plain(p, color, wet=0.0):
    return np.tile(rgb(color), (len(p), 1)), np.full(len(p), wet)


def cube(p, half, k):
    q = np.abs(p) - np.asarray(half, float)
    return smax(smax(q[..., 0], q[..., 1], k), q[..., 2], k)


@scrap(0.2, (1.15, 1.15, 1.15), 420, count=2)
def sugar(p):
    x, y, z = xyz(p)
    d = cube(p, (0.9, 0.9, 0.9), 0.12)
    # One corner has crumbled away.
    way = np.array([0.62, 0.62, 0.48])
    d = smax(d, p @ way - (1.02 if s.turn == 0 else 0.86) + 0.35 * fbm(p, 3.0, 2, 4), 0.05)
    a, b, who = cells(p, 8.5, 7)
    d = d + 0.018 * step(0.06, 0.0, b - a) - 0.05 * (who - 0.5)

    def paint(p, n, cav):
        a, b, who = cells(p, 8.5, 7)
        c = np.where((who > 0.55)[:, None], rgb("ffffff"), np.where((who > 0.2)[:, None], rgb("fbf3ff"), rgb("e9dcf6")))
        broken = step(-0.12, -0.07, p @ np.array([0.62, 0.62, 0.48]) - (1.02 if s.turn == 0 else 0.86) + 0.35 * fbm(p, 3.0, 2, 4))
        return mix(c, rgb("fff6e6"), broken * 0.6), 0.75 * (who > 0.8)
    return d, paint, []


@scrap(0.235, (1.05, 0.34, 0.85), 700)
def tissue(p):
    x, y, z = xyz(p)
    q = flat(p)
    wave = 0.05 * fbm(q, 1.6, 2, 3)
    d = np.full(x.shape, 9.0)
    for i, (h, sx, sz) in enumerate([(-0.17, 0.95, 0.75), (-0.05, 0.93, 0.74), (0.07, 0.9, 0.7)]):
        out = np.maximum(np.abs(x) - sx, np.abs(z) - sz) + (0.1 if i == 2 else 0.05) * fbm(q, 6.5, 2, 10 + i)
        lift = 0.1 * step(0.45, 0.95, x) * (i == 2) + 0.02 * i * np.sin(3 * x)
        # Embossed: a dot in every square of a slanted net.
        u, v = (x + z) * 5.2, (x - z) * 5.2
        dots = 0.03 * step(0.34, 0.12, np.hypot(u - np.round(u), v - np.round(v))) * (i == 2)
        d = np.minimum(d, sheet(p, h + lift + wave + dots, 0.034, out, 0.03))
    fold = tube(p, [(-0.94, -0.11, -0.7), (-0.94, -0.11, 0.7)], 0.09)
    d = smin(d, fold, 0.03)

    def paint(p, n, cav):
        x, y, z = xyz(p)
        c = np.tile(rgb("fbfaff"), (len(p), 1))
        u, v = (x + z) * 5.2, (x - z) * 5.2
        c = mix(c, rgb("dfe3f7"), step(0.36, 0.3, np.hypot(u - np.round(u), v - np.round(v))) * step(0.3, 0.6, n[:, 1]))
        c = mix(c, rgb("ffb7cf"), step(0.035, 0.03, np.abs(np.abs(z) - 0.55)) * step(0.3, 0.6, n[:, 1]) * (y > 0.0))
        return mix(c, rgb("c3c6e2"), step(0.62, 0.8, cav)), np.zeros(len(p))
    return d, paint, []


@scrap(0.17, (1.05, 0.72, 1.3), 800)
def bandage(p):
    x, y, z = xyz(p)
    r, a = np.hypot(x, z), np.arctan2(z, x)
    turns = (r - 0.1 * a / (2 * np.pi)) * 10.5
    lines = np.abs(turns - np.round(turns))
    d = smax(smax(r - 0.93, np.abs(y) - 0.56 + 0.05 * step(0.32, 0.46, lines), 0.05), 0.2 - r, 0.05)
    # The loose end stands off.
    tail = sheet(p[..., [1, 0, 2]] * np.array([1, 1, 1]), 0.93 + 0.0 * x, 0.045, np.maximum(np.abs(y) - 0.54, np.maximum(-z - 0.1, z - 1.15 + 0.08 * fbm(p, 6, 2, 3))), 0.02)
    d = np.minimum(d, tail)

    def paint(p, n, cav):
        x, y, z = xyz(p)
        r, a = np.hypot(x, z), np.arctan2(z, x)
        c = np.tile(rgb("fff4e2"), (len(p), 1))
        side = step(0.5, 0.6, np.abs(n[:, 1]))
        turns = (r - 0.1 * a / (2 * np.pi)) * 10.5
        c = mix(c, rgb("d9bfa6"), step(0.36, 0.4, np.abs(turns - np.round(turns))) * side)
        along = np.where(z > 0.95, z * 0.9, a * 0.9)
        weave = np.maximum(np.abs(np.sin(along * 26)), np.abs(np.sin(y * 26)))
        c = mix(c, rgb("ead3bb"), step(0.93, 0.97, weave) * (1 - side))
        c = mix(c, rgb("e8566f"), step(0.055, 0.05, np.abs(np.abs(y) - 0.44)) * (1 - side))
        return c, np.zeros(len(p))
    return d, paint, [("lint", curve([(0.95, 0.4, 1.1), (1.0, 0.3, 1.2), (0.9, 0.2, 1.24)], 8), 0.016, "fff4e2"),
        ("lint", curve([(0.95, -0.2, 1.1), (0.9, -0.3, 1.22), (1.0, -0.36, 1.26)], 8), 0.016, "fff4e2")]


@scrap(0.17, (1.12, 0.52, 1.12), 1000)
def thread(p):
    x, y, z = xyz(p)
    r, a = np.hypot(x, z), np.arctan2(z, x)
    u, v = r - 0.62, y / 1.15
    inner = np.arctan2(v, u)
    strands = 0.05 * np.abs(np.sin(6.5 * inner + 2 * np.sin(a * 2)))
    d = (np.hypot(u, v) - 0.3 - strands + 0.035 * np.sin(3 * a)) * 0.8
    for t in (0.4, 2.7):  # tied together in two places
        across = np.abs(np.angle(np.exp(1j * (a - t)))) * r
        d = np.minimum(d, smax(np.hypot(u, v) - 0.39, across - 0.055, 0.03))

    def paint(p, n, cav):
        x, y, z = xyz(p)
        r, a = np.hypot(x, z), np.arctan2(z, x)
        inner = np.arctan2(y / 1.15, r - 0.62)
        g = np.abs(np.sin(6.5 * inner + 2 * np.sin(a * 2)))
        c = mix(np.tile(rgb("b91f45"), (len(p), 1)), rgb("ee4365"), step(0.3, 0.42, g))
        c = mix(c, rgb("ff8aa0"), step(0.86, 0.9, g) * step(0.0, 0.2, n[:, 1]))
        tied = np.zeros(len(p))
        for t in (0.4, 2.7):
            tied = np.maximum(tied, step(0.075, 0.065, np.abs(np.angle(np.exp(1j * (a - t)))) * r))
        return mix(c, rgb("fff0e6"), tied), np.zeros(len(p))
    loose = curve([(0.5, 0.25, 0.5), (0.85, 0.2, 0.55), (1.0, -0.05, 0.2), (0.98, -0.3, -0.3), (0.8, -0.38, -0.75)], 12)
    ends = [("lint", curve([loose[-1], loose[-1] + np.array(o) * 0.5, loose[-1] + np.array(o)], 5), 0.016, "ff8aa0") for o in [(-0.1, 0.05, -0.2), (0.12, -0.04, -0.2), (0.02, 0.12, -0.24)]]
    return d, paint, [("lint", loose, 0.042, "ee4365")] + ends


@scrap(0.475, (0.2, 0.2, 1.06), 700)
def match(p):
    x, y, z = xyz(p)
    # Split wood is square and leaves long shreds. The head is at -Z.
    wide = 0.095 - 0.035 * step(0.7, 1.0, z) + 0.018 * fbm(p * np.array([1, 1, 0.25]), 6, 2, 3)
    d = smax(np.abs(x + 0.02 * np.sin(3 * z)), np.abs(y), 0.03) - wide
    end = z - 0.9 + 0.22 * fbm(p * np.array([1, 1, 0.05]), 7.5, 1, 9)
    d = smax(d, end, 0.02)
    groove = np.abs(np.sin(34 * x + 3 * fbm(p, 1.5, 1, 2)))
    d = d + 0.012 * step(0.35, 0.1, groove) * step(-0.75, -0.65, z)
    d = np.maximum(d, -z - 0.96)
    head = ball(p, (0, 0, -0.86), (0.165, 0.165, 0.19)) + 0.045 * fbm(p, 7.5, 2, 5)
    d = smin(d, head, 0.02)

    def paint(p, n, cav):
        x, y, z = xyz(p)
        g = np.sin(30 * (x + y) + 5 * fbm(p * np.array([1, 1, 0.3]), 2.2, 2, 2))
        c = mix(np.tile(rgb("f0cf95"), (len(p), 1)), rgb("d9a868"), step(0.5, 0.6, g))
        c = mix(c, rgb("fbe5b8"), step(-0.8, -0.85, g))
        c = mix(c, rgb("f7dca8"), step(0.72, 0.76, z))
        c = mix(c, rgb("e0a0a0"), step(-0.6, -0.64, z))
        red = step(-0.68, -0.7, z + 0.05 * fbm(p, 5, 2, 7))
        c = mix(c, mix(np.tile(rgb("e0344a"), (len(p), 1)), rgb("a81c3a"), step(0.02, 0.06, fbm(p, 7, 2, 8))), red)
        return c, np.zeros(len(p))
    return d, paint, [("lint", curve([(0.06, 0.05, 0.6), (0.14, 0.1, 0.75), (0.17, 0.14, 0.92)], 6), 0.018, "f0cf95"),
        ("lint", curve([(-0.07, 0.02, 0.3), (-0.13, 0.08, 0.42), (-0.17, 0.09, 0.55)], 6), 0.014, "fbe5b8")]


@scrap(0.18, (1.0, 0.8, 1.0), 800)
def ointment(p):
    x, y, z = xyz(p)
    r, a = np.hypot(x, z), np.arctan2(z, x)
    # Squeezed out of a tube in a spiral that gets narrower.
    d = np.full(x.shape, 9.0)
    t = np.linspace(0, 1, 60)
    way = np.stack([0.62 * (1 - t) ** 0.8 * np.cos(2.6 * 2 * np.pi * t), -0.46 + 0.95 * t, 0.62 * (1 - t) ** 0.8 * np.sin(2.6 * 2 * np.pi * t)], -1)
    d = tube(p, way, 0.27 - 0.2 * t ** 1.6)
    d = smin(d, ball(p, (0, -0.5, 0), (0.85, 0.2, 0.85)) + 0.06 * fbm(flat(p), 2.5, 2, 3), 0.1)
    d = np.maximum(d, -(y + 0.62))

    def paint(p, n, cav):
        c = mix(np.tile(rgb("8ff0d2"), (len(p), 1)), rgb("d6fff0"), step(0.5, 0.42, cav))
        c = mix(c, rgb("4fc3a8"), step(0.6, 0.66, cav))
        near, _, who = cells(p, 4.5, 3)
        return mix(c, rgb("2f9f86"), step(0.05, 0.04, near) * (who > 0.7)), np.full(len(p), 0.9)
    return d, paint, []


@scrap(0.15, (1.12, 0.8, 1.0), 700)
def gum(p):
    x, y, z = xyz(p)
    d = ball(p, (0, -0.02, 0), (0.95, 0.6, 0.8)) + 0.16 * fbm(p, 2.0, 2, 3)
    d = smin(d, ball(p, (0.5, 0.15, 0.3), (0.4, 0.34, 0.4)), 0.15)
    fold = np.abs(z - 0.3 * np.sin(2.2 * x) - 0.05) - 0.03
    d = smax(d, -smax(fold, 0.28 - y, 0.05), 0.08)
    # Two rows of her teeth.
    for side in (-1, 1):
        for i in range(5):
            u = -0.62 + 0.31 * i
            c = (u, side * 0.62 - 0.02, -0.12 + 0.35 * u * u)
            d = smax(d, -cube(p - np.array(c), (0.11, 0.24, 0.17), 0.06), 0.04)

    def paint(p, n, cav):
        c = mix(np.tile(rgb("ff8fc3"), (len(p), 1)), rgb("ffb9dc"), step(0.03, 0.07, fbm(p, 2.4, 2, 6)))
        c = mix(c, rgb("d45c9b"), step(0.58, 0.64, cav))
        near, _, who = cells(p, 5, 9)
        return mix(c, rgb("7a4a5e"), step(0.045, 0.035, near) * (who > 0.8)), np.full(len(p), 0.8)
    return d, paint, [("lint", curve([(-0.7, 0.2, 0.3), (-0.95, 0.36, 0.45), (-1.05, 0.2, 0.62)], 7), 0.022, "ffb9dc")]


@scrap(0.31, (1.05, 0.3, 0.62), 700)
def nail(p):
    x, y, z = xyz(p)
    # A half moon, thick in the middle, sharp at both tips, bent like the nail it came from.
    out = np.hypot(x, z + 0.72) - 1.2
    cut = 0.98 - np.hypot(x / 1.06, z + 0.78)
    h = 0.3 * (0.35 - x * x) * 0.55
    ridges = 0.014 * np.sin(34 * x)
    d = sheet(p, h + ridges, 0.055 - 0.03 * step(0.5, 1.0, np.abs(x)), smax(out, cut, 0.04) + 0.03 * fbm(p, 7, 2, 3), 0.03)

    def paint(p, n, cav):
        x, y, z = xyz(p)
        c = mix(np.tile(rgb("fff0d8"), (len(p), 1)), rgb("f3d9b8"), step(0.4, 0.5, np.sin(34 * x)))
        inner = np.hypot(x / 1.06, z + 0.78)
        c = mix(c, rgb("8a6a58"), step(1.05, 1.03, inner + 0.05 * fbm(p, 5, 2, 4)))
        c = mix(c, rgb("ff5f8f"), step(1.13, 1.15, np.hypot(x, z + 0.72) + 0.06 * fbm(p, 4, 2, 8)) * step(0.0, 0.2, n[:, 1]))
        return c, np.full(len(p), 0.7)
    return d, paint, []


@scrap(0.62, (1.1, 1.0, 1.1), 340, count=4, sizes=(1.0, 0.92, 1.08, 0.86))
def popcorn(p):
    g = np.random.default_rng(20 + s.turn)
    # The skin burst, and the starch blew out into four or five folded lobes.
    d = ball(p, (0, -0.1, 0), 0.42)
    lobes = []
    n = 5 + s.turn % 2
    for i in range(n):
        a, up = i * 2 * np.pi / n + g.uniform(-0.3, 0.3), g.uniform(-0.25, 0.65)
        c = np.array([np.cos(a) * 0.52, up * 0.75, np.sin(a) * 0.52])
        lobes.append((c, g.uniform(0.3, 0.43)))
    lobes.append((np.array([0.05, 0.5, 0.0]), 0.36))
    for c, r in lobes:
        d = smin(d, ball(p, c, r * 0.86), 0.05)
        # Every lobe is a cluster of smaller puffs, with a crease between them.
        for _ in range(5):
            way = g.normal(size=3) + 1.1 * c / np.linalg.norm(c)
            way /= np.linalg.norm(way)
            d = smin(d, ball(p, c + way * r * 0.62, r * g.uniform(0.42, 0.62)), 0.025)
    d = d + 0.02 * fbm(p, 5.0, 2, 6)

    def hull(p):
        return ball(p, (0.05, -0.55, 0.05), (0.36, 0.3, 0.36)) + 0.08 * fbm(p, 4, 2, 9)
    d = np.minimum(d, hull(p))

    def paint(p, n, cav):
        c = mix(np.tile(rgb("fff8e2"), (len(p), 1)), rgb("ffe9b0"), step(0.0, 0.05, fbm(p, 2.0, 2, 14)))
        c = mix(c, rgb("ffd27a"), step(0.62, 0.68, cav))
        c = mix(c, rgb("e8a94a"), step(0.78, 0.84, cav))
        return mix(c, rgb("a85a1e"), step(0.06, 0.03, hull(p))), np.zeros(len(p))
    return d, paint, []


if __name__ == "__main__":
    s.main("held")
