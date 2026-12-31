"""The people, facing you across the table: a court of ten, each cut in ink by one lamp.

    python folk.py [slug ...]              draws them where the game looks
    python folk.py [slug ...] --look DIR   draws a sheet of them there, and nothing else

Each is pieces the game moves against each other (scenes/Sitter.gd): body, and at each
of three moods a head and the same head with its eyes shut. The framed portrait the map
shows is those pieces in front of a cut glow.

Everything is drawn around x = 0 on a sheet 600 wide whose pieces are 800 pixels, so a
unit is about seven tenths of a pixel at the table. What the eye must see there: the
silhouette, the two halves of the face, the brows, the crack. The table's edge comes at
about y = 428, and the head turns about (0, 360)."""
import sys
from ink import *

W = 4.8                      # the outside line; inside lines are brushes, thick to thin
MOODS = (("", 0.0), ("-softer", .5), ("-mended", 1.0))


# ---- the hand ------------------------------------------------------------------
def mix(a, b, t):
    p = [[int(c[i:i + 2], 16) for i in (1, 3, 5)] for c in (a, b)]; return "#%02x%02x%02x" % tuple(round(x + (y - x) * t) for x, y in zip(*p))
def flip(P): return [(-p[0],) + tuple(p[1:]) for p in P]
def move(P, dx=0, dy=0): return [(p[0] + dx, p[1] + dy) + tuple(p[2:]) for p in P]


def run(P, closed=False, k=10):
    """The curve through these points. A point with a third value is a corner."""
    n = len(P); out = []; last = n if closed else n - 1
    for i in range(last):
        a, b = P[i], P[(i + 1) % n]; p = P[i - 1] if (i or closed) else a; q = P[(i + 2) % n] if (closed or i + 2 < n) else b
        ta = (0, 0) if len(a) > 2 else ((b[0] - p[0]) / 6, (b[1] - p[1]) / 6); tb = (0, 0) if len(b) > 2 else ((q[0] - a[0]) / 6, (q[1] - a[1]) / 6)
        c, d = (a[0] + ta[0], a[1] + ta[1]), (b[0] - tb[0], b[1] - tb[1])
        for j in range(k):
            t = j / k; u = 1 - t; out.append(tuple(u ** 3 * a[z] + 3 * u * u * t * c[z] + 3 * u * t * t * d[z] + t ** 3 * b[z] for z in (0, 1)))
    if not closed: out.append(tuple(P[-1][:2]))
    return out


def pen(Q, closed=True): return "M" + "L".join("%.1f %.1f" % q for q in Q) + ("Z" if closed else "")
def loop(P): return pen(run(P, True))
def both(P):
    """A symmetrical outline from its right half, top to bottom."""
    return P + flip(P[::-1])


def brush(P, w=4.0, ink=INK, a=.12, b=.12, peak=.5):
    """A stroke that swells and thins, as a loaded brush does: every inside line is one."""
    Q = run(P); n = len(Q) - 1; L, R = [], []
    for i, (x, y) in enumerate(Q):
        t = i / n; m = a + (1 - a) * math.sin(math.pi / 2 * t / peak) if t < peak else b + (1 - b) * math.sin(math.pi / 2 * (1 - t) / (1 - peak))
        p, q = Q[max(0, i - 1)], Q[min(n, i + 1)]; dx, dy = q[0] - p[0], q[1] - p[1]; l = math.hypot(dx, dy) or 1; h = w * m / 2; L.append((x - dy / l * h, y + dx / l * h)); R.append((x + dy / l * h, y - dx / l * h))
    return flat(pen(L + R[::-1]), ink)


def between(A, B, n, w=2.4, ink=INK, **k):
    """n strokes going from the curve A to the curve B: hair, a beard, folds."""
    return "".join(brush([(p[0] + (q[0] - p[0]) * i / max(1, n - 1), p[1] + (q[1] - p[1]) * i / max(1, n - 1)) for p, q in zip(A, B)], w, ink, **k) for i in range(n))


def cuts(E, long=24, gap=5.6, w=2.7, ang=218, ink=INK, vary=.35, seed=1):
    """The half-shadow: a wedge at every step of the edge E, its thick end in the dark
    and its point in the light. A gouge leaves this; a pattern of lines does not."""
    r = random.Random(seed); Q = run(E); o = []; a = math.radians(ang); dx, dy = math.cos(a), -math.sin(a); step = 0
    for p, q in zip(Q, Q[1:]):
        # spaced by how far apart the cuts lie, not by how long the edge is
        step += abs((q[0] - p[0]) * -dy + (q[1] - p[1]) * dx)
        while step >= gap:
            step -= gap; l = long * (1 - vary * r.random()); x, y = q; o.append("M%.1f %.1fL%.1f %.1fL%.1f %.1fZ" % (x - dx * 4 - dy * w / 2, y - dy * 4 + dx * w / 2, x + dx * l, y + dy * l, x - dx * 4 + dy * w / 2, y - dy * 4 - dx * w / 2))
    return flat("".join(o), ink)


def solid(P, lit, dark, edge=None, more="", w=W, long=24, gap=5.6, rim=None, raw=False, ang=218, inner=""):
    """One thing: its flat, its shadow to the right of `edge`, the cuts between, what is
    drawn on it, its outline, and the light that catches its far side."""
    d = P if raw else loop(P); o = [flat(d, lit)]; e = ""
    if edge: E = run(edge); e = flat(pen([(E[0][0], -200)] + E + [(E[-1][0], 900), (700, 900), (700, -200)]), dark) + cuts(edge, long, gap, ang=ang)
    o.append(inside(d, inner, e, more, brush(rim, 5, RIM) if rim else "")); o.append(line(d, w)); return "".join(o)


def split(P, w0=0.0, w1=7.0, twigs=(), k=1.0, col=INK):
    """The break in them: angular, widest in the middle, with splinters."""
    n = len(P) - 1; L, R = [], []
    for i, (x, y) in enumerate(P):
        p, q = P[max(0, i - 1)], P[min(n, i + 1)]; dx, dy = q[0] - p[0], q[1] - p[1]; l = math.hypot(dx, dy); h = k * (w0 + (w1 - w0) * math.sin(math.pi * (.12 + .84 * i / n)) ** .8) / 2 * (1.12 if i % 3 else .74); L.append((x - dy / l * h, y + dx / l * h)); R.append((x + dy / l * h, y - dx / l * h))
    o = flat(pen(L + R[::-1]), col, 'stroke="%s" stroke-width="1" stroke-linejoin="miter"' % col)
    for i, dx, dy in twigs: x, y = P[i]; a = math.atan2(dy, dx); h = w1 * .32 * k; o += flat(pen([(x - math.sin(a) * h, y + math.cos(a) * h), (x + dx * k, y + dy * k), (x + math.sin(a) * h, y - math.cos(a) * h)]), col)
    return o


def crack(P, m, w=8.0, twigs=()):
    """Closed, a dark break with nothing in it. Reached, an ember at the bottom. Mended,
    it is still there and light comes out: gold, not a scar rubbed away."""
    # a break wanders; a zigzag drawn with a ruler is lightning
    r = random.Random(len(P) * 7 + int(P[0][0])); S = [P[0]] + [(b[0] * .68 + (a[0] + c[0]) * .16 + r.uniform(-1.5, 1.5), b[1] + r.uniform(-4, 4)) for a, b, c in zip(P, P[1:], P[2:])] + [P[-1]]; P = []
    for a, b in zip(S, S[1:]): t = r.uniform(.35, .65); P += [a, (a[0] + (b[0] - a[0]) * t + r.uniform(1.5, 3.2) * r.choice((-1, 1)), a[1] + (b[1] - a[1]) * t)]
    P.append(S[-1]); twigs = [(i * 2, x * 1.25, y * 1.5) for i, x, y in twigs]
    edge = split(P, 1, w, twigs, 1.0)
    if m < .25: return split(P, 5, w + 4.5, twigs, 1.12, mix(DUSK, FLESH, .42)) + edge + split(P, 0, w * .34, (), 1, DEEP)
    if m < .75: return split(P, 2, w + 2.5, twigs, 1.05) + split(P, 0, w * .66, (), 1, "#e8741c") + split(P, 0, w * .24, (), 1, GLOW)
    x = sum(p[0] for p in P) / len(P); y = sum(p[1] for p in P) / len(P); r = max(p[1] for p in P) - min(p[1] for p in P)
    d = pen(P, False); i = "b%d" % (abs(hash(d)) % 99999)
    soft = '<filter id="%s" filterUnits="userSpaceOnUse" x="-200" y="40" width="400" height="400"><feGaussianBlur stdDeviation="7"/></filter>' % i
    return soft + line(d, 20, "#ffb040", 'filter="url(#%s)"' % i) + split(P, 3, w + 4.4, [(a, b * 1.25, c * 1.25) for a, b, c in twigs], 1.05) + split(P, 2, w - .8, twigs, 1.0, "#ffe9a8") + split(P, 0, w * .4, (), 1, "#fffbe6")


