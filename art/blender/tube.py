"""What the Minitel's tube can show (scenes/MinitelScreen.gd, `image` in
minitel.json). Small, plain and high in contrast: the tube makes squares of it.

    python tube.py [name ...]

Writes assets/art/minitel/<name>.webp. Any picture will do in its place."""
import sys
from lib import *
from PIL import Image, ImageDraw, ImageFilter
import sitters as S
W, H = 440, 228
DIR = os.path.join(OUT, "minitel"); os.makedirs(DIR, exist_ok=True)


def shot(name, at, to, fov, key=(-.5, -.8, .7), power=14, back=5):
    camera(at, to, fov); world((.004, .004, .004), 1)
    light("AREA", key, power, (1, 1, 1), .25, to); light("AREA", (.7, .5, .5), back, (1, 1, 1), .3, to)
    im = Image.open(render(os.path.join(TMP, name + ".png"))).convert("RGB")
    im.save(os.path.join(DIR, name + ".webp"), quality=90)


def bernard():
    sk = S.skin_("fair" if "fair" in S.SK else list(S.SK)[0]); S.head(sk, 1.12, 1.15, 1.35, .9, mood=.6); S.moustache(S.hair_mat("#4a4038"), 1.25); S.glasses(mat("rim", "#111"), .025, 1.1)
    S.shoulders(S.cloth("shirt", "#d8d2c4"), 1.15); S.collar(S.cloth("shirt", "#d8d2c4"))
    for s in (-1, 1): ball(.036, (s * .088, .015, .045), S.hair_mat("#4a4038"), (.45, 1, 1))
    shot("bernard", (0, -1.15, -.02), (0, 0, -.035), 27, power=9)


def chat():
    m = mat("fur", "#8a8078", .9, bump=.6, scale=90, sheen=.5); d = mat("dark", "#2a2622", .6); w = mat("white", "#eee", .6)
    ball(.10, (.05, .06, .085), m, (1.35, .9, .85)); ball(.062, (-.075, -.02, .150), m, (1.05, .95, .92))
    for s in (-1, 1):
        lathe([(.022, 0), (.012, .022), (.001, .040)], (-.075 + s * .034, -.015, .192), m, (0, s * 14, 0), 24); ball(.011, (-.075 + s * .024, -.072, .158), w, (1, .5, .75)); ball(.0055, (-.075 + s * .024, -.078, .158), d, (.5, .5, 1.1))
        for k in (-1, 0, 1): tube([(-.075 + s * .016, -.078, .138), (-.075 + s * .085, -.080, .138 + k * .012)], .0009, w)
        ball(.022, (-.085 + s * .035, -.075, .022), m, (.9, 1.5, .8))
    ball(.006, (-.075, -.080, .143), d); tube([(.16, .08, .06), (.25, .04, .05), (.26, -.04, .10), (.22, -.06, .15)], .014, m)
    box((.62, .16, .02), (0, -.12, 0), d, bevel=.006)
    for r in range(3):
        for c in range(15): box((.030, .030, .014), (-.262 + c * .0375, -.172 + r * .038, .016), w, bevel=.004)
    shot("chat", (-.05, -1.1, .42), (0, -.02, .085), 27, power=16)


def pizza():
    lathe([(0, .004), (.15, .004), (.162, .016), (.175, .014), (.178, 0), (0, 0)], (0, 0, 0), mat("crust", "#b98a50", .8, bump=.5, scale=50)); lathe([(0, .007), (.152, .007), (.152, .004)], (0, 0, 0), mat("cheese", "#e8d28a", .5, bump=.4, scale=40), n=64)
    r = random.Random(3)
    for i in range(11): t = i * 2.4; q = .045 * math.sqrt(i + .4); lathe([(0, .004), (.017, .004), (.019, 0)], (q * math.cos(t), q * math.sin(t), .008), mat("ham", "#5a1a12", .5), n=24)
    d = mat("void", "#000", 1)  # what is gone of it
    d.node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = 0
    shape([(0, 0)] + [(.2 * math.cos(t), .2 * math.sin(t)) for t in np.linspace(-1.75, .15, 20)], .05, d, (0, 0, .01), bevel=0)
    shot("pizza", (0, -.62, .55), (0, -.005, 0), 38, power=10)


