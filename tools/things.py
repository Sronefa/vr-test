"""Makes props/things.glb and props/things_colors.png from generated models: shoes that are
hollow up to the toes, and things on shelves, cut where they move or come off.
Needs numpy, scipy and Pillow.
Run: python3 tools/things.py RAW_DIR   (RAW_DIR has <name>.glb with plain floats and <name>_tex_0.jpeg)
Prints the inside of every shoe for scripts/shoe.gd."""
import json, os, struct, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.cluster.vq import kmeans2
import scipy.sparse as sp
from scipy.sparse.csgraph import connected_components

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = sys.argv[1]
WIDE, TALL = 2048, 2560
SPOTS = {"trainer_a": (0, 0, 1024), "trainer_b": (1024, 0, 1024), "boot": (0, 1024, 1024), "cat": (1024, 1024, 512),
    "headphones": (1536, 1024, 512), "swordswoman": (1536, 1536, 512),
    "robot": (0, 2048, 512), "witch": (512, 2048, 512)}
SWATCHES = {"fluff": ((1792, 2048, 128, 128), (168, 160, 176)), "white": ((1792, 2304, 256, 256), (250, 246, 244)),
    "lime": ((1920, 2048, 128, 128), (206, 236, 60)), "brass": ((1792, 2176, 128, 128), (240, 176, 96)), "dark": ((1920, 2176, 128, 128), (72, 44, 92)),
    "lilac": ((1024, 1536, 128, 128), (216, 178, 246)), "violet": ((1152, 1536, 128, 128), (122, 84, 204)), "navy": ((1280, 1536, 128, 128), (58, 44, 96)),
    "orange": ((1408, 1536, 128, 128), (255, 154, 60)), "cyan": ((1024, 1664, 128, 128), (66, 214, 232)), "felt": ((1152, 1664, 128, 128), (112, 92, 150)), "pad": ((1280, 1664, 128, 128), (66, 40, 124))}
LININGS = {"trainer_a": (1024, 2048), "trainer_b": (1280, 2048), "boot": (1536, 2048)}  # 256 wide: half insole, half wall
COLORS = {"trainer_a": 9, "trainer_b": 8, "boot": 6, "cat": 9, "headphones": 8, "swordswoman": 10, "robot": 9, "witch": 9}
SHADE = {"boot": 0.22, "swordswoman": 0.4, "headphones": 0.35, "robot": 0.45}  # how much light and dark count as different colours
atlas = Image.new("RGB", (WIDE, TALL), (120, 100, 140))


# ---- pictures ----

def flatten(name, side):
    """Painted shadows go: a few clean colours, each as light as its lit part, and a bit of the drawing."""
    im = Image.open(f"{RAW}/{name}_tex_0.jpeg").convert("RGB").resize((side, side), Image.LANCZOS)
    x = np.asarray(im, np.float32)
    s = x.sum(-1, keepdims=True) + 40
    f = np.concatenate([x / s * 420, x.mean(-1, keepdims=True) * SHADE.get(name, 0.55)], -1)
    rng = np.random.default_rng(3)
    flat = f.reshape(-1, 4)
    middle, _ = kmeans2(flat[rng.choice(len(flat), 20000)], COLORS[name], iter=40, minit="++", seed=3)
    d = ((f[:, :, None] - middle) ** 2).sum(-1)
    near = d.argmin(-1)
    clean = []
    for i in range(len(middle)):
        c = x[near == i]
        if len(c) == 0:
            clean.append((128, 128, 128)); continue
        lum = c.mean(-1)
        c = np.median(c[lum >= np.quantile(lum, 0.55)], 0)
        grey = c.mean()
        c = grey + (c - grey) * 1.12  # a little more colour
        lift = np.array([10, 6, 20]) * (1 - c / 255)  # nothing is quite black
        clean.append(np.clip(c * 1.05 + lift, 0, 252))
    w = np.exp(-(d - d.min(-1, keepdims=True)) / 40)
    y = (w / w.sum(-1, keepdims=True)) @ np.array(clean, np.float32)
    grey = x.mean(-1)
    low = np.asarray(im.convert("L").filter(ImageFilter.GaussianBlur(side / 90)), np.float32)
    y *= 1 + 0.45 * np.clip((grey - low) / (low + 30), -0.35, 0.3)[..., None]
    return Image.fromarray(np.clip(y, 0, 255).astype(np.uint8))


