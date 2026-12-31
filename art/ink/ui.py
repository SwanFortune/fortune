"""The interface's own drawings: a card's paper and its back, the seal a price is pressed
into, the token of an energy, and the signs of the elements as they stand on a card.

    python ui.py [name ...]

Panels, buttons, rules and bars are flats, and are drawn by the game (scenes/UIKit.gd):
a picture of a rectangle would only be a heavier rectangle.
"""
import math, sys
from ink import *

GILT, GILT_D = AIR, "#a8642c"


def ring(cx, cy, r, n, amp, turn=0.0):
    """A disc with `n` soft bites out of its edge: wax that ran a little."""
    p = []
    for i in range(n * 8):
        a = 2 * math.pi * i / (n * 8) + turn
        k = r + amp * math.cos(n * a) + amp * .5 * math.sin(3 * a + 1)
        p.append("%.1f %.1f" % (cx + k * math.cos(a), cy + k * math.sin(a)))
    return "M" + " L".join(p) + "Z"


def disc(cx, cy, r): return "M%s %s a%s %s 0 1 0 %s 0 a%s %s 0 1 0 -%s 0 Z" % (cx - r, cy, r, r, 2 * r, r, r, 2 * r)
def spikes(cx, cy, r0, r1, n, turn=0.0): return "M" + " L".join("%.1f %.1f" % (cx + (r1 if i % 2 == 0 else r0) * math.cos(math.pi * i / n + turn), cy + (r1 if i % 2 == 0 else r0) * math.sin(math.pi * i / n + turn)) for i in range(2 * n)) + "Z"


# ---- wax. In the lamp on the left, dark on the right, one lick of light.
def seal(mark=""):
    d = ring(64, 64, 52, 9, 2.6, .3)
    return [shape(d, FIRE, 6), inside(d, flat("M84 0 C98 40 96 92 62 128 L140 140 L140 0 Z", FIRE_D), hatch("M72 0 C86 40 82 92 48 128 L66 128 C98 92 100 40 86 0 Z", 38, 7, 2.6)),
            line("M26 52 C30 38 38 30 50 26", 5, "#ef8a68"), line(disc(64, 64, 37), 3, INK, 'opacity=".55"') if mark else "", mark]


def token():
    """An energy still to be spent: the same wax, with a small sun in it."""
    return seal(shape(spikes(64, 64, 15, 31, 8, math.pi / 8), GLOW, 4) + shape(disc(64, 64, 11), GILT, 3.4))


def spent():
    """And one that has been: the place it lay in."""
    d = ring(64, 64, 50, 9, 2.6, .3)
    return [flat(d, INK, 'opacity=".55"'), line(d, 4, "#8a5a58"), line(spikes(64, 64, 13, 27, 8, math.pi / 8), 3, "#8a5a58")]


# ---- paper. Drawn on the card's own 124 by 172, and squeezed into the size it ships at.
def paper():
    d = "M2.6 2.4 L40 1.9 L84 2.7 L121.6 2.2 L121.9 60 L121.2 118 L121.8 169.7 L78 170.2 L36 169.5 L2.4 170 L2.9 112 L2.2 54 Z"
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="366" height="552" viewBox="0 0 124 172" preserveAspectRatio="none"><defs>'
            '<filter id="g"><feTurbulence type="fractalNoise" baseFrequency=".55" numOctaves="3" seed="8"/><feColorMatrix values="0 0 0 0 .45  0 0 0 0 .30  0 0 0 0 .18  0 0 0 .5 -.24"/></filter></defs>'
            + shape(d, PAPER, 3.4) + inside(d, '<rect width="124" height="172" filter="url(#g)" opacity=".5"/>', flat("M121 2 L124 172 L2 172 L2 168.4 L118.6 168 Z", "#cdb588")) + line(d, 3.4) + '</svg>')


# ---- the signs, each in its flat with an ink edge: read at 14 pixels.
WAVES = "M10 24 C20 11 28 34 39 23 C45 17 50 18 54 22", "M10 43 C20 30 28 53 39 42 C45 36 50 37 54 41"
SIGNS = {
    "fire": (FIRE, "M32 58 C10 54 8 34 20 20 C20 30 26 32 28 28 C32 20 30 12 26 4 C42 10 46 20 45 27 C48 25 49 22 49 19 C60 34 56 55 32 58 Z", flat("M33 53 C23 51 23 42 30 34 C32 40 42 40 41 46 C40 51 37 53 33 53 Z", GLOW)),
    "water": (WATER, "M32 4 C44 24 53 32 52 43 C50 55 42 60 32 60 C22 60 14 55 12 43 C11 32 20 24 32 4 Z", line("M21 42 C21 48 25 52 30 53", 4.5, "#a8cdea")),
    "earth": (EARTH, "M32 5 L57 18 L57 46 L32 59 L7 46 L7 18 Z", flat("M32 5 L57 18 L32 31 L7 18 Z", "#a9c07a") + flat("M32 31 L57 18 L57 46 L32 59 Z", EARTH_D) + line("M7 18 L32 31 L57 18 M32 31 L32 59 M32 5 L57 18 L57 46 L32 59 L7 46 L7 18 Z", 4.6)),
    "air": (AIR, "", "".join(line(p, 13) for p in WAVES) + "".join(line(p, 5.6, AIR) for p in WAVES)),
    "shifting": ("#8a6fc0", disc(32, 32, 26), flat("M32 6 A26 26 0 0 1 32 58 A13 13 0 0 0 32 32 A13 13 0 0 1 32 6 Z", "#3c2a68") + line(disc(32, 32, 26), 4.6)),
    "every": (GILT, spikes(32, 32, 14, 29, 8, math.pi / 8), shape(disc(32, 32, 8), PAPER, 3.6)),
}