def voiture():
    b = mat("paint", "#9ab0c4", .25, coat=1); g = mat("pane", "#0a0c10", .1); t = mat("tyre", "#111", .8); w = mat("white", "#eee", .4)
    box((.50, .20, .085), (0, 0, .085), b, bevel=.025, seg=5); shape([(-.235, 0), (-.215, .095), (.05, .100), (.135, 0)], .185, b, (0, 0, .122), (90, 0, 0), .008)
    shape([(-.195, .012), (-.185, .080), (-.085, .082), (-.085, .012)], .2, g, (0, 0, .122), (90, 0, 0), .001); shape([(-.070, .012), (-.070, .082), (.040, .084), (.108, .012)], .2, g, (0, 0, .122), (90, 0, 0), .001)
    for x in (-.15, .15):
        for y in (-.095, .095): lathe([(0, -.014), (.043, -.014), (.046, 0), (.043, .014), (0, .014)], (x, y, .045), t, (90, 0, 0), 40); lathe([(0, -.016), (.022, -.016), (.022, .016), (0, .016)], (x, y, .045), w, (90, 0, 0), 30)
    ball(.014, (.245, -.06, .095), w); m = mat("dog", "#d8c8a8", .9, bump=.5)  # and the dog, at the window
    ball(.028, (.012, -.110, .172), m); ball(.015, (.032, -.128, .165), m, (1.4, 1, .9)); ball(.005, (.050, -.135, .168), ink()); ball(.004, (.020, -.137, .180), ink())
    for s in (-.018, .012): ball(.012, (.006 + s, -.118, .176), mat("ear", "#6a5038", .9), (.6, .6, 1.5))
    box((2, 2, .01), (0, 0, -.005), mat("road", "#101010", .9), bevel=0)
    shot("voiture", (.42, -1.25, .30), (.0, 0, .105), 28, power=18)


def fantome():
    m = mat("sheet", "#e8e8e8", .8); vs = []; n = 96; fs = []; prof = [(0, .30), (.05, .295), (.085, .265), (.098, .22), (.105, .15), (.125, .07), (.150, .0)]
    for j, (r, z) in enumerate(prof):
        for i in range(n): a = 2 * math.pi * i / n; k = 1 + .16 * (j / 6) ** 2 * math.sin(a * 7); vs.append((r * k * math.cos(a), r * k * math.sin(a), z + (.012 * math.sin(a * 7 + 1) if j == 6 else 0)))
    for j in range(len(prof) - 1):
        for i in range(n): k = (i + 1) % n; fs.append((j * n + i, j * n + k, (j + 1) * n + k, (j + 1) * n + i))
    me = bpy.data.meshes.new("sheet"); me.from_pydata(vs, [], fs); link(me, "sheet", m)
    for s in (-1, 1): ball(.015, (s * .032, -.086, .232), mat("hole", "#000", 1), (.8, .5, 1.3))
    ball(.034, (.135, -.05, .205), m, (.8, .8, 1.5), (0, 25, 0)); tube([(.085, -.03, .14), (.13, -.05, .165), (.137, -.05, .20)], .024, m)  # hello
    shot("fantome", (0, -1.2, .22), (.01, 0, .150), 28, power=11)


# ── the flat ones, drawn ─────────────────────────────────────────────────
def draw(name, fn):
    im = Image.new("L", (W * 2, H * 2), 0); fn(ImageDraw.Draw(im)); im.resize((W, H), Image.LANCZOS).convert("RGB").save(os.path.join(DIR, name + ".webp"), quality=92)


def gants(d):
    for x in (150, 440, 730):  # three left gloves, in line
        d.rounded_rectangle([x - 62, 190, x + 62, 350], 40, fill=205); d.rounded_rectangle([x - 58, 340, x + 58, 415], 12, fill=120)
        for i, h in enumerate((92, 60, 66, 100)): d.rounded_rectangle([x - 62 + i * 32, h, x - 34 + i * 32, 260], 14, fill=205)
        d.line([(x + 50, 300), (x + 108, 215)], fill=205, width=34); d.ellipse([x + 90, 196, x + 126, 232], fill=205)
        for i in range(3): d.line([(x - 30 + i * 30, 262), (x - 30 + i * 30, 320)], fill=70, width=6)