def lining(name):
    """Left the insole, heel at the bottom, with the print of her foot. Right the cloth, darker toward the toes."""
    cloth, sole, worn = {"trainer_a": ((150, 112, 196), (226, 206, 224), (150, 120, 150)), "trainer_b": ((92, 74, 132), (150, 140, 160), (92, 80, 100)),
        "boot": ((176, 116, 96), (206, 164, 132), (128, 84, 76))}[name]
    im = Image.new("RGB", (256, 512)); d = ImageDraw.Draw(im)
    for y in range(512):
        t = y / 511.0
        d.line((128, y, 255, y), fill=tuple(int(c * (0.42 + 0.58 * t)) for c in cloth))
        d.line((0, y, 127, y), fill=tuple(int(c * (0.55 + 0.45 * t)) for c in sole))
    for x in range(132, 256, 18):
        d.line((x, 0, x, 511), fill=tuple(int(c * 0.62) for c in cloth), width=2)
    print_ = Image.new("L", (128, 512), 0); p = ImageDraw.Draw(print_)
    p.ellipse((34, 392, 94, 492), fill=210)
    p.ellipse((52, 230, 96, 420), fill=130)
    p.ellipse((22, 120, 108, 262), fill=210)
    for i, (x, y, r) in enumerate([(34, 74, 17), (60, 58, 11), (79, 66, 10), (95, 80, 9), (108, 98, 8)]):
        p.ellipse((x - r, y - r * 1.25, x + r, y + r * 1.25), fill=240)
    print_ = print_.filter(ImageFilter.GaussianBlur(3))
    dark = Image.new("RGB", (128, 512)); e = ImageDraw.Draw(dark)
    for y in range(512):
        e.line((0, y, 127, y), fill=tuple(int(c * (0.55 + 0.45 * y / 511.0)) for c in worn))
    im.paste(dark, (0, 0), print_)
    return im


def cell(name, uv):
    x, y, side = SPOTS[name]
    return (np.array([x, y]) + 1.5 + np.clip(uv, 0, 1) * (side - 3)) / np.array([WIDE, TALL])


def in_lining(name, uv):
    x, y = LININGS[name]
    return (np.array([x, y]) + 3 + np.clip(uv, 0, 1) * np.array([250, 506])) / np.array([WIDE, TALL])


# ---- meshes: (points, normals, uv, weave, triangles) ----

def load(name):
    b = open(f"{RAW}/{name}.glb", "rb").read()
    long = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + long]); data = b[28 + long:]
    prim = j["meshes"][0]["primitives"][0]
    assert len(j["meshes"]) == 1 and not any(k in j["nodes"][0] for k in ("matrix", "rotation", "scale", "translation"))

    def read(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]
        c = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
        t = np.dtype({5126: "<f4", 5123: "<u2", 5125: "<u4"}[a["componentType"]])
        o = v.get("byteOffset", 0) + a.get("byteOffset", 0); step = v.get("byteStride", 0) or c * t.itemsize
        return np.stack([np.frombuffer(data, t, c, o + k * step) for k in range(a["count"])])
    at = prim["attributes"]
    P, N, U, I = read(at["POSITION"]).astype(float), read(at["NORMAL"]).astype(float), read(at["TEXCOORD_0"]).astype(float), read(prim["indices"]).reshape(-1, 3).astype(int)
    if name != "boot":  # all but the boot face +X
        P, N = (np.stack([v[:, 2], v[:, 1], -v[:, 0]], 1) for v in (P, N))
    return P, N, cell(name, U) if name in SPOTS else U, np.zeros(len(P)), I


def painted(m, colors):
    """Plain colours instead of the picture: a swatch for every triangle, or None to leave it."""
    P, N, U, W, I = m; I = I.ravel()
    uv = np.repeat(np.array([swatch(c) if c else (np.nan, np.nan) for c in colors]), 3, 0)
    return P[I], N[I], np.where(np.isnan(uv), U[I], uv), W[I], np.arange(len(I)).reshape(-1, 3)


def pieces(m):
    _, w = np.unique(np.round(m[0], 3), axis=0, return_inverse=True)
    f = w.ravel()[m[4]]
    _, l = connected_components(sp.coo_matrix((np.ones(len(f) * 2), (np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]])), (f.max() + 1,) * 2))
    return l[f[:, 0]]


def take(m, keep):
    P, N, U, W, I = m
    I = I[keep]
    used, new = np.unique(I, return_inverse=True)
    return P[used], N[used], U[used], W[used], new.reshape(-1, 3)


