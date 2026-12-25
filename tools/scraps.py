"""Sculpts the food scraps: props/scraps.glb (one low mesh each, in metres of the game),
props/scraps_colors.png (colour, and how wet it is in alpha) and props/scraps_normals.png
(object-space normals). All of them share the two pictures, 512 x 512 each.
Needs numpy, scipy, numba, scikit-image, fast-simplification, xatlas, trimesh and Pillow.
Run: python3 tools/scraps.py [name ...]   (names rebuild only those; the rest comes from the cache)"""
import json, os, pickle, struct, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
import numba as nb
from scipy.ndimage import binary_fill_holes, gaussian_filter, map_coordinates, distance_transform_edt
from scipy.spatial import cKDTree
from skimage.measure import marching_cubes
import fast_simplification, xatlas
from PIL import Image

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CACHE = os.environ.get("SCRAPS_CACHE", "/tmp/scraps")
CELL, PER_ROW = 512, 4


# ---- noise ----

@nb.njit(inline="always")
def _h(x, y, z, s):
    n = (x * 374761393 + y * 668265263 + z * 1440662683 + s * 974634777) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    n = ((n ^ (n >> 16)) * 2246822519) & 0xFFFFFFFF
    return ((n ^ (n >> 15)) & 0xFFFFFF) / 16777215.0


@nb.njit(parallel=True, cache=True)
def _fbm(p, freq, octaves, seed):
    out = np.zeros(len(p), np.float32)
    for i in nb.prange(len(p)):
        a, f, total = 0.5, freq, 0.0
        for o in range(octaves):
            x, y, z = p[i, 0] * f + 17.3 * o, p[i, 1] * f + 5.1 * o, p[i, 2] * f - 9.7 * o
            X, Y, Z = int(np.floor(x)), int(np.floor(y)), int(np.floor(z))
            u, v, w = x - X, y - Y, z - Z
            u, v, w = u * u * (3 - 2 * u), v * v * (3 - 2 * v), w * w * (3 - 2 * w)
            t = 0.0
            for c in range(8):
                i0, j0, k0 = c & 1, (c >> 1) & 1, c >> 2
                t += _h(X + i0, Y + j0, Z + k0, seed + o) * (u if i0 else 1 - u) * (v if j0 else 1 - v) * (w if k0 else 1 - w)
            total += a * (2 * t - 1)
            a *= 0.5
            f *= 2.03
        out[i] = total
    return out


@nb.njit(parallel=True, cache=True)
def _cells(p, freq, seed):
    out = np.zeros((len(p), 3), np.float32)
    for i in nb.prange(len(p)):
        x, y, z = p[i, 0] * freq, p[i, 1] * freq, p[i, 2] * freq
        X, Y, Z = int(np.floor(x)), int(np.floor(y)), int(np.floor(z))
        a, b, who = 9.0, 9.0, 0.0
        for dx in range(-1, 2):
            for dy in range(-1, 2):
                for dz in range(-1, 2):
                    cx, cy, cz = X + dx, Y + dy, Z + dz
                    d = np.sqrt((cx + _h(cx, cy, cz, seed) - x) ** 2 + (cy + _h(cx, cy, cz, seed + 1) - y) ** 2 + (cz + _h(cx, cy, cz, seed + 2) - z) ** 2)
                    if d < a:
                        a, b, who = d, a, _h(cx, cy, cz, seed + 3)
                    elif d < b:
                        b = d
        out[i, 0], out[i, 1], out[i, 2] = a / freq, b / freq, who
    return out


def _flat(p):
    return np.ascontiguousarray(p.reshape(-1, 3).astype(np.float64))


def fbm(p, freq, octaves=3, seed=0):
    return _fbm(_flat(p), float(freq), octaves, seed).reshape(p.shape[:-1])


def cells(p, freq, seed=0):
    """Distance to the nearest point, to the second nearest, and a number of the cell."""
    c = _cells(_flat(p), float(freq), seed)
    return tuple(c[:, i].reshape(p.shape[:-1]) for i in range(3))


# ---- shapes ----

def xyz(p):
    return p[..., 0], p[..., 1], p[..., 2]


def flat(p):
    q = p.copy()
    q[..., 1] = 0.0
    return q


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def ball(p, c, r):
    r = np.broadcast_to(np.asarray(r, float), (3,))
    q = (p - np.asarray(c, float)) / r
    n = np.sqrt((q * q).sum(-1))
    return (n - 1) * r.min()


def puddle(p, c, rx, rz, tall, seed, uneven=0.3):
    x, y, z = p[..., 0] - c[0], p[..., 1] - c[1], p[..., 2] - c[2]
    out = (np.hypot(x / rx, z / rz) - 1) * min(rx, rz) + uneven * fbm(flat(p), 1.9, 2, seed)
    return smax(np.abs(y) - tall, out, 0.1)


def chipped(p, seed, r=0.85, sides=7, wobble=0.1):
    """The outline of something that broke: straight sides, a little uneven."""
    g = np.random.default_rng(seed)
    x, _, z = xyz(p)
    d = np.full(x.shape, -9.0)
    for a in (np.arange(sides) + g.uniform(-0.35, 0.35, sides)) * 2 * np.pi / sides:
        d = np.maximum(d, x * np.cos(a) + z * np.sin(a) - r * g.uniform(0.72, 1.05))
    return d + wobble * fbm(p, 4, 3, seed) + wobble * 0.5 * fbm(p, 13, 2, seed + 5)


def sheet(p, h, thick, outline, k=0.03):
    gy = np.gradient(h, axis=(0, 2)) if h.ndim == 3 else None
    lean = 1.0
    if gy is not None:
        s = p[1, 0, 0, 0] - p[0, 0, 0, 0]
        lean = np.sqrt(1 + (gy[0] / s) ** 2 + (gy[1] / s) ** 2)
    return smax((np.abs(p[..., 1] - h) - thick) / np.minimum(lean, 3.0), outline, k)


def tube(p, points, r):
    points = np.asarray(points, float)
    d = np.full(p.shape[:-1], 9.0)
    r = np.broadcast_to(r, len(points))
    for a, b, ra, rb in zip(points[:-1], points[1:], r[:-1], r[1:]):
        ab = b - a
        t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
        d = np.minimum(d, np.sqrt(((p - a - t[..., None] * ab) ** 2).sum(-1)) - (ra + (rb - ra) * t))
    return d


def curve(points, n=24):
    """A smooth line through the points."""
    from scipy.interpolate import CubicSpline
    points = np.asarray(points, float)
    return CubicSpline(np.arange(len(points)), points)(np.linspace(0, len(points) - 1, n))


# ---- colours ----