# ---- a face --------------------------------------------------------------------
class Face:
    """Whose features these are. Numbers for what every face has, points for what only
    this one has; `shape` is the right half of the outline, from the crown to the chin."""
    skin, dusk, deep = FLESH, DUSK, DEEP
    shape = []
    ex, ey, ew, eh, tilt, iris, heavy, bag = 38, 226, 20, 11, 2, "#4a3a2a", 0.0, 0.0
    brow = [(14, 208), (32, 198), (58, 206)]; brow_w, brow_c, brow_r = 6.5, INK, 0
    ny, nw, nb = 280, 15, 7; hook = 0.0; ridge = None
    my, mw, up, low, lip = 310, 24, 5, 7, FIRE
    blush = .5; lines = 0.0; term_x = 16; lash = 0

    def chin(s): return max(p[1] for p in s.shape)
    def top(s): return min(p[1] for p in s.shape)

    def edge(s):
        """Where the light stops: down the forehead, the ridge of the nose, the lips."""
        r = s.ridge or [(s.nb * .55, s.ey - 6), (s.nb * .35 + s.hook, s.ny - 34), (s.nb * .5 + s.hook * .5, s.ny - 14), (s.nw * .42, s.ny - 3)]
        return [(s.term_x + 8, s.top() - 4), (s.term_x + 2, s.ey - 48), (s.term_x - 1, s.ey - 26)] + r + [(s.nw * .30, s.ny + 7), (7, s.ny + 13), (9, s.my - 5), (4, s.my), (9, s.my + 7), (4, s.my + 15), (10, (s.my + s.chin()) / 2 + 6), (3, s.chin() + 8)]

    def eye(s, q, m, shut):
        dark = q > 0; X = lambda x: q * x; ex, ey, ew = s.ex, s.ey, s.ew; skin = s.dusk if dark else s.skin
        up = (.60, .82, .92)[int(m * 2)] * (1 - s.heavy * (1 - .4 * m)); dn = (.42, .50, .34)[int(m * 2)]
        I, O = (X(ex - ew), ey + 3), (X(ex + ew), ey - s.tilt); h = s.eh; o = []
        T = [I, (X(ex - ew * .45), ey - h * up * .80), (X(ex + ew * .18), ey - h * up - (0 if m else -1)), (X(ex + ew * .68), ey - h * up * .66 - s.tilt * .5), O]
        B = [I, (X(ex - ew * .3), ey + h * dn + 1.5), (X(ex + ew * .4), ey + h * dn + 1), O]
        C = [(X(ex - ew * 1.02), ey - 3), (X(ex - ew * .5), ey - h * 1.22), (X(ex + ew * .22), ey - h * 1.42), (X(ex + ew * 1.12), ey - s.tilt - 3)]
        if shut: B = T = [I, (X(ex - ew * .4), ey + h * .40), (X(ex + ew * .3), ey + h * .50), (O[0], O[1] + 3)]
        lid = pen(run(C) + run(T)[::-1]); o.append(flat(lid, mix(skin, s.deep if dark else s.dusk, .30 if not dark else .45)))
        if not shut:
            ball = pen(run(T) + run(B)[::-1]); gx, gy = ((-3.6, 1.6), (-.6, .4), (0, 0))[int(m * 2)]; ix, iy = X(ex) + gx, ey - h * .16 + gy; r = h * .74
            o.append(flat(ball, "#e3a878" if dark else "#fbeccb")); o.append(inside(ball, dot(ix, iy, r, s.iris, 2.2), dot(ix, iy, r * .46, INK), flat(pen(run(T) + [(p[0], p[1] + 3.6) for p in run(T)][::-1]), mix(s.deep, INK, .3), 'opacity=".75"'), dot(ix - r * .34, iy - r * .30, 2.2, "#fff")))
            o.append(brush(B, 2.2, INK, .5, .5))
        o.append(brush(T[:-1] + [(O[0] + q * 3, O[1] - 1)], 5.6, INK, .35, .30, .62)); o.append(brush(C, 2.4, INK, .1, .2))
        for i in range(s.lash): a = .60 + .16 * i; p = run(T)[int(a * (len(run(T)) - 1))]; e = 1 if shut else -1; o.append(brush([p, (p[0] + q * (3 + 2 * i), p[1] + e * 5), (p[0] + q * (6 + 2.6 * i), p[1] + e * (7 - i))], 2.6, INK, 1, .1, .2))
        if s.bag: o.append(brush([(X(ex - ew * .7), ey + h * .95), (X(ex), ey + h * 1.35 + 2), (X(ex + ew * .75), ey + h * .85)], 2.6 * s.bag + .8, INK, .1, .1, .4))
        return "".join(o)

    def brows(s, m):
        o = ""
        for q in (-1, 1):
            n = len(s.brow) - 1; P = [(q * (x - (3.0 * (1 - 2 * m) if m < .5 else 0) * (1 - i / n)), y + (1 - i / n) * (6.0 - 10.5 * m) - 2.4 * m + (i / n) * (-1.5 + 2.5 * m)) for i, (x, y) in enumerate(s.brow)]
            if s.brow_r:
                r = random.Random(7 + q); Q = run(P); z = len(Q)
                for i in range(s.brow_r): t = i / s.brow_r; x, y = Q[int(t * (z - 1))]; h = s.brow_w * (1 - .5 * t); o += brush([(x - q * 3, y + h * .55), (x + q * 4, y - h * .2), (x + q * (11 + r.random() * 6), y - h * (.4 + .7 * r.random()) + t * 5)], 6.4, INK, .8, .05, .3) + brush([(x - q * 2, y + h * .45), (x + q * 4, y - h * .15), (x + q * (9 + r.random() * 4), y - h * .4 + t * 5)], 2.8, s.brow_c, .8, .05, .3)
            else: o += brush(P, s.brow_w, s.brow_c, .55, .08, .30)
        if m < .25: o += brush([(-5, s.ey - 24), (-7, s.ey - 16), (-5, s.ey - 9)], 2.6)
        return o

    def nose(s):
        ny, nw, nb = s.ny, s.nw, s.nb; o = flat(pen(run([(-nw * .80, ny + 1), (-nw * .30, ny + 6), (nw * .35, ny + 7), (nw * .5, ny - 2), (-nw * .1, ny + 1)], True)), s.dusk)
        o += brush([(-nb - 5, s.ey - 12), (-nb - 1, s.ey + 2), (-nb - 1 + s.hook * .5, s.ey + 18), (-nb - 2, ny - 26)], 3.0, INK, .3, .05, .25)
        o += brush([(-nw * .82, ny - 13), (-nw * 1.12, ny - 5), (-nw * .98, ny + 3), (-nw * .52, ny + 3)], 3.6, INK, .1, .4)
        o += brush([(-nw * .60, ny + 2), (-nw * .2, ny + 7), (nw * .18, ny + 7.5), (nw * .62, ny + 2)], 4.4, INK, .4, .4)
        o += brush([(nw * .86, ny - 12), (nw * 1.12, ny - 4), (nw * .98, ny + 3), (nw * .55, ny + 3)], 3.2, INK, .1, .4)
        return o + brush([(-nb * .1 + s.hook, s.ey + 14), (-nb * .3 + s.hook, ny - 24), (-nw * .1, ny - 9)], 2.6, mix(s.skin, "#fff2d0", .75))

    def mouth(s, m):
        c = (-4.2, -.8, 4.6)[int(m * 2)]; w = s.mw * (.94, 1, 1.10)[int(m * 2)]; y = s.my; thin = (.78, 1, .95)[int(m * 2)]
        M = [(-w, y - c), (-w * .5, y + c * .10 - .6), (0, y + 1.6 + c * .25), (w * .5, y + c * .10 - .6), (w, y - c)]; u, l = s.up * thin, s.low * thin; o = ""
        if u: o += flat(pen(run(M) + run([(w * .9, y - c - .3), (w * .24, y - u - .5), (0, y - u + 1.6), (-w * .24, y - u - .5), (-w * .9, y - c - .3)])), mix(s.lip, s.dusk, .45))
        if l: o += flat(pen(run(M) + run([(w * .86, y - c + .4), (w * .34, y + l + c * .35), (-w * .34, y + l + c * .35), (-w * .86, y - c + .4)])), s.lip) + inside("M0 0H200V600H0Z", flat(pen(run(M) + run([(w * .86, y - c + .4), (w * .34, y + l + c * .35), (-w * .34, y + l + c * .35), (-w * .86, y - c + .4)])), mix(s.lip, s.deep, .6)))
        o += brush([(-w - 3, y - c + (1.8 if c < 0 else -2.2))] + M + [(w + 3, y - c + (1.8 if c < 0 else -2.2))], 4.0, INK, .3, .3)
        return o + brush([(-w * .36, y + l + 6 + c * .3), (0, y + l + 8 + c * .3), (w * .36, y + l + 6 + c * .3)], 2.6)

    def age(s, m):
        a = s.lines; o = ""
        if a:
            for q in (-1, 1):
                o += brush([(q * (s.nw + 3), s.ny - 6), (q * (s.nw + 12), s.ny + 8), (q * (s.mw + 7 + 3 * m), s.my - 6), (q * (s.mw + 7 + 2 * m), s.my + 4 - 6 * m)], 1.6 + 2.0 * a, INK, .1, .1, .35)
                for i in range(int(3 * a)): o += brush([(q * (s.ex + s.ew + 5), s.ey - 4 + 4 * i), (q * (s.ex + s.ew + 14), s.ey - 9 + 8 * i)], 2.2, INK, .4, .1)
            for i in range(int(3.4 * a)): y = s.ey - 42 - 11 * i; o += brush([(-34 + 4 * i, y + 3), (-14, y), (6, y + 2.4), (26 - 4 * i, y - 1)], 2.4, INK, .05, .05)
        return o

    def draw(s, m, shut, under="", over="", glass=""):
        """`under`: on the skin, beneath the features (freckles). `over`: above them."""
        d = loop(both(s.shape)); E = s.edge(); Q = run(E); far = [(p[0] - 3.5, p[1]) for p in run(s.shape) if s.ey - 60 < p[1] < s.chin() - 22]
        o = [flat(d, s.skin)]; dark = flat(pen(Q + [(400, Q[-1][1]), (400, Q[0][1])]), s.dusk)
        deep = flat(pen(run([(p[0] * .80, p[1]) for p in s.shape]) + [(300, s.chin()), (300, s.top())]), s.deep)
        low = [(x * .74 - 3, y) for x, y, *_ in flip(s.shape) if y > s.ey + 24]
        jaw = cuts([(p[0], p[1]) for p in low], 30, 5.6, 2.5, 152, INK, .3) if len(low) > 1 else ""
        o.append(inside(d, '<ellipse cx="%s" cy="%s" rx="%s" ry="12" fill="%s" opacity="%s"/>' % (-s.ex - 6, s.ny - 12, 19, s.lip if s.lip != INK else FIRE, s.blush * (.75 + .35 * m)), under, jaw, cuts(E, 21, 5.4, 2.6), dark, deep, cuts([(p[0] * .80, p[1]) for p in s.shape if p[1] > s.top() + 10], 20, 5.4, 2.6, seed=3), brush(far[::6], 5.4, RIM, .05, .05)))
        o += [s.age(m), s.eye(-1, m, shut), s.eye(1, m, shut), s.nose(), s.mouth(m), glass, s.brows(m), over, line(d, W)]
        return "".join(o)


def neck(f, w=32, flare=46, base=392):
    """The body's: it goes up under the jaw, so that the head can nod over it."""
    P = [(w, 300, 1), (w, 345), (w + 4, 366), (flare, base, 1), (-flare, base, 1), (-w - 4, 366), (-w, 345), (-w, 300, 1)]; c = f.chin()
    return solid(P, f.skin, f.dusk, [(-w * .55, 300), (-w * .45, c + 6), (-w * .1, c + 18), (4, c + 32), (2, base + 4)], more=brush([(-w * .55, c + 14), (-w * .40, 372), (-6, base - 4)], 2.6) + brush([(w * .5, c + 10), (w * .36, 372), (8, base - 4)], 2.6, f.deep), long=22)