def join(*many):
    n, out = 0, [[], [], [], [], []]
    for m in many:
        for k in range(4):
            out[k].append(m[k])
        out[4].append(m[4] + n); n += len(m[0])
    return tuple(np.concatenate(o) for o in out)


def moved(m, scale=1.0, by=(0, 0, 0), turn=None):
    P, N, U, W, I = m
    if turn is not None:
        P, N = P @ turn.T, N @ turn.T
    return P * scale + np.array(by), N, U, W, I


def mirrored(m):
    P, N, U, W, I = m
    flip = np.array([-1, 1, 1])
    return P * flip, N * flip, U, W, I[:, ::-1]


def ball(at, size, uv, sides=10, rings=6):
    """A lump with one colour, to close a cut."""
    P = [[np.cos(a) * np.sin(b), np.cos(b), np.sin(a) * np.sin(b)] for b in np.linspace(0, np.pi, rings + 1) for a in np.linspace(0, 2 * np.pi, sides, endpoint=False)]
    I = []
    for r in range(rings):
        for s in range(sides):
            a, b, c, d = r * sides + s, r * sides + (s + 1) % sides, (r + 1) * sides + (s + 1) % sides, (r + 1) * sides + s
            I += [[a, b, c], [a, c, d]]
    P = np.array(P)
    return P * np.array(size) + np.array(at), P / np.linalg.norm(P, axis=1)[:, None], np.tile(uv, (len(P), 1)), np.zeros(len(P)), np.array(I)


def tube(points, radius, uv, sides=4):
    """A cord along points."""
    p = np.array(points, float); P, N, I = [], [], []
    for i in range(len(p)):
        way = p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)]; way /= np.linalg.norm(way)
        a = np.cross(way, [0.0, 0.2, 1.0] if abs(way[2]) < 0.8 else [0.0, 1.0, 0.0]); a /= np.linalg.norm(a); b = np.cross(way, a)
        for s in range(sides):
            n = a * np.cos(2 * np.pi * s / sides) + b * np.sin(2 * np.pi * s / sides)
            P.append(p[i] + n * radius); N.append(n)
            if i:
                k, l = (i - 1) * sides, (s + 1) % sides
                I += [[k + s, k + l, k + sides + l], [k + s, k + sides + l, k + sides + s]]
    return np.array(P), np.array(N), np.tile(uv, (len(P), 1)), np.zeros(len(P)), np.array(I)


def swatch(name):
    x, y, w, h = SWATCHES[name][0]
    return np.array([x + w / 2, y + h / 2]) / [WIDE, TALL]


# ---- shoes ----

def cast(T, o, d):
    """Distances to all triangles that a ray meets, nearest first."""
    o, d = np.asarray(o, float), np.asarray(d, float)
    a = T[:, 0]; e1 = T[:, 1] - a; e2 = T[:, 2] - a
    h = np.cross(d, e2); det = (e1 * h).sum(1); ok = np.abs(det) > 1e-12
    f = np.where(ok, 1 / np.where(ok, det, 1), 0); s = o - a
    u = f * (s * h).sum(1); q = np.cross(s, e1); v = f * (q @ d); t = f * (e2 * q).sum(1)
    k = ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 1e-6)
    return np.sort(t[k])


# floor inside; where the opening begins, front to back; how high the insole of the model is there; front and back end
SHOES = {"trainer_a": dict(size=4.8, floor=0.095, open=0.07, sole=(0.19, 0.24), ends=(-0.455, 0.40)),
    "trainer_b": dict(size=4.8, floor=0.105, open=0.17, sole=(0.5, 0.57), ends=(-0.45, 0.40)),
    "boot": dict(size=6.2, floor=0.10, open=0.0, sole=(0.42, 0.61), ends=(-0.45, 0.40))}
RISE = [0.0, 0.12, 0.3, 0.5, 0.7, 0.86, 0.96, 1.0]


