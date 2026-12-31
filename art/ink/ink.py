"""The hand all of it is drawn with: ink line, flat colour, hatching, lamplight.

Read README.md first. A drawing is a list of SVG strings; `save()` rasterises one with
Chromium and writes it where the game looks for it.

    from ink import *
    o = [shape(FACE_PATH, FLESH), shade(FACE_PATH, "M60 0 ...Z", DUSK), line("M...", 3)]
    save([("sitter/colette-fabre/head", o, 800, 800, True)])
"""
import io, json, math, os, random, re, subprocess, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../../godot/assets/art")
FONTS = os.path.abspath(os.path.join(HERE, "../../godot/assets/fonts"))
# ---- the palette. Nothing outside it without a reason.
INK, NIGHT, PLUM, WINE, RUST, AMBER, GLOW, RIM = "#120b14", "#1b1026", "#3a1836", "#6b2638", "#a8442f", "#dc8636", "#ffdc92", "#ffd48a"
PAPER, FLESH, DUSK, DEEP = "#efe0bd", "#f0c792", "#6a2f3c", "#3c1830"      # flesh in the lamp, in shadow, deepest
FIRE, WATER, EARTH, AIR = "#c23a2b", "#2f5f94", "#5c7a3c", "#e0a23a"
FIRE_D, WATER_D, EARTH_D, AIR_D = "#6e1a22", "#1a3058", "#2c4426", "#8a5420"
LIVING, LIVING_D = "#5cf0b8", "#2c4a3c"                                    # what grows and shines: the Minitel, its caps, nothing else
_n = [0]


def _id(): _n[0] += 1; return "i%d" % _n[0]


def shape(d, fill, w=3.6, ink=INK, extra=""):
    """A flat of colour with its outline."""
    return '<path d="%s" fill="%s" stroke="%s" stroke-width="%s" stroke-linejoin="round" stroke-linecap="round" %s/>' % (d, fill, ink, w, extra)
def flat(d, fill, extra=""): return '<path d="%s" fill="%s" %s/>' % (d, fill, extra)
def line(d, w=3.0, ink=INK, extra=""): return '<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linejoin="round" stroke-linecap="round" %s/>' % (d, ink, w, extra)
def dot(x, y, r, fill, w=0, ink=INK): return '<circle cx="%s" cy="%s" r="%s" fill="%s" stroke="%s" stroke-width="%s"/>' % (x, y, r, fill, ink, w)
def inside(d, *what):
    """Only what falls within the shape `d`."""
    i = _id(); return '<clipPath id="%s"><path d="%s"/></clipPath><g clip-path="url(#%s)">%s</g>' % (i, d, i, "".join(what))
def hatch(d, angle=38, gap=5.0, w=1.5, ink=INK, opacity=1.0):
    """Parallel cuts over the area `d`: how a half-shadow is made. Never a gradient."""
    i = _id(); return ('<pattern id="%s" width="%s" height="%s" patternUnits="userSpaceOnUse" patternTransform="rotate(%s)"><rect width="%s" height="%s" fill="%s"/></pattern><path d="%s" fill="url(#%s)" opacity="%s"/>' % (i, gap, gap, angle, gap, w, ink, d, i, opacity))
def ell(x, y, rx, ry=None): ry = ry or rx; return "M%.1f %.1f A%.1f %.1f 0 1 0 %.1f %.1f A%.1f %.1f 0 1 0 %.1f %.1fZ" % (x - rx, y, rx, ry, x + rx, y, rx, ry, x - rx, y)
def cross(d, gap=6.0, w=1.4, ink=INK): return hatch(d, 38, gap, w, ink) + hatch(d, -42, gap, w, ink)
def finger(d, w, fill, line_w=3.6, ink=INK): return line(d, w + 2 * line_w, ink), line(d, w, fill)
def rays(cx, cy, r, amp, n, fill):
    """A disc with a cut edge: how light falls off, in flats."""
    return flat("M" + " L".join("%.1f %.1f" % (cx + (r + (amp if i % 2 else -amp)) * math.cos(math.pi * i / n), cy + (r + (amp if i % 2 else -amp)) * math.sin(math.pi * i / n)) for i in range(2 * n)) + "Z", fill)
