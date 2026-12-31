#!/usr/bin/env python3
"""Dev tool: makes the score and the room, the loops in assets/audio/.

    python3 tests/gen_music.py [name ...]       (godot/; needs numpy, and ffmpeg for .ogg)

The looping half of tests/gen_sounds.py, made of the same strings, felt and music box, in
the same small room and the same five notes. Stand-ins as those are: nobody has listened
to them. docs/SOUND_GUIDE.md says how to put a real track in the place of one.

ONE LITTLE TUNE, and it is everywhere: the box plays scraps of it on the menu, it starts
and stops on the map, it is under the table while somebody is being mended
(`the_table_warm`), and it is only ever FINISHED when they go home whole (`sitter_win` in
gen_sounds.py). At the end of a run it falls.

SPARSE. Whoever plays has this on for an hour and is reading: it is mostly room between
notes. No two notes stand at the same distance, so nobody counts them.

EVERY LOOP COMES ROUND IN SILENCE. On a desktop the engine joins the end to the
beginning on the exact sample, and any loop that is a circle will do. IN A BROWSER IT
DOES NOT: the page is told the sound has ended, and starts it again, a few thousandths of
a second late and more on a slow phone, so a string held over the join is cut and struck
again. So the music takes a breath there and the rain holds off a moment (`Bed.heard`,
`hush`), as both do anyway, and there is nothing at the join to cut. What has not died
away by then still goes round to the beginning (`Bed.lay`).

.OGG, WHERE THESE WERE .WAV. The page is downloaded on phones: twice the length for the
same weight, and the engine loops an .ogg on the exact sample.
"""
import math
import subprocess
import sys

import numpy as np

import gen_sounds as g
from gen_sounds import A2, A3, A4, C3, C4, C5, D3, D4, D5, E3, E4, E5, G3, G4, OUT

#: Half the rate the one-shots are made at, and the one they are kept at: nothing here has anything over 8 kHz.
SR = 22050


class Bed:
    """A loop being filled. What runs past its end comes round to its beginning."""

    def __init__(self, seconds):
        self.x = np.zeros(int(seconds * SR))
        self.seconds = seconds

    def lay(self, what, at, gain=1.0):
        n = len(self.x)
        np.add.at(self.x, (int(at * SR) + np.arange(len(what))) % n, what * gain)

    def heard(self, wet=0.34, away=2.2):
        """In the room, going round: three times the loop, and the middle one kept. And
        quiet where it comes round: `away` seconds to die away, and in again gently."""
        three = np.concatenate([self.x] * 3)
        out = g.room(three, wet, 0.30, 0.6, SR)
        n = len(self.x)
        return g.soft(out, 6500, 40, SR)[n:2 * n] * hush(self.seconds, away)


def hush(seconds, away):
    t = np.arange(int(seconds * SR)) / SR
    comes = np.clip((t - 0.02) / 0.4, 0.0, 1.0)
    goes = np.clip((seconds - 0.04 - t) / away, 0.0, 1.0)
    return np.sin(0.5 * math.pi * comes) ** 2 * np.sin(0.5 * math.pi * goes) ** 2


def around(rng, seconds, low, high):
    """Noise that is already a circle: made of whole waves, so its end meets its start."""
    n = int(seconds * SR)
    f = np.fft.rfftfreq(n, 1.0 / SR)
    much = 1.0 / np.sqrt(1.0 + (low / np.maximum(f, 1e-3)) ** 4) / np.sqrt(1.0 + (f / high) ** 3)
    turn = np.exp(2j * math.pi * rng.random(len(f)))
    x = np.fft.irfft(much * turn, n)
    return x / np.sqrt(np.mean(x ** 2))


def slow(rng, seconds, waves=5):
    """0..1, rising and falling lazily, and round."""
    t = np.arange(int(seconds * SR)) / SR
    x = sum(np.sin(2 * math.pi * k * t / seconds + rng.uniform(0, 6.28)) / k ** 0.7 for k in range(1, waves + 1))
    return (x - x.min()) / (x.max() - x.min())


def chord(b, rng, notes, at, last, gain, dark=700.0):
    """Strings coming and going under the rest: a floor, not a hum, so they are kept low."""
    for f in notes:
        b.lay(g.string(rng, f, last, min(2.4, last * 0.35), min(3.2, last * 0.45), dark, 3, SR), at + 0.15 * rng.random(), 0.6 * gain)


def box(b, notes, gain):
    for at, f, a in notes:
        b.lay(g.tine(f, 2.2, 0.8, SR), at, a * gain)


def keys(b, notes, gain):
    for at, f, a in notes:
        b.lay(g.felt(f, 2.8, SR), at, a * gain)


# ── the score ────────────────────────────────────────────────────────────