def bust(w, y, lit, dark, slope=.30, more="", nk=44, rim=True, edge=None):
    """Shoulders and chest: w wide, the neckline at y."""
    s = y + w * slope; P = [(nk, y - 8), (w * .55, y + (s - y) * .34), (w * .88, s), (w, s + 46), (w * 1.05, 620, 1)]
    return solid(both(P), lit, dark, edge or [(nk * .2, y - 20), (18, y + 34), (6, y + 90), (16, 620)], more, rim=[(nk + 10, y - 1), (w * .55, y + (s - y) * .34 + 4), (w * .87, s + 4), (w - 5, s + 44)] if rim else None, long=30, gap=6.2)


# ---- the ten -------------------------------------------------------------------
class Colette(Face):
    """The schoolteacher. Upright, tired, corrected in red. A bun nobody has seen undone."""
    shape = [(0, 128), (46, 134), (78, 164), (83, 206), (80, 246), (66, 292), (44, 326), (20, 346), (0, 350)]
    brow = [(14, 207), (32, 194), (58, 203)]; iris = "#4c6a5a"; lash = 1; ex, ey, ew, eh = 39, 226, 19, 12; ny, nw, nb = 281, 14, 6; my, mw = 308, 22; brow_c = "#3a1812"; lines = .25
    HAIR, HAIR_D = "#7a3420", "#2a1220"

    def body(s):
        coat = bust(172, 380, "#44603c", "#1c2a24", .27, more=between([(-60, 392), (-96, 440), (-104, 620)], [(-150, 430), (-160, 470), (-160, 620)], 4, 3) + brush([(0, 400), (3, 480), (0, 620)], 4, INK, 1, 1) + "".join(dot(9, y, 6, AMBER, 3) for y in (446, 486, 526)) + between([(70, 400), (100, 450), (110, 620)], [(140, 424), (150, 470), (150, 620)], 3, 3, "#3f5a44"))
        L = [(0, 412, 1), (-22, 442, 1), (-84, 410, 1), (-64, 378), (-48, 364), (-34, 384), (0, 412, 1)]
        col = solid(L, PAPER, "#8a6a70", more=cuts([(-50, 364), (-28, 392), (0, 414)], 22)) + solid(flip(L), "#8a6a70", "#8a6a70", more=cuts([(84, 380), (60, 420), (22, 446)], 40, w=3.2))
        cameo = '<ellipse cx="0" cy="410" rx="13" ry="16" fill="%s" stroke="%s" stroke-width="4"/><path d="M-6 404a7 8 0 0 1 8 -4" fill="none" stroke="%s" stroke-width="3" stroke-linecap="round"/>' % (FIRE, INK, PAPER)
        pencil = at(-104, 452, solid([(-5, -36, 1), (0, -50, 1), (5, -36, 1), (5, 40, 1), (-5, 40, 1)], FIRE, FIRE_D, [(1, -50), (1, 40)], w=3.4), r=8)
        return neck(s, 30, 44) + coat + col + cameo + pencil

    def head(s, m, shut):
        ink, lite = INK, "#a85a38"
        bun = solid([(0, 128), (-34, 118), (-50, 92), (-36, 66), (0, 56), (36, 66), (50, 92), (34, 118)], s.HAIR, s.HAIR_D, [(12, 50), (24, 84), (12, 128)], between([(-6, 126), (-46, 96), (-24, 62), (4, 58)], [(6, 126), (0, 96), (6, 74), (8, 58)], 6, 3) + between([(10, 126), (22, 100), (18, 70), (8, 58)], [(12, 126), (50, 98), (30, 64), (12, 58)], 4, 2.6, lite), long=14)
        pin = line("M-84 66 L78 100", 9) + line("M-84 66 L78 100", 3.4, RIM) + dot(-86, 65, 10, FIRE, 4) + dot(-89, 62, 2.6, PAPER)
        # one wing of hair a side, parted, tucked behind the jaw
        wing = [(0, 112), (-52, 118), (-92, 158), (-99, 212), (-93, 262), (-82, 290, 1), (-76, 262), (-80, 214), (-66, 172), (-34, 148), (0, 138, 1)]
        L = solid(wing, s.HAIR, s.HAIR_D, more=between([(-2, 116), (-50, 124), (-88, 162), (-94, 214), (-86, 280)], [(-2, 134), (-38, 146), (-70, 176), (-83, 214), (-82, 270)], 7, 3))
        R = solid(flip(wing), s.HAIR_D, s.HAIR_D, more=flat(pen(run([(0, 108), (40, 116), (22, 134), (0, 142)], True)), s.HAIR) + between([(2, 116), (50, 124), (88, 162), (94, 214), (86, 280)], [(2, 134), (38, 146), (70, 176), (83, 214), (82, 270)], 6, 2.4, lite), rim=[(16, 114), (56, 120), (92, 160), (97, 212), (92, 256)])
        g = "".join('<ellipse cx="%s" cy="228" rx="27" ry="26" fill="%s" fill-opacity=".10" stroke="%s" stroke-width="%s"/>' % (q * 39, GLOW, INK if q < 0 else RIM, 3.2 if q < 0 else 3) for q in (-1, 1)) + brush([(-13, 225), (0, 218), (13, 225)], 3.4, INK, .8, .8) + brush([(-66, 224), (-80, 220)], 3, INK, 1, 1) + brush([(66, 224), (80, 220)], 3, RIM, 1, 1)
        return bun + pin + s.draw(m, shut, glass=g) + L + R + crack([(20, 142), (10, 164), (24, 180), (9, 202), (16, 222), (13, 244), (31, 262), (24, 284)], m, 8, [(2, 16, -9), (3, -13, 8), (5, 15, 6)])


def ear(f, q, x, y, h=26, out=15):
    lit, dark = (f.skin, f.dusk) if q < 0 else (f.dusk, f.deep)
    P = [(q * (x - 6), y - h * .5), (q * (x + out * .7), y - h * .62), (q * (x + out), y - h * .25), (q * (x + out * .7), y + h * .25), (q * (x + 2), y + h * .55), (q * (x - 8), y + h * .4)]
    return shape(loop(P), lit, W) + brush([(q * (x + 1), y - h * .30), (q * (x + out * .62), y - h * .34), (q * (x + out * .60), y), (q * (x + 3), y + h * .16)], 3, INK if q < 0 else f.deep)


def pair(P, lit, dark, more="", more_d="", rim=None, edge=None, w=W):
    """The same thing on both sides of the head: P on the lamp's side, its mirror in shadow."""
    return solid(P, lit, dark, edge, more, w=w) + solid(flip(P), dark, dark, more=more_d, rim=rim, w=w)


def clumps(C, col, dark, lite, w=W, at_x=8):
    """Curls: discs that share one outline, a whorl in each."""
    o = "".join(dot(x, y, r + w / 2, INK) for x, y, r in C) + "".join(dot(x, y, r - w / 2, col if x < at_x else dark) for x, y, r in C)
    for i, (x, y, r) in enumerate(C):
        a = i * 1.9; P = [(x + r * k * math.cos(a + t), y + r * k * math.sin(a + t)) for t, k in ((0, .78), (1.1, .74), (2.3, .66), (3.5, .50), (4.8, .30))]; o += brush(P, 3.4, INK if x < at_x else lite, .3, .1)
    return o


class Perrot(Face):
    """The laundress. Broad, warm, scrubbed red; her kerchief knotted on top, a sheet over
    one shoulder and the pegs still on it."""
    skin, dusk, deep = "#efb98a", "#75303a", "#421a2e"
    shape = [(0, 140), (52, 146), (88, 176), (97, 220), (96, 262), (84, 306), (56, 338), (26, 352), (0, 355)]
    brow = [(15, 212), (34, 201), (62, 211)]; brow_w, brow_c = 7.5, "#4a2a1e"; ex, ey, ew, eh, tilt, iris, bag = 42, 232, 19, 12, -1, "#5a3a1e", .5
    ny, nw, nb = 281, 20, 8; my, mw, up, low = 313, 25, 6, 9; blush = .95; lines = .34; lip = "#b8433a"; lash = 1

    def body(s):
        dress = bust(196, 382, "#6a7f3e", "#28351f", .24, nk=50, more=between([(-70, 400), (-60, 460), (-70, 620)], [(-16, 404), (-20, 460), (-16, 620)], 4, 3) + between([(60, 410), (80, 460), (80, 620)], [(150, 430), (160, 470), (160, 620)], 4, 3, "#4f6632"))
        neckline = solid([(-54, 372, 1), (-30, 400), (0, 410), (30, 400), (54, 372, 1), (62, 384, 1), (34, 416), (0, 428), (-34, 416), (-62, 384, 1)], PAPER, "#8a6a70", [(4, 370), (8, 440)], w=4)
        neckline = solid([(-58, 372, 1), (-30, 404), (0, 414), (30, 404), (58, 372, 1), (0, 362)], s.skin, s.dusk, [(-4, 350), (4, 380), (2, 420)], brush([(-34, 386), (-14, 390), (-4, 398)], 3)) + neckline
        sheet = [(-60, 366, 1), (-104, 370), (-160, 398), (-196, 430), (-208, 500), (-212, 620, 1), (-88, 620, 1), (-84, 520), (-74, 440), (-44, 396, 1)]
        sheet = solid(sheet, "#f6ead0", "#b99a9a", [(-60, 360), (-96, 420), (-112, 500), (-112, 620)], between([(-74, 376), (-130, 420), (-150, 500), (-150, 620)], [(-150, 402), (-186, 450), (-194, 520), (-194, 620)], 4, 3.4), long=26)
        peg = lambda x, y, r: at(x, y, solid([(-7, -20, 1), (7, -20, 1), (8, 22, 1), (2, 22, 1), (0, 2, 1), (-2, 22, 1), (-8, 22, 1)], "#d59a4c", "#7a4a26", [(2, -22), (2, 24)], w=3.4, long=0.1) + line("M-8 -6H8", 3), r=r)
        return neck(s, 40, 56, 396) + dress + neckline + sheet + peg(-78, 384, 40) + peg(-126, 392, 24) + peg(-170, 418, 14)

    def head(s, m, shut):
        red, redd = "#b8362c", "#5c1626"; dots = lambda D, c: "".join(dot(x, y, 4.6, c) for x, y in D)
        hair = solid([(-94, 200), (-80, 160), (-40, 146), (4, 150, 1), (-10, 166), (-44, 178), (-68, 200), (-84, 240, 1)], "#a5754a", "#3a2230", more=between([(-88, 216), (-70, 176), (0, 154)], [(-84, 232), (-62, 192), (-6, 160)], 5, 2.8)) + solid(flip([(-94, 200), (-80, 160), (-40, 146), (4, 150, 1), (-10, 166), (-44, 178), (-68, 200), (-84, 240, 1)]), "#3a2230", "#3a2230", more=between([(88, 216), (70, 176), (0, 154)], [(84, 232), (62, 192), (6, 160)], 5, 2.4, "#8a5a48"))
        ears = "".join('<circle cx="%s" cy="292" r="10" fill="none" stroke="%s" stroke-width="8"/><circle cx="%s" cy="292" r="10" fill="none" stroke="%s" stroke-width="3.4"/>' % (q * 101, INK, q * 101, RIM) for q in (-1, 1))
        lobes = ear(s, -1, 94, 262, 30, 13) + ear(s, 1, 94, 262, 30, 13)
        cap = [(0, 92), (58, 98), (98, 138), (106, 196), (98, 240, 1), (86, 200), (52, 166), (0, 156), (-52, 166), (-86, 200), (-98, 240, 1), (-106, 196), (-98, 138), (-58, 98)]
        cap = solid(cap, red, redd, [(20, 80), (30, 120), (22, 170), (22, 250)], more=dots([(-88, 178), (-70, 142), (-44, 116), (-52, 152), (-16, 104), (-18, 138), (-94, 208)], PAPER) + dots([(88, 178), (70, 142), (46, 116), (54, 152), (94, 208)], "#c08a7a") + brush([(-8, 96), (-50, 124), (-90, 186)], 3.4) + brush([(-4, 98), (-24, 130), (-66, 168)], 3) + brush([(10, 98), (52, 128), (90, 186)], 3, "#8f3038") + brush([(8, 100), (30, 130), (64, 166)], 3, "#8f3038"), rim=[(30, 96), (60, 102), (96, 140), (103, 196)], long=30)
        tie = lambda q, a, b: solid([(q * 4, 98, 1), (q * 14, 74), (q * 40, 46), (q * 62, 48), (q * 60, 72), (q * 34, 94), (q * 6, 104, 1)], a, b, None, brush([(q * 10, 96), (q * 26, 78), (q * 48, 62)], 4))
        knot = tie(-1, red, redd) + tie(1, redd, redd) + solid([(-15, 88), (0, 82), (15, 88), (14, 106), (0, 112), (-14, 106)], red, redd, [(4, 80), (2, 114)], long=10)
        return lobes + ears + s.draw(m, shut) + hair + cap + knot + crack([(-66, 214), (-58, 236), (-70, 250), (-57, 268), (-68, 288), (-54, 306), (-60, 322)], m, 8, [(2, -14, -4), (3, 14, 3), (4, -13, 7)])


