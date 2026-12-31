"""The pictures of the cards that are said: basics, minors, and the two of no element.
The arcana are in cards_b.py.

    python cards_a.py                     every card
    python cards_a.py burn-the-letter ... those
    python cards_a.py --to DIR [names]    elsewhere, to look at

A picture is drawn on 384 by 288 and saved at twice that. A card in the hand shows it
about 110 wide, so a line here is three or four times what it would be on the table:
THICK round a thing, MID within it, THIN for hair and creases. Anything finer is grey mud.
"""
import math, os, random, sys
from ink import *
W, H = 384, 288
THICK, MID, THIN = 6.4, 4.2, 2.8
SKIN2, SKIN2_D = "#b9754a", "#4a2030"                                     # the other person's hand: two people, told apart at a glance
NONE, NONE_D = "#8a6468", "#41283a"                                       # no element: plum gone grey, which is none of the four
PAPER_D = "#b89a86"                                                       # paper out of the lamp
G = {"fire": (FIRE, FIRE_D, "#dc6a4c"), "water": (WATER, WATER_D, "#5f8fbe"), "earth": (EARTH, EARTH_D, "#8ba65e"), "air": (AIR, AIR_D, "#f3ca74"), "none": (NONE, NONE_D, "#b08c86")}
CARD = {}
GLOWS = ("light-the-lamp", "burn-the-letter")


def card(slug, el):
    def keep(fn): CARD[slug] = (fn, el); return fn
    return keep


# ---- the hand that draws ---------------------------------------------------
def _spline(p, closed, k):
    n = len(p); q = (lambda i: p[i % n]) if closed else (lambda i: p[max(0, min(n - 1, i))])
    d = "M%.1f %.1f" % p[0][:2]
    for i in range(n if closed else n - 1):
        a, b, c, e = q(i - 1), q(i), q(i + 1), q(i + 2); d += " C%.1f %.1f %.1f %.1f %.1f %.1f" % (b[0] + (c[0] - a[0]) * k, b[1] + (c[1] - a[1]) * k, c[0] - (e[0] - b[0]) * k, c[1] - (e[1] - b[1]) * k, c[0], c[1])
    return d + ("Z" if closed else "")
def blob(p, k=.17): return _spline(p, True, k)
def bend(p, k=.17): return _spline(p, False, k)
def poly(*p): return "M" + " L".join("%.1f %.1f" % q for q in p) + "Z"
def oval(x, y, a, b=None, r=0): return blob([(x + a * math.cos(t) * math.cos(r) - (b or a) * math.sin(t) * math.sin(r), y + a * math.cos(t) * math.sin(r) + (b or a) * math.sin(t) * math.cos(r)) for t in [i * math.pi / 6 for i in range(12)]])


def limb(p, r):
    """A finger, an arm, a root: down one side, round the tip, back up the other."""
    L, R = [], []; n = len(p)
    for i, (x, y) in enumerate(p):
        a, b = p[max(0, i - 1)], p[min(n - 1, i + 1)]; t = math.atan2(b[1] - a[1], b[0] - a[0]); s, c = math.sin(t), math.cos(t)
        L.append((x + s * r[i], y - c * r[i])); R.append((x - s * r[i], y + c * r[i]))
    x, y = p[-1]; t = math.atan2(y - p[-2][1], x - p[-2][0]); q = r[-1]
    tip = [(x + q * math.cos(t + a), y + q * math.sin(t + a)) for a in (-.95, -.4, .4, .95)]
    return blob(L + tip + R[::-1])


def put(p, x=0, y=0, s=1.0, r=0.0, flip=1):
    """Points moved, not pictures: a hand can be turned and the light stays on the left."""
    t = math.radians(r); return [(x + s * (a * flip * math.cos(t) - b * math.sin(t)), y + s * (a * flip * math.sin(t) + b * math.cos(t))) for a, b in p]


def lit(d, col=PAPER, dark=PAPER_D, w=THICK, by=(6, 3), band=6, angle=38):
    """A shape with its shadow: the far edge dark, a band of hatching, the rest in the lamp.
    The dark is what a copy of the shape, moved toward the lamp, does not cover."""
    x, y = by; k = 1 + band / (math.hypot(x, y) or 1); far = "M-900 -900H1300V1200H-900Z"
    s = lambda m, *what: '<g transform="translate(%.1f %.1f)">%s</g>' % (-x * m, -y * m, "".join(what)); eo = 'fill-rule="evenodd"'
    return (shape(d, col, w) if w else flat(d, col)) + inside(d, s(k, hatch(far + d, angle, 6.4, 2.5).replace("<path", "<path " + eo)), s(1, flat(far + d, dark, eo))) + (line(d, w) if w else "")


# ---- the hands of the people at the table ----------------------------------
def hand(palm, fingers, x=0, y=0, s=1.0, r=0.0, flip=1, col=FLESH, dark=DUSK, over=(), creases=(), nails=(), w=THICK, by=(5, 2.5), joins=()):
    """A palm, the fingers that grow out of it (their roots lost in it), what is folded
    over the top, then creases and nails. All in points, from the wrist out. `joins`: where
    a thumb leaves the palm there is no edge, so the shadow is rubbed out."""
    P = lambda p: put(p, x, y, s, r, flip); F = lambda f: limb(P(f[0]), [q * s for q in f[1]]); p = blob(P(palm)); o = [shape(p, dark, w * 1.8)]
    o += [lit(F(f), col, dark, w, by) for f in fingers]; o.append(lit(p, col, dark, 0, (by[0] * 1.4, by[1] * 1.4), 8))
    o += [flat(F(f), col) for f in joins] + [lit(F(f), col, dark, w, by) for f in over]
    o += [line(bend(P(c)), THIN) for c in creases]
    for (a, b), t, q in nails: (u, v), = P([(a, b)]); t = math.radians(t * flip + r + (180 if flip < 0 else 0)); o.append(shape(oval(u, v, 6.4 * q * s, 4.7 * q * s, t), "#ffe9c4" if col == FLESH else "#e6b48c", THIN))
    return "".join(o)


def palm(**k):
    """Open, facing: the one that is read."""
    return hand([(-47, 4), (-36, -16), (-12, -24), (14, -25), (40, -14), (47, 10), (42, 44), (30, 74), (29, 130), (-29, 130), (-31, 80), (-46, 44)],
        [([(-36, 4), (-52, -36), (-63, -72)], [12, 11, 9]), ([(-15, -8), (-25, -62), (-30, -106)], [13, 12.5, 10.5]), ([(8, -10), (8, -70), (8, -120)], [13.5, 13, 11]), ([(33, -4), (40, -58), (47, -101)], [13, 12.5, 10.5]), ([(26, 58), (62, 26), (88, -14)], [19, 15, 11.5])], joins=[([(14, 58), (44, 39)], [16, 13])], **k)
def back(nailed=True, **k):
    """Laid flat, seen from above."""
    n = [((-65, -76), -107, 1), ((-31, -110), -96, 1.15), ((8, -125), -90, 1.2), ((48, -105), -80, 1.15), ((88, -14), -54, 1.15)]
    c = [[(-47, -30), (-52, -33), (-58, -31)], [(-16, -56), (-24, -60), (-32, -57)], [(0, -64), (8, -68), (16, -64)], [(31, -53), (39, -57), (47, -52)], [(-26, 8), (-30, -4)], [(-8, 4), (-10, -10)], [(12, 4), (12, -10)], [(30, 8), (33, -4)]]
    return palm(nails=n if nailed else (), creases=c, **k)
def fist(**k):
    """Closed round something upright, the fingers to us."""
    y = (-34, -9, 15, 37)
    return hand([(-30, -44), (10, -58), (48, -48), (62, -10), (60, 34), (52, 60), (60, 130), (4, 130), (2, 62), (-26, 50)], [],
        over=[([(50, q + 1), (4, q - 2), (-34, q + 2)], [13, 14.5 - i, 11.5 - i]) for i, q in enumerate(y)][::-1] + [([(56, -46), (22, -58), (-16, -40)], [16, 14.5, 11])],
        nails=[((-37, -7 + 1), 180, 1), ((-37, 17), 180, .95), ((-36, 39), 180, .85), ((-18, -39), 155, 1.1)], **k)
def pointing(**k):
    """The hand in the margin of an old book."""
    return hand([(-130, -25), (-70, -27), (-40, -36), (0, -34), (24, -26), (26, 0), (20, 54), (-14, 64), (-46, 50), (-74, 28), (-130, 26)], [([(-8, -18), (52, -22), (110, -18)], [15, 13.5, 10.5])],
        over=[([(18, 48), (-4, 51), (-22, 49)], [11, 11, 9.5]), ([(26, 27), (0, 31), (-22, 29)], [12.5, 12.5, 10.5]), ([(32, 4), (6, 8), (-20, 7)], [13.5, 13.5, 11]), ([(-52, 6), (-14, -10), (24, -4)], [18, 14.5, 11])],
        creases=[[(50, -10), (53, -16)], [(84, -9), (87, -15)]], nails=[((26, -5), 8, 1.1)], **k)