def hollow(name):
    how = SHOES[name]; m = load(name); T = m[0][m[4]]
    zs = np.linspace(*how["ends"], 24)
    # All of the model's own insole, which has walls on every side.
    mid = T.mean(1); face_ = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); face_ /= np.linalg.norm(face_, axis=1)[:, None] + 1e-12
    insole = (face_[:, 1] > 0.45) & (mid[:, 2] > how["open"] - 0.06) & (mid[:, 1] > how["sole"][0] - 0.05) & (mid[:, 1] < how["sole"][1] + 0.05)
    for i in np.flatnonzero(insole):
        insole[i] = all(len(cast(T, mid[i] + [0, 0.004, 0], way)) for way in ([1, 0, 0], [-1, 0, 0], [0, 0, 1], [0, 0, -1]))
    walls = T[~insole]
    rows = []
    for z in zs:
        up = [how["floor"] + t for t in cast(T, [0.003, how["floor"], z], [0, 1, 0])]
        is_open = z >= how["open"]
        low, high = how["sole"]
        if is_open:
            top = min([u for u in up if low - 0.06 < u < high + 0.05] or [high]) + 0.03
        else:
            above = [u for u in up if not (z > -0.2 and low - 0.02 < u < low + 0.045 and name != "boot")] or up
            top = min(above) - 0.018
        wide = []
        for r in RISE:
            y = how["floor"] + (top - how["floor"]) * min(r, 0.97)
            pair = []
            for side in (-1, 1):
                hit = min((cast(walls, [0.0, y + e, z], [side, 0, 0])[:1].min(initial=9) for e in (0.0, 0.008)))
                if hit > 1:
                    hit = wide[-1][0 if side < 0 else 1] + 0.02 if wide else 0.1
                pair.append(max(0.012, hit - (0.004 if is_open and r > 0.9 else 0.02)))
            if is_open and r == 1.0:  # meets the wall that the model has above its insole
                pair = [cast(walls, [0.0, top + 0.02, z], [side, 0, 0])[:1].min(initial=pair[(side + 1) // 2]) + 0.004 for side in (-1, 1)]
            wide.append(pair)
        wide = np.array(wide)
        if not is_open:  # a round vault
            round_ = np.sqrt(np.clip(1 - np.clip((np.array(RISE) - 0.35) / 0.65, 0, 1) ** 2, 0, 1))[:, None]
            wide = np.minimum(wide, np.maximum(wide[:3].min(0) * round_, 0.004))
        rows.append((z, top, is_open, wide))
    # Smooth along the shoe, or folds in the shell would show on the inside.
    W = np.array([r[3] for r in rows]); tops = np.array([r[1] for r in rows]); opened = np.array([r[2] for r in rows])
    for part in (opened, ~opened):
        i = np.flatnonzero(part)
        for a in (W, tops):
            b = a[i].copy(); b[1:-1] = np.minimum(a[i][1:-1], (a[i][:-2] + a[i][1:-1] * 2 + a[i][2:]) / 4); a[i] = b
    P, U, I = [], [], []
    count = len(RISE)

    def add(p, uv):
        P.append(p); U.append(uv); return len(P) - 1

    def quad(a, b, c, d, toward):
        n = np.cross(np.array(P[b]) - P[a], np.array(P[c]) - P[a]) + np.cross(np.array(P[c]) - P[a], np.array(P[d]) - P[a])
        mid = (np.array(P[a]) + P[b] + P[c] + P[d]) / 4
        I.extend([[a, b, c], [a, c, d]] if n @ (toward - mid) > 0 else [[a, c, b], [a, d, c]])
    rings = []
    for i, z in enumerate(zs):
        along = i / (len(zs) - 1); ring = []
        for side in (0, 1):
            sign = -1 if side == 0 else 1
            ring.append([add([sign * W[i][k][side], how["floor"] + (tops[i] - how["floor"]) * RISE[k], z], [0.56 + 0.4 * RISE[k], along]) for k in range(count)])
        edge = [add([(-W[i][0][0] if e < 0.5 else W[i][0][1]) * abs(2 * e - 1), how["floor"] - 0.006 * np.sin(np.pi * e) * np.sin(np.pi * along), z], [0.02 + 0.46 * e, along]) for e in np.linspace(0, 1, 5)]
        rings.append((ring, edge))
    for i in range(len(zs) - 1):
        heart = np.array([0, how["floor"] + (tops[i] - how["floor"]) * 0.45, (zs[i] + zs[i + 1]) / 2])
        (A, a), (B, b) = rings[i], rings[i + 1]
        for side in (0, 1):
            for k in range(count - 1):
                quad(A[side][k], A[side][k + 1], B[side][k + 1], B[side][k], heart)
        if not opened[i] and not opened[i + 1]:
            quad(A[0][-1], A[1][-1], B[1][-1], B[0][-1], heart)
        for k in range(4):
            quad(a[k], a[k + 1], b[k + 1], b[k], heart)
    for at, inward in ((0, 1), (-1, -1)):
        ring, _ = rings[at]
        heart = np.array([0, how["floor"] + (tops[at] - how["floor"]) * 0.45, zs[at] + inward * 0.1])
        for k in range(count - 1):
            quad(ring[0][k], ring[0][k + 1], ring[1][k + 1], ring[1][k], heart)
    P, I = np.array(P), np.array(I)
    # Grey fluff from her socks, in the corners.
    rng = np.random.default_rng(5); fluff = []
    for _ in range(7):
        i = rng.integers(2, len(zs) - 2); side = rng.integers(2); r = rng.uniform(0.008, 0.016)
        fluff.append(ball([(-1 if side == 0 else 1) * (W[i][0][side] - r * 1.1), how["floor"] + r * 0.6, zs[i]], [r * 1.3, r * 0.8, r], swatch("fluff"), 7))
    # What the model has where you walk now.
    gone = np.zeros(len(T), bool)
    probe = np.concatenate([mid[:, None], (T + mid[:, None]) / 2, T * 0.96 + mid[:, None] * 0.04], 1)
    for q in range(probe.shape[1]):
        p = probe[:, q]
        k = np.clip(np.searchsorted(zs, p[:, 2]), 1, len(zs) - 1); k = np.where(np.abs(zs[k - 1] - p[:, 2]) < np.abs(zs[k] - p[:, 2]), k - 1, k)
        rise = (p[:, 1] - how["floor"]) / (tops[k] - how["floor"])
        r = np.clip(np.searchsorted(RISE, rise), 0, count - 1)
        gone |= (p[:, 2] > zs[0]) & (p[:, 2] < zs[-1] - 0.01) & (rise > 0.05) & (rise < np.where(opened[k], 1.0, 0.93)) & (p[:, 0] > -W[k, r, 0] + 0.012) & (p[:, 0] < W[k, r, 1] - 0.012)
    # Only the insole of the model and what hangs into the front: never the outer shell.
    gone &= (mid[:, 1] < how["sole"][1] + 0.03) | (mid[:, 2] < how["open"])
    for i in np.flatnonzero(gone):
        x, y, z = face_[i]
        k = np.abs(zs - mid[i][2]).argmin()
        if mid[i][2] > how["open"] + 0.02 and mid[i][1] < tops[k] and -W[k][:, 0].min() + 0.04 < mid[i][0] < W[k][:, 1].min() - 0.04:
            continue  # right in the middle of it
        gone[i] = y > 0.6 and mid[i][1] < how["sole"][1] + 0.03 or (z > 0.2 or x * mid[i][0] < -0.02) and len(cast(T, mid[i] + face_[i] * 0.003, face_[i])) > 0
    gone |= insole
    # Nothing of the lining may poke through what is left.
    S = T[~gone]
    for i, p in enumerate(P):
        k = np.abs(zs - p[2]).argmin(); heart = np.array([0, how["floor"] + (tops[k] - how["floor"]) * 0.4, p[2]])
        if p[1] < how["floor"] + 0.02 or opened[k] and p[1] > tops[k] - 0.002:
            continue
        to = p - heart; far = np.linalg.norm(to); hit = cast(S, heart, to / far)[:1].min(initial=9)
        if hit < far + 0.012:
            P[i] = heart + to * max(0.55, (hit - 0.012) / far)
    N = np.zeros_like(P); face = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]])
    for k in range(3):
        np.add.at(N, I[:, k], face)
    N /= np.linalg.norm(N, axis=1)[:, None] + 1e-12
    inside = (P, N, in_lining(name, np.array(U)), np.ones(len(P)), I)
    rim = I[(P[I][:, :, 2].min(1) > how["open"] - 0.05) & (P[I][:, :, 1].min(1) > how["floor"] + 0.01)]
    rim = (P, -N, inside[2], inside[3], rim[:, ::-1])
    # From inside you see the back of the tongue and of the collar: those get a second side, in cloth.
    seen = np.flatnonzero(~gone & (mid[:, 2] > how["open"] - 0.25) & (mid[:, 1] > how["floor"] + 0.05))
    seen = [i for i in seen if not (cast(T, mid[i], -face_[i])[:1] < 0.025).any()]  # what has leather behind it needs none
    B = T[seen] - face_[seen][:, None] * 0.004
    lined = (B.reshape(-1, 3), np.repeat(-face_[seen], 3, 0), np.tile(in_lining(name, np.array([0.78, 0.55])), (len(seen) * 3, 1)), np.ones(len(seen) * 3), np.arange(len(seen) * 3).reshape(-1, 3)[:, ::-1])
    print(name, "removed", gone.sum(), "of", len(T), "inside", len(I), "second side", len(seen))
    s = how["size"]
    fmt = lambda a: "[" + ", ".join("%.2f" % (v * s) for v in a) + "]"
    pick = list(range(0, len(zs), 3)) + [len(zs) - 1]
    print(f'\t"{name}": {{floor = {how["floor"] * s:.2f}, open = {how["open"] * s:.2f}, z = {fmt(zs[pick])},\n\t\ttop = {fmt(tops[pick])}, left = {fmt(W[pick][:, 1, 0])}, right = {fmt(W[pick][:, 1, 1])}}},')
    return join(moved(join(take(m, ~gone), inside, rim, lined, *fluff), s), *(zip_teeth(T * s) if name == "boot" else loose_laces(name)))


