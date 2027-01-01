"""The people who sit down, as painted clay: santons, the little figures a
French village makes of itself, each with their trade on them.

    python sitters.py [slug ...] [--draft]

SUPERSEDED by folk.py: running this overwrites its portraits. tube.py still uses these heads.

Three of each, because a face is how composure is read: closed, softer and
mended (UIKit.sitter_portrait_art() picks by how far they have been reached).
Writes assets/art/sitter/<slug>.webp, <slug>-softer.webp, <slug>-mended.webp."""
import sys
from lib import *
from PIL import Image
DRAFT = "--draft" in sys.argv


def fuse(parts, voxel, smooth=8):
    bpy.context.view_layer.update()
    for o in bpy.context.selected_objects: o.select_set(False)
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]; bpy.ops.object.join(); o = parts[0]
    r = o.modifiers.new("r", "REMESH"); r.mode = "VOXEL"; r.voxel_size = voxel; r.use_smooth_shade = True
    s = o.modifiers.new("s", "SMOOTH"); s.iterations = smooth; s.factor = .5
    return o


def bone(a, b, r0, r1, m, n=8): return [ball(r0 + (r1 - r0) * i / n, [a[k] + (b[k] - a[k]) * i / n for k in range(3)], m, seg=20) for i in range(n + 1)]
def half(r, at, m, tilt, below=False):
    """An eyelid: half a shell, turned over the eye."""
    n = 28; pf = [(r * math.sin(i / 14 * math.pi / 2), r * math.cos(i / 14 * math.pi / 2) * (-1 if below else 1)) for i in range(15)]
    o = lathe(pf, at, m, (tilt, 0, 0), n, sub=1); return o


def head(sk, w=1.0, jaw=1.0, nose=1.0, age=0.0, lips="#8a4a40", brow="#3a2618", brow_w=1.0, eye="#4a2f1c", mood=0.0, freckles=False, lash=False):
    P = [ball(.100, (0, .008, .022), sk, (.80 * w, .90, 1.0)), ball(.072, (0, -.020, -.050), sk, (.92 * w * jaw, .86, 1.0)), ball(.026 * jaw, (0, -.056, -.102), sk, (1.35, .95, .85))]
    for s in (-1, 1):
        P += [ball(.030, (s * .040 * w, -.054, -.030 + .005 * mood), sk, (1, .82, 1.1)), ball(.022, (s * .083 * w, .006, -.004), sk, (.38, .75, 1.15)), ball(.0085 * nose, (s * .0115 * nose, -.100, -.036), sk), *bone((s * .012, -.086, .030), (s * .052 * w, -.070, .026), .010, .008, sk, 5)]
        if age: P += bone((s * .024, -.092, -.040), (s * .036, -.078, -.066), .005 * age, .004 * age, sk, 5)
    P += bone((0, -.088, .022), (0, -.108 - .006 * nose, -.026), .0085, .0140 * nose, sk) + bone((0, .012, -.07), (0, .022, -.19), .044 * w, .050 * w, sk)
    fuse(P, .0026 if not DRAFT else .004, 7)
    white = mat("eyewhite", "#e8dfd0", .15, coat=.6); iris = mat("iris" + eye, eye, .1, coat=1.0); lid = mat("lid" + sk.name, tuple(x * .82 for x in sk.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value[:3]), .6, sss=.2)
    look = -7 + 7 * mood; side = 4 * (1 - mood); up_, low = 17 + 9 * mood, 24 - 14 * mood
    # Sunk in the head, not stood on it, and each layer of the eye only just proud
    # of the last, so nothing comes through the lids. `up_` and `low` are how far
    # above and below straight ahead the lids stop: tired, then a smile's eyes.
    for s in (-1, 1):
        c = (s * .034 * w, -.0630, .004); ball(.0158, c, white); d = Vector((math.sin(math.radians(side)), -math.cos(math.radians(side)) * math.cos(math.radians(look)), math.sin(math.radians(look)))); q = Vector(c)
        ball(.01165, q + d * .0050, iris); ball(.0080, q + d * .0090, ink()); ball(.0014, q + d * .0168 + Vector((-.0034, 0, .0036)), mat("glint", "#fff", 1, emit="#fff", power=2.0), seg=10)
        half(.0180, c, lid, -up_); half(.0178, c, lid, low, True)
        if lash: e = math.radians(up_); tube([(c[0] + .0183 * math.sin(t), c[1] - .0183 * math.cos(t) * math.cos(e), c[2] + .0183 * math.cos(t) * math.sin(e)) for t in [-1.1 + .275 * k for k in range(9)]], .0010, ink())
        lift = .008 * mood; inn = -.0025 + .009 * mood
        tube([(s * .013 * w, -.096, .033 + lift + inn), (s * .030 * w, -.095, .040 + lift + .003 * mood), (s * .052 * w, -.076, .034 + lift - .001)], .0044 * brow_w, mat("brow" + brow, brow, .9), taper=[.8, 1.1, .45])
    lp = mat("lip" + lips, lips, .45, sss=.2); up = -.0045 + .0135 * mood; hw = .0205 + .005 * mood
    m_ = [(-hw, -.080, -.066 + up), (-hw * .5, -.0905, -.0668 + up * .22), (0, -.094, -.0670), (hw * .5, -.0905, -.0668 + up * .22), (hw, -.080, -.066 + up)]
    tube([(x, y - .0005, z + .0028) for x, y, z in m_], .0036, lp, taper=[.3, 1, .85, 1, .3]); tube([(x * .86, y - .0005, z - .0044) for x, y, z in m_], .0046, lp, taper=[.3, 1, 1.15, 1, .3]); tube([(x, y - .0032, z - .0005) for x, y, z in m_], .0011, mat("mline", "#2c100c", .8), taper=[.5, 1, 1, 1, .5])
    if freckles:
        r = random.Random(3); f = mat("freckle", "#9a5a34", .8)
        for _ in range(34): a = r.uniform(-.9, .9); x = .060 * math.sin(a); ball(.0011, (x, -.0885 + .30 * x * x * 6, -.012 - r.uniform(0, .022)), f, (1, .4, 1), seg=8)


