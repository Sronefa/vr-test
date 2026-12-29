"""Makes the recorded voices ready for the game and locks them in sounds/voices.bin.

    pip install soundfile numpy scipy
    python3 tools/lock_voices.py <folder with the recordings> <key file>

The same key and the same reason as in tools/lock_sounds.py. tools/unlock_sounds.py unpacks them
to voices/, as OGG files. scripts/voice.gd plays hers and scripts/own_voice.gd yours.

The folder has a list and a folder with <number>a.mp3 for each kind:
  voice-lines/lines*.txt     what she says      voice-takes/V*a.mp3   voices/line_<key>.ogg
  murmurs/murmurs.txt, eating.txt               murmurs/M*, E*        voices/her_<mood>_<n>.ogg
  citlali/sounds.txt         your own voice     citlali/C*            voices/you_<kind>_<n>.ogg
The key of a line is made of its letters and digits only, see key(). Voice.key() is the same.
"""
import glob, io, os, re, subprocess, sys, tarfile
import numpy as np, soundfile as sf
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lock_sounds import HERE, OLD, RATE, cut, db, envelope, heard, joined, level, limit, load

# Which of her sounds is for what. Numbers are the order in the lists.
MOODS = {
    "think": [1, 2, 3, 4, 5], "search": [6, 7, 8, 9], "amused": [10, 11, 13, 15, 16, 17, 18], "delighted": [12, 14, 19],
    "cold": [20, 25, 27, 26], "annoyed": [21, 22, 23, 24], "disgusted": [29, 31], "sniff": [30], "warm": [32, 34], "hush": [28, 33],
    "tired": [35, 36], "yawn": [37],
}
HUMS = {"hum_a": 38, "hum_b": 39, "hum_c": 40}
EATING = {"tasty": [9], "awful": [10], "hot": [11], "burp": [13, 14], "hiccup": [15], "choke": [16], "sniffs_you": [17],
    "wide": [20], "growl": [23], "breath_out": [24], "spits": [30]}
# Takes of yours that are for a moment of their own.
SPLIT = {
    "breath": {"breath_run": [1], "breath_spent": [2], "breath_scared": [3], "breath_hurt": [4], "breath_dying": [5]},
    "gag": {"gag": [1, 2, 3, 4, 5], "gag_shut": [6, 7]},
    "land": {"land": [1, 2], "land_soft": [3], "land_hurt": [4]},
    "hiding": {"hiding": [1, 2, 3], "relieved": [4]},
    "eat": {"bite": [1], "tasty": [2], "awful": [3], "drink": [4], "refreshed": [5]},
    "care": {"bandage": [1], "sting": [2], "better": [3]},
    "calm": {"found": [1], "think": [2], "no": [3], "home": [4], "yawn": [5], "cold": [6], "busy": [7], "done": [8]},
}
SPEECH = -16.0  # dB, how loud she talks
CLOSER = 0.6  # how much of the way to that a whisper or a shout is moved
YOURS = -17.0


def key(text):
    n = 5381
    for c in re.sub(r"[^a-z0-9]", "", re.sub(r"\[[^\]]*\]", "", text).lower()):
        n = (n * 33 + ord(c)) & 0xFFFFFFFF
    return n


def rows(path):
    group = ""
    for line in open(path, encoding="utf-8"):
        line = line.rstrip("\n")
        if line.startswith("# "):
            group = line[2:]
        elif line.strip():
            yield group, line


def talk(x):
    """How loud it is while somebody speaks, in dB: the pauses don't count."""
    e, _ = envelope(heard(x), 0.1)
    return db(np.sqrt(np.mean(10 ** (e[e > e.max() - 12.0] / 10))))


def spoken(path, want, closer):
    x = load(path)
    x = cut(x - x.mean(), "soft")
    gain = (want - talk(x)) * closer
    gain = min(gain, 6.0 - db(np.abs(x).max()))
    return limit(x * 10 ** (gain / 20), 10 ** (-1.0 / 20))