def rgb(s):
    return np.array([int(s[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def mix(a, b, t):
    return a + (b - a) * np.clip(t, 0, 1)[..., None]


def ramp(t, *stops):
    c = np.tile(rgb(stops[0][1]), (len(t), 1))
    for (a, _), (b, s) in zip(stops[:-1], stops[1:]):
        c = mix(c, rgb(s), step(a, b, t))
    return c


SCRAPS = {}


def scrap(size, box, tris=1100, cavity=1.0):
    def add(make):
        SCRAPS[make.__name__] = dict(make=make, size=size, box=box, tris=tris, cavity=cavity)
        return make
    return add


def pores(p, d, freq, seed, big, rare=0.0):
    a, _, who = cells(p * np.array([1, 1.25, 1]), freq, seed)
    return smax(d, np.where(who > rare, big * (0.45 + 0.55 * who) / freq - a, -9.0), 0.015)


# Every scrap gives its shape, its colours, and thin things that stick to it.

@scrap(0.27, (1.05, 0.75, 1.0))
def bread(p):
    x, y, z = xyz(p)
    crust = z + 0.62 - 0.28 * x * x + 0.05 * fbm(p, 3, 2, 9)
    d = ball(p, (0, 0, 0), (0.95, 0.5, 0.95)) + 0.34 * fbm(p, 2.2, 3, 4) + 0.1 * fbm(p, 8, 2, 5)
    inner = pores(p, pores(p, d, 3.6, 11, 0.62, 0.25), 9, 12, 0.6, 0.2)
    d = np.where(crust > 0.1, inner, smax(d, 0.0 * d - 9, 0.01))
    d = smax(d, -crust, 0.04)

    def paint(p, n, cav):
        s = p[:, 2] + 0.62 - 0.28 * p[:, 0] ** 2 + 0.05 * fbm(p, 3, 2, 9)
        c = ramp(fbm(p, 5, 3, 3) + 0.5, (0.25, "deb06a"), (0.75, "f7dfa8"))
        c = mix(c, rgb("b87a3c"), step(0.5, 0.85, cav) * 0.9)
        c = mix(c, ramp(fbm(p, 7, 3, 1) + 0.5, (0.3, "8a4a1e"), (0.6, "b96a2b"), (0.9, "d68d42")), step(0.17, 0.08, s))
        return c, 0.05 * np.ones(len(p))
    return d, paint, []


@scrap(0.25, (1.05, 0.4, 1.05), 900)
def toast(p):
    x, y, z = xyz(p)
    h = 0.12 * fbm(flat(p), 2, 2, 3) + 0.1 * x
    d = np.maximum(np.abs(y - h) - 0.15 - 0.09 * fbm(p, 6, 3, 8), chipped(p, 21, 0.95, 6, 0.24))
    d = pores(p, pores(p, d, 5.0, 31, 0.6, 0.3), 12, 32, 0.6, 0.3)

    def paint(p, n, cav):
        t = fbm(p, 2.6, 3, 5) + 0.55 * n[:, 1] + 0.2
        c = ramp(t, (-0.2, "f0cf90"), (0.25, "cf8f45"), (0.6, "8d4f22"), (0.95, "43271c"))
        c = mix(c, rgb("f3d9a0"), step(0.42, 0.25, cav) * 0.35)
        return mix(c, rgb("5b2f1d"), step(0.6, 0.9, cav) * 0.7), 0.04 * np.ones(len(p))
    return d, paint, []


@scrap(0.27, (1.08, 0.72, 1.0), 1000)
def cornflake(p):
    x, y, z = xyz(p)
    q = flat(p)
    h = 0.42 * x * x - 0.24 * z * z * (1 - x) + 0.22 * fbm(q, 1.9, 2, 14) - 0.1
    a, b, who = cells(q, 3.4, 40)
    h = h + 0.09 * step(0.17, 0.03, a) * (who > 0.4) + 0.035 * fbm(q, 9, 3, 2)
    d = sheet(p, h, 0.05, chipped(p, 17, 0.98, 8, 0.2), 0.04)

    def paint(p, n, cav):
        a, b, who = cells(flat(p), 3.4, 40)
        r = np.hypot(p[:, 0], p[:, 2])
        c = ramp(fbm(p, 3.5, 4, 6) + 0.5, (0.2, "d9822b"), (0.5, "f0a63a"), (0.8, "ffd070"))
        c = mix(c, rgb("ffdf94"), step(0.16, 0.04, a) * (who > 0.4) * 0.7)
        c = mix(c, rgb("9a4c1a"), step(0.62, 1.0, r + 0.35 * fbm(p, 6, 2, 3)) * 0.8)
        s, _, _ = cells(p, 14, 8)
        return mix(c, rgb("a85a20"), step(0.016, 0.008, s)), 0.25 * np.ones(len(p))
    return d, paint, []


@scrap(0.24, (1.1, 0.42, 1.0), 1500)
def rice(p):
    grains = [((-0.42, -0.12, -0.3), 0.5, 1), ((0.35, -0.1, -0.36), -0.35, 1), ((0.02, -0.13, 0.38), 0.15, 1), ((0.05, 0.13, -0.02), 1.15, 1), ((0.66, -0.24, 0.32), 1.9, 0.35)]
    d = np.full(p.shape[:-1], 9.0)
    for i, (c, a, tall) in enumerate(grains):
        q = p - np.array(c)
        u = q[..., 0] * np.cos(a) + q[..., 2] * np.sin(a)
        v = -q[..., 0] * np.sin(a) + q[..., 2] * np.cos(a) + 0.22 * u * u
        w = q[..., 1] + 0.12 * u * u
        e = np.sqrt((u / 0.5) ** 2 + (v / (0.19 if tall == 1 else 0.3)) ** 2 + (w / (0.18 * tall)) ** 2)
        d = smin(d, (e - 1) * 0.13, 0.05)
    x, y, z = xyz(p)
    film = puddle(p, (0.05, -0.29, 0), 0.74, 0.62, 0.05, 5)
    d = smin(d, film, 0.05) + 0.012 * fbm(p, 9, 2, 6)
    d = np.maximum(d, -(y + 0.33))

    def paint(p, n, cav):
        c = ramp(fbm(p, 3, 3, 9) + 0.5, (0.3, "e9d6a6"), (0.6, "fbf3da"), (0.9, "fffdf2"))
        c = mix(c, rgb("d1a660"), step(-0.2, -0.32, p[:, 1]) * 0.75)
        c = mix(c, rgb("b87f3c"), step(0.05, 0.4, fbm(p, 2.2, 3, 33)) * 0.55)
        s, _, who = cells(p, 7, 3)
        c = mix(c, rgb("5b3a26"), step(0.032, 0.02, s) * (who > 0.7))
        return mix(c, rgb("b98a55"), step(0.6, 0.95, cav) * 0.8), 0.55 * np.ones(len(p))
    return d, paint, [("hair", curve([(-0.95, -0.28, 0.5), (-0.4, 0.1, 0.12), (0.1, 0.34, 0.1), (0.5, 0.12, -0.2), (0.95, -0.26, -0.75)]), 0.014, "3b2a22")]


@scrap(0.33, (1.08, 0.5, 0.95), 1100)
def cheese(p):
    x, y, z = xyz(p)
    q = flat(p)
    h = -0.26 * step(0.1, 0.95, x) + 0.16 * step(-0.35, -1.0, x) + 0.05 * fbm(q, 2, 2, 3)
    out = smax(smax(z * 0.86 + x * 0.42 - 0.66, -z * 0.94 + x * 0.3 - 0.7, 0.05), -x - 0.88, 0.05) + 0.07 * fbm(q, 4, 3, 7)
    out = smax(out, 0.36 - np.hypot(x - 0.42, z - 0.92), 0.04)
    out = smax(out, 0.3 - np.hypot(x + 0.12, z - 1.02), 0.04)  # tooth marks
    d = smax(np.abs(y - h) - 0.17 + 0.03 * fbm(p, 5, 3, 2), out, 0.05)
    for c, r in [((-0.45, 0.17, -0.12), 0.21), ((0.1, 0.1, -0.35), 0.15), ((0.3, -0.02, 0.18), 0.12), ((-0.72, 0.1, 0.35), 0.13), ((-0.2, -0.05, 0.42), 0.09), ((0.63, -0.1, -0.08), 0.07)]:
        d = smax(d, -ball(p, c, r), 0.03)
    split = np.abs(z + 0.5 * x + 0.32 + 0.12 * fbm(q, 5, 2, 8)) - 0.014 * step(-0.3, -0.85, x)
    d = smax(d, -np.where(x < -0.3, split, 9), 0.015)
    drops = np.minimum.reduce([ball(p, c, (r, r * 0.6, r)) for c, r in [((-0.1, 0.17, 0.05), 0.06), ((0.02, 0.15, 0.2), 0.04), ((-0.62, 0.27, -0.35), 0.05), ((0.42, 0.02, -0.12), 0.045)]])
    d = smin(d, drops, 0.015)

    def paint(p, n, cav):
        x, y, z = xyz(p)
        rim = np.maximum(np.maximum(z * 0.86 + x * 0.42 - 0.66, -z * 0.94 + x * 0.3 - 0.7), -x - 0.88)
        c = ramp(fbm(p, 3, 4, 2) + 0.5, (0.2, "ffbf2e"), (0.55, "ffd84f"), (0.9, "ffee94"))
        c = mix(c, rgb("e08a1e"), step(-0.16, 0.05, rim + 0.12 * fbm(p, 6, 3, 9)) * 0.85)
        c = mix(c, rgb("8f4512"), step(-0.05, 0.06, rim + 0.1 * fbm(p, 9, 3, 5)) * 0.6)
        c = mix(c, rgb("d07c1c"), step(0.55, 0.9, cav) * 0.8)
        return c, np.clip(0.55 - 0.6 * step(-0.15, 0.0, rim), 0.05, 1)
    return d, paint, []


@scrap(0.40, (1.08, 0.6, 1.0), 1000)
def crisp(p):
    x, y, z = xyz(p)
    q = flat(p)
    h = 0.42 * x * x - 0.36 * z * z + 0.12 * x * z + 0.03 * fbm(q, 3, 2, 3)
    a, b, who = cells(q, 4.5, 60)
    rise = (who > 0.55) * np.sqrt(np.clip(1 - (a / 0.11) ** 2, 0, 1)) * 0.07
    a2, _, _ = cells(q, 13, 61)
    h = h + rise + 0.018 * step(0.05, 0.01, a2)
    out = np.minimum(chipped(p, 5, 0.98, 6, 0.1), 9)
    out = np.maximum(out, np.sqrt((x / 1.02) ** 2 + (z / 0.94) ** 2) - 1)
    d = sheet(p, h, 0.032, out, 0.02)
    cr = 9.0
    g = np.random.default_rng(6)
    for _ in range(9):
        cx, cz = g.uniform(-0.55, 0.55, 2)
        cy = 0.42 * cx * cx - 0.36 * cz * cz + 0.12 * cx * cz + 0.06
        t = g.uniform(0, 3)
        u, v = (x - cx) * np.cos(t) + (z - cz) * np.sin(t), -(x - cx) * np.sin(t) + (z - cz) * np.cos(t)
        cr = np.minimum(cr, np.maximum(np.maximum(np.abs(u), np.abs(v)), np.abs(y - cy)) - g.uniform(0.025, 0.045))
    d = np.minimum(d, cr)

    def paint(p, n, cav):
        x, y, z = xyz(p)
        a, b, who = cells(flat(p), 4.5, 60)
        r = np.sqrt((x / 1.02) ** 2 + (z / 0.94) ** 2)
        c = ramp(fbm(p, 2.5, 4, 8) + 0.5, (0.2, "e9b23f"), (0.6, "f8d467"), (0.9, "ffe996"))
        c = mix(c, rgb("fff0b0"), (who > 0.55) * step(0.1, 0.05, a) * 0.6)
        c = mix(c, rgb("b5651d"), (who > 0.55) * step(0.03, 0.0, np.abs(a - 0.11)) * 0.6)
        c = mix(c, rgb("a4571c"), step(0.72, 1.0, r + 0.25 * fbm(p, 4, 3, 1)) * 0.9)
        c = mix(c, rgb("7a3a14"), step(0.16, 0.34, fbm(p, 2.8, 3, 77)) * 0.7)
        s, _, w2 = cells(p, 11, 5)
        c = mix(c, rgb("c23a1e"), step(0.026, 0.014, s) * (w2 > 0.5) * 0.9)
        c = mix(c, rgb("4f7a2e"), step(0.026, 0.014, s) * (w2 < 0.14))
        g = np.random.default_rng(6)
        for _ in range(9):
            cx, cz = g.uniform(-0.55, 0.55, 2)
            cy = 0.42 * cx * cx - 0.36 * cz * cz + 0.12 * cx * cz + 0.06
            g.uniform(0, 3), g.uniform(0.025, 0.045)
            near = np.sqrt((x - cx) ** 2 + (y - cy) ** 2 + (z - cz) ** 2)
            c = mix(c, rgb("fffdf6"), step(0.075, 0.06, near) * (y > cy - 0.02))
        return c, 0.5 * np.ones(len(p))
    return d, paint, []


@scrap(0.52, (1.05, 0.36, 1.05), 1500)
def biscuit(p):
    x, y, z = xyz(p)
    q = flat(p)
    round_ = np.hypot(x + 0.1, z + 0.35) - 1.08
    broke = z * 0.9 + 0.3 * x - 0.42 + 0.2 * fbm(q, 3, 3, 11) + 0.08 * fbm(p, 9, 3, 12)
    side = x * 0.9 - 0.25 * z - 0.66 + 0.2 * fbm(q, 3, 3, 15) + 0.08 * fbm(p, 9, 3, 16)
    a, b, who = cells(q, 2.6, 70)
    crack = step(0.05, 0.0, b - a + 0.04 * fbm(q, 8, 2, 3))
    top = 0.2 - 0.16 * step(-0.4, 0.05, round_) - 0.09 * crack + 0.025 * fbm(p, 9, 3, 2)
    d = smax(smax(y - top, -y - 0.2, 0.03), smax(round_, np.maximum(broke, side), 0.03), 0.04) * 0.8
    d = np.where((broke > -0.12) | (side > -0.12), pores(p, d, 8, 71, 0.62, 0.3), d)
    chips = [((-0.35, 0.19, -0.5), 0.17), ((0.25, 0.18, -0.62), 0.14), ((-0.65, 0.17, 0.0), 0.15), ((0.12, 0.19, -0.05), 0.18), ((-0.25, 0.03, 0.46), 0.16), ((0.62, 0.02, -0.2), 0.13)]
    for i, (c, r) in enumerate(chips):
        d = np.minimum(d, ball(p, c, (r, r * 0.75, r * 0.9)) + 0.03 * fbm(p, 6, 2, 80 + i))

    def paint(p, n, cav):
        x, y, z = xyz(p)
        q = flat(p)
        broke = z * 0.9 + 0.3 * x - 0.42 + 0.2 * fbm(q, 3, 3, 11) + 0.08 * fbm(p, 9, 3, 12)
        side = x * 0.9 - 0.25 * z - 0.66 + 0.2 * fbm(q, 3, 3, 15) + 0.08 * fbm(p, 9, 3, 16)
        torn = step(-0.1, -0.03, np.maximum(broke, side))
        c = ramp(fbm(p, 4, 4, 7) + 0.5, (0.2, "bb7532"), (0.55, "d9984a"), (0.9, "efbd70"))
        c = mix(c, rgb("8f4f20"), step(-0.3, 0.0, np.hypot(x + 0.1, z + 0.35) - 1.08) * 0.65)
        c = mix(c, ramp(fbm(p, 9, 3, 6) + 0.5, (0.2, "d9a058"), (0.8, "f7d898")), torn)
        c = mix(c, rgb("7d4319"), step(0.55, 0.9, cav) * 0.75)
        wet = 0.05 * np.ones(len(p))
        for i, (k, r) in enumerate(chips):
            on = step(0.02, 0.005, ball(p, k, (r, r * 0.75, r * 0.9)) + 0.03 * fbm(p, 6, 2, 80 + i))
            c = mix(c, ramp(fbm(p, 6, 2, 9) + 0.5, (0.3, "3a1c14"), (0.8, "5e3020")), on)
            wet = np.maximum(wet, 0.6 * on)
        return c, wet
    return d, paint, []


@scrap(0.31, (1.05, 0.45, 0.95), 1000)
def chocolate(p):
    x, y, z = xyz(p)
    q = flat(p)
    broke = x * 0.92 + z * 0.3 - 0.5 + 0.14 * fbm(p, 3, 3, 4)
    bx = np.maximum(np.abs(x + 0.05) - 0.82, np.abs(z) - 0.7)
    top = 0.2 - 0.18 * step(-0.2, -0.02, bx) - 0.05 * step(-0.3, -0.34, bx) * 0
    u, w = z / 0.34, -(x + 0.27) / 0.34  # a heart, pressed into the bar
    heart = np.abs(np.hypot(u, w * 1.1 - 0.75 * np.sqrt(np.abs(u)) + 0.25) - 0.95) * 0.34 - 0.04
    top = top + 0.05 * step(0.03, -0.01, heart)
    melt = puddle(p, (0.4, -0.24, 0.2), 0.52, 0.55, 0.07, 8)
    d = smax(smax(y - top, -y - 0.28, 0.03), smax(bx, broke, 0.02), 0.03)
    # Her fingertip was here.
    f = np.hypot(x - 0.18, (z + 0.45) * 1.2)
    ridges = 0.012 * np.sin(np.hypot(x - 0.1, z + 0.75) * 75)
    d = smax(d, -(ball(p, (0.15, 0.5, -0.42), 0.4) + ridges), 0.03)
    d = np.maximum(smin(d, melt, 0.1), -(y + 0.32)) + 0.012 * fbm(p, 6, 3, 3)

    def paint(p, n, cav):
        x, y, z = xyz(p)
        broke = x * 0.92 + z * 0.3 - 0.5 + 0.14 * fbm(p, 3, 3, 4)
        c = ramp(fbm(p, 3, 3, 5) + 0.5, (0.2, "4a2317"), (0.6, "6d3823"), (0.95, "8a4c30"))
        bloom = step(0.02, 0.35, fbm(p, 4, 4, 40)) * step(0.0, 0.7, n[:, 1])
        c = mix(c, rgb("b9927c"), bloom * 0.55)
        c = mix(c, rgb("a76a45"), step(0.42, 0.25, cav) * 0.5)
        c = mix(c, rgb("2b120d"), step(0.6, 0.9, cav) * 0.8)
        s, _, who = cells(p, 6, 3)
        c = mix(c, rgb("d9c6a8"), step(0.035, 0.022, s) * (who > 0.72) * (y < 0.0))
        return c, 0.35 + 0.6 * step(-0.1, -0.22, y) - 0.3 * bloom
    return d, paint, [("lint", curve([(0.55, -0.2, 0.62), (0.8, -0.1, 0.4), (0.7, 0.02, 0.15), (0.95, -0.14, 0.0)]), 0.013, "e88aa6")]


@scrap(0.60, (1.05, 0.5, 1.05), 1500)
def pepperoni(p):
    x, y, z = xyz(p)
    q = flat(p)
    r = np.hypot(x, z)
    a = np.arctan2(z, x)
    h = 0.3 * step(0.45, 1.05, r) * (1 + 0.45 * np.sin(2 * a + 0.6) + 0.2 * np.sin(5 * a)) - 0.16 + 0.03 * fbm(q, 3, 3, 4)
    out = r - 0.96 - 0.03 * fbm(q, 4, 2, 5)
    for c, k in [((0.98, 0.55), 0.3), ((0.72, 0.86), 0.28), ((0.32, 1.02), 0.27)]:
        out = smax(out, k - np.hypot(x - c[0], z - c[1]) - 0.02 * fbm(q, 9, 2, 6), 0.02)
    a1, b1, who = cells(q, 5.5, 90)
    d = sheet(p, h - 0.02 * step(0.07, 0.03, a1) * (who > 0.5), 0.065 + 0.018 * fbm(p, 9, 3, 2), out, 0.04)
    drops = [ball(p, (cx, cy, cz), (k, k * 0.4, k)) for cx, cy, cz, k in [(-0.2, -0.09, 0.1, 0.13), (0.15, -0.09, -0.25, 0.09), (-0.42, -0.08, -0.22, 0.07), (0.1, -0.09, 0.32, 0.06), (0.36, -0.085, 0.02, 0.05)]]
    d = smin(d, np.minimum.reduce(drops), 0.02)

    def paint(p, n, cav):
        x, y, z = xyz(p)
        r = np.hypot(x, z)
        c = ramp(fbm(p, 4, 4, 3) + 0.5, (0.2, "96200f"), (0.5, "c23a1c"), (0.85, "e0592c"))
        a1, b1, who = cells(flat(p) + 0.03 * fbm(p, 9, 2, 1)[:, None], 5.5, 90)
        c = mix(c, rgb("f3ab74"), step(0.075, 0.045, a1) * (who > 0.5) * 0.9)
        a2, b2, w2 = cells(p, 12, 91)
        c = mix(c, rgb("e88a55"), step(0.036, 0.022, a2) * (w2 > 0.4) * 0.8)
        c = mix(c, rgb("2f0d0a"), step(0.032, 0.02, a2) * (w2 < 0.13))
        c = mix(c, rgb("5c140c"), step(0.78, 0.98, r + 0.2 * fbm(p, 5, 3, 8)) * 0.9)
        c = mix(c, rgb("260d0b"), step(0.16, 0.36, fbm(p, 2.4, 3, 55)) * step(0.7, 1.0, r) * 0.9)
        grease = step(0.62, 0.3, r + 0.35 * fbm(p, 3, 3, 9)) * (n[:, 1] > 0)
        c = mix(c, rgb("ff8a2a"), grease * 0.4)
        return c, 0.45 + 0.5 * grease
    return d, paint, []


NOODLES = [curve([(-1.0, -0.2, -0.25), (-0.5, -0.12, -0.55), (0.1, -0.16, -0.5), (0.5, -0.05, -0.1), (0.3, 0.05, 0.4), (-0.25, 0.02, 0.45), (-0.55, -0.14, 0.15), (-0.95, -0.2, 0.45)], 40),
    curve([(0.95, -0.2, -0.62), (0.45, -0.1, -0.45), (0.05, 0.08, -0.12), (-0.3, 0.1, 0.1), (0.05, -0.14, 0.75), (0.6, -0.2, 0.62), (0.98, -0.2, 0.25)], 36),
    curve([(-0.5, -0.2, -0.88), (-0.45, 0.02, -0.4), (-0.15, 0.15, -0.05), (0.35, 0.12, 0.08), (0.75, -0.18, 0.02)], 24)]


@scrap(0.60, (1.12, 0.38, 1.05), 2200)
def spaghetti(p):
    x, y, z = xyz(p)
    d = np.minimum.reduce([tube(p, c, 0.092) for c in NOODLES])
    sauce = ball(p, (0.0, -0.12, 0.02), (0.72, 0.17, 0.58)) + 0.26 * fbm(p, 2.7, 3, 6)
    d = smin(d, sauce, 0.07)
    bits = [((0.2, 0.06, 0.2), 0.12), ((-0.25, 0.08, -0.15), 0.1), ((0.0, 0.02, -0.32), 0.09), ((-0.1, 0.08, 0.32), 0.08), ((0.45, -0.05, 0.3), 0.09)]
    d = smin(d, np.minimum.reduce([ball(p, c, r) for c, r in bits]) + 0.06 * fbm(p, 8, 3, 7), 0.02)
    d = np.maximum(d + 0.008 * fbm(p, 12, 2, 2), -(y + 0.28))

    def paint(p, n, cav):
        x, y, z = xyz(p)
        line = np.minimum.reduce([tube(p, k, 0.092) for k in NOODLES])
        c = ramp(fbm(p, 4, 3, 3) + 0.5, (0.2, "e3b25a"), (0.6, "f6d68a"), (0.95, "ffeab4"))
        r = np.hypot(x, z)
        red = ramp(fbm(p, 4, 4, 8) + 0.5, (0.2, "8e1d10"), (0.55, "c5371b"), (0.9, "e8652f"))
        c = mix(c, red, np.maximum(step(0.01, 0.045, line), step(0.95, 0.5, r + 0.7 * fbm(p, 2.6, 4, 21) + 0.3 * n[:, 1])))
        for k, q in bits:
            c = mix(c, ramp(fbm(p, 12, 2, 4) + 0.5, (0.2, "4a2216"), (0.8, "7e4226")), step(0.05, 0.02, ball(p, k, q) + 0.06 * fbm(p, 8, 3, 7)))
        s, _, who = cells(p, 6, 12)
        c = mix(c, rgb("4d7a2c"), step(0.05, 0.034, s) * (who > 0.8))
        c = mix(c, rgb("6d150e"), step(0.6, 0.95, cav) * 0.7)
        dry = step(0.75, 1.0, r)
        return mix(c, rgb("bb7f35"), dry * 0.55), 0.75 - 0.5 * dry
    return d, paint, []


@scrap(0.62, (1.1, 0.5, 1.0), 1700)
def lettuce(p):
    x, y, z = xyz(p)
    q = flat(p)
    r = np.hypot(x / 1.0, z / 0.85)
    a = np.arctan2(z, x)
    out = r - 0.98 + 0.13 * fbm(q, 4, 4, 5) + 0.06 * np.sin(9 * a)
    out = np.maximum(out, 0.55 - np.hypot(x - 0.95, z - 0.75) + 0.12 * fbm(q, 6, 3, 6))
    edge = step(0.35, 1.0, r)
    h = -0.12 + edge * (0.15 * np.sin(6 * a + 2 * fbm(q, 2, 2, 3)) + 0.09 * np.sin(13 * a)) + 0.12 * fbm(q, 2, 3, 9) + 0.12 * edge
    a1, b1, _ = cells(q, 5, 31)
    h = h + 0.05 * step(0.0, 0.08, b1 - a1)
    rib = np.abs(z + 0.12 * np.sin(2.2 * x)) - 0.1 * (0.75 - 0.6 * x) * step(1.0, 0.2, x)
    thick = 0.022 + 0.075 * step(0.05, -0.04, rib)
    for t in [(-0.55, 1), (-0.2, -1), (0.1, 1), (0.35, -1)]:
        v = np.abs((x - t[0]) - 0.8 * t[1] * z) - 0.02
        thick = np.maximum(thick, 0.022 + 0.03 * step(0.03, 0.0, v) * (z * t[1] > 0))
    d = sheet(p, h, thick, out, 0.02)

    def paint(p, n, cav):
        x, y, z = xyz(p)
        q = flat(p)
        r = np.hypot(x / 1.0, z / 0.85)
        c = ramp(fbm(q, 3, 4, 4) + 0.5, (0.2, "4c7f22"), (0.55, "7fb03a"), (0.9, "b4d765"))
        rib = np.abs(z + 0.12 * np.sin(2.2 * x)) - 0.1 * (0.75 - 0.6 * x) * step(1.0, 0.2, x)
        c = mix(c, rgb("e9efc0"), step(0.09, -0.03, rib) * 0.9)
        for t in [(-0.55, 1), (-0.2, -1), (0.1, 1), (0.35, -1)]:
            c = mix(c, rgb("cfe39a"), step(0.05, 0.0, np.abs((x - t[0]) - 0.8 * t[1] * z) - 0.01) * (z * t[1] > 0) * 0.7)
        a1, b1, _ = cells(q, 5, 31)
        c = mix(c, rgb("3b6a1c"), step(0.05, 0.0, b1 - a1) * 0.45)
        rot = step(0.62, 1.02, r + 0.55 * fbm(q, 2.6, 4, 13))
        c = mix(c, rgb("b39a35"), rot * 0.75)
        c = mix(c, rgb("5a3714"), step(0.55, 1.0, rot) * 0.9)
        slime = step(0.1, 0.32, fbm(q, 2.2, 3, 66))
        return mix(c, rgb("4f3d16"), slime * 0.7), 0.35 + 0.6 * np.maximum(slime, rot * 0.7)
    return d, paint, []


@scrap(0.50, (1.15, 0.62, 1.05), 1700)
def grape(p):
    x, y, z = xyz(p)
    q = flat(p)
    skin = ball(p, (-0.12, -0.02, 0), (0.86, 0.5, 0.72))
    a = np.arctan2(z, x + 0.12)
    fold = np.abs(np.sin(5 * a + 3 * fbm(p, 1.6, 2, 3)))
    skin = skin + 0.05 * (1 - fold) * step(0.1, 0.8, np.hypot(x, z)) + 0.05 * fbm(p, 2.5, 3, 4)
    split = np.abs(z - 0.25 * x + 0.16 * fbm(p, 3.2, 3, 7)) - 0.27 * step(-0.45, 0.85, x)
    split = np.where(y > -0.32, split, 9)
    d = smax(skin, -smax(split, -(skin + 0.12), 0.02), 0.04)
    flesh = ball(p, (0.2, -0.02, 0.06), (0.74, 0.4, 0.42)) + 0.1 * fbm(p, 4, 3, 9)
    flesh = smin(flesh, ball(p, (0.72, -0.25, 0.2), (0.36, 0.2, 0.34)) + 0.13 * fbm(p, 5, 3, 10), 0.08)
    d = smin(d, flesh, 0.015)
    seed = ball(p, (0.6, 0.0, 0.0), (0.17, 0.08, 0.1))
    juice = puddle(p, (0.2, -0.46, 0.08), 0.78, 0.76, 0.05, 11)
    d = smin(smin(d, seed, 0.02), juice, 0.05)
    scar = ball(p, (-0.93, 0.08, 0), (0.09, 0.12, 0.12))
    d = np.maximum(smin(d, scar, 0.02), -(y + 0.5))

    def paint(p, n, cav):
        x, y, z = xyz(p)
        q = flat(p)
        split = np.abs(z - 0.25 * x + 0.16 * fbm(p, 3.2, 3, 7)) - 0.27 * step(-0.45, 0.85, x)
        a = np.arctan2(z, x + 0.12)
        sk = ball(p, (-0.12, -0.02, 0), (0.86, 0.5, 0.72)) + 0.05 * (1 - np.abs(np.sin(5 * a + 3 * fbm(p, 1.6, 2, 3)))) * step(0.1, 0.8, np.hypot(x, z)) + 0.05 * fbm(p, 2.5, 3, 4)
        on_skin = (np.abs(sk) < 0.035) & (split > -0.01) & (y > -0.42)
        c = ramp(fbm(p, 5, 3, 3) + 0.5 + 0.3 * step(0.4, 0.8, cav) * -1, (0.1, "9db054"), (0.5, "cddc84"), (0.9, "eff3bd"))
        dark = ramp(fbm(p, 2.6, 4, 5) + 0.5, (0.2, "3d1540"), (0.55, "6c2a6e"), (0.9, "9a4a94"))
        dark = mix(dark, rgb("b7a3cf"), step(0.02, 0.3, fbm(p, 3.5, 4, 25)) * step(0.0, 0.8, n[:, 1]) * 0.5)
        rot = step(0.12, 0.3, fbm(p, 1.7, 3, 71))
        dark = mix(dark, rgb("4a2a1c"), rot * 0.8)
        c = np.where(on_skin[:, None], dark, c)
        c = mix(c, rgb("a02a5a"), step(0.06, 0.0, split) * step(-0.08, 0.0, split) * 0.6 * ~on_skin)
        c = mix(c, rgb("a5527c"), step(-0.4, -0.45, y) * 0.65)
        c = mix(c, rgb("6b3d1e"), step(0.03, 0.01, ball(p, (0.6, 0.0, 0.0), (0.17, 0.08, 0.1))))
        c = mix(c, rgb("8a6a3a"), step(0.03, 0.0, ball(p, (-0.93, 0.08, 0), (0.09, 0.12, 0.12))))
        c = mix(c, rgb("4d2438"), step(0.65, 0.95, cav) * 0.5)
        return c, np.where(on_skin, 0.55 - 0.3 * rot, 1.0)
    return d, paint, [("hair", curve([(0.9, -0.42, 0.75), (0.72, -0.08, 0.3), (0.45, 0.3, 0.12), (0.15, 0.4, -0.35), (0.3, -0.1, -0.85), (0.5, -0.45, -0.98)]), 0.008, "d9b66c")]


@scrap(0.60, (1.05, 0.45, 1.0), 1900)
def mouldy(p):
    x, y, z = xyz(p)
    q = flat(p)
    crust = z + 0.72 - 0.2 * x * x + 0.05 * fbm(q, 3, 2, 9)
    out = np.maximum(chipped(p, 44, 0.98, 6, 0.2), -crust)
    d = smax(np.abs(y + 0.05 - 0.09 * fbm(q, 1.8, 2, 2)) - 0.2 - 0.05 * fbm(p, 6, 3, 3), out, 0.06)
    inner = pores(p, pores(p, d, 4.2, 101, 0.6, 0.3), 10, 102, 0.62, 0.25)
    d = np.where(crust > 0.12, inner, d)
    m = -9.0 * np.ones_like(x)
    for (cx, cz), r in MOULD:
        m = np.maximum(m, r - np.hypot(x - cx, z - cz) + 0.13 * fbm(q, 4, 3, 7))
    fur = smax(y - 0.13 - 0.12 * np.clip(m, 0, 0.4) / 0.4 - 0.05 * fbm(p, 11, 3, 8), np.maximum(-m, -y + 0.0), 0.05)
    d = smin(d, smax(fur, out - 0.02, 0.05), 0.03)

    def paint(p, n, cav):
        x, y, z = xyz(p)
        q = flat(p)
        crust = z + 0.72 - 0.2 * x * x + 0.05 * fbm(q, 3, 2, 9)
        c = ramp(fbm(p, 5, 3, 3) + 0.5, (0.2, "c9b27c"), (0.6, "e3d2a0"), (0.9, "f1e6c0"))
        c = mix(c, rgb("9a7a48"), step(0.55, 0.9, cav) * 0.8)
        c = mix(c, ramp(fbm(p, 7, 3, 1) + 0.5, (0.3, "6b3c1e"), (0.8, "a3642f")), step(0.18, 0.08, crust))
        m = np.full(len(p), -9.0)
        for (cx, cz), r in MOULD:
            m = np.maximum(m, r - np.hypot(x - cx, z - cz) + 0.13 * fbm(q, 4, 3, 7))
        up = step(-0.02, 0.1, y)
        c = mix(c, rgb("8a9a62"), step(-0.22, -0.02, m) * up * 0.6)
        c = mix(c, rgb("f2f4ec"), step(-0.04, 0.03, m) * up)
        g = ramp(fbm(p, 10, 3, 5) + 0.5 + 0.4 * (0.5 - cav), (0.2, "2f5d4e"), (0.55, "5a8f73"), (0.9, "9cc3a0"))
        c = mix(c, g, step(0.07, 0.17, m) * up)
        c = mix(c, rgb("23383a"), step(0.26, 0.4, m) * up * 0.7)
        c = mix(c, rgb("d98a92"), step(0.24, 0.42, fbm(q, 2.1, 2, 90)) * step(0.0, -0.2, m) * 0.6)
        return c, 0.0 * x
    g = np.random.default_rng(8)
    fuzz = []
    for (cx, cz), r in MOULD:
        for _ in range(int(420 * r)):
            a, k = g.uniform(0, 6.28), r * np.sqrt(g.uniform(0, 0.8))
            fuzz.append(("fuzz", (cx + np.cos(a) * k, cz + np.sin(a) * k), g.uniform(0.05, 0.11), g.uniform(-0.05, 0.05, 2), "dfe9dc" if g.random() < 0.6 else "31504a"))
    return d, paint, fuzz


MOULD = [((-0.28, 0.12), 0.42), ((0.42, -0.2), 0.3), ((0.3, 0.52), 0.2), ((-0.7, -0.35), 0.17)]


@scrap(0.34, (1.05, 0.55, 0.95), 1500)
def chewed(p):
    x, y, z = xyz(p)
    g = np.random.default_rng(4)
    d = np.full(x.shape, 9.0)
    for i in range(17):
        a, r = i * 2.4, 0.6 * np.sqrt((i + 0.5) / 17)
        c = (np.cos(a) * r, -0.2 + (0.3 - 0.45 * r) * g.uniform(0.6, 1), np.sin(a) * r * 0.85)
        d = smin(d, ball(p, c, g.uniform(0.17, 0.29, 3) * (1, 0.8, 1)), 0.09)
    a, b, who = cells(p * np.array([1.0, 1.6, 1.0]), 3.0, 77)
    fibre = 0.022 * np.sin(38 * (x * np.cos(who * 6) + z * np.sin(who * 6)) + 6 * fbm(p, 3, 2, 2))
    d = d + 0.06 * fbm(p, 4, 3, 3) + 0.05 * step(0.05, 0.0, b - a) + fibre * (who < 0.45)
    # Marks of two teeth.
    for cx, t in [(-0.28, 0.25), (0.16, 0.12)]:
        u, v = (x - cx) * np.cos(t) + z * np.sin(t), -(x - cx) * np.sin(t) + z * np.cos(t)
        d = smax(d, -np.maximum(np.maximum(np.abs(u) - 0.19, np.abs(v - 0.05) - 0.055), 0.0 - y + 0.02), 0.06)
    spit = puddle(p, (0.03, -0.39, 0.05), 0.82, 0.7, 0.05, 11)
    d = smin(d, spit, 0.06)
    d = np.minimum(d, np.minimum.reduce([ball(p, c, r) for c, r in SPIT]))
    d = np.maximum(d, -(y + 0.42))

    def paint(p, n, cav):
        x, y, z = xyz(p)
        a, b, who = cells(p * np.array([1.0, 1.6, 1.0]), 3.0, 77)
        stops = [(0.0, "7a3b26"), (0.45, "d8bd83"), (0.66, "6f8f36"), (0.79, "d9772c"), (0.88, "b23a2a")]
        c = np.zeros((len(p), 3))
        for t, s in stops:
            c = np.where((who >= t)[:, None], rgb(s), c)
        c = c * (0.86 + 0.5 * (fbm(p, 6, 4, 6) + 0.25))[:, None]
        c = mix(c, rgb("c7a778"), step(-0.05, 0.3, fbm(p, 3, 3, 19)) * 0.5)
        c = mix(c, rgb("5a2f22"), step(0.55, 0.9, cav) * 0.7)
        c = mix(c, rgb("dcd9c0"), step(-0.24, -0.34, y) * 0.88)
        for k, r in SPIT:
            c = mix(c, rgb("f4f6ee"), step(0.03, 0.0, ball(p, k, r)) * 0.75)
        return np.clip(c, 0, 1), np.ones(len(p))
    return d, paint, [("hair", curve([(-0.95, -0.38, -0.5), (-0.6, 0.12, -0.35), (-0.05, 0.36, 0.1), (0.4, 0.14, 0.5), (0.2, -0.3, 0.92)]), 0.011, "2c2230"),
        ("spit", curve([(-0.3, 0.02, 0.1), (-0.36, 0.17, 0.14), (-0.5, 0.05, 0.28), (-0.6, -0.12, 0.38)]), 0.016, "eef2e6"),
        ("spit", curve([(0.3, 0.05, -0.15), (0.45, 0.13, -0.3), (0.62, -0.05, -0.42), (0.75, -0.36, -0.5)]), 0.015, "eef2e6")]


SPIT = [((0.62, -0.32, 0.3), 0.07), ((0.7, -0.33, 0.42), 0.05), ((0.55, -0.33, 0.45), 0.045), ((-0.62, -0.32, 0.42), 0.06), ((-0.52, -0.33, 0.52), 0.045), ((0.1, -0.33, 0.72), 0.055), ((0.22, -0.34, 0.76), 0.035)]


@scrap(0.42, (1.08, 0.3, 1.02), 1300)
def trodden(p):
    x, y, z = xyz(p)
    q = flat(p)
    r = np.hypot(x, z / 0.9)
    a = np.arctan2(z, x)
    ray = np.zeros_like(x)
    g = np.random.default_rng(12)
    for t in g.uniform(-np.pi, np.pi, 9):
        w = np.abs(np.angle(np.exp(1j * (a - t + 0.5 * fbm(q, 3, 2, 5))))) * r
        ray = np.maximum(ray, step(0.05, 0.015, w) * step(0.35, 0.8, r))
    out = r - 0.86 + 0.24 * fbm(q, 2.6, 4, 6)
    # The skin of her sole left its lines in it.
    lines = np.sin(78 * (np.hypot(x + 1.4, z - 0.5) + 0.05 * fbm(q, 2, 2, 7)))
    top = 0.08 + 0.05 * fbm(q, 3, 3, 8) - 0.09 * step(-0.25, 0.0, out) + 0.016 * lines * step(0.0, -0.2, out) * step(-0.25, 0.1, fbm(q, 2.2, 2, 50))
    top = top - 0.12 * ray
    d = smax(smax(y - top, -y - 0.15, 0.02), out, 0.04) * 0.75
    lumps = 9.0
    for i in range(11):
        t, k = g.uniform(0, 6.28), 0.75 * np.sqrt(g.random())
        s = g.uniform(0.03, 0.075)
        lumps = np.minimum(lumps, ball(p, (np.cos(t) * k, 0.06, np.sin(t) * k * 0.9), (s, s * 0.8, s)) + 0.02 * fbm(p, 14, 2, 3))
    d = np.minimum(d, lumps)

    def paint(p, n, cav):
        x, y, z = xyz(p)
        q = flat(p)
        c = ramp(fbm(p, 4, 4, 3) + 0.5, (0.2, "a06f3a"), (0.55, "c9995a"), (0.9, "e6c48a"))
        lines = np.sin(78 * (np.hypot(x + 1.4, z - 0.5) + 0.05 * fbm(q, 2, 2, 7)))
        c = mix(c, rgb("5b4030"), step(0.2, -0.9, lines) * step(0.0, 0.5, n[:, 1]) * step(-0.25, 0.1, fbm(q, 2.2, 2, 50)) * 0.27)
        c = mix(c, rgb("50413b"), step(-0.05, 0.28, fbm(q, 2.3, 4, 31)) * 0.75)
        c = mix(c, rgb("33272a"), step(0.55, 0.85, cav) * 0.75)
        s, _, who = cells(p, 9, 14)
        c = mix(c, rgb("2a2024"), step(0.036, 0.022, s) * (who > 0.55))
        c = mix(c, rgb("d8d2cc"), step(0.03, 0.018, s) * (who < 0.12))
        return c, 0.15 + 0.35 * step(0.1, 0.4, fbm(q, 2.3, 4, 31))
    return d, paint, [("hair", curve([(-1.0, -0.13, 0.2), (-0.55, 0.13, 0.35), (0.0, 0.14, 0.2), (0.35, 0.13, -0.25), (0.3, 0.12, -0.6), (0.75, -0.12, -0.95)]), 0.01, "2c2230"),
        ("lint", curve([(0.25, 0.12, 0.35), (0.45, 0.16, 0.5), (0.65, 0.12, 0.35), (0.6, 0.08, 0.1), (0.95, -0.1, 0.12)]), 0.013, "e88aa6"),
        ("lint", curve([(-0.5, 0.1, -0.45), (-0.3, 0.2, -0.5), (-0.4, 0.17, -0.3), (-0.15, 0.12, -0.2)]), 0.012, "c9d3e8")]


@scrap(0.30, (1.08, 0.42, 0.95), 1300)
def grime(p):
    x, y, z = xyz(p)
    q = flat(p)
    rolls = [curve([(-0.9, -0.12, -0.3), (-0.3, 0.02, -0.12), (0.3, -0.02, -0.25), (0.85, -0.12, -0.05)], 14), curve([(-0.7, -0.14, 0.35), (-0.1, 0.03, 0.25), (0.5, -0.05, 0.4)], 12), curve([(-0.3, -0.05, -0.6), (0.05, 0.1, 0.0), (0.2, 0.0, 0.6)], 12)]
    d = np.minimum.reduce([tube(p, c, r * np.sin(np.linspace(0.35, 2.8, len(c)))) for c, r in zip(rolls, (0.2, 0.18, 0.15))])
    base = ball(p, (0, -0.22, 0.02), (0.72, 0.13, 0.5)) + 0.14 * fbm(q, 3, 3, 5)
    d = smin(d, base, 0.08) + 0.07 * fbm(p, 6, 4, 6)
    d = d + 0.018 * np.sin(40 * z + 14 * fbm(p, 2, 2, 3) + 10 * x)
    g = np.random.default_rng(3)
    for i in range(8):
        c = (g.uniform(-0.6, 0.6), g.uniform(-0.12, 0.1), g.uniform(-0.4, 0.45))
        d = np.minimum(d, ball(p, c, g.uniform(0.04, 0.09, 3)) + 0.02 * fbm(p, 12, 2, i))
    d = np.maximum(d, -(y + 0.3))

    def paint(p, n, cav):
        c = ramp(fbm(p, 3.5, 4, 3) + 0.5, (0.15, "3a2b2b"), (0.5, "6b5145"), (0.9, "a58873"))
        c = mix(c, rgb("c2a78e"), step(0.4, 0.22, cav) * 0.55)
        c = mix(c, rgb("241a1e"), step(0.55, 0.85, cav) * 0.85)
        s, _, who = cells(p, 8, 14)
        c = mix(c, rgb("d8c8a4"), step(0.045, 0.03, s) * (who > 0.8))
        c = mix(c, rgb("16110f"), step(0.04, 0.025, s) * (who < 0.25))
        return c, 0.2 + 0.4 * step(0.0, 0.35, fbm(p, 2.2, 3, 41))
    return d, paint, [("lint", curve([(-0.75, 0.1, 0.1), (-0.35, 0.28, -0.05), (0.0, 0.2, 0.2), (0.35, 0.26, 0.05), (0.75, -0.05, 0.35), (0.98, -0.2, 0.2)]), 0.013, "e88aa6"),
        ("hair", curve([(0.95, -0.28, -0.75), (0.4, 0.12, -0.35), (0.05, 0.3, 0.0), (-0.3, 0.2, 0.45), (-0.8, -0.28, 0.85)]), 0.012, "d9b66c"),
        ("lint", curve([(-0.1, 0.05, -0.55), (0.1, 0.2, -0.7), (0.32, 0.1, -0.55), (0.2, 0.02, -0.4)]), 0.012, "8fb0d8")]


# ---- from shape to mesh and pictures ----

def grid(box, n=230):
    s = 2 * max(box) / n
    axes = [np.arange(-b, b + s, s) for b in box]
    return np.stack(np.meshgrid(*axes, indexing="ij"), -1), s


def keep_large(v, f):
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    m = coo_matrix((np.ones(len(f) * 2), (np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]])), shape=(len(v),) * 2)
    _, lab = connected_components(m, directed=False)
    good = lab[f[:, 0]] == np.bincount(lab).argmax()
    f = f[good]
    used, back = np.unique(f, return_inverse=True)
    return v[used], back.reshape(-1, 3)


def strand(line, r, sides=3, tip=True):
    line = np.asarray(line)
    along = np.gradient(line, axis=0)
    along /= np.linalg.norm(along, axis=1)[:, None]
    side = np.cross(along, (0.3, 1, 0.2))
    side /= np.linalg.norm(side, axis=1)[:, None]
    up = np.cross(side, along)
    v, n, f = [], [], []
    for i, c in enumerate(line):
        w = r * (0.35 if tip and i in (0, len(line) - 1) else 1.0)
        for k in range(sides):
            a = 2 * np.pi * k / sides
            o = side[i] * np.cos(a) + up[i] * np.sin(a)
            v.append(c + o * w)
            n.append(o)
    for i in range(len(line) - 1):
        for k in range(sides):
            a, b = i * sides + k, i * sides + (k + 1) % sides
            f += [(a, b, a + sides), (b, b + sides, a + sides)]
    v, n, f = np.array(v), np.array(n), np.array(f)
    t = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    turn = (t * n[f[:, 0]]).sum(1) < 0
    f[turn] = f[turn][:, ::-1]
    return v, n, f


def build(name):
    s = SCRAPS[name]
    p, h = grid(s["box"])
    d, paint, extras = s["make"](p.astype(np.float32).astype(np.float64))
    d = np.pad(d.astype(np.float32), 2, constant_values=0.1)
    v, f, _, _ = marching_cubes(d, 0.0)
    v, f = keep_large(v, f)
    solid = (d < 0).astype(np.float32)
    # How deep in a dent each point lies: 0.5 on a plain, more in a hollow, less on an edge.
    cav = 0.55 * map_coordinates(gaussian_filter(solid, 3), v.T, order=1) + 0.45 * map_coordinates(gaussian_filter(solid, 8), v.T, order=1)
    soft = gaussian_filter(d, 0.8)
    n = np.stack([map_coordinates(np.gradient(soft, axis=i), v.T, order=1) for i in range(3)], -1)
    n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9
    v = (v - 2) * h - np.array(s["box"])
    if (np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]) * n[f[:, 0]]).sum() < 0:
        f = f[:, ::-1]
    thin = np.clip(cav / 0.5, 0, 2)
    col, wet = paint(v, n, np.clip((cav - 0.12) / 0.66, 0, 1))
    col = col * (1.1 - 0.32 * s["cavity"] * step(0.45, 1.35, thin))[:, None]
    # The low mesh follows the shape with its pores filled; the pictures show those.
    close = {"bread": 6, "toast": 6, "mouldy": 6, "biscuit": 5, "grime": 4}.get(name, 2)
    full = binary_fill_holes(solid > 0)
    grown = distance_transform_edt(~full) - close
    field = np.minimum(distance_transform_edt(grown <= 0) * -1.0 + close, 9) if close > 2 else d / h
    field = gaussian_filter(field.astype(np.float32), 1.4)[::2, ::2, ::2]
    lv, lf, _, _ = marching_cubes(field, 0.0)
    lv, lf = keep_large(lv, lf)
    lv = (lv * 2 - 2) * h - np.array(s["box"])
    a, b, c = (lv[lf[:, i]] for i in range(3))
    if (a * np.cross(b, c)).sum() < 0:
        lf = lf[:, ::-1]
    lv, lf = fast_simplification.simplify(lv.astype(np.float32), np.ascontiguousarray(lf).astype(np.int32), target_count=s["tris"], agg=1.5)
    vm, lf, uv = xatlas_unwrap(lv, lf)
    lv = lv[vm]
    tree = cKDTree(v)
    fn = np.cross(lv[lf[:, 1]] - lv[lf[:, 0]], lv[lf[:, 2]] - lv[lf[:, 0]])
    ln = np.zeros_like(lv)
    for i in range(3):
        np.add.at(ln, lf[:, i], fn)
    ln /= np.linalg.norm(ln, axis=1)[:, None] + 1e-12

    def sink(q, m):
        """From just above the low surface straight down to the real one."""
        at = q + m * 0.03
        done = np.zeros(len(q), bool)
        for _ in range(60):
            inside = map_coordinates(d, ((at + np.array(s["box"])) / h + 2).T, order=1, mode="nearest") < 0
            done |= inside
            at[~done] -= m[~done] * h * 0.5
        at[~done] = q[~done]
        return at
    tex, nrm, mask = bake(lv, ln, lf, uv, sink, tree, v, n, col, wet)
    # Thin things: each gets one plain spot on the picture.
    spots = {}
    parts = [(lv, ln, uv, lf)]
    for e in extras:
        if e[0] == "fuzz":
            _, (x, z), tall, lean, c = e
            top = v[(np.hypot(v[:, 0] - x, v[:, 2] - z) < 0.03)]
            if len(top) == 0:
                continue
            y = top[:, 1].max() - 0.02
            line = np.array([(x, y, z), (x + lean[0], y + tall, z + lean[1])])
            sv, sn, sf = strand(line, 0.0065, 3, False)
            sv[3:] = line[1] + (sv[3:] - line[1]) * 0.35
            wet_ = 0.0
        else:
            _, line, r, c = e
            sv, sn, sf = strand(line, r)
            wet_ = 1.0 if e[0] == "spit" else 0.3
        if (c, wet_) not in spots:
            spots[(c, wet_)] = len(spots)
        k = spots[(c, wet_)]
        at = (6 + 12 * k, CELL - 6)
        tex[CELL - 12:, 12 * k:12 * k + 12] = np.r_[rgb(c), wet_]
        nrm[CELL - 12:, 12 * k:12 * k + 12] = 0.0  # none: the mesh's own normal is used
        parts.append((sv, sn, np.tile((at[0] / CELL, at[1] / CELL), (len(sv), 1)), sf))
    out, base = [], 0
    for a, b, c, t in parts:
        out.append((a, b, c, t + base))
        base += len(a)
    V, N, U, F = [np.concatenate([o[i] for o in out]) for i in range(4)]
    V = V * s["size"]
    V[:, 1] -= V[:, 1].min()
    print(name, "high", len(f), "low", len(F), "size", np.round(np.ptp(V, axis=0), 3), flush=True)
    return dict(v=V.astype(np.float32), n=N.astype(np.float32), uv=U.astype(np.float32), f=F.astype(np.uint32),
        tex=(np.clip(tex, 0, 1) * 255 + 0.5).astype(np.uint8), nrm=(np.clip(nrm * 0.5 + 0.5, 0, 1) * 255 + 0.5).astype(np.uint8))