def hair_mat(c): return mat("hair" + c, c, .55, bump=.9, vary=.35, scale=26, stretch=(3, 3, .5), sheen=.3)
def strands(pts_fn, n, r, m, taper=(1, 1, .5)):
    for i in range(n): tube(pts_fn(i / max(1, n - 1)), r, m, taper=list(taper))
def cap_hair(m, w=1.0, cut=.0, part=.022, tied=False):
    """A head of hair: a shell with the face cut out of it, and over it strands
    combed from a parting, down past the temples and behind the ears."""
    sh = fuse([ball(.1035, (0, .016, .030), m, (.84 * w, .92, 1.0)), ball(.080, (0, .040, -.030), m, (.98 * w, .85, 1.1))], .004, 4)
    b = ball(.090, (0, -.080, -.034 + cut), None, (.79 * w, .82, 1.10)); c = sh.modifiers.new("cut", "BOOLEAN"); c.object = b; c.operation = "DIFFERENCE"; c.solver = "EXACT"; b.hide_render = True
    for i in range(30):
        u = i / 29; y0 = -.072 + .135 * u; z0 = .030 + .1075 * math.sqrt(max(.02, 1 - ((y0 - .016) / .098) ** 2)); y1 = -.052 + .118 * u
        for s in (-1, 1):
            q = part * (1 - u * .6); far = .088 * w
            if tied: tube([(q, y0, z0), (s * far * .62, y0 + .010, z0 - .014), (s * far * .99, y0 * .75 + .020, .052 - .012 * u), (s * far * .93, .052 + .02 * u, .030 - .030 * u), (s * far * .55, .100, .040 - .02 * u)], .0062, m, taper=[.7, 1.1, 1.1, 1, .5]); continue
            tube([(q, y0, z0), (q + s * (.040 + .010 * s * 0) , y0 + .004 - .012 * (1 - u), z0 - .012), (s * far * .97, y1 - .004, .066 + cut), (s * far * 1.03, y1 + .010, .030 + .3 * cut), (s * far * .98, y1 + .020 + .01 * u, -.004 - .035 * u)], .0066, m, taper=[.7, 1.1, 1.15, 1, .5])
