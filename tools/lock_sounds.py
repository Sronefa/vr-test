"""Makes the recorded sounds ready for the game and locks them in sounds/recorded.bin.

    pip install soundfile numpy scipy
    python3 tools/lock_sounds.py <folder with the recordings and picks.json> <key file>

The recordings may be used in the game but not handed out as files, so only the locked file is
in the repository. tools/unlock_sounds.py unpacks it to recorded/, and scripts/sfx.gd plays
what is there instead of the sound of the same name in sounds/.

To add or replace a sound: put its take in picks.json, give its number a line in CARDS, run this.
Every take is cut so that it starts at once, and is as loud as the sound that it replaces.
"""
import io, json, os, re, subprocess, sys, tarfile
import numpy as np, soundfile as sf
from scipy.signal import butter, lfilter, resample_poly, sosfilt

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OLD = os.path.join(HERE, "sounds")
RATE = 44100
# number: [name in the game, how to cut it, how loud]
# hit: starts with the blow. soft: starts where it can first be heard.
# loop: [from, to] of the steady part, in seconds. Loud: a sound to be as loud as, and dB on top.
CARDS = {
    1: ["step_tile", "hit"], 2: ["step_wood", "hit"], 3: ["step_bath", "hit"], 4: ["creep", "soft"], 5: ["stomp", "hit"],
    6: ["creak", "soft"], 7: ["thud", "hit"], 8: ["kneel", "soft", "thud", -3], 9: ["heel_turn", "soft", "creep", 2],
    10: ["foot_peel", "soft", "creep", 0], 11: ["lick", "soft"], 12: ["squelch", "soft"], 13: ["chew", "soft"],
    14: ["gulp", "soft", "gulp", -3], 15: ["munch", "soft"], 22: ["gust", "soft"], 23: ["draw", "soft"],
    24: ["spit", "soft", "lick", 0], 25: ["lips", "soft", "lick", -2],
    35: ["slap", "hit"], 36: ["splat", "hit"], 37: ["wipe", "soft"], 38: ["cloth", "soft"], 39: ["rustle", "soft"],
    40: ["yarn", "soft"], 41: ["stuff", "soft"], 42: ["in_sock", [0.2, 9.8], "cloth", -6], 43: ["toes", "soft", "wipe", 0],
    44: ["sole_press", "soft", "press", -3], 45: ["joint", "hit"], 46: ["scrub", "soft", "wipe", 0],
    47: ["foot_rag", "soft", "wipe", 1], 48: ["tape", "hit"], 49: ["nail_scratch", "soft", "scrape", 0],
    50: ["bone", "hit"], 51: ["crack", "hit"], 52: ["crush", "hit"], 53: ["crush_slow", "slow", "crush", 0],
    54: ["grind", "hit"], 55: ["skull", "soft"], 56: ["fist", "soft", "strain", 2], 57: ["drag_legs", "soft", "crawl", 3],
    58: ["heart", "heart"], 68: ["pat", "hit"], 69: ["crawl", "soft"], 70: ["land", "hit", "slap", 0],
    71: ["door_open", "soft"], 72: ["door_shut", "hit"], 73: ["fridge", [0.3, 11.4]], 74: ["clock", "clock"],
    75: ["drip", "hit"], 76: ["splash", "hit"], 77: ["flush", "soft"], 78: ["motor", [0.9, 6.2]], 79: ["fan", [0.9, 8.4]],
    80: ["draught", [1.3, 10.8]], 81: ["street", [0.1, 24.9]], 82: ["night", [1.2, 24.8]],
    88: ["jingle", "hit"], 89: ["clang", "hit"], 90: ["crackle", [0.4, 11.8], "tune", -14], 91: ["bell", "soft"],
    93: ["zap", "hit"], 94: ["plug", "hit"], 95: ["pop", "hit"], 96: ["printer", [0.2, 11.6]], 97: ["whirr", [0.9, 11.2]],
    98: ["feed", "soft"], 99: ["shutter", "hit"], 100: ["sweep", "soft"], 101: ["spark", "hit"], 102: ["beads", "soft"],
    103: ["roll", [1.4, 6.0]], 104: ["scrape", [0.95, 7.3]], 107: ["tv_talk", [0.1, 14.9]], 108: ["tv_hiss", [0.4, 7.4]],
    109: ["hypno", "soft"], 111: ["weight", "soft", "creak", 3], 113: ["scale", "soft", "springs", 0],
    115: ["soles_rub", "soft", "wipe", 0], 116: ["skull_press", "soft", "strain", 1], 117: ["nail_dig", "soft", "grind", 0],
    137: ["tooth", "soft", "bone", -2], 140: ["arm_bite", "soft", "bone", -1],
    190: ["engine_start", "soft"], 191: ["engine", [1.0, 9.2], "engine_race", 0], 192: ["engine_rug", [0.7, 7.5], "engine_race", 0],
    193: ["skid", [0.0, 1.15]], 194: ["horn", "hit"], 195: ["car_crash", "hit"], 196: ["car_crush", "hit"],
    197: ["roof_off", "soft", "car_crush", -3], 210: ["strain", "soft"],
    213: ["big_bite", "soft", "chew", 1], 214: ["chew_open", "soft", "chew", -1], 215: ["chew_shut", "soft", "chew", -1],
    216: ["slurp", "soft", "lick", 0], 217: ["sip", "soft", "lick", -2], 218: ["gulps", "soft", "lick", 0],
    219: ["tear_meat", "soft", "chew", 0], 220: ["lick_fingers", "soft", "lick", 0], 221: ["lick_lips", "soft", "lick", 0],
    222: ["candy", "soft", "squelch", 0], 223: ["bite_hard", "soft", "chew", 1], 225: ["tongue_click", "hit", "joint", 2],
    226: ["fork", "soft", "cloth", -4],
}
BREAKS = 3.4  # seconds into crush_slow, where the scenes let you die
# Her feet are huge. How much deeper each of their sounds gets, and how much louder, in dB.
FEET = {"step_tile": [9, 4], "step_wood": [9, 4], "step_bath": [9, 4], "stomp": [10, 4], "creep": [8, 4], "heel_turn": [7, 4], "foot_peel": [6, 4],
    "kneel": [8, 3], "thud": [6, 2], "toes": [8, 4], "sole_press": [10, 4], "scrub": [6, 3], "foot_rag": [6, 3], "weight": [9, 4],
    "soles_rub": [7, 4], "scale": [6, 3]}
