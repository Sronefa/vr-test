#!/usr/bin/env python3
"""Makes every sound of the game into sounds/*.wav: python3 tools/make_sounds.py [name ...]

Nothing here is a recording. Everything is noise, sines and filters, so there is
nothing to credit. Needs numpy and scipy. After a change, open the project once with
`godot --headless --import`.
"""
import sys
import wave
import zlib
from pathlib import Path

import numpy as np
from scipy import signal

RATE = 24000
OUT = Path(__file__).resolve().parent.parent / "sounds"
TAU = 2 * np.pi
rng = np.random.default_rng(7)


# --- Building blocks ---------------------------------------------------------

def span(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def hiss(seconds):
    return rng.normal(0, 0.33, int(seconds * RATE))


def band(x, low, high, order=2):
    """Keeps what lies between two frequencies. Either end can be None."""
    if low and high:
        sos = signal.butter(order, [low, high], "band", fs=RATE, output="sos")
    elif low:
        sos = signal.butter(order, low, "high", fs=RATE, output="sos")
    else:
        sos = signal.butter(order, high, "low", fs=RATE, output="sos")
    return signal.sosfilt(sos, x)


def rounds(seconds, low, high, tilt=0.0):
    """Noise that repeats without a seam. `tilt` is in dB per octave."""
    n = int(seconds * RATE)
    f = np.fft.rfftfreq(n, 1 / RATE)
    f[0] = 1.0
    size = (f / 1000.0) ** (tilt / 6.02) / np.sqrt(1 + (low / f) ** 4) / np.sqrt(1 + (f / high) ** 4)
    size[0] = 0.0
    x = np.fft.irfft(size * np.exp(1j * rng.uniform(0, TAU, len(f))), n)
    return x / np.abs(x).max()


def swell(seconds, points):
    """A curve through (time, height) points, with soft corners."""
    t = span(seconds)
    at, height = zip(*points)
    i = np.clip(np.searchsorted(at, t, "right") - 1, 0, len(at) - 2)
    a, h = np.array(at, float), np.array(height, float)
    u = np.clip((t - a[i]) / (a[i + 1] - a[i]), 0, 1)
    return h[i] + (h[i + 1] - h[i]) * u * u * (3 - 2 * u)


def glide(seconds, start, end, speed):
    """A sine that falls or rises from one pitch to another."""
    t = span(seconds)
    f = end + (start - end) * np.exp(-speed * t)
    return np.sin(TAU * np.cumsum(f) / RATE)


def struck(seconds, tones):
    """Something hard being hit: (pitch, how fast it dies away, loudness)."""
    t = span(seconds)
    return sum(a * np.sin(TAU * f * t + rng.uniform(0, 1)) * np.exp(-d * t) for f, d, a in tones)


def onto(x, part, at, gain=1.0):
    """Lays `part` over `x`, starting `at` seconds in."""
    i = int(at * RATE)
    n = min(len(part), len(x) - i)
    x[i:i + n] += gain * part[:n]
    return x


def around(x, part, at, gain=1.0):
    """Like onto(), for a loop: what runs past the end comes in at the start."""
    np.add.at(x, (int(at * RATE) + np.arange(len(part))) % len(x), gain * part)
    return x


def walls(x, seconds, bright, wet):
    """The echo of a hard room."""
    t = span(seconds)
    tail = band(rng.normal(0, 1, len(t)) * np.exp(-6.9 * t / seconds), 150, bright)
    tail /= np.sqrt((tail ** 2).sum())
    dry = np.concatenate([x, np.zeros(len(t) - 1)])
    return dry + wet * signal.fftconvolve(x, tail)


def grit(seconds, per_second, low, high, sharp=900.0):
    """Many tiny clicks, as in creaking wood and crackling cloth."""
    n = int(seconds * RATE)
    x = np.zeros(n)
    hits = rng.random(n) < per_second / RATE
    x[hits] = rng.uniform(-1, 1, hits.sum())
    t = np.arange(int(0.01 * RATE)) / RATE
    return band(signal.fftconvolve(x, np.exp(-sharp * t))[:n], low, high)


# --- Her feet ----------------------------------------------------------------

def step(floor):
    x = np.zeros(int(0.8 * RATE))
    onto(x, blow(0.5, 42, 80, 420), 0.003, 1.0)       # the heel, with everything above it
    onto(x, skin(9, 250, 1800), 0.003, 0.5)
    at = 0.075 + rng.uniform(-0.01, 0.01)
    onto(x, blow(0.3, 26, 110, 600), at, 0.55)        # the sole
    if floor == "wood":
        onto(x, skin(11, 350, 3000), at, 0.4)
        onto(x, blow(0.4, 60, 140, 330), 0.006, 0.5)  # the board gives
        onto(x, fibres(0.4, 34, 1.3), 0.05, 0.35)
    else:
        onto(x, skin(10, 700, 7500), at, 0.75)
        onto(x, skin(6, 1200, 9000), at + rng.uniform(0.012, 0.02), 0.35)
        onto(x, smacks(0.16, 14, 1.2, 900, 5000), at + 0.09, 0.22)  # and it peels off
    if floor == "bath":
        return walls(hard(x, 1.6), 1.0, 5500, 0.6)
    return walls(hard(x, 1.6), 0.3, 4000, 0.2)


def stomp():
    x = np.zeros(int(1.5 * RATE))
    onto(x, blow(1.2, 120, 70, 380), 0.003, 1.0)
    onto(x, blow(0.5, 40, 200, 1200), 0.003, 0.9)
    onto(x, skin(14, 500, 8000), 0.003, 0.9)
    onto(x, twig(1.8), 0.006, 0.6)                    # the floor under it
    onto(x, fibres(0.8, 120, 1.6), 0.03, 0.5)
    onto(x, unit(band(fibres(0.9, 160, 1.3), 2500, 12000)), 0.09, 0.14)  # cups and spoons
    onto(x, blow(1.0, 260, 90, 260) * np.clip(span(1.0) * 12, 0, 1), 0.05, 0.4)
    return walls(hard(x, 2.6), 0.6, 3000, 0.25)


def creep():
    x = np.zeros(int(0.6 * RATE))
    onto(x, unit(band(hiss(0.45), 300, 2600) * rough(0.45, 12, 60)) * swell(0.45, [(0, 0), (0.1, 1), (0.3, 0.5), (0.45, 0)]), 0.0, 0.6)
    onto(x, blow(0.2, 18, 90, 350), 0.1, 0.5)
    return onto(x, smacks(0.2, 16, 1.0, 900, 5000), 0.33, 0.7)


def groan(seconds, start, most):
    """Old wood that sticks and slips. Every slip is its own dry little crack."""
    x = np.zeros(int((seconds + 0.1) * RATE))
    at = 0.0
    while at < seconds:
        u = at / seconds
        onto(x, split(rng.uniform(0.4, 0.9)), at, (0.25 + 0.75 * np.sin(np.pi * u) ** 0.7) * rng.uniform(0.35, 1.0))
        at += rng.uniform(0.6, 1.5) / (start + (most - start) * np.sin(np.pi * u) ** 1.5)
    x = x[:int(seconds * RATE)]
    return unit(band(x, 250, 5000) + 0.5 * blow(seconds, 9999, 250, 1200) * unit(np.abs(band(np.abs(x), None, 40, 1))))


# --- The rest of her ---------------------------------------------------------

def wind(seconds, points, low, high):
    return band(hiss(seconds), low, high) * swell(seconds, points)


def her_breath():
    """In through the nose, out through the mouth. She is large, so it is low and slow."""
    x = wind(5.6, [(0, 0), (0.9, 0.55), (1.7, 0.8), (2.0, 0), (5.6, 0)], 500, 2600)
    x += wind(5.6, [(0, 0), (2.25, 0), (2.7, 1.0), (4.4, 0.35), (5.2, 0), (5.6, 0)], 170, 1300) * 1.3
    x += wind(5.6, [(0, 0), (2.25, 0), (2.8, 0.5), (4.8, 0), (5.6, 0)], 60, 190)
    return x


def sniff():
    x = np.zeros(int(0.95 * RATE))
    for at, size in [(0.0, 0.7), (0.38, 1.0)]:
        onto(x, wind(0.42, [(0, 0), (0.05, 0.5), (0.24, 1), (0.31, 0), (0.42, 0)], 900, 5200), at, size)
    return x


def sigh():
    x = wind(2.6, [(0, 0), (0.6, 0.6), (0.85, 0), (2.6, 0)], 600, 3000)
    x += wind(2.6, [(0, 0), (0.95, 0), (1.2, 1), (2.6, 0)], 220, 1500) * 1.3
    return x


def voice(notes, beat, seconds):
    """Humming behind closed lips. Notes are (pitch, beats); pitch 0 is a breath."""
    n = int(seconds * RATE)
    f, loud, air = np.zeros(n), np.zeros(n), np.zeros(n)
    at, last = 0.0, notes[0][0]
    for pitch, beats in notes:
        a, b = int(at * RATE), min(n, int((at + beats * beat) * RATE))
        t = np.arange(b - a) / RATE
        long = beats * beat
        if pitch == 0:
            air[a:b] = np.sin(np.pi * np.clip(t / long, 0, 1)) ** 2
            f[a:b] = last
        else:
            shake = 0.009 * np.clip((t - 0.25) * 3, 0, 1) * np.sin(TAU * 5.3 * t)
            f[a:b] = (pitch + (last - pitch) * np.exp(-t * 28)) * (1 + shake)
            loud[a:b] = np.clip(t * 14, 0.0, 1) * np.clip((long - t) * 9, 0, 1) * (0.8 + 0.2 * np.exp(-2 * t))
            last = pitch
        at += beats * beat
    loud = band(np.clip(loud, 0, 1), None, 18, 1)
    f = np.where(f > 0, f, last) * (1 + 0.004 * band(rng.normal(0, 1, n), None, 6, 1) * 15)
    phase = TAU * np.cumsum(f) / RATE
    x = np.zeros(n)
    for k in range(1, 9):
        # Closed lips let through what lies near 260 Hz and little else.
        size = k ** -1.3 * sum(g / (1 + ((k * f - c) / w) ** 2) for c, w, g in [(260, 160, 1.0), (1050, 220, 0.12), (2300, 400, 0.05)])
        x += size * np.sin(k * phase)
    x *= loud
    x += band(rng.normal(0, 1, n), 300, 1500) * loud * 0.015
    return x + band(rng.normal(0, 1, n), 700, 3200) * air * 0.05


def note(name):
    step_ = {"c": 0, "d": 2, "e": 4, "f": 5, "g": 7, "a": 9, "b": 11}[name[0]]
    return 0 if name == "-" else 440 * 2 ** ((step_ + ("#" in name) + 12 * (int(name[-1]) - 4) - 9) / 12)


def tune_of(text):
    out = []
    for word in text.split():
        name, beats = word.split(":")
        out.append((0 if name == "-" else note(name), float(beats)))
    return out


# Three little tunes of our own. The last is the wrong kind of cheerful.
HUM_A = "e4:1 g4:.5 a4:.5 g4:1 e4:1 d4:.5 e4:.5 c4:1.5 -:.7 e4:1 g4:.5 a4:.5 b4:1 a4:.5 g4:.5 a4:2 -:.8 a4:.5 g4:.5 e4:1 d4:1 c4:2 -:1"
HUM_B = "a3:1.5 c4:.5 e4:1 d4:1.5 c4:.5 b3:1 c4:1.5 a3:1.5 -:.8 a3:1.5 c4:.5 e4:1 g4:1 e4:1 d4:1 e4:2.5 -:1 c4:1 b3:1 a3:2 -:1.2"
HUM_C = "e4:.5 e4:.5 f4:1 e4:.5 d#4:.5 e4:1.5 -:.8 c4:.5 c4:.5 d4:1 c4:.5 b3:.5 c4:1.5 -:1 a3:1 d#4:1 e4:2.5 -:1.6"


def hum(text, beat):
    notes = tune_of(text)
    return voice(notes, beat, sum(b for _, b in notes) * beat)


def snore():
    t = span(3.9)
    flutter = 0.5 + 0.5 * signal.sawtooth(TAU * np.cumsum(23 + 4 * np.sin(TAU * 0.4 * t)) / RATE, 0.2)
    x = band(hiss(3.9), 120, 1100) * flutter * swell(3.9, [(0, 0), (0.5, 0.6), (1.5, 1), (1.8, 0), (3.9, 0)]) * 1.6
    x += glide(3.9, 74, 60, 1) * flutter * swell(3.9, [(0, 0), (0.6, 0.4), (1.5, 0.7), (1.8, 0), (3.9, 0)])
    return x + wind(3.9, [(0, 0), (2.0, 0), (2.4, 0.7), (3.8, 0), (3.9, 0)], 250, 1700)


def bubbles(seconds, per_second, low, high):
    """Slime: bubbles that close with a small rising chirp, the big ones lower and louder."""
    x = np.zeros(int((seconds + 0.15) * RATE))
    for _ in range(int(per_second * seconds)):
        f = low * (high / low) ** rng.random()
        t = span(min(0.12, 14 / f))
        blip = np.sin(TAU * np.cumsum(f * (1 + 0.9 * t / t[-1])) / RATE) * np.exp(-5 * t / t[-1]) * np.clip(t * 900, 0, 1)
        onto(x, blip, rng.random() * seconds, rng.uniform(0.3, 1) * (low / f) ** 0.4)
    return x[:int(seconds * RATE)]


def smear(seconds, low, high, grip):
    """Something wet dragged along: it sticks and lets go `grip` times a second."""
    jerk = band(rng.normal(0, 1, int(seconds * RATE)), None, grip, 1)
    jerk = np.clip(0.45 + 0.4 * jerk / jerk.std(), 0, 1.5)
    return band(hiss(seconds), low, high) * jerk


def splat():
    x = np.zeros(int(0.42 * RATE))
    onto(x, skin(16, 200, 3500), 0.003, 1.0)
    onto(x, blow(0.25, 24, 110, 500), 0.003, 0.7)
    onto(x, unit(wet(0.35, 250, 3000)) * np.exp(-9 * span(0.35)), 0.03, 0.8)
    return hard(onto(x, smacks(0.32, 45, 1.6), 0.05, 0.8), 1.8)


def splash():
    n = span(1.6)
    x = band(hiss(1.6), 300, 5200) * np.exp(-6.5 * n) * np.clip(n * 260, 0, 1)
    x += band(hiss(1.6), 60, 240) * np.exp(-9 * n) * 2.2
    return x + bubbles(1.6, 38, 260, 1100) * np.exp(-2.2 * n) * 0.8


# A valve, a rush of water going round, and the gulp of the drain.
def flush():
    s = 9.0
    n = span(s)
    rush = np.clip(n / 0.5, 0, 1) * np.where(n < 5.2, 1.0, np.exp(-(n - 5.2) * 1.5))
    turning = 1 + 0.35 * np.sin(2 * np.pi * (0.8 * n + 0.09 * n * n))
    x = band(hiss(s), 180, 2600) * rush * turning
    x += band(hiss(s), 45, 190) * rush * 1.6
    x += bubbles(s, 30, 120, 620) * np.clip((n - 3.5) / 1.5, 0, 1) * np.exp(-np.clip(n - 6.5, 0, None) * 1.8) * 1.4
    valve = span(0.8)
    knock = np.tanh(3 * glide(0.8, 170, 55, 12) * np.exp(-7.5 * valve)) * 0.7 + band(hiss(0.8), 140, 1000) * np.exp(-22 * valve) * 2.2
    onto(x, knock[: RATE // 3] * 0.6, 0.0)
    return x


def wipe():
    curve = swell(0.36, [(0, 0), (0.07, 1), (0.24, 0.7), (0.36, 0)])
    return hard((slur(0.36, [(0, 900), (0.2, 2600), (0.36, 1200)]) * rough(0.36, 18, 90) + 0.6 * smacks(0.36, 40)) * curve, 1.5)


def lick():
    curve = swell(1.25, [(0, 0), (0.2, 0.8), (0.75, 1), (1.1, 0.5), (1.25, 0)])
    x = (smear(1.25, 130, 1100, 14) * 1.3 + 0.4 * smear(1.25, 900, 3000, 30) + 0.45 * bubbles(1.25, 45, 180, 1100)) * curve
    return onto(x, bubbles(0.12, 90, 300, 900), 1.08, 0.7)  # and it comes off you


def gulp():
    x = np.zeros(int(0.95 * RATE))
    onto(x, smacks(0.2, 22, 0.8, 300, 1800), 0.0, 0.5)
    onto(x, slur(0.24, [(0, 1100), (0.24, 220)]) * swell(0.24, [(0, 0), (0.17, 1), (0.24, 0)]), 0.17, 0.8)
    onto(x, skin(12, 180, 1300), 0.4, 1.0)            # the throat shuts
    onto(x, blow(0.45, 75, 80, 330), 0.4, 1.0)
    onto(x, slur(0.48, [(0, 700), (0.48, 170)]) * rough(0.48, 14, 55) * swell(0.48, [(0, 0), (0.07, 1), (0.48, 0)]), 0.44, 0.9)
    onto(x, smacks(0.35, 25, 1.2, 250, 1500), 0.5, 0.5)
    return band(hard(x, 1.8), None, 2600)


def squelch():
    curve = swell(0.62, [(0, 0), (0.1, 1), (0.24, 0.35), (0.38, 0.9), (0.62, 0)])
    return band((smear(0.62, 110, 900, 18) + 0.6 * bubbles(0.62, 65, 170, 900)) * curve, None, 1800)


def sneeze():
    x = np.zeros(int(1.9 * RATE))
    onto(x, slur(0.5, [(0, 900), (0.5, 2400)]) * swell(0.5, [(0, 0), (0.12, 0.45), (0.18, 0.15), (0.43, 1), (0.5, 0)]) * rough(0.5, 20, 80, 0.5), 0.0, 0.3)
    onto(x, skin(28, 300, 9000), 0.52, 1.0)
    onto(x, slur(0.9, [(0, 2600), (0.25, 1300), (0.9, 500)], 2.6) * rough(0.9, 15, 90, 0.35) * np.exp(-4.5 * span(0.9)), 0.52, 1.0)
    onto(x, blow(0.7, 110, 90, 420), 0.52, 0.8)
    onto(x, unit(wet(0.8, 200, 1800)) * np.exp(-5 * span(0.8)), 0.56, 0.7)
    onto(x, smacks(1.15, 170, 1.5, 900, 7000), 0.66, 0.35)
    for at in [0.93, 1.1, 1.21, 1.4, 1.58]:
        onto(x, splat()[:int(0.3 * RATE)], at, rng.uniform(0.08, 0.2))
    return hard(x, 1.9)


def burp():
    t = span(1.15)
    f = 62 + 26 * np.sin(np.pi * t / 1.15) + 7 * band(rng.normal(0, 1, len(t)), None, 14, 1) * 12
    x = signal.sawtooth(TAU * np.cumsum(f) / RATE) * (0.6 + 0.4 * signal.square(TAU * 24 * t))
    x = band(x, 220, 620) * 1.6 + band(x, 60, 300)
    return x * swell(1.15, [(0, 0), (0.08, 1), (0.8, 0.8), (1.15, 0)])


def throat(seconds, pitch, vowels, rasp):
    """A voice forced through a tight throat. `pitch` is a curve, `vowels` are (time, first, second) resonances."""
    t = span(seconds)
    f = swell(seconds, pitch)
    # It never holds a note: the pitch jitters, and every few beats of the cords one is missed.
    f = f * (1 + 0.05 * unit(band(rng.normal(0, 1, len(t)), None, 28, 1)) + rasp * 0.1 * unit(band(rng.normal(0, 1, len(t)), None, 70, 1)))
    turns = np.cumsum(f) / RATE
    cords = signal.sawtooth(TAU * turns) * (1 - rasp * 0.7 * (np.sin(TAU * turns / 2) > 0.2))
    x = cords * (1 - 0.35 * rasp) + hiss(seconds) * (0.5 + 1.2 * rasp)
    out = np.zeros(len(x))
    at, first, second = zip(*vowels)
    for i in range(len(at)):
        points = [(a, float(a == at[i])) for a in at]
        if len(at) == 1:
            share = np.ones(len(x))
        else:
            share = swell(seconds, points)
        out += share * (band(x, first[i] * 0.75, first[i] * 1.3) + 0.55 * band(x, second[i] * 0.85, second[i] * 1.18) + 0.14 * band(x, 2700, 4200))
    return out


def groan():
    """Eugh. Short, from the back of the throat, and it ends in a breath through the nose."""
    long = rng.uniform(0.55, 0.75)
    high = rng.uniform(235, 265)
    x = np.zeros(int((long + 0.55) * RATE))
    voice_ = throat(long, [(0, high), (0.12, high * 1.12), (long, high * 0.66)], [(0, 520, 1750), (0.45 * long, 640, 1250), (long, 380, 900)], rng.uniform(0.45, 0.7))
    onto(x, voice_ * swell(long, [(0, 0), (0.05, 1), (0.5 * long, 0.75), (long, 0)]), 0.0, 1.0)
    onto(x, wind(0.5, [(0, 0), (0.12, 1), (0.5, 0)], 700, 3200), long, 0.22)
    return hard(x, 1.6)


def gag():
    """The throat shuts, everything comes up, and it is only just kept down."""
    x = np.zeros(int(1.5 * RATE))
    at = 0.02
    for i in range(rng.integers(1, 3)):
        long = rng.uniform(0.26, 0.36)
        onto(x, skin(14, 200, 1500), at, 0.7)
        heave = throat(long, [(0, 190), (0.05, 290), (long, 120)], [(0, 420, 1100), (long, 620, 1350)], 1.0)
        onto(x, heave * swell(long, [(0, 0), (0.025, 1), (0.6 * long, 0.7), (long, 0)]), at + 0.015, 1.25)
        onto(x, unit(wet(0.3, 250, 1700)) * np.exp(-9 * span(0.3)), at + 0.05, 0.35)
        at += long + rng.uniform(0.08, 0.16)
    onto(x, skin(12, 180, 1100), at + 0.05, 0.6)
    onto(x, slur(0.3, [(0, 800), (0.3, 240)]) * swell(0.3, [(0, 0), (0.06, 1), (0.3, 0)]), at + 0.06, 0.5)
    onto(x, wind(0.45, [(0, 0), (0.1, 1), (0.45, 0)], 500, 2800), at + 0.32, 0.3)
    return hard(x, 1.8)


def munch():
    x = np.zeros(int(0.55 * RATE))
    for at, size in [(0.0, 1.0), (0.1, 0.6), (0.27, 0.5)]:
        t = span(0.16)
        onto(x, (band(hiss(0.16), 700, 4500) * 0.6 + grit(0.16, 700, 500, 5000)) * np.exp(-24 * t), at, size)
    return x


def joint():
    x = np.zeros(int(0.3 * RATE))
    for at, size in [(0.004, 1.0), (0.038, 0.5), (0.05, 0.35), (0.135, 0.75)]:
        onto(x, split(rng.uniform(0.7, 1.1)), at, size)
    return band(x, 200, 6000)


def cloth(seconds, low, high):
    x = band(hiss(seconds), low, high) * swell(seconds, [(0, 0), (0.3 * seconds, 1), (0.5 * seconds, 0.45), (0.65 * seconds, 0.8), (seconds, 0)])
    return x * (0.6 + 0.4 * np.abs(band(rng.normal(0, 1, len(x)), None, 20, 1)) * 12) + grit(seconds, 250, low, high) * 0.25


# --- The house ---------------------------------------------------------------

def door_open():
    x = np.zeros(int(1.5 * RATE))
    onto(x, split(1.2), 0.003, 0.7)
    onto(x, split(0.7), 0.05, 0.9)
    onto(x, blow(0.2, 16, 150, 700), 0.05, 0.5)
    return onto(x, groan(1.25, 22, 85), 0.16, 0.6)


def door_shut():
    x = np.zeros(int(1.0 * RATE))
    onto(x, blow(0.8, 55, 90, 420), 0.003, 1.0)
    onto(x, blow(0.4, 20, 350, 2500), 0.003, 0.8)
    onto(x, split(1.5), 0.004, 0.6)
    onto(x, split(0.6), 0.045, 0.5)
    onto(x, split(0.5), 0.062, 0.35)
    onto(x, fibres(0.4, 40, 1.8), 0.03, 0.3)
    return walls(hard(x, 1.8), 0.5, 2500, 0.3)


def fridge():
    n = 6.0
    t = span(n)
    x = sum(a * np.sin(TAU * f * t + p) for f, a, p in [(50, 0.5, 0), (100, 1.0, 1), (150, 0.35, 2), (200, 0.5, 0.5), (300, 0.2, 1.7), (400, 0.12, 0)])
    x *= 1 + 0.12 * np.sin(TAU * t / n * 5)
    return x * 0.4 + rounds(n, 200, 1400, -3) * 0.35


def clock():
    x = np.zeros(2 * RATE)
    for at, f in [(0.0, 2150), (1.0, 1780)]:
        tick = struck(0.08, [(f, 110, 1), (f * 1.62, 170, 0.6), (430, 90, 0.5)])
        onto(x, tick, at + 0.01)
        onto(x, tick, at + 0.035, 0.3)
    return x


def drip():
    f = rng.uniform(850, 1250)
    t = span(0.16)
    x = np.sin(TAU * np.cumsum(f * (1 + 2.2 * t / 0.16)) / RATE) * np.exp(-26 * t)
    onto(x, band(hiss(0.02), 2000, None) * np.exp(-250 * span(0.02)), 0.0, 0.5)
    return walls(x, 1.3, 5500, 0.4)


def draught():
    n = 10.0
    t = span(n)
    gust = 0.5 + 0.28 * np.sin(TAU * t / n) + 0.22 * np.sin(TAU * 3 * t / n + 1)
    whistle = rounds(n, 520, 600) * 0.0
    f = np.fft.rfftfreq(len(t), 1 / RATE)
    for c, w, g in [(540, 22, 1.0), (815, 30, 0.5)]:
        x = np.fft.irfft(np.exp(-((f - c) / w) ** 2) * np.exp(1j * rng.uniform(0, TAU, len(f))), len(t))
        whistle += g * x / np.abs(x).max()
    return rounds(n, 90, 420, -3) * (0.6 + 0.4 * gust) + whistle * gust ** 3 * 0.8


def street():
    """A quiet street through glass: a car now and then, and sparrows."""
    n = 16.0
    t = span(n)
    x = rounds(n, 60, 260, -4) * 0.35
    for at, size in [(4.0, 1.0), (11.5, 0.6)]:
        gap = (t - at + n / 2) % n - n / 2
        x += rounds(n, 70, 700, -3) * np.exp(-(gap / 1.5) ** 2) * size
    for at in [1.2, 1.45, 1.75, 7.1, 7.3, 8.9, 14.0, 14.22, 14.5]:
        u = span(0.09)
        f0 = rng.uniform(3300, 4300)
        chirp = np.sin(TAU * np.cumsum(f0 + 900 * np.sin(np.pi * u / 0.09)) / RATE) * np.sin(np.pi * u / 0.09) ** 2
        around(x, chirp, at, rng.uniform(0.05, 0.12))
    return x


def night():
    """Wind on the glass, one cricket, and a dog streets away."""
    n = 16.0
    t = span(n)
    gust = 0.55 + 0.3 * np.sin(TAU * t / n) + 0.15 * np.sin(TAU * 2 * t / n + 2)
    x = rounds(n, 100, 500, -3) * gust
    chirps = ((t % 1.0) < 0.42) * np.sin(np.pi * np.clip((t % 0.14) / 0.09, 0, 1)) ** 2 * np.clip(np.sin(TAU * t / n * 2), 0, 1)
    x += np.sin(TAU * 4150 * t) * chirps * 0.05
    for at in [9.6, 10.0, 12.1]:
        u = span(0.2)
        bark = signal.sawtooth(TAU * np.cumsum(430 - 700 * u) / RATE) * np.sin(np.pi * u / 0.2)
        around(x, walls(band(bark, 300, 1100), 0.8, 1200, 1.2), at, 0.06)
    return x


def motor():
    t = span(4.0)
    x = signal.sawtooth(TAU * 120 * t) * 0.25 + 0.2 * np.sin(TAU * 240 * t) + 0.12 * np.sin(TAU * 1130 * t) + 0.06 * np.sin(TAU * 2260 * t)
    return x + rounds(4.0, 300, 5000, -1) * 0.9


def fan():
    t = span(4.0)
    return rounds(4.0, 150, 2200, -3) * (0.75 + 0.25 * np.sin(TAU * 13 * t)) + 0.12 * np.sin(TAU * 90 * t) + 0.05 * np.sin(TAU * 180 * t)


def record():
    """A slow waltz on an old record."""
    beat = 0.42
    bars = [("a2", "a3 c4 e4"), ("d3", "a3 d4 f4"), ("e3", "g#3 b3 d4"), ("a2", "a3 c4 e4"), ("f2", "a3 c4 f4"), ("d3", "a3 d4 f4"), ("e3", "g#3 b3 e4"), ("a2", "a3 c4 e4")]
    lead = "e5:2 c5:1 d5:2 a4:1 b4:1 d5:1 c5:1 a4:3 c5:2 f5:1 e5:1 d5:1 c5:1 b4:2 g#4:1 a4:3"
    x = np.zeros(int(len(bars) * 3 * beat * RATE))

    def key(f, size, fade, bright):
        t = span(1.6)
        return size * sum(bright ** k * np.sin(TAU * f * (k + 1) * t) for k in range(6)) * np.exp(-fade * t) * np.clip(t * 300, 0, 1)
    for i, (low, chord) in enumerate(bars):
        around(x, key(note(low), 0.55, 3.0, 0.5), i * 3 * beat)
        for b in (1, 2):
            for c in chord.split():
                around(x, key(note(c), 0.12, 6.0, 0.35), (i * 3 + b) * beat)
    at = 0.0
    for f, beats in tune_of(lead):
        t = span(beats * beat * 1.05)
        reed = signal.sawtooth(TAU * np.cumsum(f * (1 + 0.006 * np.sin(TAU * 5.5 * t))) / RATE)
        around(x, band(reed, 400, 2400) * np.clip(t * 25, 0, 1) * np.clip((t[-1] - t) * 14, 0, 1), at, 0.3)
        at += beats * beat
    x = np.tanh(np.concatenate([x, x]))
    x = band(x, 180, 3600)[len(x) // 2:]  # the second round, so that the filter has settled
    n = len(x) / RATE
    crackle = grit(n + 0.01, 14, 900, 6000)[:len(x)]
    return x + crackle * 0.5 + rounds(n + 0.01, 1500, 5000)[:len(x)] * 0.02


def heart():
    x = np.zeros(int(0.9 * RATE))
    for at, size, f in [(0.03, 1.0, 58), (0.29, 0.7, 72)]:
        t = span(0.28)
        onto(x, np.tanh(2.2 * np.sin(TAU * np.cumsum(f * (1 + 0.8 * np.exp(-40 * t))) / RATE) * np.exp(-17 * t) * np.clip(t * 200, 0, 1)), at, size)
    return x


def puff():
    """Citlali's own breath, close to your ears: light, high and airy, without a voice in it."""
    def mouth(points, colours):
        air = hiss(2.1)
        x = sum(g * band(air, f / w, f * w) for f, w, g in colours)
        return band(x, 850, 9000, 4) * swell(2.1, points)
    # A small mouth and throat ring higher, so nothing is left below about 900 Hz.
    x = mouth([(0, 0), (0.45, 0.6), (0.8, 0), (2.1, 0)], [(2700, 1.35, 1.0), (4800, 1.3, 0.8)])
    return x + mouth([(0, 0), (0.95, 0), (1.15, 1), (1.45, 0.45), (1.9, 0), (2.1, 0)], [(1250, 1.25, 0.6), (2300, 1.3, 1.0), (3900, 1.3, 0.5)])


def lungs(seconds, points, colours):
    """One long, slow breath of hers, close to your ears."""
    x = sum(g * band(hiss(seconds), f / w, f * w) for f, w, g in colours)
    return band(x, 700, 8000, 4) * swell(seconds, points)


def crack():
    x = np.zeros(int(0.5 * RATE))
    onto(x, twig(1.4), 0.0)
    onto(x, twig(0.8), rng.uniform(0.07, 0.11), 0.7)
    onto(x, twig(0.5), rng.uniform(0.17, 0.22), 0.45)
    return hard(onto(x, weight(0.25, 25), 0.0, 0.35), 1.8)


# Breaking things have no pitch at all: a sine in here makes them sound like an instrument.
# They are made of nothing but very short bursts of noise, at twice the usual rate, because
# the sharpness is in the first tenth of a millisecond.

def split(size=1.0):
    """One crack in dry wood or bone. The high end is gone first."""
    t = span(0.06 * size ** 0.5)
    x = np.zeros(len(t))
    for low, high, ms, loud in [(350, 900, 9, 0.5), (900, 2000, 6.5, 0.9), (2000, 4500, 4.5, 1.0), (4500, 9000, 2.8, 0.9), (9000, 18000, 1.6, 0.7)]:
        low, high = low / size ** 0.3, min(high / size ** 0.3, 21000)
        # Filtered first and cut off after that, so that it starts at once.
        air = band(rng.normal(0, 1, len(t) + 2000), low, high)[2000:]
        x += loud * air / air.std() * np.exp(-t * 1000 / (ms * size ** 0.5 * rng.uniform(0.8, 1.2)))
    return x / np.abs(x[:48]).max()


def fibres(seconds, count, thin=2.0):
    """What still holds tears: most of it at once, the rest in crackles."""
    x = np.zeros(int((seconds + 0.08) * RATE))
    for _ in range(count):
        at = seconds * rng.random() ** thin
        onto(x, split(rng.uniform(0.08, 0.35)), at, min(0.9, 0.09 * rng.pareto(1.6) + 0.04))
    return x[:int(seconds * RATE)]


def wet(seconds, low=250, high=2600):
    """Flesh, without bubbles: noise that sticks and tears loose."""
    grip = np.clip(band(rng.normal(0, 1, int(seconds * RATE)), 15, 70, 1), 0, None)
    x = band(hiss(seconds), low, high) * (0.1 + grip / grip.max())
    return x / np.abs(x).max()


def weight(seconds, fade):
    """The dull blow of something heavy."""
    x = band(hiss(seconds + 0.1), 70, 420)[int(0.1 * RATE):] * np.exp(-fade * span(seconds + 0.1)[:-int(0.1 * RATE)])
    return x / np.abs(x).max()


def twig(size=1.0):
    """It ticks, then it snaps, and the last of it lets go just after."""
    x = np.zeros(int(0.3 * RATE))
    at = 0.004
    for _ in range(rng.integers(1, 4)):
        onto(x, split(0.15), at, rng.uniform(0.08, 0.25))
        at += rng.uniform(0.006, 0.02)
    onto(x, split(size), at, 1.0)
    onto(x, split(size * 0.7), at + rng.uniform(0.009, 0.022), rng.uniform(0.45, 0.75))
    onto(x, split(size * 0.4), at + rng.uniform(0.035, 0.07), rng.uniform(0.2, 0.4))
    return onto(x, fibres(0.16, 26), at + 0.004, 0.5)


def hard(x, drive):
    """Louder without losing the edge."""
    return np.tanh(drive * x / np.abs(x).max())


def unit(x):
    return x / np.abs(x).max()


def blow(seconds, ms, low=80, high=480):
    """Weight landing. Noise only, starting at once."""
    n = int(seconds * RATE)
    x = band(rng.normal(0, 1, n + 9600), low, high)[9600:] * np.exp(-span(seconds)[:n] * 1000 / ms)
    return unit(x)


def skin(ms, low, high):
    """Bare skin hitting something."""
    n = int(ms * 9 / 1000 * RATE)
    t = np.arange(n) / RATE
    return unit(band(rng.normal(0, 1, n + 4800), low, high)[4800:] * np.exp(-t * 1000 / ms))


def smacks(seconds, count, thin=1.0, low=350, high=3200):
    """Wet skin or slime letting go: soft clicks of noise, no two alike."""
    x = np.zeros(int((seconds + 0.1) * RATE))
    for _ in range(count):
        ms = rng.uniform(1.5, 7)
        c = low * (high / low) ** rng.random()
        bit = skin(ms, c / 1.7, c * 1.7)
        bit[:48] *= np.linspace(0, 1, 48)
        onto(x, bit, seconds * rng.random() ** thin, min(1.0, 0.12 * rng.pareto(1.8) + 0.08))
    return x[:int(seconds * RATE)]


def slur(seconds, path, width=1.9):
    """Noise whose middle moves along (time, Hz) points, like a mouth changing shape."""
    t = span(seconds)
    c = np.exp(np.interp(t, [p[0] for p in path], np.log([p[1] for p in path])))
    raw = rng.normal(0, 1, len(t))
    x = np.zeros(len(t))
    for f in np.geomspace(110, 7000, 14):
        x += band(raw, f / 1.25, min(f * 1.25, 20000)) * np.exp(-(np.log(c / f) / np.log(width)) ** 2)
    return unit(x)


def rough(seconds, slow, fast, floor=0.15):
    """An uneven grip, for tearing and gurgling."""
    g = np.clip(band(rng.normal(0, 1, int(seconds * RATE) + 9600), slow, fast, 1)[9600:], 0, None)
    return floor + g / g.max()


def bone():
    x = np.zeros(int(0.55 * RATE))
    onto(x, twig(1.0), 0.0)
    onto(x, fibres(0.3, 22, 1.5), 0.06, 0.35)
    onto(x, wet(0.32) * swell(0.32, [(0, 0), (0.03, 1), (0.32, 0)]), 0.05, 0.16)
    return hard(x, 2.2)


def crush():
    """All of her weight at once: everything snaps within a third of a second."""
    x = np.zeros(int(1.1 * RATE))
    onto(x, weight(0.4, 14), 0.0, 0.5)
    at = 0.0
    for size in rng.permutation([1.3, 1.1, 1.0, 0.8, 0.6, 0.5, 0.4]):
        onto(x, twig(size), at, rng.uniform(0.6, 1.0))
        at += rng.uniform(0.025, 0.085)
    onto(x, fibres(0.8, 150, 1.6), 0.01, 0.75)
    onto(x, wet(0.95, 180, 2200) * swell(0.95, [(0, 0), (0.06, 1), (0.4, 0.5), (0.95, 0)]), 0.03, 0.4)
    return hard(x, 2.4)


def grind():
    """Broken ends under a foot that turns."""
    x = fibres(0.9, 150, 1.0) * swell(0.9, [(0, 0), (0.2, 0.7), (0.55, 1), (0.9, 0)])
    onto(x, twig(0.6), rng.uniform(0.2, 0.35), 0.7)
    onto(x, twig(0.8), rng.uniform(0.45, 0.6), 0.55)
    return hard(x + 0.3 * wet(0.9) * swell(0.9, [(0, 0), (0.3, 1), (0.6, 0.9), (0.9, 0)]), 2.0)


def skull():
    """It creaks for a moment, splits, and caves in."""
    x = np.zeros(int(1.2 * RATE))
    onto(x, fibres(0.3, 30, 0.5), 0.0, 0.5)
    onto(x, twig(1.8), 0.28, 1.0)
    onto(x, twig(1.4), 0.34, 0.9)
    onto(x, twig(1.0), 0.43, 0.6)
    onto(x, weight(0.3, 22), 0.29, 0.5)
    onto(x, fibres(0.6, 110, 1.8), 0.3, 0.7)
    return hard(onto(x, wet(0.8, 200, 3200) * swell(0.8, [(0, 0), (0.05, 1), (0.3, 0.45), (0.8, 0)]), 0.32, 0.55), 2.2)


def stutter(seconds, first, last, size):
    """Something under load that slips a hair at a time: dry ticks, `first` a second and then `last`."""
    x = np.zeros(int((seconds + 0.1) * RATE))
    at = 0.01
    while at < seconds:
        onto(x, split(size * rng.uniform(0.5, 1.4)), at, min(1.0, 0.3 + 0.2 * rng.pareto(2.2)))
        at += rng.uniform(0.5, 1.5) / (first * (last / first) ** (at / seconds))
    return x[:int(seconds * RATE)]


def strain():
    """Your own bones with too much on them. They creak, and hold."""
    n = rng.uniform(0.75, 1.0)
    x = stutter(n, rng.uniform(16, 24), rng.uniform(60, 90), 0.3) * swell(n, [(0, 0.3), (0.6 * n, 1), (0.85 * n, 0.7), (n, 0)])
    onto(x, twig(0.35), rng.uniform(0.45, 0.65), 0.55)
    return hard(x + 0.12 * wet(n, 160, 900) * swell(n, [(0, 0), (0.5 * n, 1), (n, 0)]), 2.0)


def press():
    """Thick skin that is pushed flat against you: it drags, sticks and folds."""
    n = 1.1
    x = slur(n, [(0, 260), (0.35, 520), (0.7, 330), (n, 210)]) * rough(n, 14, 60, 0.1) * swell(n, [(0, 0), (0.12, 1), (0.6, 0.6), (n, 0)])
    onto(x, smacks(0.7, 26, 1.0, 300, 1900), 0.12, 0.5)
    return hard(onto(x, blow(0.4, 60, 60, 300), 0.0, 0.5), 1.8)


def springs():
    """Four tired springs under a sheet of glass, all the way down."""
    x = np.zeros(int(0.95 * RATE))
    for _ in range(4):
        at = rng.uniform(0.0, 0.1)
        gap = rng.uniform(0.045, 0.06)
        while at < 0.6:
            # Coil on coil, rust on rust.
            bit = skin(rng.uniform(2.5, 5), 1500, 6500)
            onto(x, bit * rng.uniform(0.3, 1.0), at, 0.6 * (1 - at))
            at += gap * rng.uniform(0.7, 1.2)
            gap *= 0.93
    onto(x, stutter(0.5, 50, 22, 0.2), 0.05, 0.35)
    onto(x, blow(0.3, 35, 90, 700), 0.42, 0.8)
    return hard(onto(x, split(0.6), 0.42, 0.5), 1.7)


def crush_slow():
    """Her whole foot, coming down on you without any hurry. It ends at 3.4 seconds."""
    end = 3.4
    x = np.zeros(int(4.4 * RATE))
    onto(x, fibres(end, 330, 0.45), 0.0, 0.5)  # crackling that gets denser
    onto(x, wet(end, 150, 1400) * swell(end, [(0, 0.1), (1.2, 0.3), (2.6, 0.7), (end, 1)]), 0.0, 0.16)
    # Ribs, one after another, closer and closer together.
    at, gap = 0.7, 0.6
    while at < end - 0.06:
        onto(x, twig(rng.uniform(0.6, 1.1)), at, 0.35 + 0.35 * at / end)
        at += gap * rng.uniform(0.7, 1.25)
        gap = max(gap * 0.8, 0.09)
    return hard(onto(x, crush(), end - 0.02, 1.1), 1.8)


def chew():
    """Between her teeth, heard from in there. They close at a quarter of a second."""
    x = np.zeros(int(0.75 * RATE))
    onto(x, fibres(0.24, 14, 0.5), 0.0, 0.25)
    onto(x, weight(0.2, 30), 0.24, 0.35)
    onto(x, twig(1.0), 0.23, 0.9)
    onto(x, twig(0.6), rng.uniform(0.29, 0.35), 0.6)
    onto(x, fibres(0.35, 90, 1.5), 0.24, 0.8)
    onto(x, wet(0.48, 200, 2200) * swell(0.48, [(0, 0), (0.06, 1), (0.48, 0)]), 0.25, 0.5)
    return hard(x, 2.0)


def slap():
    x = np.zeros(int(0.28 * RATE))
    onto(x, skin(11, 450, 7000), 0.003, 1.0)
    onto(x, skin(7, 900, 9000), 0.003 + rng.uniform(0.006, 0.012), 0.6)
    return hard(onto(x, blow(0.2, 16, 130, 600), 0.003, 0.5), 1.8)


def thud():
    x = np.zeros(int(0.75 * RATE))
    onto(x, blow(0.7, 60, 75, 380), 0.003, 1.0)
    onto(x, blow(0.3, 14, 300, 2200), 0.003, 0.6)
    return hard(onto(x, fibres(0.25, 14, 2.0), 0.01, 0.25), 1.8)


def bell():
    return struck(1.1, [(2350, 5, 1), (2362, 5.5, 0.7), (3710, 7, 0.6), (5200, 10, 0.35), (6900, 16, 0.2)]) * np.clip(span(1.1) * 900, 0, 1)


def clang():
    """A toy pan."""
    return struck(0.9, [(610, 7, 1), (1480, 9, 0.7), (2630, 13, 0.5), (4100, 22, 0.3)]) + band(hiss(0.9), 900, 6000) * np.exp(-70 * span(0.9))


# What comes out of a loudspeaker as small as a crumb.
JINGLE = "c5:.5 e5:.5 g5:.5 e5:.5 a5:.5 g5:.5 e5:1 d5:.5 f5:.5 a5:.5 f5:.5 g5:.5 e5:.5 c5:1 c5:.5 e5:.5 g5:.5 c6:.5 b5:.5 g5:.5 e5:.5 g5:.5 f5:.5 d5:.5 b4:.5 d5:.5 c5:1 -:1"


def small(x):
    return band(np.tanh(x * 1.6), 450, 3200)


def tv_tune():
    notes = tune_of(JINGLE)
    x = np.zeros(int(sum(b for _, b in notes) * 0.3 * RATE))
    at = 0.0
    for tone, beats in notes:
        if tone:
            t = span(beats * 0.3)
            onto(x, (signal.square(TAU * tone * t, 0.3) + 0.5 * signal.square(TAU * tone / 2 * t)) * np.exp(-5 * t) * np.clip(t * 200, 0, 1), at)
        at += beats * 0.3
    return small(x)


def tv_talk():
    """Somebody talks, and it is no language at all."""
    x = np.zeros(int(6.0 * RATE))
    at = 0.1
    while at < 5.6:
        long = rng.uniform(0.09, 0.2)
        t = span(long)
        tone = signal.sawtooth(TAU * rng.uniform(170, 250) * t * (1 - 0.3 * t))
        mouth = rng.uniform(400, 1000)
        onto(x, (band(tone, mouth * 0.8, mouth * 1.25) + 0.6 * band(tone, mouth * 2.2, mouth * 2.9)) * np.sin(np.pi * t / long), at)
        at += long + (rng.uniform(0.25, 0.45) if rng.random() < 0.16 else 0.02)
    return small(x * 2)


def printer():
    """A tiny stepper motor that sings while it works. The last note runs into the first."""
    x = np.zeros(int(4.8 * RATE))
    notes = [523, 659, 587, 784, 698, 587, 494, 659, 523, 880, 698, 587]
    at = 0.0
    for i, f in enumerate(notes):
        t = span(0.4)
        whir = signal.square(TAU * f * t, 0.3) * 0.3 + np.sin(TAU * f * 2 * t) * 0.3 + np.sin(TAU * f / 4 * t) * 0.5
        whir *= swell(0.4, [(0, 0), (0.03, 1), (0.34, 0.85), (0.4, 0)])
        around(x, whir, at)
        around(x, struck(0.05, [(900, 120, 1), (2300, 200, 0.6)]), at, 0.5)
        at += 0.4
    return band(x, 90, 5000) + rounds(4.8, 200, 2500) * 0.12


def hypno():
    """Round and round and down."""
    t = span(5.0)
    wave_ = 1 + 0.06 * np.sin(TAU * 0.9 * t)
    x = sum(np.sin(TAU * np.cumsum(f * wave_ * (1 - 0.05 * t)) / RATE) for f in (110, 164.8, 220, 331))
    return band(x, 60, 2500) * swell(5.0, [(0, 0), (0.4, 1), (3.5, 0.8), (5.0, 0)])


def bowl():
    """A singing bowl, struck softly."""
    x = struck(4.0, [(262, 1.1, 1.0), (263.4, 1.1, 0.7), (708, 2.0, 0.28), (1330, 3.6, 0.08)])
    return x * np.clip(span(4.0) * 60, 0, 1)


def zap():
    t = span(0.7)
    gate = band((rng.random(len(t) // 240 + 1).repeat(240)[:len(t)] < 0.6).astype(float), None, 400, 1)
    return (signal.square(TAU * 100 * t) * 0.4 + band(hiss(0.7), 1500, None) * 2) * gate * np.exp(-3 * t)


def buzz():
    t = span(1.2)
    x = band(signal.square(TAU * 150 * t), 120, 2200) * band(((t % 0.4) < 0.28).astype(float), None, 60, 1)
    return x


def pat():
    """Your own small feet."""
    t = span(0.13)
    return band(hiss(0.13), 300, 3500) * np.exp(-55 * t) * 1.5 + glide(0.13, 230, 130, 40) * np.exp(-45 * t) * 0.8


def crawl():
    return band(hiss(0.4), 500, 4000) * swell(0.4, [(0, 0), (0.12, 1), (0.25, 0.5), (0.4, 0)])


def air(low, high, tilt):
    return rounds(6.0, low, high, tilt)


# --- What to make: name, how, loudness. Beds are set by their average, hits by their peak ---

HIT, BED = "peak", "rms"
def chink(size=1.0):
    """Two bits of metal knock together: grit and scratch, and no ring to it."""
    t = span(0.05 * size)
    x = np.zeros(len(t))
    for low, high, ms, loud in [(1800, 3600, 7, 0.5), (3600, 7000, 11, 1.0), (7000, 12000, 8, 0.9), (12000, 19000, 4, 0.6)]:
        air = band(rng.normal(0, 1, len(t) + 2000), low, high)[2000:]
        x += loud * air / air.std() * np.exp(-t * 1000 / (ms * size * rng.uniform(0.7, 1.3)))
    return x / np.abs(x).max()


def jingle():
    """A bunch of keys drops back into its bowl."""
    x = np.zeros(int(0.9 * RATE))
    at = 0.0
    while at < 0.62:
        onto(x, chink(rng.uniform(0.6, 1.3)), at, rng.uniform(0.35, 1.0) * (1 - at))
        at += rng.uniform(0.012, 0.06)
    onto(x, weight(0.2, 26), 0.05, 0.5)
    onto(x, band(hiss(0.7), 3000, 9000) * rough(0.7, 14, 60, 0.05) * swell(0.7, [(0, 0.5), (0.2, 0.3), (0.7, 0)]), 0.0, 0.5)
    return x


def roll():
    """A steel can over the floor. It grumbles, and its seam ticks at every turn."""
    s = 2.4
    x = rounds(s, 60, 380) * 0.8
    x = x * (0.55 + 0.45 * np.abs(np.sin(np.pi * 3 * span(s) / s)))
    x += rounds(s, 900, 3800) * 0.06
    for i in range(3):
        around(x, split(0.5), i * s / 3 + 0.05, 0.35)
        around(x, weight(0.12, 40), i * s / 3 + 0.05, 0.6)
    for _ in range(26):
        around(x, split(rng.uniform(0.1, 0.25)), rng.uniform(0, s), rng.uniform(0.02, 0.12))
    return x


def scrape():
    """Something heavy dragged along. It catches and lets go."""
    s = 2.6
    x = np.zeros(int(s * RATE))
    at = 0.0
    while at < s - 0.02:
        long = rng.uniform(0.05, 0.2)
        part = band(hiss(long + 0.05), 260, 3600)[int(0.05 * RATE):]
        part = part * np.sin(np.pi * np.arange(len(part)) / len(part)) ** 0.6
        around(x, part, at, rng.uniform(0.4, 1.0))
        at += long * rng.uniform(0.5, 1.1)
    for _ in range(70):
        around(x, split(rng.uniform(0.08, 0.3)), rng.uniform(0, s), rng.uniform(0.03, 0.2))
    return x + rounds(s, 70, 260) * 0.5


def spark():
    """The current jumps: a tear in the air, and what crackles after it."""
    x = np.zeros(int(0.4 * RATE))
    onto(x, split(0.7), 0.0, 1.0)
    onto(x, fibres(0.3, 60, 1.4), 0.004, 1.3)
    onto(x, band(hiss(0.16), 2500, 15000) * rough(0.16, 90, 300, 0.0) * swell(0.16, [(0, 1), (0.16, 0)]), 0.0, 0.9)
    return x


def plug():
    """Something snaps into place."""
    x = np.zeros(int(0.22 * RATE))
    onto(x, split(0.25), 0.0, 0.35)
    onto(x, split(0.9), 0.035, 1.0)
    onto(x, weight(0.14, 45), 0.035, 0.7)
    return x


def whirr():
    """A real printer: belts and a dry bearing, back and forth, and a knock at each end."""
    s = 3.2
    x = np.zeros(int(s * RATE))
    at = 0.0
    for long in [0.5, 0.3, 0.62, 0.38, 0.55, 0.25, 0.6]:
        part = (band(hiss(long + 0.05), 500, 2600) * rough(long + 0.05, 30, 90, 0.35))[int(0.05 * RATE):]
        part *= np.sin(np.pi * np.arange(len(part)) / len(part)) ** 0.35
        around(x, part, at, rng.uniform(0.6, 0.9))
        around(x, split(0.6), at + long - 0.02, 0.25)
        around(x, weight(0.07, 60), at + long - 0.02, 0.35)
        at += long
    return x + rounds(s, 120, 900) * 0.18


def sweep():
    """A bristle over boards: many stiff hairs that catch and spring free."""
    s = 0.42
    curve = swell(s, [(0, 0), (0.06, 1), (0.22, 0.75), (s, 0)])
    x = band(hiss(s), 1400, 9500) * rough(s, 40, 160, 0.15) * curve
    for _ in range(38):
        onto(x, split(rng.uniform(0.08, 0.16)), rng.uniform(0.01, 0.36), rng.uniform(0.05, 0.2))
    return x


def tape():
    """A strip of tape comes off its roll: it tears loose in quick small steps."""
    s = 0.38
    x = np.zeros(int(s * RATE))
    at = 0.0
    while at < s - 0.03:
        onto(x, split(rng.uniform(0.08, 0.18)), at, rng.uniform(0.35, 1.0) * (0.6 + at))
        at += rng.uniform(0.0022, 0.0065)
    onto(x, band(hiss(s), 2200, 12000) * swell(s, [(0, 0), (0.03, 0.5), (0.34, 0.8), (s, 0)]), 0.0, 0.5)
    onto(x, split(0.5), s - 0.045, 1.2)
    return x


def shutter():
    """A leaf snaps open and shut, then the spring settles."""
    x = np.zeros(int(0.24 * RATE))
    onto(x, split(0.3), 0.0, 0.7)
    onto(x, split(0.6), 0.045, 1.0)
    onto(x, weight(0.08, 70), 0.045, 0.5)
    onto(x, fibres(0.1, 14), 0.06, 0.4)
    return x


def feed():
    """Rubber rollers push paper along, tooth by tooth."""
    s = 0.72
    x = band(hiss(s), 700, 5200) * rough(s, 26, 80, 0.25) * swell(s, [(0, 0), (0.05, 0.8), (0.6, 0.7), (s, 0)])
    at = 0.03
    while at < s - 0.08:
        onto(x, split(rng.uniform(0.1, 0.2)), at, rng.uniform(0.12, 0.3))
        at += 0.041 * rng.uniform(0.9, 1.1)
    onto(x, split(0.4), s - 0.07, 0.5)
    return x


def beat():
    """Loud music through a bad little speaker: blows and hiss, no note anywhere."""
    s = 3.84
    x = np.zeros(int(s * RATE))
    step_ = s / 32
    for i in range(32):
        if i % 8 in (0, 3) or i in (22, 30):
            around(x, blow(0.2, 42, 55, 210), i * step_, 1.0)
        if i % 8 == 4:
            around(x, skin(26, 700, 5200), i * step_, 0.7)
            around(x, blow(0.12, 30, 150, 600), i * step_, 0.4)
        around(x, skin(5 if i % 4 != 2 else 16, 5200, 14000), i * step_ + (0.012 if i % 2 else 0), 0.2 if i % 2 else 0.34)
    return band(np.tanh(x * 1.7), 130, 9000)


def stuff():
    """Thick wool rammed into a hole: it drags along the edges and sits down with a dull blow."""
    s = 0.95
    x = band(hiss(s), 180, 2600) * rough(s, 14, 60, 0.2) * swell(s, [(0, 0), (0.12, 0.7), (0.5, 1), (0.7, 0.35), (s, 0)])
    onto(x, weight(0.3, 26), 0.52, 0.9)
    for _ in range(26):
        onto(x, split(rng.uniform(0.1, 0.25)), rng.uniform(0.05, 0.7), rng.uniform(0.05, 0.22))
    return x


def yarn():
    """A thread runs out of its knitting: stitch after stitch lets go."""
    s = 0.5
    x = band(hiss(s), 900, 6500) * rough(s, 30, 90, 0.1) * swell(s, [(0, 0), (0.05, 0.4), (0.4, 0.7), (s, 0)]) * 0.5
    at = 0.02
    while at < s - 0.06:
        onto(x, split(rng.uniform(0.1, 0.22)), at, rng.uniform(0.3, 0.7) * (0.5 + at))
        at += rng.uniform(0.014, 0.03)
    onto(x, split(0.45), s - 0.05, 1.0)
    return x


def gust():
    """Her breath through a hole as big as a door: a roar that flutters at the edges."""
    s = 3.6
    curve = swell(s, [(0, 0), (0.35, 0.9), (1.4, 1), (2.7, 0.7), (s, 0)])
    x = band(hiss(s), 60, 420) * rough(s, 5, 22, 0.35) * 1.4 + band(hiss(s), 420, 3800) * rough(s, 9, 45, 0.4) * 0.5
    return x * curve


def draw():
    """And in again: thinner and tighter, with a rattle of wet in it."""
    s = 2.6
    x = band(hiss(s), 500, 5200) * rough(s, 8, 36, 0.4) + band(hiss(s), 110, 500) * 0.5
    for _ in range(18):
        onto(x, split(rng.uniform(0.1, 0.2)), rng.uniform(0.5, 2.3), rng.uniform(0.1, 0.3))
    return x * swell(s, [(0, 0), (0.9, 0.6), (2.2, 1), (s, 0)])


def beads():
    """Glass beads knock together on a thread: grit and ticks, and nothing rings."""
    s = 0.7
    x = np.zeros(int(s * RATE))
    at = 0.0
    while at < s - 0.08:
        onto(x, chink(rng.uniform(0.35, 0.8)), at, rng.uniform(0.35, 1.0) * (1.0 - at))
        at += rng.uniform(0.025, 0.09)
    return x


def scrap(size=1.0, bright=1.0):
    """A bit of sheet metal that gets a knock: it rattles, and nothing rings."""
    t = span(0.35)
    x = band(hiss(0.35), 700 * bright, 6000 * bright) * np.exp(-t * 38 / size) * rough(0.35, 40, 160, 0.2)
    return x + band(hiss(0.35), 160, 700) * np.exp(-t * 26 / size) * 0.9


def cough(loud, low, high, wet_=0.0):
    """One firing of a tiny engine."""
    t = span(0.06)
    return loud * (band(hiss(0.06), low, high) * np.exp(-t * 70) + np.sin(TAU * 62 * t) * np.exp(-t * 50) * 0.8)


def engine(per_second, low, high, rattle, uneven=0.12):
    """A loop: hard little explosions in a tin, never quite the same."""
    s = 2.0
    x = np.zeros(int(s * RATE))
    count = int(per_second * s)
    for i in range(count):
        at = (i + rng.uniform(-uneven, uneven)) / per_second
        around(x, cough(rng.uniform(0.6, 1.0) * (1.25 if i % 4 == 0 else 1.0), low * rng.uniform(0.9, 1.1), high), at % s)
    for i in range(int(s * 26 * rattle)):
        around(x, scrap(0.25, rng.uniform(0.9, 1.5)), rng.uniform(0, s), 0.10 * rattle)
    return np.tanh((x + rounds(s, 90, 1400, -1) * 0.35) * 1.5)


def engine_race():
    return engine(74, 220, 4200, 1.3, 0.2)


def engine_van():
    return engine(33, 110, 1900, 1.0, 0.16)


def engine_city():
    """Electric: brushes on a dry collar, and the gears."""
    s = 2.0
    x = rounds(s, 900, 5200, -1) * 0.5 + rounds(s, 140, 700, -1) * 0.7
    for i in range(int(s * 46)):
        around(x, scrap(0.12, 1.5), (i + rng.uniform(-0.2, 0.2)) / 46 % s, 0.16)
    return x


def engine_start():
    """It cranks four times, coughs, and catches."""
    x = np.zeros(int(1.5 * RATE))
    for i in range(4):
        onto(x, weight(0.12, 30), 0.13 * i, 0.5)
        onto(x, scrap(0.5, 0.7), 0.13 * i + 0.02, 0.5)
        onto(x, band(hiss(0.11), 300, 2400) * rough(0.11, 60, 140, 0.2), 0.13 * i, 0.35)
    at = 0.56
    gap = 0.07
    while at < 1.4:
        onto(x, cough(1.2 * np.exp(-(at - 0.56) * 0.9), 130, 2600), at)
        at += gap * rng.uniform(0.85, 1.15)
        gap = max(gap * 0.88, 0.024)
    return np.tanh(x * 1.6) * swell(1.5, [(0, 1), (1.1, 1), (1.5, 0)])


def skid():
    """Rubber that sticks and lets go. No whistle in it."""
    s = 1.8
    x = np.zeros(int(s * RATE))
    at = 0.0
    while at < s:
        t = span(0.02)
        around(x, band(hiss(0.02), 380, 3000) * np.exp(-t * 160), at, rng.uniform(0.4, 1.0))
        at += rng.uniform(0.004, 0.0105)
    return x + rounds(s, 300, 1800) * 0.6


def car_door():
    x = np.zeros(int(0.55 * RATE))
    onto(x, band(hiss(0.12), 400, 2200) * rough(0.12, 40, 120, 0.2), 0.0, 0.4)
    onto(x, weight(0.25, 24), 0.15, 0.9)
    onto(x, scrap(0.7, 0.8), 0.15, 0.7)
    onto(x, split(0.7), 0.17, 0.5)
    return x


def car_bump():
    x = np.zeros(int(0.5 * RATE))
    onto(x, weight(0.3, 22), 0.0, 1.0)
    onto(x, scrap(0.9, rng.uniform(0.7, 1.0)), 0.0, 0.8)
    onto(x, scrap(0.5, 1.2), rng.uniform(0.07, 0.12), 0.35)
    return hard(x, 1.4)


def car_crash():
    """Metal folds, glass goes, and small things keep falling."""
    x = np.zeros(int(1.6 * RATE))
    onto(x, weight(0.45, 12), 0.0, 1.0)
    for i in range(9):
        onto(x, scrap(rng.uniform(0.7, 1.5), rng.uniform(0.6, 1.2)), rng.uniform(0, 0.2), rng.uniform(0.5, 1.0))
    onto(x, band(hiss(0.45), 200, 2600) * rough(0.45, 25, 140, 0.05) * swell(0.45, [(0, 1), (0.45, 0)]), 0.02, 0.9)
    onto(x, fibres(0.6, 120, 0.6), 0.04, 0.5)
    for i in range(10):
        onto(x, scrap(0.18, rng.uniform(1.2, 1.8)), rng.uniform(0.3, 1.2), rng.uniform(0.08, 0.3))
    return hard(x, 2.2)


def car_crush():
    """All of her weight on a tin: it groans, gives, and is flat."""
    x = np.zeros(int(1.9 * RATE))
    onto(x, band(hiss(1.0), 120, 1500) * rough(1.0, 14, 70, 0.02) * swell(1.0, [(0, 0.2), (0.35, 1), (0.8, 0.8), (1.0, 0)]), 0.0, 1.1)
    at = 0.05
    while at < 1.0:
        onto(x, scrap(rng.uniform(0.8, 1.8), rng.uniform(0.45, 1.0)), at, rng.uniform(0.5, 1.1))
        at += rng.uniform(0.03, 0.11)
    onto(x, weight(0.6, 9), 0.12, 1.1)
    onto(x, fibres(0.8, 200, 0.7), 0.2, 0.6)
    for i in range(7):
        onto(x, scrap(0.25, rng.uniform(1.0, 1.6)), rng.uniform(1.0, 1.6), rng.uniform(0.08, 0.22))
    return hard(x, 2.4)


def glass_crack():
    x = np.zeros(int(0.5 * RATE))
    onto(x, split(1.2), 0.0, 1.0)
    onto(x, fibres(0.35, 220, 0.35), 0.01, 0.8)
    onto(x, split(0.6), rng.uniform(0.1, 0.2), 0.5)
    return x


def glass_break():
    """A pane goes, and rains down in crumbs."""
    x = np.zeros(int(1.3 * RATE))
    onto(x, weight(0.2, 30), 0.0, 0.8)
    onto(x, split(1.4), 0.0, 1.0)
    onto(x, fibres(0.9, 420, 0.3) * swell(0.9, [(0, 1), (0.2, 0.8), (0.9, 0)]), 0.0, 1.0)
    for i in range(40):
        t = span(0.03)
        onto(x, band(hiss(0.03), 2500, 9000) * np.exp(-t * 190), 0.12 + rng.gamma(2.0, 0.16) % 1.0, rng.uniform(0.1, 0.5))
    return hard(x, 1.6)


def glass_tap():
    x = np.zeros(int(0.3 * RATE))
    onto(x, split(0.8), 0.0, 0.8)
    onto(x, weight(0.15, 40), 0.0, 0.5)
    return x


def horn():
    """Air through a torn reed: a croak, not a note."""
    s = 0.7
    x = band(hiss(s), 220, 2600) * rough(s, 95, 170, 0.0) * swell(s, [(0, 0), (0.03, 1), (0.5, 0.9), (s, 0)])
    return np.tanh(x * 2.6)


def boost():
    s = 1.8
    x = band(hiss(s), 500, 7000) * swell(s, [(0, 0), (0.05, 1), (0.9, 0.7), (s, 0)])
    onto(x, weight(0.4, 14), 0.0, 1.2)
    return x + band(hiss(s), 60, 400) * rough(s, 20, 60, 0.3) * swell(s, [(0, 1), (1.0, 0.7), (s, 0)])


def spray():
    s = 0.9
    x = band(hiss(s), 2500, 9000) * swell(s, [(0, 0), (0.04, 1), (0.75, 0.9), (s, 0)])
    for i in range(3):
        onto(x, split(0.4), 0.02 + 0.05 * i, 0.4)
    return x



# --- Under her foot for good: teeth, needle, foam, and her day far above you -----------------

def tooth_scrape():
    """Steel slips over enamel. Dry, and right inside your head."""
    n = rng.uniform(0.35, 0.5)
    x = stutter(n, 140, 60, 0.15) * swell(n + 0.1, [(0, 0), (0.05, 1), (n, 0.3), (n + 0.1, 0)])[:int(n * RATE)]
    return hard(x + 0.35 * band(hiss(n), 2500, 7000) * rough(n, 30, 120), 1.8)


def tooth_rock():
    """It moves in its socket: gum tears like wet cloth, and the bone around it ticks."""
    n = 0.6
    x = 0.7 * wet(n, 180, 1500) * swell(n, [(0, 0), (0.2, 1), (n, 0)])
    onto(x, fibres(0.4, 24, 1.0), 0.05, 0.6)
    return hard(onto(x, split(0.5), rng.uniform(0.15, 0.3), 0.6), 1.8)


def tooth_out():
    """A long wet crack, and then the hole it leaves."""
    x = np.zeros(int(1.15 * RATE))
    onto(x, stutter(0.45, 30, 120, 0.35), 0.0, 0.5)
    onto(x, twig(1.7), 0.42, 1.0)
    onto(x, fibres(0.35, 50, 1.4), 0.43, 0.6)
    onto(x, wet(0.6, 160, 1900) * swell(0.6, [(0, 0), (0.05, 1), (0.6, 0)]), 0.44, 0.6)
    onto(x, smacks(0.35, 22, 1.2, 300, 2000), 0.55, 0.5)
    return hard(x, 2.1)


def tooth_click():
    x = np.zeros(int(0.2 * RATE))
    at = 0.003
    for size in [1.0, 0.45, 0.25]:
        onto(x, split(0.35), at, size)
        at += rng.uniform(0.025, 0.05)
    return x


def gargle():
    """Too much in your mouth, and air that has to go through it."""
    n = rng.uniform(1.1, 1.5)
    x = throat(n, [(0, 150), (0.5 * n, 185), (n, 130)], [(0, 380, 900), (n, 480, 1100)], 1.0) * rough(n, 9, 24, 0.1)
    x = unit(x) + 0.8 * unit(bubbles(n, 40, 180, 900)) + 0.5 * wet(n, 200, 1500)
    return hard(x * swell(n, [(0, 0), (0.1, 1), (0.75 * n, 0.8), (n, 0)]), 1.7)


def needle_pop():
    """Skin that holds, and holds, and doesn't."""
    x = np.zeros(int(0.45 * RATE))
    onto(x, skin(7, 300, 2400), 0.01, 1.0)
    onto(x, split(0.3), 0.011, 0.6)
    onto(x, wet(0.38, 250, 2600) * swell(0.38, [(0, 0), (0.04, 1), (0.38, 0)]), 0.03, 0.6)
    return hard(x, 1.8)


def needle_punch():
    """Through the leather under you."""
    x = np.zeros(int(0.4 * RATE))
    onto(x, blow(0.25, 22, 120, 700), 0.003, 1.0)
    onto(x, skin(6, 900, 5000), 0.004, 0.6)
    return hard(onto(x, stutter(0.22, 120, 50, 0.15), 0.03, 0.5), 1.8)


def thread_drag():
    """Rough thread, all of it, through a hole that is too small."""
    n = 1.5
    x = stutter(n, 190, 150, 0.15)[:int(n * RATE)] * swell(n, [(0, 0), (0.1, 0.8), (1.1, 1), (n, 0)])
    return hard(x + 0.5 * band(hiss(n), 700, 4200) * rough(n, 40, 160) * swell(n, [(0, 0), (0.15, 1), (1.2, 0.9), (n, 0)]) + 0.35 * wet(n, 200, 1200), 1.6)


def stitch_tear():
    """One stitch comes out through your skin."""
    x = np.zeros(int(0.5 * RATE))
    onto(x, fibres(0.1, 20, 0.6), 0.0, 0.5)
    onto(x, split(0.8), 0.08, 0.9)
    onto(x, skin(8, 400, 4000), 0.082, 0.9)
    return hard(onto(x, smacks(0.35, 26, 1.5, 400, 3000), 0.09, 0.7), 1.9)


def skin_off():
    """Like a plaster from wet skin, only much longer."""
    n = 3.2
    x = fibres(n, 420, 1.0) * swell(n, [(0, 0.2), (1.2, 0.8), (2.6, 1), (n, 0)])
    x += 0.8 * slur(n, [(0, 700), (1.5, 1500), (2.8, 2600), (n, 1200)]) * rough(n, 25, 110, 0.1) * swell(n, [(0, 0), (0.2, 0.6), (2.6, 1), (n, 0)])
    return hard(onto(x, smacks(2.9, 150, 1.0, 300, 3200), 0.1, 0.7), 1.9)


def skin_drag():
    """Damp skin slides over leather, and over you."""
    n = 1.3
    x = slur(n, [(0, 380), (0.5, 800), (n, 420)]) * rough(n, 10, 45, 0.15) * swell(n, [(0, 0), (0.25, 1), (0.9, 0.8), (n, 0)])
    return hard(onto(x, smacks(1.0, 24, 1.0, 300, 1700), 0.15, 0.4), 1.5)


def foam():
    """All of her weight squeezes an old insole, and it drinks it up again."""
    x = np.zeros(int(1.1 * RATE))
    onto(x, blow(0.4, 70, 60, 260), 0.003, 1.0)
    onto(x, slur(0.4, [(0, 900), (0.4, 260)]) * rough(0.4, 20, 80, 0.2) * swell(0.4, [(0, 0), (0.05, 1), (0.4, 0)]), 0.01, 0.7)
    onto(x, unit(smear(0.45, 140, 900, 16)) * swell(0.45, [(0, 0), (0.1, 1), (0.45, 0)]), 0.06, 0.7)
    onto(x, slur(0.4, [(0, 240), (0.4, 1000)]) * rough(0.4, 24, 90, 0.1) * swell(0.4, [(0, 0), (0.3, 1), (0.4, 0)]), 0.62, 0.45)
    return hard(onto(x, smacks(0.4, 30, 0.8, 250, 1800), 0.62, 0.45), 1.8)


def bone_grate():
    """Two ends that don't fit any more."""
    n = 0.5
    x = stutter(n, 70, 110, 0.3)[:int(n * RATE)] * swell(n, [(0, 0), (0.15, 1), (n, 0)])
    return hard(x + 0.3 * wet(n, 160, 1000), 1.9)


def rib_out():
    x = np.zeros(int(1.0 * RATE))
    onto(x, wet(0.5, 160, 1500) * swell(0.5, [(0, 0), (0.3, 1), (0.5, 0.4)]), 0.0, 0.6)
    onto(x, twig(1.5), 0.45, 1.0)
    onto(x, fibres(0.3, 40, 1.4), 0.46, 0.6)
    return hard(onto(x, smacks(0.4, 30, 1.0, 300, 2400), 0.5, 0.7), 2.0)


def clipper():
    """The blades meet in whatever was between them."""
    x = np.zeros(int(0.35 * RATE))
    onto(x, split(1.0), 0.004, 1.0)
    onto(x, skin(5, 1500, 9000), 0.005, 0.7)
    onto(x, blow(0.15, 14, 200, 900), 0.006, 0.6)
    onto(x, split(0.4), 0.12 + rng.uniform(0, 0.03), 0.35)
    return hard(onto(x, wet(0.2, 300, 2500) * swell(0.2, [(0, 1), (0.2, 0)]), 0.01, 0.4), 1.8)


def fluff():
    """Something dry in something wet."""
    n = 0.55
    x = grit(n, 500, 600, 5000) * swell(n, [(0, 0), (0.15, 1), (n, 0)])
    return hard(unit(x) + 0.5 * wet(n, 180, 900) * swell(n, [(0, 0), (0.3, 1), (n, 0)]), 1.4)


def leather():
    """An old boot bends."""
    n = rng.uniform(0.5, 0.8)
    x = stutter(n, rng.uniform(35, 50), rng.uniform(18, 26), 0.35)[:int(n * RATE)] * swell(n, [(0, 0.2), (0.4 * n, 1), (n, 0)])
    return band(hard(x, 1.6), 120, 3200)


def laces():
    x = np.zeros(int(1.6 * RATE))
    for at in [0.0, 0.5, 1.0]:
        onto(x, band(hiss(0.35), 900, 5000) * rough(0.35, 40, 150) * swell(0.35, [(0, 0), (0.1, 1), (0.35, 0)]), at, rng.uniform(0.6, 1))
        onto(x, blow(0.1, 12, 200, 900), at + 0.33, 0.8)
    return x


def suck_off():
    """It lets go of you, and doesn't want to."""
    n = 1.6
    x = slur(n, [(0, 260), (1.0, 700), (1.25, 1900), (n, 800)]) * rough(n, 16, 70, 0.1) * swell(n, [(0, 0), (0.9, 0.8), (1.2, 1), (n, 0)])
    onto(x, smacks(1.3, 90, 0.7, 250, 2600), 0.1, 0.7)
    return hard(onto(x, skin(14, 250, 2200), 1.2, 0.9), 1.8)


def tongue_stretch():
    """It gets longer and thinner, until it can't."""
    n = 3.0
    x = slur(n, [(0, 350), (1.5, 800), (2.7, 2300), (n, 2600)], 1.6) * rough(n, 30, 130, 0.1) * swell(n, [(0, 0), (0.4, 0.5), (2.7, 1), (2.75, 0), (n, 0)])
    onto(x, fibres(1.4, 60, 0.4), 1.3, 0.5)
    onto(x, split(1.1), 2.72, 1.0)
    return hard(onto(x, smacks(0.25, 25, 1.5, 300, 2600), 2.73, 0.9), 1.8)


def thanks_wet():
    """Thank you, without teeth."""
    n = 1.25
    x = throat(n, [(0, 250), (0.35, 285), (0.7, 260), (n, 215)], [(0, 700, 1250), (0.4, 560, 1100), (0.62, 330, 1900), (0.8, 380, 1500), (n, 330, 800)], 0.35)
    x = unit(x) * swell(n, [(0, 0), (0.1, 1), (0.42, 0.7), (0.52, 0.08), (0.62, 0.9), (0.95, 0.6), (n, 0)])
    return hard(x + 0.35 * unit(smacks(n, 40, 1.0, 400, 3000)) + 0.3 * wet(n, 300, 1800) * swell(n, [(0, 0), (0.5, 1), (n, 0)]), 1.4)


def scream_far():
    """Somebody in the other boot."""
    n = rng.uniform(1.4, 2.0)
    x = throat(n, [(0, 380), (0.15, 620), (0.7 * n, 560), (n, 330)], [(0, 800, 1500), (n, 700, 1300)], 0.8)
    x = unit(x) * swell(n, [(0, 0), (0.08, 1), (0.7 * n, 0.8), (n, 0)])
    return band(x, 150, 900)


def far(long, people, low, high):
    """Voices through a wall of skin: none of them is a language, and nobody asks where you are."""
    x = 0.25 * rounds(long, low, high, -3)
    for _ in range(people):
        at = rng.uniform(0, long)
        base = rng.choice([125, 145, 210, 235, 260])
        for _ in range(rng.integers(4, 11)):
            n = rng.uniform(0.1, 0.24)
            t = span(n)
            mouth = rng.uniform(380, 850)
            tone = signal.sawtooth(TAU * np.cumsum(base * rng.uniform(0.85, 1.2) * (1 - 0.15 * t / n)) / RATE)
            around(x, unit(band(tone + 0.3 * hiss(n), mouth * 0.75, mouth * 1.3)) * np.sin(np.pi * t / n), at % long, rng.uniform(0.1, 0.35))
            at += n + 0.03
    return x


def tram():
    long = 8.0
    x = rounds(long, 35, 160, -5)
    for at in [0.4, 0.62, 2.4, 2.62, 4.4, 4.62, 6.4, 6.62]:
        around(x, blow(0.3, 40, 60, 300), at, 0.8)
    return hard(x, 1.6) + 0.4 * far(long, 5, 60, 300)


def drum():
    """The inside of a washing machine: water that is thrown around, and metal that turns."""
    long = 4.0
    x = 0.6 * rounds(long, 60, 420, -3)
    for n in range(4):
        around(x, blow(0.7, 130, 50, 320), n * 1.0 + 0.1, 1.2)
        around(x, unit(band(hiss(0.8), 250, 1800)) * swell(0.8, [(0, 0), (0.2, 1), (0.8, 0)]), n * 1.0 + 0.25, 0.35)
        around(x, bubbles(0.7, 50, 150, 900), n * 1.0 + 0.4, 0.3)
    return hard(x, 1.5)


def cups():
    """Somebody puts a cup down."""
    x = np.zeros(int(0.35 * RATE))
    onto(x, split(0.5), 0.004, 0.9)
    onto(x, skin(6, 700, 4200), 0.006, 0.8)
    return onto(x, split(0.35), rng.uniform(0.08, 0.16), 0.5)


SOUNDS = {
    "tooth_scrape": (tooth_scrape, HIT, -5, 3), "tooth_rock": (tooth_rock, HIT, -4, 4), "tooth_out": (tooth_out, HIT, -1, 4), "tooth_click": (tooth_click, HIT, -8, 3),
    "gargle": (gargle, HIT, -4, 4), "needle_pop": (needle_pop, HIT, -4, 4), "needle_punch": (needle_punch, HIT, -5, 3), "thread_drag": (thread_drag, HIT, -6, 4),
    "stitch_tear": (stitch_tear, HIT, -2, 4), "skin_off": (skin_off, HIT, -2, 1), "skin_drag": (skin_drag, HIT, -6, 3), "foam": (foam, HIT, -4, 5),
    "bone_grate": (bone_grate, HIT, -4, 4), "rib_out": (rib_out, HIT, -1, 2), "clipper": (clipper, HIT, -2, 3), "fluff": (fluff, HIT, -7, 3), "leather": (leather, HIT, -7, 4),
    "laces": (laces, HIT, -6, 1), "suck_off": (suck_off, HIT, -3, 2), "tongue_stretch": (tongue_stretch, HIT, -2, 1), "thanks_wet": (thanks_wet, HIT, -6, 2),
    "scream_far": (scream_far, HIT, -6, 3), "crowd": (lambda: far(9.0, 22, 90, 700), BED, -20, 0), "tram": (tram, BED, -19, 0), "drum": (drum, BED, -15, 0), "cups": (cups, HIT, -6, 3),
    "stuff": (stuff, HIT, -3, 2), "yarn": (yarn, HIT, -6, 3), "gust": (gust, BED, -21, 1), "draw": (draw, BED, -22, 1), "beads": (beads, HIT, -5, 3),
    "sweep": (sweep, HIT, -9, 3), "tape": (tape, HIT, -6, 2), "shutter": (shutter, HIT, -4, 1), "feed": (feed, HIT, -8, 2), "beat": (beat, BED, -19, 0),
    "jingle": (jingle, HIT, -3, 2), "roll": (roll, BED, -20, 0), "scrape": (scrape, BED, -20, 0), "spark": (spark, HIT, -2, 2),
    "plug": (plug, HIT, -5, 2), "whirr": (whirr, BED, -21, 0),
    "stomp": (stomp, HIT, -0.5, 2), "step_tile": (lambda: step("tile"), HIT, -2, 3),
    "step_wood": (lambda: step("wood"), HIT, -2, 3), "step_bath": (lambda: step("bath"), HIT, -2, 3),
    "creep": (creep, HIT, -8, 3), "creak": (lambda: groan(rng.uniform(0.6, 1.0), 18, 75), HIT, -6, 3),
    "her_breath": (her_breath, BED, -22, 0), "sniff": (sniff, HIT, -4, 1), "sigh": (sigh, HIT, -5, 1),
    "hum_a": (lambda: hum(HUM_A, 0.46), BED, -18, 0), "hum_b": (lambda: hum(HUM_B, 0.52), BED, -18, 0),
    "hum_c": (lambda: hum(HUM_C, 0.5), BED, -18, 0),
    "snore": (snore, HIT, -3, 1), "sneeze": (sneeze, HIT, -1, 1), "burp": (burp, HIT, -3, 1),
    "groan": (groan, HIT, -6, 4), "gag": (gag, HIT, -4, 4),
    "splat": (splat, HIT, -3, 2), "wipe": (wipe, HIT, -7, 2), "splash": (splash, HIT, -3, 1), "flush": (flush, HIT, -3, 1), "lick": (lick, HIT, -4, 2),
    "gulp": (gulp, HIT, -3, 1), "squelch": (squelch, HIT, -5, 2),
    "bone": (bone, HIT, -1, 4), "crush": (crush, HIT, -0.5, 3), "grind": (grind, HIT, -3, 3), "skull": (skull, HIT, -0.5, 1),
    "strain": (strain, HIT, -4, 4), "press": (press, HIT, -4, 3), "springs": (springs, HIT, -3, 3),
    "crush_slow": (crush_slow, HIT, -0.5, 1), "chew": (chew, HIT, -3, 3),
    "munch": (munch, HIT, -4, 2), "joint": (joint, HIT, -8, 1), "cloth": (lambda: cloth(0.9, 250, 3000), HIT, -6, 2),
    "rustle": (lambda: cloth(0.45, 700, 6000), HIT, -7, 2),
    "door_open": (door_open, HIT, -3, 1), "door_shut": (door_shut, HIT, -1, 1),
    "fridge": (fridge, BED, -22, 0), "clock": (clock, HIT, -6, 0), "drip": (drip, HIT, -5, 3),
    "draught": (draught, BED, -22, 0), "street": (street, BED, -24, 0), "night": (night, BED, -24, 0),
    "air_kitchen": (lambda: air(60, 500, -4), BED, -30, 0), "air_bath": (lambda: air(140, 1500, -4), BED, -30, 0),
    "air_bedroom": (lambda: air(50, 260, -5), BED, -32, 0), "air_hall": (lambda: air(70, 380, -5), BED, -30, 0),
    "air_living": (lambda: air(50, 420, -5), BED, -31, 0),
    "motor": (motor, BED, -14, 0), "fan": (fan, BED, -19, 0), "tune": (record, BED, -16, 0),
    "heart": (heart, HIT, -3, 0), "breath": (puff, BED, -34, 0),
    "inhale": (lambda: lungs(3.6, [(0, 0), (1.2, 0.7), (2.6, 1), (3.6, 0)], [(2700, 1.35, 1.0), (4800, 1.3, 0.6)]), BED, -34, 1),
    "exhale": (lambda: lungs(4.4, [(0, 0), (0.7, 1), (2.4, 0.5), (4.4, 0)], [(1250, 1.25, 0.6), (2300, 1.3, 1.0), (3900, 1.3, 0.4)]), BED, -34, 1),
    "thud": (thud, HIT, -1, 2), "crack": (crack, HIT, -1, 2), "slap": (slap, HIT, -2, 3),
    "pop": (lambda: glide(0.15, 500, 1700, 10) * np.exp(-26 * span(0.15)) * np.clip(span(0.15) * 700, 0, 1), HIT, -5, 1),
    "clang": (clang, HIT, -4, 1), "tv_tune": (tv_tune, BED, -20, 0), "tv_talk": (tv_talk, BED, -21, 0),
    "tv_hiss": (lambda: air(700, 6000, -1), BED, -25, 0),
    "printer": (printer, BED, -21, 0), "hypno": (hypno, HIT, -6, 1),
    "bell": (bell, HIT, -5, 1), "bowl": (bowl, HIT, -6, 1), "zap": (zap, HIT, -3, 1), "buzz": (buzz, HIT, -7, 1),
    "pat": (pat, HIT, -8, 3), "crawl": (crawl, HIT, -10, 2),
    "engine_race": (engine_race, BED, -17, 0), "engine_van": (engine_van, BED, -17, 0), "engine_city": (engine_city, BED, -23, 0), "skid": (skid, BED, -20, 0),
    "engine_start": (engine_start, HIT, -4, 1), "car_door": (car_door, HIT, -6, 2), "car_bump": (car_bump, HIT, -5, 3), "car_crash": (car_crash, HIT, -2, 3),
    "car_crush": (car_crush, HIT, -1, 2), "glass_crack": (glass_crack, HIT, -5, 2), "glass_break": (glass_break, HIT, -3, 2), "glass_tap": (glass_tap, HIT, -8, 1),
    "horn": (horn, HIT, -4, 1), "boost": (boost, HIT, -5, 1), "spray": (spray, HIT, -9, 1),
}


def finish(x, kind, level, loops):
    x = x - x.mean()
    if not loops:
        fade = min(len(x) // 4, int(0.02 * RATE))
        x[-fade:] *= np.linspace(1, 0, fade)
        x[:24] *= np.linspace(0, 1, 24)
    size = np.sqrt((x ** 2).mean()) if kind == BED else np.abs(x).max()
    x = x * 10 ** (level / 20) / size
    if np.abs(x).max() > 0.98:
        sys.exit("clips: peak %.2f" % np.abs(x).max())
    return x


# Sronefa picked these takes of them.
PICKED = ["step_tile", "step_wood", "step_bath", "stomp", "creep", "creak", "joint", "door_open", "door_shut", "thud", "slap", "splat", "wipe", "gulp", "sneeze"]
SHARP = PICKED + ["crack", "bone", "crush", "grind", "skull", "crush_slow", "chew", "jingle", "roll", "scrape", "spark", "plug", "whirr", "sweep", "tape", "shutter", "feed", "beat", "stuff", "yarn", "gust", "draw", "beads", "strain", "press", "springs",
    "engine_race", "engine_van", "engine_city", "skid", "engine_start", "car_door", "car_bump", "car_crash", "car_crush", "glass_crack", "glass_break", "glass_tap", "horn", "boost", "spray",
    "tooth_scrape", "tooth_rock", "tooth_out", "tooth_click", "needle_pop", "needle_punch", "thread_drag", "stitch_tear", "skin_off", "rib_out", "clipper", "bone_grate", "cups", "leather", "tongue_stretch", "fluff"]


def main():
    global rng, RATE
    OUT.mkdir(exist_ok=True)
    total = 0.0
    for name, (make, kind, level, takes) in SOUNDS.items():
        if len(sys.argv) > 1 and name not in sys.argv[1:]:
            continue
        for i in range(max(takes, 1)):
            RATE = 48000 if name in SHARP else 24000
            rng = np.random.default_rng(zlib.crc32(name.encode()) + i + (100 if name in PICKED else 0))
            x = finish(make(), kind, level, takes == 0)
            file = OUT / (name + ("_%d" % (i + 1) if takes > 1 else "") + ".wav")
            with wave.open(str(file), "wb") as w:
                w.setnchannels(1)
                w.setsampwidth(2)
                w.setframerate(RATE)
                w.writeframes((x * 32767).round().astype("<i2").tobytes())
            total += len(x) / RATE
            rms = 20 * np.log10(np.sqrt((x ** 2).mean()))
            seam = abs(x[0] - x[-1]) if takes == 0 else 0.0
            print("%-14s %5.2f s  peak %6.1f dB  average %6.1f dB  seam %.3f" % (file.stem, len(x) / RATE, 20 * np.log10(np.abs(x).max()), rms, seam))
    print("%.0f seconds in all" % total)


main()