def pinch(**k):
    """Thumb and finger, and the thing they hold is at 0,0."""
    return hand([(58, -48), (92, -56), (136, -40), (200, -30), (200, 34), (136, 34), (100, 38), (62, 24), (50, -10)],
        [([(98, -36), (70, -82), (38, -92)], [12, 11, 8.5]), ([(90, -36), (60, -68), (26, -72)], [12.5, 11.5, 9.5]), ([(82, -34), (48, -54), (12, -46)], [13, 12.5, 10]), ([(76, -30), (36, -36), (3, -9)], [15, 13.5, 10]), ([(84, 20), (42, 22), (5, 7)], [18, 14, 10.5])], **k)
def cuff(x, y, w, l, r, col=WINE, dark=PLUM, trim=PAPER):
    """Where a hand comes from. It opens toward 0,0 and runs down the page, turned by r."""
    q = lambda *p: put(p, x, y, 1, r); d = "M" + " L".join("%.1f %.1f" % a for a in q((-w * .5, 8), (w * .5, 8), (w * .62, l), (-w * .62, l))) + "Z"
    return lit(d, col, dark, THICK, (9, 2), 9) + lit(blob(q((-w * .56, -6), (0, -9), (w * .56, -6), (w * .58, 10), (0, 13), (-w * .58, 10))), trim, PAPER_D, THICK, (7, 2), 7)


# ---- the ground a thing is shown on ----------------------------------------
def ground(el, x=192, y=144, r=104, kind="disc", n=16, turn=0.0):
    """The element's flat, its darker tone in the corners, and a cut light behind."""
    c, d, l = G[el]; o = [flat("M-20 -20H404V308H-20Z", d)]
    q = lambda r0, r1, m, x=x, y=y: poly(*[(x + (r1 if i % 2 else r0) * math.cos(math.pi * i / m + turn), y + (r1 if i % 2 else r0) * math.sin(math.pi * i / m + turn)) for i in range(2 * m)])
    o.append(flat(poly((54, 0), (54, -9), (330, -9), (330, 0), (362, 17), (384, 42), (393, 42), (393, 246), (384, 246), (363, 270), (330, 288), (330, 297), (54, 297), (54, 288), (21, 271), (0, 246), (-9, 246), (-9, 42), (0, 42), (22, 18)), c))
    o.append(gouge("M404 60V308H40C190 300 330 220 404 60Z", 38, 10, 5.4, d, .5))
    if kind == "disc": o += [flat(oval(x, y, r), l)]
    if kind == "sun": o += [flat(q(r * .80, r * 1.14, n), l)]
    if kind == "ring": o += [flat(oval(x, y, r), l), flat(oval(x, y, r - 11), c), flat(oval(x, y, r - 19), l)]
    if kind == "beams": o += [flat(poly((x, y), *[(x + 420 * math.cos(t), y + 420 * math.sin(t)) for t in (2 * math.pi * i / n + turn, 2 * math.pi * (i + .5) / n + turn)]), l) for i in range(n)]
    return "".join(o)
def spark(x, y, r, n=9, fill=GLOW, turn=0, inner=.45): return shape(poly(*[(x + (r if i % 2 else r * inner) * math.cos(math.pi * i / n + turn), y + (r if i % 2 else r * inner) * math.sin(math.pi * i / n + turn)) for i in range(2 * n)]), fill, MID)


# ---- things that come back -------------------------------------------------
def bar(x1, y1, x2, y2, a, col=PAPER, dark=PAPER_D, w=THICK, b=None):
    """A rail, a leg, a stick: straight, cut square."""
    t = math.atan2(y2 - y1, x2 - x1); s, c = math.sin(t) * .5, math.cos(t) * .5; b = b or a
    return lit(poly((x1 + s * a, y1 - c * a), (x2 + s * b, y2 - c * b), (x2 - s * b, y2 + c * b), (x1 - s * a, y1 + c * a)), col, dark, w, (3, 1), 3)
def chair(seat=RUST, seat_d=WINE):
    """Three quarters, its front to the left, the middle of the seat at 0,0."""
    o = [bar(68, -8, 78, 92, 13), bar(-18, -18, -16, 72, 12)]
    o += [bar(-24, y, 76, y + 13, 14) for y in (-52, -82)] + [bar(-18, -14, -26, -128, 13, b=10), bar(66, -4, 78, -114, 13, b=10)] + [lit(blob([(-36, -124), (-20, -140), (26, -140), (76, -126), (88, -110), (74, -103), (26, -112), (-26, -112)]), by=(3, 3))]
    o += [bar(-64, 14, -72, 112, 14, b=11), bar(30, 30, 34, 134, 15, b=11), bar(-66, 66, 30, 84, 9), shape(poly((-74, 8), (-22, -22), (78, -10), (38, 28)), PAPER), lit(poly((-74, 8), (38, 28), (38, 44), (-74, 22)), PAPER, PAPER_D), lit(poly((38, 28), (78, -10), (78, 5), (38, 44)), PAPER_D, PAPER_D)]
    return "".join(o) + lit(blob([(-66, 2), (-24, -26), (70, -16), (76, -8), (38, 22), (22, 24), (-54, 11)], .13), seat, seat_d, THICK, (6, 5), 7) + line("M-40 1C-10 -8 20 -10 46 -5", THIN)
def boot(col=RUST, dark=WINE):
    """Stepping off to the right, the ankle at 0,0."""
    leg = blob([(-46, -128), (0, -120), (34, -126), (30, -60), (36, -18), (66, 6), (112, 14), (128, 34), (122, 52), (40, 54), (-44, 54), (-54, 36), (-46, 2), (-50, -60)], .15)
    return lit(leg, col, dark, THICK, (9, 5), 9) + lit(poly((-56, 50), (124, 50), (128, 64), (-6, 64), (-10, 80), (-54, 80)), PLUM, INK, THICK, (3, 3), 3) + lit(blob([(-54, -134), (-6, -124), (40, -133), (40, -106), (-6, -98), (-54, -107)], .15), PAPER, PAPER_D) + "".join(line("M%d %dL%d %d" % q, MID + .6) for q in ((-2, -84, 28, -76), (0, -62, 28, -54), (4, -40, 32, -30), (12, -18, 44, -6))) + line("M78 14C72 26 74 40 80 50", MID)
def slab(x, y, w, h, d=30, col=PAPER, dark=PAPER_D, top=None, k=26):
    """A pile of cards from the front: edges, and the back of the one on top."""
    o = [lit(poly((x, y), (x + w, y), (x + w, y + h), (x, y + h)), col, dark, THICK, (12, 0), 12)] + [line("M%d %dH%d" % (x + 5, y + j, x + w - 5 - (j * 7) % 23), 2) for j in range(7, h - 3, 7)]
    t = poly((x, y), (x + k, y - d), (x + w - k * .4, y - d), (x + w, y)); return "".join(o) + shape(t, top or FIRE) + inside(t, line(poly((x + 17, y - 6), (x + k + 9, y - d + 7), (x + w - k * .4 - 9, y - d + 7), (x + w - 14, y - 6)), MID, PAPER))
def face(w, h, art, col=PAPER, edge=FIRE):
    """One of our own cards, its middle at 0,0."""
    d = poly((-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)); q = poly((-w / 2 + 9, -h / 2 + 9), (w / 2 - 9, -h / 2 + 9), (w / 2 - 9, h / 2 - 9), (-w / 2 + 9, h / 2 - 9)); return lit(d, col, PAPER_D, THICK, (4, 3), 5) + line(q, MID, edge) + art
def sunny(r=24, n=8): return spark(0, 0, r * 1.75, n, AMBER, inner=.62) + dot(0, 0, r * .82, GLOW, MID)
def moon(r=26, fill=PAPER, w=MID): return shape("M%.1f %.1fA%s %s 0 1 0 %.1f %.1fA%.1f %.1f 0 0 1 %.1f %.1fZ" % (r * .5, -r * .87, r, r, r * .5, r * .87, r * .95, r * .95, r * .5, -r * .87), fill, w)
def profile(col=FLESH, dark=DUSK, lips=FIRE, open_=0):
    """A head looking right, cut at the shoulder. The mouth is at 40,24."""
    o = open_; d = blob([(-66, -70), (-26, -98), (16, -92), (36, -66), (37, -46), (36, -34), (52, -12), (62, 2), (55, 11), (43, 12), (52, 20 - o), (48, 26 - o), (36, 25), (47, 30 + o), (44, 38 + o), (38, 44 + o), (43, 56 + o), (32, 70 + o), (8, 72 + o), (-2, 84), (0, 112), (34, 150), (-120, 150), (-72, 104), (-70, 40), (-84, -10)], .15)
    return lit(d, col, dark, THICK, (-7, 4), 8) + flat(blob([(47, 16 - o), (54, 20 - o), (49, 26 - o), (34, 26)]), lips) + flat(blob([(34, 26), (47, 29 + o), (47, 36 + o), (38, 38 + o)]), lips) + line("M%d 25L%d 25" % (26, 45), MID)
def eye(x, y, a, iris=WATER, look=0, w=MID, white=PAPER, lid=True):
    """Half its width is `a`."""
    d = "M%.1f %.1fC%.1f %.1f %.1f %.1f %.1f %.1fC%.1f %.1f %.1f %.1f %.1f %.1fZ" % (x - a, y + a * .06, x - a * .45, y - a * .72, x + a * .5, y - a * .72, x + a, y, x + a * .45, y + a * .6, x - a * .5, y + a * .62, x - a, y + a * .06)
    return shape(d, white, w) + inside(d, dot(x + look, y - a * .04, a * .40, iris, w * .8), dot(x + look, y - a * .04, a * .2, INK), dot(x + look - a * .12, y - a * .18, a * .08, "#fff6dc"), hatch("M%.1f %.1fh%.1fv%.1fh-%.1fZ" % (x + a * .5, y - a, a, a * 2, a), 38, 6, 2.2) if a > 30 else "") + line(d, w)