class Ambroise(Face):
    """The butcher. A bull's neck and a delicate moustache he waxes every morning."""
    skin, dusk, deep = "#dc9264", "#64242f", "#361426"
    shape = [(0, 104), (46, 108), (80, 138), (90, 190), (93, 240), (94, 290), (82, 330), (50, 356), (18, 362), (0, 360)]
    brow = [(12, 214), (34, 203), (68, 208)]; brow_w, brow_c, brow_r = 13, "#1f1216", 0; ex, ey, ew, eh, tilt, iris, heavy, bag = 41, 231, 18, 10, 1, "#3a2416", .1, .7
    ny, nw, nb = 283, 22, 10; ridge = [(9, 222), (1, 240), (9, 256), (5, 270), (10, 281)]; my, mw, up, low = 326, 22, 0, 7; lip = "#a83c30"; blush = .8; lines = .7

    def body(s):
        stripes = "".join(brush([(x, 380), (x * 1.12, 440), (x * 1.16, 620)], 8, "#a8382e" if x < 10 else "#5a1a28", 1, 1) for x in range(-196, 200, 24))
        shirt = bust(222, 376, "#ead7b4", "#7e5560", .22, nk=70, more=stripes)
        ap = solid([(-92, 400, 1), (-62, 440), (0, 448), (62, 440), (92, 400, 1), (112, 412, 1), (96, 470), (102, 620, 1), (-102, 620, 1), (-96, 470), (-112, 412, 1)], "#f4e8cc", "#94747c", [(16, 400), (24, 480), (14, 620)], more=brush([(-90, 450), (-60, 470), (0, 474)], 3), long=34, gap=6.4)
        tie = pair([(0, 392, 1), (-34, 372), (-72, 362, 1), (-78, 384), (-40, 404), (0, 412, 1)], "#c23a2b", "#6e1a22", brush([(-8, 398), (-40, 388), (-68, 376)], 3.4), brush([(8, 398), (40, 388), (68, 376)], 3, "#a03a38")) + solid([(-16, 392), (0, 386), (16, 392), (14, 412), (0, 418), (-14, 412)], "#c23a2b", "#6e1a22", [(3, 380), (2, 420)], long=10)
        blade = at(138, 366, solid([(-34, -74, 1), (30, -82, 1), (38, 30, 1), (-30, 34, 1)], "#cfc6bc", "#5a5570", [(8, -90), (0, -20), (6, 40)], dot(-20, -58, 6, NIGHT, 3) + brush([(-26, -40), (-24, 0), (-26, 30)], 3), rim=[(28, -80), (35, 28)], long=26) + solid([(-9, 32, 1), (9, 32, 1), (11, 120, 1), (-11, 120, 1)], "#8a4a26", "#3a1a20", [(2, 30), (2, 124)], dot(0, 52, 3.4, RIM) + dot(0, 80, 3.4, RIM)), r=9)
        return neck(s, 60, 84, 400) + blade + shirt + ap + tie

    def head(s, m, shut):
        lobes = ear(s, -1, 92, 246, 40, 18) + ear(s, 1, 92, 246, 40, 18)
        # what is left of his hair, a shadow of it over the ears
        stub = "".join(cuts([(q * 60, 122), (q * 82, 150), (q * 90, 196), (q * 92, 224)], 16 if q > 0 else -16, 5, 2.4, 190, INK) for q in (1, -1))
        c = (-3, 0, 5)[int(m * 2)]
        T = [(0, 295, 1), (-22, 290), (-48, 303), (-72, 302 - c), (-86, 284 - c), (-80, 266 - c), (-66, 272 - c, 1), (-76, 258 - c), (-94, 262 - c), (-102, 284 - c), (-92, 312 - c), (-62, 327), (-26, 322), (0, 309, 1)]
        st = between([(-4, 298), (-26, 297), (-50, 308), (-76, 306 - c), (-92, 284 - c)], [(-4, 307), (-28, 317), (-58, 322), (-88, 306 - c), (-98, 284 - c)], 4, 2.2, "#7a5248"); sd = between([(4, 298), (26, 297), (50, 308), (76, 306 - c), (92, 284 - c)], [(4, 307), (28, 317), (58, 322), (88, 306 - c), (98, 284 - c)], 4, 2.2, "#6e3a44")
        mo = pair(T, "#2e191c", "#1a0e18", st, sd)
        shine = brush([(-52, 134), (-36, 122), (-14, 117)], 6, "#ffd9a8", .1, .1)
        return lobes + s.draw(m, shut, under=stub + shine, over=mo) + crack([(-24, 106), (-36, 126), (-22, 142), (-40, 160), (-30, 176), (-46, 194), (-40, 208)], m, 8.5, [(2, 15, -5), (3, -15, 5), (4, 13, 6)])


class Renaud(Face):
    """The priest. All the flesh has gone out of him and left the bones and the manners."""
    skin, dusk, deep = "#efd0a4", "#5c3048", "#33182f"
    shape = [(0, 134), (44, 140), (70, 168), (75, 208), (72, 246), (60, 284), (48, 320), (30, 352), (12, 362), (0, 363)]
    brow = [(12, 212), (32, 203), (58, 214)]; brow_w, brow_c, brow_r = 8, "#b9b0aa", 7; ex, ey, ew, eh, tilt, iris, heavy, bag = 35, 233, 18, 11, -3, "#5f7f9c", .16, 1.0
    ny, nw, nb, hook = 296, 14, 6, 4; my, mw, up, low = 325, 23, 3, 4; lip = "#a85a4c"; blush = 0; lines = 1.0

    def body(s):
        blk, lite = "#2c2236", "#5a4a6c"
        coat = bust(164, 380, blk, "#150c1c", .24, nk=42, more=between([(-54, 400), (-80, 460), (-84, 620)], [(-130, 440), (-140, 490), (-140, 620)], 4, 3))
        stole = pair([(-46, 372, 1), (-78, 392), (-78, 470), (-74, 620, 1), (-30, 620, 1), (-32, 470), (-30, 392, 1)], "#7a4a94", "#3a2050", line("M-54 398H-34M-44 388V424", 5, RIM) + brush([(-72, 400), (-70, 480), (-68, 620)], 3), line("M54 398H34M44 388V424", 5, AMBER), w=4.4)
        collar = solid([(-40, 366, 1), (0, 384), (40, 366, 1), (42, 390, 1), (0, 408), (-42, 390, 1)], blk, "#150c1c", [(6, 360), (6, 410)], w=4) + solid([(-14, 379, 1), (0, 383), (14, 379, 1), (14, 401, 1), (0, 405), (-14, 401, 1)], "#fbf0d8", "#b09aa0", [(5, 370), (5, 410)], long=8, w=3.6)
        return neck(s, 27, 40, 384) + coat + stole + collar + "".join(dot(0, y, 6, blk, 3) + dot(-2, y - 2, 1.8, lite) for y in range(428, 600, 28)) + brush([(8, 412), (10, 480), (8, 620)], 3)

    def head(s, m, shut):
        lobes = ear(s, -1, 74, 246, 40, 17) + ear(s, 1, 74, 246, 40, 17)
        side = [(-66, 172, 1), (-84, 186), (-93, 214), (-86, 236), (-76, 228, 1), (-72, 200)]
        hair = pair(side, "#d8cfc4", "#6c5a74", between([(-68, 178), (-78, 200), (-78, 226)], [(-80, 186), (-90, 212), (-84, 232)], 4, 2.6), between([(68, 178), (78, 200), (78, 226)], [(80, 186), (90, 212), (84, 232)], 4, 2.6, "#c8bccb"), rim=[(82, 184), (91, 212), (86, 234)])
        # the hollow of a cheek is what an old man's face is made of
        hollow = cuts([(-46, 268), (-42, 296), (-34, 322)], 26, 5, 2.5, 160) + flat(pen(run([(-72, 262), (-52, 278), (-44, 306), (-40, 332), (-60, 330)], True)), s.dusk, 'opacity=".30"')
        blk, lite = "#2c2236", "#5f4f74"
        box = solid([(-78, 178, 1), (-92, 84, 1), (-66, 74), (-34, 88), (0, 108, 1), (34, 88), (66, 74), (92, 84, 1), (78, 178, 1), (40, 166), (0, 162), (-40, 166)], blk, "#140b1a", [(26, 70), (12, 130), (22, 190)], brush([(-82, 166), (-40, 154), (0, 150), (40, 154), (82, 166)], 3.4, INK, .6, .6) + brush([(0, 108), (-22, 98), (-44, 96), (-66, 104)], 3.4, lite, .3, .1) + brush([(0, 108), (3, 126), (0, 150)], 4.4) + brush([(-74, 100), (-70, 130), (-68, 156)], 3, lite) + brush([(-46, 106), (-44, 130), (-42, 150)], 3), rim=[(68, 77), (88, 86), (75, 174)], long=28)
        fin = solid([(-14, 112, 1), (-13, 84), (0, 74), (13, 84), (14, 112, 1), (0, 118)], "#3d3050", "#140b1a", [(4, 70), (3, 120)], long=8, w=4.2)
        tuft = "".join(dot(20 * math.cos(a), 72 + 14 * math.sin(a), 8.5, INK) for a in [i * math.pi / 5 for i in range(10)]) + "".join(dot(20 * math.cos(a), 72 + 14 * math.sin(a), 5.4, "#9a62b4" if math.cos(a) < .3 else "#4e2a68") for a in [i * math.pi / 5 for i in range(10)]) + dot(0, 72, 16, "#8a54a6") + "".join(brush([(3 * math.cos(a), 72 + 3 * math.sin(a)), (20 * math.cos(a), 72 + 15 * math.sin(a))], 3) for a in [.3 + i * math.pi / 5 for i in range(10)])
        g = "".join(brush([(q * 17, 240), (q * 20, 254), (q * 36, 259), (q * 52, 253), (q * 55, 240)], 3.6, INK if q < 0 else RIM, .7, .7) + brush([(q * 16, 240), (q * 56, 240)], 3, INK if q < 0 else RIM, 1, 1) for q in (-1, 1)) + brush([(-16, 241), (0, 236), (16, 241)], 3.2, INK, 1, 1)
        return lobes + s.draw(m, shut, under=hollow, glass=g) + hair + box + fin + tuft + crack([(56, 238), (42, 254), (54, 270), (38, 286), (48, 302), (34, 318), (40, 338)], m, 8, [(1, -13, -6), (3, -14, 2), (4, 12, 4)])


