"""The sixteen arcana, and the figures they share with readers.py: a face, a profile,
a hand, a lion, a bull. The great cards: a tarot figure each, in front of its light.

    python cards_b.py [slug ...] [--to DIR]     writes assets/art/card/<slug>.webp

Drawn on 384 x 288 and saved at twice that. In a hand a card is about 110 pixels wide,
so one unit is a third of a pixel: a line under 2.5 is texture, not drawing."""
import re, sys
from ink import *
from ink import _id, _corners, PEN
import cards_a, folk
W, H = 384, 288
BONE, STONE, ASH = "#d9c394", "#8d7a86", "#4a3550"            # paper in shadow; cloth and hair that are neither lit nor dark
HAIR, HAIR_D = "#7a3420", "#2a1220"
GROUND = {"fire": (FIRE_D, FIRE), "water": (WATER_D, WATER), "earth": (EARTH_D, EARTH), "air": (AIR_D, AIR), None: (PLUM, WINE)}


# ---- the pen
def sm(pts, close=True):
    """A soft line through the points. A third member makes that point a corner."""
    n = len(pts); d = "M%.1f %.1f" % pts[0][:2]
    def tan(i):
        if len(pts[i % n]) > 2 or (not close and i in (0, n - 1)): return (0, 0)
        a, b = pts[(i - 1) % n], pts[(i + 1) % n]; return ((b[0] - a[0]) / 6, (b[1] - a[1]) / 6)
    for i in range(n if close else n - 1):
        p, q = pts[i], pts[(i + 1) % n]; t, u = tan(i), tan((i + 1) % n)
        d += " C%.1f %.1f %.1f %.1f %.1f %.1f" % (p[0] + t[0], p[1] + t[1], q[0] - u[0], q[1] - u[1], q[0], q[1])
    return d + ("Z" if close else "")
def pl(pts, close=True): return "M" + " L".join("%.1f %.1f" % p[:2] for p in pts) + ("Z" if close else "")
def flip(pts): return [(-p[0],) + tuple(p[1:]) for p in pts]
def both(pts): return sm(pts + flip(pts)[::-1])               # the right half of something that faces us, top to bottom
def put(P, x, y, s, r): t = math.radians(r); return [(x + s * (p[0] * math.cos(t) - p[1] * math.sin(t)), y + s * (p[0] * math.sin(t) + p[1] * math.cos(t))) + tuple(p[2:]) for p in P]
def pair(*s): return "".join(s) + '<g transform="scale(-1 1)">' + "".join(s) + "</g>"
def lit(d, col, dark, shadow, w=4.5, band="", detail="", gap=5.5):
    """Lit from the left: a flat, what is in shadow, the hatching between, and the line over all of it."""
    return flat(d, col) + inside(d, detail if not dark else "", flat(shadow, dark or col), gouge(band, 38, gap * 1.15, 3.0) if band else "", detail if dark else "") + line(d, w)
def limb(parts, col, w=4.5, ink=INK):
    """Fingers and arms: strokes that run into each other, with one outline round them all."""
    return "".join(line(d, k + 2 * w, ink) for d, k in parts) + "".join(line(d, k, col) for d, k in parts)
def sleeve(d, k, col, dark, w=4.5, gap=5.5, into=None):
    """An arm in cloth: a limb with its far side in shadow and the cuts between. `into`: the
    colour of the body it grows from, which closes the seam where it starts."""
    o = lambda q: 'transform="translate(%.1f %.1f)"' % (k * q, k * q * .5); pts = [(x + k * .14, y + k * .07) for x, y in _corners(d)[0]]
    m = _id(); return line(d, k + 2 * w) + line(d, k, col) + '<mask id="%s" maskUnits="userSpaceOnUse" x="-99" y="-99" width="700" height="600">%s</mask><g mask="url(#%s)">%s%s</g>' % (m, line(d, k, "#fff"), m, line(d, k * .5, dark, o(.36)), '<mask id="%sb" maskUnits="userSpaceOnUse" x="-99" y="-99" width="700" height="600">%s</mask><g mask="url(#%sb)">%s</g>' % (m, line(d, k * .5, "#fff", o(.14)), m, cuts(pts, k * .34, gap * 1.1, 3.0, 218))) + (dot(*d[1:].split("C")[0].split(), k * .5 + w + 1.8, into) if into else "")
def gold(d, k=5, col=AIR, w=3.2): return line(d, k + 2 * w, INK) + line(d, k, col)


# ---- the light behind them
def ground(el, x=192, y=140, r=88, disc=GLOW, n=22, far=1.0):
    """Night in the corners, the element cut in two rings of rays, and the lamp."""
    D, E = GROUND[el]; o = [flat("M0 0H384V288H0Z", NIGHT), rays(x, y, r * 2.18 * far, 9, n + 8, D), rays(x, y, r * 1.58 * far, 9, n, E)]
    for i in range(2 * n): t = math.pi * (i + .5) / n; a, b = r + 9, r + (17 if i % 2 else 25); o.append(line("M%.1f %.1fL%.1f %.1f" % (x + a * math.cos(t), y + a * math.sin(t), x + b * math.cos(t), y + b * math.sin(t)), 2.2))
    return o + [dot(x, y, r, disc, 3.6), dot(x, y, r - 7, "none", 1.6)]
def stars(*p): return "".join(star(x, y, s) for x, y, s in p)
def knot(x, y, k=1.0, col=GLOW): return at(x, y, gold("M0 0C-14 -20 -44 -18 -44 0C-44 18 -14 20 0 0C14 -20 44 -18 44 0C44 18 14 20 0 0Z", 6.5, col, 3.8), s=k)


# ---- people. Face to us: 0,0 between the cheekbones, 214 high; the shoulders below it.
FACE = "M-84 -35C-88 -83 -50 -107 0 -107C50 -107 88 -83 84 -35C84 11 72 51 50 77C32 99 16 107 0 107C-16 107 -32 99 -50 77C-72 51 -84 11 -84 -35Z"
JAW = "M-86 -35C-90 -83 -50 -107 0 -107C50 -107 90 -83 86 -35C86 11 82 44 66 74C46 104 24 112 0 112C-24 112 -46 104 -66 74C-82 44 -86 11 -86 -35Z"
def face(skin=FLESH, dark=DUSK, w=7, d=FACE, lids=.35, look=0, old=False, lip=FIRE, blush=True, white=PAPER, frown=0, mouth=0, glow=True):
    """A court card's: heavy lids, a long nose, tired and kind. `lids` 0 open to 1 closed."""
    dk = "M90 -121L30 -93C20 -61 20 -43 22 -21C26 3 30 21 24 33C18 41 26 51 24 65C22 81 12 95 0 116L130 119Z"
    bd = "M30 -93C8 -61 6 -43 10 -21C12 3 16 21 10 33C0 45 10 51 6 65C2 81 -8 95 -26 114L4 116C14 95 24 81 26 65C28 51 20 41 26 33C32 21 28 3 24 -21C22 -43 22 -61 34 -93Z"
    o = [flat(d, skin), inside(d, flat(dk, dark), hatch(bd, 38, 7, 3), hatch("M-90 20C-74 60 -56 80 -34 100L-90 110Z", 38, 7, 2.6), line("M80 -90C90 -40 84 20 50 76", 8, RIM) if glow else "", flat(ell(-52, 30, 18, 12), FIRE, 'opacity=".45"') if blush else ""), line(d, w)]
    for s in (-1, 1):
        q = lambda x, y: "%s %s" % (s * x, y); top = -31 + 20 * lids
        if lids >= 1: o.append(line("M%sC%s %s %s" % (q(16, -14), q(28, -3), q(48, -3), q(62, -14)), w)); continue
        e = "M%sC%s %s %sC%s %s %sZ" % (q(16, -13), q(28, top), q(48, top), q(62, -11), q(48, 0), q(28, 1), q(16, -13))
        o += [flat(e, white if s < 0 else GLOW), inside(e, dot(s * 39 + look, -13, 10.5, INK)), line(e, w * .55), line("M%sC%s %s %s" % (q(15, -14), q(28, top - 2), q(48, top - 3), q(66, -14)), w)]
        if lids > .2: o.append(line("M%sC%s %s %s" % (q(20, top - 5), q(32, top - 13), q(48, top - 12), q(60, top - 4)), w * .4))
    for s in (-1, 1):
        o.append(line("M%s %sC%s %s %s %s %s %s" % (s * 15, -39 + frown, s * 28, -50, s * 46, -49, s * 62, -36 - frown * .5), w * 1.25))
        if old: o += [line("M%s 8C%s 14 %s 14 %s 8" % (s * 24, s * 34, s * 44, s * 54), w * .45), line("M%s 40C%s 48 %s 56 %s 64" % (s * 28, s * 36, s * 38, s * 38), w * .5), line("M%s -72C%s -78 %s -78 0 -73" % (s * 40, s * 26, s * 12), w * .45)]
    m = mouth
    return "".join(o + [line("M-14 -33C-12 -5 -16 15 -24 29C-20 39 -8 35 0 40C8 35 20 39 24 33", w * .8), flat("M-20 66C-10 77 10 77 20 66C12 68 -12 68 -20 66Z", lip), line("M-27 %sC-14 60 -6 59 0 62C6 59 14 60 27 %s" % (65 - m, 65 - m), w * .8)])
# ---- who they are. The people at the table are cut in folk.py; the great figures are cut by
# the same hand, or they are one mask in fourteen hats. Same measures: eyes at 226, chin at 350.
class Figure(folk.Face):
    """`shape` is the right half of the outline from the crown down, as there."""
    shape = [(0, 130), (46, 134), (80, 164), (85, 206), (81, 250), (66, 296), (42, 330), (18, 348), (0, 350)]
    ex, ey, ew, eh, tilt = 39, 227, 21, 14, 2; my, mw = 311, 24; ny = 283; brow_w = 8.0; blush = .6; heavy = .10; mood = .5


class Magician(Figure):
    """Young, narrow, quick: one eyebrow already knows."""
    skin, dusk, deep = "#e8b27c", "#6a2f3c", "#3c1830"
    shape = [(0, 130), (44, 134), (74, 162), (78, 206), (74, 248), (60, 292), (36, 334), (14, 354), (0, 357)]
    brow = [(12, 210), (30, 194), (58, 196)]; brow_w = 9; iris = "#2f4a2a"; ex, ew, tilt = 37, 21, 5; nw, nb = 13, 6; mw = 23; low = 6; lip = "#b8433a"; heavy = .25
class Priestess(Figure):
    """She heard you before you knocked. Pale, long, the lids almost down."""
    skin = "#f6dcb4"; shape = [(0, 130), (42, 134), (72, 164), (78, 206), (76, 250), (64, 296), (40, 332), (18, 350), (0, 353)]
    brow = [(14, 204), (34, 194), (60, 202)]; brow_w = 5.5; heavy = .72; ew = 22; iris = "#1a3058"; nw, nb = 12, 5; mw, up, low = 19, 6, 8; lip = "#a8485a"; blush = .35; lash = 1