# ---- the basics: what is done before anything is said ----------------------
@card("take-their-coat", "none")
def _(el):  # it keeps the shape of whoever took it off
    c = "M165 60C142 66 122 74 112 92C98 126 80 176 66 232L106 246C116 200 128 164 138 146C140 200 132 250 122 310H284C272 250 262 200 262 144C274 166 286 200 298 246L338 230C322 172 300 122 288 92C278 74 258 66 234 60Z"
    o = [ground(el, 200, 130, 112), lit(c, RUST, WINE, THICK, (11, 4), 11), shape("M165 60C176 50 222 50 234 60L204 138Z", WINE), inside("M165 60C176 50 222 50 234 60L204 138Z", hatch("M160 40H240V140H160Z", 38, 6.4, 2.6)), lit("M165 60L150 74L160 112L178 106L204 146Z", PAPER, PAPER_D, THICK, (3, 1), 4), lit("M234 60L250 74L240 112L224 106L204 146Z", PAPER, PAPER_D, THICK, (6, 1), 5), line("M204 146C206 200 204 250 206 300", MID)]
    o += [dot(190, y, 7, AMBER, MID) for y in (172, 214, 256)] + [lit(poly((224, 214), (262, 210), (263, 226), (225, 230)), RUST, WINE, MID, (4, 3), 4), lit(poly((139, 216), (170, 218), (169, 233), (137, 231)), RUST, WINE, MID, (4, 3), 4), line("M184 56C188 32 214 32 217 55", 5.5)]
    return o + [pinch(x=203, y=36, s=.86, r=4), cuff(338, 40, 66, 90, -86)]


@card("ask-them-to-sit", "none")
def _(el): return [ground(el, 200, 120, 112, "sun", 14), flat("M-10 238C90 222 300 226 400 244V300H-10Z", NONE_D), line("M-10 238C90 222 300 226 400 244", MID), hatch("M150 236L330 230L384 262L190 280Z", 0, 7, 3), at(182, 150, chair(), s=.96)]


@card("set-down-the-cloth", "none")
def _(el):  # two corners still held, and under it already a table
    top = "M84 92C150 100 236 100 300 92L356 164C240 176 142 176 28 164Z"; drop = "M28 164C142 176 240 176 356 164C360 190 356 214 350 232C322 216 306 246 272 232C244 220 224 250 192 236C160 222 140 250 112 234C78 218 62 246 34 232C26 212 24 190 28 164Z"
    leg = lambda x, k: bar(x, 200, x + k, 300, 26, "#7a3a34", "#3c1622")
    z = "M30 206C64 212 82 190 112 206C140 222 160 196 192 210C224 222 244 194 272 206C306 218 322 192 354 206"
    o = [ground(el, 192, 110, 118), flat("M-10 262H400V300H-10Z", NONE_D), line("M-10 262H400", MID), leg(66, -4), leg(318, 4), lit(drop, PAPER, PAPER_D, THICK, (10, 4), 10), inside(drop, line(z, 24, FIRE), "".join(shape(poly((x - 12, y + 11), (x, y - 11), (x + 12, y + 11)), PAPER, 2.8) for x, y in ((56, 205), (86, 200), (116, 208), (146, 210), (176, 206), (206, 212), (236, 206), (266, 204), (296, 210), (326, 202)))), line(drop, THICK)]
    o += [shape(top, "#f7ebcd"), inside(top, line("M100 106C160 112 226 112 284 106L326 152C230 162 150 162 58 152Z", 5, FIRE), gouge("M250 80C262 110 290 150 330 180H380L320 80Z", 38, 8, 4)), line(top, THICK), "".join(line(d, MID) for d in ("M112 180C108 196 112 208 108 224", "M192 184C196 200 190 212 194 228", "M272 180C276 196 270 208 276 222"))]
    return o + [at(192, 126, spark(0, 0, 17, 8, AIR, .2, .6), dot(0, 0, 6, GLOW, THIN)), pinch(x=304, y=90, s=.84, r=-14), pinch(x=80, y=90, s=.84, r=14, flip=-1)]


@card("light-the-lamp", "none")
def _(el):
    glass = "M118 176C84 140 100 104 122 84C130 70 128 44 126 18H178C176 44 174 70 182 84C204 104 220 140 186 176Z"
    o = [ground(el, 152, 112, 116, "sun", 18), glow(152, 116, 150, AMBER, .8), shape(glass, GLOW), inside(glass, flat("M152 160C120 138 138 104 152 70C168 104 184 138 152 160Z", AMBER), flat("M152 158C136 142 144 122 152 102C162 122 168 142 152 158Z", "#fff3cc"), hatch("M190 60H230V190H176C200 150 200 110 178 84Z", 38, 6.4, 2.5)), line(glass, THICK), line("M152 160C120 138 138 104 152 70C168 104 184 138 152 160Z", MID), line("M112 148C104 130 110 116 120 104", MID, "#fff3cc")]
    o += [lit(poly((112, 174), (192, 174), (186, 194), (118, 194)), AMBER, RUST), lit(blob([(94, 208), (112, 194), (192, 194), (210, 208), (206, 240), (178, 262), (126, 262), (98, 240)], .15), AMBER, RUST, THICK, (12, 3), 12), lit(poly((122, 260), (182, 260), (204, 310), (100, 310)), AMBER, RUST, THICK, (8, 1), 8), line("M104 222C130 234 176 234 200 222", MID)]
    return o + [bar(214, 126, 286, 164, 8, PAPER, PAPER_D, MID), glow(208, 116, 44, AMBER, .8), shape("M216 130C196 126 198 106 206 88C218 102 230 114 216 130Z", "#fff3cc", MID), pinch(x=272, y=156, s=.84, r=18), cuff(394, 214, 70, 60, -70)]


@card("shuffle-and-cut", "none")
def _(el):
    up = at(214, 118, slab(-112, 0, 214, 40, 34), r=-13)
    return [ground(el, 200, 120, 116), slab(44, 222, 232, 50, 34), up, back(x=226, y=18, s=.98, r=171, flip=-1), cuff(236, -34, 74, 60, 172)]


@card("say-their-name", "none")
def _(el):  # out loud, once, correctly: a scroll, as they spoke in the old pictures
    d = "M142 180C160 118 196 82 236 88C276 94 290 136 330 126C346 122 356 112 364 98L372 160C362 176 348 186 328 188C280 194 262 148 226 150C196 152 176 176 154 194Z"
    o = [ground(el, 262, 134, 112, "sun", 18), lit("M372 160L330 188L318 168C312 196 306 214 296 232L322 226L336 246C350 222 362 196 372 160Z", PAPER_D, "#8a6a70", THICK, (4, 2), 5), lit(d, PAPER, PAPER_D, THICK, (3, 8), 8)]
    o += [line("M186 142C196 104 212 102 208 122C204 140 220 104 230 112C238 120 222 138 236 134C250 130 246 118 256 126C268 136 252 150 268 152C284 154 278 140 292 150C308 162 330 160 350 128", MID + 1.2, FIRE)]
    return o + [at(74, 142, profile(open_=8), s=1.22), at(74, 142, line("M-2 -40C8 -48 20 -46 26 -40", MID + 1), line("M2 -28C10 -22 20 -22 26 -28", MID), lit(blob([(-72, -62), (-30, -104), (22, -96), (38, -66), (10, -72), (-8, -48), (-20, -10), (-26, 40), (-44, 90), (-100, 90), (-100, -10)], .15), "#6e2f1e", "#2a1220", THICK, (6, 3), 8), line("M20 -86C-10 -84 -36 -50 -44 10", THIN), line("M-4 -92C-40 -84 -60 -40 -62 20", THIN), s=1.22)]


@card("turn-the-top-card", "none")
def _(el): return [ground(el, 170, 130, 114), slab(34, 218, 210, 50, 38), at(176, 120, face(124, 168, sunny(28, 9)), r=-17), pinch(x=250, y=136, s=.98, r=8), cuff(380, 158, 78, 60, -80)]


@card("stir-the-soup", "none")
def _(el):  # from above, and you do not look at what goes in
    o = [ground(el, 190, 160, 150), lit(oval(180, 158, 158, 150), "#4a3442", INK, THICK + 1, (12, 8), 12), shape(oval(180, 158, 130, 123), AMBER), inside(oval(180, 158, 130, 123), flat("M320 40V300H60C230 300 300 200 290 60Z", RUST), hatch("M300 40V300H40C200 270 270 190 262 40Z", 38, 7, 2.8))]
    sp = [(180 + (8 + 4.7 * i) * math.cos(i * .52), 158 + (8 + 4.5 * i) * math.sin(i * .52)) for i in range(24)]
    o += [line(bend(sp), 9, GLOW), at(112, 112, moon(27, PAPER), r=-20), at(226, 222, spark(0, 0, 26, 5, PAPER, .3)), at(112, 214, shape("M0 -28C22 -14 22 14 0 28C-22 14 -22 -14 0 -28Z", EARTH, MID), line("M0 -24V24", THIN), r=50)]
    return o + [bar(214, 132, 392, -4, 20, PAPER, PAPER_D), at(196, 146, lit(oval(0, 0, 40, 27), PAPER, PAPER_D, THICK, (7, 5), 7), line(oval(-3, -2, 24, 14), MID), r=-37)]