def xatlas_unwrap(v, f):
    a = xatlas.Atlas()
    a.add_mesh(v.astype(np.float32), f.astype(np.uint32))
    c = xatlas.ChartOptions()
    c.max_cost = 6.0
    o = xatlas.PackOptions()
    o.resolution = CELL - 16
    o.padding = 3
    o.create_image = False
    a.generate(c, o)
    vm, t, uv = a[0]
    size = np.array([a.width, a.height], float)
    # The bottom rows stay free for the plain spots.
    return vm, t.astype(np.int64), uv * size / size.max() * (CELL - 16) / CELL + 2 / CELL * 0


def bake(v, vn, f, uv, sink, tree, hv, hn, col, wet):
    pos = np.zeros((CELL, CELL, 3))
    way = np.zeros((CELL, CELL, 3))
    mask = np.zeros((CELL, CELL), bool)
    px = uv * CELL - 0.5
    for t in f:
        a, b, c = px[t]
        x0, y0 = np.maximum(np.floor(np.min([a, b, c], 0)).astype(int) - 1, 0)
        x1, y1 = np.minimum(np.ceil(np.max([a, b, c], 0)).astype(int) + 2, CELL)
        X, Y = np.meshgrid(np.arange(x0, x1), np.arange(y0, y1))
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(den) < 1e-9:
            continue
        u = ((b[1] - c[1]) * (X - c[0]) + (c[0] - b[0]) * (Y - c[1])) / den
        w = ((c[1] - a[1]) * (X - c[0]) + (a[0] - c[0]) * (Y - c[1])) / den
        ok = (u > -0.02) & (w > -0.02) & (u + w < 1.02)
        q = u[..., None] * v[t[0]] + w[..., None] * v[t[1]] + (1 - u - w)[..., None] * v[t[2]]
        pos[Y[ok], X[ok]] = q[ok]
        way[Y[ok], X[ok]] = (u[..., None] * vn[t[0]] + w[..., None] * vn[t[1]] + (1 - u - w)[..., None] * vn[t[2]])[ok]
        mask[Y[ok], X[ok]] = True
    dist, near = tree.query(sink(pos[mask], way[mask] / (np.linalg.norm(way[mask], axis=1)[:, None] + 1e-9)), k=3)
    w = 1 / (dist + 1e-4)
    w = (w / w.sum(1, keepdims=True))[..., None]
    tex, nrm = np.zeros((CELL, CELL, 4)), np.zeros((CELL, CELL, 3))
    tex[mask, :3] = (col[near] * w).sum(1)
    tex[mask, 3] = (wet[near] * w[..., 0]).sum(1)
    m = (hn[near] * w).sum(1)
    nrm[mask] = m / (np.linalg.norm(m, axis=1)[:, None] + 1e-9)
    # Spread the colours past the edges of each piece.
    _, (iy, ix) = distance_transform_edt(~mask, return_indices=True)
    return tex[iy, ix], nrm[iy, ix], mask