def loose_laces(name):
    """What makes her trainers climbable: a loop of lace over the side, knotted like a ladder, and one end that fell inside."""
    a = name == "trainer_a"; uv = swatch("white" if a else "lime"); b = 0.0 if a else 0.14
    over = [(1.06 + b, 0.05), (1.03 + b, 0.35), (1.0 + b * 0.8, 0.62), (0.86 + b * 0.8, 0.9), (0.74 + b * 0.6, 1.15), (0.66 + b * 0.3, 1.38), (0.44, 1.62), (0.2, 1.74 - b)]
    out = [tube([(x, y, z + 0.03 * np.sin(5 * y + z)) for x, y in over], 0.045, uv) for z in (-0.72, -0.18)]
    for i, (x, y) in enumerate(over[:-1]):
        out.append(tube([(x, y, -0.72), (x + 0.02, y - 0.05, -0.45), (x, y, -0.18)], 0.035, uv))
        out += [ball((x, y, z), (0.075, 0.075, 0.075), uv, 5, 3) for z in (-0.72, -0.18)]
    top, z = (2.05, 0.42) if a else (3.1, 1.0)
    fell = [(0.05, top, z - (0.1 if a else 0.3)), (0.03, top - 0.1, z)] + [(0.03 * np.sin(9 * y), y, z + 0.05 * np.sin(4 * y)) for y in np.arange(top - 0.4, 0.78, -0.3)]
    out.append(tube(fell, 0.045, uv)); out += [ball(p, (0.08, 0.08, 0.08), uv, 5, 3) for p in fell[2:]]
    return out