class Empress(Figure):
    """Full, warm and brown, and in no hurry at all."""
    skin, dusk, deep = "#b9754a", "#5c2434", "#32122a"
    shape = [(0, 130), (52, 134), (86, 166), (92, 212), (89, 256), (76, 302), (50, 334), (22, 348), (0, 350)]
    brow = [(14, 208), (34, 196), (62, 206)]; iris = "#3a1c12"; ew, eh = 23, 15; ny, nw, nb = 284, 19, 7; mw, up, low = 26, 9, 12; lip = "#b8332e"; blush = .8; heavy = .2; lash = 2
class Emperor(Figure):
    """A block of a man who has not slept since the crown."""
    skin = "#eab98a"; shape = [(0, 126), (54, 130), (86, 158), (92, 206), (92, 256), (88, 304), (64, 342), (30, 354), (0, 356)]
    brow = [(10, 214), (34, 200), (68, 206)]; brow_w, brow_c, brow_r = 12, PAPER, 7; heavy, bag, lines = .15, 1.0, .9; iris = "#5a6a78"; ew = 19; nw, nb, hook = 20, 9, 2; blush = .4; mood = 0
class Pope(Figure):
    """Dry and kind, and older than the chair."""
    skin = "#f0cfa0"; shape = [(0, 128), (44, 132), (74, 162), (78, 206), (70, 248), (64, 290), (44, 330), (20, 350), (0, 354)]
    brow = [(14, 206), (34, 196), (60, 208)]; brow_w, brow_c, brow_r = 9, PAPER, 6; heavy, bag, lines = .35, .9, 1.0; iris = "#4a3a2a"; ew = 18; nw, nb, hook = 14, 7, 5; ny = 288; blush = .3; tilt = -3
class King(Figure):
    """The chariot's. Nineteen, square, and he will not look at the horses."""
    skin = "#f0bf8a"; shape = [(0, 128), (50, 132), (82, 160), (86, 206), (85, 254), (80, 300), (58, 338), (28, 350), (0, 352)]
    brow = [(12, 212), (34, 204), (64, 206)]; brow_w, brow_c = 10, "#5a3414"; iris = "#2f5f94"; heavy = .05; nw, nb = 16, 8; mw, up, low = 25, 4, 6; mood = 0
class Strong(Figure):
    """Strength is a dark, quiet girl, and she smiles, because it is only a lion."""
    skin, dusk, deep = "#8a4e34", "#451c30", "#260d22"
    shape = [(0, 130), (48, 134), (80, 164), (84, 208), (80, 252), (66, 298), (42, 332), (18, 346), (0, 348)]
    brow = [(14, 206), (34, 193), (60, 202)]; iris = "#2a120c"; ew, eh, tilt = 22, 14, 4; ny, nw = 285, 19; mw, up, low = 26, 9, 11; lip = "#a8332f"; blush = .5; mood = 1; heavy = .3; lash = 1
class Hermit(Figure):
    """All bone and lids: he has been looking at one small flame."""
    skin, dusk, deep = "#cf9a6a", "#5a2836", "#301428"
    shape = [(0, 128), (44, 132), (72, 162), (76, 206), (64, 252), (60, 296), (40, 334), (18, 352), (0, 356)]
    brow = [(10, 210), (32, 198), (62, 214)]; brow_w, brow_c, brow_r = 12, PAPER, 7; heavy, bag, lines = .5, 1.2, 1.0; iris = "#3a4a5a"; ew = 18; nw, nb, hook = 17, 8, 7; ny = 290; blush = .2
class Devil(Figure):
    """Handsome, bored, and lilac."""
    skin, dusk, deep = "#cdb6c4", "#5a4060", "#34203c"
    shape = [(0, 128), (46, 132), (80, 160), (84, 204), (72, 250), (56, 296), (34, 336), (14, 358), (0, 362)]
    brow = [(8, 216), (32, 198), (66, 184)]; brow_w = 10; iris = "#e0a23a"; tilt, heavy = 7, .25; ew = 22; nw, nb, hook = 15, 7, 3; mw, up, low = 28, 7, 8; blush = 0; mood = 1
class Star(Figure):
    skin, dusk, deep = "#a8663f", "#54202f", "#2e1026"; iris = "#2a120c"; heavy = .5; mw, up, low = 24, 8, 10; nw = 17; blush = .5; brow = [(14, 206), (34, 195), (60, 204)]
class Dancer(Figure):
    skin = "#e2a672"; iris = "#3a2a1a"; mood = 1; mw, up, low = 28, 7, 9; heavy = .05; blush = .8; lash = 1; brow = [(14, 204), (34, 191), (60, 201)]


def who(F, w=7, m=None, shut=False, fat=1.55, under="", over=""):
    """`F`, with 0,0 between the cheekbones like everything else here."""
    keep, PEN[0], folk.W = folk.W, fat, w; f = F(); o = f.draw(f.mood if m is None else m, shut, under, over); folk.W, PEN[0] = keep, 1.0; return at(0, -240, o)


NECK = "M-38 62C-34 111 -40 133 -56 147L56 147C42 133 36 111 38 62Z"
BODY = "M-52 135C-100 151 -170 161 -200 201C-216 225 -226 280 -230 520L230 520C226 280 216 225 200 201C170 161 100 151 52 135C36 161 -36 161 -52 135Z"
def neck(skin=FLESH, dark=DUSK, w=7): return lit(NECK, skin, dark, "M-40 77C-28 125 0 135 0 149L60 149V60Z", w, "M-44 78C-36 129 -18 135 -10 149L10 145L0 99Z", gap=7)
def body(col, dark, w=7, d=BODY, detail=""): return lit(d, col, dark, "M-40 129C0 189 0 249 -10 520L300 520V120Z", w, "M-56 129C-12 189 -14 249 -34 520L4 520L14 139Z", detail, gap=7) + line("M54 137C102 153 166 163 196 203", 5, RIM)
def locks(d, col=HAIR, dark=HAIR_D, w=7, half="M20 -200H300V600H20C30 300 30 100 20 -200Z", strands=()): return flat(d, col) + inside(d, flat(half, dark), *[line(s, 3.2, INK) for s in strands]) + line(d, w)
SIDE_EYE = "M16 -21C26 -34 40 -34 48 -29C48 -23 45 -18 41 -16C32 -14 24 -16 16 -21Z"
def side(skin=FLESH, dark=DUSK, w=7, shut=False, lip=FIRE, shadow=True, neck_=True, white=PAPER):
    """A profile that looks to the right, 0,0 at the ear, about 200 high. The hair is put on after."""
    d = "M-50 -80C-20 -112 36 -108 46 -70C50 -56 46 -44 46 -36C50 -26 72 0 80 16C82 24 72 28 62 28C60 34 70 38 68 44C64 48 58 48 56 49C62 51 66 56 62 62C56 68 54 70 58 80C60 94 44 102 28 98C16 96 8 92 0 84C-6 100 -4 120 6 150L-74 150C-66 110 -84 30 -78 -10C-76 -40 -66 -66 -50 -80Z"
    s = "M-90 -110H-20C-34 -40 -20 20 -8 60C6 88 30 90 60 88L40 108L4 96C2 120 4 140 14 156L-90 156Z"
    return "".join([flat(d, skin), inside(d, flat(s, dark) + hatch("M-20 -110H-2C-16 -40 -2 20 12 54C24 76 40 80 64 78L60 90C30 92 6 88 -8 60C-20 20 -34 -40 -20 -110Z", 38, 7, 3) if shadow else "", flat(ell(30, 34, 14, 10), FIRE, 'opacity=".45"')), line(d, w),
        line("M18 -24C28 -16 40 -16 48 -22", w * .8) if shut else flat(SIDE_EYE, white) + inside(SIDE_EYE, dot(41, -26, 9, INK), dot(43, -29, 2.4, white)) + line(SIDE_EYE, w * .45) + line("M14 -21C24 -35 38 -36 50 -31", w), line("M12 -44C22 -58 40 -58 50 -48", w * 1.2), line("M52 24C48 20 46 26 50 30", w * .6), flat("M56 49C62 51 66 56 62 60C58 62 48 56 44 48ZM68 44C64 48 56 49 44 48C52 40 62 38 68 44Z", lip), line("M42 48C50 50 56 49 64 47", w * .6)])
def hand(kind="open", skin=FLESH, dark=DUSK, w=4.5, cut=True):
    """About 70 high, the wrist at 0,0 and the fingers up. A left hand; flip it for the other."""
    L = lambda *a: [("M%s %sC%s %s %s %s %s %s" % q[:8], q[8]) for q in a]
    F = {"open": L((-10, -26, -20, -44, -22, -54, -22, -62, 9.5), (-3, -30, -7, -52, -8, -64, -7, -74, 10), (5, -30, 6, -52, 8, -64, 10, -73, 10), (12, -26, 17, -42, 22, -50, 26, -58, 9), (12, -12, 24, -18, 30, -24, 36, -32, 9.5)),
         "bless": L((-9, -26, -15, -30, -14, -20, -8, -18, 10), (0, -28, -5, -34, -4, -22, 0, -18, 10), (5, -30, 5, -52, 5, -64, 5, -74, 10.5), (13, -26, 17, -46, 19, -56, 21, -66, 10), (10, -8, 14, -18, 8, -22, 0, -17, 9.5)),
         "point": L((-9, -24, -17, -28, -17, -18, -9, -16, 10), (-2, -26, -9, -32, -8, -20, -2, -16, 10), (6, -26, 0, -34, 0, -20, 6, -16, 10), (12, -24, 15, -46, 17, -58, 18, -70, 10), (11, -10, 22, -14, 26, -18, 28, -26, 9)),
         "hold": L((-10, -10, 4, -8, 14, -8, 22, -9, 10), (-10, -20, 4, -18, 14, -18, 23, -19, 10), (-10, -30, 4, -28, 14, -28, 22, -29, 10), (-9, -39, 4, -38, 12, -38, 19, -38, 9.5))}[kind]
    palm = [("M0 8C0 0 0 -8 1 -16", 30)] if kind != "hold" else [("M-4 8C-6 0 -8 -14 -7 -30", 24)]
    if kind == "hold": o = limb(palm, skin, w) + "".join(limb([f], skin, w * .7) for f in F)
    else: o = limb(palm + F, skin, w) + ("".join(line(f[0], f[1], skin) for f in F[:0]))
    if kind in ("bless", "point"): o += "".join(limb([f], skin, w * .6) for f in F if f[0].split()[-1] in ("-18", "-16", "-17"))
    if cut and kind == "open": o += hatch("M-16 8V-20L-4 -16L2 8Z", 38, 5, 1.8) + line("M-10 -8C-2 -4 6 -8 10 -18", 2.2)
    return o
def veins(x, y, L, n, k=1.0, col=AIR, back=INK):
    """An ear of wheat, or a sprig: a stalk and what grows in pairs on it. Up from x,y."""
    o = line("M0 0V%s" % -L, 7.5, INK) + line("M0 0V%s" % -L, 2.6, col)
    for i in range(n): o += "".join(shape("M0 %sq%s -4 %s -19q%s 2 %s 19Z" % (-L + i * 11 + 9, z * 9, z * 11, -z * 9, -z * 11), col, 2.6) for z in (-1, 1))
    return at(x, y, o + shape("M0 %sq-6 -9 0 -20q6 11 0 20Z" % (-L + 4), col, 2.6), s=k)


