"""The parlour, drawn: the table, the hall with the door in it, the wall behind the
menus, everything that comes and goes on the cloth, and the Minitel face on.

    python room.py [table door wall sprites minitel ...] [--to <directory>]

Writes assets/art/room/*, assets/art/prop/* and assets/art/room/layout.json. The
layout is written from the same numbers the drawing uses, so a hand goes to the door
that is on the screen, and moving the door here moves it there.

THE FRAME IS SMALLER THAN THE PICTURE. The game's own 16:9 frame is the 1280 by 720 at
the bottom middle; a wide window shows more at the sides and a tall one more above
(Table.OVER). Everything below is in units of that frame, so x runs from -224 to 1504
and y from -240 to 720.

THE GREAT GLOW IS NOT IN THESE PICTURES. It is cut by the shader
(assets/art/room/room.gdshader), because it is alive: these are what stands in front of
it, with holes where the night shows. Each view comes in passes, and the game adds the
second and third over the first, each at its own strength:

    <view>_lamp   what the lamp shows; clear where the night and the glow are
    <view>_cold   the stars, and what comes in round the door; flares at a knock
    table_glow    what is alive: the Minitel's screen, sap and caps"""
import json, sys
from ink import *
from ink import _id

X0, Y0, PW, PH, SCALE = -224, -240, 1728, 960, 1.5
VIEW = "%d %d %d %d" % (X0, Y0, PW, PH)
CLOTH, CLOTH_LIT, CLOTH_D, BAND = "#5f1c2e", "#7a2734", "#481527", "#2a1430"
OCHRE, OCHRE_D, BRICK = "#e0a23a", "#a8642c", "#a8442f"
BARK, BARK_LIT, BARK_D, BONE = "#2c4a3c", "#47705a", "#182a27", "#b8c49a"     # the Minitel, in the light and out of it, and its keys
L = {}
R = random.Random(5)


# ── the hand's own tools ─────────────────────────────────────────────────
def curve(p, closed=False):
    """A smooth line through every point."""
    n = len(p); q = (lambda i: p[i % n]) if closed else (lambda i: p[max(0, min(n - 1, i))]); d = "M%.1f %.1f" % p[0]
    for i in range(n if closed else n - 1):
        a, b, c, e = q(i - 1), q(i), q(i + 1), q(i + 2)
        d += " C%.1f %.1f %.1f %.1f %.1f %.1f" % (b[0] + (c[0] - a[0]) / 6, b[1] + (c[1] - a[1]) / 6, c[0] - (e[0] - b[0]) / 6, c[1] - (e[1] - b[1]) / 6, c[0], c[1])
    return d + ("Z" if closed else "")


def walk(p, step=5.0):
    """Points every `step` or so along the smooth line through `p`, each with which way is left of it."""
    o = []; n = len(p); q = lambda i: p[max(0, min(n - 1, i))]
    for i in range(n - 1):
        a, b, c, e = q(i - 1), q(i), q(i + 1), q(i + 2); k = max(2, int(math.dist(b, c) / step))
        for j in range(k):
            t = j / k; o.append(tuple(.5 * (2 * b[m] + (c[m] - a[m]) * t + (2 * a[m] - 5 * b[m] + 4 * c[m] - e[m]) * t * t + (3 * b[m] - a[m] - 3 * c[m] + e[m]) * t ** 3) for m in (0, 1)))
    o.append(p[-1]); out = []
    for i, (x, y) in enumerate(o):
        a, b = o[max(0, i - 1)], o[min(len(o) - 1, i + 1)]; d = math.dist(a, b) or 1; out.append((x, y, (b[1] - a[1]) / d, -(b[0] - a[0]) / d))
    return out


def poly(p): return "M" + " L".join("%.1f %.1f" % (a[0], a[1]) for a in p) + "Z"
def swell(w0, w1, t, belly=0.0): return w0 + (w1 - w0) * t + belly * math.sin(math.pi * t)


def ribbon(p, w0, w1, belly=0.0):
    """The outline of a stroke that thins as it goes: a brush, not a pipe."""
    s = walk(p); n = len(s) - 1; w = [swell(w0, w1, i / n, belly) / 2 for i in range(n + 1)]
    return poly([(x + a * k, y + b * k) for (x, y, a, b), k in zip(s, w)] + [(x - a * k, y - b * k) for (x, y, a, b), k in reversed(list(zip(s, w)))])


def brush(p, w0, w1=0.4, col=INK, belly=0.0): return flat(ribbon(p, w0, w1, belly), col)


def limb(p, w0, w1, fill, lit=None, dark=None, line_w=3.4, side=1, gap=6.5, belly=0.0, cut=.62):
    """A root or a branch: outline, flat, a lit edge, and cuts across it from the dark side."""
    s = walk(p, 4); n = len(s) - 1; W = [swell(w0, w1, i / n, belly) / 2 for i in range(n + 1)]; d = ribbon(p, w0, w1, belly)
    o = [flat(ribbon(p, w0 + 2 * line_w, w1 + 1.6 * line_w, belly), INK), flat(d, fill)]
    if lit: o.append(flat(poly([(x - side * a * k * .92, y - side * b * k * .92) for (x, y, a, b), k in zip(s, W)] + [(x - side * a * k * .30, y - side * b * k * .30) for (x, y, a, b), k in reversed(list(zip(s, W)))]), lit))
    acc = 0
    for i in range(1, n):
        acc += math.dist(s[i][:2], s[i - 1][:2])
        if acc < gap or W[i] < 2.2: continue
        acc = 0; x, y, a, b = s[i]; k = W[i] * side; f = cut * (.75 + .5 * R.random()); tx, ty = -b, a
        o.append(flat("M%.1f %.1f L%.1f %.1f L%.1f %.1fZ" % (x + a * k - tx * 1.1, y + b * k - ty * 1.1, x + a * k + tx * 1.1, y + b * k + ty * 1.1, x + a * k * (1 - 2 * f) + tx * 4 * f, y + b * k * (1 - 2 * f) + ty * 4 * f), dark or INK))
    return "".join(o)


def cuts(clip, edge, way, reach, gap=6.0, w=2.6, col=INK, wild=.35):
    """Wedges cut in from an edge, each running out to a point: shade as a gouge makes it."""
    s = walk(edge, gap); return inside(clip, *[flat("M%.1f %.1f L%.1f %.1f L%.1f %.1fZ" % (x - nx_ * w / 2, y - ny_ * w / 2, x + nx_ * w / 2, y + ny_ * w / 2, x + way[0] * r, y + way[1] * r), col)
        for (x, y, a, b) in s for nx_, ny_ in [(-b, a)] for r in [reach * (1 - wild + 2 * wild * R.random())]])


def ell(x, y, rx, ry=None): ry = ry or rx; return "M%.1f %.1f A%.1f %.1f 0 1 0 %.1f %.1f A%.1f %.1f 0 1 0 %.1f %.1fZ" % (x - rx, y, rx, ry, x + rx, y, rx, ry, x - rx, y)
def box(x, y, w, h): return "M%.1f %.1fh%.1fv%.1fh%.1fZ" % (x, y, w, h, -w)
def moon(x, y, r, fill, w=2.6, turn=0, fat=1.3): return '<g transform="translate(%s %s) rotate(%s)">%s</g>' % (x, y, turn, shape("M0 %.1f A%.1f %.1f 0 0 1 0 %.1f A%.1f %.1f 0 0 0 0 %.1fZ" % (-r, r, r, r, r * fat, r * fat, -r), fill, w))


# ── what hangs from the beam ─────────────────────────────────────────────
def leaf(x, y, a, n, w, fill, vein=None, lw=0):
    """One leaf from (x, y), pointing `a` degrees, `n` long and `w` wide."""
    d = "M0 0 C%.1f %.1f %.1f %.1f %.1f 0 C%.1f %.1f %.1f %.1f 0 0Z" % (n * .25, -w * .75, n * .72, -w * .62, n, n * .72, w * .5, n * .25, w * .62)
    return '<g transform="translate(%.1f %.1f) rotate(%.1f)">%s%s</g>' % (x, y, a, shape(d, fill, lw, INK) if lw else flat(d, fill), line("M%.1f 0 H%.1f" % (n * .12, n * .82), 1.1, vein) if vein else "")