def pendule(d):
    c = (440, 228); R = 205; d.ellipse([c[0] - R, c[1] - R, c[0] + R, c[1] + R], fill=110); d.ellipse([c[0] - 182, c[1] - 182, c[0] + 182, c[1] + 182], fill=235)
    for i in range(12): t = i * math.pi / 6; d.line([c[0] + 145 * math.sin(t), c[1] - 145 * math.cos(t), c[0] + 172 * math.sin(t), c[1] - 172 * math.cos(t)], fill=0, width=14 if i % 3 == 0 else 7)
    for t, l, w in ((2 * math.pi * (10 + 4 / 60) / 12, 92, 18), (2 * math.pi * 4 / 60, 140, 11)): d.line([c, (c[0] + l * math.sin(t), c[1] - l * math.cos(t))], fill=0, width=w)
    d.ellipse([c[0] - 14, c[1] - 14, c[0] + 14, c[1] + 14], fill=0)


def loup(d):
    d.rectangle([0, 0, 880, 456], fill=150); d.ellipse([150, -60, 760, 520], fill=225)  # the lamp on the wall
    body = [(300, 400), (300, 250), (330, 180), (322, 120), (330, 40), (375, 95), (410, 95), (450, 36), (462, 110), (560, 160), (570, 178), (548, 192), (500, 196), (470, 215), (520, 300), (530, 400)]
    d.polygon(body, fill=0); d.line([(300, 330), (225, 300), (190, 220)], fill=0, width=34); d.ellipse([172, 196, 208, 236], fill=0)
    d.line([(505, 260), (590, 300)], fill=0, width=30)
    for x in (290, 440): d.rounded_rectangle([x, 382, x + 140, 432], 24, fill=0); d.ellipse([x + 104, 356, x + 150, 402], fill=0); d.ellipse([x + 116, 368, x + 138, 390], fill=225)  # slippers, with a pompom


def treize(d):
    from glyphs import ZODIAC
    c = (440, 228); R, r = 214, 120
    for q in (R, r): d.ellipse([c[0] - q, c[1] - q, c[0] + q, c[1] + q], outline=235, width=7)
    for i in range(13):
        t = -math.pi / 2 - math.pi / 13 + i * 2 * math.pi / 13; d.line([c[0] + r * math.cos(t), c[1] + r * math.sin(t), c[0] + R * math.cos(t), c[1] + R * math.sin(t)], fill=235, width=5)
        if i:
            u = t + math.pi / 13; x, y = c[0] + 167 * math.cos(u), c[1] + 167 * math.sin(u)
            for ln in ZODIAC[i - 1]: d.line([(x + a * 27, y + b * 27) for a, b in ln], fill=255, width=7, joint="curve")


def pluie(d):
    d.rectangle([170, 14, 710, 442], fill=70); r = random.Random(2)
    d.polygon([(170, 330), (280, 250), (380, 310), (500, 230), (620, 300), (710, 270), (710, 442), (170, 442)], fill=25)
    d.polygon([(470, 300), (530, 255), (590, 300)], fill=130); d.rectangle([482, 300, 578, 360], fill=90); d.rectangle([515, 315, 545, 345], fill=255)
    for _ in range(120): x, y = r.uniform(170, 700), r.uniform(14, 420); l = r.uniform(18, 44); d.line([(x, y), (x - l * .22, y + l)], fill=r.choice((150, 190, 235)), width=4)
    for b in ([150, 0, 180, 456], [700, 0, 730, 456], [426, 0, 452, 456], [150, 208, 730, 230], [150, 0, 730, 20], [120, 430, 760, 456]): d.rectangle(b, fill=215)


SHOTS = {f.__name__: f for f in (bernard, chat, pizza, voiture, fantome)}
FLAT = {f.__name__: f for f in (gants, pendule, loup, treize, pluie)}
if __name__ == "__main__":
    for n in sys.argv[1:] or [*FLAT, *SHOTS]:
        if n in FLAT: draw(n, FLAT[n])
        else: reset(W, H, 40); SHOTS[n]()
        print("wrote", n, flush=True)