@card("whatever-is-in-season", "none")
def _(el):
    t = blob([(-6, -70), (44, -70), (82, -40), (88, 6), (62, 44), (26, 66), (8, 100), (-4, 158), (-14, 100), (-34, 66), (-72, 42), (-94, 4), (-84, -42), (-46, -70)], .16)
    leaf = lambda r, l, c, d: at(0, -62, lit(blob([(0, 0), (-16, -l * .3), (-32, -l * .5), (-20, -l * .62), (-34, -l * .8), (-8, -l * .92), (2, -l), (12, -l * .92), (34, -l * .8), (22, -l * .62), (32, -l * .46), (14, -l * .3)], .2), c, d, THICK, (6, 2), 6), line("M0 -6C2 -40 -2 -60 1 -%d" % (l * .85), MID), r=r)
    return [ground(el, 176, 156, 112, "sun", 13), at(158, 156, leaf(-46, 118, EARTH, EARTH_D), leaf(48, 124, EARTH, EARTH_D), leaf(2, 150, "#7d9a4e", EARTH_D), lit(t, PAPER, PAPER_D, THICK, (12, 5), 12), inside(t, flat("M-120 -100H120V-22C80 2 50 -26 20 -8C-10 8 -50 -22 -120 0Z", "#8a2f4c"), hatch("M44 -90H120V20H70C80 -20 70 -50 40 -80Z", 38, 6.4, 2.6)), line(t, THICK), line("M-24 70C-10 74 0 74 12 70M-16 92C-8 95 -2 95 4 92M-60 18C-50 24 -40 26 -30 25", MID), line("M-4 150C-8 166 4 172 0 190M-10 112C-24 122 -26 134 -38 138", MID), r=38, s=.94)]


# ---- water -----------------------------------------------------------------
@card("pour-the-tea", "water")
def _(el):
    body = blob([(-76, -10), (-58, -58), (0, -76), (58, -58), (76, -10), (62, 40), (30, 62), (-30, 62), (-62, 40)], .17); sp = "M-60 -18C-96 -14 -98 -56 -132 -70L-146 -50C-124 -36 -118 26 -60 36Z"
    o = [ground(el, 226, 126, 120), shape("M94 118C88 130 88 170 90 214H108C106 170 108 136 112 122Z", AMBER), line("M101 130V206", THIN, GLOW)]
    o += [at(232, 112, line("M64 -30C128 -54 132 44 58 34", 17 + 2 * THICK), line("M64 -30C128 -54 132 44 58 34", 17, PAPER), lit(sp, PAPER, PAPER_D, THICK, (2, 5), 5), lit(body, PAPER, PAPER_D, THICK, (13, 6), 13), inside(body, line("M-84 -28C-30 -10 30 -10 84 -28", 15, WATER), line("M-84 -36C-30 -18 30 -18 84 -36M-84 -18C-30 0 30 0 84 -18", MID)), line(body, THICK), lit(blob([(-40, -66), (0, -80), (40, -66), (30, -54), (0, -50), (-30, -54)]), WATER, WATER_D), dot(0, -86, 11, WATER, THICK), r=-24, s=1.12)]
    c = "M34 208H166C166 250 142 272 100 272C58 272 34 250 34 208Z"
    return o + [line("M160 222C196 214 194 252 148 250", 11 + 2 * THICK), line("M160 222C196 214 194 252 148 250", 11, PAPER), lit(c, PAPER, PAPER_D, THICK, (11, 4), 11), shape(oval(100, 209, 66, 13), AMBER), lit(oval(100, 278, 84, 11), PAPER, PAPER_D, THICK, (6, 3), 5)]


@card("sit-in-the-silence", "water")
def _(el):  # somebody who has never once filled one
    cat = "M150 262C138 214 150 168 178 140C166 120 162 96 168 66C176 72 186 78 194 86C204 82 218 82 228 86C236 78 246 70 256 64C260 96 256 120 244 140C274 168 288 214 276 262Z"; tail = "M268 250C320 262 350 232 330 206C320 194 304 204 312 216"
    return [ground(el, 212, 120, 118, "none"), dot(212, 122, 118, GLOW, MID), line(oval(212, 122, 127), 2.4, GLOW), inside(oval(212, 122, 118), dot(150, 78, 16, "#eebd6c"), dot(288, 170, 20, "#eebd6c"), dot(276, 72, 9, "#eebd6c"), dot(128, 142, 9, "#eebd6c")),
            shape("M-10 254H400V300H-10Z", WATER_D), hatch("M-10 254H400V300H-10Z", 0, 9, 3), line(tail, 21), shape(cat, "#1f1430"), inside(cat, line("M160 262C150 214 160 170 188 142C176 120 172 100 174 78", 6, "#7fa6cf"), hatch("M214 100C240 160 250 210 240 270H300V60H250Z", 38, 7, 2.6, "#4a5f94"), line("M213 150C216 180 214 210 212 240", 3, "#4a5f94")), line(tail, 9, "#1f1430"), "".join(star(x, y, 1.3) for x, y in ((44, 60), (82, 150), (356, 44), (40, 206)))]


@card("hold-their-hand", "water")
def _(el):
    a = put([(-170, 20), (-100, 14), (-50, -8), (-6, -22), (30, -8), (36, 26), (10, 54), (-40, 62), (-96, 66), (-170, 82)], 196, 150)
    o = [ground(el, 192, 144, 116)]
    o.append(hand([(-190, 10), (-104, 4), (-52, -16), (0, -28), (40, -20), (52, 14), (34, 48), (-30, 62), (-100, 64), (-190, 76)], [([(30, 34 - i * 2 + j), (74 + i, 46 + j * .6), (104 - q, 48 + j * .5)], [13, 12, 9.5]) for i, j, q in ((0, 14, 22), (0, 0, 6))], 190, 146, 1.12, -4, col=SKIN2, dark=SKIN2_D))
    y = ((-34, 6, 0), (-12, 0, 6), (10, 4, 4), (31, 16, 0))
    o.append(hand([(190, -76), (112, -62), (60, -58), (24, -48), (10, -14), (24, 26), (50, 40), (108, 26), (190, 20)], [], 204, 146, 1.12, 0,
        over=[([(32, q - 6), (-14 + a, q - 8), (-54 + a, q + 6 + b)], [13, 13, 10.5]) for q, a, b in y][::-1], nails=[((-58 + a, q + 7 + b), 160, 1.05) for q, a, b in y], joins=[([(34, q - 5), (60, q - 14)], [10, 14]) for q, a, b in y]))
    o.append(hand([(-60, -20), (-40, -30), (-30, -20), (-46, -10)], [], 190, 146, 1.12, -4, col=SKIN2, dark=SKIN2_D, over=[([(-66, -8), (-22, -44), (22, -56)], [18, 14, 11])], nails=[((25, -58), -14, 1.1)]))
    o.append(flat(limb(put([(-86, 14), (-66, 0), (-46, -18)], 190, 146, 1.12, -4), [14, 14, 11]), SKIN2))
    return o + [cuff(28, 172, 88, 60, 84, EARTH, EARTH_D), cuff(360, 112, 98, 60, -86)]


@card("say-nothing-at-all", "water")
def _(el):
    f = "M66 -20C58 70 74 158 118 214C146 250 238 250 266 214C310 158 326 70 318 -20Z"
    o = [ground(el, 192, 120, 160), lit(f, FLESH, DUSK, THICK, (26, 0), 20), flat(oval(112, 108, 27, 17), "#e08a6a"), line("M170 -10C168 30 160 52 148 70C152 88 176 80 192 90C208 80 232 88 236 70C224 52 216 30 214 -10", THICK - .6)]
    o += [flat("M128 142C152 126 178 122 192 132C206 122 232 126 256 142C234 176 150 176 128 142Z", FIRE), line("M124 142C152 138 176 136 192 142C208 136 232 138 260 142", THICK - 1), line("M160 172C178 180 206 180 224 172", MID), line("M172 222C184 228 200 228 212 222", MID)]
    return o + [pointing(x=208, y=212, s=1.3, r=-92), cuff(204, 300, 92, 40, 0)]


@card("cry-a-little-with-them", "water")
def _(el):
    T = lambda x, y, s: at(x, y, lit("M0 -44C20 -10 30 8 28 26C24 52 -24 52 -28 26C-30 8 -20 -10 0 -44Z", "#cfe4ee", "#7fa6cf", THICK / s, (7, 3), 6), line("M-14 22C-14 30 -10 36 -4 38", MID, "#ffffff"), s=s)
    return [ground(el, 192, 128, 124), line("M44 74C104 18 262 14 340 66", 17), line("M50 70C110 22 260 18 332 64", 6, "#6e2f1e"), "".join(line("M%d %dL%d %d" % q, THICK) for q in ((66, 108, 46, 96), (96, 84, 82, 66), (286, 82, 300, 62), (316, 106, 336, 92))), eye(192, 130, 142, WATER, 0, THICK + 1), line("M40 124C100 56 280 52 344 122", 11), T(118, 214, 1.0), T(262, 232, 1.32)]