def herb(x, y1, kind, c, vein=None, s=1.0, y0=-240, lean=0):
    """A bunch hung head down by its string, its tip at y1."""
    n = {"laurel": 210, "fern": 190, "poppy": 200, "lavender": 190, "mistletoe": 120, "honesty": 200}[kind] * s; top = y1 - n
    o = [line("M%s %s V%.1f" % (x, y0, top + 6), 1.7, c)]; g = []; r = random.Random(int(x * 7 + y1))
    if kind == "laurel":
        g.append(brush([(0, 0), (4, n * .4), (-3, n * .97)], 4.2 * s, 1.2, c)); k = 0; t = 18 * s
        while t < n - 14:
            f = 1 - .45 * (t / n)
            for z in (0, 1): g.append(leaf(0, t + z * 7, (24 if not z else 156) + r.uniform(-7, 7), 38 * s * f, 15 * s * f, c, vein))
            t += 17.5 * s
        g.append(leaf(0, n - 20 * s, 88, 26 * s, 11 * s, c, vein))
    elif kind == "fern":
        for a0, ln in ((-13, .92), (2, 1.0), (15, .84)):
            q = [(0, 0), (a0 * 1.1 * s, n * ln * .5), (a0 * 2.6 * s, n * ln)]; w = walk(q, 9 * s); g.append(brush(q, 3 * s, 1, c))
            for i, (px, py, _a, _b) in enumerate(w[2:-1]):
                f = math.sin(math.pi * min(1, (i + 3) / (len(w) + 1))) ** .7
                for z in (-1, 1): g.append(leaf(px, py, 90 - z * 58 + a0 * .5, 17 * s * f, 6.5 * s, c))
    elif kind == "poppy":
        for a0, ln in ((-30, .80), (-9, 1.0), (13, .86), (32, .66)):
            hx, hy = a0 * s, n * ln - 14 * s; g.append(brush([(0, 0), (a0 * .25 * s, n * ln * .5), (hx, hy - 12 * s)], 2.8 * s, 1.8, c))
            g.append(flat("M%.1f %.1f c%.1f %.1f %.1f %.1f 0 %.1f c%.1f %.1f %.1f %.1f 0 %.1fZ" % (hx, hy - 15 * s, 14 * s, 3 * s, 13 * s, 24 * s, 27 * s, -13 * s, -3 * s, -14 * s, -24 * s, -27 * s), c))
            g.append(flat("M%.1f %.1f l%.1f %.1f h%.1f l%.1f %.1f z" % (hx - 5 * s, hy + 10 * s, -4 * s, 9 * s, 18 * s, -4 * s, -9 * s), c))
            if vein: g.append(line("M%.1f %.1f q%.1f %.1f 0 %.1f M%.1f %.1f q%.1f %.1f 0 %.1f" % (hx - 2 * s, hy - 11 * s, -7 * s, 9 * s, 18 * s, hx + 3 * s, hy - 10 * s, 6 * s, 9 * s, 17 * s), 1.1, vein))
    elif kind == "lavender":
        for a0, ln in ((-34, .80), (-20, .95), (-6, .88), (8, 1.0), (21, .90), (34, .76)):
            q = [(0, 0), (a0 * .35 * s, n * ln * .5), (a0 * s, n * ln)]; w = walk(q, 7.5 * s); g.append(brush(q, 2.0 * s, 1.2, c))
            for i, (px, py, _a, _b) in enumerate(w[-9:]):
                for z in (-1, 1): g.append(flat(ell(px + z * 3.6 * s, py, 4.3 * s * (1.1 - i * .06), 3.4 * s), c))
        g.append(flat(box(-7 * s, 26 * s, 14 * s, 6 * s), vein or c))
    elif kind == "honesty":
        g.append(brush([(0, 0), (-3, n * .5), (3, n)], 3 * s, 1.2, c))
        for i in range(7):
            t = (.22 + i * .12) * n; z = -1 if i % 2 else 1; q = [(0, t), (z * 13 * s, t + 9 * s), (z * 23 * s, t + 21 * s)]; g.append(brush(q, 1.8, 1.2, c)); rr = (17 - i * 1.0) * s
            g.append(flat(ell(z * 25 * s, t + 32 * s, rr * .82, rr), c)); g.append(line(ell(z * 25 * s, t + 32 * s, rr * .58, rr * .72), 1.0, vein or c)) if vein else None
    else:
        for a in range(-80, 100, 23):
            q = [(0, 0), (math.sin(math.radians(a)) * 34 * s, 24 * s + 30 * s * math.cos(math.radians(a))), (math.sin(math.radians(a)) * 58 * s, 40 * s + 62 * s * math.cos(math.radians(a)))]
            g.append(brush(q, 2.6, 1.6, c)); ex, ey = q[-1]
            for z in (-28, 28): g.append(leaf(ex, ey, 90 - a + z, 27 * s, 9 * s, c, vein))
            if vein: g.append(dot("%.1f" % ex, "%.1f" % ey, 3.6 * s, "#8a5a50"))
    g.insert(0, line("M-6 2 q6 5 12 0 M-6 6 q6 5 12 0", 1.6, vein or c))
    o.append('<g transform="translate(%s %.1f) rotate(%s)">%s</g>' % (x, top, lean, "".join(z for z in g if z))); return "".join(o)


def beam():
    """Only a tall window sees it."""
    d = box(-240, -246, 1760, 40); return shape(d, "#2c1420", 4) + hatch(d, 4, 7, 1.4, INK, .8) + line("M-240 -212 H1520", 1.6, "#5a2a2c")


# ── the door, once small and once great ──────────────────────────────────
def scroll(x, y, s, flip=1):
    """The iron on an old door: a strap that ends in two curls."""
    return '<g transform="translate(%s %s) scale(%s %s)">%s</g>' % (x, y, s * flip, s, brush([(0, 0), (40, 0), (82, 0)], 11, 7) + brush([(66, 0), (92, -4), (104, -18), (94, -30), (82, -24), (86, -15)], 7, 3) + brush([(66, 0), (92, 4), (104, 18), (94, 30), (82, 24), (86, 15)], 7, 3) + brush([(24, 0), (34, -12), (46, -15)], 5, 1) + brush([(24, 0), (34, 12), (46, 15)], 5, 1) + flat("M78 -5 L100 0 L78 5Z", INK) + dot(8, 0, 2.2, OCHRE_D) + dot(34, 0, 2.2, OCHRE_D) + dot(60, 0, 2.0, OCHRE_D))


def arch(x, y, w, h, r=None):
    """A round-headed opening: its foot at y + h."""
    r = r or w / 2; return "M%.1f %.1f V%.1f A%.1f %.1f 0 0 1 %.1f %.1f V%.1fZ" % (x, y + h, y + r, w / 2, r, x + w, y + r, y + h)


# ── the table ────────────────────────────────────────────────────────────
EDGE = 317
DOOR = (866, 66, 104, EDGE + 30 - 66)
WHEEL = (640, 528, 336, 116)
CANDLE = (408, 356)
MACHINE = (1062, 196, 184, 184)        # what a hand goes to: the case and its keys
GLASS = (1062 + 184 * .14, 196 + 184 * .12, 184 * .72, 184 * .60)
DECK = (926, 402)
CUP = (846, 343)
SPOTS = {"their_side": (548, 343), "middle": (668, 436), "beside": (838, 440), "left": (512, 398), "front": (418, 440), "lamp": (408, 230), "deck": DECK}
HOOK = (1016, 92)

SIGNS = [   # the twelve, each in a box from -10 to 10, engraved
    "M0 10 V-3 C0 -12 -10 -11 -9 -4 C-8 0 -4 -1 -5 -4 M0 -3 C0 -12 10 -11 9 -4 C8 0 4 -1 5 -4", "M-8 -10 C-6 -4 6 -4 8 -10 M0 -4 A6.5 6.5 0 1 0 0.1 -4", "M-8 -10 C-4 -7 4 -7 8 -10 M-8 10 C-4 7 4 7 8 10 M-3.5 -8 V8 M3.5 -8 V8",
    "M9 -5 C2 -10 -8 -8 -9 -3 A3.5 3.5 0 1 0 -5 -6 M-9 5 C-2 10 8 8 9 3 A3.5 3.5 0 1 0 5 6", "M-6 4 A3.4 3.4 0 1 0 -3 1 C-9 -8 0 -12 4 -8 C9 -2 0 5 4 9 C6 11 9 9 9 7", "M-9 -8 C-6 -9 -6 -6 -6 -4 V7 M-6 -4 C-5 -9 -1 -9 -1 -4 V7 M-1 -4 C0 -9 4 -9 4 -4 V5 C4 9 7 10 9 10 M4 -3 C9 -7 11 0 2 8",
    "M-9 8 H9 M-9 3 H-3 C-8 -3 -5 -9 0 -9 C5 -9 8 -3 3 3 H9", "M-9 -8 C-6 -9 -6 -6 -6 -4 V7 M-6 -4 C-5 -9 -1 -9 -1 -4 V7 M-1 -4 C0 -9 4 -9 4 -4 V5 C4 9 7 9 9 6 M9 6 L9.500 10 M9 6 L5.500 7", "M-8 9 L8 -8 M1 -9 H9 V-1 M-6 -1 L3 7",
    "M-9 -8 L-4 6 L0 -7 C1 -9 4 -8 4 -4 V4 C4 9 0 10 -1 8 M4 4 A3.200 3.200 0 1 1 5 7", "M-9 -2 L-5 -6 L-2 -2 L2 -6 L5 -2 L9 -6 M-9 6 L-5 2 L-2 6 L2 2 L5 6 L9 2", "M-7 -9 C-1 -3 -1 3 -7 9 M7 -9 C1 -3 1 3 7 9 M-7 0 H7"]


def wheel(cx, cy, rx, ry, c, c2):
    """The zodiac, engraved in the cloth and lying flat on it."""
    k = ry / rx; o = []; e = lambda r, w, col: line(ell(cx, cy, r, r * k), w, col)
    o += [e(rx, 3.4, c), e(rx - 9, 1.4, c), e(rx * .755, 2.6, c), e(rx * .735, 1.2, c), e(rx * .37, 2.4, c)]
    pt = lambda r, a: (cx + r * math.cos(a), cy + r * k * math.sin(a))
    for i in range(12):
        a = math.pi * (i + .5) / 6; p, q = pt(rx * .755, a), pt(rx - 9, a); o.append(line("M%.1f %.1f L%.1f %.1f" % (*p, *q), 1.8, c))
        x, y = pt(rx * .865, a + math.pi / 12); o.append('<g transform="translate(%.1f %.1f) scale(1.75 %.2f)">%s</g>' % (x, y, 1.75 * k * 1.9, line(SIGNS[i], 2.0, c)))
    # the sun in the middle: long rays and short, the long ones split down the middle and one half cut dark
    for i in range(24):
        a = math.pi * i / 12; big = i % 2 == 0; tip = pt(rx * (.70 if big else .53), a); l, r, m = pt(rx * .385, a - .085), pt(rx * .385, a + .085), pt(rx * .385, a)
        o.append(line("M%.1f %.1f L%.1f %.1f L%.1f %.1f" % (*l, *tip, *r), 2.0, c))
        if big: o.append(flat("M%.1f %.1f L%.1f %.1f L%.1f %.1fZ" % (*m, *tip, *r), c2))
    for i in range(72): a = math.pi * i / 36; p, q = pt(rx - 9, a), pt(rx - (15 if i % 6 else 9), a); o.append(line("M%.1f %.1f L%.1f %.1f" % (*p, *q), 1.2, c))
    return "".join(o)