def parlour(rng):
    # The lamp is on and nobody is in yet. Two breaths of strings, and the box trying its tune.
    b = Bed(36.0)
    chord(b, rng, (A2, E3, C4), 0.0, 10.5, 0.15)
    chord(b, rng, (C3, G3, E4), 9.2, 10.0, 0.13)
    chord(b, rng, (D3, A3), 18.4, 9.5, 0.15)
    chord(b, rng, (E3, G3, A2), 27.0, 10.5, 0.12)
    box(b, ((2.1, E4, .8), (2.75, G4, .7), (3.4, A4, .9), (6.9, C5, .6), (11.6, G4, .7), (12.3, E4, .6), (15.8, D5, .5), (16.5, C5, .6), (20.6, A4, .8), (21.3, G4, .6), (22.6, D4, .6), (29.4, E4, .7), (30.1, G4, .6), (32.2, A4, .5)), 0.34)
    keys(b, ((0.4, A2, .8), (9.7, C3, .7), (18.8, D3, .7), (27.3, E3, .6)), 0.30)
    return b.heard()


def the_evening(rng):
    # The night's page in front of you. A plucked string walking, not in a hurry, and
    # looking up now and then.
    b = Bed(32.0)
    walk = ((0.0, A2), (1.38, E3), (2.7, A3), (4.1, G3), (5.6, C3), (7.0, G3), (8.35, C4), (11.2, D3), (12.6, A3), (13.9, D4), (15.4, C4),
            (17.0, E3), (18.4, G3), (19.7, E3), (22.4, A2), (23.8, C3), (25.1, E3), (26.5, G3), (28.0, E3))
    for at, f in walk:
        t = np.arange(int(1.3 * SR)) / SR
        p = sum(np.exp(-t / (0.42 / k ** 0.6)) / k ** 1.7 * np.sin(2 * math.pi * k * f * t) for k in range(1, 8)) * g.struck(t, 0.005)
        b.lay(p * np.minimum(1.0, (1.3 - t) / 0.2), at, 0.27 + 0.05 * rng.random())
    chord(b, rng, (A2, E3), 0.0, 12.0, 0.085)
    chord(b, rng, (D3, A3), 11.0, 9.0, 0.08)
    chord(b, rng, (E3, C4), 20.5, 12.0, 0.075)
    box(b, ((9.1, E4, .7), (9.6, G4, .7), (10.1, A4, .8), (16.1, C5, .6), (21.0, A4, .6), (21.6, G4, .6)), 0.30)
    return b.heard()


def the_table(rng):
    # A reading. Somebody is talking over this: one long low string, and a key now and then.
    b = Bed(32.0)
    chord(b, rng, (A2,), 0.0, 14.0, 0.26, 480)
    chord(b, rng, (E3,), 5.0, 13.0, 0.12, 520)
    chord(b, rng, (A2,), 12.5, 12.0, 0.24, 480)
    chord(b, rng, (G3,), 18.0, 9.0, 0.08, 560)
    chord(b, rng, (A2, E3), 22.5, 12.0, 0.17, 480)
    keys(b, ((3.2, A3, .7), (8.9, E3, .7), (10.0, G3, .45), (17.3, D3, .6), (24.6, E3, .7), (28.1, A3, .4)), 0.30)
    return b.heard()


def the_table_warm(rng):
    # What comes in over the_table as whoever sits there is mended, exactly as long as it
    # and in step: the third that makes the chord kind, and the tune on the box, which
    # does not finish. Finishing it is what going home is for.
    b = Bed(32.0)
    chord(b, rng, (C4, E4), 0.5, 9.5, 0.13, 900)
    chord(b, rng, (C3, G3, E4), 9.0, 9.5, 0.12, 900)
    chord(b, rng, (C4, D4), 18.0, 7.5, 0.11, 900)
    chord(b, rng, (C3, G3, C4), 24.5, 8.0, 0.13, 900)
    box(b, ((1.6, E4, .8), (2.15, G4, .8), (2.7, A4, .9), (4.6, C5, .8), (5.2, A4, .7), (5.8, G4, .7), (12.4, E4, .7), (12.95, G4, .7), (13.5, C5, .8), (15.4, D5, .6), (16.0, C5, .7),
            (20.4, A4, .7), (21.0, G4, .7), (22.9, E4, .6), (26.2, G4, .7), (26.8, A4, .8), (29.3, C5, .6)), 0.34)
    return b.heard()