@card("agree-that-it-is-unfair", "water")
def _(el):  # four straws, and whose is the short one
    o = [ground(el, 176, 110, 118, "sun", 17)]
    for x, t, l in ((128, -13, 160), (158, -4, 172), (192, 5, 126), (222, 13, 166)): o.append(at(x, 196, bar(0, 20, 0, -l, 18, FIRE if l < 140 else AMBER, FIRE_D if l < 140 else RUST), line("M-4 -%dV-%d" % (l * .8, l * .5), THIN, GLOW), r=t))
    return o + [fist(x=170, y=206, s=1.3), cuff(214, 332, 96, 40, 0)]


@card("let-them-say-the-worst-of-it", "water")
def _(el):  # in the tale it is toads
    m = "M30 122C76 36 142 22 192 52C242 22 308 36 354 122C330 226 262 262 192 262C122 262 54 226 30 122Z"; i = "M62 124C102 78 152 76 192 88C232 76 282 78 322 124C300 194 250 216 192 216C134 216 84 194 62 124Z"
    o = [ground(el, 192, 140, 130), lit(m, FIRE, FIRE_D, THICK, (10, 7), 12), shape(i, "#2a1024"), inside(i, "".join(lit("M%d 60H%dV%dQ%d %d %d %dZ" % (x, x + 34, y, x + 17, y + 14, x, y), PAPER, PAPER_D, MID, (4, 2), 3) for x, y in ((56, 108), (90, 108), (124, 112), (158, 116), (192, 116), (226, 112), (260, 108), (294, 108))), shape(blob([(86, 224), (110, 182), (192, 170), (274, 182), (298, 224), (192, 250)]), "#d9705c", MID)), line(i, THICK), line("M96 74C120 54 146 50 166 58", MID, "#f08a70")]
    toad = blob([(-66, 26), (-60, -8), (-40, -28), (-34, -48), (-18, -46), (-10, -34), (10, -34), (18, -46), (34, -48), (40, -28), (60, -8), (66, 26), (44, 40), (0, 42), (-44, 40)], .17)
    return o + [at(192, 172, lit(blob([(-86, 38), (-64, -2), (-40, 8), (-40, 34), (-56, 44)]), EARTH, EARTH_D), lit(blob([(86, 38), (64, -2), (40, 8), (40, 34), (56, 44)]), EARTH, EARTH_D), lit(toad, "#7d9a4e", EARTH_D, THICK, (8, 3), 8), dot(-25, -38, 11, GLOW, MID), dot(25, -38, 11, GLOW, MID), line("M-32 -38H-18M18 -38H32", MID + 1), line("M-42 -4C-20 12 20 12 42 -4", MID + .6), "".join(dot(x, y, 4, EARTH_D) for x, y in ((-34, 22), (-14, 28), (12, 24), (32, 24), (0, -18))), s=1.12)]


# ---- air -------------------------------------------------------------------
@card("ask-them-why", "air")
def _(el):  # it is coiled round the question, and the egg is hers
    p = [(128, 116), (126, 74), (162, 42), (214, 42), (246, 78), (232, 120), (198, 146), (184, 176), (186, 206)]; r = [17, 18, 19, 20, 20, 19, 16, 12, 5]
    o = [ground(el, 186, 124, 118, "sun", 20), lit(limb(p, r), EARTH, EARTH_D, THICK, (6, 5), 7), line(bend([(x - 4, y - 4) for x, y in p[:7]]), 8, "#a9c46c", 'stroke-dasharray="4 18"')]
    o += [at(126, 126, line("M0 30C2 44 -2 50 -10 58M0 40C4 50 6 52 12 58", MID + 1, FIRE), lit(blob([(-20, -14), (0, -22), (22, -14), (26, 10), (10, 32), (-8, 32), (-24, 10)]), EARTH, EARTH_D, THICK, (6, 3), 6), dot(-10, 4, 5.4, GLOW, 3), dot(12, 4, 5.4, GLOW, 3), r=12, s=1.1)]
    return o + [lit(oval(188, 252, 23, 27), PAPER, PAPER_D, THICK, (7, 5), 7)]


@card("name-the-feeling", "air")
def _(el):
    h = "M0 -46C-26 -96 -110 -84 -106 -12C-102 44 -40 74 0 118C40 74 102 44 106 -12C110 -84 26 -96 0 -46Z"
    t = "M-58 -28H40L64 0L40 28H-58Z"
    return [ground(el, 164, 134, 124, "sun", 15), at(150, 136, lit(h, FIRE, FIRE_D, THICK, (13, 6), 13), line("M-80 -24C-80 -48 -64 -60 -46 -58", MID + 1, "#f08a70"), r=-10, s=1.12), line("M196 60C250 40 300 80 322 134M196 60C188 90 250 120 322 134", MID), dot(196, 60, 7, INK), at(272, 184, lit(t, PAPER, PAPER_D, THICK, (5, 5), 6), dot(44, 0, 7, AIR, MID), line("M-44 -8C-36 -20 -30 -18 -32 -6C-33 4 -20 -18 -14 -10C-10 -2 -20 6 -8 2C2 -2 4 -12 10 -4C14 2 8 8 22 2M-44 14H16", MID), r=-42, s=1.18)]


@card("ask-about-the-family", "air")
def _(el):  # there is always one
    def duck(x, y, s, col=PAPER, dark=PAPER_D, flip=1): k = lambda *q: put(q, x, y, s, 0, flip); w = max(MID, THICK * min(1, s + .2)); return line("M%.1f %.1fL%.1f %.1fM%.1f %.1fL%.1f %.1f" % sum(k((-8, 44), (-10, 74), (22, 44), (24, 74)), ()), w + 1) + lit(blob(k((-74, -80), (-122, -72), (-118, -60), (-72, -58))), RUST if col == PAPER else AMBER, WINE if col == PAPER else RUST, w, (1, 3), 3) + lit(blob(k((-84, -82), (-68, -106), (-38, -104), (-26, -78), (-32, -48), (-14, -24), (20, -22), (62, -14), (108, -42), (98, 12), (52, 46), (-28, 50), (-66, 28), (-72, -8), (-62, -38), (-80, -60))), col, dark, w, (7 * s + 2, 7 * s), 7 * s + 1) + lit(blob(k((-22, -2), (10, -10), (66, -2), (40, 26), (0, 30), (-22, 18))), col, dark, MID, (3, 4), 4) + "".join(dot(a, b, 4.6 * s + 1.4, INK if col == PAPER else GLOW) for a, b in k((-60, -84)))
    return [ground(el, 160, 120, 124, "sun", 18), flat("M-10 236Q190 222 400 238V300H-10Z", AIR_D), line("M-10 236Q190 222 400 238", MID), duck(134, 164, .96), duck(166, 109, .46, GLOW, AMBER), duck(258, 206, .40, GLOW, AMBER), duck(334, 206, .40, "#3a2a4a", INK, -1)]


@card("point-out-the-pattern", "air")
def _(el):
    P = [(292, 44), (336, 96), (274, 128), (222, 74), (150, 44), (74, 66)]
    return [ground(el, 262, 86, 96, "none"), shape(oval(228, 78, 210, 104, -.06), "#33203f"), hatch(oval(228, 78, 210, 104, -.06), 38, 9, 2.4, "#553a5c"), line("M74 66L150 44L222 74L292 44L336 96L274 128L222 74", MID, GLOW)] + [at(x, y, spark(0, 0, r, 4, GLOW, math.pi / 4, .36), r=0) for (x, y), r in zip(P, (22, 17, 25, 22, 17, 20))] + [pointing(x=150, y=208, s=1.28, r=-29), cuff(32, 276, 92, 70, 62, WINE, PLUM)]


@card("ask-who-told-them-that", "air")
def _(el):  # a little bird
    e = blob([(250, 40), (296, 18), (346, 36), (364, 88), (346, 140), (316, 170), (304, 214), (270, 244), (232, 226), (226, 190), (236, 150), (224, 96)], .17)
    o = [ground(el, 150, 130, 112, "sun", 16), lit(e, FLESH, DUSK, THICK + 1, (10, 5), 10), line("M252 92C256 54 310 38 332 72C348 102 326 128 306 146C294 160 296 186 280 204", THICK), line("M262 122C270 92 304 84 304 108C304 126 280 130 276 148C272 160 284 168 274 180C262 190 250 180 252 166", THICK - .6), shape("M262 128C272 122 280 132 274 146C268 156 256 150 262 128Z", DEEP, MID)]
    b = blob([(66, -30), (40, -46), (14, -36), (-14, -6), (-60, 14), (-112, 46), (-104, 60), (-58, 54), (-20, 56), (24, 46), (52, 18), (66, -8)], .16)
    return o + [at(128, 142, line("M-10 50L-16 90M12 48L10 90M-26 92L-4 90M0 92L22 90", MID + 1), lit("M62 -30L100 -14L62 -4Z", AMBER, RUST, THICK, (2, 5), 3), lit(b, WATER, WATER_D, THICK, (4, 9), 9), flat(blob([(56, 2), (44, 26), (18, 40), (0, 30), (24, 10), (44, -4)]), PAPER), lit(blob([(4, -8), (18, 10), (-8, 32), (-62, 44), (-40, 14)]), WATER_D, INK, MID, (3, 6), 4), line("M-34 26L-6 16M-44 36L-10 28", THIN, "#7fa6cf"), dot(44, -24, 7, PAPER, MID), dot(46, -24, 2.8, INK), s=1.14, r=-6), line("M30 238C80 226 150 230 214 246", 13), line("M34 237C80 227 150 231 210 244", 5, "#a8743c")]