def cloth(y=EDGE):
    x0, x1, by = -240, 1520, 736; whole = box(x0, y, x1 - x0, by - y)
    o = [flat(whole, CLOTH), inside(whole, flat(ell(640, 500, 610, 214), CLOTH_LIT))]
    # the light runs out in cuts: a ring of them round the pool, and the corners crossed
    e = [(640 + 610 * math.cos(t / 40 * math.pi), 500 + 214 * math.sin(t / 40 * math.pi)) for t in range(81)]
    n = walk(e, 7.5); o.append(inside(whole, *[flat("M%.1f %.1f L%.1f %.1f L%.1f %.1fZ" % (px + (px - 640) * .16, py - 2.0 + (py - 500) * .16, px + (px - 640) * .16, py + 2.0 + (py - 500) * .16, px - (px - 640) * q, py - (py - 500) * q), CLOTH_D) for px, py, _a, _b in n for q in [R.uniform(.02, .13)]]))
    i = _id(); o.append('<clipPath id="%s"><path clip-rule="evenodd" d="%s%s"/></clipPath><g clip-path="url(#%s)">%s</g>' % (i, whole, ell(640, 500, 706, 248), i, hatch(whole, 38, 6.4, 2.0, INK, .55)))
    i = _id(); o.append('<clipPath id="%s"><path clip-rule="evenodd" d="%s%s"/></clipPath><g clip-path="url(#%s)">%s</g>' % (i, whole, ell(640, 480, 850, 330), i, hatch(whole, -42, 6.4, 2.0, INK, .6)))
    # the band: triangles, and a row of dots between two gold lines
    b = box(x0, y, x1 - x0, 32); o += [shape(b, BAND, 4)]
    for k in range(-4, 40):
        x = k * 40 - 10; near = abs(x + 20 - 640) < 420; o.append(shape("M%d %d L%d %d L%d %dZ" % (x, y + 30, x + 20, y + 6, x + 40, y + 30), OCHRE if near else OCHRE_D, 2)); o.append(flat("M%d %d L%d %d L%d %dZ" % (x + 20, y + 7, x + 20, y + 29, x + 38, y + 29), OCHRE_D if near else "#6e3a28"))
        o.append(dot(x + 40, y + 11, 2.2, RUST if near else WINE))
    o += [line("M%d %d H%d" % (x0, y + 32, x1), 4.2), line("M%d %d H%d" % (x0, y + 37.5, x1), 1.8, OCHRE_D), line("M%d %d H%d" % (x0, y, x1), 5)]
    return "".join(o)


def candle(x, y):
    """Brass, wax, a wick. The flame is the game's (assets/art/room/flame.gdshader)."""
    t = y - 118; wax = "M%d %d C%d %d %d %d %d %d V%d H%d Z" % (x - 15, t + 7, x - 13, t - 3, x + 12, t - 1, x + 15, t + 7, y - 16, x - 15)
    o = [flat(ell(x + 14, y + 9, 56, 11), INK, 'opacity=".55"')]
    dish = "M%d %d C%d %d %d %d %d %d C%d %d %d %d %d %dZ" % (x - 46, y - 8, x - 44, y + 16, x + 44, y + 16, x + 46, y - 8, x + 28, y, x - 28, y, x - 46, y - 8)
    o += [line("M%d %d c24 -10 30 14 6 14" % (x + 40, y - 6), 8.5), line("M%d %d c24 -10 30 14 6 14" % (x + 40, y - 6), 3, OCHRE)]
    o += [shape(ell(x, y - 9, 46, 9), OCHRE_D, 3.4), shape(dish, OCHRE, 3.6), cuts(dish, [(x + 46, y - 8), (x + 34, y + 6), (x + 6, y + 14)], (-1, -.2), 26, 5, 2.4)]
    cup_ = "M%d %d h40 l-6 -17 h-28z" % (x - 20, y - 6); o += [shape(cup_, OCHRE, 3.2), flat("M%d %d h12 l-5 -15 h-10z" % (x + 7, y - 7), OCHRE_D)]
    o += [shape(wax, PAPER, 3.6), cuts(wax, [(x + 15, t), (x + 15, y - 14)], (-1, .35), 17, 4.6, 2.4)]
    # what has run down it
    run = "M%d %d c-7 1 -9 14 -8 28 c0 9 9 9 9 0 c0 -9 5 -10 5 -2 l1 16 c0 7 7 7 7 0 l0 -34 c-2 -7 -10 -9 -14 -8z" % (x - 9, t + 1)
    o += [shape(run, "#fff3d2", 2.6), line("M%d %d q1 -7 -1 -12" % (x, t + 1), 3)]
    return "".join(o)


def cap(x, y, r, h, lean=0, stalk=BARK, lw=3.2, col=LIVING, gills=True):
    """One of its mushrooms: a lit cap on a stalk rooted at (x, y)."""
    tx, ty = x + lean, y - h; bell = "M%.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1fZ" % (tx - r, ty + r * .24, tx - r * .92, ty - r * 1.02, tx + r * .92, ty - r * 1.02, tx + r, ty + r * .24, tx + r * .5, ty + r * .50, tx - r * .5, ty + r * .50, tx - r, ty + r * .24)
    o = [limb([(x, y), (x + lean * .3, y - h * .5), (tx, ty)], r * .46, r * .30, stalk, None, None, lw * .8, gap=99), shape(bell, col, lw)]
    o.append(inside(bell, flat("M%.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1f L%.1f %.1f L%.1f %.1fZ" % (tx + r * .25, ty - r, tx + r * .62, ty - r * .6, tx + r * .72, ty - r * .2, tx + r * .62, ty + r * .5, tx + r * 1.2, ty + r * .5, tx + r * 1.2, ty - r), "#2f9c80")))
    if gills: o.append(line("M%.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1f" % (tx - r * .93, ty + r * .2, tx - r * .5, ty + r * .02, tx + r * .5, ty + r * .02, tx + r * .93, ty + r * .2), lw * .55))
    o.append(dot("%.1f" % (tx - r * .38), "%.1f" % (ty - r * .30), "%.1f" % (r * .13), "#d8ffee")); o.append(dot("%.1f" % (tx - r * .02), "%.1f" % (ty - r * .46), "%.1f" % (r * .09), "#d8ffee"))
    return "".join(o)


SMALL_ROOTS = [([(1076, 368), (1040, 384), (1012, 392), (986, 408), (966, 432)], 15), ([(1090, 376), (1062, 404), (1030, 416), (1010, 440)], 12), ([(1120, 380), (1110, 408), (1086, 424), (1078, 448)], 13), ([(1160, 380), (1166, 410), (1192, 426), (1198, 446)], 12),
    ([(1200, 376), (1222, 402), (1256, 408), (1276, 432)], 14), ([(1230, 366), (1262, 380), (1296, 380), (1330, 398), (1352, 394)], 15), ([(1140, 382), (1138, 402), (1148, 424), (1140, 442)], 9)]
SMALL_CAPS = [(1090, 208, 17, 28, -6), (1112, 200, 22, 44, 4), (1136, 204, 14, 20, 4), (1222, 214, 16, 30, 6)]


def small_minitel():
    """The one on the table. It took root there."""
    x, y, w, h = MACHINE; gx, gy, gw, gh = GLASS; o = []
    o.append(flat(ell(1156, 388, 130, 20), INK, 'opacity=".5"'))
    for p, t in SMALL_ROOTS: o.append(limb(p, t, 3.0, BARK, BARK_LIT, None, 3.2, gap=7))
    case = curve([(x + 14, y + 20), (x + 52, y + 8), (x + 92, y + 11), (x + 134, y + 6), (x + 172, y + 20), (x + 181, y + 70), (x + 174, y + 130), (x + 164, y + 152), (x + 92, y + 146), (x + 20, y + 152), (x + 10, y + 128), (x + 3, y + 70)], True)
    for c in SMALL_CAPS: o.append(cap(*c))
    o += [shape(case, BARK, 4.6), inside(case, flat(box(x, y, 24, h), BARK_LIT)), cuts(case, [(x + 182, y + 14), (x + 182, y + 156)], (-1, .25), 25, 5.4, 2.8), cuts(case, [(x + 6, y + 153), (x + 176, y + 153)], (.2, -1), 16, 6, 2.6), cuts(case, [(x + 28, y + 10), (x + 160, y + 10)], (-.2, 1), 9, 7, 2.2)]
    g = curve([(gx - 1, gy + 3), (gx + gw * .5, gy - 4), (gx + gw + 1, gy + 3), (gx + gw + 4, gy + gh * .5), (gx + gw, gy + gh - 2), (gx + gw * .5, gy + gh + 3), (gx, gy + gh - 2), (gx - 4, gy + gh * .5)], True)
    o += [shape(g, "#071d1b", 6.5), line(g, 1.8, "#3fae8a")]
    # its keys, on a tongue of the same wood
    k = "M%d %d L%d %d C%d %d %d %d %d %d L%d %dZ" % (x + 12, y + 150, x - 6, y + 184, x + 40, y + 196, x + 146, y + 196, x + w + 6, y + 184, x + w - 12, y + 150)
    o += [shape(k, BARK, 4), inside(k, flat("M%d %d L%d %d L%d %d L%d %dZ" % (x + 8, y + 150, x - 10, y + 190, x + 14, y + 190, x + 28, y + 150), BARK_LIT)), cuts(k, [(x + w - 8, y + 150), (x + w + 8, y + 186)], (-1, 0), 18, 5, 2.4)]
    for j in range(3):
        for i in range(9): o.append(dot("%.1f" % (x + 26 - j * 5 + i * (16.4 + j * 1.2)), "%.1f" % (y + 160 + j * 10.5), 4.4, LIVING if (i * 5 + j * 2) % 11 == 0 else BONE, 2))
    for q in ([(x + 178, y + 60), (x + 200, y + 40), (x + 204, y + 12), (x + 190, y + 2), (x + 182, y + 14), (x + 190, y + 20)], [(x + 6, y + 80), (x - 14, y + 62), (x - 20, y + 36), (x - 8, y + 26), (x, y + 36), (x - 6, y + 42)]): o.append(limb(q, 7, 3, BARK, None, None, 2.8, gap=99))
    o.append(line("M%d %d q-14 26 -8 58 q4 22 -4 36 M%d %d q12 22 6 52" % (x + 13, y + 34, x + 171, y + 40), 1.6, LIVING))
    return "".join(o)