class Guillaume(Face):
    """The postman. Long, freckled, all ears, and a letter he has not opened."""
    shape = [(0, 130), (44, 136), (68, 164), (74, 206), (73, 252), (66, 296), (48, 334), (24, 357), (0, 361)]
    skin = "#f6c990"; brow = [(13, 214), (32, 203), (58, 209)]; brow_w, brow_c = 8, "#8a3a1c"; ex, ey, ew, eh, tilt, iris = 34, 233, 18, 13, 1, "#4f7a5a"
    ny, nw, nb = 291, 15, 7; ridge = [(5, 226), (0, 258), (2, 278), (7, 289)]; my, mw, up, low = 326, 21, 4, 6; lip = "#b8503e"; blush = .55; lines = .1

    def body(s):
        coat = bust(176, 382, "#2f4a78", "#141c38", .30, nk=48, more=between([(-84, 420), (-100, 470), (-104, 620)], [(-140, 436), (-150, 480), (-150, 620)], 3, 3))
        col = pair([(0, 408, 1), (-30, 398), (-50, 366, 1), (-60, 384), (-44, 420), (-10, 434, 1)], "#a8382e", "#5a1626", "", "", w=4.4) + dot(-34, 400, 5, RIM, 3) + dot(34, 400, 5, AMBER, 3)
        belt = solid([(74, 372, 1), (104, 388, 1), (-96, 620, 1), (-140, 620, 1)], "#8a4a26", "#3a1a20", [(60, 370), (10, 450), (-60, 620)], line("M94 394L-104 620M78 384L-124 610", 2.4, "#c98a4c", 'stroke-dasharray="6 6"'), w=4.6)
        letter = at(-88, 402, shape("M-50 -31H50V31H-50Z", "#fbf0d4", 4.6) + inside("M-50 -31H50V31H-50Z", cuts([(30, -40), (44, 0), (50, 40)], 30, 6, 2.6)) + line("M-50 -31L0 8L50 -31", 3.6) + line("M-50 31L-14 -2M50 31L14 -2", 2.4) + dot(0, 8, 12, FIRE, 3.6) + star(0, 8, .5, PAPER), r=-13)
        return neck(s, 28, 42, 388) + coat + col + belt + letter + "".join(dot(q * 22, y, 7, RIM if q < 0 else AMBER, 3) for y in (452, 494, 536) for q in (-1, 1))

    def head(s, m, shut):
        lobes = ear(s, -1, 74, 246, 44, 22) + ear(s, 1, 74, 246, 44, 22); gin, gind, lite = "#b4532a", "#52202a", "#c8703c"
        side = [(-58, 156, 1), (-78, 168), (-85, 206), (-78, 244), (-68, 262, 1), (-66, 226), (-62, 190)]
        hair = pair(side, gin, gind, between([(-62, 170), (-68, 210), (-68, 250)], [(-76, 172), (-82, 206), (-74, 244)], 4, 2.6), between([(62, 170), (68, 210), (68, 250)], [(76, 172), (82, 206), (74, 244)], 4, 2.4, lite))
        r = random.Random(5); fr = "".join(dot(round(q * r.uniform(14, 60), 1), round(r.uniform(252, 284), 1), round(r.uniform(1.5, 2.6), 1), "#b8683c" if q < 0 else "#9c4a40") for i in range(17) for q in (-1, 1))
        c = (-2, 0, 3)[int(m * 2)]; mo = pair([(0, 303, 1), (-14, 301), (-30, 309), (-40, 318 - c, 1), (-22, 320), (0, 313, 1)], gin, gind, between([(-2, 305), (-16, 305), (-36, 316 - c)], [(-2, 311), (-18, 316), (-36, 317 - c)], 3, 2.2), between([(2, 305), (16, 305), (36, 316 - c)], [(2, 311), (18, 316), (36, 317 - c)], 3, 2, lite), w=3.6)
        nv, nvd = "#2f4a78", "#141c38"
        crown = solid([(-74, 176, 1), (-80, 130), (-84, 94, 1), (-40, 80), (4, 78), (48, 82), (78, 92, 1), (76, 130), (76, 176, 1)], nv, nvd, [(24, 70), (30, 110), (22, 180)], brush([(-82, 98), (-30, 92), (40, 92), (78, 98)], 3.2, INK, .5, .5) + brush([(-50, 100), (-46, 124), (-52, 146)], 3), rim=[(74, 96), (73, 170)], long=30)
        band = solid([(-76, 150, 1), (0, 142), (77, 150, 1), (78, 180, 1), (0, 172), (-77, 180, 1)], "#a8382e", "#5a1626", [(24, 130), (22, 190)], w=4)
        horn = '<g transform="translate(0 122)">' + dot(0, 0, 17, RIM, 4) + star(0, 0, 1.0, INK) + "</g>"
        peak = solid([(-78, 172, 1), (-40, 163), (0, 160), (40, 163), (78, 172, 1), (74, 192), (40, 187), (0, 184), (-40, 187), (-74, 192)], "#241a2c", "#0f0914", [(30, 150), (24, 200)], brush([(-64, 180), (-34, 173), (-4, 171)], 5, "#8a7a94", .1, .1), rim=[(66, 170), (73, 188)])
        return lobes + s.draw(m, shut, under=fr, over=mo) + hair + crown + band + horn + peak + crack([(26, 190), (30, 208), (10, 224), (17, 240), (14, 258), (35, 276), (24, 296), (38, 312)], m, 8, [(1, 13, -6), (3, 14, 4), (5, 14, 5)])


