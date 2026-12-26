"""Draws props/slime.png, the spit on your view. It tiles.

Real spit on a lens has no color of its own. A thick drop shows the whole room upside down,
is dark along one edge and bright along the other. It lands as puddles that run down and are
tied together by strings, and foam sits in heaps of small bubbles. Between all that is a
smeared film.

Red and green are how far the view is bent, blue is where it mirrors a light, and alpha is
how much darker (below a half) or whiter (above it) it is.

    python3 tools/draw_slime.py
"""
import numpy as np
from PIL import Image

N = 1024
random = np.random.default_rng(5)


def noise(across, down, sharp):
    """Soft noise that tiles, with this many bumps across and down."""
    f = np.fft.fftfreq(N) * N
    keep = np.exp(-((np.abs(np.hypot(f[None, :] / across, f[:, None] / down)) - 1.0) * sharp) ** 2)
    out = np.fft.ifft2(np.fft.fft2(random.standard_normal((N, N))) * keep).real
    return (out / out.std()).astype(np.float32)


def soften(a, r):
    f = np.fft.fftfreq(N)
    keep = np.exp(-2 * (np.pi * r) ** 2 * (f[None, :] ** 2 + f[:, None] ** 2))
    return np.fft.ifft2(np.fft.fft2(a) * keep).real.astype(np.float32)


def patch(cx, cy, r):
    """The cells around there, over the edge too, and how far they are from it."""
    rows = np.arange(int(cy - r), int(cy + r) + 1)
    cols = np.arange(int(cx - r), int(cx + r) + 1)
    return np.ix_(rows % N, cols % N), (cols - cx)[None, :].astype(np.float32), (rows - cy)[:, None].astype(np.float32)


wobble = noise(6, 4, 1.5), noise(5, 5, 1.5)
height = np.zeros((N, N), np.float32)
pools = np.zeros((N, N), np.float32)


def lump(cx, cy, r, tall=1.0, thick=1.0, into=height):
    """Runs into whatever is there already, like water does."""
    at, dx, dy = patch(cx, cy, r * max(1.0, tall) * 1.4)
    dx = dx + wobble[0][at] * r * 0.09
    dy = dy + wobble[1][at] * r * 0.09
    cap = r * thick * np.sqrt(np.clip(1.0 - (dx / r) ** 2 - (dy / (r * tall)) ** 2, 0, 1))
    into[at] = (into[at] ** 3 + cap ** 3) ** (1 / 3)


def thread(a, b, r, sag):
    """A string of it, with beads."""
    beads = random.uniform(0, 6.3)
    dx, dy = b[0] - a[0], b[1] - a[1]
    steps = int(np.hypot(dx, dy) / (r * 0.45)) + 2
    for i in range(steps):
        t = i / (steps - 1)
        thick = r * (0.6 + 1.1 * max(0.0, np.sin(t * 13 + beads)) ** 10 + 2.2 * abs(t - 0.5) ** 3)
        at, ex, ey = patch(a[0] + dx * t, a[1] + dy * t + np.sin(t * np.pi) * sag, thick)
        height[at] = np.maximum(height[at], thick * np.sqrt(np.clip(1.0 - (ex ** 2 + ey ** 2) / thick ** 2, 0, 1)))


def run_down(cx, cy, r, long):
    """It thins out on the way and ends in a fat drop."""
    for i in range(int(long / 5)):
        t = i * 5 / long
        lump(cx + np.sin(t * 5 + cx) * r * 0.5, cy + i * 5, r * (0.62 - 0.3 * np.sin(t * np.pi)), 1.0, 0.45)
    lump(cx + np.sin(5 + cx) * r * 0.5, cy + long, r, 1.35)


# Each splat is a puddle of lumps, with some that flew off it, and it runs.
puddles = []
for cx, cy, size in [(190, 170, 92), (640, 90, 70), (900, 330, 100), (430, 440, 82), (120, 640, 74), (700, 690, 96), (360, 880, 78), (960, 860, 60)]:
    puddles.append((cx, cy, size))
    lump(cx, cy, size, 0.85, 0.7, pools)
    for i in range(7):
        way = random.uniform(0, 2 * np.pi)
        far = size * random.uniform(0.6, 1.15)
        lump(cx + np.cos(way) * far, cy + np.sin(way) * far * 0.8, size * random.uniform(0.25, 0.6), random.uniform(0.8, 1.3), 0.7, pools)
    for i in range(9):
        way = random.uniform(0, 2 * np.pi)
        far = size * random.uniform(1.4, 2.5)
        r = random.uniform(3, 13) * random.uniform(0.5, 1.2)
        lump(cx + np.cos(way) * far, cy + np.sin(way) * far, max(2.5, r), random.uniform(0.9, 1.5))
    for i in range(random.integers(1, 3)):
        run_down(cx + random.uniform(-0.7, 0.7) * size, cy + size * 0.5, random.uniform(11, 19), size * random.uniform(1.5, 2.9))
