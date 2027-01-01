#!/usr/bin/env python3
"""Dev tool: makes every one-shot sound in assets/audio/.

    python3 tests/gen_sounds.py [name ...]      (from the godot/ directory; needs numpy)

STILL STAND-INS. They were made by arithmetic and judged by measurement
(tests/hear_sounds.py), never by an ear, and docs/SOUND_GUIDE.md is the way to replace
one. But they are made of the things on the table, as the picture is: paper, wood,
china, brass, an ember, breath, gut strings and the tines of a small music box.

HOW EACH MATERIAL IS MADE, because a tone with a fade on it is only ever a beep:

  paper   hundreds of tiny ticks, close together where it moves fast. Not hiss: hiss is rain
  wood    a very short knock put through the few notes a plank has, which die at once
  china   the same, with fewer, higher notes that are not in tune with each other
  tine    one note, a fainter one far above it that is gone in a tenth of a second, and
          the tap of the pin on the comb
  string  a stack of harmonics, each quieter and wavering, that takes time to start
  ember   single small pops, no two alike, over almost nothing
  cloth   paper's ticks, far more of them and none of them sharp: wool has no edge to crack

ALL OF IT IN ONE SMALL ROOM (`room()`): the same few walls after every sound. That is
most of what makes thirty separate files sound like one table.

NOTHING SHRILL. Everything passes `soft()`, which takes away the top, and the music box
stays under 1100 Hz.

LEVEL. Every file leaves here equally loud (`LOUD`, a tenth of a second at a time, as an
ear weighs it), unless its peak stops it first. How loud it is in the GAME is then one
number, `gain_db` in data/base/sounds.json, that means the same thing on every line.
"""
import math
import pathlib
import sys
import wave
import zlib

import numpy as np

SR = 44100
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "audio"

#: Loudness every file is brought to, in dB of its loudest tenth of a second, and the
#: peak none may pass.
LOUD = -24.0
PEAK = -3.0

#: The notes everything in the game is tuned to: A minor without the two that argue.
#: The score (tests/gen_music.py) is in it too, so a sound never lands on a wrong note.
A2, C3, D3, E3, G3 = 110.0, 130.81, 146.83, 164.81, 196.0
A3, C4, D4, E4, G4 = 220.0, 261.63, 293.66, 329.63, 392.0
A4, C5, D5, E5, G5 = 440.0, 523.25, 587.33, 659.26, 783.99
A5, C6 = 880.0, 1046.5


# ── tools ────────────────────────────────────────────────────────────────

def dice(name):
    """Its own dice for each sound, from its name: making one again changes no other."""
    return np.random.default_rng(zlib.crc32(name.encode()))


def empty(seconds, sr=SR):
    return np.zeros(int(seconds * sr))


def times(seconds, sr=SR):
    return np.arange(int(seconds * sr)) / sr


def add(into, what, at=0.0, gain=1.0, sr=SR):
    """`what` laid into `into` at `at` seconds. What runs past the end is lost."""
    i = int(at * sr)
    n = min(len(what), len(into) - i)
    if n > 0:
        into[i:i + n] += what[:n] * gain
    return into


def band(x, low, high, sr=SR, steep=2.0):
    """Only what is between `low` and `high`, with round shoulders so it does not ring."""
    n = len(x) + sr // 5
    f = np.fft.rfftfreq(n, 1.0 / sr)
    keep = np.ones_like(f)
    if low:
        keep /= np.sqrt(1.0 + (low / np.maximum(f, 1e-3)) ** (2 * steep))
    if high:
        keep /= np.sqrt(1.0 + (f / high) ** (2 * steep))
    return np.fft.irfft(np.fft.rfft(x, n) * keep, n)[:len(x)]


def bump(t, at, rise, fall):
    """Up to 1 at `at` over about `rise` seconds, and down over about `fall`."""
    d = t - at
    return np.where(d < 0, np.exp(-0.5 * (d / rise) ** 2), np.exp(-0.5 * (d / fall) ** 2))


def struck(t, attack):
    return np.minimum(1.0, t / attack) if attack > 0 else 1.0


# ── the materials ────────────────────────────────────────────────────────