def the_mayor(rng):
    # The last half hour of the third night. Uneasy and not frightening: a clock in the
    # next room that is a little late, and one note that would rather be its neighbour.
    b = Bed(24.0)
    chord(b, rng, (A2,), 0.0, 13.0, 0.26, 420)
    chord(b, rng, (A2,), 11.5, 13.5, 0.26, 420)
    chord(b, rng, (116.54,), 5.0, 8.0, 0.10, 420)
    chord(b, rng, (E3,), 14.0, 9.0, 0.09, 500)
    chord(b, rng, (155.56,), 18.5, 5.0, 0.06, 500)
    for i in range(15):
        w = g.wood(rng, [(196, 0.8, 0.03), (331, 0.5, 0.02), (560, 0.3, 0.012)], 0.25, 900, SR)
        b.lay(w, 1.5 * i + (0.11 if i % 2 else 0.0), 0.10 if i % 4 else 0.15)
    keys(b, ((2.9, E3, .7), (9.2, C3, .7), (10.4, A2, .7), (16.4, G3, .5), (17.1, E3, .6), (20.8, D3, .5)), 0.34)
    return b.heard()


def after(rng):
    # The knocking has stopped. The tune comes down the stairs, with room round it.
    b = Bed(34.0)
    chord(b, rng, (C3, G3), 0.0, 11.5, 0.14)
    chord(b, rng, (A2, E3), 10.0, 12.0, 0.16)
    chord(b, rng, (D3, A3), 20.5, 8.0, 0.11)
    chord(b, rng, (A2, E3, C4), 27.0, 8.5, 0.12)
    keys(b, ((0.8, E4, .7), (1.9, C4, .6), (3.2, A3, .8), (6.4, G3, .6), (10.6, A2, .8), (12.8, D4, .6), (13.9, C4, .6), (15.3, G3, .7), (20.9, D3, .7), (23.6, A3, .5), (24.9, G3, .5), (27.6, A2, .8)), 0.36)
    box(b, ((8.1, E4, .5), (17.9, C5, .4), (18.7, A4, .5), (30.4, G4, .4), (31.0, E4, .5)), 0.28)
    return b.heard()


# ── the room ─────────────────────────────────────────────────────────────

def rain(rng):
    # The room itself: weather on the far side of the glass, and drops off the gutter.
    secs = 40.0
    b = Bed(secs)
    b.x += around(rng, secs, 180, 900) * 0.10 * (0.55 + 0.45 * slow(rng, secs))
    b.x += around(rng, secs, 900, 2600) * 0.030 * (0.35 + 0.65 * slow(rng, secs, 7))
    b.x += around(rng, secs, 50, 140) * 0.07
    # On the pane, each a small tick on glass.
    for _ in range(int(9 * secs)):
        t = np.arange(int(0.03 * SR)) / SR
        f = rng.uniform(700, 2400)
        b.lay(np.exp(-t / rng.uniform(0.002, 0.006)) * np.sin(2 * math.pi * f * t), secs * rng.random(), 0.11 * rng.random() ** 3)
    # Off the gutter, into something that was left out.
    for at in (3.1, 6.6, 11.9, 15.2, 21.7, 24.4, 31.0, 36.3):
        t = np.arange(int(0.12 * SR)) / SR
        f = rng.uniform(430, 620)
        b.lay(np.exp(-t / 0.022) * np.sin(2 * math.pi * f * t * (1 + 1.3 * t)) * g.struck(t, 0.002), at, 0.10)
    return b.heard(0.2)


def fire(rng):
    # The glow behind whoever is there, and it burns as they do: embers, close, and the
    # small breath of a stove.
    secs = 22.0
    b = Bed(secs)
    b.x += around(rng, secs, 70, 260) * 0.09 * (0.5 + 0.5 * slow(rng, secs, 9))
    busy = slow(rng, 20.0, 6)
    pops = g.embers(rng, 20.0, lambda t: 2.0 + 9.0 * busy[np.minimum((t * SR).astype(int), len(busy) - 1)] ** 2, 3600, SR)
    b.lay(np.tanh(pops * 1.6) * 0.5, 1.0, 0.55)
    return b.heard(0.2)


#: The average loudness each is brought to. The balance between them is `gain_db`.
LOUD = -29.0
#: How much is spent on each: the noises need more to sound like nothing.
QUALITY = {"rain": 0, "fire": 0}
LOOPS = (parlour, the_evening, the_table, the_table_warm, the_mayor, after, rain, fire)


def write(name, x):
    x = x - np.mean(x)
    x = x * 10 ** ((LOUD - 10 * math.log10(np.mean(g.weighed(x, SR) ** 2))) / 20)
    top = np.max(np.abs(x))
    if top > 0.6:
        x = x * 0.6 / top
    raw = np.round(x * 32767).astype("<i2").tobytes()
    out = OUT / (name + ".ogg")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-", "-map_metadata", "-1",
                    "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", str(QUALITY.get(name, 1)), str(out)],
                   input=raw, check=True)
    print("%-18s %5.1fs %6.0f kB  peak %5.1f" % (name, len(x) / SR, out.stat().st_size / 1024, 20 * math.log10(np.max(np.abs(x)))))


def main(only):
    for made in LOOPS:
        if not only or made.__name__ in only:
            write(made.__name__, made(g.dice(made.__name__)))


if __name__ == "__main__":
    main(sys.argv[1:])