# And your bones are your own: louder, but nearly as sharp as before.
BONES = {"bone": 3, "crack": 3, "crush": 3, "crush_slow": 3, "grind": 3, "skull": 3, "skull_press": 2, "strain": 2}
PUSH = 6.0  # dB that a peak may be pressed down so that a sound gets loud enough

db = lambda v: 20.0 * np.log10(np.maximum(v, 1e-7))


def load(path):
    x, r = sf.read(path, always_2d=True)
    mono = x.mean(1)
    side = x[:, np.argmax((x ** 2).sum(0))]
    if (mono ** 2).sum() < 0.6 * (side ** 2).sum():
        mono = side  # the two sides cancel each other out
    return resample_poly(mono, RATE, r) if r != RATE else mono


def heard(x):
    """As the ear weighs it: hardly any of the lowest, a bit more of the highest (BS.1770, at 48 kHz)."""
    x = lfilter([1.53512485958697, -2.69169618940638, 1.19839281085285], [1.0, -1.69065929318241, 0.73248077421585], x)
    return lfilter([1.0, -2.0, 1.0], [1.0, -1.99004745483398, 0.99007225036621], x)


def level(x, seconds=0.05):
    """The loudest moment, in dB."""
    n = min(int(seconds * RATE), len(x))
    p = np.concatenate([[0.0], np.cumsum(heard(x) ** 2)])
    return db(np.sqrt((p[n:] - p[:-n]).max() / n))


