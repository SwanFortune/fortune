"""The hand all of it is drawn with: ink line, flat colour, hatching, lamplight.

Read README.md first. A drawing is a list of SVG strings; `save()` rasterises one with
Chromium and writes it where the game looks for it.

    from ink import *
    o = [shape(FACE_PATH, FLESH), shade(FACE_PATH, "M60 0 ...Z", DUSK), line("M...", 3)]
    save([("sitter/colette-fabre/head", o, 800, 800, True)])
"""
import io, json, math, os, random, subprocess, tempfile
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