# ---- beasts, face to us, about 200 high
def lion(w=6, col=AIR, mane=RUST, dark=FIRE_D, inner=AMBER):
    """Two rows of flames for a mane; a broad nose; and eyes that are only eyes."""
    fl = lambda n, r, l, off: "M" + "L".join("%.1f %.1fQ%.1f %.1f %.1f %.1f" % (r * math.sin(t), -r * math.cos(t), (r + l * .5) * math.sin(t + .02), -(r + l * .5) * math.cos(t + .02), (r + l) * math.sin(t + .20), -(r + l) * math.cos(t + .20)) for t in [2 * math.pi * (i + off) / n for i in range(n)]) + "Z"
    M, M2 = fl(18, 90, 40, 0), fl(16, 72, 30, .5); half = "M12 -160H180V180H12Z"
    f = both([(0, -70), (34, -66), (60, -40), (60, 0), (50, 34), (40, 66), (20, 82), (0, 84)])
    o = [flat(M, mane), inside(M, flat(half, dark)), line(M, w), flat(M2, inner), inside(M2, flat(half, RUST if inner == AMBER else FIRE_D), hatch("M-10 -160H24V180H-10Z", 38, 6, 2.4)), line(M2, w * .7), pair(shape(sm([(42, -58), (60, -82), (80, -68), (72, -42)]), col, w * .8), flat(sm([(54, -58), (62, -70), (72, -62), (66, -48)]), WINE))]
    o += [flat(f, col), inside(f, flat("M14 -80C10 -30 24 10 8 40C4 60 8 80 0 100H100V-80Z", AIR_D), hatch("M-6 -80C-8 -30 8 10 -8 40C-12 60 -8 80 -12 100H4C8 80 4 60 10 40C24 10 10 -30 16 -80Z", 38, 6, 2.4)), line(f, w)]
    mz = both([(0, 18), (24, 20), (38, 38), (30, 58), (10, 62), (0, 56)])
    o += [flat(mz, PAPER), inside(mz, flat("M4 0H60V90H4Z", BONE), hatch("M0 0H14V90H0Z", 38, 5, 2)), line(mz, w * .8), pair(line("M10 -20C14 0 14 8 16 20", w * .7), line("M8 -52C10 -44 10 -38 8 -30", w * .6), line("M20 -33C32 -46 48 -44 54 -30", w * 1.1)), shape("M-17 12C-8 7 8 7 17 12C14 26 6 32 0 34C-6 32 -14 26 -17 12Z", WINE, w * .8), line("M0 34V48C-6 58 -18 58 -26 50M0 48C6 58 18 58 26 50", w * .8)]
    for s in (-1, 1): e = "M%s -18C%s -30 %s -31 %s -22C%s -13 %s -12 %s -18Z" % (s * 16, s * 24, s * 40, s * 50, s * 40, s * 26, s * 16); o += [flat(e, PAPER), inside(e, dot(s * 33, -22, 7.5, INK)), line(e, w * .6), line("M%s -19C%s -31 %s -32 %s -23" % (s * 14, s * 24, s * 40, s * 53), w)]
    return "".join(o + [pair("".join(dot(x, y, 2, INK) for x, y in ((14, 44), (22, 40), (24, 48))))])