def sign(k):
    col, d, more = SIGNS[k]
    # an empty square under it: the hand's tremble is worked out over what is filled, and it
    # cut the air's two lines flat at the top and the bottom
    return [flat("M0 0H64V64H0Z", "none"), shape(d, col, 4.6) if d else "", more]


# ---- the back of every card: the moon in her halo, the herbs under her.
def back():
    W, H = 488, 736; cx, cy = 244, 318; o = []
    card = "M10 10 H478 V726 H10 Z"; inner = "M36 36 H452 V700 H36 Z"
    o += [shape(card, PAPER, 10), shape(inner, NIGHT, 7)]
    glow_ = [rays(cx, cy, 330, 12, 44, PLUM), rays(cx, cy, 262, 12, 40, WINE), rays(cx, cy, 200, 12, 36, RUST), rays(cx, cy, 152, 11, 32, AMBER)]
    halo = [shape(disc(cx, cy, 118), GLOW, 6), line(disc(cx, cy, 128), 2.4)] + [line("M%.1f %.1f L%.1f %.1f" % (cx + 134 * math.cos(t), cy + 134 * math.sin(t), cx + (150 if i % 2 else 164) * math.cos(t), cy + (150 if i % 2 else 164) * math.sin(t)), 3.4) for i in range(40) for t in [2 * math.pi * i / 40]]
    # the moon: a crescent with a sleeping face in profile
    moon = "M%d %d C%d %d %d %d %d %d C%d %d %d %d %d %d" % (cx + 34, cy - 92, cx - 70, cy - 104, cx - 112, cy + 8, cx - 60, cy + 66, cx - 24, cy + 104, cx + 48, cy + 98, cx + 74, cy + 52)
    moon += " C%d %d %d %d %d %d" % (cx + 44, cy + 66, cx + 18, cy + 62, cx + 6, cy + 48) + " L%d %d L%d %d L%d %d L%d %d L%d %d" % (cx + 16, cy + 38, cx + 6, cy + 30, cx + 14, cy + 22, cx + 32, cy + 12, cx + 6, cy - 14) + " C%d %d %d %d %d %d Z" % (cx - 2, cy - 48, cx + 10, cy - 76, cx + 34, cy - 92)
    face = [shape(moon, PAPER, 6.5), inside(moon, flat("M%d %d C%d %d %d %d %d %d L%d %d L%d %d Z" % (cx - 14, cy - 110, cx - 96, cy - 40, cx - 90, cy + 70, cx + 90, cy + 92, cx - 100, cy + 130, cx - 150, cy - 110), DUSK), hatch("M%d %d C%d %d %d %d %d %d L%d %d C%d %d %d %d %d %d Z" % (cx + 6, cy - 110, cx - 76, cy - 40, cx - 66, cy + 60, cx + 84, cy + 74, cx + 84, cy + 94, cx - 88, cy + 78, cx - 94, cy - 40, cx - 18, cy - 110), 38, 7, 2.6)), line(moon, 6.5),
            line("M%d %d q-12 10 -26 2" % (cx - 2, cy - 14), 4.4), line("M%d %d q-14 -8 -28 0" % (cx - 2, cy - 32), 4.4), line("M%d %d q-8 3 -14 -1" % (cx + 5, cy + 31), 3.6)]
    herbs = []
    for x, h, z, lean in ((244, 190, 1.35, 0), (150, 150, 1.1, -14), (338, 150, 1.1, 14), (82, 104, .9, -24), (406, 104, .9, 24)):
        s = line("M0 0 C%.0f %.0f %.0f %.0f %.0f %.0f" % (lean * .2, -h * .4, lean * .6, -h * .7, lean, -h), 5 * z)
        k = 0
        for t in range(26, int(h) - 6, int(21 * z)):
            u = lean * (t / h) ** 1.4
            for q in (-1, 1): s += shape("M%.0f %d q%.0f -18 %.0f -8 q%.0f 17 %.0f 8 Z" % (u, -t, q * 15 * z, q * 34 * z, -q * 16 * z, -q * 34 * z), EARTH_D if q > 0 else EARTH, 3)
        s += shape("M%.0f %.0f c-10 -8 -8 -22 0 -30 c8 8 10 22 0 30 Z" % (lean, -h + 4), GILT, 3)
        herbs.append(at(x, 704, s))
    o.append(inside(inner, *glow_, *halo, *face, flat("M36 640 C120 610 368 610 452 640 V700 H36 Z", INK), *herbs))
    o += [star(x, y, s) for x, y, s in ((112, 104, 1.3), (376, 104, 1.3), (78, 206, .9), (410, 206, .9), (70, 470, 1.1), (418, 470, 1.1), (244, 74, 1.2))]
    o += [line(inner, 7), line("M50 50 H438 V686 H50 Z", 2.6, GILT)]
    # a leaf of gilt in each corner
    for x, y, r in ((50, 50, 0), (438, 50, 90), (438, 686, 180), (50, 686, 270)): o.append(at(x, y, shape("M0 0 H46 C40 18 18 40 0 46 Z", GILT, 3.4), line("M8 8 L24 24", 3), r=r))
    return o


JOBS = {"card-back": lambda: (back(), 488, 736, True, 2.2), "paper": lambda: (paper(), 366, 552, True), "seal": lambda: (seal(), 128, 128, True, 1.6),
        "energy": lambda: (token(), 128, 128, True, 1.6), "energy-spent": lambda: (spent(), 128, 128, True, 1.6)}
JOBS.update({"sign-" + k: (lambda k=k: (sign(k), 64, 64, True, .8)) for k in SIGNS})

if __name__ == "__main__":
    save([("ui/" + n,) + JOBS[n]() for n in (sys.argv[1:] or JOBS)], quality=88)