def paper(rng, seconds, shape, low=500, high=5200, grains=2600, sr=SR):
    """Paper moving. `shape` is how fast it moves at each moment: more ticks, and louder."""
    t = times(seconds, sr)
    s = np.clip(shape(t), 0.0, 1.0)
    # Nothing at all where it hardly moves: one tick alone after the rest is a scratch.
    s = np.where(s > 0.06, s, 0.0)
    ticks = (rng.random(len(t)) < (0.25 + 0.75 * s) * (s > 0) * grains / sr) * rng.normal(0, 1, len(t))
    x = band(ticks, low, high, sr, 1.6)
    # Pressed flat BEFORE it is shaped: one tick standing over the others is a click in a
    # tape and not a sheet, and pressed after, four folds were one long hiss.
    x = np.tanh(x / max(1e-9, 1.8 * np.sqrt(np.mean(x ** 2)))) * 0.45
    # The sheet itself bends under them: a little breath below the ticks.
    under = band(rng.normal(0, 1, len(t)), 180, 900, sr) * 0.12
    follow = np.convolve(s ** 1.4, np.ones(sr // 700) / (sr // 700), "same")
    return (x + under) * follow


def cloth(rng, seconds, shape, low=160, high=1100, sr=SR):
    """Wool moving: so many ticks that none is heard, with the top of them gone."""
    return paper(rng, seconds, shape, low, high, 9000, sr)


def wood(rng, notes, seconds, hard=1800, sr=SR):
    """A knock on a plank whose notes are `notes`: [hertz, how loud, how long it lasts]."""
    t = times(seconds, sr)
    out = np.zeros(len(t))
    for f, a, last in notes:
        f *= 1.0 + 0.012 * rng.normal()
        out += a * np.exp(-t / last) * np.sin(2 * math.pi * f * t + rng.uniform(-0.4, 0.4))
    out *= struck(t, 0.0012)
    tap = band(rng.normal(0, 1, len(t)) * np.exp(-t / 0.0035), 120, hard, sr)
    return out + 0.9 * tap * struck(t, 0.0006)


def tine(f, seconds=1.6, bright=1.0, sr=SR):
    """One tooth of a music box."""
    t = times(seconds, sr)
    last = 0.42 * (440.0 / f) ** 0.35
    out = np.exp(-t / last) * np.sin(2 * math.pi * f * t)
    out += 0.16 * bright * np.exp(-t / (last * 0.45)) * np.sin(2 * math.pi * 2.0 * f * t + 0.4)
    # Where a clamped bar really has its second note, 6.27 times up: what makes it a tooth.
    if 6.27 * f < 7000:
        out += 0.07 * bright * np.exp(-t / 0.035) * np.sin(2 * math.pi * 6.27 * f * t)
    # The comb it is cut from, in its box.
    out += 0.10 * np.exp(-t / 0.05) * np.sin(2 * math.pi * 210 * t)
    end = np.minimum(1.0, (seconds - t) / 0.08)
    return out * struck(t, 0.0025) * end


def string(rng, f, seconds, rise=0.35, fall=0.6, dark=900.0, players=3, sr=SR):
    """A few low strings on one note, bowed close and gently."""
    t = times(seconds, sr)
    out = np.zeros(len(t))
    for p in range(players):
        rate = 4.4 + 0.5 * p + 0.3 * rng.random()
        sway = 0.0016 * np.minimum(1.0, t / 0.8) * np.sin(2 * math.pi * rate * t + rng.uniform(0, 6))
        turn = 2 * math.pi * np.cumsum(f * (1 + 0.0011 * (p - (players - 1) / 2)) * (1 + sway)) / sr
        for k in range(1, 15):
            if k * f > min(4200, sr * 0.45):
                break
            loud = (1.0 / k) / (1.0 + (k * f / dark) ** 2)
            # The box of the instrument: two places where it helps.
            loud *= 1.0 + 0.8 * math.exp(-((k * f - 280) / 90) ** 2) + 0.4 * math.exp(-((k * f - 520) / 120) ** 2)
            out += loud * np.sin(k * turn + rng.uniform(0, 6))
    hair = band(rng.normal(0, 1, len(t)), 500, 1900, sr) * 0.03
    shape = np.sin(0.5 * math.pi * np.minimum(1.0, t / rise)) ** 2
    shape *= np.sin(0.5 * math.pi * np.clip((seconds - t) / fall, 0.0, 1.0)) ** 2
    return (out / players + hair) * shape


def felt(f, seconds=2.2, sr=SR):
    """An old upright with felt between hammer and string."""
    t = times(seconds, sr)
    out = np.zeros(len(t))
    for k in range(1, 9):
        stretched = k * f * math.sqrt(1 + 0.0005 * k * k)
        if stretched > 3500:
            break
        for off in (-0.35, 0.3):
            out += 0.5 / k ** 1.7 * np.exp(-t / (0.95 / k ** 0.6)) * np.sin(2 * math.pi * (stretched + off) * t)
    hammer = 0.18 * np.exp(-t / 0.018) * np.sin(2 * math.pi * 95 * t)
    return (out * struck(t, 0.007) + hammer * struck(t, 0.003)) * np.minimum(1.0, (seconds - t) / 0.15)


def breath(rng, seconds, shape, low=300, high=1500, sr=SR):
    t = times(seconds, sr)
    return band(rng.normal(0, 1, len(t)), low, high, sr, 1.5) * shape(t)


def embers(rng, seconds, rate, high=4200, sr=SR):
    """Small pops, `rate(t)` of them a second."""
    t = times(seconds, sr)
    out = np.zeros(len(t))
    for i in np.flatnonzero(rng.random(len(t)) < rate(t) / sr):
        last = rng.uniform(0.0008, 0.006)
        p = times(last * 7, sr)
        f = rng.uniform(500, 2300)
        pop = np.exp(-p / last) * (np.sin(2 * math.pi * f * p) + 0.7 * rng.normal(0, 1, len(p)))
        add(out, pop * struck(p, 0.0004), i / sr, rng.random() ** 2.5 + 0.06, sr)
    return band(out, 260, high, sr)


# ── the room ─────────────────────────────────────────────────────────────

def room(x, wet=0.16, last=0.16, tail=0.25, sr=SR):
    """A small parlour with a carpet in it: a few walls, then very little."""
    rng = dice("the room")
    n = int(tail * sr)
    t = np.arange(n) / sr
    walls = np.zeros(n)
    for ms, a in ((7.3, 0.55), (11.9, -0.42), (17.1, 0.34), (23.7, 0.26), (31.3, -0.2)):
        walls[int(ms * sr / 1000)] += a
    walls += band(rng.normal(0, 1, n) * np.exp(-t / (last / 2.2)) * np.minimum(1.0, t / 0.012), 200, 2600, sr) * 0.09
    walls = band(walls, 150, 3200, sr)
    # Inside the length it has: what is asked for is what the file lasts.
    m = len(x) + n
    back = np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(walls, m), m)[:len(x)]
    return x + wet * back


def soft(x, high=6500, low=45, sr=SR):
    return band(x, low, high, sr, 2.0)


# ── how loud it is ───────────────────────────────────────────────────────

def weighed(x, sr=SR):
    """`x` as an ear hears it: deaf below, keen between two and five thousand (A-weighting,
    halfway: these are quiet sounds, but they are heard close)."""
    f = np.maximum(np.fft.rfftfreq(len(x), 1.0 / sr), 1e-3)
    f2 = f * f
    a = 1.2589 * 12194.0 ** 2 * f2 * f2 / ((f2 + 20.6 ** 2) * np.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2)) * (f2 + 12194.0 ** 2))
    return np.fft.irfft(np.fft.rfft(x) * a ** 0.75, len(x))