for a, b in [(0, 3), (1, 2), (3, 5), (4, 6), (5, 7), (2, 5)]:
    thread(puddles[a], puddles[b], random.uniform(4.0, 6.5), random.uniform(15, 60))

# One skin over all lumps of a puddle, and still a clear edge.
pools = soften(pools, 13.0)
pools = 50.0 * np.sqrt(np.clip((pools - 11.0) / 50.0, 0, 1))
height = soften((height ** 3 + pools ** 3) ** (1 / 3), 3.0)
film = 11.0 * noise(4.5, 2.2, 1.2) + 2.2 * noise(13.0, 5.0, 1.5)
inside = np.clip(height / 9.0, 0, 1)
whole = height + film * (1.0 - 0.85 * inside)

sx, sy = (np.roll(whole, -1, 1) - np.roll(whole, 1, 1)) / 2, (np.roll(whole, -1, 0) - np.roll(whole, 1, 0)) / 2
steep = np.hypot(sx, sy)
nx, ny = sx / np.sqrt(1 + steep ** 2), sy / np.sqrt(1 + steep ** 2)

# The edge turns dark where it faces the light and glows on the other side.
rim = np.clip((steep - 0.55) / 1.3, 0, 1) * inside
tone = -0.62 * rim * np.clip(0.55 + 0.9 * ny, 0.12, 1) + 0.6 * rim * np.clip(-ny * 0.9 - 0.15, 0, 1) + 0.16 * inside * np.clip(-ny, 0, 1)


def mirrors(ax, ay, wide):
    return np.exp(-((nx - ax) ** 2 + (ny - ay) ** 2) / wide ** 2)


light = (mirrors(0.42, 0.46, 0.12) + 0.45 * mirrors(-0.5, -0.5, 0.12)) * np.clip(height / 14.0, 0, 1)
light += 0.55 * mirrors(0.2, 0.09, 0.045) * (1.0 - inside)

# Foam: heaps of bubbles that touch, big ones in the middle.
for heap, (px, py, size) in enumerate(puddles + puddles[:4]):
    hx, hy = px + random.uniform(-0.8, 0.8) * size, py + random.uniform(-0.6, 0.8) * size
    wide = random.uniform(22, 62)
    placed = []
    for i in range(500):
        t = random.uniform(0, 1) ** 0.6
        way = random.uniform(0, 2 * np.pi)
        r = random.uniform(2.5, 15.0) ** 1.0 * (1.1 - 0.8 * t) * random.uniform(0.5, 1.0)
        far = wide * t * (1.0 + 0.35 * np.sin(way * 3 + heap))
        bx, by = hx + np.cos(way) * far * 1.2, hy + np.sin(way) * far * 0.8
        if r < 2.0 or any(np.hypot(bx - c, by - d) < (r + e) * 0.84 for c, d, e in placed):
            continue
        placed.append((bx, by, r))
        at, dx, dy = patch(bx, by, r * 1.4)
        d = np.hypot(dx, dy) / r
        into = np.clip((1.15 - d) / 0.15, 0, 1)
        edge = np.exp(-((d - 0.93) / 0.15) ** 2)
        bubble = tone[at] * 0.55 + 0.6 * edge * (0.6 - 0.4 * dy / r) + 0.12 - 0.12 * np.clip(1 - d, 0, 1)
        tone[at] = tone[at] * (1 - into) + bubble * into
        nx[at] = nx[at] * (1 - into) - 0.35 * dx / r * into
        ny[at] = ny[at] * (1 - into) - 0.35 * dy / r * into
        spot = np.exp(-(np.hypot(dx + r * 0.38, dy + r * 0.42) / max(1.3, r * 0.2)) ** 2) * 0.8
        light[at] = np.maximum(light[at] * (1 - 0.3 * into), spot)

out = np.dstack([nx * 0.5 + 0.5, ny * 0.5 + 0.5, light, tone * 0.5 + 0.5])
Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save("props/slime.png")