def panting(path, want):
    """Whole breaths only, so that it goes round without a hitch."""
    x = load(path)
    x = cut(x - x.mean(), "soft")
    e, n = envelope(heard(x), 0.02)
    e = np.convolve(e, np.ones(5) / 5, "same")
    third = max(3, len(e) // 4)
    a, b = int(e[2:third].argmin()) + 2, len(e) - third + int(e[-third:-2].argmin())  # the quietest moments near both ends
    x = joined([x[a * n:b * n]], 0.05)
    return limit(x * 10 ** ((want - level(x, 0.4)) / 20), 10 ** (-3.0 / 20))


def made(folder):
    out = {}
    number = 0
    for name in ["lines", "lines2", "lines3", "lines4"]:
        for _, line in rows(os.path.join(folder, "voice-lines", name + ".txt")):
            number += 1
            to = "line_%d" % key(line.split("|")[2])
            if to in out:
                print("V%d is there twice, the first stays" % number)
                continue
            out[to] = spoken(os.path.join(folder, "voice-takes", "V%da.mp3" % number), SPEECH, CLOSER)
    print("%d lines" % len(out))
    for kinds, letter in [(MOODS, "M"), (EATING, "E")]:
        for mood, takes in kinds.items():
            for i, take in enumerate(takes):
                out["her_%s_%d" % (mood, i + 1)] = spoken(os.path.join(folder, "murmurs", "%s%da.mp3" % (letter, take)), SPEECH - 2.0, CLOSER)
    for name, take in HUMS.items():
        x = spoken(os.path.join(folder, "murmurs", "M%da.mp3" % take), SPEECH - 6.0, 1.0)
        out["her_" + name] = np.concatenate([x, np.zeros(int(1.4 * RATE))])  # she breathes in between
    groups = {}
    for i, (group, _) in enumerate(rows(os.path.join(folder, "citlali", "sounds.txt"))):
        groups.setdefault(group.split("|")[0], []).append(i + 1)
    breath = level(load(os.path.join(OLD, "breath.wav")), 0.4)
    for group, takes in groups.items():
        for kind, which in SPLIT.get(group, {group: range(1, len(takes) + 1)}).items():
            for i, w in enumerate(which):
                path = os.path.join(folder, "citlali", "C%da.mp3" % takes[w - 1])
                if group == "breath":
                    out["you_" + kind] = panting(path, breath)
                else:
                    out["you_%s_%d" % (kind, i + 1)] = spoken(path, YOURS, 0.8)
    return out


def main(folder, key_file):
    sounds = made(folder)
    pack = io.BytesIO()
    with tarfile.open(fileobj=pack, mode="w") as tar:
        for name in sorted(sounds):
            ogg = io.BytesIO()
            with sf.SoundFile(ogg, "w", RATE, 1, format="OGG", subtype="VORBIS", compression_level=0.7) as f:
                for i in range(0, len(sounds[name]), RATE):
                    f.write(sounds[name][i:i + RATE])
            info = tarfile.TarInfo(name + ".ogg")
            info.size = len(ogg.getvalue())
            tar.addfile(info, io.BytesIO(ogg.getvalue()))
    target = os.path.join(OLD, "voices.bin")
    subprocess.run(["openssl", "enc", "-aes-256-cbc", "-pbkdf2", "-salt", "-pass", "file:" + key_file, "-out", target],
        input=pack.getvalue(), check=True)
    print("%d recordings, %.0f seconds, %.1f MB" % (len(sounds), sum(map(len, sounds.values())) / RATE, os.path.getsize(target) / 1e6))
    for name in sorted(sounds):
        if not name.startswith("line_"):
            print("%-20s %5.2f s  %6.1f dB" % (name, len(sounds[name]) / RATE, talk(sounds[name])))
    loud = [talk(x) for n, x in sounds.items() if n.startswith("line_")]
    print("lines: %.1f dB, from %.1f to %.1f" % (np.mean(loud), min(loud), max(loud)))


if __name__ == "__main__":
    main(*sys.argv[1:3])