def write_glb(path, items):
    blob, views, acc, meshes, nodes = b"", [], [], [], []

    def add(a, kind, comp, target):
        nonlocal blob
        blob += b"\0" * (-len(blob) % 4)
        views.append(dict(buffer=0, byteOffset=len(blob), byteLength=a.nbytes, target=target))
        d = dict(bufferView=len(views) - 1, componentType=comp, count=len(a) if kind != "SCALAR" else a.size, type=kind)
        if kind == "VEC3":
            d["min"], d["max"] = a.min(0).tolist(), a.max(0).tolist()
        acc.append(d)
        blob += a.tobytes()
        return len(acc) - 1
    for name, m in items:
        at = dict(POSITION=add(m["v"], "VEC3", 5126, 34962), NORMAL=add(m["n"], "VEC3", 5126, 34962), TEXCOORD_0=add(m["uv"], "VEC2", 5126, 34962))
        meshes.append(dict(name=name, primitives=[dict(attributes=at, indices=add(m["f"].astype(np.uint16), "SCALAR", 5123, 34963))]))
        nodes.append(dict(name=name, mesh=len(meshes) - 1))
    blob += b"\0" * (-len(blob) % 4)
    js = json.dumps(dict(asset=dict(version="2.0"), scene=0, scenes=[dict(nodes=list(range(len(nodes))))], nodes=nodes, meshes=meshes, accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(blob))])).encode()
    js += b" " * (-len(js) % 4)
    with open(path, "wb") as o:
        o.write(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(blob)) + struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(blob), b"BIN\0") + blob)