ZIP = 1.05


def zip_teeth(T):
    """Teeth like rungs, outside and inside."""
    out = []
    for i, y in enumerate(np.arange(0.75, 4.5, 0.24)):
        outer = 3 - cast(T, [3, y, ZIP], [-1, 0, 0])[0]
        walls = cast(T, [0, y, ZIP], [1, 0, 0])
        inner = walls[0] if len(walls) and y > 2.9 else 0.74
        for x in (outer + 0.02, inner - 0.05):
            out.append(tube([(x, y, ZIP - 0.17), (x, y, ZIP + 0.17)], 0.055, swatch("brass")))
    return out


# ---- the rest ----

def controller():
    """The pad without its broken grips, lying on its back with the buttons up."""
    m = load("controller"); part = pieces(m); P = m[0]
    names = np.unique(part); mid = {c: P[m[4][part == c]].reshape(-1, 3).mean(0) for c in names}
    size = {c: (part == c).sum() for c in names}
    body = max(names, key=lambda c: size[c])
    back = sorted(names, key=lambda c: -size[c])[1]
    q = P[np.unique(m[4][part == body])]; c = q.mean(0)
    axes = np.linalg.svd(q - c, full_matrices=False)[2]
    up = axes[2]
    small = [k for k in names if size[k] in range(100, 120)]
    if np.mean([mid[k] - c for k in small], 0) @ up < 0:
        up = -up
    across = axes[0] * np.sign(axes[0][0]); ahead = np.cross(across, up)
    turn = np.stack([across, up, ahead])
    high = {k: (mid[k] - c) @ up for k in names}
    keep = np.isin(part, [k for k in names if k == body or (k != back and high[k] > 0.02 and size[k] != 210)])
    m = take(m, keep); m = moved(m, 1.0, (0, 0, 0), turn)

    def spin(a):
        return np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
    m = moved(m, 1.0, (0, 0, 0), spin(min(np.linspace(-0.6, 0.6, 121), key=lambda a: np.ptp(m[0] @ spin(a).T, axis=0)[2])))
    lo, hi = m[0].min(0), m[0].max(0)
    m = moved(m, 6.6 / (hi - lo)[0], -np.array([(lo + hi)[0] / 2, lo[1], (lo + hi)[2] / 2]) * 6.6 / (hi - lo)[0])
    # Its colours by what is what, because the painted ones are blurred.
    part = pieces(m); mid = m[0][m[4]].mean(1); t = m[0][m[4]]
    up = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); up = up[:, 1] / (np.linalg.norm(up, axis=1) + 1e-9)
    body = np.bincount(part).argmax(); colors = []
    where = {k: mid[part == k].mean(0) for k in range(part.max() + 1)}
    for k, u, at_ in zip(part, up, mid):
        at = where[k]
        colors.append(("lilac" if u > 0.55 and at_[1] > 0.8 else "violet") if k == body else "cyan" if at[0] < -1.2 else "navy" if abs(at[0]) < 1.2 else "orange")
    return painted(m, colors)