def limit(x, top):
    """Presses peaks down to `top`, without any clicks."""
    n = int(0.004 * RATE)
    need = np.minimum(1.0, top / np.maximum(np.abs(x), 1e-9))
    pad = np.pad(need, n, constant_values=1.0)
    low = np.lib.stride_tricks.sliding_window_view(pad, 2 * n + 1).min(1)
    k = np.hanning(n + 2)[1:-1]
    return np.clip(x * np.convolve(np.pad(low, n // 2, mode="edge"), k / k.sum(), "same")[n // 2:][:len(x)], -top, top)


def heavy(x, more):
    """The same sound an octave deeper under itself, `more` dB above the bass that it had."""
    low, body = butter(2, 170.0, fs=RATE, output="sos"), butter(2, 28.0, "high", fs=RATE, output="sos")
    x = np.concatenate([x, np.zeros(int(0.25 * RATE))])  # it rings on for a moment
    deep = resample_poly(x, 2, 1)[:len(x)]
    deep[-int(0.2 * RATE):] *= np.linspace(1, 0, int(0.2 * RATE)) ** 2
    deep = sosfilt(body, sosfilt(low, deep))
    own = sosfilt(low, x)
    strong = lambda y: np.sqrt(np.max(np.convolve(y ** 2, np.ones(4000) / 4000, "same")) + 1e-12)
    # At least as strong as the rest of it is not far from being: a thin sound has hardly any bass to go by.
    want = max(strong(own) * 10 ** (more / 20), strong(x) * 10 ** ((more - 9.0) / 20))
    deep *= want / strong(deep)
    # Small speakers can't play the lowest part. What this adds above it lets you hear it all the same.
    top = np.abs(deep).max()
    return x + 0.75 * deep + 0.45 * top * np.tanh(2.0 * deep / top)


def envelope(x, seconds=0.01):
    n = int(seconds * RATE)
    m = len(x) // n
    return db(np.sqrt((x[:m * n].reshape(m, n) ** 2).mean(1))), n


def cut(x, how):
    e, n = envelope(heard(x))
    top = e.max()
    first = int(np.argmax(e > top - (15.0 if how == "hit" else 30.0)))
    start = max(0, first * n - int((0.004 if how == "hit" else 0.02) * RATE))
    last = len(e) - int(np.argmax(e[::-1] > max(top - 46.0, np.percentile(e, 5) + 3.0)))
    x = x[start:min(len(x), last * n + int(0.06 * RATE))].copy()
    a = int((0.003 if how == "hit" else 0.02) * RATE)
    x[:a] *= np.linspace(0, 1, a)
    b = min(int(0.12 * RATE), len(x) // 3)  # some were cut off by the generator
    x[-b:] *= np.cos(np.linspace(0, np.pi / 2, b)) ** 2
    return x


def joined(parts, fade):
    """One after the other, and the end into the start, so that it goes round without a seam."""
    n = int(fade * RATE)
    up, down = np.sin(np.linspace(0, np.pi / 2, n)), np.cos(np.linspace(0, np.pi / 2, n))
    out = []
    for i, p in enumerate(parts):
        p = p.copy()
        p[:n] = p[:n] * up + parts[i - 1][-n:] * down
        out.append(p[:-n])
    return np.concatenate(out)


def even(x, seconds=1.2):
    """Takes out what gets slowly louder or quieter, or you would hear it come round."""
    n = int(seconds * RATE)
    slow = np.sqrt(np.convolve(np.pad(x ** 2, n // 2, mode="reflect"), np.ones(n) / n, "same")[n // 2:][:len(x)])
    want = np.median(slow)
    return x * np.clip(want / np.maximum(slow, 1e-9), 0.4, 4.0)


def beats(x, low, high):
    """How long one round is: where the sound is most like itself, in samples."""
    n = 100
    m = len(x) // n
    e = np.sqrt((x[:m * n].reshape(m, n) ** 2).mean(1))
    e -= e.mean()
    c = np.array([(e[:-k] * e[k:]).mean() for k in range(int(low * RATE / n), int(high * RATE / n))])
    return (int(low * RATE / n) + int(c.argmax())) * n


def rounds(x, each, count, start, fade=0.03):
    n = int(fade * RATE)
    return joined([x[start:start + each * count + n]], fade)


def made(cards, folder, picks):
    """{file name: samples}"""
    out = {}
    for number, line in cards.items():
        name, how = line[0], line[1]
        like, more = line[2:4] if len(line) > 2 else (name, 0.0)
        olds = [f for f in sorted(os.listdir(OLD)) if re.fullmatch(re.escape(like) + r"(_\d+)?\.wav", f)]
        loop = isinstance(how, list) or how in ["heart", "clock"]
        want = np.mean([level(load(os.path.join(OLD, f)), 0.4 if loop else 0.05) for f in olds]) + more
        takes = []
        for pick in picks[str(number)]:
            x = load(os.path.join(folder, pick + ".mp3"))
            x -= x.mean()
            if isinstance(how, list):
                x = x[int(how[0] * RATE):int(how[1] * RATE)]
                x = x if name in ["scrape", "crackle", "in_sock"] else even(x)
            elif how == "slow":
                x = cut(x, "soft")
                e, n = envelope(heard(x), 0.05)
                e = np.convolve(10 ** (e / 10), np.ones(6), "same")
                x = np.concatenate([np.zeros(max(0, int(BREAKS * RATE) - int(e.argmax()) * n)), x])
            elif how == "clock":
                each = beats(heard(x), 0.7, 1.4)
                e = np.abs(heard(x))
                first = int(e[int(0.5 * RATE):int(0.5 * RATE) + each].argmax()) + int(0.5 * RATE)
                count = (len(x) - first - int(0.6 * RATE)) // each
                print("  a tick every %.2f s, %d of them" % (each / RATE, count))
                x = rounds(x, each, count, first - int(0.03 * RATE), 0.02)
            elif how == "heart":
                each = beats(x, 0.7, 1.5)
                e = np.convolve(np.abs(x), np.ones(2000) / 2000, "same")
                first = int(np.argmax(e > 0.3 * e.max()))
                count = (len(x) - first) // each
                print("  a beat every %.2f s, %d of them" % (each / RATE, count))
                x = rounds(x, each, count, max(0, first - int(0.05 * RATE)), 0.05)
            else:
                x = cut(x, how)
                if name in FEET:
                    x = heavy(x, FEET[name][0])
                if name == "gust":
                    x = resample_poly(x, 5, 4)  # she blows for as long as the scene does
            takes.append(x)
        if isinstance(how, list):
            takes = [joined(takes, min(0.6, 0.15 * len(takes[0]) / RATE))]
        for i, x in enumerate(takes):
            louder = FEET[name][1] if name in FEET else BONES.get(name, 0.0)
            gain = min(want + louder - level(x, 0.4 if loop else 0.05), PUSH + louder - 1.0 - db(np.abs(x).max()))
            x = limit(x * 10 ** (gain / 20), 10 ** (-1.0 / 20))
            out[name + ("_%d" % (i + 1) if len(takes) > 1 else "")] = x
            print("%4d %-14s %5.2f s  gain %5.1f  level %6.1f (want %6.1f)" % (number, name, len(x) / RATE, gain, level(x, 0.4 if loop else 0.05), want))
    return out


def main(folder, key):
    picks = json.load(open(os.path.join(folder, "picks.json")))
    sounds = made(CARDS, folder, picks)
    pack = io.BytesIO()
    with tarfile.open(fileobj=pack, mode="w") as tar:
        for name in sorted(sounds):
            # A bit at a time, or the encoder runs out of stack.
            ogg = io.BytesIO()
            with sf.SoundFile(ogg, "w", RATE, 1, format="OGG", subtype="VORBIS", compression_level=0.2) as f:
                for i in range(0, len(sounds[name]), RATE):
                    f.write(sounds[name][i:i + RATE])
            info = tarfile.TarInfo(name + ".ogg")
            info.size = len(ogg.getvalue())
            tar.addfile(info, io.BytesIO(ogg.getvalue()))
    target = os.path.join(OLD, "recorded.bin")
    subprocess.run(["openssl", "enc", "-aes-256-cbc", "-pbkdf2", "-salt", "-pass", "file:" + key, "-out", target],
        input=pack.getvalue(), check=True)
    print("%d sounds, %.0f seconds, %.1f MB" % (len(sounds), sum(map(len, sounds.values())) / RATE, os.path.getsize(target) / 1e6))


if __name__ == "__main__":
    main(*sys.argv[1:3])