# ---- the cards
def frame(): return line("M9 9H375V279H9Z", 2.6, AIR) + "".join(flat("M%s %sh%sl%s %sZ" % (x, y, a * 26, -a * 26, b * 26), AIR) + flat("M%s %sh%sl%s %sZ" % (x + a * 3, y + b * 3, a * 14, -a * 14, b * 14), NIGHT) for x, y, a, b in ((9, 9, 1, 1), (375, 9, -1, 1), (9, 279, 1, -1), (375, 279, -1, -1)))
def crown(y=-88, h=70, col=AIR, jewels=(FIRE, WATER, FIRE), pts=5, wide=80):
    x = lambda i: -wide * 1.12 + i * 2.24 * wide / (pts - 1); p = []
    for i in range(pts): p += [(x(i), y - h - (14 if i == pts // 2 else 0))] + ([(x(i) + 1.12 * wide / (pts - 1), y - h * .45)] if i < pts - 1 else [])
    d = pl([(-wide, y)] + p + [(wide, y)]); o = flat(d, col) + inside(d, flat("M10 -300H200V0H10Z", AIR_D), hatch("M-14 -300H18V0H-14Z", 38, 7, 3)) + line(d, 7) + shape("M%s %sC-40 %s 40 %s %s %sL%s %sC40 %s -40 %s %s %sZ" % (-wide, y, y + 8, y + 8, wide, y, wide * 1.02, y - 20, y - 12, y - 12, -wide * 1.02, y - 20), col, 6)
    return o + "".join(dot(x(i), y - h - (14 if i == pts // 2 else 0), 8, GLOW, 5) for i in range(pts)) + "".join(dot(-44 + 44 * i, y - 6 + (3 if i == 1 else 0), 7, c, 4) for i, c in enumerate(jewels))


def the_magician():
    fig = [neck(Magician.skin, Magician.dusk), body(FIRE, FIRE_D, detail=flat("M-54 130L0 330L54 130Z", PAPER) + hatch("M0 150L0 330L54 130Z", 38, 7, 3) + line("M-56 134L0 330L56 134", 6)), locks("M0 -130C-90 -130 -112 -60 -104 30C-104 60 -96 80 -84 84L-70 20L70 20L84 84C96 80 104 60 104 30C112 -60 90 -130 0 -130Z", "#3a2030", INK), who(Magician), locks("M0 -126C-60 -130 -100 -90 -98 -20C-88 -40 -84 -60 -60 -74C-30 -84 20 -84 60 -74C84 -60 88 -40 98 -20C100 -90 60 -130 0 -126Z", "#3a2030", INK), line("M-88 -58C-40 -80 40 -80 88 -58", 17), line("M-88 -58C-40 -80 40 -80 88 -58", 6, AIR)]
    tb = "M-4 242H388V292H-4Z"; cuff = lambda d: line(d, 13) + line(d, 5.5, AIR)
    return ground("air", 192, 112, 92) + [frame(), stars((36, 44, .9), (344, 60, .9), (324, 124, .6)), at(192, 118, *fig, s=.5), sleeve("M136 234C104 238 62 234 54 206C50 186 60 158 70 140", 34, FIRE, FIRE_D, into=FIRE), sleeve("M250 236C274 214 316 186 326 206C330 214 329 218 329 224", 32, FIRE, FIRE_D, into=FIRE_D),         gold("M108 34L70 116", 5, PAPER), star(110, 32, 1.6, "#fff0c0"), at(74, 124, hand("hold", Magician.skin), r=20, s=.95), cuff("M52 134L92 146"), lit(tb, "#7a3426", WINE, "M200 230H400V300H200Z", 4.5, "M170 230H214V300H170Z"), line("M0 254H384", 3), line("M0 250H384", 3, AIR), at(327, 230, hand("point", Magician.skin), r=184, s=.86), cuff("M309 224L347 226"),
        at(66, 252, shape("M-20 -36H20C20 -14 12 -8 4 -6V8H14V14H-14V8H-4V-6C-12 -8 -20 -14 -20 -36Z", AIR, 4.2), hatch("M4 -34H20C18 -14 10 -8 4 -6Z", 38, 4.5, 2)), at(122, 262, dot(0, 0, 18, AIR, 4.2), star(0, 0, 1.05, INK)), at(224, 264, shape("M-44 -5H16L32 0L16 5H-44Z", PAPER, 3.6), shape("M-50 -14H-44V14H-50Z", AIR, 3.2), line("M-66 0H-50", 10), line("M-66 0H-50", 4, AIR)), knot(192, 28, .78)]


def the_high_priestess():
    def pillar(x, c, c2, l): return at(x, 0, lit("M-26 34H26V292H-26Z", c, c2, "M4 0H40V300H4Z", 4.5, "M-6 0H12V300H-6Z"), "".join(line("M%s 60V288" % q, 2.4, l) for q in (-13, 13)), shape("M-36 22H36L28 46H-28Z", AIR, 4.2), shape("M-32 6H32V22H-32Z", AIR, 4.2), "".join(line("M%s 24q5 9 0 18" % q, 2.4) for q in (-18, -6, 6, 18)))
    veil = both([(0, -130), (60, -122), (108, -70), (112, 10), (124, 100), (160, 190, 0), (60, 220), (0, 200)])
    fig = [body("#dfe6e0", "#7f93b4", detail=line("M-90 180C-80 260 -90 360 -110 520M90 180C80 260 90 360 110 520", 5)), lit(veil, PAPER, "#8a9cba", "M20 -200H300V400H20Z", 7, "M-4 -140H40V400H-4Z", line("M-90 -60C-98 40 -96 120 -124 196M92 -60C98 40 96 120 124 196", 4), gap=7), neck(Priestess.skin, Priestess.dusk), who(Priestess), lit("M0 -128C-60 -130 -110 -80 -106 0C-90 -10 -90 -50 -70 -72C-30 -92 30 -92 70 -72C90 -50 90 -10 106 0C110 -80 60 -130 0 -128Z", PAPER, "#8a9cba", "M20 -200H300V100H20Z", 7, "M-4 -140H40V-60H-4Z", gap=7),
        shape("M-92 -196C-86 -140 -46 -112 0 -112C46 -112 86 -140 92 -196C74 -162 40 -146 0 -146C-40 -146 -74 -162 -92 -196Z", AIR, 7), dot(0, -176, 32, "#fff3cf", 7), hatch("M4 -206A32 32 0 0 1 4 -146Z", 38, 6, 2.6), shape("M-22 158H22V176H40V202H22V250H-22V202H-40V176H-22Z", AIR, 6)]
    scroll = lit("M118 236C150 226 234 226 266 236V272C234 262 150 262 118 272Z", PAPER, BONE, "M200 220H280V280H200Z", 4.2, "M184 220H210V280H184Z") + "".join(line("M%s %sH%s" % (a, y, b), 2.2) for a, b, y in ((138, 188, 242), (138, 180, 250), (204, 246, 242), (204, 238, 250))) + pair_at(192, shape("M66 230H82V278H66Z", AIR, 4))
    return ground("water", 192, 122, 92, "#cfe0ea") + [frame(), stars((108, 40, .8), (276, 40, .8), (100, 100, .5), (286, 104, .5)), at(192, 142, *fig, s=.55), pillar(46, "#2a1c36", INK, STONE), pillar(338, PAPER, BONE, STONE), scroll]
def pair_at(x, *s): return at(x, 0, pair(*[q.replace("", "") for q in s]))


def the_empress():
    hair = both([(0, -124), (62, -118), (104, -60), (110, 20), (138, 110), (150, 210), (90, 240), (0, 240)])
    st = "".join(at(118 * math.sin(t), -70 - 104 * math.cos(t), star(0, 0, 2.3, INK), star(0, 0, 1.55, "#fff0c0")) for t in [math.radians(a) for a in range(-84, 85, 28)])
    fig = [locks(hair, strands=["M%s %sC%s %s %s %s %s %s" % (s * (70 + i * 10), -60 + i * 8, s * (92 + i * 6), 0, s * (80 + i * 10), 100, s * (90 + i * 14), 216) for s in (-1, 1) for i in range(4)]), neck(Empress.skin, Empress.dusk), body("#b8465a", WINE, detail="".join(at(x, y, star(0, 0, 1.5, AIR)) for x, y in ((-150, 196), (-104, 226), (-168, 250), (104, 226), (150, 200), (168, 250), (-70, 180), (70, 184)))), line("M-58 142C-30 184 30 184 58 142", 20), line("M-58 142C-30 184 30 184 58 142", 9, AIR), dot(0, 184, 15, FIRE, 6), who(Empress),
        locks("M0 -124C-64 -128 -104 -80 -98 0C-90 -20 -88 -50 -60 -72C-40 -84 -14 -92 0 -104C14 -92 40 -84 60 -72C88 -50 90 -20 98 0C104 -80 64 -128 0 -124Z"), crown(-92, 44, pts=5, wide=72, jewels=(FIRE, LIVING_D, FIRE)), st]
    wh = "".join(veins(x, 300, L, 6, k, c) for x, L, k, c in ((26, 190, 1.0, AIR), (62, 220, 1.05, "#f0bf58"), (98, 168, .95, AIR)))
    return ground("water", 192, 128, 96) + [frame(), at(192, 150, *fig, s=.56), wh, at(384, 0, '<g transform="scale(-1 1)">%s</g>' % wh), shape("M160 236H224C226 262 212 282 192 292C172 282 158 262 160 236Z", PAPER, 4.5), dot(192, 252, 9, "none", 4), line("M192 262V280M184 271H200", 4)]


def the_emperor():
    hair = both([(0, -118), (70, -112), (112, -60), (112, 20), (104, 90), (70, 110), (0, 100)])
    beard = both([(0, 52), (22, 48), (40, 56), (62, 20), (90, -10), (92, 50), (84, 120), (50, 190), (0, 236)])
    ram = lambda: pair(at(96, -40, lit(sm([(-22, 40), (-30, 0), (-14, -34), (18, -40), (40, -14), (30, 18), (6, 20), (-4, 2), (8, -10), (16, -2)], True), AIR, AIR_D, "M10 -60H60V60H4Z", 7, "M-4 -60H16V60H-8Z", gap=7), line("M6 -36C24 -30 28 -10 20 6M-14 -26C-6 -18 -8 -4 -10 10", 4)))
    fig = [neck(Emperor.skin, Emperor.dusk), body(FIRE, FIRE_D, detail=line("M-120 160C-110 240 -110 360 -130 520M120 160C110 240 110 360 130 520", 5)), locks(hair, "#d8cdb8", STONE), who(Emperor), lit(beard, PAPER, STONE, "M8 0H200V300H8Z", 7, "M-18 0H28V300H-18Z", "".join(line("M%s 60C%s 110 %s 150 %s 210" % (x, x * 1.2, x * .9, x * .4), 3.6) for x in (-60, -36, -14, 14, 36, 60)), gap=7), line("M-34 58C-16 46 16 46 34 58", 6), flat("M-16 66C-8 74 8 74 16 66C8 68 -8 68 -16 66Z", FIRE), shape("M0 48C-14 40 -40 48 -56 70C-34 72 -10 70 0 58C10 70 34 72 56 70C40 48 14 40 0 48Z", PAPER, 6),
        lit("M-88 -86L-96 -166H-60V-146H-34V-172H-14V-200H14V-172H34V-146H60V-166H96L88 -86C40 -76 -40 -76 -88 -86Z", AIR, AIR_D, "M10 -300H200V0H10Z", 7, "M-16 -300H20V0H-16Z", gap=7), line("M-90 -106C-40 -96 40 -96 90 -106", 5), dot(0, -138, 14, FIRE, 6), dot(-56, -112, 8, WATER, 4.5), dot(56, -112, 8, WATER, 4.5)]
    throne = lit("M70 292V92H92V60H292V92H314V292Z", STONE, ASH, "M200 40H330V300H200Z", 4.5, "M70 60H110V300H70Z") + line("M84 292V106H106V74H278V106H300V292", 2.6)
    head = lambda: at(0, 0, lit(sm([(-16, -20), (16, -20), (20, 10), (10, 40), (0, 46), (-10, 40), (-20, 10)]), AIR, AIR_D, "M2 -40H40V60H2Z", 4), line("M-13 2L-5 5M13 2L5 5", 3), line("M-5 34L0 38L5 34", 2.4), pair(gold("M12 -16C30 -34 52 -14 42 6C34 20 18 12 24 0", 7, "#f0bf58", 3.4)))
    ankh = gold("M52 292V166M28 184H76M52 164C28 150 32 112 52 112C72 112 76 150 52 164Z", 7)
    orb = at(337, 158, lit(ell(0, 0, 27), AIR, AIR_D, "M6 -40H40V40H6Z", 4.5, "M-8 -40H14V40H-8Z"), line("M-26 -4C-12 4 12 4 26 -4M0 0V-27", 3.6), gold("M0 -30V-56M-12 -45H12", 5))
    return ground("earth", 192, 128, 104) + [frame(), throne, at(192, 142, *fig, s=.56), at(80, 80, head(), s=.95), at(304, 80, head(), s=.95), ankh, at(47, 238, hand("hold", Emperor.skin), r=0, s=1.05), gold("M337 188V292", 7), orb, at(337, 238, '<g transform="scale(-1 1)">%s</g>' % hand("hold", Emperor.dusk), s=1.05)]


def the_hierophant():
    tiara = both([(0, -262), (26, -240), (66, -180), (84, -110), (86, -86, 0), (40, -76), (0, -74)])
    fig = [neck(Pope.skin, Pope.dusk), body(FIRE, FIRE_D, detail=flat("M-46 150H46V520H-46Z", PAPER) + flat("M4 150H46V520H4Z", BONE) + line("M-46 130V520M46 130V520", 5) + "".join(line("M0 %sV%sM-20 %sH20" % (y, y + 56, y + 20), 11, FIRE) for y in (196, 290))), lit("M-96 -90C-104 -20 -100 60 -112 110L-84 116C-84 60 -92 0 -84 -60ZM96 -90C104 -20 100 60 112 110L84 116C84 60 92 0 84 -60Z", AIR, AIR_D, "M0 -100H140V140H0Z", 6), who(Pope), shape("M-40 92C-34 60 -20 52 0 52C20 52 34 60 40 92C34 130 14 146 0 158C-14 146 -34 130 -40 92Z", PAPER, 6), flat("M4 54C20 54 34 62 38 92C32 128 14 142 4 152Z", STONE), line("M-20 68C-10 60 10 60 20 68", 5.5), line("M-14 92C-12 112 -8 126 0 140M14 92C12 112 8 126 0 140", 3),
        lit(tiara, PAPER, BONE, "M8 -300H200V0H8Z", 7, "M-16 -300H20V0H-16Z", gap=7), "".join(lit("M%s %sC%s %s %s %s %s %sL%s %sL%s %sL%s %sL0 %sL%s %sL%s %sL%s %sZ" % (-w, y, -w * .4, y + 11, w * .4, y + 11, w, y, w * 1.04, y - 28, w * .74, y - 14, w * .36, y - 26, y - 13 - 20, -w * .36, y - 26, -w * .74, y - 14, -w * 1.04, y - 28), AIR, AIR_D, "M10 -300H200V0H10Z", 5.5) + dot(0, y - 4, 7, FIRE, 4) for y, w in ((-90, 88), (-146, 74), (-200, 50))), gold("M0 -262V-292M-14 -279H14", 6)]
    key = lambda: gold("M0 0V-104M0 -96H22V-80H8M0 -78H18", 7, AIR, 3.4) + "".join(gold(ell(x, y, 11), 5, AIR, 3) for x, y in ((-11, 10), (11, 10), (0, 26)))
    slv = sleeve("M126 280C92 296 54 284 54 236", 34, FIRE, FIRE_D, into=FIRE)
    return ground("earth", 192, 136, 96) + [frame(), "".join(at(x, 0, lit("M-22 40H22V292H-22Z", c, d, "M4 0H40V300H4Z", 4.5, "M-6 0H12V300H-6Z"), shape("M-32 24H32L24 44H-24Z", AIR, 4.2)) for x, c, d in ((32, STONE, ASH), (352, STONE, ASH))), at(192, 168, *fig, s=.5), at(290, 262, key(), r=26, s=.98), at(306, 262, '<g transform="scale(-1 1)">%s</g>' % key(), r=-26, s=.98), slv, at(55, 204, hand("bless", Pope.skin), s=1.2, r=-4), line("M34 226H76", 13), line("M34 226H76", 5.5, AIR)]


def the_lovers():
    w = [side(shadow=False), locks("M46 -78C20 -132 -70 -134 -96 -70C-124 -20 -96 40 -112 90C-120 130 -140 150 -150 170L-40 170C-60 130 -20 110 -28 70C-30 40 -10 30 -8 0C-4 -30 10 -56 46 -78Z", "#8a3a22", "#4a1c1c", half="M-160 -20C-100 -10 -110 90 -60 180H-200V-20Z", strands=["M36 -80C-10 -80 -40 -50 -44 0C-46 50 -60 80 -70 160", "M20 -96C-40 -96 -70 -50 -70 0C-72 60 -86 100 -100 160", "M-4 -110C-60 -110 -96 -50 -90 10"]), "".join(at(x, y, "".join(dot(9 * math.cos(a), 9 * math.sin(a), 6.5, PAPER, 3.4) for a in [k * 1.257 for k in range(5)]), dot(0, 0, 5, AIR, 3)) for x, y in ((20, -92), (-14, -106), (-50, -104))), dot(-8, 28, 6, AIR, 4)]
    m = [side("#6e3a34", DEEP, shadow=False, lip="#a03038", white="#e9c08a"), line("M52 -52C50 -30 74 0 82 18M60 80C56 96 40 102 26 98", 3.4, RIM), locks("M50 -70C44 -128 -60 -136 -92 -76C-116 -30 -100 20 -84 50C-70 76 -44 70 -36 50C-40 20 -10 30 -8 4C-14 -30 10 -46 50 -70Z", INK, INK, strands=[]), line("M34 -88C-10 -100 -50 -90 -66 -40M10 -104C-40 -112 -80 -80 -84 -30M-60 -20C-62 10 -56 30 -50 46", 3.4, "#7a4a5c")]
    cl = lambda c, d: lit("M-150 176C-120 130 -80 118 -60 124C-40 140 0 140 14 126C60 140 80 170 84 260H-170Z", c, d, "M0 100H140V300H0Z", 7, "M-30 100H10V300H-30Z", gap=7)
    rose = at(192, 262, line("M0 30V-34", 8), line("M0 30V-34", 3.4, EARTH), shape("M0 -2C-16 -4 -26 -14 -28 -24C-14 -24 -4 -16 0 -2ZM0 8C16 6 26 -4 28 -14C14 -14 4 -6 0 8Z", EARTH, 3), dot(0, -46, 17, FIRE, 4.2), line("M-9 -48C-6 -58 8 -58 9 -48C8 -40 -4 -40 -4 -47C-2 -51 4 -50 4 -47", 2.8))
    heart = at(192, 40, line("M-76 22L70 -22", 10), line("M-76 22L70 -22", 3.6, AIR), shape("M70 -32L92 -28L76 -12Z", AIR, 3.4), line("M-76 22L-88 16M-68 20L-80 14M-76 22L-82 34M-68 20L-74 32", 4), lit("M0 30C-44 2 -34 -28 -14 -26C-6 -26 0 -18 0 -14C0 -18 6 -26 14 -26C34 -28 44 2 0 30Z", FIRE, FIRE_D, "M6 -40H50V40H2Z", 4.5, "M-8 -40H10V40H-8Z", gap=5))
    return ground("water", 192, 126, 98) + [frame(), stars((40, 44, .9), (344, 44, .9), (76, 84, .6), (312, 92, .6)), at(108, 154, cl(PAPER, BONE), s=.84), at(276, 154, '<g transform="scale(-1 1)">%s</g>' % cl(EARTH, EARTH_D), s=.84), at(112, 146, *w, s=.84), at(272, 146, '<g transform="scale(-1 1)">%s</g>' % "".join(m), s=.84), heart, rose]


def strength():
    lady = [locks(both([(0, -124), (62, -118), (106, -60), (110, 20), (140, 100), (190, 200), (120, 260), (0, 240)]), "#8a3a22", "#4a1c1c", strands=["M%s -40C%s 30 %s 100 %s 220" % (s * a, s * (a + 14), s * (a + 6), s * (a + 60)) for s in (-1, 1) for a in (92, 80)]), neck(Strong.skin, Strong.dusk), body(PAPER, BONE), who(Strong), locks("M0 -122C-64 -126 -104 -80 -98 0C-90 -20 -88 -50 -60 -72C-40 -84 -14 -90 0 -102C14 -90 40 -84 60 -72C88 -50 90 -20 98 0C104 -80 64 -126 0 -122Z", "#8a3a22", "#4a1c1c"),
        "".join(at(x, y, "".join(dot(10 * math.cos(a), 10 * math.sin(a), 7.5, PAPER, 4) for a in [k * 1.257 for k in range(5)]), dot(0, 0, 6, AIR, 3.4)) for x, y in ((-82, -66), (-50, -98), (50, -98), (82, -66)))]
    arms = sleeve("M146 132C104 142 82 180 78 214", 36, PAPER, BONE) + sleeve("M238 132C280 142 302 180 306 214", 36, BONE, STONE)
    cuff = line("M58 216L98 222M326 216L286 222", 13) + line("M58 216L98 222M326 216L286 222", 5.5, AIR)
    return ground("fire", 192, 96, 92) + [frame(), at(192, 93, *lady, s=.42), arms, at(192, 214, lion(6, mane="#e8963c", dark=RUST, inner="#8a2f26"), s=.74), cuff, at(82, 218, '<g transform="scale(-1 1)">%s</g>' % hand("open", Strong.skin, cut=False), r=72, s=.82), at(302, 218, hand("open", Strong.dusk, cut=False), r=-72, s=.82), knot(192, 23, .72, AIR)]


def the_hermit():
    hood = sm([(6, -176, 0), (70, -140), (112, -60), (116, 40), (150, 130), (210, 230), (230, 520, 0), (-210, 520, 0), (-190, 260), (-130, 150), (-104, 60), (-108, -50), (-60, -130)])
    fold = "".join(line("M%s %sC%s %s %s %s %s 520" % q, 5) for q in ((-110, 170, -90, 260, -120, 360, -130), (-60, 236, -50, 320, -60, 400, -66), (70, 220, 70, 320, 90, 400, 90), (130, 160, 130, 260, 160, 360, 160)))
    fig = [lit(hood, "#8a6f86", ASH, "M20 -200C40 -60 20 60 30 200L10 520H300V-200Z", 8, "M-6 -200C10 -60 -10 60 0 200L-26 520H14L34 200C24 60 44 -60 24 -200Z", fold, gap=7.5), flat(both([(0, -112), (50, -98), (86, -40), (84, 40), (50, 100), (0, 120)]), INK), who(Hermit), flat("M-92 -40C-80 -96 -40 -112 0 -112C40 -112 80 -96 92 -40C70 -70 40 -80 0 -80C-40 -80 -70 -70 -92 -40Z", INK),
        lit(both([(0, 50), (24, 48), (44, 58), (60, 22), (82, -6), (84, 50), (76, 130), (50, 220), (0, 300)]), PAPER, STONE, "M8 0H200V400H8Z", 7, "M-18 0H28V400H-18Z", "".join(line("M%s 70C%s 130 %s 190 %s 260" % (x, x * 1.25, x * .9, x * .3), 3.6) for x in (-56, -34, -12, 12, 34, 56)), gap=7), line("M-24 62C-12 54 12 54 24 62", 5), shape("M0 48C-14 40 -40 48 -52 70C-32 72 -10 70 0 58C10 70 32 72 52 70C40 48 14 40 0 48Z", PAPER, 6)]
    lamp = [glow(0, 0, 90, "#ffb04a", .55), gold("M-14 -46C-14 -66 14 -66 14 -46", 4), shape("M-30 -30L0 -50L30 -30Z", AIR, 4.5), shape("M-26 -30H26V34H-26Z", "#fff0b8", 4.5), star(0, 2, 2.0, AIR), line("M-26 -30V34M26 -30V34", 4), shape("M-32 34H32V46H-32Z", AIR, 4.5)]
    slv = sleeve("M180 264C178 222 160 166 128 122", 42, "#8a6f86", ASH, into="#8a6f86")
    return ground(None, 90, 160, 76, "#dc8636", far=1.35) + [frame(), stars((40, 40, .8), (286, 34, .7), (360, 130, .6), (150, 34, .6)), gold("M342 292V70C342 48 322 48 322 62C322 72 332 72 334 66", 6, "#a8643c", 3.8), at(246, 138, *fig, s=.52), at(88, 170, *lamp, s=1.12), slv, at(108, 116, hand("hold", Hermit.skin), r=-60, s=.95), line("M114 98L136 132", 13), line("M114 98L136 132", 5.5, AIR), at(340, 214, hand("hold", Hermit.dusk), s=1.0)]


def the_chariot():
    canopy = lit("M84 74C100 22 284 22 300 74L292 88H92Z", WATER, WATER_D, "M204 0H320V100H204Z", 4.5, "M184 0H212V100H184Z") + stars((116, 66, .7), (150, 50, .75), (192, 44, .9), (234, 50, .75), (268, 66, .7)) + "".join(shape("M%s 74h20l-10 16Z" % x, AIR if i % 2 else PAPER, 3.2) for i, x in enumerate(range(92, 292, 20))) + "".join(gold("M%s 90V210" % x, 6) for x in (98, 286))
    king = [neck(King.skin, King.dusk), body("#a9b3bd", "#4d5670", detail=line("M-150 230C-60 200 60 200 150 230M-160 300C-60 270 60 270 160 300", 5) + "".join(at(s * 128, 190, dot(0, 0, 30, GLOW, 6), dot(-9, -4, 4.4, INK), dot(9, -4, 4.4, INK), line("M-8 11C-3 15 3 15 8 11", 4)) for s in (-1, 1))), locks(both([(0, -120), (66, -112), (106, -50), (106, 40), (112, 100), (70, 104), (0, 90)]), "#c98a3a", AIR_D), who(King), locks("M0 -118C-60 -124 -104 -80 -100 -10C-90 -30 -88 -56 -62 -72C-30 -82 30 -82 62 -72C88 -56 90 -30 100 -10C104 -80 60 -124 0 -118Z", "#c98a3a", AIR_D), crown(-84, 40, pts=3, wide=70), star(0, -110, 1.9, "#fff0c0")]
    horse = lambda c, d, l, m: "".join([lit(sm([(40, 130, 0), (36, 90), (26, 52), (8, 44), (-18, 62), (-36, 78), (-54, 76), (-62, 60), (-50, 36), (-28, -2), (-16, -30), (0, -50), (12, -78, 0), (26, -54), (62, -40), (92, 0), (112, 60), (118, 130, 0)]), c, d, "M50 -80L44 0L74 130H150V-80Z", 5, "M30 -60L18 10L44 60L58 130H84L58 0L64 -60Z", gap=6),
        shape("M10 -58C30 -72 44 -66 52 -58L62 -66L70 -46L86 -48L90 -24L106 -20L106 4L122 14L118 36L134 50L126 70L140 88L130 130H110C112 90 104 50 84 14C68 -14 46 -34 10 -58Z", m, 4.5), line("M48 -44C76 -22 104 20 116 80", 2.6, l), line("M-10 -14C-4 -20 6 -20 12 -14", 5, l), dot(1, -12, 5, l), line("M-54 58L-46 62M-44 74C-36 70 -30 66 -28 62", 4, l), line("M-24 -4L24 18M-36 16L-2 52M24 18L-2 52M8 34L70 100", 10), line("M-24 -4L24 18M-36 16L-2 52M24 18L-2 52M8 34L70 100", 4.2, AIR), dot(24, 18, 6, FIRE, 3)])
    box = lit("M106 196H278L268 292H116Z", AIR, AIR_D, "M204 190H300V300H200Z", 4.5, "M180 190H212V300H180Z") + at(192, 236, *[pair(shape("M12 %sC40 %s 60 %s 74 %sC60 %s 36 %s 12 %sZ" % (y, y - 16, y - 18, y - 26, y + 4, y + 10, y + 9), PAPER, 3.2)) for y in (14, 4, -8)], dot(0, 0, 21, FIRE, 4.5), dot(0, 0, 8, AIR, 4), "".join(line("M%.1f %.1fL%.1f %.1f" % (9 * math.cos(a), 9 * math.sin(a), 20 * math.cos(a), 20 * math.sin(a)), 3) for a in [k * math.pi / 4 for k in range(8)]))
    wheel = lambda x: at(x, 250, dot(0, 0, 50, AIR, 4.5), dot(0, 0, 36, FIRE_D, 4), "".join(gold("M0 0L%.1f %.1f" % (36 * math.cos(a), 36 * math.sin(a)), 4, AIR, 2.6) for a in [k * math.pi / 4 + .2 for k in range(8)]), dot(0, 0, 9, AIR, 4))
    return ground("fire", 192, 120, 94) + [frame(), at(192, 128, *king, s=.42), canopy, wheel(24), wheel(360), box, at(66, 196, horse(PAPER, BONE, INK, "#c9b48a"), s=.92), at(318, 196, '<g transform="scale(-1 1)">%s</g>' % horse("#4a2c40", INK, "#c99a7a", "#1c1020"), s=.92)]


def the_devil():
    horn = lit(sm([(20, -92, 0), (40, -140), (84, -176), (136, -172), (164, -134), (150, -96), (124, -92, 0), (140, -122), (128, -146), (98, -142), (74, -116), (66, -78, 0)]), BONE, STONE, "M100 -200H200V-60H100Z", 7, "M70 -200H110V-60H70Z", "".join(line("M%s %sL%s %s" % q, 4) for q in ((34, -132, 66, -110), (54, -158, 80, -128), (84, -178, 96, -142), (118, -178, 116, -146), (148, -160, 128, -138), (166, -130, 138, -122))), gap=7)
    ear = lit(sm([(78, -34, 0), (120, -58), (162, -50, 0), (132, -16), (84, 4)]), "#c9b3bd", ASH, "M100 -80L200 -60V20H90Z", 7)
    wing = lit("M120 190C70 150 40 90 26 26C50 50 70 54 92 50C86 74 96 92 116 96C108 112 116 130 136 140Z", "#5a2a3c", NIGHT, "M96 0L150 200H190V0Z", 4.5, "M70 0L130 200H160L110 0Z") + line("M30 32C56 90 90 140 130 170M92 52C96 96 112 140 134 160", 3)
    fig = [body(WINE, DEEP, detail=line("M-150 190C-140 300 -140 400 -160 520M150 190C140 300 140 400 160 520", 5)), at(0, 0, neck("#b7a0b0", ASH)), pair(ear), locks(both([(0, -118), (60, -112), (98, -60), (96, 10), (84, 40), (0, 20)]), "#7a1f24", DEEP), who(Devil),
        lit(both([(0, 82), (20, 86), (44, 76), (32, 128), (10, 168), (0, 196, 0)]), "#7a1f24", DEEP, "M4 60H80V220H4Z"), line("M-14 92C-12 120 -8 140 0 168M14 92C12 120 8 140 0 168", 3.4), shape("M0 46C-14 40 -32 46 -44 62C-26 62 -10 62 0 56C10 62 26 62 44 62C32 46 14 40 0 46Z", "#7a1f24", 5), locks("M0 -92C-30 -110 -80 -90 -88 -40C-70 -70 -30 -76 0 -50C30 -76 70 -70 88 -40C80 -90 30 -110 0 -92Z", "#7a1f24", DEEP), pair(horn),
        shape("M0 -112C-26 -126 -22 -152 -8 -166C-10 -152 0 -152 -2 -196C28 -170 34 -126 0 -112Z", GLOW, 6), shape("M0 -114C-12 -124 -8 -140 2 -150C14 -138 12 -122 0 -114Z", AMBER, 0), line("M-58 142C-30 176 30 176 58 142", 22), line("M-58 142C-30 176 30 176 58 142", 10, AIR)]
    ch = "".join(gold(ell(x, y, 11.5, 8), 4, AIR, 3) if i % 2 == 0 else gold("M%s %sH%s" % (x - 9, y, x + 9), 4.5, "#f0bf58", 3) for i, (x, y) in enumerate((96 + k * 16, 236 + 34 * math.sin(math.pi * k / 12)) for k in range(13)))
    cuff = lambda x: at(x, 240, gold("M-14 14C-34 4 -34 -28 0 -30C34 -28 34 4 14 14", 8, "#f0bf58", 3.8))
    return ground("fire", 192, 120, 96, AMBER) + [frame(), glow(192, 30, 60, "#ffb04a", .5), wing, at(384, 0, '<g transform="scale(-1 1)">%s</g>' % wing), at(192, 146, *fig, s=.55), ch, cuff(70), cuff(314)]


def the_star():
    big = lambda n, R, q, c, o=0: "".join(flat("M0 0L%.1f %.1fL%.1f %.1fZ" % (q * math.cos(a - math.pi / n), q * math.sin(a - math.pi / n), R * math.cos(a), R * math.sin(a)), c[0]) + flat("M0 0L%.1f %.1fL%.1f %.1fZ" % (q * math.cos(a + math.pi / n), q * math.sin(a + math.pi / n), R * math.cos(a), R * math.sin(a)), c[1]) for a in [2 * math.pi * k / n + o - math.pi / 2 for k in range(n)]) + line("M" + "L".join("%.1f %.1f" % ((R if k % 2 == 0 else q) * math.cos(math.pi * k / n + o - math.pi / 2), (R if k % 2 == 0 else q) * math.sin(math.pi * k / n + o - math.pi / 2)) for k in range(2 * n)) + "Z", 4.5)
    st = at(192, 104, big(8, 92, 60, (AMBER, RUST), math.pi / 8), big(8, 118, 54, (GLOW, AIR)))
    # both jugs at once, a wrist for each, and what she pours makes the pool
    jug = lambda: gold("M20 -14C54 -20 54 30 18 24", 6, FIRE, 4.4) + lit("M-22 -44H22L13 -24C40 -8 38 34 16 44H-16C-38 34 -40 -8 -13 -24Z", FIRE, FIRE_D, "M6 -50H50V54H6Z", 5, "M-10 -50H12V54H-10Z", gap=9) + line("M-14 -23H14", 4.4, AIR) + line("M-30 14C-10 22 10 22 30 14", 5, AIR)
    def wat(z): d = "M%s 206C%s 208 %s 224 %s 272" % (192 + z * 104, 192 + z * 128, 192 + z * 134, 192 + z * 134); return line(d, 25) + line(d, 16, "#5f8fbe") + line(d, 6, "#e4f0f4")
    arm = lambda z, c, d: sleeve("M%s 210C%s 220 %s 222 %s 196" % (192 + z * 40, 192 + z * 62, 192 + z * 84, 192 + z * 86), 25, *((PAPER, "#8a9cba") if z < 0 else ("#8a9cba", "#4d5f8a")), 4.6, into=PAPER if z < 0 else "#8a9cba")
    hair = both([(0, -124), (66, -118), (108, -56), (110, 30), (126, 110), (150, 190), (96, 230), (0, 200)])
    fig = [locks(hair, "#5a2418", "#26101c", 8, strands=["M%s -40C%s 30 %s 100 %s 200" % (z * a, z * (a + 12), z * (a + 8), z * (a + 34)) for z in (-1, 1) for a in (90, 76)]), neck(Star.skin, Star.dusk), body(PAPER, "#8a9cba", detail=line("M-60 136C-40 200 40 200 60 136", 6)), who(Star, 8), locks("M0 -124C-64 -128 -104 -80 -98 0C-90 -20 -88 -50 -60 -72C-40 -84 -14 -92 0 -104C14 -92 40 -84 60 -72C88 -50 90 -20 98 0C104 -80 64 -128 0 -124Z", "#5a2418", "#26101c", 8)]
    pool = lit("M-8 262C40 252 80 266 128 262C176 258 216 266 262 262C312 258 350 254 392 262V296H-8Z", "#5f8fbe", WATER_D, "M210 240H400V300H190Z", 4.6, "M170 240H220V300H160Z") + line("M34 278H92M118 282H176M214 278H262M296 282H350", 3.4, "#cfe0ea")
    return ground("water", 192, 104, 112, WATER_D, far=.95) + [frame(), stars((40, 46, 1.5), (344, 46, 1.5), (34, 112, .9), (350, 112, .9), (62, 82, .6), (322, 82, .6)), st, at(192, 148, *fig, s=.42), wat(-1), wat(1), pool, arm(-1, Star.skin, Star.dusk), arm(1, Star.dusk, Star.deep), at(90, 176, jug(), r=-104, s=1.08), at(294, 176, '<g transform="scale(-1 1)">%s</g>' % jug(), r=104, s=1.08)] + [at(192 + z * 84, 204, '<g transform="scale(%s 1)">%s</g>' % (-z, hand("hold", c)), r=z * 14, s=.76) for z, c in ((-1, Star.skin), (1, Star.dusk))]


def the_moon():
    disc = [dot(0, 0, 84, "#fff0c4", 4.5), inside(ell(0, 0, 84), flat("M0 -90C60 -50 60 50 0 90H-90V-90Z", "#fff0c4"), flat("M-14 -90C40 -50 40 50 -14 90H90V-90Z", ASH), hatch("M0 -90C60 -50 60 50 0 90H90V-90Z", 38, 7, 2.2, NIGHT), star(46, -30, .9), star(58, 18, .6), star(34, 50, .7))]
    # the crescent is a face in profile that looks into its own dark side
    cres = "M16 -83C-46 -92 -92 -40 -84 14C-76 62 -34 92 16 83C2 78 -8 72 -10 62C-10 56 -4 54 0 50C-6 46 -8 44 -8 40C-2 38 4 36 4 32C2 28 -2 28 -4 24C4 22 16 22 18 16C16 4 4 -8 -2 -20C-4 -28 -2 -34 -2 -42C-2 -60 6 -74 16 -83Z"
    face_ = [lit(cres, "#fff0c4", "#e9bd6c", "M-100 40C-60 60 -30 70 20 90H-100Z", 4.5, "M-90 -40C-80 30 -40 70 10 84L-100 90Z"), line("M-34 -14C-26 -8 -14 -8 -6 -14", 4), line("M-40 -26C-30 -38 -14 -38 -4 -32", 4.8), line("M-24 42C-16 46 -10 44 -2 42", 3.4), flat("M-18 42C-10 46 -4 44 2 34C4 44 0 50 -6 50C-12 50 -16 48 -18 42Z", FIRE), flat(ell(-42, 22, 12, 8), FIRE, 'opacity=".4"')]
    def beast(x, col, dark, eye, wolf):
        """A throat thrown back, and what comes out of it. The head is drawn level, then lifted."""
        P = lambda q: put(q, x, 186, 1.0, -30); d = sm(P([(-26, -34), (-44, -78, 0) if wolf else (-30, -46), (-4, -44), (14, -32), (26, -18), (64, -12), (84, -8, 0), (84, 8), (74, 14), (72, 28), (56, 34), (24, 36), (4, 44)]) + [(x + 44, 250), (x + 52, 300, 0), (x - 84, 300, 0), (x - 70, 240), (x - 52, 196)])
        o = lit(d, col, dark, sm([(x + 60, 120, 0), (x + 24, 196), (x + 8, 236), (x + 4, 300, 0), (x + 120, 300, 0)]), 5.4, sm([(x + 56, 130, 0), (x + 4, 196), (x - 24, 240), (x - 26, 300, 0), (x + 12, 300, 0), (x + 14, 236), (x + 30, 196)]), gap=8)
        q = P([(84, -8), (70, -4), (80, 6), (72, 14), (48, 16), (28, 10)]); e = P([(-4, -8), (8, -22), (24, -9)])
        o += shape(pl(q[:3]), INK, 5) + line("M%.1f %.1fC%.1f %.1f %.1f %.1f %.1f %.1f" % sum(P([(74, 14), (56, 20), (38, 18), (28, 8)]), ()), 4.6, INK if not wolf else "#e6b0a0") + shape("M%.1f %.1fQ%.1f %.1f %.1f %.1fZ" % sum(map(tuple, e), ()), GLOW if wolf else PAPER, 4) + dot(*P([(11, -13)])[0], 4.6, INK)
        o += shape(sm(P([(-26, -38), (-52, -20), (-60, 18), (-40, 34), (-18, 10), (-6, -24)])), "#a8643c", 5) if not wolf else line("M%.1f %.1fL%.1f %.1f" % sum(P([(-34, -60), (-22, -36)]), ()), 4, "#e6b0a0")
        return o + "".join(line("M%s %sl4 16" % (x + a, y), 4, eye) for a, y in ((-48, 236), (-30, 252), (-52, 268), (-14, 262)))
    tow = lambda: lit("M-20 292V120H-26V98H-14V108H-6V98H6V108H14V98H26V120H20V292Z", ASH, NIGHT, "M2 80H40V300H2Z", 4.5, "M-8 90H8V300H-8Z") + shape("M-6 152C-6 140 6 140 6 152V168H-6Z", GLOW, 3)
    yod = "".join(at(x, y, shape("M0 -9C7 -2 6 7 0 8C-6 7 -7 -2 0 -9Z", FIRE if i % 2 else GLOW, 2.6)) for i, (x, y) in enumerate(((74, 62), (310, 62), (98, 26), (286, 26))))
    cray = at(192, 268, lit(sm([(0, -26), (13, -12), (12, 14), (0, 30), (-12, 14), (-13, -12)]), FIRE, FIRE_D, "M2 -40H30V40H2Z", 4), pair(limb([("M10 -12C24 -16 30 -26 26 -36", 6)], FIRE, 3.2), shape("M26 -34C16 -44 20 -58 28 -60C26 -52 32 -50 38 -58C44 -46 38 -34 26 -34Z", FIRE, 3.4), line("M12 2L28 -2M12 10L28 12", 4)), line("M-10 -2H10M-10 8H10", 2.6))
    hill = lit("M-6 236C60 222 120 230 150 250H234C264 230 324 222 390 236V296H-6Z", EARTH_D, "#1c2a24", "M240 200H400V300H240Z", 4.5) + lit("M130 252C150 240 234 240 254 252C270 270 262 296 262 300H122C122 296 114 270 130 252Z", WATER, WATER_D, "M200 200H300V300H200Z", 4.2)
    return ground("air", 192, 108, 94, AMBER, far=1.0) + [frame(), yod, at(192, 108, *disc, *face_), at(24, 0, tow()), at(360, 0, tow()), hill, beast(66, PAPER, BONE, INK, False), at(384, 0, '<g transform="scale(-1 1)">%s</g>' % beast(66, "#80566a", "#3a2030", "#e6b0a0", True)), cray]


def the_sun():
    ray = lambda R, k, wavy: "".join(at(192, 128, shape("M-17 -84C-26 -104 6 -112 -8 -132C-10 -142 0 -%s 2 -%sC6 -140 22 -130 12 -112C2 -100 26 -100 17 -84Z" % (R - 6, R) if wavy else "M-15 -84L0 -%sL15 -84Z" % R, AMBER if wavy else GLOW, 4.2), r=a) for a in k)
    d = ell(0, 0, 122)
    fc = [flat(d, "#ffe6a4"), inside(d, flat("M130 -150H24C20 -61 20 -43 22 -21C26 3 30 21 24 33C18 41 26 51 24 65C22 81 14 105 6 130H130Z", AMBER), hatch("M26 -130C8 -61 6 -43 10 -21C12 3 16 21 10 33C0 45 10 51 6 65C2 81 -8 105 -20 130L6 130C14 105 24 81 26 65C28 51 20 41 26 33C32 21 28 3 24 -21C22 -43 22 -61 30 -130Z", 38, 7, 3)), line(d, 7), at(0, 6, face("#ffe6a4", AMBER, w=7, d="M0 0", lids=.42, mouth=9, blush=False, glow=False).replace(hatch("", 0), "")), flat(ell(-66, 40, 22, 15), FIRE, 'opacity=".5"'), flat(ell(66, 40, 22, 15), FIRE, 'opacity=".35"')]
    fl = lambda x, y, s: at(x, y, line("M0 0C4 30 -4 60 0 120", 12), line("M0 0C4 30 -4 60 0 120", 5, EARTH), shape("M2 70C20 40 46 46 56 56C44 74 20 78 2 70Z", EARTH, 4), "".join(at(0, 0, shape("M-9 -18C-12 -34 -4 -44 0 -48C4 -44 12 -34 9 -18Z", AIR if k % 2 else "#ffc95a", 3.4), r=k * 30) for k in range(12)), dot(0, 0, 21, "#5a2a1e", 4), hatch(ell(0, 0, 19), 38, 6, 2, AIR), hatch(ell(0, 0, 19), -42, 6, 2, AIR), s=s)
    wall = lit("M-6 250H390V296H-6Z", "#8c3a30", WINE, "M200 240H392V296H190Z", 4.5, "M170 240H210V296H160Z") + line("M0 268H384M40 250V268M112 250V268M184 250V268M256 250V268M328 250V268M76 268V288M148 268V288M220 268V288M292 268V288", 2.8)
    return ground("fire", 192, 128, 96, AMBER, far=1.1) + [frame(), ray(128, range(0, 360, 45), False), ray(150, range(22, 382, 45), True), at(192, 128, *fc, s=.72), wall, fl(48, 216, 1.0), fl(336, 216, 1.0), fl(104, 246, .72), fl(280, 246, .72)]


def judgement():
    fe = lambda n, c, d, R, a: "".join(at(0, 0, lit("M-20 0C-30 -40 -24 -%s 0 -%sC24 -%s 30 -40 20 0Z" % (R * (1 - k * .05) - 22, R * (1 - k * .05), R * (1 - k * .05) - 22), c, d, "M4 -300H40V10H4Z", 6, "M-10 -300H8V10H-10Z", gap=7), r=a + k * 23) for k in range(n))
    wing = fe(5, AIR, AIR_D, 206, 4) + fe(5, PAPER, BONE, 130, 12)
    robe = lit("M-160 330C-170 220 -140 150 -86 124C-40 142 0 140 24 118C70 150 90 210 96 330Z", PAPER, BONE, "M10 100C0 200 10 260 20 340H140V100Z", 7, "M-20 100C-30 200 -20 260 -14 340H26C14 260 4 200 16 100Z", gap=7) + line("M-88 122C-40 150 6 146 26 116", 20) + line("M-88 122C-40 150 6 146 26 116", 10, AIR)
    head = [side(shut=True), locks("M48 -74C20 -128 -70 -130 -96 -70C-122 -20 -110 30 -118 70C-116 100 -90 116 -66 108C-40 100 -30 80 -26 56C-26 34 -10 26 -8 0C-4 -30 14 -54 48 -74Z", "#c98a3a", AIR_D, half="M-160 20C-100 10 -90 60 -40 130H-200V20Z", strands=["M30 -80C-10 -80 -40 -50 -46 0C-46 40 -60 60 -70 100", "M10 -98C-40 -96 -76 -50 -76 0C-78 40 -90 60 -96 96"]), gold("M52 -66C10 -84 -50 -80 -94 -44", 8, "#f0bf58", 5), star(22, -80, 2.0, "#fff0c0")]
    tr = at(196, 118, lit("M0 -6L104 -8C124 -10 138 -20 150 -36V36C138 20 124 10 104 8L0 6Z", "#f0bf58", AIR_D, "M0 2H160V50H0Z", 4.5, "M0 -4H160V4H0Z", gap=5), shape("M146 -40H157V40H146Z", AIR, 4.2), shape("M-10 -9H2V9H-10Z", AIR, 4.2), line("M40 -8V8M100 -10V10", 4), r=12)
    ban = at(258, 134, lit("M-34 6L36 20V84L18 72L1 78L-16 66L-34 70Z", PAPER, BONE, "M4 0H60V110H4Z", 4.5), line("M1 24V66M-20 40L22 48", 11, FIRE), r=0)
    wave = lambda x, y, r: line("M%s %sq12 14 4 32" % (x, y), 3.4, GLOW)
    hs = "".join(at(x, y, '<g transform="scale(%s 1)">%s</g>' % (f, limb([("M0 60V-6", 24)], c, 4.5) + hand(skin=c, cut=False)), s=k, r=r) for x, y, k, r, f, c in ((266, 276, 1.0, -6, 1, Strong.skin), (330, 266, 1.15, 6, -1, FLESH)))
    return ground(None, 176, 104, 88, far=1.25) + [frame(), stars((36, 40, .7), (352, 44, .8), (352, 214, .6)), at(196, 172, wing, s=.86, r=2), at(120, 172, '<g transform="scale(-1 1)">%s</g>' % wing, s=.86, r=0), at(146, 104, *head, robe, s=.62), tr, ban, sleeve("M118 236C146 214 176 194 200 172", 32, PAPER, BONE, into=PAPER), at(206, 162, hand("hold"), s=.92, r=14), line("M190 164L214 184", 12), line("M190 164L214 184", 5, AIR), hs]


def the_world():
    lv = "".join(at(192 + 100 * math.sin(t), 144 - 128 * math.cos(t), shape("M0 0C-20 -8 -24 -30 -12 -44C8 -36 12 -16 0 0Z", EARTH if k % 2 else "#a3bd62", 4), shape("M0 0C18 -6 24 -24 16 -38C2 -34 -8 -16 0 0Z", "#a3bd62" if k % 2 else EARTH_D, 4), r=math.degrees(t) + (90 if math.sin(t) >= 0 else -90)) for k, t in enumerate([2 * math.pi * (i + .5) / 20 for i in range(20)]))
    rib = "".join(at(192, y, line("M-20 -11L20 11M20 -11L-20 11", 18), line("M-20 -11L20 11M20 -11L-20 11", 10, FIRE)) for y in (17, 271))
    hair = both([(0, -122), (66, -114), (108, -56), (112, 40), (150, 120), (130, 190), (0, 150)])
    fig = [locks(hair, "#8a3a22", "#4a1c1c", 8, strands=["M%s -40C%s 30 %s 90 %s 170" % (z * a, z * (a + 12), z * (a + 14), z * (a + 40)) for z in (-1, 1) for a in (90,)]), neck(Dancer.skin, Dancer.dusk), body(PAPER, BONE, detail=line("M-60 136C-40 210 40 210 60 136", 6)), who(Dancer, 8), locks("M0 -122C-64 -126 -104 -80 -98 0C-90 -20 -88 -50 -60 -72C-40 -84 -14 -90 0 -102C14 -90 40 -84 60 -72C88 -50 90 -20 98 0C104 -80 64 -126 0 -122Z", "#8a3a22", "#4a1c1c", 8)]
    cloud = lambda x, y: at(x, y, lit("M-46 16C-62 14 -62 -8 -44 -8C-42 -24 -18 -26 -12 -12C-4 -28 22 -26 24 -8C44 -14 54 14 36 18C10 22 -20 22 -46 16Z", PAPER, "#8a9cba", "M-70 8C-30 14 20 14 60 2V40H-70Z", 4.6))
    # a wand in each hand, and the scarf that is the only thing that hurries
    arm = lambda z, c, d: sleeve("M%s 194C%s 186 %s 168 %s 138" % (192 + z * 48, 192 + z * 72, 192 + z * 80, 192 + z * 69), 25, *((PAPER, BONE) if z < 0 else (BONE, STONE)), 4.6, into=PAPER if z < 0 else BONE) + at(192 + z * 66, 104, gold("M0 -34V38", 7, PAPER, 4), dot(0, -36, 6.4, AIR, 3.6), dot(0, 40, 6.4, AIR, 3.6), r=z * 10) + at(192 + z * 66, 122, '<g transform="scale(%s 1)">%s</g>' % (-z, hand("hold", c)), s=.72)
    scarf = lit(sm([(112, 196, 0), (138, 214), (166, 206), (196, 222), (232, 226), (264, 196), (274, 168, 0), (284, 204), (256, 242), (214, 250), (184, 242), (160, 230), (136, 238), (108, 226, 0), (120, 212)]), FIRE, FIRE_D, "M200 200C240 236 260 200 276 160V260H196Z", 4.6, "M176 200C210 236 240 230 262 196L240 244L180 250Z")
    eagle = [lit(sm([(-74, 110, 0), (-70, 30), (-50, -40), (0, -74), (44, -56), (60, -24), (92, -8), (96, 24), (84, 44, 0), (74, 16), (44, 20), (46, 60), (70, 110, 0)]), PAPER, BONE, "M-10 -90C-30 0 -10 40 0 120H-90V-90Z", 9), lit(sm([(44, -28), (76, -24), (98, 0), (88, 46, 0), (74, 18), (46, 14)]), AIR, AIR_D, "M0 0", 8), line("M8 -32C24 -38 36 -34 44 -24", 9), dot(26, -18, 9, INK), line("M-44 26L-24 44L-6 26L12 46M-50 66L-28 82L-8 66L12 84", 7)]
    man = [locks(both([(0, -120), (66, -112), (106, -50), (106, 40), (112, 100), (70, 104), (0, 90)]), "#c98a3a", AIR_D, 9), neck(w=9), who(King, 9, .5, fat=1.8), locks("M0 -118C-60 -124 -104 -80 -100 -10C-90 -30 -88 -56 -62 -72C-30 -82 30 -82 62 -72C88 -56 90 -30 100 -10C104 -80 60 -124 0 -118Z", "#c98a3a", AIR_D, 9)]
    return ground("earth", 192, 144, 104, far=.95) + [frame(), at(50, 58, *man, s=.36), at(330, 60, *eagle, s=.46), cloud(48, 104), at(384, 0, '<g transform="scale(-1 1)">%s</g>' % cloud(48, 104)), at(50, 240, bull(8), s=.42), at(334, 236, lion(8), s=.36), shape(ell(192, 144, 88, 118), GLOW, 4), inside(ell(192, 144, 88, 118), at(192, 124, *fig, s=.42)), arm(-1, Dancer.skin, Dancer.dusk), arm(1, Dancer.dusk, Dancer.deep), lv, scarf, rib]


def the_fool():
    head = [side(w=10), locks("M46 -76C20 -124 -70 -130 -96 -70C-112 -30 -100 40 -76 64C-60 60 -40 60 -30 40C-34 10 -10 20 -8 0C-14 -30 10 -50 46 -76Z", "#c98a3a", AIR_D, 9), lit(sm([(56, -66, 0), (40, -112), (-10, -146), (-76, -138), (-140, -96), (-176, -30), (-150, -20), (-110, -66), (-60, -76), (0, -66)]), FIRE, FIRE_D, "M-180 -100C-110 -100 -40 -90 60 -60V0H-190Z", 9, "M-160 -80C-100 -110 -40 -110 50 -78L56 -58C-40 -84 -110 -80 -150 -30Z", gap=9), dot(-166, -14, 17, AIR, 8), line("M46 -90C40 -140 10 -190 -40 -210", 16), line("M46 -90C40 -140 10 -190 -40 -210", 7, PAPER)]
    tun = sm([(160, 112, 0), (198, 108, 0), (214, 142), (222, 184), (232, 204, 0), (214, 198), (204, 212, 0), (190, 200), (176, 214, 0), (164, 200), (146, 210, 0), (152, 170), (154, 134)])
    legs = lit(sm([(160, 190, 0), (192, 194, 0), (178, 224), (150, 244), (128, 270), (106, 276), (110, 260), (132, 232)]), WATER, WATER_D, "M150 180L200 190V260H150Z", 4.5) + lit(sm([(184, 190, 0), (216, 188, 0), (232, 212), (250, 232), (268, 246), (276, 258), (244, 258), (232, 244), (204, 222)]), PAPER, BONE, "M210 180L230 260H290V200Z", 4.5) + lit(sm([(110, 258, 0), (126, 268), (122, 282), (92, 284), (76, 276), (96, 270)]), FIRE, FIRE_D, "M0 0", 4) + lit(sm([(244, 244, 0), (260, 232, 0), (276, 246), (304, 244), (296, 258), (256, 264)]), FIRE, FIRE_D, "M0 0", 4)
    stick = gold("M84 66L232 128", 5, "#a8643c", 3.4) + at(80, 66, lit(sm([(0, -4, 0), (18, 10), (24, 34), (0, 48), (-24, 34), (-18, 10)]), FIRE, FIRE_D, "M4 -10H40V60H4Z", 4.5, "M-6 -10H8V60H-6Z"), "".join(dot(x, y, 3.4, GLOW) for x, y in ((-10, 20), (2, 32), (12, 20), (-8, 38))), shape("M0 0L-16 -12L-4 -16ZM0 0L16 -8L10 -18Z", FIRE, 3.4))
    arm = sleeve("M200 126C214 158 236 158 226 140", 15, AIR, AIR_D, 4.2) + at(224, 140, hand("hold"), s=.42, r=-20)
    arm2 = limb([("M166 126C150 146 142 158 136 170", 15)], FIRE, 4.2) + limb([("M134 172C130 178 128 182 126 186", 9)], FLESH, 4) + at(124, 188, line("M0 0L-8 -26", 6), line("M0 0L-8 -26", 2.6, EARTH), "".join(dot(-9 + 7 * math.cos(a), -30 + 7 * math.sin(a), 5, PAPER, 2.8) for a in [k * 1.257 for k in range(5)]), dot(-9, -30, 4, AIR, 2.4))
    dog = at(66, 238, lit(sm([(-28, 38, 0), (-24, 10), (-34, -6), (-44, -18), (-30, -16), (-14, -4), (10, -10), (20, -30), (32, -40, 0), (38, -28), (52, -22), (54, -14), (40, -8), (34, 8), (38, 38, 0), (26, 38, 0), (20, 16), (-10, 16), (-16, 38, 0)]), PAPER, BONE, "M-50 8H60V50H-50Z", 4.2), dot(38, -22, 2.8, INK))
    cliff = lit("M-6 274C60 268 120 276 170 270C200 266 222 262 252 262L262 272L244 280L252 300H-6Z", ASH, NIGHT, "M-10 284H330V300H-10Z", 4.5, "M196 250H330V300H206Z") + shape("M300 300L322 272L338 284L362 254L390 270V300Z", PLUM, 4)
    return ground(None, 250, 92, 78, far=1.35) + [frame(), stars((40, 36, .8), (130, 36, .6), (28, 130, .6), (356, 190, .8)), cliff, dog, arm2, legs, lit(tun, AIR, AIR_D, "M188 100L186 220H240V100Z", 4.5, "M172 100L168 220H190L192 100Z", flat("M154 134L176 108L190 210L164 200Z", FIRE) + line("M176 108L186 206", 3)), line("M150 170C170 180 200 178 220 170", 10), line("M150 170C170 180 200 178 220 170", 4, PAPER), stick, arm, at(184, 74, *head, s=.34, r=-10), "".join(at(x, y, shape("M-12 -9C-4 -5 4 -5 12 -9L2 12Z", c, 3.6), dot(2, 13, 4, AIR, 2.6), r=r) for x, y, c, r in ((151, 116, PAPER, 24), (210, 112, PAPER, -20), (168, 121, FIRE, 6), (190, 120, FIRE, -6)))]


def bull(w=6, col="#8a4a34", dark="#3c1a22"):
    """A broad brow, a curl on it, and a ring in the nose."""
    horn = lit(sm([(40, -66, 0), (84, -74), (106, -104), (102, -140, 0), (134, -108), (124, -56), (84, -34), (44, -38, 0)]), PAPER, BONE, "M96 -150L110 -30H160V-150Z", w, "M70 -90L90 -30H112L100 -90Z", gap=6)
    ear = lit(sm([(56, -28, 0), (90, -36), (118, -20), (98, 4), (62, -4)]), col, dark, "M80 -40L90 20H140V-40Z", w)
    hd = both([(0, -76), (36, -72), (62, -46), (62, -10), (48, 34), (44, 70), (26, 92), (0, 96)])
    o = [pair(ear), pair(horn), flat(hd, col), inside(hd, flat("M14 -100C8 -30 24 10 10 40L8 100H100V-100Z", dark), hatch("M-8 -100C-12 -30 4 10 -10 40L-10 100H12L12 40C26 10 10 -30 18 -100Z", 38, 6, 2.4)), line(hd, w)]
    mz = both([(0, 40), (28, 42), (46, 60), (40, 86), (16, 98), (0, 98)])
    o += [flat(mz, "#c98a68"), inside(mz, flat("M4 0H60V120H4Z", DUSK), hatch("M-4 0H14V120H-4Z", 38, 5, 2)), line(mz, w * .9), pair(line("M14 62C20 56 30 60 28 68C24 72 18 70 16 66", w * .8)), gold("M-14 74C-22 100 22 100 14 74", w * .8, AIR, w * .55), pair(line("M14 -16C16 6 20 20 24 32", w * .6))]
    for s in (-1, 1): e = "M%s -12C%s -24 %s -26 %s -16C%s -8 %s -6 %s -12Z" % (s * 22, s * 30, s * 44, s * 54, s * 46, s * 32, s * 22); o += [flat(e, PAPER), inside(e, dot(s * 38, -16, 7.5, INK)), line(e, w * .6), line("M%s -12C%s -26 %s -28 %s -16" % (s * 19, s * 30, s * 44, s * 58), w)]
    return "".join(o + [shape(both([(0, -92), (20, -88), (34, -66), (22, -50), (12, -40), (0, -28, 0)]), dark, w * .8), line("M-12 -76C-16 -66 -10 -60 -6 -50M12 -76C16 -66 10 -60 6 -50", w * .5, "#b06a4c")])


def bolder(o):
    """The outside line of a small figure was thinner than the one round a thing on a plain
    card. Every ink line, a little: enough for one book, not enough to close an eye."""
    s = "".join(x if isinstance(x, str) else "".join(x) for x in o)
    return [re.sub(r'stroke="%s" stroke-width="([\d.]+)"' % INK, lambda m: 'stroke="%s" stroke-width="%.2f"' % (INK, float(m[1]) + min(1.4, .2 * float(m[1]))), s)]


CARDS = {f.__name__.replace("_", "-"): f for f in (the_fool, the_magician, the_high_priestess, the_empress, the_emperor, the_hierophant, the_lovers, the_chariot, strength, the_hermit, the_devil, the_star, the_moon, the_sun, judgement, the_world)}
if __name__ == "__main__":
    a = sys.argv[1:]; to = a.pop(a.index("--to") + 1) if "--to" in a else OUT; a = [x for x in a if x != "--to"]
    save([("card/" + k, bolder(CARDS[k]()), W, H, False, 2.4) for k in a or CARDS], 2, 88, to)