def shoulders(m, w=1.0, z=-.19, slope=1.0):
    P = bone((-.115 * w, .02, z - .035 * slope), (.115 * w, .02, z - .035 * slope), .062, .062, m, 10) + [ball(.12, (0, .03, z - .12), m, (1.35 * w, .8, 1.1)), ball(.07, (-.15 * w, .02, z - .09), m, (1, 1, 1.5)), ball(.07, (.15 * w, .02, z - .09), m, (1, 1, 1.5))]
    return fuse(P, .004, 8)
def chest(x, z, w=1.0, lift=.004):
    """The front of the coat at (x, z): where anything worn on it lies."""
    e = 1 - (x / (.162 * w)) ** 2 - ((z + .31) / .132) ** 2; return .03 - .096 * math.sqrt(max(.02, e)) - lift
def band(p0, p1, wide, m, w=1.0, lift=.004, sag=0.0):
    """A strip of cloth laid across the chest from p0 to p1, each (x, z)."""
    d = Vector((p1[0] - p0[0], p1[1] - p0[1])); n_ = Vector((-d.y, d.x)).normalized(); vs, fs = [], []; N, K = 50, 6
    for i in range(N + 1):
        for k in range(K + 1): t = i / N; q = Vector(p0) + d * t + n_ * wide * (k / K - .5); x, z = q.x, q.y - sag * math.sin(math.pi * t); vs.append((x, chest(x, z, w, lift), z))
    for i in range(N):
        for k in range(K): a = i * (K + 1) + k; fs.append((a, a + 1, a + K + 2, a + K + 1))
    me = bpy.data.meshes.new("band"); me.from_pydata(vs, [], fs); o = link(me, "band", m); q = o.modifiers.new("t", "SOLIDIFY"); q.thickness = .004; return o
def collar(m, z=-.155, open_=.5, h=.038, r=.058):
    for s in (-1, 1): shape([(0, 0), (s * .050, .012), (s * .058, -.018), (s * .022, -h - .022)], .005, m, (s * .004, -.066, z - .004), (66, s * 8, 0), .004)
    lathe([(r, z - .010), (r + .004, z + .010), (r + .001, z + .014), (r - .003, z)], (0, .016, 0), m, (8, 0, 0))
def glasses(m, r=.021, w=1.0):
    for s in (-1, 1):
        c = (s * .0335 * w, -.0965, .003); tube([(c[0] + r * math.cos(t), c[1] + .16 * (c[0] + r * math.cos(t)) ** 2 * 10, c[2] + r * math.sin(t)) for t in [i / 12 * math.pi for i in range(24)]], .0014, m, closed=True); tube([(s * (.0335 * w + r), -.092, .006), (s * .084 * w, -.03, .012), (s * .086 * w, .01, .010)], .0012, m)
    tube([(-.0125 * w, -.103, .008), (0, -.108, .012), (.0125 * w, -.103, .008)], .0013, m)
def moustache(m, s_=1.0, droop=.0):
    for s in (-1, 1):
        for k in range(7): t = k / 6; tube([(s * .002, -.106, -.045 - .004 * t), (s * .016 * s_, -.106 + .002 * t, -.049 - .006 * t), (s * (.030 + .006 * t) * s_, -.092, -.052 - droop - .010 * t), (s * (.042 + .003 * t) * s_, -.082, -.046 - droop * 1.6 - .010 * t)], .0042, m, taper=[.8, 1.1, .9, .25])