class Therese(Face):
    """She will not marry him. Dressed for it all the same."""
    skin, dusk, deep = "#e8b27c", "#5e2a42", "#351830"
    shape = [(0, 130), (46, 136), (75, 166), (81, 208), (78, 248), (64, 290), (40, 326), (17, 346), (0, 349)]
    brow = [(14, 207), (34, 195), (62, 204)]; brow_w, brow_c = 7, "#241018"; ex, ey, ew, eh, tilt, iris, lash = 38, 229, 21, 14, 4, "#5a341c", 2
    ny, nw, nb = 278, 13, 6; my, mw, up, low = 306, 20, 7, 9; lip = "#c03a34"; blush = .6

    def body(s):
        lace = lambda q: "".join(dot(q * x, y, 11, "#f3e6cc" if q < 0 else "#a88a96", 3.4) + dot(q * x, y, 3, INK) for x, y in ((8, 432), (28, 426), (47, 416), (65, 403), (81, 390)))
        dress = bust(154, 386, "#5878a4", "#232c54", .32, nk=78, more=between([(-60, 420), (-84, 470), (-90, 620)], [(-120, 430), (-134, 480), (-136, 620)], 4, 3) + between([(50, 430), (80, 470), (90, 620)], [(120, 430), (134, 480), (136, 620)], 4, 2.6, "#3c4c80"))
        skin = solid([(-38, 366), (-84, 382, 1), (-60, 412), (0, 436), (60, 412), (84, 382, 1), (38, 366)], s.skin, s.dusk, [(2, 350), (8, 392), (2, 440)], brush([(-52, 392), (-28, 390), (-8, 398)], 3) + brush([(52, 392), (28, 390), (10, 398)], 3, s.deep))
        ring = brush([(-40, 374), (-22, 404), (0, 418), (22, 404), (40, 374)], 2.8, INK, 1, 1) + '<circle cy="430" r="11" fill="none" stroke="%s" stroke-width="10"/><circle cy="430" r="11" fill="none" stroke="%s" stroke-width="4.4"/>' % (INK, RIM)
        return neck(s, 27, 40, 384) + dress + skin + lace(-1) + lace(1) + ring

    def head(s, m, shut):
        blk, blkd, lite = "#3a1c28", "#1c0f1e", "#8a4a50"
        # the veil hangs behind everything and is the shape you see first
        veil = solid([(0, 84), (70, 92), (118, 140), (134, 216), (150, 300), (168, 392), (164, 470), (138, 520, 1), (112, 500, 1), (104, 430), (92, 360), (76, 250, 1), (-76, 250, 1), (-92, 360), (-104, 430), (-112, 500, 1), (-138, 520, 1), (-164, 470), (-168, 392), (-150, 300), (-134, 216), (-118, 140), (-70, 92)], "#f1e6d2", "#8d7f9c", [(40, 70), (60, 200), (70, 400), (60, 540)], between([(-60, 110), (-104, 200), (-116, 320), (-126, 500)], [(-90, 110), (-126, 220), (-146, 330), (-146, 500)], 3, 3.2) + between([(70, 110), (106, 200), (112, 320), (100, 500)], [(96, 116), (124, 220), (142, 330), (142, 500)], 3, 2.8, "#d9cdd8"), rim=[(70, 95), (115, 142), (131, 216), (147, 300), (165, 392), (161, 470)], long=34)
        lace = "".join(dot(q * x, y, 8, "#f1e6d2" if q < 0 else "#8d7f9c", 3.4) for q in (-1, 1) for x, y in ((166, 400), (167, 424), (166, 448), (163, 472)))
        fall = [(-60, 150, 1), (-88, 180), (-100, 240), (-106, 310), (-114, 370), (-100, 424), (-70, 440, 1), (-78, 390), (-66, 330), (-70, 270), (-76, 210)]
        back = pair(fall, blk, blkd, between([(-66, 170), (-74, 250), (-70, 330), (-80, 420)], [(-88, 180), (-100, 260), (-106, 350), (-96, 420)], 5, 3, lite), between([(66, 170), (74, 250), (70, 330), (80, 420)], [(88, 180), (100, 260), (106, 350), (96, 420)], 5, 2.6, "#5c3048"))
        wing = [(0, 108), (-50, 114), (-86, 150), (-95, 206), (-92, 262), (-84, 296, 1), (-78, 250), (-76, 210), (-62, 172), (-32, 150), (0, 138, 1)]
        top = pair(wing, blk, blkd, between([(-2, 114), (-46, 122), (-82, 156), (-90, 208), (-86, 280)], [(-2, 132), (-34, 146), (-66, 176), (-78, 214), (-82, 270)], 6, 2.6, lite), between([(2, 114), (46, 122), (82, 156), (90, 208), (86, 280)], [(2, 132), (34, 146), (66, 176), (78, 214), (82, 270)], 6, 2.4, "#5c3048"))
        def flower(x, y, k, q): return at(x, y, "".join(at(0, 0, shape("M0 0C-10 -6 -8 -19 0 -19C8 -19 10 -6 0 0Z", "#fbf0dc" if q else "#b39cb0", 3.4), r=72 * i + x) for i in range(5)), dot(0, 0, 4.6, AMBER, 2.6), s=k)
        def leaf(x, y, r, c): return at(x, y, shape("M0 0C-9 -10 -7 -24 0 -32C7 -24 9 -10 0 0Z", c, 3.4) + line("M0 -3V-24", 2), r=r)
        crown = "".join(leaf(x, y, r, EARTH if x < 10 else EARTH_D) for x, y, r in ((-84, 152, -76), (-66, 126, -58), (-44, 112, -38), (-18, 104, -12), (16, 104, 12), (44, 112, 38), (66, 126, 58), (84, 152, 76), (-90, 166, -120), (90, 166, 120))) + "".join(flower(x, y, k, x < 20) for x, y, k in ((-86, 152, .95), (-60, 124, 1.1), (-30, 109, .95), (2, 103, 1.2), (33, 109, .95), (62, 124, 1.1), (87, 152, .95)))
        return veil + lace + back + s.draw(m, shut) + top + crown + crack([(-72, 236), (-56, 250), (-66, 264), (-48, 280), (-56, 296), (-36, 312), (-38, 326)], m, 7.5, [(1, 12, -5), (3, 13, -3), (4, -10, 7)])


class Marceau(Face):
    """The gravedigger. Hat, nose, beard, and somewhere among them a man who knows."""
    skin, dusk, deep = "#dd9a68", "#5e2a34", "#331628"
    shape = [(0, 140), (50, 146), (80, 172), (86, 212), (84, 250), (78, 296), (56, 330), (24, 346), (0, 348)]
    brow = [(12, 216), (34, 204), (64, 214)]; brow_w, brow_c, brow_r = 14, "#ddd2bf", 9; ex, ey, ew, eh, tilt, iris, heavy, bag = 40, 236, 17, 10, -4, "#5c7480", .2, 1.2
    ny, nw, nb = 288, 25, 9; my, mw, up, low = 318, 20, 0, 6; lip = "#a04a3e"; blush = .8; lines = .8

    def body(s):
        spade = at(134, 318, line("M0 60V330", 19) + line("M0 60V330", 10, "#a8683a") + line("M3 60V330", 4, "#4a2224") + solid([(0, -92), (26, -70), (37, -30), (36, 34), (32, 48, 1), (14, 50), (9, 74, 1), (-9, 74, 1), (-14, 50), (-32, 48, 1), (-36, 34), (-37, -30), (-26, -70)], "#b4b0ac", "#4a4660", [(6, -100), (2, 0), (6, 80)], brush([(0, 72), (0, 20), (0, -34)], 5) + brush([(-26, -40), (-27, 0), (-25, 32)], 3), rim=[(6, -90), (24, -69), (34, -30), (33, 34)]), r=10)
        coat = bust(190, 384, "#6a5238", "#2a1e26", .30, nk=56, more=between([(-70, 410), (-96, 460), (-100, 620)], [(-150, 430), (-162, 480), (-164, 620)], 5, 3.4) + between([(60, 410), (96, 460), (100, 620)], [(150, 430), (162, 480), (164, 620)], 4, 2.6, "#5a4438") + flat("M-150 470H-100V516H-150Z", "#7f6a34", 'stroke="%s" stroke-width="3.4"' % INK) + line("M-146 478l8 -4M-146 496l8 -4M-104 484l-8 4M-104 504l-8 4", 3))
        scarf = solid([(-70, 366, 1), (-34, 388), (0, 394), (34, 388), (70, 366, 1), (82, 394), (44, 422), (0, 430), (-44, 422), (-82, 394)], "#7f8a3e", "#38401f", [(4, 360), (8, 440)], between([(-70, 376), (-36, 400), (0, 406)], [(-74, 396), (-40, 416), (0, 422)], 3, 3), w=4.6)
        return neck(s, 36, 54, 396) + spade + coat + scarf

    def head(s, m, shut):
        wh, whd, lite = "#e6dcc8", "#7d6878", "#cbb9c0"; lobes = ear(s, -1, 86, 250, 40, 17) + ear(s, 1, 86, 250, 40, 17)
        c = (0, 1, 4)[int(m * 2)]
        # each lock rounds out and comes to a point; one outline round the whole of it
        beard = [(0, 312, 1), (-22, 308), (-52, 296), (-70, 268), (-80, 226, 1), (-98, 244), (-107, 296), (-108, 344), (-92, 384, 1), (-86, 364, 1), (-85, 396), (-64, 420, 1), (-57, 396, 1), (-52, 430), (-28, 450, 1), (-22, 428, 1), (-15, 452), (2, 468, 1), (14, 450), (20, 428, 1), (28, 448, 1), (50, 430), (57, 396, 1), (66, 418, 1), (84, 396), (86, 364, 1), (92, 384, 1), (108, 344), (107, 296), (98, 244), (80, 226, 1), (70, 268), (52, 296), (22, 308)]
        curl = [(-88, 238), (-102, 286), (-90, 330), (-96, 374)], [(-6, 326), (-14, 366), (4, 404), (-2, 456)]
        L = solid(beard, wh, whd, [(12, 220), (4, 330), (18, 380), (6, 420), (8, 480)], between(*curl, 11, 3.6, a=.05, peak=.4) + between([(10, 326), (6, 366), (16, 404), (10, 446)], flip(curl[0]), 9, 3.2, lite, a=.05), rim=[(82, 232), (103, 296), (104, 340), (92, 376)], long=26)
        lipgap = solid([(-17, 319), (0, 316), (17, 319), (10, 328 + c * .5), (0, 330 + c * .5), (-10, 328 + c * .5)], "#7a2a2c", "#3c1420", [(3, 310), (3, 335)], w=3.4, long=1)
        mo = pair([(0, 300, 1), (-24, 298), (-52, 312 - c), (-74, 338 - c * 2, 1), (-44, 332 - c), (-16, 322), (0, 316, 1)], wh, whd, between([(-4, 304), (-26, 304), (-66, 332 - c)], [(-4, 314), (-20, 318), (-60, 332 - c)], 4, 2.6), between([(4, 304), (26, 304), (66, 332 - c)], [(4, 314), (20, 318), (60, 332 - c)], 4, 2.4, lite), w=4.2)
        fel, feld = "#4a3a44", "#1e1420"
        crown = solid([(-72, 172, 1), (-76, 130), (-58, 88), (-18, 82), (2, 94), (24, 80), (60, 86), (76, 128), (74, 172, 1)], fel, feld, [(20, 70), (30, 120), (20, 180)], brush([(2, 94), (-6, 116), (0, 132)], 4) + brush([(-52, 96), (-60, 126), (-56, 146)], 3.4) + brush([(50, 96), (60, 124), (54, 146)], 3, "#5a4656"), rim=[(58, 89), (73, 128), (72, 146)], long=32)
        band = solid([(-73, 146, 1), (0, 154), (75, 146, 1), (76, 172, 1), (0, 180), (-73, 172, 1)], "#8a3a2c", "#421822", [(22, 130), (20, 190)], w=4)
        brim = solid([(-150, 160), (-140, 184), (-80, 196), (0, 200), (80, 196), (142, 182), (152, 156), (110, 166), (60, 172), (0, 175), (-60, 172), (-110, 168)], fel, feld, [(40, 150), (26, 210)], brush([(-138, 172), (-80, 184), (-10, 187)], 3.4) + brush([(30, 187), (90, 182), (138, 170)], 3, "#5a4656"), rim=[(100, 169), (128, 164), (149, 159)], long=30)
        frond = lambda k, c: brush([(0, 6), (10, -30), (24, -62), (22, -84), (8, -80)], 5 + k, c, 1, .6) + "".join(brush([(2 + n * 4.4, -8 - n * 11), (2 + n * 4.4 + q * (12 - n), -16 - n * 11), (2 + n * 4.4 + q * (22 - 2.6 * n), -13 - n * 11)], 7 + k, c, .5, .3) for n in range(6) for q in (-1, 1))
        fern = at(62, 152, frond(6.5, INK), frond(0, "#86a04a"), r=8)
        return lobes + s.draw(m, shut) + lipgap + L + mo + crown + fern + band + brim + crack([(-74, 214), (-60, 230), (-70, 246), (-52, 262), (-62, 278), (-46, 296)], m, 8, [(1, 12, -5), (3, 14, -2), (4, -11, 5)])