def star(x, y, s=1.0, fill=RIM): return '<path transform="translate(%s %s) scale(%s)" d="M0 -14 L3 -3 L14 0 L3 3 L0 14 L-3 3 L-14 0 L-3 -3 Z" fill="%s"/>' % (x, y, s, fill)
def at(x, y, *what, s=1.0, r=0.0): return '<g transform="translate(%s %s) rotate(%s) scale(%s)">%s</g>' % (x, y, r, s, "".join(what))
def glow(cx, cy, r, col, opacity=.4):
    """The one soft thing allowed, and only round a flame, the crack and what is LIVING."""
    i = _id(); return '<radialGradient id="%s"><stop offset="0" stop-color="%s" stop-opacity="%s"/><stop offset="1" stop-color="%s" stop-opacity="0"/></radialGradient><circle cx="%s" cy="%s" r="%s" fill="url(#%s)"/>' % (i, col, opacity, col, cx, cy, r, i)
def words(x, y, t, size, fill=INK, font="Alegreya-Bold", anchor="middle"): return '<text x="%s" y="%s" font-family="%s" font-size="%s" fill="%s" text-anchor="%s">%s</text>' % (x, y, font, size, fill, anchor, t)


# ---- the brush and the gouge. Outlines are lists of points here, not strings: a point with
# a third value is a corner.
PEN = [1.0]                  # how much heavier the inside lines are cut: a head on a card is seen at a third of its size at the table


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
    w *= PEN[0]; Q = run(P); n = len(Q) - 1; L, R = [], []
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
    w *= PEN[0]; gap *= PEN[0]; r = random.Random(seed); Q = run(E); o = []; a = math.radians(ang); dx, dy = math.cos(a), -math.sin(a); step = 0
    for p, q in zip(Q, Q[1:]):
        # spaced by how far apart the cuts lie, not by how long the edge is
        step += abs((q[0] - p[0]) * -dy + (q[1] - p[1]) * dx)
        while step >= gap:
            step -= gap; l = long * (1 - vary * r.random()); x, y = q; o.append("M%.1f %.1fL%.1f %.1fL%.1f %.1fZ" % (x - dx * 4 - dy * w / 2, y - dy * 4 + dx * w / 2, x + dx * l, y + dy * l, x - dx * 4 + dy * w / 2, y - dy * 4 - dx * w / 2))
    return flat("".join(o), ink)


def solid(P, lit, dark, edge=None, more="", w=4.8, long=24, gap=5.6, rim=None, raw=False, ang=218, inner=""):
    """One thing: its flat, its shadow to the right of `edge`, the cuts between, what is
    drawn on it, its outline, and the light that catches its far side."""
    d = P if raw else loop(P); o = [flat(d, lit)]; e = ""
    if edge: E = run(edge); e = flat(pen([(E[0][0], -200)] + E + [(E[-1][0], 900), (700, 900), (700, -200)]), dark) + cuts(edge, long, gap, ang=ang)
    o.append(inside(d, inner, e, more, brush(rim, 5, RIM) if rim else "")); o.append(line(d, w)); return "".join(o)

def _corners(d):
    """The outline of a path as points, one list a loop. Only what we write by hand in
    capitals: M L H V C Q Z."""
    o, x, y = [], 0.0, 0.0; T = re.findall(r"[A-Za-z]|-?\d*\.?\d+", d); i = 0; c = "M"
    num = lambda n: [float(v) for v in T[i:i + n]]
    while i < len(T):
        if T[i].isalpha(): c = T[i]; i += 1
        if c == "Z": continue
        if c not in "MLHVCQ": return None
        n = {"M": 2, "L": 2, "H": 1, "V": 1, "C": 6, "Q": 4}[c]; v = num(n); i += n
        if c == "M": o.append([(v[0], v[1])]); c = "L"
        elif c == "H": o[-1].append((v[0], y))
        elif c == "V": o[-1].append((x, v[0]))
        elif c == "L": o[-1].append((v[0], v[1]))
        else:
            p = [(x, y)] + list(zip(v[::2], v[1::2])); m = len(p) - 1
            for k in range(1, 11): t = k / 10; o[-1].append(tuple(sum(math.comb(m, j) * (1 - t) ** (m - j) * t ** j * p[j][z] for j in range(m + 1)) for z in (0, 1)))
        x, y = o[-1][-1]
    return o