def beard(m, L=.07, w=1.0):
    r = random.Random(5)
    for i in range(90):
        a = -1.45 + 2.9 * i / 89 + r.uniform(-.03, .03); q = 1 - abs(a) / 1.5; x = .070 * w * math.sin(a); y = -.074 * math.cos(a) * .96 - .006; z0 = -.030 - .062 * q
        for k in range(2): tube([(x, y, z0 + .012 * k), (x * 1.06, y - .012, z0 - L * .35), (x * .8 + r.uniform(-.006, .006), y - .010 + .01 * r.random(), z0 - L * (.65 + .5 * q))], .0056, m, taper=[1, 1, .2])


SK = {"fair": "#d9a585", "ruddy": "#c98566", "tan": "#b07a56", "pale": "#dcb49a", "olive": "#a8765a", "dark": "#7a4c34"}
def skin_(k): return mat("skin_" + k, SK[k], .52, sss=.22, bump=.10, vary=.07, scale=34)
def cloth(n, c, bump=.5, sc=160): return mat(n, c, .9, sheen=.35, bump=bump, vary=.18, scale=sc)

def mme_perrot(t):
    head(skin_("ruddy"), 1.02, 1.0, 1.05, .3, mood=t, brow="#7a6a5c", eye="#3f5a4a"); shoulders(cloth("blouse", "#5d7486")); collar(cloth("wcol", "#d9d0bd"))
    sc = cloth("scarf", "#a8402f", .4, 60); d = mat("dot", "#e8d8b8", .8)
    P = [ball(.110, (0, .016, .030), sc, (.86, .96, 1.0)), ball(.075, (0, .040, -.045), sc, (1.1, 1, 1.1))]; o = fuse(P, .004, 4); b = ball(.092, (0, -.055, -.022), None, (.80, .9, 1.02)); m = o.modifiers.new("cut", "BOOLEAN"); m.object = b; m.operation = "DIFFERENCE"; m.solver = "EXACT"; b.hide_render = True
    for i in range(0): a = -1.9 + 3.8 * i / 23; tube([(.084 * math.sin(a), -.058 * math.cos(a) * .9 + .0, .055 + .055 * math.cos(a)), (.086 * math.sin(a), -.052 * math.cos(a), .060 + .055 * math.cos(a))], .005, sc) if False else None
    tube([(-.076, -.030, -.03), (-.050, -.066, -.088), (0, -.086, -.122), (.050, -.066, -.088), (.076, -.030, -.03)], .008, sc, taper=[.7, 1, 1.2, 1, .7]); ball(.014, (0, -.090, -.126), sc)
    for s in (-1, 1): shape([(0, 0), (s * .032, -.012), (s * .022, -.050)], .006, sc, (0, -.094, -.128), (82, 0, 0), .004)
    r = random.Random(1)
    for _ in range(46): a, b_ = r.uniform(-2.6, 2.6), r.uniform(.15, 1.25); ball(.0034, (.0935 * math.sin(a) * math.sin(b_), .016 - .1045 * math.cos(a) * math.sin(b_), .030 + .1085 * math.cos(b_)), d, seg=10) if b_ < .95 or abs(a) > 1.3 else None
def ambroise(t):
    head(skin_("ruddy"), 1.16, 1.18, 1.25, .5, mood=t, brow="#2c1c14", brow_w=1.5, eye="#3a2a1c"); shoulders(cloth("shirt", "#c9c0ae"), 1.22); collar(cloth("shirt", "#c9c0ae"), r=.066)
    ap = cloth("apron", "#e4dccb"); sheet(.19, .20, ap, (0, -.100, -.305), (82, 0, 0), nx=40, ny=30, f=lambda x, y: (0, 0, -.9 * x * x + .003 * math.sin(x * 60)), thick=.003); [tube([(s * .085, -.092, -.215), (s * .092, -.05, -.170), (s * .088, .02, -.150)], .008, ap) for s in (-1, 1)]
    k = cloth("kerch", "#8e1f1a", .4, 80); lathe([(.062, -.012), (.074, 0), (.062, .012)], (0, .008, -.158), k, (10, 0, 0)); ball(.012, (0, -.074, -.174), k, (1.3, 1, 1)); [shape([(0, 0), (s * .040, -.004), (s * .046, -.034)], .006, k, (0, -.080, -.176), (80, 0, 0), .004) for s in (-1, 1)]
    moustache(hair_mat("#2c1c14"), 1.25, .004); [strands(lambda u, s=s: [(s * .090, .0 + .05 * u, .035 - .02 * u), (s * .094, .01 + .05 * u, .005 - .02 * u), (s * .088, .015 + .05 * u, -.03)], 9, .007, hair_mat("#2c1c14")) for s in (-1, 1)]
