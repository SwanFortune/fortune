"""What the moving pictures need and the still ones do not show.

    python alive.py            both
    python alive.py cracks     where the break runs in each face, for the light that
                               runs down it (data/base/cracks.json)
    python alive.py bits       what flies: chips, stars, petals, ash, coins and a
                               curl of steam, cut from paper (assets/particles/)

Run `cracks` after folk.py has moved somebody's break: it asks folk.py where it is
rather than keeping a copy.

The bits are strips of four frames, each a different cut of the same thing, on 64 pixel
squares. They are white with an ink edge, because the game tints them."""
import os, sys
from ink import *

BITS = os.path.join(HERE, "../../godot/assets/particles")
SIDE = 64
WHITE = "#ffffff"


# ---- the break ------------------------------------------------------------------
def cracks():
    import folk
    out = {}; seen = []; cut = folk.split
    # The first split() of a crack is given the line it wanders along.
    def split(P, *a, **k): seen.append([tuple(p[:2]) for p in P]); return cut(P, *a, **k)
    folk.split = split
    for slug, who in folk.WHO.items():
        seen.clear(); who().head(0.0, False)
        # Its drawing is 600 wide with x = 0 in the middle; the game wants 0..1.
        if seen: out[slug] = [[round((x + 300) / 600, 4), round(y / 600, 4)] for x, y in max(seen, key=len)]
    folk.split = cut
    p = os.path.join(HERE, "../../godot/data/base/cracks.json"); json.dump(out, open(p, "w"), separators=(",", ":"), sort_keys=True); print("wrote cracks", len(out))


# ---- the bits -------------------------------------------------------------------
def pts(P): return "M" + "L".join("%.1f %.1f" % p for p in P) + "Z"
def spike(n, far, near, turn=0.0, squash=1.0):
    return pts([((far if i % 2 == 0 else near) * math.cos(math.pi * i / n + turn) * squash, (far if i % 2 == 0 else near) * math.sin(math.pi * i / n + turn)) for i in range(2 * n)])


def chip(i):
    r = random.Random(40 + i); n = 4 + i % 2
    return shape(pts([((17 + r.uniform(-5, 6)) * math.cos(2 * math.pi * k / n + .5), (13 + r.uniform(-4, 5)) * math.sin(2 * math.pi * k / n + .5)) for k in range(n)]), WHITE, 3.4) + line("M-8 %d L9 %d" % (3 - i, -2 + i), 1.8)
def star_(i): return shape(spike((4, 6, 4, 8)[i], (26, 24, 19, 23)[i], (6, 10, 5, 13)[i], math.pi / 2), WHITE, 3)
def shard(i):
    n, w = ((25, 9), (20, 12), (27, 6), (16, 9))[i]; return shape(pts([(-n, -w * .35), (n * .2, -w), (n, w * .1), (-n * .1, w * .55)]), WHITE, 3) + line("M%.1f 0 L%.1f %.1f" % (-n * .55, n * .5, -w * .2), 1.8)
def petal(i):
    n, w, b = ((24, 13, 3), (22, 10, -5), (25, 8, 6), (17, 12, 0))[i]
    return shape("M%d %d C%.1f %.1f %.1f %.1f %d %d C%.1f %.1f %.1f %.1f %d %dZ" % (-n, b, -n * .3, -w * 1.5 + b, n * .7, -w - b, n, -b, n * .5, w * 1.1 - b, -n * .4, w + b, -n, b), WHITE, 3) + line("M%d %d Q0 %d %d %d" % (-n + 5, b, -b, n * .45, -b * .6), 2)
def ash(i):
    n = (17, 21, 13, 19)[i]; r = random.Random(9 + i); k = 6
    return shape(pts([(n * r.uniform(.45, 1.1) * math.cos(2 * math.pi * j / k), n * r.uniform(.35, .8) * math.sin(2 * math.pi * j / k)) for j in range(k)]), WHITE, 3)
def coin(i):
    q = (1.0, .72, .34, .72)[i]; return shape(ell(0, 0, 21 * q, 21), WHITE, 3.4) + (line(ell(0, 0, 14 * q, 14), 2) if q > .5 else "") + (flat(spike(4, 8, 3, math.pi / 2, q), INK) if q > .5 else "")
def curl(i):
    a, b = ((8, 0), (-9, 3), (6, -3), (-6, 0))[i]
    d = "M%d 23 C%d 12 %d 7 %d -2 C%d -10 %d -13 %d -22" % (b, -a, a * 2, a, 0, -a * 2, -a); return line(d, 9.5) + line(d, 5, WHITE)


def bits():
    jobs = []
    for name, f in {"chip": chip, "star": star_, "shard": shard, "petal": petal, "ash": ash, "coin": coin, "curl": curl}.items():
        jobs.append((name, [at(SIDE * (i + .5), SIDE * .5, f(i)) for i in range(4)], SIDE * 4, SIDE, True, 1.6))
    save(jobs, 1, 90, BITS)


if __name__ == "__main__":
    want = sys.argv[1:] or ["cracks", "bits"]
    if "cracks" in want: cracks()
    if "bits" in want: bits()
