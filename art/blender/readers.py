"""The thirteen signs a reader can be, struck as medals: the glyph in gold on
enamel in its element's colour, in an oval of beaded gold, with its own stars.

    python readers.py [--draft]      Writes assets/art/reader/<key>.webp"""
import sys, json
from lib import *
from PIL import Image
from glyphs import ZODIAC, arc
DRAFT = "--draft" in sys.argv
KEYS = ["aries", "taurus", "gemini", "cancer", "leo", "virgo", "libra", "scorpio", "sagittarius", "capricorn", "aquarius", "pisces"]
G = dict(zip(KEYS, ZODIAC)); G["serpentarius"] = [[(-.42, -.85), (-.42, .25)] + arc(0, .25, .42, 180, 0) + [(.42, -.85)], [(-.95, .1), (-.65, -.2), (-.25, .1), (.2, -.2), (.6, .1), (.95, -.2)]]
EN = {"fire": "#4e1510", "earth": "#1c3322", "air": "#4a3a14", "water": "#142c48"}; RIM = {"fire": "#ff7a40", "earth": "#a6d070", "air": "#ffe49a", "water": "#62b0ff"}
els = {k[7:]: v["element"] for k, v in json.load(open(os.path.join(ROOT, "godot/data/base/art_manifest.json")))["assets"].items() if k.startswith("reader/")}
os.makedirs(os.path.join(OUT, "reader"), exist_ok=True)
for i, (k, g) in enumerate(G.items()):
    el = els[k]; reset(288 if DRAFT else 768, 384 if DRAFT else 1024, 24 if DRAFT else 72); camera((0, -.9, 0), (0, 0, 0), 15.4); world((.03, .022, .03), .6)
    sheet(.6, .6, velvet(), (0, .03, 0), (90, 0, 0), nx=80, ny=80, f=lambda x, y: (0, 0, .003 * math.sin(x * 40 + 2 * math.sin(y * 15)) * math.sin(y * 22)))
    ov = lambda r, n=96: [(r * .80 * math.cos(t), r * 1.06 * math.sin(t)) for t in [j * 2 * math.pi / n for j in range(n)]]
    shape(ov(.112), .008, mat("en" + el, EN[el], .12, coat=1.0, vary=.35, scale=30, bump=.05), (0, .012, 0), (90, 0, 0), .003)
    for r, w in ((.114, .0058), (.103, .0016)): tube([(x, .006 if r > .11 else .0055, z) for x, z in ov(r)], w, gold(), closed=True)
    for j in range(64): t = j * math.pi / 32; ball(.0021, (.1085 * .80 * math.cos(t), .006, .1085 * 1.06 * math.sin(t)), gold(), seg=12)
    for j in range(12): t = j * math.pi / 6 + math.pi / 12; ball(.0030, (.096 * .80 * math.cos(t), .006, .096 * 1.06 * math.sin(t)), gold() if j % 3 else mat("gem", "#b01026" if el != "fire" else "#e8c060", .05, coat=1), seg=16)
    for ln in g: tube([(x * .050, -.001, -y * .050) for x, y in ln], .0054, gold())
    r = random.Random(i + 40); P = [(.064 * math.cos(a) * .92, .080 * math.sin(a)) for a in sorted(r.uniform(.3, 6.0) for _ in range(6))]
    for x, z in P: ball(r.uniform(.0012, .0026), (x, .004, z), mat("st", "#fff", 1, emit="#fff0c8", power=2.5), seg=10)
    for a, b in zip(P, P[1:]): tube([(a[0], .005, a[1]), (b[0], .005, b[1])], .0004, gold(), poly=True)
    light("AREA", (-.42, -.45, .48), 9, srgb("#ffd9b0"), .14, (0, 0, 0)); light("AREA", (.45, -.25, -.20), 5, srgb(RIM[el]), .2, (0, 0, 0)); light("AREA", (0, -.8, .4), 4, srgb("#ffcfa0"), .5, (0, 0, 0))
    a = np.asarray(Image.open(render(os.path.join(TMP, k + ".png"))).convert("RGB"), float) / 255; a = a ** 2.2 * 1.2; a = (a * (2.51 * a + .03)) / (a * (2.43 * a + .59) + .14)
    Image.fromarray((np.clip(a, 0, 1) ** (1 / 2.2) * 255).astype("uint8")).save(os.path.join(TMP if DRAFT else os.path.join(OUT, "reader"), k + ".webp"), quality=90, method=6); print("wrote", k, flush=True)