def colette(t):
    head(skin_("pale"), .96, .92, .9, 0, mood=t, brow="#4a2e1c", brow_w=.75, eye="#3d5a6a", lips="#a04c48", lash=True); h = hair_mat("#5a3520"); cap_hair(h, .98, tied=True); ball(.044, (0, .066, .118), h, (1, 1, .85)); tube([(.036 * math.cos(a / 5 * math.pi), .066 + .036 * math.sin(a / 5 * math.pi), .108 + .004 * a) for a in range(12)], .012, h); [tube([(s * .078, -.035, .035), (s * .090, -.030, -.005), (s * .082, -.040, -.045)], .0042, h, taper=[1, 1, .2]) for s in (-1, 1)]
    shoulders(cloth("cardigan", "#4d6350", .8, 300)); collar(cloth("wcol", "#e6dcc8")); glasses(gold()); ball(.012, (0, -.080, -.172), mat("cameo", "#8a4a5a", .3, coat=.5), (1, .4, 1.25)); lathe([(.011, 0), (.0135, .002), (.011, .004)], (0, -.0835, -.172), gold(), (90, 0, 0), scale=(1, 1.25, 1), sub=0); [ball(.005, (.012, -.106 - .012 * i, -.225 - .032 * i), darkwood(), (1, .6, 1)) for i in range(3)]
def guillaume(t):
    head(skin_("fair"), 1.0, 1.0, 1.05, 0, mood=t, brow="#a0522a", eye="#46683f", freckles=True); h = hair_mat("#a4501f"); cap_hair(h, 1.0); n = cloth("navy", "#26324e", .4, 200); shoulders(n); collar(n)
    lathe([(0, .148), (.075, .146), (.092, .132), (.090, .110), (.0905, .070), (.088, .070)], (0, .012, .010), n, (-5, 0, 0)); lathe([(.0925, .074), (.0935, .078), (.0935, .092), (.0925, .096)], (0, .012, .010), mat("redband", "#a02420", .7), (-5, 0, 0), sub=0)
    v = mat("visor", "#120d0b", .12, coat=1); vs = [(.078 * math.sin(a), -.082 * math.cos(a) * .86 + .012) for a in [-1.05 + .105 * i for i in range(21)]]; shape(vs + [(.080 * math.sin(a), -.112 * math.cos(a) + .006) for a in [1.05 - .105 * i for i in range(21)]], .004, v, (0, 0, .078), (16, 0, 0), .002); ball(.012, (0, -.088, .108), gold(), (1, .4, 1)); [ball(.0055, (s * .040, -.080, -.235 - .035 * i), gold(), (1, .6, 1)) for s in (-1, 1) for i in range(2)]; band((-.125, -.225), (.105, -.400), .022, mat("strap", "#6a3c20", .5, bump=.3), 1, .006)
