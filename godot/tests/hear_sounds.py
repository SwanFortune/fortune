#!/usr/bin/env python3
"""Dev tool: what can be known about a sound without hearing it.

    python3 tests/hear_sounds.py [--sheet out.png] [name ...]     (godot/; numpy, ffmpeg, PIL)

One line for each file in assets/audio/, and with --sheet a picture of each: the wave
over its spectrogram, 0 to 8 kHz, the lines at 1, 2 and 4.

  peak    nothing may touch 0 dB; the one-shots stop at -3
  loud    the loudest tenth of a second, weighed as an ear does. Loops: the average
  game    `loud` with that entry's gain_db and the volume sliders as they ship
  start   when it first speaks, in ms. More than a few reads as a slow game
  centre  where its middle is, in Hz: under 1500 is warm, over 3000 is thin
  top     how much is above 5 kHz, in percent of what is heard: the shrill part
  phone   how much is lost on a speaker that has nothing below 350 Hz
  seam    loops: dB under its loudest where it comes round. Over -40, a browser clicks
"""
import json
import math
import pathlib
import subprocess
import sys

import numpy as np

from gen_sounds import OUT, SR, band, loudness, weighed

DATA = OUT.parent.parent / "data" / "base"
#: Settings.gd, as it ships: master, then the bus.
SLIDERS = {"sfx": 0.8 * 0.9, "ui": 0.8 * 0.7, "music": 0.8 * 0.55, "ambience": 0.8 * 0.5}


def read(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, "<f4").astype(float)


def db(v):
    return 20 * math.log10(max(1e-9, v))


def steady(x):
    return 10 * math.log10(max(1e-12, float(np.mean(weighed(x) ** 2))))


def entry_of(stem):
    """The registry line a file answers to, and which slider it is under."""
    sounds = json.loads((DATA / "sounds.json").read_text())["sounds"]
    music = json.loads((DATA / "music.json").read_text())["music"]
    base = stem.rsplit("_", 1)[0] if stem.rsplit("_", 1)[-1].isdigit() else stem
    if stem in music:
        return music[stem], music[stem]["kind"]
    return sounds.get(base, {}), "ui" if base.startswith("ui_") else "sfx"


def seam(x):
    """How loud it is within a hundredth of a second of coming round, under its loudest."""
    n = SR // 100
    return db(max(np.max(np.abs(x[:n])), np.max(np.abs(x[-n:])))) - db(np.max(np.abs(x)))


def facts(path):
    x = read(path)
    entry, bus = entry_of(path.stem)
    loop = bus in ("music", "ambience")
    loud = steady(x) if loop else loudness(x)
    w = np.abs(np.fft.rfft(weighed(x))) ** 2
    f = np.fft.rfftfreq(len(x), 1 / SR)
    heard = np.flatnonzero(np.abs(x) > 0.1 * np.max(np.abs(x)))
    small = band(x, 350, None, steep=4)
    return x, {
        "secs": len(x) / SR, "peak": db(np.max(np.abs(x))), "loud": loud,
        "game": loud + float(entry.get("gain_db", 0)) + db(SLIDERS[bus]),
        "start": 1000.0 * heard[0] / SR, "centre": float(np.sum(f * w) / np.sum(w)),
        "top": 100 * float(np.sum(w[f > 5000]) / np.sum(w)),
        "phone": loud - (steady(small) if loop else loudness(small)),
        "seam": seam(x) if loop else 0.0,
    }


HEAT = np.array([(18, 11, 20), (70, 28, 60), (160, 52, 48), (220, 134, 54), (255, 220, 146), (255, 250, 235)], float)


def picture(x, name, wide=300, tall=150):
    from PIL import Image, ImageDraw
    n = 1024 if len(x) < 5 * SR else 4096
    starts = np.linspace(0, max(1, len(x) - 1), wide).astype(int)
    padded = np.concatenate([np.zeros(n // 2), x, np.zeros(n)])
    frames = np.stack([padded[s:s + n] * np.hanning(n) for s in starts])
    mag = 20 * np.log10(np.abs(np.fft.rfft(frames, axis=1)) + 1e-6)
    f = np.fft.rfftfreq(n, 1 / SR)
    rows = np.linspace(8000, 30, tall)
    img = np.stack([mag[:, np.argmin(np.abs(f - r))] for r in rows])
    img = np.clip((img - img.max() + 66) / 66, 0, 1) * (len(HEAT) - 1)
    lo = np.minimum(img.astype(int), len(HEAT) - 2)
    rgb = HEAT[lo] + (HEAT[lo + 1] - HEAT[lo]) * (img - lo)[..., None]
    out = Image.new("RGB", (wide, tall + 46), (18, 11, 20))
    out.paste(Image.fromarray(rgb.astype(np.uint8)), (0, 46))
    d = ImageDraw.Draw(out)
    d.text((3, 1), "%s  %.2fs" % (name, len(x) / SR), fill=(255, 220, 146))
    top = max(1e-9, np.max(np.abs(x)))
    for i, part in enumerate(np.array_split(x, wide)):
        d.line([(i, 30 - 14 * part.max() / top), (i, 30 - 14 * part.min() / top)], fill=(200, 180, 150))
    for hz in (1000, 2000, 4000):
        y = 46 + int((8000 - hz) / 7970 * tall)
        d.line([(0, y), (6, y)], fill=(255, 255, 255))
    return out


def main(args):
    sheet = None
    if "--sheet" in args:
        i = args.index("--sheet")
        sheet = args[i + 1]
        args = args[:i] + args[i + 2:]
    files = sorted(p for p in OUT.iterdir() if p.suffix in (".wav", ".ogg") and (not args or any(p.stem == a or p.stem.startswith(a + "_") for a in args)))
    keys = ["secs", "peak", "loud", "game", "start", "centre", "top", "phone", "seam"]
    print("%-20s" % "" + "".join("%8s" % k for k in keys))
    pics = []
    for p in files:
        x, said = facts(p)
        print("%-20s" % p.stem + "".join("%8.2f" % said[k] if k in ("secs", "seam") else "%8.1f" % said[k] for k in keys))
        if sheet:
            pics.append(picture(x, p.stem))
    if sheet:
        from PIL import Image
        across = 5
        w, h = pics[0].size
        out = Image.new("RGB", ((w + 6) * across, (h + 6) * math.ceil(len(pics) / across)), (0, 0, 0))
        for i, im in enumerate(pics):
            out.paste(im, ((i % across) * (w + 6), (i // across) * (h + 6)))
        out.save(sheet)


if __name__ == "__main__":
    main(sys.argv[1:])