def gouge(d, angle=38, gap=5.0, w=1.5, ink=INK, wild=.35, seed=1):
    """`hatch`, cut and not ruled: over the same area, each stroke starts thick on its right,
    in the dark, and runs out to a point toward the lamp. What a figure's shade is made of."""
    L = _corners(d)
    if L is None: return hatch(d, angle, gap, w, ink)
    a = math.radians(angle); ux, uy = math.sin(a), -math.cos(a); nx, ny = -uy, ux; r = random.Random(seed); o = []     # along the cut, toward the dark; and across it
    if ux < 0: ux, uy = -ux, -uy
    S = [(p, q) for l in L for p, q in zip(l, l[1:] + l[:1])]; D = [p[0] * nx + p[1] * ny for l in L for p in l]; k = min(D) + gap * .5
    while k < max(D):
        X = []
        for p, q in S:
            s, t = p[0] * nx + p[1] * ny - k, q[0] * nx + q[1] * ny - k
            if (s < 0) != (t < 0): u = s / (s - t); X.append((p[0] + (q[0] - p[0]) * u) * ux + (p[1] + (q[1] - p[1]) * u) * uy)
        X.sort()
        for lo, hi in zip(X[::2], X[1::2]):
            if hi - lo < 1.5: continue
            lo += (hi - lo) * wild * r.random(); h = w * (.8 + .25 * r.random()); at_ = lambda s, z: "%.1f %.1f" % (nx * (k + z) + ux * s, ny * (k + z) + uy * s)
            o.append("M%sL%sL%sZ" % (at_(hi, -h), at_(hi, h), at_(lo, 0)))
        k += gap * (.9 + .2 * r.random())
    return flat("".join(o), ink)


def svg(o, w, h, shake=3.0, seed=4, view=None):
    """`shake`: how far the hand trembles, in units of the drawing. 0 for what must tile
    or line up with something else."""
    faces = "".join("@font-face{font-family:%s;src:url(file://%s/%s.ttf)}" % (f, FONTS, f) for f in ("Alegreya-Bold", "Alegreya-Medium", "IMFellEnglish-Regular"))
    f = '<filter id="hand" x="-5%%" y="-5%%" width="110%%" height="110%%"><feTurbulence type="fractalNoise" baseFrequency=".035" numOctaves="2" seed="%d"/><feDisplacementMap in="SourceGraphic" scale="%s"/></filter>' % (seed, shake) if shake else ""
    body = "".join(x if isinstance(x, str) else "".join(x) for x in o)
    return '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="%s"><style>%s</style><defs>%s</defs><g%s>%s</g></svg>' % (w, h, view or "0 0 %d %d" % (w, h), faces, f, ' filter="url(#hand)"' if shake else "", body)


JS = """const {chromium}=require('playwright'),fs=require('fs');(async()=>{const J=JSON.parse(fs.readFileSync(process.argv[2]));const b=await chromium.launch();for(const j of J){const p=await b.newPage({viewport:{width:j.w,height:j.h},deviceScaleFactor:j.x});await p.goto('file://'+j.html);await p.evaluate(()=>document.fonts.ready);await p.screenshot({path:j.png,omitBackground:true});await p.close()}await b.close()})()"""


def draw(jobs, scale=1):
    """[(name, svg or list, w, h, alpha[, shake])] -> {name: PIL image}. One browser for all."""
    from PIL import Image
    d = tempfile.mkdtemp(prefix="ink"); J = []
    for k, j in enumerate(jobs):
        name, o, w, h, alpha = j[:5]; s = o if isinstance(o, str) else svg(o, w, h, *(j[5:6]))
        html = os.path.join(d, "%d.html" % k); open(html, "w").write('<!doctype html><meta charset="utf8"><body style="margin:0;background:%s">%s' % ("transparent" if alpha else NIGHT, s)); J.append(dict(html=html, png=os.path.join(d, "%d.png" % k), w=w, h=h, x=scale))
    json.dump(J, open(os.path.join(d, "j.json"), "w")); open(os.path.join(d, "s.js"), "w").write(JS)
    env = dict(os.environ, NODE_PATH=subprocess.check_output(["npm", "root", "-g"], text=True).strip()); subprocess.run(["node", os.path.join(d, "s.js"), os.path.join(d, "j.json")], check=True, env=env)
    return {j[0]: Image.open(io.BytesIO(open(q["png"], "rb").read())).convert("RGBA" if j[4] else "RGB") for j, q in zip(jobs, J)}


def save(jobs, scale=1, quality=90, root=OUT):
    """Draw, and write each as <root>/<name>.webp."""
    for name, im in draw(jobs, scale).items():
        p = os.path.join(root, name + ".webp"); os.makedirs(os.path.dirname(p), exist_ok=True); im.save(p, quality=quality, method=6); print("wrote", name, im.size, flush=True)