@card("mention-the-mother", "air")
def _(el):  # she is in the room now
    o = [ground(el, 192, 144, 134, "beams", 14), line("M150 34C100 -10 40 10 -10 -6M234 34C284 -10 340 10 400 -6", 9), line("M150 34C100 -10 40 10 -10 -6M234 34C284 -10 340 10 400 -6", 3, AMBER, 'stroke-dasharray="5 9"'), lit(oval(192, 26, 18), AMBER, RUST), dot(192, 26, 7, AIR_D, MID)]
    o += [lit(oval(192, 154, 114, 126), AMBER, RUST, THICK, (8, 5), 8), "".join(dot(192 + 101 * math.cos(t), 154 + 113 * math.sin(t), 6, GLOW, 2.6) for t in [i * math.pi / 14 for i in range(28)]), shape(oval(192, 154, 88, 100), WINE)]
    m = oval(192, 154, 88, 100); c = "#d8bd98"; h = "M38 -66C34 -98 6 -114 -26 -112C-72 -110 -96 -74 -92 -28C-92 10 -84 32 -66 36C-46 38 -38 20 -42 0C-44 -22 -22 -22 -14 -40C-6 -56 14 -54 38 -66Z"
    return o + [inside(m, hatch("M200 40H300V260H190C240 220 240 120 200 40Z", 38, 7, 2.6), at(212, 162, profile(PAPER, PAPER_D, FIRE), lit(oval(-82, -84, 34, 31), c, PAPER_D, THICK, (4, 4), 6), line("M-102 -92C-90 -106 -70 -102 -64 -88C-62 -76 -76 -70 -84 -78", MID), lit(h, c, PAPER_D, THICK, (4, 4), 6), "".join(line(d, MID) for d in ("M22 -80C-10 -92 -58 -72 -66 14", "M10 -70C-20 -72 -48 -52 -52 -10", "M-24 2C-30 8 -28 18 -20 18")), dot(-22, 27, 6, AMBER, MID), line("M10 -46C20 -46 28 -42 34 -34", MID + 1.6), line("M12 -27C18 -21 26 -22 31 -28", MID), lit("M-88 100C-50 122 -20 120 6 98L18 122C-10 148 -60 148 -104 124Z", c, PAPER_D), s=.9)), line(m, THICK)]


@card("ask-what-the-village-would-say", "air")
def _(el):  # every one of them is at the window
    def house(x, w, y, h, wall, roof, roof_d, look): return lit(poly((x, y), (x + w, y), (x + w, 300), (x, 300)), wall, PAPER_D, THICK, (10, 0), 9) + lit(poly((x - 13, y + 4), (x + w * .5, y - h), (x + w + 13, y + 4)), roof, roof_d, THICK, (9, 5), 9)
    o = [ground(el, 200, 120, 130, "sun", 20), house(146, 72, 104, 92, PAPER, WINE, PLUM, 0), line("M182 14V-10M172 2H192", MID + 1), house(18, 118, 168, 66, PAPER, RUST, WINE, 0), house(232, 128, 156, 76, PAPER, RUST, WINE, 0), house(118, 126, 206, 48, PAPER, "#8a2f4c", PLUM, 0)]
    o += [eye(182, 136, 25, WATER, 0), eye(74, 208, 29, EARTH, 6), eye(272, 198, 25, RUST, -6), eye(326, 198, 25, RUST, -6), eye(152, 242, 23, WINE, 0), eye(212, 242, 23, WINE, 0)]
    return o + [lit("M40 300V262Q52 244 64 262V300Z", WINE, PLUM, MID), lit("M288 300V256Q302 236 316 256V300Z", WINE, PLUM, MID), line("M72 122V92H92V108", THICK), at(84, 78, line("M0 0C-14 -12 10 -20 -2 -36C-10 -48 6 -52 2 -62", MID))]


# ---- fire ------------------------------------------------------------------
@card("tell-them-to-go", "fire")
def _(el):  # tonight
    wing = "".join(at(-40, 4, lit(blob([(6, 13), (-l * .3, -14), (-l * .8, -15), (-l, 2), (-l * .7, 11), (-l * .3, 14)]), PAPER, PAPER_D, THICK, (1, 5), 4), r=t) for l, t in ((78, 2), (112, 24), (132, 48)))
    return [ground(el, 200, 130, 118, "beams", 13, .2), flat("M-10 262L400 236V300H-10Z", FIRE_D), line("M-10 262L400 236", THICK), at(190, 160, boot(AMBER, RUST), wing, r=-13, s=1.12)]


@card("stand-up-mid-sentence", "fire")
def _(el):  # so far up that the head has left the picture
    b = "M120 -14C98 6 92 24 96 56C108 100 130 128 126 196H258C254 128 276 100 288 56C292 24 286 6 264 -14Z"
    o = [ground(el, 192, 96, 128, "beams", 16), lit("M112 0C76 10 58 60 46 118C42 144 46 168 52 196L92 196C88 160 96 130 122 90Z", EARTH, EARTH_D, THICK, (8, 2), 8), lit("M272 0C308 10 326 60 338 118C342 144 338 168 332 196L292 196C296 160 288 130 262 90Z", EARTH, EARTH_D, THICK, (15, 2), 10), lit(b, EARTH, EARTH_D, THICK, (28, 0), 16), lit("M146 -10L192 74L238 -10Z", PAPER, PAPER_D, THICK, (14, 0), 9), flat("M168 -10L192 38L216 -10Z", FLESH), line("M168 -10L192 38L216 -10", MID)] + [dot(192, y, 6.4, AMBER, MID) for y in (100, 130, 160)]
    o += [lit("M-10 196H394V310H-10Z", WINE, PLUM, THICK, (0, 0), 0), line("M-10 214H394", MID, AMBER), hatch("M-10 214H394V310H-10Z", 38, 9, 3)]
    o += ['<g transform="translate(%d 206) scale(1 .62)">%s</g>' % (x, back(x=0, y=0, s=.86, r=r, flip=f, w=THICK + 1)) for x, r, f in ((74, 190, -1), (310, 170, 1))]
    return o + [line(d, THICK - 1, GLOW) for d in ("M166 246L158 270", "M192 240V268", "M218 246L226 270")]


@card("give-them-one-instruction", "fire")
def _(el):  # a thread round it, so as not to forget
    x, y = 176, 82
    return [ground(el, 180, 70, 84, "sun", 12), pointing(x=196, y=176, s=1.42, r=-90), cuff(200, 300, 110, 40, 0, AMBER, RUST), "".join(line("M%d %dC%d %d %d %d %d %d" % (x - 25, k, x - 8, k + 9, x + 8, k + 9, x + 22, k - 1), 11) + line("M%d %dC%d %d %d %d %d %d" % (x - 23, k, x - 8, k + 9, x + 8, k + 9, x + 20, k - 1), 5, "#5f8fbe") for k in (y, y + 9)),
            lit(blob([(x + 20, y), (x + 40, y - 30), (x + 68, y - 26), (x + 58, y)]), WATER, WATER_D), lit(blob([(x + 20, y + 4), (x + 48, y + 10), (x + 62, y + 34), (x + 36, y + 32)]), WATER, WATER_D), dot(x + 24, y + 3, 9, WATER, THICK), line("M%d %dC%d %d %d %d %d %d" % (x + 20, y + 8, x + 26, y + 40, x + 60, y + 50, x + 92, y + 40), 11), line("M%d %dC%d %d %d %d %d %d" % (x + 20, y + 8, x + 26, y + 40, x + 60, y + 50, x + 92, y + 40), 4.6, "#5f8fbe")]


@card("make-them-promise-a-date", "fire")
def _(el):  # little fingers: there is no going back on that
    def f(x, flip, col, dark, hook): return hand([(-190, -34), (-110, -38), (-66, -50), (-24, -50), (-2, -22), (0, 24), (-10, 56), (-50, 62), (-110, 44), (-190, 44)], [], x, 172, 1.08, 6 if flip > 0 else -6, flip, col, dark, over=[([(-14, q), (-34, q + 1), (-60, q)], [13 - i * .4, 13, 11]) for i, q in enumerate((-34, -9, 15, 39))][1:][::-1] + ([hook] if hook else []))
    a = ([(-24, -36), (24, -56), (50, -40), (34, -18)], [14, 12.5, 11.5, 9.5])
    return [ground(el, 192, 96, 92, "sun", 14)] + [f(160, 1, FLESH, DUSK, a), f(226, -1, SKIN2, SKIN2_D, ([(-24, -36), (18, -30), (42, -52), (34, -78)], [14, 12.5, 11.5, 9.5]))] + [cuff(30, 160, 100, 60, 96, WATER, WATER_D), cuff(356, 160, 100, 60, -96, EARTH, EARTH_D)]