def main():
    os.makedirs(CACHE, exist_ok=True)
    todo = [n for n in SCRAPS if n in sys.argv[1:] or not sys.argv[1:] or not os.path.exists(f"{CACHE}/{n}.pickle")]
    with ProcessPoolExecutor(3) as pool:
        for name, made in zip(todo, pool.map(build, todo)):
            pickle.dump(made, open(f"{CACHE}/{name}.pickle", "wb"))
    items = [(n, pickle.load(open(f"{CACHE}/{n}.pickle", "rb"))) for n in SCRAPS]
    rows = -(-len(items) // PER_ROW)
    tex = np.zeros((rows * CELL, PER_ROW * CELL, 4), np.uint8)
    nrm = np.zeros((rows * CELL, PER_ROW * CELL, 3), np.uint8)
    for i, (name, m) in enumerate(items):
        r, c = divmod(i, PER_ROW)
        tex[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL] = m["tex"]
        nrm[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL] = m["nrm"]
        m["uv"] = ((m["uv"] + (c, r)) / (PER_ROW, rows)).astype(np.float32)
    Image.fromarray(tex).save(HERE + "/props/scraps_colors.png")
    Image.fromarray(nrm).save(HERE + "/props/scraps_normals.png")
    write_glb(HERE + "/props/scraps.glb", items)


if __name__ == "__main__":
    main()