def mathis(t):
    head(skin_("olive"), .97, .95, .95, 0, mood=t, brow="#1c1410", eye="#2e2018", lips="#8f5048", lash=True); h = hair_mat("#1f1613"); cap_hair(h, .99); r = random.Random(4)
    for i in range(34): a = r.uniform(-1.6, 1.6); q = r.uniform(.4, 1); tube([(.03 * math.sin(a), .0, .128), (.072 * math.sin(a), -.055 * math.cos(a), .118), (.090 * math.sin(a) * q + r.uniform(-.02, .02), -.092 * math.cos(a), .062 + r.uniform(-.012, .022))], .0072, h, taper=[1, 1, .15])
    j = cloth("bleu", "#33567a", .5, 220); shoulders(j); collar(j); tube([(.086, -.060, .022), (.083, .045, .038)], .0036, mat("pb", "#c08a2a", .4)); c = mat("copper", "#b86a34", .25, metal=1)
    for i in range(6): tube([(-.135 + .062 * math.cos(a / 8 * math.pi) , -.02 + .055 * math.sin(a / 8 * math.pi) - .01 * i, -.215 + .055 * math.sin(a / 8 * math.pi + .6) - .003 * i) for a in range(16)], .0032, c, closed=True)
    box((.05, .006, .045), (.065, -.108, -.27), j, (-10, 0, 0), .003); tube([(.055, -.114, -.262), (.054, -.112, -.225)], .0035, red()); tube([(.070, -.114, -.262), (.071, -.112, -.218)], .0028, iron())
def havel(t):
    head(skin_("ruddy"), 1.10, 1.12, 1.1, .7, mood=t, brow="#9c948a", brow_w=1.4, eye="#36485a"); h = hair_mat("#a69e94"); [strands(lambda u, s=s: [(s * .090, -.02 + .04 * u, .040 - .01 * u), (s * .094, -.036 + .04 * u, -.012), (s * .080, -.058 + .04 * u, -.066 - .01 * u)], 10, .0085, h) for s in (-1, 1)]; moustache(h, 1.1, -.004)
    k = mat("felt", "#17151a", .8, sheen=.5, bump=.15); lathe([(0, .175), (.055, .172), (.082, .150), (.090, .110), (.091, .076), (.125, .070), (.131, .078), (.128, .066), (.090, .066)], (0, .012, .008), k, (-6, 0, 0)); lathe([(.0915, .078), (.093, .082), (.093, .096), (.0915, .10)], (0, .012, .008), mat("ribbon", "#3c1c22", .5), (-6, 0, 0), sub=0); shoulders(k, 1.15); collar(cloth("wcol", "#e6dcc8"), r=.064); shape([(0, 0), (.014, -.02), (.018, -.09), (0, -.11), (-.018, -.09), (-.014, -.02)], .006, mat("silk2", "#5a1420", .35), (0, -.094, -.180), (78, 0, 0), .004)
    for i, c in enumerate(("#23408a", "#e8e2d4", "#a01f24")): band((.150, -.232 - .024 * i), (-.09, -.400 - .024 * i), .023, mat("sash%d" % i, c, .5, sheen=.4), 1.15, .008)
def odile(t):
    head(skin_("pale"), .98, .96, 1.0, .6, mood=t, brow="#8a8078", brow_w=.8, eye="#4a5a50", lips="#96504a"); h = hair_mat("#8f8880"); cap_hair(h, 1.0); [strands(lambda u, s=s: [(s * .080, -.045 + .10 * u, .060), (s * .098, -.045 + .11 * u, .005), (s * .088, -.048 + .11 * u, -.070)], 13, .0095, h, (1, 1.1, .7)) for s in (-1, 1)]
    st = mat("strap", "#4a2a18", .5, bump=.3); lathe([(.094, -.006), (.0975, 0), (.094, .006)], (0, .010, .074), st, (8, 0, 0), scale=(.88, 1, 1)); lathe([(.012, 0), (.015, .002), (.013, .026), (.017, .030), (.015, .032), (.011, .026)], (.036, -.088, .072), brass(), (70, 0, 0)); lathe([(0, .024), (.012, .026)], (.036, -.088, .072), glass(), (70, 0, 0), sub=0)
    shoulders(cloth("wsh", "#cbbfa8")); collar(cloth("wsh", "#cbbfa8")); w = cloth("waist", "#4a3a5a", .5, 120); [band((s * .098, -.200), (s * .050, -.420), .085, w, 1, .005) for s in (-1, 1)]; tube([(x, chest(x, z, 1, .012), z) for x, z in ((-.05, -.300), (-.02, -.318), (.02, -.318), (.05, -.300))], .0018, gold()); ball(.012, (.0, -.074, -.176), mat("bow", "#7a2030", .5), (1.6, .7, .8))