@card("send-them-out-the-back-door", "fire")
def _(el):
    o = [ground(el, 192, 130, 130, "none"), shape("M112 28H282V270H112Z", "#24335e"), inside("M112 28H282V270H112Z", dot(226, 88, 46, GLOW, MID), "".join(star(x, y, 1.4) for x, y in ((136, 58), (150, 118), (136, 178))), shape("M100 214C160 200 230 204 290 216V280H100Z", "#4a5f94", MID), flat("M170 280C180 250 210 236 200 208H226C236 240 250 256 262 280Z", GLOW))]
    man = blob([(198, 106), (216, 112), (220, 132), (236, 150), (246, 200), (250, 236), (216, 242), (170, 236), (168, 196), (174, 152), (188, 134), (186, 116)], .15)
    fig = [shape(man, "#1f1430"), inside(man, line("M224 140C238 160 242 200 246 236", 6, RIM)), lit("M180 112C186 104 220 104 226 112L238 118C214 126 192 126 170 118Z", "#1f1430", INK, MID, (0, 0), 0), line("M192 240L188 258M224 240L230 258", 11), lit(poly((238, 204), (270, 204), (270, 232), (238, 232)), AMBER, RUST, MID, (4, 3), 4)]
    o.append(inside("M112 28H282V282H112Z", at(-46, -52, *fig, s=1.22)))
    return o + [lit("M96 10H298V28H112V276H96Z", PAPER, PAPER_D, THICK, (4, 3), 4), lit("M282 28H298V276H282Z", PAPER, PAPER_D, THICK, (4, 0), 4), lit("M112 28L36 -8V306L112 270Z", "#7a3a34", "#4a1a26", THICK, (8, 0), 8), line("M98 52L52 32V136L98 138ZM98 160L52 160V268L98 248Z", MID), dot(100, 150, 7, AMBER, MID), lit("M66 270H330L356 300H40Z", PAPER, PAPER_D, THICK, (4, 8), 5)]


@card("kick-the-chair-over", "fire")
def _(el): return [ground(el, 214, 130, 118, "beams", 15, .1), flat("M-10 266H400V300H-10Z", FIRE_D), line("M-10 264H400", THICK), at(236, 146, chair(AMBER, RUST), r=52, s=.98), at(150, 176, spark(0, 0, 46, 9, GLOW, .2, .5)), at(56, 176, boot(WATER, WATER_D), r=-34, s=.86), "".join(line(d, THICK - 1, GLOW) for d in ("M300 44C322 58 334 76 340 98", "M322 28C346 46 360 68 366 92"))]


@card("burn-the-letter", "fire")
def _(el):
    f = "M250 258C176 250 178 176 208 138C210 150 214 156 220 156C214 112 236 72 278 34C274 72 296 86 314 116C322 108 324 100 324 90C366 140 372 252 250 258Z"
    g = "M262 248C210 240 222 186 242 166C244 176 248 178 254 178C252 146 268 122 284 108C284 136 312 160 316 190C320 226 300 248 262 248Z"
    j = ((92, -72), (76, -54), (84, -38), (60, -26), (66, -6), (44, 0), (48, 22), (28, 32), (36, 52), (20, 72)); e = poly((-112, -72), *j, (-112, 72))
    return [ground(el, 250, 130, 130, "sun", 14), glow(268, 150, 160, AMBER, .75), at(156, 176, lit(e, PAPER, PAPER_D, THICK, (6, 6), 8), inside(e, line("M-112 -72L0 18L112 -72M-112 72L-30 -6M112 72L30 -6", THICK - 1), line("M" + " L".join("%d %d" % q for q in j), 30, "#a8743c"), line("M" + " L".join("%d %d" % q for q in j), 15, "#3a2020")), line(e, THICK), lit(oval(0, 14, 25), FIRE, FIRE_D, THICK, (5, 4), 5), at(0, 14, moon(12, FIRE_D, 0)), r=-14, s=1.08), '<g transform="translate(22 0)">', shape(f, "#e8622e"), shape(g, AMBER, MID), flat("M266 242C240 236 256 208 268 180C286 206 298 236 266 242Z", "#fff0b8"), "</g>"] + [dot(x, y, r, GLOW, 2.6) for x, y, r in ((180, 96, 5), (214, 50, 6.5), (338, 54, 6), (358, 92, 4.4))]


@card("read-for-yourself", "fire")
def _(el):
    e = eye(0, -10, 32, FIRE, 0, MID, "#fff3d6"); o = [ground(el, 192, 110, 124, "sun", 18)]
    for x, y, r, a in ((108, 122, -29, at(-6, -22, moon(27, AMBER))), (262, 120, 28, at(10, -26, sunny(19, 8))), (184, 98, -1, e + line("M-26 -40L-32 -52M0 -46V-60M26 -40L32 -52", MID))): o.append(at(x, y, face(108, 166, a, edge=WINE), r=r))
    return o + [fist(x=188, y=214, s=1.18), cuff(224, 318, 90, 40, 0, WATER, WATER_D)]


@card("tell-them-to-have-it-out", "fire")
def _(el):  # arms of the household: they cross where both can be seen
    pan = at(206, 166, bar(0, -40, 0, 146, 24, "#4a3442", INK), lit(oval(0, -112, 74), "#4a3442", INK, THICK, (9, 5), 9), shape(oval(0, -112, 54), "#1f1430", MID), inside(oval(0, -112, 54), line("M-38 -114C-36 -138 -18 -152 4 -154", 7, "#8a6468")), dot(0, 128, 5, GLOW, MID), r=-50)
    pin = at(206, 166, bar(0, -166, 0, 168, 18, RUST, WINE), lit(blob([(-29, -112), (0, -121), (29, -112), (29, 108), (0, 117), (-29, 108)], .08), PAPER, PAPER_D, THICK, (10, 2), 10), line("M-12 -90C-8 -40 -14 0 -10 50M8 -30C10 0 4 50 8 90", THIN + .6), r=44)
    return [ground(el, 206, 166, 128, "beams", 12, .26), pan, pin, "".join(line(d, THICK, GLOW) for d in ("M214 70L208 34", "M236 74L246 42", "M296 176L334 170", "M292 150L324 132"))]


# ---- earth -----------------------------------------------------------------
@card("read-their-palm", "earth")
def _(el):
    k = dict(x=186, y=164, s=1.36, r=-7); L = lambda *p: line(bend(put(p, k["x"], k["y"], k["s"], k["r"])), MID + 1.2, FIRE)
    o = [ground(el, 188, 140, 134, "sun", 20), palm(**k), L((-40, 14), (-10, 20), (20, 8), (32, -8)), L((-42, 34), (-14, 36), (14, 30), (36, 16)), L((36, 22), (6, 36), (-6, 62), (-4, 88)), L((6, 66), (6, 34), (10, 2))]
    (a, b), = put([(-22, 62)], k["x"], k["y"], k["s"], k["r"]); return o + [at(a, b, spark(0, 0, 14, 5, FIRE, .3, .42))] + [line(bend(put(c, k["x"], k["y"], k["s"], k["r"])), THIN) for c in ([(0, -48), (15, -48)], [(1, -82), (15, -82)], [(28, -38), (44, -36)], [(36, -70), (50, -68)], [(-32, -42), (-18, -46)], [(-36, -74), (-22, -78)])]


@card("look-at-their-hands", "earth")
def _(el):
    k = dict(col=SKIN2, dark=SKIN2_D); g = oval(192, 116, 94)
    x, y, z = 192, 116, 1.42; u, v = 162, 222
    return [ground(el, 200, 130, 120), back(x=u, y=v, s=1.06, r=8, **k), bar(264, 188, 366, 288, 30, WINE, PLUM), dot(x, y, 108, INK), dot(x, y, 102, AMBER, 0), dot(x, y, 94, G["earth"][2], THICK), inside(g, back(x=x + (u - x) * z, y=y + (v - y) * z, s=1.06 * z, r=8, w=8, **k), flat("M%d %dL%d %dL%d %dL%d %dZ" % (x - 80, y - 20, x - 10, y - 100, x + 24, y - 100, x - 80, y + 24), PAPER, 'opacity=".4"')), line(g, THICK)]


@card("count-it-out-in-coins", "earth")
def _(el):
    r = random.Random(7); o = [ground(el, 196, 120, 124, "sun", 18), flat("M-10 248H400V300H-10Z", EARTH_D), line("M-10 248H400", MID)]
    def pile(x, y, n, a, b, h):
        q = [];
        for i in range(n): dx = r.uniform(-5, 5); u, v = x + dx, y - i * h; d = "M%.1f %.1fV%.1fA%s %s 0 0 0 %.1f %.1fV%.1fZ" % (u - a, v - h, v, a, b, u + a, v, v - h); q += [lit(d, AMBER, RUST, MID + .8, (a * .3, 0), a * .22), shape(oval(u, v - h, a, b), GLOW, MID + .8)]
        return "".join(q) + line(oval(u, v - h, a * .68, b * .62), THIN) + at(u, v - h, star(0, 0, a / 30, RUST), s=1)
    return o + [pile(290, 236, 5, 52, 17, 17), pile(96, 244, 7, 54, 18, 17), pile(196, 268, 10, 58, 20, 18.5), at(310, 90, lit(oval(0, 0, 40), GLOW, AMBER, THICK, (6, 4), 7), line(oval(-1, -1, 28), THIN), star(0, 0, 1.5, RUST), r=0), line("M262 58L250 44M258 92H238M300 38L296 20", THICK - 1, GLOW)]