def small_shine():
    """Only what gives light, on black, to be added at the strength it is breathing."""
    gx, gy, gw, gh = GLASS; o = [glow(gx + gw / 2, gy + gh / 2, 190, "#1f8f74", .17)]
    for x, y, r, h, lean in SMALL_CAPS: o.append(glow(x + lean, y - h - r * .2, r * 2.8, LIVING, .40))
    o.append(flat(box(gx + 6, gy + 5, gw - 12, gh - 9), "#0c3a30"))
    for i, k in enumerate((.92, 0, .74, .52, .86, 0, .60, .34)):
        if k: o.append(flat(box(gx + 13, gy + 12 + i * 12, (gw - 27) * k, 7 if i == 0 else 4.4), "#a6ffd8" if i == 0 else LIVING))
    for p, t in SMALL_ROOTS: s = walk(p)[: len(walk(p)) * 3 // 4]; o.append(brush([(a, b - t * .1) for a, b, _c, _d in s[::4]], 2.4, .6, LIVING))
    return "".join(o)


def small_door():
    x, y, w, h = DOOR; o = []; fan = 46; foot = EDGE + 10
    o.append(shape(arch(x - 15, y - 15, w + 30, foot - y + 15, w / 2 + 15), "#4a1c30", 4)); o.append(cuts(arch(x - 15, y - 15, w + 30, foot - y + 15, w / 2 + 15), [(x + w + 15, y + 30), (x + w + 15, foot)], (-1, .2), 15, 6, 2.4))
    for i in range(1, 8): a = math.pi * i / 8; cx, cy = x + w / 2, y + w / 2; o.append(line("M%.1f %.1f L%.1f %.1f" % (cx - (w / 2 + 1) * math.cos(a), cy - (w / 2 + 1) * math.sin(a), cx - (w / 2 + 14) * math.cos(a), cy - (w / 2 + 14) * math.sin(a)), 2))
    o.append(shape(arch(x, y, w, foot - y), "#241030", 4))
    lx, ly, lw = x + 5, y + w / 2 + 5, w - 10; leaf_ = box(lx, ly, lw, foot - ly); o.append(shape(leaf_, PLUM, 3))
    for i in range(1, 4): o.append(line("M%.1f %.1f V%d" % (lx + lw * i / 4, ly, foot), 2.2))
    o.append(cuts(leaf_, [(lx + lw, ly), (lx + lw, foot)], (-1, .3), 30, 6, 2.6)); o.append(cuts(leaf_, [(lx, ly), (lx + lw, ly)], (.15, 1), 18, 6, 2.4))
    for yy in (ly + 38, ly + 132): o.append(scroll(lx + 1, yy, .72))
    o.append(shape(ell(lx + lw - 13, ly + 88, 5.5, 5.5), OCHRE, 2.6)); o.append(line("M%.1f %.1f v11" % (lx + lw - 13, ly + 100), 3))
    return "".join(o)


def small_fan(col, w=2.6):
    """The bars of the light over the door."""
    x, y, dw, h = DOOR; cx, cy = x + dw / 2, y + dw / 2 + 3; r = dw / 2 - 4; o = [line("M%.1f %.1f H%.1f" % (x, cy + 1, x + dw), w + 2, col), line("M%.1f %.1f A%.1f %.1f 0 0 1 %.1f %.1f" % (cx - 17, cy, 17, 17, cx + 17, cy), w, col)]
    for i in range(1, 6): a = math.pi * i / 6; o.append(line("M%.1f %.1f L%.1f %.1f" % (cx - 17 * math.cos(a), cy - 17 * math.sin(a), cx - r * math.cos(a), cy - r * math.sin(a)), w, col))
    return "".join(o)


STARS = [(44, 268, .62), (118, 300, .9), (376, 262, .55), (300, 92, .8), (362, 40, .5), (1040, 62, .6), (1140, 40, .85), (1010, 296, .5), (1236, 168, .6), (120, 30, .5), (-90, 120, .8), (-160, 260, .5), (1340, 150, .8), (1440, 60, .5), (1410, 280, .6),
    (60, -120, .8), (240, -60, .6), (420, -160, .9), (900, -150, .7), (1080, -70, .9), (1220, -170, .6), (700, -200, .5), (-120, -90, .6), (1400, -110, .8)]


def view_table():
    far, near, vein = "#4a1c34", "#170c18", "#7a3440"
    front = [beam()]
    for a in ((168, 268, "fern", 1.0), (330, 288, "laurel", .95), (476, 118, "lavender", .82), (806, 126, "laurel", .7), (1140, 150, "honesty", .9), (-40, 210, "poppy", 1.0), (1380, 210, "fern", 1.05)): front.append(herb(a[0], a[1], a[2], far, None, a[3]))
    for a in ((64, 296, "laurel", 1.25, -2), (262, 296, "poppy", 1.1, 3), (418, 150, "honesty", 1.0, 2), (1086, 132, "lavender", 1.0, -2), (1204, 152, "mistletoe", 1.05, 0), (1268, 232, "laurel", 1.2, 2), (-110, 260, "lavender", 1.3, 0), (-190, 190, "honesty", 1.2, 0), (1340, 270, "poppy", 1.25, 0), (1450, 250, "laurel", 1.35, 0)): front.append(herb(a[0], a[1], a[2], near, vein, a[3], lean=a[4]))
    front.append(small_door()); front.append(small_fan(INK))
    # the hook their coat goes on
    hx, hy = HOOK; front += [shape(box(hx - 26, hy - 13, 52, 15), "#4a1c30", 3), line("M%d %d q2 16 -7 17 q-8 0 -7 -8" % (hx + 6, hy - 6), 6.5), line("M%d %d q2 16 -7 17 q-8 0 -7 -8" % (hx + 6, hy - 6), 2.4, OCHRE)]
    front += [cloth(), wheel(*WHEEL, "#b9722f", "#8a4a2a"), candle(*CANDLE), small_minitel()]
    cold = [star(x, y, s, "#ffd48a") for x, y, s in STARS]
    dx, dy, dw, dh = DOOR; cx, cy = dx + dw / 2, dy + dw / 2 + 3
    fan = arch(dx + 4, dy + 4, dw - 8, dw / 2, dw / 2 - 4); cold.append(flat("M%.1f %.1f A%.1f %.1f 0 0 1 %.1f %.1fZ" % (dx + 4, cy, dw / 2 - 4, dw / 2 - 4, dx + dw - 4, cy), "#0b3d58")); cold.append(small_fan("#000", 5))
    cold.append(line("M%.1f %.1f V%d" % (dx + dw - 3.5, cy + 4, EDGE), 2.4, "#c08038")); cold.append(dot(dx + dw - 18, dy + dw / 2 + 107, 2, "#ffd48a"))
    L.update({"door": [dx, dy, dw, EDGE - dy], "window": [dx + 4, dy + 4, dw - 8, dw / 2 - 1], "minitel": list(MACHINE), "minitel_screen": [GLASS[0] + 6, GLASS[1] + 5, GLASS[2] - 12, GLASS[3] - 9],
        "hook": [HOOK[0], HOOK[1]], "table_far": EDGE, "wick": [CANDLE[0], CANDLE[1] - 129], "cup_base": list(CUP)})
    # a card, lying where the pile is, seen as flat as the wheel is
    L["deck_quad"] = [[DECK[0] + a, DECK[1] + b] for a, b in ((-38, -26), (32, -33), (47, 20), (-29, 28))]; L["deck_up"] = 5.5
    L["spots"] = {k: list(v) for k, v in SPOTS.items()} | {"hook": list(HOOK)}
    return {"lamp": (front, True), "cold": (cold, False), "glow": ([small_shine()], False)}


# ── the hall, and the wall ───────────────────────────────────────────────
RAIL, SKIRT = 548, 652


def moth(x, y, s, c, c2=None, r=0):
    """Wings open, seen from above."""
    up = "M0 -4 C10 -22 34 -34 52 -30 C54 -14 42 4 22 8 C12 10 4 6 0 2Z"; lo = "M0 2 C10 8 26 10 32 18 C32 32 20 38 12 32 C5 27 2 14 0 6Z"
    w = flat(up, c) + flat(lo, c) + (line("M6 -4 C16 -14 30 -22 44 -24 M8 2 C18 0 30 -6 40 -14 M8 12 C14 16 20 20 24 26", 1.4, c2) + dot(33, -16, 4.4, c2) + dot(33, -16, 1.8, c) + dot(19, 23, 2.6, c2) if c2 else "")
    return '<g transform="translate(%s %s) rotate(%s) scale(%s)"><g>%s</g><g transform="scale(-1 1)">%s</g>%s%s</g>' % (x, y, r, s, w, w, flat("M0 -13 C6 -11 5 0 4 12 C3 24 1 32 0 34 C-1 32 -3 24 -4 12 C-5 0 -6 -11 0 -13Z", c2 or c), line("M-2 -13 C-6 -24 -14 -28 -20 -27 M2 -13 C6 -24 14 -28 20 -27", 1.6, c2 or c))


def paper(y1, c="#251737", ground=NIGHT):
    """The wall: moons and moths, a breath lighter than the night they are printed on."""
    i = _id(); m = moon(56, 60, 19, c, 0, 24) + star(52, 60, .42, c) + moth(168, 156, .62, c, ground) + star(168, 60, .55, c) + star(56, 156, .55, c)
    v = "".join(line("M%s 0 C%s 32 %s 64 %s 96 C%s 128 %s 160 %s 192" % (x, x + 16, x + 16, x, x - 16, x - 16, x), 1.3, c) for x in (0, 112, 224))
    return '<pattern id="%s" width="224" height="192" patternUnits="userSpaceOnUse">%s</pattern>' % (i, m + v) + flat(box(-240, -250, 1760, y1 + 250), ground) + flat(box(-240, -250, 1760, y1 + 250), "url(#%s)" % i)


def panelling(lit=False):
    """The wood below it, and the floor."""
    o = [shape(box(-240, RAIL, 1760, SKIRT - RAIL), "#24122c", 4)]
    for k in range(-2, 13):
        x = k * 124 - 14; p_ = box(x, RAIL + 34, 100, SKIRT - RAIL - 48); o += [shape(p_, "#2c1634", 2.6), cuts(p_, [(x + 100, RAIL + 34), (x + 100, SKIRT - 14)], (-1, .3), 22, 6, 2.2), line("M%d %d V%d H%d" % (x + 7, SKIRT - 21, RAIL + 41, x + 90), 1.3, "#4a2444")]
    o.append(shape(box(-240, RAIL, 1760, 24), BAND, 3.6))
    for k in range(-7, 46): x = k * 34; o.append(shape("M%d %d l17 -17 l17 17z" % (x, RAIL + 22), "#7a4426", 1.6)); o.append(flat("M%d %d v15 h15z" % (x + 17, RAIL + 6), "#52291f"))
    f = box(-240, SKIRT, 1760, 80); o.append(shape(f, "#1f0f27", 4)); g = []
    for k in range(-30, 31):   # tiles, running away to a point behind the door
        a, b = 817 + k * 46, 817 + k * 74
        for j, (y0, y1) in enumerate(((SKIRT, 676), (676, 736))):
            if (k + j) % 2: t = lambda q, y: 817 + q * (46 + 28 * (y - SKIRT) / 84); g.append(flat("M%.1f %d L%.1f %d L%.1f %d L%.1f %dZ" % (t(k, y0), y0, t(k + 1, y0), y0, t(k + 1, y1), y1, t(k, y1), y1), "#331a38"))
        g.append(line("M%d %d L%d 736" % (a, SKIRT, b), 1.8))
    g.append(line("M-240 676 H1520", 2)); o.append(inside(f, *g)); o.append(line("M-240 %d H1520" % SKIRT, 4)); return "".join(o)


GREAT = (672, 34, 290, 622)
FAN = (817, 190, 124)


def great_door():
    x, y, w, h = GREAT; foot = y + h; cx, cy, r = FAN; hole = "M%d %d A%d %d 0 0 1 %d %dZ" % (cx - r, cy, r, r, cx + r, cy)
    # the arch round it: stones, each with a phase of the moon on it, and two posts
    st = []; st.append(shape(arch(x - 40, y - 40, w + 80, foot - y + 40), "#4a2038", 5)); st.append(cuts(arch(x - 40, y - 40, w + 80, foot - y + 40), [(x + w + 40, 150), (x + w + 40, foot)], (-1, .25), 30, 6.5, 3)); st.append(cuts(arch(x - 40, y - 40, w + 80, foot - y + 40), [(x, 190), (x, foot)], (-1, .25), 14, 6.5, 2.6))
    ro, ri = (w + 80) / 2, w / 2; ay = y - 40 + ro
    for i in range(10): a = math.pi * i / 9; st.append(line("M%.1f %.1f L%.1f %.1f" % (cx - ri * math.cos(a), ay - ri * math.sin(a), cx - ro * math.cos(a), ay - ro * math.sin(a)), 3))
    for i in range(9):
        a = math.pi * (i + .5) / 9; mx, my = cx - (ro + ri) / 2 * math.cos(a), ay - (ro + ri) / 2 * math.sin(a); k = i - 4
        st.append(dot("%.1f" % mx, "%.1f" % my, 12, OCHRE if k == 0 else "#241030", 2.6))
        if k: d = "M%.1f %.1f A12 12 0 0 %d %.1f %.1f A%.1f %.1f 0 0 %d %.1f %.1fZ" % (mx, my - 12, k < 0, mx, my + 12, 20, 20, k > 0, mx, my - 12); st.append(flat(d, OCHRE_D))
    for sx in (x - 20, x + w + 20):
        for yy in range(250, 640, 78): st.append(line("M%d %d h40" % (sx - 20, yy), 2.6))
    st.append(shape(arch(x, y, w, foot - y), "#1a0b1c", 5))
    # the leaf
    lx, ly, lw = x + 14, cy + 12, w - 28; lf = box(lx, ly, lw, foot - ly); st.append(shape(lf, "#6b2a35", 4.6)); st.append(inside(lf, flat(box(lx, ly, 52, 600), "#83372f")))
    for i in range(1, 5): st.append(line("M%.1f %d V%d" % (lx + lw * i / 5, ly, foot), 3.4)); st.append(line("M%.1f %d V%d" % (lx + lw * i / 5 + 4, ly + 6, foot - 4), 1.2, "#a24a38"))
    for i in range(5):     # the grain, one long eye to a plank
        px = lx + lw * (i + .5) / 5; ey = (470, 300, 560, 330, 500)[i]; st += [line("M%.1f %d C%.1f %d %.1f %d %.1f %d C%.1f %d %.1f %d %.1f %d" % (px + z * 3, ly + 8, px + z * 5, ey - 60, px + z * 17, ey - 22, px + z * 13, ey, px + z * 17, ey + 22, px + z * 4, ey + 60, px + z * 6, foot - 6), 1.5) for z in (-1, 1)]; st.append(line(ell(px, ey, 5, 13), 1.5))
    st += [cuts(lf, [(lx + lw, ly), (lx + lw, foot)], (-1, .3), 92, 7, 3.6), cuts(lf, [(lx, ly), (lx + lw, ly)], (.12, 1), 34, 7, 3.2)]
    for yy in (ly + 62, foot - 78): st.append(scroll(lx + 1, yy, 2.05))
    # the knocker: a hand, holding what it knocks with
    kx, ky = lx + lw * .585, ly + 158; st.append(dot(kx, ky - 26, 25, INK)); st.append(dot(kx, ky - 26, 20, OCHRE_D, 3)); st.append(rays(kx, ky - 26, 15, 3, 9, OCHRE))
    hand = "M-11 -8 C-14 6 -20 20 -20 36 C-20 52 -16 66 -12 74 C-8 82 -2 80 -3 72 L-5 58 C-2 68 0 78 4 84 C9 88 13 82 10 74 L6 56 C10 64 13 72 17 74 C22 75 23 68 21 62 C18 52 14 44 15 34 C22 38 25 48 29 48 C35 47 33 38 29 32 C24 22 14 12 11 -8Z"
    st.append('<g transform="translate(%s %s)">%s%s%s%s%s</g>' % (kx, ky - 16, shape(hand, OCHRE, 4), cuts(hand, [(12, -8), (22, 20), (30, 46)], (-1, .3), 16, 5, 2.2), shape("M-14 -12 H14 L16 2 H-16Z", OCHRE_D, 3.4), line("M-12 24 C-4 28 6 26 13 20", 1.8), "") + dot(kx, ky + 74, 15, INK) + dot(kx, ky + 74, 11.5, OCHRE) + dot(kx - 4, ky + 70, 3, GLOW))
    lxk = lx + lw - 27; st += [shape("M%d %d q0 -14 11 -14 q11 0 11 14 v54 q0 12 -11 12 q-11 0 -11 -12z" % (lxk - 11, ly + 190), OCHRE_D, 3.4), shape(ell(lxk, ly + 194, 9), OCHRE, 3), flat("M%d %d a5 5 0 1 1 6 0 l3 14 h-12z" % (lxk - 3, ly + 230), INK)]
    st += [shape(box(x - 6, foot - 4, w + 12, 12), "#5a2a2c", 4)]
    # and the bars of the light over it, which is a hole: what is outside shows
    for i in range(1, 8): a = math.pi * i / 8; st.append(line("M%.1f %.1f L%.1f %.1f" % (cx - 40 * math.cos(a), cy - 40 * math.sin(a), cx - r * math.cos(a), cy - r * math.sin(a)), 5))
    st += [line("M%d %d A40 40 0 0 1 %d %d" % (cx - 40, cy, cx + 40, cy), 5), line("M%d %d A84 84 0 0 1 %d %d" % (cx - 84, cy, cx + 84, cy), 3), line("M%d %d H%d" % (cx - r, cy, cx + r), 6), line(hole, 6)]
    return "".join(st), hole


def coat(x, y, s=1.0, c="#3f2a44", d="#1f1226", lin=RUST):
    """Somebody's, on a hook: its loop is at (x, y), and it hangs as cloth hangs."""
    b = "M-7 5 C-20 8 -32 14 -36 28 C-37 56 -34 84 -39 124 C-43 160 -50 188 -54 208 C-40 219 -26 210 -14 217 C-2 223 12 212 24 217 C36 220 46 212 53 205 C49 180 40 158 37 122 C34 84 38 56 36 28 C32 14 20 8 7 5Z"
    al = "M-34 20 C-48 34 -51 70 -50 104 C-50 128 -53 146 -51 160 C-44 166 -35 165 -30 159 C-30 136 -27 108 -27 84 C-27 60 -26 40 -34 20Z"; ar = "M34 20 C47 36 50 66 47 98 C46 122 52 140 53 155 C46 162 37 162 32 157 C31 136 26 112 27 86 C27 60 26 40 34 20Z"
    o = [line("M0 -5 V8", 3), shape(b, c, 4), cuts(b, [(40, 60), (42, 130), (56, 206)], (-1, .22), 40, 6, 3), cuts(b, [(-52, 214), (50, 214)], (.12, -1), 30, 6.5, 2.8)]
    o += [line("M-16 74 C-20 120 -30 170 -31 212 M18 82 C22 126 26 170 34 214 M-7 150 C-9 180 -13 200 -14 216", 1.9), shape(al, c, 3.4), shape(ar, c, 3.4), cuts(ar, [(48, 40), (47, 100), (53, 154)], (-1, .1), 19, 5.4, 2.6), line("M-50 148 q10 6 20 0 M33 145 q9 5 19 -1", 2.2)]
    o += [shape("M-6 5 C-17 14 -20 30 -5 60 L1 68 L6 60 C20 30 17 14 6 5 C2 9 -2 9 -6 5Z", lin, 3), cuts("M-6 5 C-17 14 -20 30 -5 60 L1 68 L6 60 C20 30 17 14 6 5Z", [(-8, 8), (10, 8)], (0, 1), 26, 5, 2.2)]
    o += [shape("M-6 5 C-20 9 -29 22 -26 36 L-17 39 L-20 47 C-14 58 -6 64 1 69 C-6 46 -9 24 -2 9Z", c, 3), shape("M6 5 C20 9 29 22 26 36 L17 39 L20 47 C14 58 8 64 1 69 C7 46 9 24 2 9Z", d, 3), line("M1 69 C3 116 -1 166 3 219", 3)]
    o += [dot(10, y_, 3.6, OCHRE, 2.2) for y_ in (84, 114, 146)] + [line("M-26 132 l17 5 M14 138 l15 -5", 3)]
    return '<g transform="translate(%s %s) scale(%s)">%s</g>' % (x, y, s, "".join(o))


def cat(x, y):
    """Asleep on the bench, or nearly."""
    b = "M-66 0 C-74 -22 -58 -46 -28 -50 C-6 -54 12 -50 24 -44 C24 -54 28 -62 32 -68 L42 -56 C48 -58 56 -58 62 -55 L72 -66 C76 -56 77 -46 76 -36 C76 -22 66 -14 56 -12 C58 -6 60 0 58 0Z"
    return at(x, y, shape(b, "#130a16", 4, "#130a16"), line("M-62 -8 C-58 -34 -34 -46 -10 -46 M24 -42 C20 -30 26 -18 38 -14 M-30 -4 C-20 -18 -2 -20 10 -12", 1.6, "#5a2c48"), flat("M35 -38 q6 -7 12 0 q-6 4 -12 0z M56 -37 q6 -7 12 1 q-7 3 -12 -1z", OCHRE), line("M41 -40 v4 M62 -39 v4", 1.8, "#130a16"),
        limb([(-60, -4), (-84, 4), (-90, 24), (-78, 42), (-86, 54)], 10, 7, "#130a16", None, None, 1, gap=99))


def palm():
    """The chart on the wall: a hand, and what is written in it."""
    x, y = 462, 214; o = [shape(box(x, y, 132, 188), "#4a2a3a", 4), shape(box(x + 9, y + 9, 114, 170), "#7a5a58", 2.6), line(box(x + 15, y + 15, 102, 158), 1.4)]
    fingers = [([(-22, 40), (-34, -8), (-31, -34)], 14), ([(-8, 40), (-12, -28), (-9, -54)], 15), ([(8, 40), (11, -26), (13, -48)], 15), ([(22, 42), (32, -6), (36, -26)], 13), ([(-16, 60), (-42, 36), (-48, 16)], 14)]
    g = [flat(ribbon(p, w + 6, w + 4), INK) + dot(p[-1][0], p[-1][1], w / 2 + 2.4, INK) for p, w in fingers] + [shape("M-34 18 C-38 50 -28 66 -20 74 L-21 92 H21 L20 74 C32 62 36 44 33 18Z", "#b08a72", 3)] + [flat(ribbon(p, w, w - 2), "#b08a72") + dot(p[-1][0], p[-1][1], w / 2 - 1, "#b08a72") for p, w in fingers]
    g += [line("M-28 30 C-10 22 6 26 24 16 M-28 42 C-8 38 8 44 28 34 M-16 26 C-6 44 -6 60 -12 74", 2), star(12, 58, .55, INK), moon(-9, -46, 4, INK, 0), dot(12, -40, 2.6, INK)]
    return "".join(o) + at(x + 66, y + 84, *g, s=.98) + "".join(star(a, b, .4, INK) for a, b in ((x + 30, y + 32), (x + 104, y + 34), (x + 28, y + 150), (x + 104, y + 150))) + line("M%d %d L%d %d L%d %d" % (x + 20, y, x + 66, y - 26, x + 112, y), 2, "#6a3a4a") + dot(x + 66, y - 26, 3, OCHRE_D)


def view_door():
    far = "#2a1534"; o = [paper(RAIL), beam()]
    for x, y, k, s in ((-150, -20, "fern", 1.1), (-60, -40, "laurel", 1.0), (90, -30, "poppy", 1.0), (330, 128, "laurel", 1.0), (396, 178, "lavender", 1.1), (620, 60, "fern", .8), (1110, 40, "laurel", 1.0), (1180, 110, "poppy", 1.2), (1290, 170, "honesty", 1.2), (1390, 90, "fern", 1.2), (1470, 150, "laurel", 1.2)): o.append(herb(x, y, k, "#130a16" if x > 300 else far, "#4a2444", s))
    o += [palm(), panelling()]
    # the wall by the door, where the light of it does not reach, is cut darker the further off it is
    o.append(cuts(box(-240, -250, 1760, RAIL + 250), [(-240, -250), (-240, RAIL)], (1, .1), 330, 9, 3.4, "#130a1c"))
    door, hole = great_door(); o.append(door)
    # the bench with the cat on it
    o += [shape(box(404, 566, 230, 15), "#5a2a2c", 4), cuts(box(404, 566, 230, 15), [(410, 581), (630, 581)], (.3, -1), 10, 7, 2.2)] + [shape("M%d 581 h18 l-3 84 h-12z" % x, "#43202a", 3.6) for x in (420, 598)] + [cat(500, 565)]
    hx = 1062; o += [shape(box(hx - 40, 176, 300, 22), "#5a2a2c", 3.6), cuts(box(hx - 40, 176, 300, 22), [(hx - 36, 198), (hx + 260, 198)], (.3, -1), 13, 7, 2.2)]
    for k in range(3): o += [line("M%d 186 q3 24 -9 26 q-11 0 -10 -11" % (hx + 9 + k * 104), 9), line("M%d 186 q3 24 -9 26 q-11 0 -10 -11" % (hx + 9 + k * 104), 3.4, OCHRE)]
    o += [coat(hx, 208, 1.12), coat(hx + 208, 208, 1.0, "#27404a", "#142430", OCHRE_D)]
    # a hole is a hole: cut it out of everything drawn so far
    i = _id(); mask = '<mask id="%s" maskUnits="userSpaceOnUse" x="-240" y="-250" width="1760" height="990"><rect x="-240" y="-250" width="1760" height="990" fill="#fff"/><path d="%s" fill="#000"/></mask>' % (i, hole)
    cx, cy, r = FAN; again = "".join(line("M%.1f %.1f L%.1f %.1f" % (cx - 40 * math.cos(a), cy - 40 * math.sin(a), cx - r * math.cos(a), cy - r * math.sin(a)), 5) for a in [math.pi * k / 8 for k in range(1, 8)]) + line("M%d %d A40 40 0 0 1 %d %d" % (cx - 40, cy, cx + 40, cy), 5) + line("M%d %d A84 84 0 0 1 %d %d" % (cx - 84, cy, cx + 84, cy), 3) + line(hole, 7)
    lamp = [mask, '<g mask="url(#%s)">%s</g>' % (i, "".join(o)), again]
    # what comes in under it: light, cut in flats across the floor, with two feet standing in it
    x, y, w, h = GREAT; foot = y + h; cold = []
    for a, b, c in ((-1.0, 1.0, "#2e1608"), (-.74, .74, "#4a2510"), (-.46, .46, "#6a3a18")):
        cold.append(flat("M%.1f %d L%.1f %d L%.1f 740 L%.1f 740Z" % (cx + a * 132, foot + 9, cx + b * 132, foot + 9, cx + b * 330, cx + a * 330), c))
    for z in (-1, 1): cold.append(flat("M%.1f %d L%.1f %d L%.1f 740 L%.1f 740Z" % (cx + z * 34 - 15, foot + 6, cx + z * 34 + 15, foot + 6, cx + z * 62 + 27, cx + z * 62 - 27), "#000"))
    cold += [line("M%d %d H%d M%d %d H%d M%d %d H%d" % (x + 16, foot - 6, cx - 50, cx - 18, foot - 6, cx + 18, cx + 50, foot - 6, x + w - 16), 5, "#ffb95c"), line("M%d %d V%d" % (x + w - 11.5, cy + 16, foot - 6), 3.2, "#c0762c"), line("M%d %d V%d" % (x + 11, cy + 16, foot - 6), 2, "#6a3a18"), line("M%d %d H%d" % (x + 14, cy + 8, x + w - 14), 2.2, "#8a5220")]
    kx, ky = x + 14 + w - 28 - 27, cy + 12 + 226; cold += [glow(kx, ky + 4, 26, "#ffb040", .55), flat("M%d %d a5 5 0 1 1 6 0 l3 14 h-12z" % (kx - 3, ky + 4), "#ffd48a")]
    L.update({"door_leaf": list(GREAT), "door_light": [cx - r, cy - r, 2 * r, r]})
    return {"lamp": (lamp, True), "cold": (cold, False)}


def view_wall():
    o = [paper(RAIL, "#2b1a3e"), beam()]
    for x, y, k, s in ((-180, 40, "laurel", 1.2), (-110, -30, "poppy", 1.1), (1330, 60, "fern", 1.2), (1420, -10, "honesty", 1.1), (1470, 120, "laurel", 1.3)): o.append(herb(x, y, k, "#130a16", "#3a1c3c", s))
    o.append(panelling())
    for a, w in ((-240, 1), (1520, -1)): o.append(cuts(box(-240, -250, 1760, RAIL + 250), [(a, -250), (a, RAIL)], (w, .1), 300, 9, 3.4, "#130a1c"))
    return {"lamp": (["<g>" + "".join(o) + "</g>", flat(box(-240, -250, 1760, 990), NIGHT, 'opacity=".10"')], False)}


# ── what comes and goes ──────────────────────────────────────────────────
def saucer(c=PAPER, c2="#b9a184"):
    return flat(ell(8, 8, 52, 12), INK, 'opacity=".5"') + shape(ell(0, 0, 48, 13), c2, 3.6) + shape(ell(0, -3, 46, 11.5), c, 2.4) + line(ell(0, -3, 36, 8), 1.6, WINE) + cuts(ell(0, 0, 48, 13), [(46, -2), (30, 9), (4, 12)], (-1, -.15), 24, 5, 2.2)


def bowl(tea, c=PAPER, c2="#c2aa8c", mark=RUST, flip=1):
    """A cup, `tea` full: at nothing there is a leaf at the bottom of it."""
    b = "M-31 -50 C-31 -26 -22 -10 -13 -6 L-14 -1 H14 L13 -6 C22 -10 31 -26 31 -50Z"; rim = ell(0, -50, 31, 9.5)
    o = [line("M29 -40 C50 -46 52 -20 24 -18", 11), line("M29 -40 C50 -46 52 -20 24 -18", 4.6, c), shape(b, c, 3.8), inside(b, flat("M12 -52 C14 -30 8 -14 6 0 H40 V-52Z", c2)), cuts(b, [(31, -46), (24, -20), (12, -4)], (-1, .1), 27, 4.6, 2.4)]
    o += [inside(b, star(-7, -26, .72, mark), *[flat("M%d -39 l5 6 l5 -6z" % x, mark) for x in range(-34, 34, 10)])]
    o += [shape(rim, "#8d6f5e", 3.4)]
    if tea > 0:
        y = -49 + (1 - tea) * 11; o.append(inside(ell(0, -50, 29.5, 8), flat(ell(0, y, 30 - (1 - tea) * 6, 8.5), "#7a3018"), flat(ell(-8, y - 1, 12, 2.4), "#c8743a")))
    else: o.append(inside(ell(0, -50, 29.5, 8), flat(ell(0, -44, 22, 6), "#5d4038"), flat("M-9 -46 C-4 -52 6 -51 10 -46 C4 -43 -4 -43 -9 -46Z", EARTH), line("M-9 -46 H8", 1.2)))
    return '<g transform="scale(%s 1)">%s</g>' % (flip, "".join(o))


def stack(x, y, n):
    o = []
    for i in range(n): o += [shape("M%d %d v7 a19 7 0 0 0 38 0 v-7z" % (x - 19, y - i * 7 - 7), OCHRE_D, 2.8), "".join(line("M%d %d v5" % (x + q, y - i * 7 + 1 - abs(q) * .12), 1.3) for q in (4, 9, 13))]
    t = y - n * 7; return "".join(o) + shape(ell(x, t, 19, 7), OCHRE, 2.8) + line(ell(x, t, 14, 4.8), 1.3) + flat("M%d %d a7 3.600 0 1 0 4 6.600 a5 3 0 1 1 -4 -6.600z" % (x + 1, t - 3), INK)


def sprites():
    linen = "M-84 -22 L64 -34 L92 20 L-66 38Z"; bend = "M-84 -22 L64 -34 L70 -22 L-80 -8Z"
    cloth_ = [flat("M-78 -14 L70 -24 L98 26 L-58 46Z", INK, 'opacity=".45"'), "".join(line("M%.1f %.1f l-3 7" % (-66 + 158 * t / 26, 38 - 18 * t / 26), 1.8, PAPER) for t in range(27)), shape(linen, PAPER, 3.8), flat("M64 -34 L92 20 L14 28 L-4 -28Z", "#d6c09a"), line("M-4 -28 L14 28 M-75 6 L80 -8", 2, "#8a6a58"), cuts(linen, [(64, -34), (92, 20)], (-1, .1), 34, 6, 2.2, "#6a4a44"), line("M-74 -15 L58 -26 L81 15 L-59 30Z", 1.8, WINE), "".join(flat("M%.1f %.1f l4 -7 l5 6z" % (-56 + 132 * t / 11, 27.5 - 14.5 * t / 11), RUST) for t in range(12)), "".join(flat("M%.1f %.1f l5 5 l4 -6z" % (-70 + 124 * t / 10, -13 - 10.5 * t / 10), RUST) for t in range(11)), at(4, 1, moon(0, 0, 9, WINE, 0), s=1)]
    r = random.Random(4); peb = []
    for i, (x, y, a, b, c, m) in enumerate(((-52, 2, 17, 10, "#a89880", "M-5 0 h10 M0 -4 v8"), (-20, -5, 15, 9, "#6f7f88", "M-4 3 l4 -7 l4 7"), (9, 4, 18, 11, "#c9b694", "M-6 0 a6 4 0 1 0 6 -4"), (40, -4, 14, 9, "#8a5a4c", "M-4 -3 l8 6 M4 -3 l-8 6"), (62, 7, 11, 7, "#788a66", "M-3 0 h6"))):
        d = "M%.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1fZ" % (x - a, y, x - a * .9, y - b * 1.3, x + a * .8, y - b * 1.25, x + a, y - 1, x + a * .9, y + b * 1.15, x - a * .8, y + b * 1.2, x - a, y); peb += [flat(ell(x + 5, y + b * .7, a, b * .55), INK, 'opacity=".5"'), shape(d, c, 3.2), cuts(d, [(x + a, y - b * .6), (x + a * .5, y + b)], (-1, 0), a * .8, 4.4, 2), at(x - 2, y - 2, line(m, 2))]
    heap = "M-46 12 C-40 -2 -22 -14 -4 -18 C14 -16 34 -2 44 11 C24 20 -26 20 -46 12Z"
    ash = [flat(ell(3, 14, 52, 10), INK, 'opacity=".45"'), shape(heap, "#5a4a54", 3.4), inside(heap, flat("M-46 12 C-30 -4 -14 -14 -4 -18 L2 -14 C-10 0 -18 10 -22 22Z", "#85727a")), cuts(heap, [(-4, -18), (20, -10), (44, 11)], (-.5, 1), 22, 5, 2.4), shape("M4 -8 L28 -24 L44 -12 L36 -8 L38 -2 L24 4 L14 0Z", PAPER, 3), line("M17 -10 l12 -8 M21 -4 l14 -9", 1.6), flat("M4 -8 L14 0 L24 4 L22 7 L8 2 L0 -5Z", RUST), flat("M7 -7 L15 -1 L23 2 L15 0 L8 -4Z", GLOW)] + [dot(a, b, c, "#5a4a54", 1.6) for a, b, c in ((-56, 8, 3), (-50, 18, 2), (52, 15, 2.6), (58, 5, 1.8))]
    sheet = "M-56 -26 L46 -34 L62 26 L-46 34Z"
    house = [flat("M-50 -18 L52 -26 L68 32 L-38 41Z", INK, 'opacity=".45"'), shape(sheet, PAPER, 3.6), flat("M46 -34 L62 26 L42 27.500 L28 -32.500Z", "#d6c09a"), line("M-40 21 L50 14", 1.8), shape("M-22 19 L-26 -6 L22 -10 L28 15Z", "#fff0cc", 2.4), shape("M-33 -5 L-4 -25 L30 -10Z", RUST, 2.4), line("M-4 17.500 L-5 5 L6 4 L8 16.500 M-18 -1 L-17 7 L-9 6.500 L-10 -1.500Z M13 -3 L14 5 L21 4.500 L20 -4Z", 2), line("M16 -17 v-9 h6 v11", 2), line("M19 -28 q-5 -4 1 -7 q5 -3 0 -6", 1.6), star(-40, -14, .45, OCHRE)]
    coins = [flat(ell(4, 8, 48, 13), INK, 'opacity=".5"'), stack(-22, 0, 4), stack(16, -7, 2), stack(20, 10, 1), at(-2, 13, shape(ell(0, 0, 15, 5.5), OCHRE, 2.6), line(ell(0, 0, 10, 3.4), 1.2))]
    q = {"cup_%d" % i: ("room/cup_%d" % i, [saucer(), at(0, -5, bowl(i / 4))], (-60, -74, 120, 96)) for i in range(5)}
    q |= {"their_cup": ("prop/their-cup", [saucer("#8fb0c4", WATER), at(0, -5, bowl(.92, "#8fb0c4", WATER, PAPER, -1))], (-60, -74, 120, 96)), "cloth": ("prop/cloth", cloth_, (-94, -44, 200, 98)), "coins": ("prop/coins", coins, (-52, -40, 112, 66)), "stones": ("prop/stones", peb, (-78, -24, 160, 48)),
        "ash": ("prop/ash", ash, (-68, -34, 136, 64)), "house": ("prop/house", house, (-66, -50, 144, 98)), "their_coat": ("prop/their-coat", [coat(0, 6, .94, "#7a3b34", "#46202c", OCHRE_D)], (-58, -8, 116, 226))}
    return q


def make_sprites(root):
    q = sprites(); jobs = [(f, svg(o, w, h, 2.0, view="%d %d %d %d" % (x, y, w, h)), w, h, True) for f, o, (x, y, w, h) in q.values()]
    save(jobs, 2, 90, root); L.setdefault("sprites", {}).update({k: [a * (.88 if "cup" in k else 1) for a in v[2]] for k, v in q.items()})


# ── the Minitel, face on ─────────────────────────────────────────────────
MW, MH = 1229, 994
MGLASS = (286, 212, 657, 446)
BIG_ROOTS = (([(350, 836), (220, 860), (170, 920), (96, 936), (30, 972)], 50), ([(340, 748), (190, 780), (130, 850), (70, 876), (22, 926)], 44), ([(300, 700), (180, 694), (120, 740), (60, 744), (18, 782)], 34), ([(380, 890), (330, 926), (270, 950), (210, 986)], 38), ([(520, 900), (490, 940), (430, 956), (396, 986)], 30), ([(650, 905), (640, 944), (668, 962), (660, 990)], 24),
    ([(884, 836), (1010, 862), (1060, 920), (1130, 932), (1200, 970)], 50), ([(892, 748), (1040, 776), (1100, 846), (1160, 870), (1208, 918)], 44), ([(930, 700), (1050, 690), (1112, 732), (1168, 734), (1212, 770)], 34), ([(850, 890), (900, 926), (960, 944), (1010, 984)], 38), ([(740, 900), (770, 940), (820, 952), (850, 986)], 30))
HOLD = [(262, 210), (262, 300), (208, 420), (226, 530), (262, 610), (222, 700)]
SAP = [HOLD, [(1228 - x, y) for x, y in HOLD], [(330, 176), (420, 158), (500, 164)], [(740, 164), (820, 156), (900, 178)]] + [BIG_ROOTS[i][0][1:4] for i in (0, 1, 2, 6, 7, 8)]
BIG_CAPS = [(300, 160, 25, 40, -20), (344, 146, 40, 78, -8), (398, 142, 29, 40, 10), (268, 186, 19, 34, -30), (872, 148, 34, 66, 12), (922, 162, 24, 40, 24), (832, 146, 17, 26, -6), (196, 726, 21, 32, -12), (166, 740, 14, 20, -8), (1046, 716, 17, 28, 10)]


def keys():
    """Seeds in rows. (x, y, wide, lit)"""
    r = random.Random(8); o = []
    for j in range(4):
        n = 12; y = 752 + j * 37; x0, x1 = 342 - j * 11, 887 + j * 11
        for i in range(n): o.append((x0 + (x1 - x0) * i / (n - 1), y, 15.5 + j * .5, r.random() < .15))
    return o


def machine():
    gx, gy, gw, gh = MGLASS; o = [flat(ell(614, 940, 520, 40), INK, 'opacity=".45"')]; tw = "#3a2030"
    # what it has put up, behind: branches and fiddleheads
    back = []
    for p_, w in (([(262, 240), (200, 170), (140, 130), (92, 60)], 24), ([(178, 156), (120, 158), (60, 130), (30, 138)], 13), ([(140, 128), (146, 80), (128, 34)], 11), ([(236, 210), (196, 120), (208, 56)], 14), ([(978, 230), (1050, 168), (1090, 100), (1150, 62)], 24), ([(1062, 150), (1120, 152), (1186, 132)], 13), ([(1084, 108), (1078, 60), (1100, 22)], 11)):
        back.append(limb(p_, w, 4, tw, "#5a3040", None, 4, gap=9))
    for x, y, a in ((60, 131, 200), (34, 138, 160), (102, 76, 250), (130, 40, 285), (206, 62, 260), (150, 86, 330), (112, 157, 90), (1146, 64, 300), (1112, 82, 210), (1184, 132, 20), (1130, 152, 80), (1098, 26, 280), (1080, 70, 200), (1160, 141, 310)): back.append(leaf(x, y, a, 44, 21, EARTH_D, "#6f8f52", 3))
    o.append(at(25, 28, *back, s=.96))
    for x, y, f in ((1010, 214, 1), (226, 300, -1)):
        q = [(0, 0), (30, -40), (44, -92), (30, -128), (2, -132), (-10, -112), (2, -96), (16, -102)]; o.append(at(x, y, limb([(a * f, b) for a, b in q], 13, 5, BARK, BARK_LIT, None, 3.6, side=-f, gap=8)))
    # roots
    for p_, w in BIG_ROOTS:
        o.append(limb(p_, w, 7, BARK, BARK_LIT, None, 4.6, gap=10, belly=4, side=1 if p_[0][0] > p_[-1][0] else -1))
    # the case
    case = curve([(236, 214), (300, 160), (400, 138), (520, 134), (614, 104), (710, 134), (830, 138), (930, 158), (994, 212), (1006, 330), (998, 470), (1012, 590), (984, 700), (880, 726), (614, 734), (350, 726), (246, 702), (220, 590), (232, 470), (224, 330)], True)
    o += [shape(case, BARK, 8), inside(case, flat("M200 100 H330 C270 260 300 420 282 560 C280 640 300 700 330 740 H200Z", BARK_LIT)), inside(case, flat("M330 176 C480 150 740 150 880 170 L870 186 C740 172 480 172 340 194Z", BARK_LIT)),
        cuts(case, [(1010, 200), (1012, 330), (1002, 470), (1018, 600), (985, 710)], (-1, .22), 58, 8, 4.4), cuts(case, [(240, 712), (420, 736), (614, 742), (810, 736), (990, 706)], (.15, -1), 46, 9, 4.4), cuts(case, [(300, 160), (460, 134), (614, 104), (780, 134), (940, 160)], (-.1, 1), 26, 11, 3.6)]
    for x, y, h in ((250, 300, 60), (262, 440, 90), (246, 590, 70), (978, 270, 70), (972, 520, 80)): o.append(line(ell(x, y, 7, h * .32) + "M%d %d q-16 -30 -2 -%d M%d %d q14 30 2 %d" % (x - 4, y - h * .3, h * .6, x + 4, y + h * .3, h * .6), 2.6))
    # two old roots holding it, crossing at the sides
    for f in (1, -1):
        m = lambda q: [(614 + (x - 614) * f, y) for x, y in q]
        o.append(limb(m([(286, 176), (226, 220), (210, 330), (244, 440), (210, 560), (236, 668), (298, 716)]), 40, 34, BARK, BARK_LIT if f > 0 else None, None, 5, side=-1 * f if f > 0 else 1, gap=11, belly=8)); o.append(limb(m([(262, 210), (262, 300), (208, 420), (226, 530), (262, 610), (222, 700), (190, 760)]), 25, 20, BARK, BARK_LIT if f > 0 else None, None, 4.4, side=-1 if f > 0 else 1, gap=10, belly=5))
    # the glass, and the lip round it
    q = lambda g: curve([(gx - g, gy + 40 - g), (gx + 44 - g * .4, gy - g), (gx + gw * .5, gy - 7 - g), (gx + gw - 44 + g * .4, gy - g), (gx + gw + g, gy + 40 - g), (gx + gw + 7 + g, gy + gh * .5), (gx + gw + g, gy + gh - 40 + g), (gx + gw - 44 + g * .4, gy + gh + g), (gx + gw * .5, gy + gh + 7 + g), (gx + 44 - g * .4, gy + gh + g), (gx - g, gy + gh - 40 + g), (gx - 7 - g, gy + gh * .5)], True)
    o += [shape(q(20), "#1f3a34", 6), inside(q(20), flat(box(gx - 40, gy - 40, 60, gh + 80), "#3c6354"), cuts(q(20), [(gx - 20, gy - 24), (gx + gw + 20, gy - 24)], (.1, 1), 22, 9, 3.4), cuts(q(20), [(gx + gw + 26, gy - 20), (gx + gw + 26, gy + gh + 20)], (-1, .1), 26, 9, 3.8)), shape(q(4), "#04110f", 6), line(q(9), 2.6, "#4fd0a4")]
    # the eye over it, in a moon
    ex, ey = 614, 134; o += [rays(ex, ey, 58, 5, 20, INK), rays(ex, ey, 52, 5, 20, OCHRE_D), dot(ex, ey, 41, "#241030", 4), moon(ex + 3, ey, 36, RIM, 3.4, 180, 1.24)]
    q_ = at(ex + 8, ey, shape("M-27 0 C-13 -18 12 -18 25 0 C12 15 -13 15 -27 0Z", PAPER, 3.6), dot(0, 0, 9.5, LIVING, 3), dot(0, 0, 3.8, INK)); o.append(q_)
    # what holds the keys: a tongue of the same wood, with a mouth's edge
    k = "M306 712 C420 730 808 730 922 712 L966 880 C940 912 860 918 614 920 C368 918 288 912 262 880Z"; o += [shape(k, BARK, 7.5), inside(k, flat("M260 700 H338 C320 780 306 850 300 930 H240Z", BARK_LIT)), cuts(k, [(922, 712), (970, 890)], (-1, .05), 52, 9, 4.4), cuts(k, [(264, 912), (614, 926), (966, 912)], (.1, -1), 20, 9, 4), line("M330 732 C450 746 780 746 898 732", 3)]
    for x, y, r, lit in keys(): c = LIVING if lit else BONE; o += [flat(ell(x + 2, y + 5, r + 1, r * .86), INK), shape(ell(x, y, r, r * .84), c, 3.6), inside(ell(x, y, r, r * .84), flat(ell(x - 4, y - 5, r, r * .84), "#e4ecc4" if not lit else "#c8ffe8")), at("%.1f" % x, "%.1f" % y, line(SIGNS[int(x * 3 + y) % 12], 3.4, "#3a3430"), s=.62)]
    o += [shape("M392 893 h444 c12 0 12 17 0 17 h-444 c-12 0 -12 -17 0 -17z", BONE, 3.4)]
    # moss where it is damp
    r = random.Random(2)
    for x, y, n in ((330, 158, 7), (892, 158, 7), (246, 700, 6), (982, 700, 6), (470, 730, 4), (770, 730, 4), (300, 896, 5), (930, 896, 5)):
        for i in range(n): a = x + (i - n / 2) * 15 + r.uniform(-4, 4); h = r.uniform(8, 14); o.append(shape("M%.1f %.1f q2 -%.1f 10 -%.1f q9 1 10 %.1fz" % (a, y + 6, h, h, h), EARTH_D if i % 2 else "#3f6233", 2.8))
    for c in BIG_CAPS: o.append(cap(*c, stalk="#6d9a80", lw=4))
    # somebody has come to the light
    o.append(at(1010, 236, moth(0, 0, 1.16, INK), moth(0, 0, 1.0, "#8a4a3a", RIM), r=24))
    for p_ in SAP: o.append(brush(p_, 5.5, 1.4, INK)); o.append(brush(p_, 3, .8, LIVING))
    return o


def shine():
    o = [flat(box(0, 0, MW, MH), "#000")]
    for x, y, r, h, lean in BIG_CAPS:
        tx, ty = x + lean, y - h; o += [glow(tx, ty, min(r * 2.6, ty), LIVING, .75), flat("M%.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1fZ" % (tx - r * .9, ty + r * .2, tx - r * .85, ty - r * .95, tx + r * .85, ty - r * .95, tx + r * .9, ty + r * .2), "#7dffd0")]
    for p_ in SAP: o += [brush(p_, 16, 5, "#0d4a38"), brush(p_, 4.5, 1.2, "#a6ffdc")]
    for x, y, r, lit in keys():
        if lit: o += [glow(x, y, r * 2.4, LIVING, .7)]
    gx, gy, gw, gh = MGLASS; o += [glow(622, 134, 34, LIVING, .5), flat("M%d %d h%d v%d h-%dz" % (gx - 6, gy - 6, gw + 12, gh + 12, gw + 12), "#000")]
    o.append(line(curve([(gx - 14, gy + 26), (gx + 40, gy - 14), (gx + gw / 2, gy - 21), (gx + gw - 40, gy - 14), (gx + gw + 14, gy + 26), (gx + gw + 21, gy + gh / 2), (gx + gw + 14, gy + gh - 26), (gx + gw - 40, gy + gh + 14), (gx + gw / 2, gy + gh + 21), (gx + 40, gy + gh + 14), (gx - 14, gy + gh - 26), (gx - 21, gy + gh / 2)], True), 3, "#2f9c80"))
    return o


def make_minitel(root):
    save([("room/minitel_front", machine(), MW, MH, True, 4.0), ("room/minitel_glow", shine(), MW, MH, False, 4.0)], 1, 90, root)
    gx, gy, gw, gh = MGLASS; L["minitel_front"] = {"size": [MW, MH], "glass": [round(gx / MW, 4), round(gy / MH, 4), round(gw / MW, 4), round(gh / MH, 4)]}


# ── keeping what was measured ────────────────────────────────────────────
def part(v): return [round(a / (1280 if i % 2 == 0 else 720), 4) for i, a in enumerate(v)]


def write_layout(root):
    p = os.path.join(root, "room", "layout.json"); lay = json.load(open(p)) if os.path.exists(p) else {}
    for k in ("cup_scale", "metre", "lamp", "hook_scale"): lay.pop(k, None)      # nothing reads them
    for k, v in L.items():
        if k in ("table_far", "deck_up"): lay[k] = round(v / 720, 4)
        elif k == "deck_quad": lay[k] = [part(q) for q in v]
        elif k in ("spots", "sprites"): lay.setdefault(k, {}).update({n: part(q) for n, q in v.items()})
        elif k == "minitel_front": lay[k] = v
        else: lay[k] = part(v)
    os.makedirs(os.path.dirname(p), exist_ok=True); json.dump(lay, open(p, "w"), indent=1, sort_keys=True)


def main():
    a = sys.argv[1:]; root = OUT
    if "--to" in a: i = a.index("--to"); root = a[i + 1]; del a[i:i + 2]
    want = a or ["table", "door", "wall", "sprites", "minitel"]
    for v in want:
        if v in ("table", "door", "wall"):
            for name, (o, clear) in globals()["view_" + v]().items():
                s = svg(o, PW, PH, 2.6, view=VIEW)
                if not clear: s = s.replace("<defs>", '<rect x="%d" y="%d" width="%d" height="%d" fill="#000"/><defs>' % (X0, Y0, PW, PH), 1)
                save([("room/%s_%s" % (v, name), s, PW, PH, clear)], SCALE, 88, root)
        else: globals()["make_" + v](root)
    write_layout(root)


if __name__ == "__main__": main()