def marceau(t):
    head(skin_("tan"), 1.0, 1.0, 1.3, .5, mood=t, brow="#d8d0c4", brow_w=1.7, eye="#5a6a70"); h = hair_mat("#cfc7ba"); beard(h, .085, 1.0); moustache(h, 1.15, .008); [strands(lambda u, s=s: [(s * .086, .0 + .05 * u, .03), (s * .098, .01 + .05 * u, -.01), (s * .092, .015 + .05 * u, -.045)], 8, .009, h) for s in (-1, 1)]
    f = mat("oldfelt", "#3f342a", .95, sheen=.3, bump=.4, vary=.3, scale=30); lathe([(0, .150), (.050, .156), (.076, .140), (.090, .085), (.094, .070), (.150, .052), (.160, .060), (.158, .050), (.094, .058)], (0, .012, .006), f, (-9, 4, 0)); lathe([(.0945, .072), (.096, .076), (.094, .090)], (0, .012, .006), ink(), (-9, 4, 0), sub=0); shoulders(cloth("earthcoat", "#4a4032", .7, 60), 1.05); s_ = cloth("knit", "#6a7048", .9, 260); [lathe([(.060 + .004 * i, -.014), (.080, 0), (.060, .014)], (0, .006, -.168 - .020 * i), s_, (10, 0, 6 * i)) for i in range(2)]; band((.045, -.205), (.056, -.400), .046, s_, 1.05, .010)
def renaud(t):
    head(skin_("pale"), .92, .92, 1.15, .35, mood=t, brow="#7a7068", eye="#40505c"); h = hair_mat("#8a8178"); [strands(lambda u, s=s: [(s * .060, .010 + .06 * u, .098), (s * .080, .005 + .07 * u, .060), (s * .083, .012 + .06 * u, .010)], 13, .0078, h) for s in (-1, 1)]; glasses(iron(), .018, .96)
    k = cloth("cassock", "#17141a", .35, 200); shoulders(k, .95); lathe([(.056, -.016), (.060, .012), (.055, .014), (.052, -.012)], (0, .012, -.152), k, (8, 0, 0)); box((.030, .006, .020), (0, -.050, -.150), mat("rabat", "#efe8da", .6), (-8, 0, 0), .003); [ball(.0046, (0, -.088 - .016 * i, -.200 - .026 * i), k, (1, .6, 1)) for i in range(5)]; tube([(-.045, -.055, -.185), (-.02, -.10, -.25), (0, -.125, -.285), (.02, -.10, -.25), (.045, -.055, -.185)], .0016, gold()); box((.007, .005, .044), (0, -.130, -.305), gold(), (-8, 0, 0), .0015); box((.028, .005, .007), (0, -.129, -.297), gold(), (-8, 0, 0), .0015)