def cut(m, inside):
    mid = m[0][m[4]].mean(1)
    k = np.flatnonzero(inside(mid)); part = pieces(take(m, k))
    k = k[part == np.bincount(part).argmax()]  # one piece, not what lies behind it
    k = np.isin(np.arange(len(mid)), k)
    return take(m, ~k), take(m, k)


def turn_x(a):
    return np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])


def along(m):
    """The long axis of a thing, toward -Z, and how far each triangle is along it, from 0 to 1."""
    mid = m[0][m[4]].mean(1); p = m[0] - m[0].mean(0)
    v = np.linalg.svd(p, full_matrices=False)[2][0]; v = -v if v[2] > 0 else v
    t = m[0] @ v
    return v, (mid @ v - t.min()) / np.ptp(t)


def beyond(m, share):
    t = along(m)[1]
    return take(m, t > share), take(m, t <= share)


def snapped(m, share):
    """The same with a clean break right through the triangles."""
    v, _ = along(m); t = m[0] @ v; at = t.min() + share * np.ptp(t); far = t > at
    ends = []
    for side in (True, False):
        rows, faces = [], []
        for f in m[4]:
            loop = []
            for k in range(3):
                a, b = f[k], f[(k + 1) % 3]
                if far[a] == side:
                    loop.append([x[a] for x in m[:4]])
                if far[a] != far[b]:
                    w = (at - t[a]) / (t[b] - t[a])
                    loop.append([x[a] * (1 - w) + x[b] * w for x in m[:4]])
            for k in range(1, len(loop) - 1):
                faces.append([len(rows), len(rows) + k, len(rows) + k + 1])
            rows += loop
        ends.append(tuple(np.array([r[k] for r in rows]) for k in range(4)) + (np.array(faces),))
    return ends


def straight(name, m):
    """Around its own middle and along -Z. Prints where it was, for scripts/figures.gd."""
    v = along(m)[0]; x = np.cross(v, [0, 1, 0]); x /= np.linalg.norm(x); y = np.cross(x, v)
    turn = np.array([x, y, -v]); p = m[0] @ turn.T; mid = (p.min(0) + p.max(0)) / 2
    print(name, "at", (turn.T @ mid).round(3).tolist(), "along", v.round(3).tolist(), "size", np.ptp(p, 0).round(3).tolist())
    return moved(m, 1.0, -mid, turn)


meshes = {}