@card("check-the-date", "earth")
def _(el):  # it has not changed
    p = "M-92 -70H92V70C92 104 60 116 34 112H-92Z"
    return [ground(el, 192, 140, 126), at(190, 150, lit("M-98 -76H100V122H-98Z", PAPER_D, "#8a6a70", THICK, (6, 6), 6), lit(p, PAPER, PAPER_D, THICK, (7, 0), 7), lit("M34 112C52 92 48 82 42 72C62 80 82 80 92 70C92 104 60 116 34 112Z", PAPER_D, "#8a6a70", THICK, (3, 5), 4), lit("M-98 -112H98V-62H-98Z", FIRE, FIRE_D, THICK, (7, 5), 7), "".join(lit("M%d -128H%dV-92H%dZ" % (x - 8, x + 8, x - 8), "#4a3442", INK, THICK, (3, 0), 2) for x in (-54, 54)), at(0, -84, line("M-20 0H20", 8, PAPER)), words(-4, 82, "13", 158), line(oval(-8, 28, 78, 58, -.1), THICK, FIRE), r=-6, s=1.04)]


@card("weigh-what-they-brought", "earth")
def _(el):
    pan = lambda x, y, *w: line("M%d %dL%d %dM%d %dL%d %d" % (x, y, x - 56, y + 104, x, y, x + 56, y + 104), MID) + "".join(w) + lit("M%d %dH%dC%d %d %d %d %d %dZ" % (x - 66, y + 104, x + 66, x + 50, y + 142, x - 50, y + 142, x - 66, y + 104), AMBER, RUST, THICK, (10, 4), 10)
    b = lit(blob([(-46, 26), (-42, -8), (-14, -28), (14, -28), (42, -8), (46, 26), (24, 40), (-24, 40)]), FIRE, FIRE_D, THICK, (9, 4), 9) + lit(blob([(-10, -26), (-36, -58), (-12, -54), (0, -34), (16, -58), (38, -52), (12, -26)]), FIRE, FIRE_D) + "".join(dot(x, y, 4.6, PAPER) for x, y in ((-26, 8), (-4, -6), (-6, 20), (18, 6)))
    wt = lambda x, y, s: at(x, y, lit("M-20 26L-15 -14H15L20 26Z", "#4a3442", INK, THICK, (5, 0), 5), dot(0, -20, 9, "#4a3442", THICK), s=s)
    return [ground(el, 192, 120, 124, "sun", 18), bar(196, 30, 196, 300, 15, AMBER, RUST), bar(84, 74, 310, 34, 14, AMBER, RUST), lit(oval(196, 54, 17), GLOW, AMBER), pan(86, 74, at(86, 142, b, s=1.12)), pan(308, 34, wt(290, 110, 1.1), wt(328, 118, .8)), lit("M146 300C150 270 180 262 196 262C212 262 242 270 246 300Z", AMBER, RUST)]


@card("lay-the-stones-out", "earth")
def _(el):  # neat rows, and one of them warm
    R = ("M-14 -3Q-7 -13 0 -3T14 -3M-14 8Q-7 -2 0 8T14 8", "M0 -14V14M-13 -7L13 7M13 -7L-13 7", "M6 -13A14 14 0 1 0 6 13A15 15 0 0 1 6 -13Z", "M0 -14L14 11H-14Z", "M13 0A13 13 0 1 1 12.9 -1M2 0A2 2 0 1 1 1.9 -1", "M0 -15C16 2 12 15 0 15C-12 15 -16 2 0 -15Z", "M0 0C2 -6 -7 -6 -6 1C-4 10 10 8 10 -1C9 -14 -12 -14 -15 1", "M-15 0Q0 -17 15 0Q0 17 -15 0ZM1 0A1 1 0 1 1 .9 -.5", "M0 15V-14M0 -2L-11 -11M0 -2L11 -11M0 9L-11 0M0 9L11 0"); r = random.Random(5); o = [ground(el, 196, 150, 146)]
    for j, (y, s) in enumerate(((58, .84), (138, 1.0), (228, 1.2))):
        for i in range(3):
            x = 192 + (i - 1) * 112 * s + (6, -4, 3)[j]; q = blob([(x + s * 43 * (1 + r.uniform(-.1, .08)) * math.cos(t), y + s * 32 * (1 + r.uniform(-.1, .08)) * math.sin(t)) for t in [k * math.pi / 4 for k in range(8)]]); me = (i, j) == (1, 1)
            o += [flat(oval(x + 7 * s, y + 13 * s, 45 * s, 30 * s), EARTH_D), lit(q, AMBER if me else (PAPER, "#d2c2b0", "#dccdb0")[(i + j) % 3], RUST if me else "#8a7470", THICK, (9 * s, 6 * s), 8), at(x - 4, y - 3, line(R[i + 3 * j], MID + 1.4), s=s)]
    return o


@card("ask-what-it-costs", "earth")
def _(el):  # what comes out of it when it is opened
    p = blob([(112, 160), (192, 148), (272, 160), (310, 212), (296, 262), (192, 280), (88, 262), (74, 212)], .17)
    w = lambda f: put([(0, -6), (30, -44), (70, -52), (84, -28), (66, -4), (74, 20), (50, 34), (20, 24), (0, 10)], 192, 74, 1.12, 0, f)
    o = [ground(el, 192, 96, 116, "sun", 16), shape("M96 168C96 128 288 128 288 168C260 186 124 186 96 168Z", DEEP), line("M96 166C96 118 288 118 288 166", 15), line("M98 164C100 122 284 122 286 164", 6, AMBER), lit(p, RUST, WINE, THICK, (13, 5), 13), line("M130 178C122 204 124 230 132 250M192 180V256M254 178C262 204 260 230 252 250", MID), line("M90 166C130 188 254 188 294 166", 17), line("M92 166C130 187 254 187 292 166", 7, AMBER), dot(180, 176, 9, AMBER, MID), dot(204, 176, 9, AMBER, MID)]
    for f in (-1, 1): d = blob(w(f), .17); o += [lit(d, PAPER, PAPER_D, THICK, (6, 4), 6), "".join(dot(x, y, a, c, 3) for (x, y), a, c in ((put([(54, -28)], 192, 74, 1.12, 0, f)[0], 9, RUST), (put([(52, 14)], 192, 74, 1.12, 0, f)[0], 6, WINE))), line(bend(put([(8, 0), (30, -8), (60, -6)], 192, 74, 1.12, 0, f)), THIN)]
    return o + [lit(blob([(180, 58), (192, 50), (204, 58), (203, 92), (192, 116), (181, 92)]), "#8a6468", PLUM, THICK, (4, 1), 4), line("M182 76H202M183 90H201", THIN), line("M186 52C180 36 168 28 156 30M198 52C204 36 216 28 228 30", MID), line("M192 126V138", MID, GLOW, 'stroke-dasharray="3 9"')]


@card("draw-the-house-on-paper", "earth")
def _(el):
    return [ground(el, 192, 144, 134), at(172, 150, lit("M-134 -96H122V100H-134Z", PAPER, PAPER_D, THICK, (7, 6), 7), line("M-96 66V-18L-18 -72L60 -18V66ZM-96 -18H60M-18 -18V66M-18 28H60", THICK - .4, WATER_D), line("M-70 66V28H-44V66M-70 4H-44V16H-70ZM10 -6H34V12H10Z", MID, WATER_D), line("M2 56V38M2 50H40V56M40 50V44C30 40 22 42 18 48", MID, FIRE), r=-7),
            at(246, 186, lit(poly((0, 0), (34, -30), (178, -30), (178, 8), (34, 8)), AMBER, RUST, THICK, (0, 11), 6), shape("M0 0L34 -30C30 -18 38 -14 32 -10C38 -4 30 0 34 8Z", PAPER), shape("M0 0L14 -12L12 3Z", INK, 2), line("M36 -16H178", THIN), r=-34)]


# ---- the example mod's own card, written in its folder and not in the game's
@card("warm-the-cup", "water")
def _(el):
    c = "M112 112H272C272 172 246 202 192 202C138 202 112 172 112 112Z"
    fl = "M192 216C168 238 172 262 192 268C212 262 216 238 192 216Z"
    steam = [line("M%d 88C%d 68 %d 52 %d 30" % (x, x - 18, x + 18, x), 11 + 2 * THICK) + line("M%d 88C%d 68 %d 52 %d 30" % (x, x - 18, x + 18, x), 11, "#cfe4ee") for x in (158, 192, 226)]
    return [ground(el, 192, 136, 118)] + steam + [line("M268 126C322 116 318 178 256 172", 15 + 2 * THICK), line("M268 126C322 116 318 178 256 172", 15, PAPER), lit(c, PAPER, PAPER_D, THICK, (13, 4), 13), shape(oval(192, 112, 80, 15), AMBER), line("M126 142C150 154 234 154 258 142", 6, WATER),
            shape("M168 262H216V300H168Z", PAPER), shape(fl, GLOW), flat("M192 236C182 246 184 258 192 262C200 258 202 246 192 236Z", AMBER)]


def main(a):
    root = OUT
    if a[:1] == ["--to"]: root, a = a[1], a[2:]
    jobs = [("card/" + s, fn(el), W, H, False, 2.6) for s, (fn, el) in CARD.items() if not a or s in a]
    for name, im in draw(jobs, 2).items():
        p = os.path.join(os.path.join(HERE, "../../godot/mods_example/example_mod/art") if root == OUT and name[5:] == "warm-the-cup" else root, name + ".webp"); os.makedirs(os.path.dirname(p), exist_ok=True)
        # Flats are smaller, and their edges cleaner, kept as the few colours they are; a glow is not a flat.
        if name[5:] in GLOWS: im.save(p, quality=84, method=6)
        else: im.quantize(64, dither=0).convert("RGB").save(p, lossless=True, method=6)
        print("wrote", name, im.size, flush=True)


if __name__ == "__main__": main(sys.argv[1:])