class Mathis(Face):
    """The electrician. Copper, goggles, eyes that have been up on every roof."""
    skin, dusk, deep = "#b87444", "#4c1f33", "#2a1024"
    shape = [(0, 128), (46, 134), (75, 164), (80, 206), (79, 246), (70, 290), (46, 328), (20, 349), (0, 352)]
    brow = [(13, 212), (34, 200), (62, 206)]; brow_w, brow_c = 8.5, "#1c0e14"; ex, ey, ew, eh, tilt, iris, lash = 38, 232, 20, 13, 5, "#6a3c18", 1
    ny, nw, nb = 283, 19, 8; my, mw, up, low = 313, 24, 7, 10; lip = "#a03c36"; blush = .25

    def body(s):
        coat = bust(174, 382, "#3a6488", "#172640", .30, nk=48, more=between([(60, 410), (92, 460), (96, 620)], [(130, 430), (146, 480), (148, 620)], 3, 2.6, "#2c4a68") + line("M20 470H92V560H20Z", 3.4) + line("M20 484H92", 2.4))
        col = pair([(0, 416, 1), (-24, 396), (-46, 362, 1), (-72, 376), (-78, 412, 1), (-38, 432, 1)], "#4c7a9e", "#1f3452", brush([(-52, 374), (-40, 400), (-20, 416)], 3), "", w=4.6)
        scarf = solid([(-40, 368, 1), (0, 386), (40, 368, 1), (26, 396), (0, 414, 1), (-26, 396)], FIRE, FIRE_D, [(4, 360), (4, 420)], brush([(-30, 380), (-10, 396), (0, 408)], 3), w=4.2)
        # the coil goes on the lamp's side: copper is there to shine
        coil = ""
        for i in range(6):
            x, y, a, b = -112 - i * 3.2, 424 + i * 7, 62, 50
            coil += '<ellipse cx="%s" cy="%s" rx="%s" ry="%s" transform="rotate(-20 %s %s)" fill="none" stroke="%s" stroke-width="10.5"/><ellipse cx="%s" cy="%s" rx="%s" ry="%s" transform="rotate(-20 %s %s)" fill="none" stroke="%s" stroke-width="5.6"/><path d="M%s %sq14 -30 48 -38" fill="none" stroke="%s" stroke-width="2.4" stroke-linecap="round"/>' % (x, y, a, b, x, y, INK, x, y, a, b, x, y, "#d8783a" if i % 2 == 0 else "#b8582c", x - 58, y + 2, GLOW)
        return neck(s, 30, 44, 388) + coat + scarf + col + coil

    def head(s, m, shut):
        blk, blkd, lite = "#3a1e26", "#1a0d1a", "#7a3e4c"
        lobes = ear(s, -1, 79, 246, 34, 14) + ear(s, 1, 79, 246, 34, 14) + dot(-90, 268, 6, RIM, 3) + dot(-90, 280, 4, RIM, 3)
        C = [(-84, 176, 17), (-92, 150, 21), (-78, 122, 23), (-52, 100, 25), (-20, 86, 26), (16, 84, 26), (50, 96, 26), (78, 120, 24), (92, 148, 21), (86, 176, 16)]
        D = [(-62, 140, 20), (-34, 122, 21), (0, 114, 22), (34, 122, 21), (64, 140, 20)]
        hair = clumps(C, blk, blkd, lite) + flat("M-86 176Q-80 110 0 104Q80 110 88 176Q40 140 0 142Q-40 140 -86 176Z", blk) + clumps(D, blk, blkd, lite)
        strap = solid([(-87, 164, 1), (-40, 150), (0, 147), (40, 150), (87, 164, 1), (86, 182, 1), (40, 169), (0, 166), (-40, 169), (-86, 182, 1)], "#8a4a26", "#3a1a20", [(20, 140), (20, 190)], w=4)
        def lens(q): x = q * 33; c = pen(run([(x - 27, 160), (x - 18, 137), (x + 6, 132), (x + 25, 142), (x + 27, 164), (x + 14, 182), (x - 14, 182)], True)); return shape(c, "#d99a3e" if q < 0 else "#7a4a26", W) + '<ellipse cx="%s" cy="158" rx="18" ry="17" fill="%s" stroke="%s" stroke-width="4"/>' % (x, "#2f5f74" if q < 0 else "#182c44", INK) + brush([(x - 11, 160), (x - 8, 149), (x + 3, 146)], 5, "#fff0c8" if q < 0 else "#7fa0b8") + brush([(x - 2, 169), (x + 8, 165)], 3, "#fff0c8" if q < 0 else "#7fa0b8")
        return lobes + s.draw(m, shut) + hair + strap + solid([(-9, 154), (9, 154), (9, 166), (-9, 166)], "#d99a3e", "#7a4a26", w=3.6) + lens(-1) + lens(1) + crack([(-60, 196), (-50, 214), (-64, 232), (-52, 250), (-66, 268), (-50, 288), (-58, 306)], m, 8, [(1, 13, -5), (3, 13, 5), (4, -11, 6)])


class Odile(Face):
    """The clockmaker. Silver coils, two hands of a clock through them, stopped."""
    skin, dusk, deep = "#8e5434", "#3f1a2c", "#230d20"
    shape = [(0, 132), (44, 138), (72, 166), (78, 208), (77, 246), (66, 290), (42, 328), (18, 350), (0, 353)]
    brow = [(14, 210), (34, 196), (60, 205)]; brow_w, brow_c = 6.5, "#c9bfb4"; ex, ey, ew, eh, tilt, iris, heavy, bag = 37, 231, 19, 12, 3, "#4a2a16", .12, .8
    ny, nw, nb = 288, 17, 7; hook = 2; my, mw, up, low = 318, 23, 7, 9; lip = "#a03438"; blush = .3; lines = .6; lash = 1

    def body(s):
        shirt = bust(168, 380, "#ece0c4", "#7e6478", .24, nk=46)
        vest = pair([(-70, 390, 1), (-116, 409), (-144, 428), (-160, 620, 1), (-10, 620, 1), (-14, 500, 1)], "#7a3f6c", "#341a3c", between([(-90, 412), (-70, 480), (-60, 620)], [(-130, 440), (-136, 500), (-130, 620)], 4, 3), between([(90, 412), (70, 480), (60, 620)], [(130, 440), (136, 500), (130, 620)], 4, 2.6, "#6a3c66"))
        bow = pair([(-6, 404, 1), (-34, 382), (-62, 380), (-66, 404), (-60, 428), (-34, 424), (-6, 410, 1)], AIR, AIR_D, brush([(-10, 406), (-30, 400), (-50, 402)], 3.4), brush([(10, 406), (30, 400), (50, 402)], 3.4), w=4.4) + solid([(-10, 398), (10, 398), (10, 416), (-10, 416)], AIR, AIR_D, [(3, 390), (3, 420)], w=4, long=6)
        watch = line("M-100 396C-120 420 -112 440 -96 446", 6.4) + line("M-100 396C-120 420 -112 440 -96 446", 2.8, RIM) + dot(-86, 442, 5, RIM, 3) + dot(-86, 470, 25, RIM, 4.6) + dot(-86, 470, 18, "#fff4d8", 3) + line("M-86 470V457M-86 470L-77 476", 3.4)
        return neck(s, 28, 42, 388) + shirt + vest + bow + watch

    def head(s, m, shut):
        sil, sild, lite = "#d9d2c8", "#6e6078", "#c4bacb"
        def needle(x0, y0, x1, y1):
            a = math.degrees(math.atan2(y1 - y0, x1 - x0)) + 90; L = math.hypot(x1 - x0, y1 - y0); t = L * .70
            return at(x0, y0, shape("M-2.4 0L-3.4 -%.1fL-10 -%.1fL0 -%.1fL10 -%.1fL3.4 -%.1fL2.4 0Z" % (t, t + 6, L, t + 6, t), RIM, 4) + dot(0, -t + 7, 7, RIM, 4) + dot(0, -t + 7, 2.4, INK), r=round(a, 1))
        def coil(q):
            a, b = (sil, sild) if q < 0 else (sild, "#3c3048"); x = q * 100; o = dot(x, 232, 35, a, W); sp = [(x + q * (32 - t * 4.4) * math.cos(t * .95 + 2.4), 232 + (32 - t * 4.4) * math.sin(t * .95 + 2.4)) for t in [i * .5 for i in range(15)]]
            return o + brush(sp, 5, INK, .8, .4) + brush([(p[0] * 1.0 + 3, p[1] + 5) for p in sp[:9]], 2.4, INK if q < 0 else lite) + (brush([(x + 6, 200), (x + 26, 212), (x + 33, 232), (x + 26, 252)], 4.6, RIM) if q > 0 else "")
        wing = [(0, 106), (-50, 112), (-86, 148), (-96, 200), (-88, 232, 1), (-78, 214), (-64, 176), (-32, 152), (0, 142, 1)]
        top = pair(wing, sil, sild, between([(-2, 112), (-46, 120), (-82, 154), (-90, 220)], [(-2, 136), (-32, 148), (-62, 174), (-78, 212)], 7, 2.8), between([(2, 112), (46, 120), (82, 154), (90, 220)], [(2, 136), (32, 148), (62, 174), (78, 212)], 7, 2.6, lite), rim=[(20, 108), (52, 115), (84, 149), (93, 198)])
        strap = solid([(-92, 172, 1), (-44, 150), (0, 146), (44, 150), (93, 172, 1), (94, 186, 1), (44, 164), (0, 160), (-44, 164), (-93, 186, 1)], "#8a4a26", "#3a1a20", [(16, 130), (16, 200)], w=4)
        loupe = dot(-34, 150, 25, "#d99a3e", W) + dot(-34, 150, 17, "#2f4a64", 4) + brush([(-45, 152), (-42, 141), (-31, 138)], 5, "#fff0c8") + brush([(-32, 161), (-23, 156)], 3, "#8fb0c4") + line("M-34 125V117M-59 150H-66M-9 150H-4", 5)
        ball = solid([(0, 112), (-30, 104), (-40, 82), (-24, 64), (4, 60), (30, 68), (40, 86), (28, 104)], sil, sild, [(10, 56), (18, 84), (10, 114)], between([(-20, 108), (-34, 84), (-10, 66)], [(16, 108), (4, 84), (6, 64)], 5, 2.8), long=14)
        return coil(-1) + coil(1) + needle(24, 100, -112, 62) + needle(-22, 104, 84, 52) + ball + s.draw(m, shut) + top + strap + loupe + crack([(46, 172), (62, 190), (54, 208), (68, 228), (56, 248), (62, 268), (40, 286), (46, 306)], m, 8, [(1, 13, -5), (3, 14, 3), (5, 13, 6)])