def main():
    for name, (x, y, side) in SPOTS.items():
        atlas.paste(flatten(name, side), (x, y))
    for name, (x, y) in LININGS.items():
        atlas.paste(lining(name), (x, y))
    for (x, y, w, h), color in SWATCHES.values():
        atlas.paste(color, (x, y, x + w, y + h))
    for name in SHOES:
        meshes[name] = hollow(name)
    meshes["trainer_a_left"] = mirrored(meshes["trainer_a"]); meshes["trainer_b_left"] = mirrored(meshes["trainer_b"])
    meshes["boot_left"] = mirrored(meshes["boot"])
    meshes["controller"] = controller()
    white = swatch("white")
    body, arm = cut(load("cat"), ARM)
    meshes["cat"] = moved(join(body, ball(SHOULDER, (0.075, 0.09, 0.085), white)), CAT)
    meshes["cat_arm"] = moved(join(moved(arm, 1.0, -np.array(SHOULDER)), ball((0, 0, 0), (0.07, 0.085, 0.075), white)), CAT)
    # Headphones: on their side, both cups on the table.
    h = load("headphones"); h = moved(h, 1.0, (0, 0, 0), np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float)); low = h[0].min(0)[1]
    h = moved(h, 6.4, (0, -low * 6.4, 0)); mid = h[0][h[4]].mean(1)
    # The padding is one colour, and the hollow of the cups is felt.
    far = np.hypot(mid[:, 1] - 1.55, mid[:, 2] + 1.7); deep = np.abs(mid[:, 0]) - (0.62 - 0.35 * (mid[:, 2] + 0.8))  # behind the face of the padding
    colors = ["felt" if f < 0.8 and 0.25 < d < 0.9 else "pad" if (f < 1.7 and d < 0.42) or (f < 0.95 and d < 0.9) else None for f, d in zip(far, deep)]
    meshes["headphones"] = painted(h, colors)
    m = load("swordswoman"); part = pieces(m); sizes = np.bincount(part); sword = np.isin(part, [k for k in range(len(sizes)) if sizes[k] == 194])
    # Her point rests on the shelf, where you can get at it. What breaks off it is the length of a blade for you.
    her, blade = moved(take(m, ~sword), FIGURE), moved(take(m, sword), FIGURE)
    blade = moved(blade, 1.0, GUARD - turn_x(-0.42) @ GUARD, turn_x(-0.42))
    tip, rest = snapped(blade, 0.78)
    meshes["swordswoman"] = join(her, rest); meshes["sword"] = straight("sword", tip)
    m = load("robot"); part = pieces(m); q = m[0][m[4]]; mid = np.array([q[part == k].reshape(-1, 3).mean(0) for k in range(part.max() + 1)])
    lance = np.isin(part, [k for k in range(len(mid)) if ROBOT(mid[k], (part == k).sum())])
    hand, rest = beyond(moved(take(m, lance), FIGURE), 0.5)
    meshes["robot"] = join(moved(take(m, ~lance), FIGURE), rest); meshes["robot_arm"] = straight("robot_arm", hand)
    meshes["witch"] = moved(load("witch"), FIGURE)
    write()


CAT = 7.9
FIGURE = 3.0
GUARD = np.array([0.35, 1.5, 0.05])  # where she holds the sword
SHOULDER = (-0.255, 0.44, 0.0)
ARM = lambda p: (p[:, 0] < -0.225) & (p[:, 1] > 0.44)
ROBOT = lambda at, n: at[1] > 0.7 and at[2] < -0.2 and n > 100


def write():
    buf = b""; views = []; accs = []; out = []; nodes = []

    def put(a, kind, target, bounds=False):
        nonlocal buf
        views.append({"buffer": 0, "byteOffset": len(buf), "byteLength": a.nbytes, "target": target})
        d = {"bufferView": len(views) - 1, "componentType": 5123 if a.dtype == np.uint16 else 5126, "count": a.shape[0], "type": kind}
        if bounds:
            d["min"] = a.min(0).tolist(); d["max"] = a.max(0).tolist()
        accs.append(d); buf += a.tobytes(); buf += b"\0" * (-len(buf) % 4)
        return len(accs) - 1
    f = np.float32
    for name, (P, N, U, W, I) in meshes.items():
        out.append({"name": name, "primitives": [{"attributes": {"POSITION": put(P.astype(f), "VEC3", 34962, True), "NORMAL": put(N.astype(f), "VEC3", 34962),
            "TEXCOORD_0": put(U.astype(f), "VEC2", 34962), "TEXCOORD_1": put(np.stack([W, W * 0], 1).astype(f), "VEC2", 34962)},
            "indices": put(I.astype(np.uint16).ravel(), "SCALAR", 34963)}]})
        nodes.append({"name": name, "mesh": len(out) - 1})
        print(name, len(I), "triangles", P.min(0).round(2), P.max(0).round(2))
    j = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": out,
        "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(buf)}]}
    js = json.dumps(j, separators=(",", ":")).encode(); js += b" " * (-len(js) % 4)
    with open(os.path.join(HERE, "props/things.glb"), "wb") as o:
        o.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(buf)) + struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(buf), 0x004E4942) + buf)
    atlas.save(os.path.join(HERE, "props/things_colors.png"))


if __name__ == "__main__":
    main()