def loudness(x, sr=SR, window=0.1):
    """dB of its loudest tenth of a second. A short sound is not as loud as a long one of
    the same height, and a whole tenth, silence and all, is what says so."""
    w = np.concatenate([weighed(x, sr), np.zeros(int(window * sr))]) ** 2
    n = int(window * sr)
    run = np.cumsum(np.concatenate([[0.0], w]))
    return 10 * math.log10(max(1e-12, float(np.max(run[n:] - run[:-n])) / n))


def level(x, sr=SR, loud=LOUD, peak=PEAK):
    x = x - np.mean(x)
    x = x * 10 ** ((loud - loudness(x, sr)) / 20)
    top = float(np.max(np.abs(x)))
    ceiling = 10 ** (peak / 20)
    return x * min(1.0, ceiling / top)


def finish(x, sr=SR, head=0.0012, tail=0.02):
    """No gap before it, no click at either end."""
    x = x.copy()
    a, b = int(head * sr), int(tail * sr)
    x[:a] *= np.linspace(0, 1, a)
    x[-b:] *= np.linspace(1, 0, b) ** 2
    return x


def write(name, x):
    # Made at SR and kept at half of it: soft() left nothing above 6.5 kHz, and a file at
    # 44.1 kHz was half silence that a phone has to download.
    kept = np.fft.rfft(np.append(x, np.zeros(len(x) % 2)))
    x = np.fft.irfft(kept[:len(kept) // 2 + 1]) * 0.5
    x[0] = x[-1] = 0.0
    pcm = np.round(np.clip(x, -1, 1) * 32767).astype("<i2")
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / (name + ".wav")), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR // 2)
        w.writeframes(pcm.tobytes())


# ── what is on the table ─────────────────────────────────────────────────
#
# One function a moment. Each is handed its own dice and which take it is making.

TABLE = [(118, 0.8, 0.045), (196, 0.6, 0.03), (394, 0.5, 0.022), (640, 0.30, 0.014)]
DOOR = [(92, 0.8, 0.075), (151, 0.7, 0.055), (238, 0.6, 0.035), (427, 0.6, 0.026), (690, 0.35, 0.015)]
# Each has a note or two over 350 Hz: a phone's speaker has nothing below that, and a
# door made only of its low notes is, there, no door at all.
FLOOR = [(84, 0.8, 0.05), (151, 0.6, 0.035), (268, 0.5, 0.022), (452, 0.4, 0.014)]


def card_draw(rng, take):
    # Off the pile and over: a slide, then the edge.
    t0 = 0.045 + 0.01 * rng.random()
    x = paper(rng, 0.17, lambda t: 0.65 * bump(t, t0, 0.022, 0.018) + 0.9 * bump(t, 0.095, 0.003, 0.012), 700, 4600, 3000)
    return room(add(x, wood(rng, TABLE, 0.08, 1200), 0.10, 0.05))


def card_lay(rng, take):
    # A little air under it, then paper on wood through a cloth. Soon: this is the finger's
    # own sound, and forty thousandths of a second late was already a slow game.
    x = paper(rng, 0.30, lambda t: 0.35 * bump(t, 0.004, 0.006, 0.010) + bump(t, 0.022, 0.003, 0.014) + 0.16 * bump(t, 0.065, 0.02, 0.05), 450, 3600, 2600)
    return room(add(x, wood(rng, TABLE, 0.22, 900), 0.020, 0.34 + 0.05 * rng.random()))


def card_raise(rng, take):
    # A thumb under a corner.
    at = 0.022 + 0.006 * rng.random()
    return room(paper(rng, 0.10, lambda t: 0.6 * bump(t, at, 0.010, 0.018), 600, 3400, 2200), 0.1)


def card_back(rng, take):
    # Laying, the other way round: it lets go of the table and slides home.
    x = paper(rng, 0.30, lambda t: 0.5 * bump(t, 0.02, 0.006, 0.02) + 0.8 * bump(t, 0.13, 0.05, 0.035), 600, 3800, 2600)
    return room(add(x, wood(rng, TABLE, 0.1, 800), 0.012, 0.10))


def card_discard(rng, take):
    # Five cards swept together, and squared on the table.
    def moving(t):
        s = 0.6 * bump(t, 0.13, 0.07, 0.07)
        for i in range(5):
            s = s + 0.30 * bump(t, 0.05 + 0.037 * i, 0.004, 0.012)
        return s + 0.5 * bump(t, 0.315, 0.004, 0.018)
    x = paper(rng, 0.48, moving, 420, 3200, 2600)
    return room(add(x, wood(rng, TABLE, 0.15, 800), 0.312, 0.16))


def card_link(rng, take):
    # One tooth of the music box. Audio.gd climbs it as the line goes on.
    return room(tine(A4, 1.1), 0.22)


def card_pierce(rng, take):
    # Straight through: a string plucked and a small tear.
    t = times(0.62)
    pluck = sum(0.9 / k ** 1.4 * np.exp(-t / (0.20 / k ** 0.5)) * np.sin(2 * math.pi * k * E3 * t) for k in range(1, 9)) * struck(t, 0.002)
    tear = paper(rng, 0.62, lambda t: 0.9 * np.clip(t / 0.05, 0, 1) * np.exp(-np.maximum(t - 0.05, 0) / 0.03), 700, 4200, 3200)
    return room(pluck * 0.5 + tear * 0.7, 0.2)


def wall_hold(rng, take):
    # Their denial holds: a palm on a heavy door that does not move. Not a no; a not yet.
    x = empty(0.55)
    add(x, wood(rng, [(82, 0.8, 0.10), (124, 0.7, 0.075), (247, 0.6, 0.05), (415, 0.5, 0.035)], 0.5, 700), 0.012, 1.0)
    add(x, breath(rng, 0.45, lambda t: bump(t, 0.06, 0.03, 0.11), 220, 900), 0.0, 0.16)
    return room(x, 0.2)


def reading_resolve(rng, take):
    # THE EVENT. A low chord that opens, and three teeth of the box climbing over it,
    # as the ring goes out through the glow.
    x = empty(2.0)
    for f, a in ((A2, 0.9), (E3, 0.7), (A3, 0.45), (C4, 0.22)):
        add(x, string(rng, f, 1.9, 0.10, 1.4, 1100), 0.0, a * 0.55)
    for at, f, a in ((0.0, A4, 0.9), (0.085, C5, 0.75), (0.17, E5, 0.8)):
        add(x, tine(f, 1.6), at, a * 0.5)
    add(x, wood(rng, TABLE, 0.2, 600), 0.0, 0.2)
    return room(x, 0.26)


def reading_held(rng, take):
    # Nothing reaches them. The same beginning, that does not open.
    x = empty(0.95)
    add(x, string(rng, A2, 0.9, 0.05, 0.75, 600), 0.0, 0.7)
    add(x, felt(E3, 0.9), 0.0, 0.5)
    add(x, breath(rng, 0.6, lambda t: bump(t, 0.16, 0.07, 0.13), 250, 1000), 0.05, 0.10)
    return room(x, 0.2)


def light_runs(rng, take):
    # Light on its way down the crack, two thirds of a second of it (Sitter.gd, RUN to
    # OPEN): the rim of a small bowl, and grains of the box falling through it.
    x = empty(1.5)
    t = times(1.5)
    swell = np.sin(0.5 * math.pi * np.clip(t / 0.55, 0, 1)) ** 2 * np.exp(-np.maximum(t - 0.62, 0) / 0.26)
    for f, a in ((A4, 0.6), (A4 * 1.003, 0.5), (E5, 0.28), (A5, 0.10)):
        x += a * 0.30 * swell * np.sin(2 * math.pi * f * t)
    for i, f in enumerate((E5, D5, C5, A4, G4, A4)):
        at = 0.06 + 0.112 * i + 0.012 * rng.normal()
        add(x, tine(f, 0.7, 0.6), max(0.0, at), 0.20 + 0.035 * i)
    return room(x, 0.3)


def sitter_win(rng, take):
    # They go home whole: the evening's little tune, and this once it is finished.
    x = empty(4.0)
    tune = ((0.00, E4, 0.8), (0.26, G4, 0.8), (0.52, A4, 0.9), (0.92, C5, 0.9), (1.18, A4, 0.7), (1.44, G4, 0.75), (1.84, C5, 1.0))
    for at, f, a in tune:
        add(x, tine(f, 2.0), at, a * 0.55)
        add(x, felt(f / 2, 1.8), at, a * 0.13)
    for at, f, last in ((0.0, C3, 2.0), (0.0, G3, 2.0), (1.84, C3, 2.1), (1.84, E3, 2.1), (1.84, G3, 2.1)):
        add(x, string(rng, f, last, 0.30, 1.2, 1000), at, 0.34)
    return room(x, 0.28)


def sitter_lose(rng, take):
    # They leave as they came. The first half of the same tune, lower, on the old piano,
    # and it waits there. Not a buzzer: nobody is being told off.
    x = empty(3.2)
    for at, f, a in ((0.00, E3, 0.8), (0.42, G3, 0.75), (0.84, A3, 0.85), (1.50, E3, 0.7)):
        add(x, felt(f, 1.9), at, a)
        # And the octave, or on a phone there is no tune here at all.
        add(x, felt(2 * f, 1.5), at, a * 0.30)
    add(x, string(rng, A2, 3.0, 0.5, 1.8, 700), 0.1, 0.42)
    add(x, string(rng, C3, 2.4, 0.6, 1.5, 700), 0.7, 0.24)
    return room(x, 0.26)


def coin(rng, take):
    # A few old brass centimes put down, not dropped: low for coins.
    x = empty(0.42)
    for i, at in enumerate((0.0, 0.062 + 0.012 * rng.random(), 0.115 + 0.02 * rng.random())):
        t = times(0.3)
        f = rng.uniform(1250, 1500)
        c = sum(a * np.exp(-t / d) * np.sin(2 * math.pi * f * m * t) for m, a, d in ((1, 0.7, 0.05), (1.63, 0.45, 0.035), (2.41, 0.22, 0.02)))
        add(x, c * struck(t, 0.0015), at, 0.42 * (0.8 ** i))
        add(x, wood(rng, TABLE, 0.1, 1200), at, 0.30 * (0.8 ** i))
    return room(soft(x, 4600), 0.18)


def knock(rng, take):
    # Knuckles, on the far side of a wooden door.
    x = empty(0.42)
    add(x, wood(rng, DOOR, 0.36, 1500), 0.0, 1.0)
    # Two knuckles never land together.
    add(x, wood(rng, DOOR[1:], 0.2, 1300), 0.007 + 0.005 * rng.random(), 0.35)
    return room(x, 0.34, 0.24)


def door_open(rng, take):
    # The latch, and a hinge that has something to say but says it quietly.
    x = empty(0.75)
    add(x, wood(rng, [(420, 0.5, 0.012), (760, 0.35, 0.01), (1240, 0.15, 0.006)], 0.08, 2200), 0.0, 0.55)
    add(x, wood(rng, DOOR, 0.3, 700), 0.035, 0.40)
    t = times(0.5)
    turn = 2 * math.pi * np.cumsum(150 + 46 * np.sin(2.4 * t) + 5 * np.sin(2 * math.pi * 11 * t)) / SR
    creak = sum(np.sin(k * turn) / k ** 1.2 for k in range(1, 9)) * (0.6 + 0.4 * np.sin(2 * math.pi * 23 * t))
    add(x, band(creak, 250, 1300) * bump(t, 0.2, 0.08, 0.09), 0.08, 0.055)
    add(x, breath(rng, 0.6, lambda t: bump(t, 0.2, 0.09, 0.14), 200, 800), 0.08, 0.12)
    return room(x, 0.3, 0.24)


def door_shut(rng, take):
    x = empty(0.5)
    add(x, wood(rng, DOOR, 0.4, 600), 0.0, 0.9)
    add(x, wood(rng, [(390, 0.5, 0.012), (700, 0.3, 0.008)], 0.08, 1800), 0.055, 0.30)
    return room(x, 0.32, 0.24)


def unfold(rng, take):
    # A paper person opening: four folds, each a crack and the sheet after it.
    folds = [0.02, 0.085 + 0.01 * rng.random(), 0.15 + 0.01 * rng.random(), 0.22]
    def moving(t):
        return sum((1.0 - 0.13 * i) * bump(t, at, 0.0025, 0.011) + 0.20 * bump(t, at + 0.03, 0.02, 0.02) for i, at in enumerate(folds))
    x = paper(rng, 0.46, moving, 380, 3800, 3000)
    for i, at in enumerate(folds):
        add(x, wood(rng, [(260, 0.6, 0.012), (430, 0.4, 0.008)], 0.05, 900), at, 0.10 - 0.015 * i)
    return room(x, 0.24)


def step(rng, take):
    # A paper foot on a parlour floor.
    x = empty(0.20)
    add(x, wood(rng, FLOOR, 0.18, 420), 0.004, 0.75)
    add(x, paper(rng, 0.16, lambda t: 0.5 * bump(t, 0.02, 0.008, 0.028), 400, 2200, 2000), 0.0, 0.8)
    return room(x, 0.26)


def sit(rng, take):
    # Into the chair, with a little weight: the seat, and one joint of it.
    x = empty(0.50)
    add(x, wood(rng, FLOOR, 0.3, 400), 0.0, 0.8)
    add(x, paper(rng, 0.3, lambda t: 0.6 * bump(t, 0.03, 0.012, 0.06), 350, 2000, 2200), 0.0, 0.9)
    t = times(0.2)
    turn = 2 * math.pi * np.cumsum(205 - 70 * t / 0.2) / SR
    add(x, band(sum(np.sin(k * turn) / k for k in range(1, 6)), 200, 1000) * bump(t, 0.07, 0.03, 0.04), 0.06, 0.10)
    return room(x, 0.24)


def china(rng, f, seconds=0.35):
    t = times(seconds)
    return sum(a * np.exp(-t / d) * np.sin(2 * math.pi * f * m * t) for m, a, d in ((1, 0.8, 0.055), (1.52, 0.4, 0.035), (2.33, 0.2, 0.016))) * struck(t, 0.0012)


def sip(rng, take):
    # Off the saucer, a breath over the tea, and back (Reading.gd, _sip()).
    x = empty(1.45)
    add(x, china(rng, 1080), 0.0, 0.30)
    add(x, breath(rng, 0.7, lambda t: bump(t, 0.30, 0.12, 0.05), 500, 1500), 0.18, 0.14)
    add(x, china(rng, 940), 1.05, 0.42)
    add(x, wood(rng, TABLE, 0.12, 700), 1.05, 0.22)
    return room(x, 0.18)


def cup(rng, take):
    # A cup put down for somebody: its saucer first, through the cloth, then the cup in it,
    # which rocks once. A lower cup than your own, so that the two are not one sound.
    x = empty(0.46)
    f = (900, 960)[take]
    add(x, wood(rng, TABLE, 0.16, 800), 0.0, 0.50)
    add(x, china(rng, f * 0.82, 0.3), 0.002, 0.30)
    add(x, china(rng, f), 0.070 + 0.012 * rng.random(), 0.42)
    add(x, china(rng, f * 1.01, 0.25), 0.150 + 0.015 * rng.random(), 0.15)
    return room(x, 0.18)


def coat(rng, take):
    # A wet coat going up on its hook: the sweep of it, the peg, and the weight that swings
    # once against the wall.
    x = cloth(rng, 0.62, lambda t: 0.75 * bump(t, 0.07, 0.035, 0.06) + 0.45 * bump(t, 0.30, 0.05, 0.08))
    add(x, wood(rng, [(310, 0.7, 0.020), (505, 0.5, 0.014), (830, 0.2, 0.008)], 0.14, 1300), 0.155, 0.42)
    add(x, wood(rng, FLOOR, 0.2, 380), 0.31, 0.16)
    return room(x, 0.22)


def petals(rng, take):
    # What comes down when somebody is mended is cut from paper: a handful let go at once,
    # then one and another reaching the floor. Under the tune, and never over it.
    lands = [0.34 + 0.115 * i + rng.uniform(-0.04, 0.04) for i in range(9)]
    def falling(t):
        s = 0.55 * bump(t, 0.07, 0.04, 0.13)
        for i, at in enumerate(lands):
            s = s + (0.44 - 0.027 * i) * bump(t, at, 0.005, 0.016)
        return s
    return room(paper(rng, 1.6, falling, 520, 3000, 2400), 0.28)


def chair(rng, take):
    # Kicked over: two legs drag on the floor, and the back of it comes down. Wood on a
    # carpeted plank, and no crash: nobody here is meant to jump.
    x = empty(0.72)
    t = times(0.2)
    turn = 2 * math.pi * np.cumsum(172 + 55 * t / 0.2 + 7 * np.sin(2 * math.pi * 31 * t)) / SR
    drag = sum(np.sin(k * turn) / k for k in range(1, 9)) * (0.55 + 0.45 * np.sin(2 * math.pi * 31 * t))
    add(x, band(drag, 220, 1200) * bump(t, 0.055, 0.03, 0.05), 0.0, 0.42)
    add(x, wood(rng, FLOOR, 0.2, 500), 0.0, 0.32)
    down = 0.20 + 0.015 * take
    add(x, wood(rng, DOOR, 0.35, 900), down, 0.95)
    add(x, wood(rng, [(262, 0.6, 0.03), (431, 0.5, 0.02), (705, 0.25, 0.01)], 0.16, 1200), down + 0.085, 0.40)
    add(x, wood(rng, FLOOR, 0.16, 500), down + 0.17, 0.20)
    return room(x, 0.26)


def mark_on(rng, take):
    # A mark comes onto your hand: the warmth of the lamp on skin, one low note of brass.
    x = empty(1.7)
    t = times(1.7)
    for m, a, d in ((1, 0.8, 0.6), (2.0, 0.35, 0.42), (2.76, 0.20, 0.28), (4.1, 0.07, 0.12)):
        x += a * 0.5 * np.exp(-t / d) * np.sin(2 * math.pi * A3 * m * t) * struck(t, 0.02)
    add(x, breath(rng, 0.9, lambda t: bump(t, 0.18, 0.10, 0.22), 250, 1200), 0.0, 0.16)
    add(x, tine(E4, 1.3), 0.16, 0.30)
    return room(x, 0.28)


def note_found(rng, take):
    # A scrap of paper slides in, and the box says two notes: look.
    x = empty(1.5)
    add(x, paper(rng, 0.4, lambda t: 0.6 * bump(t, 0.12, 0.06, 0.09), 600, 3800, 2400), 0.0, 0.55)
    add(x, tine(A4, 1.0), 0.20, 0.42)
    add(x, tine(D5, 1.2), 0.37, 0.46)
    return room(x, 0.26)


def ember(rng, take):
    # A card spoken for good: its edge catches, and it is out.
    x = embers(rng, 0.6, lambda t: 120 * np.exp(-t / 0.16)) * 0.9
    add(x, breath(rng, 0.6, lambda t: bump(t, 0.09, 0.03, 0.13), 260, 1300), 0.0, 0.22)
    return room(x, 0.16)


def burn(rng, take):
    # The one that goes in the fire: it catches, takes, and settles into the grate.
    x = embers(rng, 1.7, lambda t: 70 * bump(t, 0.40, 0.20, 0.55) + 6)
    def flame(t):
        return bump(t, 0.34, 0.15, 0.45) * (0.8 + 0.2 * np.sin(2 * math.pi * 7.3 * t + 2 * np.sin(5.1 * t)))
    add(x, breath(rng, 1.7, flame, 110, 700), 0.0, 0.50)
    add(x, paper(rng, 0.5, lambda t: 0.35 * bump(t, 0.2, 0.09, 0.15), 500, 2800, 1800), 0.05, 0.5)
    add(x, wood(rng, FLOOR, 0.2, 350), 1.12, 0.22)
    return room(x * np.minimum(1.0, (1.7 - times(1.7)) / 0.4), 0.18)


def minitel_page(rng, take):
    # A page coming down the line, 1200 baud, as heard from the next room: two soft tones
    # taking turns inside a beige box, and the relay before them.
    x = empty(0.55)
    n = 26
    step_ = int(0.40 * SR / n)
    f = np.repeat(np.where(rng.random(n) < 0.55, 390.0, 520.0), step_)
    turn = 2 * math.pi * np.cumsum(f) / SR
    chatter = (np.sin(turn) + 0.25 * np.sin(2 * turn)) * np.repeat(0.35 + 0.65 * rng.random(n), step_)
    chatter = band(chatter, 280, 1500) * np.sin(math.pi * np.linspace(0, 1, len(chatter))) ** 0.5
    add(x, chatter, 0.04, 0.20)
    add(x, wood(rng, [(520, 0.6, 0.008), (900, 0.3, 0.005)], 0.05, 1800), 0.0, 0.5)
    return room(x, 0.2)


def ui_move(rng, take):
    # A fingertip going from one thing to the next.
    x = paper(rng, 0.055, lambda t: 0.5 * bump(t, 0.008, 0.003, 0.010), 400, 2400, 2600)
    return add(x, wood(rng, [(310, 0.5, 0.008), (520, 0.25, 0.005)], 0.05, 900), 0.004, 0.30)


def ui_press(rng, take):
    # A small wooden key going down.
    x = empty(0.11)
    add(x, wood(rng, [(240, 0.8, 0.018), (395, 0.45, 0.012), (690, 0.18, 0.007)], 0.10, 1300), 0.001, 0.9)
    return room(x, 0.12)


#: Every moment, and how many takes of it. Several where it comes often: the same sound
#: twice running is what gives a machine away.
TAKES = {
    "card_draw": 4, "card_lay": 4, "card_raise": 3, "card_back": 2, "card_discard": 2,
    "card_link": 1, "card_pierce": 2, "wall_hold": 2,
    "reading_resolve": 1, "reading_held": 1, "light_runs": 1,
    "sitter_win": 1, "sitter_lose": 1,
    "coin": 2, "knock": 3, "door_open": 1, "door_shut": 1, "unfold": 2, "step": 4, "sit": 1,
    "sip": 1, "cup": 2, "coat": 1, "petals": 1, "chair": 2, "mark_on": 1, "note_found": 1, "ember": 2, "burn": 1, "minitel_page": 2,
    "ui_move": 3, "ui_press": 3,
}


def file_of(name, take):
    """`card_lay`, `card_lay_2`, `card_lay_3`: autoload/Audio.gd, takes_of()."""
    return name if take == 0 else "%s_%d" % (name, take + 1)


def main(only):
    for name, takes in TAKES.items():
        if only and name not in only:
            continue
        for take in range(takes):
            made = file_of(name, take)
            x = finish(level(soft(globals()[name](dice(made), take))))
            write(made, x)
            print("%-18s %5.2fs  peak %5.1f  loud %5.1f" % (made, len(x) / SR, 20 * math.log10(np.max(np.abs(x))), loudness(x)))


if __name__ == "__main__":
    main(sys.argv[1:])