class Havel(Face):
    """The mayor. He has eaten well for thirty years and slept badly for as long."""
    skin, dusk, deep = "#eab084", "#6e2a34", "#3e1628"
    shape = [(0, 146), (52, 150), (82, 176), (92, 218), (100, 264), (106, 306), (92, 342), (58, 364), (24, 370), (0, 370)]
    brow = [(12, 218), (36, 206), (68, 214)]; brow_w, brow_c, brow_r = 13, "#b8ada0", 8; ex, ey, ew, eh, tilt, iris, heavy, bag = 40, 238, 17, 10, -2, "#5a6a74", .22, 1.4
    ny, nw, nb = 291, 23, 10; my, mw, up, low = 328, 23, 3, 8; lip = "#a8483e"; blush = .9; lines = .7

    def body(s):
        coat = bust(232, 388, "#3a2c40", "#160d1c", .20, nk=76, more=between([(-110, 420), (-140, 470), (-146, 620)], [(-180, 424), (-200, 470), (-204, 620)], 4, 3))
        lap = pair([(-20, 470, 1), (-62, 384, 1), (-92, 380), (-120, 420, 1), (-86, 430, 1), (-92, 448, 1), (-30, 560, 1)], "#4a3850", "#1f1426", "", "", w=4.4)
        front = solid([(-60, 376, 1), (0, 404), (60, 376, 1), (26, 470), (0, 560, 1), (-26, 470)], "#f4e8cc", "#94747c", [(8, 370), (10, 560)], w=4)
        wing = pair([(0, 398, 1), (-30, 392), (-66, 352, 1), (-74, 384, 1), (-40, 414, 1)], "#fbf0d8", "#a88a96", "", "", w=4.4)
        crav = pair([(0, 404, 1), (-34, 392), (-44, 408), (-34, 424), (0, 416, 1)], WINE, "#38101f", brush([(-6, 409), (-32, 406)], 3), brush([(6, 409), (32, 406)], 3, "#7a2a3a"), w=4.2) + dot(0, 410, 7, RIM, 3.6)
        P = [(96, 384), (30, 470), (-60, 560), (-130, 640)]
        sash = "".join(line(pen(run(move(P, dx, dx * .55)), False), 26 if c == INK else 18, c) for dx, c in ((-22, INK), (0, INK), (22, INK), (-20, "#2f4f94"), (0, "#f0e4c8"), (20, "#c0322b"))); sash = inside("M-220 380H400V620H-300Z", sash)
        n = 17; ch = ""
        for i in range(n): u = -1 + 2 * i / (n - 1); x, y = u * 138, 404 + 74 * (1 - u * u); ch += '<ellipse cx="%.1f" cy="%.1f" rx="9.5" ry="%s" fill="%s" stroke="%s" stroke-width="3.4" transform="rotate(%.0f %.1f %.1f)"/>' % (x, y, 7.5 if i % 2 else 5, RIM if x < 8 else AIR_D, INK, -u * 42, x, y)
        return neck(s, 66, 86, 404) + coat + front + lap + sash + wing + crav + ch + dot(0, 496, 21, RIM, 4.6) + dot(0, 496, 14, AMBER, 2.6) + star(0, 496, .8, INK)

    def head(s, m, shut):
        gr, grd, lite = "#cfc4b6", "#6e5a68", "#bfaeb6"; lobes = ear(s, -1, 94, 254, 38, 15) + ear(s, 1, 94, 254, 38, 15); c = (-1, 0, 4)[int(m * 2)]
        chop = [(-76, 200, 1), (-94, 204), (-108, 240), (-124, 290), (-120, 340), (-92, 362), (-62, 352), (-48, 326, 1), (-70, 322), (-84, 296), (-84, 250)]
        hair = pair(chop, gr, grd, between([(-80, 208), (-88, 260), (-88, 306), (-56, 332)], [(-96, 212), (-120, 290), (-112, 344), (-68, 350)], 7, 3), between([(80, 208), (88, 260), (88, 306), (56, 332)], [(96, 212), (120, 290), (112, 344), (68, 350)], 7, 2.8, lite), rim=[(94, 208), (107, 242), (121, 290), (117, 336)])
        mo = pair([(0, 303, 1), (-26, 300), (-54, 316 - c), (-74, 328 - c, 1), (-58, 338 - c), (-24, 328), (0, 317, 1)], gr, grd, between([(-4, 306), (-28, 305), (-68, 327 - c)], [(-4, 315), (-26, 323), (-62, 332 - c)], 4, 2.6), between([(4, 306), (28, 305), (68, 327 - c)], [(4, 315), (26, 323), (62, 332 - c)], 4, 2.6, lite), w=4.2)
        jowl = brush([(-30, 352), (0, 358), (30, 352)], 3.4) + brush([(-78, 344), (-66, 330), (-62, 316)], 3)
        blk, blkd = "#3a2a42", "#150c1a"
        crown = solid([(-78, 172, 1), (-74, 120), (-84, 70, 1), (-40, 60), (0, 58), (40, 60), (84, 70, 1), (74, 120), (78, 172, 1)], blk, blkd, [(28, 50), (18, 110), (28, 180)], brush([(-82, 74), (0, 84), (82, 74)], 3.4, INK, .6, .6) + brush([(-62, 92), (-58, 120), (-62, 142)], 9, "#7a6684", .1, .1) + brush([(-44, 94), (-42, 116), (-44, 134)], 4, "#7a6684", .1, .1), rim=[(81, 74), (71, 120), (75, 170)], long=36)
        band = solid([(-76, 146, 1), (0, 154), (76, 146, 1), (79, 174, 1), (0, 182), (-79, 174, 1)], WINE, "#38101f", [(24, 130), (22, 190)], w=4)
        brim = solid([(-126, 158), (-118, 184), (-60, 196), (0, 199), (60, 196), (118, 184), (126, 158), (84, 170), (0, 177), (-84, 170)], blk, blkd, [(36, 150), (24, 210)], brush([(-112, 176), (-60, 187), (-6, 189)], 3, "#7a6684"), rim=[(90, 170), (124, 161)], long=26)
        return lobes + s.draw(m, shut, under=jowl, over=mo) + hair + crown + band + brim + crack([(24, 198), (32, 214), (10, 232), (18, 250), (15, 270), (38, 288), (32, 306)], m, 8.5, [(1, 14, -5), (3, 14, 4), (4, -11, 6)])


WHO = {"mme-perrot": Perrot, "guillaume": Guillaume, "therese": Therese, "old-marceau": Marceau, "mathis-aubert": Mathis, "colette-fabre": Colette, "ambroise-marchand": Ambroise, "pere-renaud": Renaud, "odile-vasseur": Odile, "mayor-havel": Havel}
EL = {"colette-fabre": "air", "mme-perrot": "earth", "ambroise-marchand": "fire", "pere-renaud": "water", "guillaume": "air", "therese": "water", "old-marceau": "earth", "mathis-aubert": "fire", "odile-vasseur": "air", "mayor-havel": "earth"}


def halo(el):
    """What hangs behind them on the map: the lamp, cut out of paper. The outer sheets are
    their element's, so that ten small pictures in a row are not one colour."""
    a, b, c = {"fire": (PLUM, WINE, RUST), "air": (PLUM, "#7a3a2c", "#b8622c"), "earth": ("#24281f", EARTH_D, "#7a6a30"), "water": ("#1c1e44", WATER_D, "#5a4a72")}[el]
    o = [flat("M-400 -100H400V700H-400Z", NIGHT), rays(0, 222, 330, 9, 40, a), rays(0, 222, 256, 10, 52, b), rays(0, 222, 206, 10, 46, c), rays(0, 222, 168, 9, 40, AMBER), dot(0, 222, 136, GLOW, 3.4), '<circle cy="222" r="144" fill="none" stroke="%s" stroke-width="1.8"/>' % INK]
    o += [line("M%.1f %.1fL%.1f %.1f" % (150 * math.cos(t), 222 + 150 * math.sin(t), r * math.cos(t), 222 + r * math.sin(t)), 2.4) for i in range(60) for t, r in [(math.pi * i / 30, 160 if i % 2 else 172)]]
    return o + [star(x, y, s) for x, y, s in ((-150, 70, .9), (152, 104, .7), (-158, 372, .6), (160, 330, .8))]


def main():
    look = sys.argv[sys.argv.index("--look") + 1] if "--look" in sys.argv else None; slugs = [a for a in sys.argv[1:] if a in WHO] or list(WHO); jobs = []
    view = "-300 0 600 600"
    def job(name, o, alpha=True): jobs.append((name, svg(o, 800, 800, 2.4, 4, view), 800, 800, alpha))
    for el in {EL[s] for s in slugs}: job("halo/" + el, halo(el), False)
    for slug in slugs:
        p = WHO[slug](); job(slug + "/body", [p.body()])
        for suffix, m in MOODS:
            for n in ("head", "lids"): job(slug + "/" + n + suffix, [p.head(m, n == "lids")])
    from PIL import Image; sheet = []
    # drawn at twice the size: the hand's tremble moves whole pixels, and shows at once
    im = {k: x.resize((800, 800), Image.LANCZOS) for k, x in draw(jobs, 2).items()}
    for slug in slugs:
        for suffix, m in MOODS:
            whole = im["halo/" + EL[slug]].convert("RGBA").copy(); [whole.alpha_composite(im[slug + "/" + n]) for n in ("body", "head" + suffix)]; whole = whole.convert("RGB").crop((160, 0, 640, 640)); sheet.append(whole)
            if not look: whole.resize((768, 1024), Image.LANCZOS).save(os.path.join(OUT, "sitter", slug + suffix + ".webp"), quality=72, method=4)
        if not look:
            for n in ["body"] + [a + b for a in ("head", "lids") for b, _ in MOODS]: q = os.path.join(OUT, "sitter", slug, n + ".webp"); os.makedirs(os.path.dirname(q), exist_ok=True); im[slug + "/" + n].save(q, quality=80, method=4)
            print("wrote", slug, flush=True)
        else: whole = im["halo/" + EL[slug]].convert("RGBA").copy(); [whole.alpha_composite(im[slug + "/" + n]) for n in ("body", "lids-mended")]; sheet.append(whole.convert("RGB").crop((160, 0, 640, 640)))
    if look:
        s = Image.new("RGB", (480 * 4, 640 * len(slugs)))
        for i, x in enumerate(sheet): s.paste(x, (480 * (i % 4), 640 * (i // 4)))
        os.makedirs(look, exist_ok=True); s.save(os.path.join(look, "sheet.png"))


if __name__ == "__main__": main()