def therese(t):
    head(skin_("fair"), .93, .88, .85, 0, mood=t, brow="#2a1a14", brow_w=.8, eye="#4f3420", lips="#b0504e", lash=True); h = hair_mat("#2e1c15"); cap_hair(h, .98); [strands(lambda u, s=s: [(s * .072, -.020 + .10 * u, .062), (s * .092, -.012 + .10 * u, .0), (s * .088, .000 + .09 * u, -.08), (s * .108, -.035 + .09 * u, -.17), (s * (.085 + .02 * u), -.085 + .08 * u, -.27)], 17, .0082, h, (1, 1.1, 1.1, 1, .4)) for s in (-1, 1)]
    rb = mat("ribb", "#7c2438", .45, sheen=.4); tube([(.094 * math.sin(a) * .93, .010 - .096 * math.cos(a) * .9, .070 + .036 * math.cos(a)) for a in [-1.9 + .2 * i for i in range(20)]], .0062, rb); [shape([(0, 0), (s * .036, .016), (s * .036, -.016)], .006, rb, (.070, -.052, .098), (80, 0, 40), .004) for s in (-1, 1)]
    shoulders(cloth("dress", "#7d8fa0", .4, 200), .92); l = linen()
    for i in range(26): a = -1.5 + 3.0 * i / 25; ball(.0125, (.082 * math.sin(a), .0 - .078 * math.cos(a), -.186 - .010 * math.cos(a)), l, (1, .45, 1))
    lathe([(.060, -.008), (.080, -.020), (.082, -.024), (.060, -.014)], (0, .006, -.162), l, (10, 0, 0)); tube([(-.040, -.055, -.170), (-.018, -.092, -.215), (0, -.108, -.236), (.018, -.092, -.215), (.040, -.055, -.170)], .0011, gold()); tube([(.0085 * math.cos(a / 8 * math.pi), -.112, -.246 + .0085 * math.sin(a / 8 * math.pi)) for a in range(16)], .0017, gold(), closed=True)

WHO = {"mme-perrot": (mme_perrot, "earth"), "ambroise-marchand": (ambroise, "fire"), "colette-fabre": (colette, "air"), "guillaume": (guillaume, "air"), "mathis-aubert": (mathis, "fire"), "mayor-havel": (havel, "earth"), "odile-vasseur": (odile, "air"), "old-marceau": (marceau, "earth"), "pere-renaud": (renaud, "water"), "therese": (therese, "water")}
RIM = {"fire": "#ff7a40", "earth": "#a6d070", "air": "#ffe49a", "water": "#62b0ff"}
MOODS = (("", 0.0), ("-softer", .5), ("-mended", 1.0))

def main():
    out = os.path.join(TMP, "sitter") if DRAFT else os.path.join(OUT, "sitter"); os.makedirs(out, exist_ok=True)
    for slug in [a for a in sys.argv[1:] if not a.startswith("--")] or WHO:
        fn, el = WHO[slug]
        for suffix, t in (MOODS if "--one" not in sys.argv else MOODS[1:2]):
            reset(288 if DRAFT else 768, 384 if DRAFT else 1024, 24 if DRAFT else 72); before = set(bpy.data.objects); fn(t); group(new_since(before), (0, 0, 0), (7 - 9 * t, 0, -13 + 7 * t))
            camera((0, -1.18, .012), (0, 0, -.052), 19.5); world((.012, .010, .014), 1)
            sheet(2.2, 2.2, image_mat("wp", wallpaper(), rough=.9, repeat=(3.4, 2.3)), (0, .85, 0), (90, 0, 0), nx=1, ny=1); c = bpy.context.scene.camera.data; c.dof.use_dof = True; c.dof.focus_distance = 1.08; c.dof.aperture_fstop = 1.2
            light("AREA", (-.42, -.62, .52), 5.0 + 2.6 * t, srgb("#ffd4a4"), .24, (0, 0, -.04)); light("AREA", (.52, .30, .22), 7.5, srgb(RIM[el]), .28, (0, 0, -.02)); light("AREA", (.55, -.7, -.1), .9 + .9 * t, srgb("#ffb890"), .5, (0, 0, -.05)); light("POINT", (.1, .6, .3), 3.0 + 1.5 * t, srgb("#ff9a58"), .1)
            png = render(os.path.join(TMP, slug + suffix + ".png")); a = np.asarray(Image.open(png).convert("RGB"), float) / 255; a = a ** 2.2 * 1.15; a = (a * (2.51 * a + .03)) / (a * (2.43 * a + .59) + .14)
            Image.fromarray((np.clip(a, 0, 1) ** (1 / 2.2) * 255).astype("uint8")).save(os.path.join(out, slug + suffix + ".webp"), quality=90, method=6); print("wrote", slug + suffix, flush=True)

if __name__ == "__main__": main()
