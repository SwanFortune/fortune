"""The people, facing you across the table: carved, painted, and cracked.

    python folk.py [slug ...] [--draft] [--one]

Every face is wood, cut with a gouge and painted, with glass eyes and one crack in
it. What a reading mends is the crack: it fills with light. Each person is drawn as
pieces the game moves (scenes/Sitter.gd): assets/art/sitter/<slug>/body, and at each
of three moods head and lids (the same face with its eyes shut). The framed portrait
the map shows, assets/art/sitter/<slug>[-softer|-mended], is those pieces cropped."""
import sys, json, bpy
import numpy as np
from lib import *
from mathutils import kdtree
from mathutils import noise as mnoise
DRAFT = "--draft" in sys.argv
EL = {"fire": "#ff7a30", "earth": "#a8e060", "air": "#ffe08a", "water": "#5ac0ff"}


def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def bump(x, z, cx, cz, sx, sz): return np.exp(-((x - cx) / sx) ** 2 - ((z - cz) / sz) ** 2)


class Face:
    """A head as one function of a direction, so that everything put on it, a crack or
    a brow, can ask where the surface is."""
    def __init__(s, w=1.0, long=1.0, jaw=1.0, nose=1.0, nose_w=1.0, cheek=1.0, brow=1.0, mood=0.0, mouth=1.0, age=0.0):
        s.__dict__.update(locals())
        s.eye = (.033 * w, .010); s.mz = -.050 * long

    def at(s, d):
        d = np.asarray(d, float); d = d / np.linalg.norm(d, axis=-1, keepdims=True); x, y, z = d[..., 0], d[..., 1], d[..., 2]
        rx = .080 * s.w * (1 + .10 * (s.jaw - 1) * smooth(.1, -.7, z)) * (1 - .20 * smooth(-.35, -1.0, z)); rz = np.where(z > 0, .100, .108 * s.long); ry = .084
        p = np.stack([x * rx, y * ry, z * rz], -1); X, Z = p[..., 0], p[..., 2]; f = smooth(.05, -.45, y); ax = np.abs(X)
        ex, ez = s.eye; h = np.zeros_like(X)
        h += .0075 * s.brow * np.exp(-((Z - (ez + .021)) / .0085) ** 2) * smooth(.066, .030, ax) * (1 - .35 * np.exp(-(X / .008) ** 2))
        h -= .0150 * np.exp(-((ax - ex) / .0175) ** 2 - ((Z - ez + .001) / .0135) ** 2)
        top, tip = ez + .018, -.026 * s.long; r = np.clip((top - Z) / (top - tip), 0, 1); wn = (.0068 + .0068 * r ** 2) * s.nose_w
        h += (.004 + .026 * s.nose * r ** 1.25) * np.exp(-np.abs(X / wn) ** 2.4) * smooth(tip - .0085, tip + .001, Z) * smooth(top + .012, top - .006, Z)
        h += .006 * s.nose_w * np.exp(-((ax - .0125 * s.nose_w) / .006) ** 2 - ((Z - tip - .002) / .006) ** 2)
        h += .0085 * s.cheek * np.exp(-((ax - .046 * s.w) / .017) ** 2 - ((Z + .022) / .017) ** 2)
        h -= (.0025 + .0045 * s.age) * np.exp(-((ax - .024 - .35 * np.clip(-.018 - Z, 0, 1)) / .0032) ** 2) * smooth(-.012, -.024, Z) * smooth(-.062, -.046, Z)
        curve = s.mouth_at(X); mw = smooth(.030 * s.mouth, .024 * s.mouth, ax)
        h += .0055 * np.exp(-((Z - curve - .0055) / .0050) ** 2) * mw + .0065 * np.exp(-((Z - curve + .0065) / .0055) ** 2) * mw
        h -= .0060 * np.exp(-((Z - curve) / .0019) ** 2) * mw
        h += .0110 * np.exp(-(X / .021) ** 2 - ((Z + .086 * s.long) / .013) ** 2)
        for k in range(3): h -= .0016 * s.age * np.exp(-((Z - .052 - .011 * k - .002 * np.cos(X * 60)) / .0016) ** 2) * smooth(.05, .03, ax)
        p[..., 1] -= h * f; return p

    def mouth_at(s, X): return s.mz + (-.55 + 1.35 * s.mood) * 9.0 * (np.minimum(np.abs(X), .03) ** 2) - .0008
    def on(s, x, z, out=0.0):
        """The point of the face in front of (x, z)."""
        g = np.linspace(-1, 1, 3); d = np.array([x / .08, -1.0, z / .1])
        for _ in range(14): p = s.at(d); d[0] += (x - p[0]) / .08; d[2] += (z - p[2]) / .1
        q = s.at(d); return (float(q[0]), float(q[1]) - out, float(q[2]))


def painted(name, wood_c, rough=.42):
    """Paint on carved wood: the colour comes from the mesh, worn to the wood on the
    ridges and dark in the cuts."""
    m = mat(name, wood_c, rough, bump=.35, vary=.25, scale=26, stretch=(3, 3, .5), coat=.18); nt = m.node_tree; b = nt.nodes["Principled BSDF"]; n = nt.nodes
    base = b.inputs["Base Color"].links[0].from_socket; at = n.new("ShaderNodeVertexColor"); at.layer_name = "paint"; geo = n.new("ShaderNodeNewGeometry")
    nz = n.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 70; nz.inputs["Detail"].default_value = 6
    r = n.new("ShaderNodeValToRGB"); r.color_ramp.elements[0].position = .60; r.color_ramp.elements[1].position = .67; nt.links.new(nz.outputs[0], r.inputs[0])
    pt = n.new("ShaderNodeValToRGB"); pt.color_ramp.elements[0].position = .42; pt.color_ramp.elements[1].position = .56; nt.links.new(geo.outputs["Pointiness"], pt.inputs[0]); pt.color_ramp.elements[0].color = (.16, .10, .08, 1); pt.color_ramp.elements[1].color = (1.12, 1.08, 1.0, 1)
    mx = n.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.inputs[0].default_value = .30; nt.links.new(at.outputs[0], mx.inputs[6]); nt.links.new(base, mx.inputs[7])
    mw = n.new("ShaderNodeMix"); mw.data_type = "RGBA"; k = n.new("ShaderNodeMath"); k.operation = "MULTIPLY"; k.inputs[1].default_value = .55; nt.links.new(r.outputs[0], k.inputs[0]); nt.links.new(k.outputs[0], mw.inputs[0]); nt.links.new(mx.outputs[2], mw.inputs[6]); nt.links.new(base, mw.inputs[7])
    ml = n.new("ShaderNodeMix"); ml.data_type = "RGBA"; ml.blend_type = "MULTIPLY"; ml.inputs[0].default_value = 1; nt.links.new(mw.outputs[2], ml.inputs[6]); nt.links.new(pt.outputs[0], ml.inputs[7]); nt.links.new(ml.outputs[2], b.inputs["Base Color"]); return m


def gouge(vs, ns, size, amount, seed=0, keep=None):
    """Flats left by a gouge: every vertex goes most of the way to its patch's plane."""
    rng = np.random.default_rng(seed); order = rng.permutation(len(vs)); seeds = []; kd = None
    cell = {}; g = size
    for i in order:
        c = tuple((vs[i] // g).astype(int)); near = [cell.get((c[0] + a, c[1] + b, c[2] + e)) for a in (-1, 0, 1) for b in (-1, 0, 1) for e in (-1, 0, 1)]
        if all(j is None or np.linalg.norm(vs[i] - vs[j]) > g for j in near) and cell.get(c) is None: cell[c] = i; seeds.append(i)
    kd = kdtree.KDTree(len(seeds)); [kd.insert(vs[i], k) for k, i in enumerate(seeds)]; kd.balance()
    who = np.array([kd.find(v)[1] for v in vs]); cnt = np.bincount(who, minlength=len(seeds))[:, None]
    C = np.stack([np.bincount(who, vs[:, a], len(seeds)) for a in range(3)], 1) / cnt; N = np.stack([np.bincount(who, ns[:, a], len(seeds)) for a in range(3)], 1); N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
    off = ((vs - C[who]) * N[who]).sum(1, keepdims=True); a = amount if keep is None else amount * keep[:, None]
    return vs - off * N[who] * a


def carve(face, skin, blush="#94483a", lips="#8a3a30", seed=1):
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=6 if DRAFT else 7, radius=1); d = np.array([v.co for v in bm.verts]); p = face.at(d)
    for v, q in zip(bm.verts, p): v.co = q
    bm.normal_update(); ns = np.array([v.normal for v in bm.verts]); X, Z = p[:, 0], p[:, 2]; ax = np.abs(X); fr = smooth(.0, -.03, p[:, 1])
    fine = np.maximum(np.exp(-((ax - face.eye[0]) / .020) ** 2 - ((Z - face.eye[1]) / .014) ** 2), np.exp(-(X / .032) ** 2 - ((Z - face.mz) / .011) ** 2)) * fr
    q = gouge(p, ns, .0135, 1.0, seed, 1 - .80 * fine)
    for v, k in zip(bm.verts, q): v.co = k
    c = np.tile(np.array(srgb(skin)), (len(p), 1)); mixc = lambda c, col, k: c + (np.array(srgb(col)) - c) * np.clip(k, 0, 1)[:, None]
    c = mixc(c, blush, .62 * bump(ax, Z, .047 * face.w, -.020, .019, .016) * fr); c = mixc(c, blush, .5 * bump(X, Z, 0, -.022, .012, .012) * fr * (p[:, 1] < -.09))
    curve = face.mouth_at(X); mw = smooth(.029 * face.mouth, .022 * face.mouth, ax) * fr
    c = mixc(c, lips, .85 * np.exp(-((Z - curve) / .0085) ** 4) * mw); c = mixc(c, "#1a0c0a", .9 * np.exp(-((Z - curve) / .0017) ** 2) * mw)
    c = mixc(c, "#3a1f1a", .55 * bump(ax, Z, face.eye[0], face.eye[1], .019, .014) * fr)
    me = bpy.data.meshes.new("face"); bm.to_mesh(me); bm.free(); at = me.color_attributes.new("paint", "FLOAT_COLOR", "POINT")
    at.data.foreach_set("color", np.concatenate([c, np.ones((len(c), 1))], 1).ravel()); return link(me, "face", painted("paint" + skin, skin), True)


def eyes(face, iris, open_, skin, look=(0, 0)):
    """Glass eyes, and carved lids that come down over them."""
    w = mat("eyewhite", "#c8b48c", .08, coat=1); lid = painted("lid" + skin, skin)
    for s in (-1, 1):
        ex, ez = face.eye; y = face.on(s * ex, ez)[1] + .0085; R = .0168; at = Vector((s * ex, y, ez))
        ball(R, at, w); g = Vector((look[0], -1, look[1])).normalized()
        for r, col, o in ((.0112, iris, .0002), (.0066, "#050304", .0010)):
            m = mat("iris" + col, col, .05, coat=1); th = math.asin(r / R); lathe([(0, R + o)] + [((R + o) * math.sin(th * k / 6), (R + o) * math.cos(th * k / 6)) for k in range(1, 7)], at, m, (90 + math.degrees(g.z) * 1.0, 0, math.degrees(g.x)), sub=0)
        ball(.0019, at + Vector((-.0042, -R - .0002, .0048)), mat("glint", "#fff", .1, emit="#fff4dc", power=5), seg=12)
        for up, edge in ((1, -8 + 62 * open_), (-1, -14 - 24 * open_)):   # where each lid's rim stands, in degrees above the middle
            bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=48, v_segments=32, radius=R + .0024); bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z * up < -.0004], context="VERTS")
            me = bpy.data.meshes.new("lid"); bm.to_mesh(me); bm.free(); c_ = me.color_attributes.new("paint", "FLOAT_COLOR", "POINT"); c_.data.foreach_set("color", [*(np.array(srgb(skin)) * (.60 if up > 0 else .70)), 1] * len(me.vertices))
            o = link(me, "lid", lid, True, at); o.rotation_euler = (math.radians(-edge), math.radians(s * (6 if up > 0 else -4)), 0)
            so = o.modifiers.new("t", "SOLIDIFY"); so.thickness = .0012; so.offset = -1


def crack(face, pts, lit, el, seed=3):
    """The break in them, from `pts`, jagged; `lit` of it is mended."""
    r = random.Random(seed); P = []
    for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
        for k in range(5): t = k / 5; P.append((x0 + (x1 - x0) * t + r.uniform(-.0022, .0022), z0 + (z1 - z0) * t + r.uniform(-.0018, .0018)))
    P.append(pts[-1]); Q = [face.on(x, z, -.0006) for x, z in P]; n = len(Q); w = [.45 + 1.0 * math.sin(math.pi * (i + .5) / n) for i in range(n)]
    tube(Q, .0021, mat("void", "#080404", 1), taper=w, poly=True)
    for i in (n // 3, n // 2 + 1): b = face.on(P[i][0] + r.choice((-1, 1)) * .011, P[i][1] + r.uniform(-.009, .004), -.0006); tube([Q[i], b], .0011, mat("void", "#080404", 1), taper=[1, .2], poly=True)
    k = int(round(n * lit))
    if k > 1: tube([face.on(x, z, .0010) for x, z in P[:k]], .0019, mat("mend" + el, EL[el], .3, emit=EL[el], power=9), taper=w[:k], poly=True)


def clump(pts, r, m, taper=(.7, 1.15, .9, .1)):
    """A lock of hair, cut out of the wood in one piece."""
    o = tube(pts, r, m, taper=list(taper)); return o


def hair_c(c): return mat("cut" + c, c, .5, bump=.8, vary=.45, scale=30, stretch=(3, 3, .4), coat=.12)
def wool(n, c, sc=150): return mat("wool" + n, c, .95, sheen=.5, bump=.9, vary=.35, scale=sc)


def brows(face, c, mood, thick=1.0, bushy=0):
    m = hair_c(c)
    for s in (-1, 1):
        P = []
        for i in range(7): t = i / 6; x = s * (.012 + .044 * t * face.w); z = face.eye[1] + .0235 + .007 * math.sin(t * 2.6) - .004 * t + (.0085 * (1 - t) * (1 - mood) - .0025 * (1 - mood)); P.append(face.on(x, z, .0015))
        tube(P, .0044 * thick, m, taper=[.7, 1.15, 1.25, 1.1, .9, .6, .2])
        for k in range(bushy): t = (k + .5) / bushy; p = P[min(6, int(t * 6.9))]; tube([p, (p[0] + s * .005, p[1] - .007, p[2] + .005), (p[0] + s * .013, p[1] - .006, p[2] + .002)], .0022 * thick, m, taper=[1, .8, .1])


def bust(m, w=1.0, drop=.0, folds=.006, seed=0, neck=.040, top=-.108):
    """Shoulders under heavy cloth, in folds, down to below the table's edge."""
    nz, na = 90, 200; vs = []; fs = []
    for j in range(nz + 1):
        t = j / nz; z = top - .36 * t
        for i in range(na):
            a = 2 * math.pi * i / na; ca, sa = math.cos(a), math.sin(a); u = min(1, t / .30); sh = u ** .55 if u < 1 else 1
            rx = neck + (.158 * w - neck) * sh + .030 * w * max(0, t - .3); ry = neck + (.092 - neck) * u ** .8 + .020 * t
            f = folds * smooth(.10, .5, t) * (mnoise.noise(Vector((ca * 5 + seed, sa * 5, z * 3.5))) * 1.8 + .6 * math.sin(a * 17 + 5 * mnoise.noise(Vector((ca * 2, sa * 2, z * 7 + seed)))))
            zz = z - (.030 + drop) * w * smooth(0, 1, abs(ca)) * smooth(0, .3, t) * (1 - .4 * t); vs.append(((rx + f) * ca, (ry + f) * sa + .012, zz))
    for j in range(nz):
        for i in range(na): k = (i + 1) % na; fs.append((j * na + i, (j + 1) * na + i, (j + 1) * na + k, j * na + k))
    me = bpy.data.meshes.new("bust"); me.from_pydata(vs, [], fs); return link(me, "bust", m)


def front(x, z, w=1.0, lift=.003):
    """A point on the front of the bust."""
    t = max(0, min(1, (-.108 - z) / .36)); u = min(1, t / .30); rx = .040 + (.158 * w - .040) * u ** .55; ry = .040 + .052 * u ** .8 + .020 * t; k = max(0, 1 - (x / rx) ** 2); return (x, .012 - ry * math.sqrt(k) - lift - .006, z)


def drape(m, half, top, w, wave=.005):
    """An apron: cloth that lies on the bust from `top` down, wider as it goes."""
    vs = []; fs = []; nx, nz = 60, 40
    for j in range(nz + 1):
        z = top - (.46 + top) * j / nz
        for i in range(nx + 1):
            x = half * (1 + .25 * j / nz) * (2 * i / nx - 1); q = front(x, z, w, .022); vs.append((x, q[1] - wave * math.sin(x * 95 + 2 * math.sin(z * 25)) * (j / nz) ** .7 - .003 * mnoise.noise(Vector((x * 30, 0, z * 30))), z + .006 * (x / half) ** 2))
    for j in range(nz):
        for i in range(nx): a = j * (nx + 1) + i; fs.append((a, a + nx + 1, a + nx + 2, a + 1))
    me = bpy.data.meshes.new("drape"); me.from_pydata(vs, [], fs); o = link(me, "drape", m); so = o.modifiers.new("t", "SOLIDIFY"); so.thickness = .005; so.offset = 1; bv = o.modifiers.new("b", "BEVEL"); bv.width = .0015; bv.segments = 2; return o


def neck(skin): lathe([(.040, -.13), (.036, -.09), (.038, -.04)], (0, .008, 0), painted("neck" + skin, skin), n=48)
def dye(o, c):
    a = o.data.color_attributes.new("paint", "FLOAT_COLOR", "POINT"); a.data.foreach_set("color", [*srgb(c), 1] * len(o.data.vertices)); return o
def growth(x, w, n, seed, spread=.020):
    """What has taken root on them, on the shoulder at `x`: moss, and small lit caps."""
    u = max(0, (abs(x) - .040) / (.158 * w - .040)) ** (1 / .55); t = .30 * u; at = (x, .004, -.106 - .36 * t - .030 * w * float(smooth(0, .3, t)) * (1 - .4 * t))
    r = random.Random(seed); g = mat("mossy", "#3c4a22", .95, sheen=.6, bump=1.0, vary=.6, scale=220)
    for _ in range(n * 5): ball(r.uniform(.003, .008), (at[0] + r.gauss(0, spread), at[1] + r.gauss(0, spread * .5), at[2] - abs(r.gauss(0, .004))), g, (1, 1, .7), seg=12)
    for _ in range(n): toadstool((at[0] + r.gauss(0, spread * .7), at[1] - .004 + r.gauss(0, spread * .4), at[2]), r.uniform(.012, .026), r.uniform(.005, .010), (r.uniform(-.004, .004), 0))


# Each: face(mood) -> Face; head(face, mood); body(). Head and body are drawn apart.
def perrot():
    sk = "#c39a78"; F = lambda t: Face(1.08, .96, 1.05, .85, 1.25, 1.35, .8, t, 1.0, .55)
    def head(f, t):
        carve(f, sk, seed=11); brows(f, "#8a7a68", t, .9); red_ = wool("kerch", "#6e2a24", 90)
        lathe([(.0, .118), (.045, .114), (.080, .085), (.095, .040), (.097, -.010), (.090, -.060), (.070, -.098), (.060, -.100), (.082, -.058), (.0885, -.010), (.086, .035), (.082, .055)], (0, .024, .0), red_, (14, 0, 0), scale=(1.0, .98, 1))
        for i in range(26): a = -1.35 + 2.7 * i / 25; ball(.0050, (.0905 * 1.0 * math.sin(a), .010 - .083 * math.cos(a) * 1.02, .052 + .012 * math.cos(a)), mat("lace", "#d8c8a4", .8), (1, .7, 1), seg=14)
        for s in (-1, 1):
            for k in range(3): clump([(s * .001, -.076 - .002 * k, .072 - .009 * k), (s * .034, -.079, .060 - .008 * k), (s * .064, -.062, .034 - .006 * k), (s * .080, -.036, .008 - .004 * k)], .0068, hair_c("#7a6c5e"), (.8, 1.1, 1, .5))
        crack(f, [(.050, .046), (.040, .018), (.054, -.008), (.043, -.040)], t, "earth")
    def body():
        neck(sk); bust(wool("blouse", "#3e5262"), 1.08, seed=1); k = wool("kerch", "#6e2a24", 90)
        ball(.017, (0, -.066, -.122), k, (1.1, .8, .9)); [shape([(0, 0), (s * .050, -.022), (s * .040, -.085), (s * .012, -.05)], .010, k, (0, -.076, -.126), (72, 0, 0), .006) for s in (-1, 1)]
        ap = wool("apron", "#b8a888", 200); drape(ap, .086, -.215, 1.08)
        for i, x in enumerate((-.052, -.034, -.016)): q = front(x, -.232, 1.08, .010); box((.008, .007, .036), q, wood(), (-10, 0, -8 + 8 * i), .003)   # clothes pegs
        growth(.095, 1.08, 5, 2)
    return F, head, body, "earth", "#4a6a4e", sk

def ambroise():
    sk = "#b8806a"; F = lambda t: Face(1.22, 1.0, 1.35, 1.15, 1.45, 1.2, 1.35, t, 1.15, .5)
    def head(f, t):
        carve(f, sk, seed=12); brows(f, "#1d1310", t, 1.7, 5); h = hair_c("#1d1310")
        for s in (-1, 1):
            clump([f.on(s * .002, -.036, .004), f.on(s * .022, -.040, .010), (s * .050, -.090, -.046), (s * .070, -.085, -.026)], .0105, h, (.8, 1.2, .9, .15)); clump([f.on(s * .002, -.040, .006), f.on(s * .018, -.046, .010), (s * .040, -.088, -.060)], .0085, h, (.8, 1.1, .2))
            ball(.022, (s * .098, .012, .000), painted("ear", sk), (.45, .8, 1.15)); [dye(bpy.context.object, sk) if False else None]
            for k in range(4): clump([(s * .094, .0 + .014 * k, .036 - .004 * k), (s * .098, .004 + .014 * k, .010), (s * .092, .006 + .012 * k, -.022)], .0085, h, (.6, 1, .3))
        crack(f, [(-.020, .082), (-.030, .052), (-.016, .034), (-.034, .006)], t, "fire", 5)
    def body():
        neck(sk); bust(wool("shirtA", "#8a8070"), 1.32, seed=2, neck=.052); k = wool("kerA", "#64201c", 90); lathe([(.050, -.012), (.070, 0), (.052, .014)], (0, .004, -.116), k, (8, 0, 0)); ball(.014, (0, -.070, -.130), k)
        [shape([(0, 0), (s * .044, -.010), (s * .036, -.050)], .009, k, (0, -.078, -.132), (74, 0, 0), .005) for s in (-1, 1)]
        ap = mat("leather", "#4a2a1c", .45, bump=.5, vary=.4, scale=40, coat=.2); drape(ap, .110, -.215, 1.32, .003); [tube([front(s * .100, -.215, 1.32, .006), front(s * .098, -.17, 1.32, .006), (s * .085, .0, -.128)], .009, ap) for s in (-1, 1)]
        for i in range(5): q = front(-.05 + .025 * i, -.232, 1.32, .014); tube([q, (q[0], q[1] - .003, q[2] - .02)], .0035, iron())
        growth(-.125, 1.32, 4, 5)
    return F, head, body, "fire", "#5a3a1c", sk

def renaud():
    sk = "#d2bc9e"; F = lambda t: Face(.92, 1.12, .85, 1.35, .95, .8, 1.1, t, .9, .7)
    def head(f, t):
        carve(f, sk, blush="#a05a4a", seed=13); brows(f, "#6e655c", t, 1.0, 3); h = hair_c("#6e655c")
        for s in (-1, 1):
            for k in range(6): clump([(s * (.030 + .008 * k), .0 + .012 * k, .098 - .008 * k), (s * (.070 + .002 * k), -.018 + .016 * k, .070 - .006 * k), (s * .079, -.022 + .018 * k, .030 - .004 * k), (s * .077, -.014 + .018 * k, -.006)], .0095, h, (.5, 1.1, 1, .25))
            ex, ez = f.eye; y = f.on(s * ex, ez)[1] - .012; tube([(s * ex + .0195 * math.cos(a), y - .001, ez - .002 + .0180 * math.sin(a)) for a in [i * math.pi / 16 for i in range(32)]], .0013, iron(), closed=True); tube([(s * (ex + .0195), y, ez), (s * .078, -.02, ez + .004), (s * .080, .02, ez)], .0012, iron())
        ex, ez = f.eye; y = f.on(ex, ez)[1] - .013; tube([(-ex + .019, y, ez + .002), (0, y - .012, ez + .007), (ex - .019, y, ez + .002)], .0013, iron())
        crack(f, [(-.046, .040), (-.050, .010), (-.040, -.016), (-.046, -.050)], t, "water", 7)
    def body():
        neck(sk); k = wool("cassock", "#1b1820", 200); bust(k, .98, seed=3); lathe([(.046, -.026), (.050, .016), (.043, .018), (.040, -.02)], (0, .008, -.112), k, (6, 0, 0)); box((.030, .008, .022), (0, -.046, -.108), mat("band", "#d8ccb0", .7), (-6, 0, 0), .003)
        [ball(.0065, front(0, -.150 - .026 * i, .98, .004), k, (1, .6, 1), seg=20) for i in range(8)]; pts = [front(s * x, z, .98, .006) for s, x, z in ((-1, .052, -.140), (-1, .036, -.200), (-1, .014, -.246), (1, .014, -.246), (1, .036, -.200), (1, .052, -.140))]; tube(pts, .0019, brass()); q = front(0, -.262, .98, .010); box((.010, .007, .058), (q[0], q[1], q[2] - .020), wood(), (-8, 0, 0), .002); box((.036, .007, .010), (q[0], q[1] - .001, q[2] - .010), wood(), (-8, 0, 0), .002)
        growth(.090, .98, 4, 8)
    return F, head, body, "water", "#4a6a80", sk

def locks(c, w=1.0, part=0.0, low=.0, n=9, r=.0095, back=True, fall=None):
    """Hair combed from a parting down both sides of the head, a lock at a time."""
    h = hair_c(c)
    if back: o = ball(.096, (0, .016, .012), h, (.93 * w, .92, 1.03)); b = ball(.098, (0, -.062, -.030), None, (.80 * w, .80, 1.02)); m = o.modifiers.new("cut", "BOOLEAN"); m.object = b; m.operation = "DIFFERENCE"; m.solver = "EXACT"; b.hide_render = True
    for s in (-1, 1):
        for k in range(n):
            u = k / (n - 1); y = -.052 + .080 * u; P = [(part + s * .003, y + .004, .104 + .006 * math.sin(u * 3)), (part * .5 + s * .042 * w, y - .022 * (1 - u), .094 - .010 * (1 - u)), (s * .078 * w, y - .010 * (1 - u), .050), (s * .089 * w, y + .004, .006), (s * .086 * w, y + .008, -.030 - low)]
            if fall: P += [(s * (.092 + .012 * math.sin(k)) * w, y - .004, -.075 - fall * .4), (s * (.080 + .010 * math.cos(k * 2)) * w, y - .020, -.095 - fall)]
            clump(P, r, h, (.5, 1.1, 1.1, 1, .8, .8, .15) if fall else (.5, 1.1, 1.1, 1, .25))

def guillaume():
    sk = "#d0aa8a"; F = lambda t: Face(1.0, 1.02, .95, 1.0, 1.05, 1.0, .85, t, .95, 0)
    def head(f, t):
        carve(f, sk, blush="#a8543a", seed=14); brows(f, "#8a4420", t, 1.05, 3); locks("#8a4420", 1.0, .01, -.010); r = random.Random(3); fr = mat("freck", "#8a5230", .6)
        for _ in range(26): x = r.uniform(-.052, .052); z = r.uniform(-.026, .000); ball(r.uniform(.0009, .0017), f.on(x, z, -.0003), fr, seg=8) if abs(x) > .012 else None
        n = wool("navy", "#222c46", 200); lathe([(0, .152), (.078, .150), (.099, .132), (.096, .104), (.0965, .066), (.092, .064)], (0, .010, .004), n, (-7, 0, 0)); lathe([(.0985, .070), (.0995, .076), (.0995, .092), (.0985, .098)], (0, .010, .004), wool("redb", "#6e2420"), (-7, 0, 0), sub=0)
        v = mat("visor", "#0e0b0a", .15, coat=1); A = [-1.0 + .1 * i for i in range(21)]; shape([(.092 * math.sin(a), -.092 * math.cos(a) + .010) for a in A] + [(.092 * math.sin(a), -.128 * math.cos(a) + .010) for a in A[::-1]], .005, v, (0, 0, .076), (14, 0, 0), .002); ball(.014, (0, -.094, .100), brass(), (1, .4, 1.1)); crack(f, [(.022, .036), (.012, .006), (.024, -.016), (.018, -.060)], t, "air", 9)
    def body():
        neck(sk); n = wool("navy", "#222c46", 200); bust(n, 1.05, seed=4); lathe([(.050, -.030), (.054, .012), (.046, .016), (.044, -.02)], (0, .006, -.112), n, (6, 0, 0)); [ball(.0075, front(s * .034, -.180 - .040 * i, 1.05, .004), brass(), (1, .6, 1), seg=24) for s in (-1, 1) for i in range(4)]
        st = mat("strapG", "#5a3218", .5, bump=.4); P = [front(x, z, 1.05, .010) for x, z in ((-.095, -.165), (-.060, -.215), (-.018, -.280), (.030, -.350), (.070, -.420))]; [tube([(x + d * .7, y, z + d) for x, y, z in P], .0042, st) for d in (-.010, -.004, .002, .008)]; letter_ = front(.062, -.236, 1.05, .010); box((.052, .004, .036), letter_, paper(), (-10, 6, 6), .001); ball(.006, (letter_[0], letter_[1] - .004, letter_[2] - .004), red(), (1, .4, 1)); growth(-.092, 1.05, 4, 11)
    return F, head, body, "air", "#4c6a42", sk

def therese():
    sk = "#d8b296"; F = lambda t: Face(.94, .98, .78, .78, .85, 1.05, .55, t, .85, 0)
    def head(f, t):
        carve(f, sk, blush="#b0504a", lips="#8e2c30", seed=15); brows(f, "#1e130f", t, .75); locks("#261813", .97, 0, .0, 10, .0088, True, .085); h = wool("ribbon", "#6c1f34", 300)
        tube([(.0945 * math.sin(a), .006 - .094 * math.cos(a), .080 + .018 * math.cos(a)) for a in [-1.7 + .17 * i for i in range(21)]], .0052, h); r = random.Random(6)
        for i in range(7): a = -.9 + .3 * i; q = (.0945 * math.sin(a), .002 - .097 * math.cos(a), .086 + .018 * math.cos(a)); [ball(.0068, (q[0] + .0075 * math.cos(k * 1.257), q[1] - .003, q[2] + .0075 * math.sin(k * 1.257)), mat("petal%d" % (i % 2), "#d8ccb8" if i % 2 else "#8a94b8", .7, sss=.2), (1, .4, 1), seg=14) for k in range(5)]; ball(.0045, (q[0], q[1] - .006, q[2]), mat("heart", "#b8862e", .7), seg=12)
        crack(f, [(-.030, -.006), (-.036, -.024), (-.028, -.040), (-.036, -.064)], t, "water", 11)
    def body():
        neck(sk); bust(wool("dressT", "#566478", 220), .92, seed=5, neck=.036); l = mat("lace", "#d8c8a4", .85, bump=.6, scale=200)
        for j, (R, z, n) in enumerate(((.075, -.140, 24), (.056, -.124, 20))):
            for i in range(n): a = -1.9 + 3.8 * i / (n - 1); q = front(R * math.sin(a), z - .020 * math.cos(a), .92, .004); ball(.0125, q, l, (1, .5, 1.1), seg=18)
        k = mat("ringchain", "#c89a3a", .25, metal=1); tube([front(x, z, .92, .012) for x, z in ((-.040, -.140), (-.026, -.190), (0, -.226), (.026, -.190), (.040, -.140))], .0014, k); q = front(0, -.236, .92, .014); tube([(q[0] + .011 * math.cos(a), q[1], q[2] + .011 * math.sin(a)) for a in [i * math.pi / 12 for i in range(24)]], .0026, k, closed=True); growth(-.082, .92, 4, 14)
    return F, head, body, "water", "#5a3a22", sk

def marceau():
    sk = "#ab8464"; F = lambda t: Face(1.04, 1.02, 1.05, 1.5, 1.35, 1.1, 1.5, t, .9, 1.0)
    def head(f, t):
        carve(f, sk, seed=16); brows(f, "#c4baa8", t, 1.6, 6); h = hair_c("#c4baa8"); r = random.Random(8)
        for i in range(30):
            a = -1.5 + 3.0 * i / 29; x0 = .074 * math.sin(a) * f.w; q = abs(a) / 1.5; z0 = -.066 + .052 * q ** 2; y0 = -.074 * math.cos(a) - .004; clump([(x0, y0 + .006, z0), (x0 * 1.08, y0 - .012, z0 - .030), (x0 * .92 + r.uniform(-.006, .006), y0 - .012, z0 - .066 + .020 * q), (x0 * .72 + r.uniform(-.008, .008), y0 - .002, z0 - .104 + .040 * q)], .0092, h, (.6, 1.1, .9, .15))
        for s in (-1, 1): clump([f.on(s * .002, -.038, .004), f.on(s * .024, -.044, .010), (s * .046, -.086, -.066), (s * .054, -.082, -.090)], .0105, h, (.7, 1.2, .9, .15)); [clump([(s * .086, -.012 + .016 * k, .050), (s * .098, -.008 + .016 * k, .010), (s * .094, -.006 + .016 * k, -.040)], .0098, h, (.6, 1.1, .3)) for k in range(4)]
        fe = wool("feltM", "#38302a", 60); lathe([(0, .160), (.050, .166), (.080, .148), (.096, .092), (.100, .070), (.150, .052), (.176, .062), (.174, .050), (.100, .054)], (0, .010, .004), fe, (-6, 5, 0)); lathe([(.1005, .072), (.103, .080), (.100, .094)], (0, .010, .004), mat("band2", "#141010", .7), (-6, 5, 0), sub=0); fiddlehead((.070, -.066, .078), .060, .012, 1); toadstool((.050, -.086, .078), .024, .009, (.002, 0)); toadstool((.060, -.080, .078), .015, .006, (-.002, 0))
        crack(f, [(-.052, .006), (-.044, -.014), (-.056, -.030), (-.050, -.052)], t, "earth", 13)
    def body():
        neck(sk); bust(wool("coatM", "#3e362c", 60), 1.12, seed=6); k = wool("scarfM", "#525a34", 260); [lathe([(.052 + .004 * i, -.016), (.078, 0), (.052, .016)], (0, .004, -.118 - .022 * i), k, (10, 0, 7 * i)) for i in range(2)]; drape(k, .024, -.150, 1.12, .002).location = (.050, -.012, 0); [ball(.009, front(-.012, -.205 - .055 * i, 1.12, .004), wood(), (1, .5, 1), seg=20) for i in range(4)]; growth(-.104, 1.12, 7, 17, .026); growth(.108, 1.12, 3, 18)
    return F, head, body, "earth", "#5a6a6e", sk

def mathis():
    sk = "#a87a5a"; F = lambda t: Face(.95, 1.0, .82, .95, 1.0, .85, .75, t, .92, 0)
    def head(f, t):
        carve(f, sk, seed=17); brows(f, "#140e0c", t, .95, 2); h = hair_c("#140e0c"); locks("#140e0c", .97, .0, -.02, 8); r = random.Random(4)
        for i in range(42): a = r.uniform(-1.9, 1.9); b = r.uniform(.2, 1); clump([(.040 * math.sin(a), .010 - .03 * math.cos(a), .100), (.076 * math.sin(a), .004 - .070 * math.cos(a), .108 + .012 * b), (.096 * math.sin(a) + r.uniform(-.014, .014), .0 - .094 * math.cos(a), .070 + r.uniform(-.004, .040))], .0088, h, (.8, 1.1, .1))
        w = mat("wireM", "#b86a34", .3, metal=1); tube([(.092 * math.sin(a), .006 - .097 * math.cos(a), .056 + .010 * math.cos(a)) for a in [-1.6 + .16 * i for i in range(21)]], .0050, mat("strapM", "#3a2418", .6, bump=.3))
        for s in (-1, 1): q = (s * .030, -.092, .070); lathe([(.021, 0), (.025, .003), (.023, .020), (.019, .021)], q, brass(), (84, 0, 0)); lathe([(0, .014), (.020, .014)], q, mat("lensM", "#20342e", .04, coat=1), (84, 0, 0), sub=0)
        crack(f, [(.040, .034), (.046, .006), (.036, -.014), (.048, -.036), (.036, -.056)], t, "fire", 15)
    def body():
        neck(sk); b_ = wool("bleuM", "#2a4660", 220); bust(b_, 1.0, seed=7); [shape([(0, 0), (s * .052, -.006), (s * .034, -.062)], .009, b_, (0, -.066, -.122), (74, 0, 0), .005) for s in (-1, 1)]; w = mat("wireM", "#b86a34", .3, metal=1)
        for i in range(7): tube([(-.082 + (.040 + .001 * i) * math.cos(a), -.075 - .012 * math.sin(a) - .003 * i, -.176 + .044 * math.sin(a) - .003 * i) for a in [k * math.pi / 14 for k in range(28)]], .0034, w, closed=True)
        q = front(.058, -.250, 1.0, .008); box((.062, .008, .058), q, b_, (-8, 0, 0), .003); [tube([(q[0] - .016 + .014 * i, q[1] - .006, q[2] + .010), (q[0] - .016 + .014 * i, q[1] - .006, q[2] + .052 + .008 * (i % 2))], .0042, (red(), wood(), iron())[i]) for i in range(3)]; growth(.088, 1.0, 5, 21)
    return F, head, body, "fire", "#4a2a16", sk

def colette():
    sk = "#d6b89c"; F = lambda t: Face(.95, 1.02, .82, .82, .82, .95, .6, t, .85, .15)
    def head(f, t):
        carve(f, sk, blush="#b05a50", lips="#8a3a3a", seed=18); brows(f, "#3a2216", t, .75); locks("#4a2c1a", .97, .0, -.024, 10, .0088); h = hair_c("#4a2c1a"); ball(.044, (0, .020, .124), h, (1.05, 1, .85)); [tube([((.040 - .009 * k) * math.cos(a), .012 + (.036 - .009 * k) * math.sin(a), .126 + .010 * k) for a in [i * math.pi / 12 for i in range(24)]], .0088, h, closed=True) for k in range(3)]; tube([(-.070, -.012, .150), (.066, .012, .112)], .0026, wood()); ball(.006, (-.070, -.012, .150), mat("pinhead", "#7a2a34", .2, coat=1))
        ex, ez = f.eye; y = f.on(ex, ez)[1] - .012; g = mat("rimC", "#b8892e", .25, metal=1); [tube([(s * ex + .0215 * math.cos(a), y - .001, ez - .001 + .0205 * math.sin(a)) for a in [i * math.pi / 16 for i in range(32)]], .0015, g, closed=True) for s in (-1, 1)]; tube([(-ex + .021, y, ez + .003), (0, y - .011, ez + .007), (ex - .021, y, ez + .003)], .0014, g)
        crack(f, [(.004, .078), (.014, .056), (.002, .040), (.010, .022)], t, "air", 17)
    def body():
        neck(sk); c = wool("cardC", "#3e5040", 300); bust(c, .94, seed=8, neck=.036); l = mat("colC", "#d2c6a8", .85, bump=.4, scale=200); [shape([(0, 0), (s * .030, .012), (s * .060, -.010), (s * .042, -.052), (s * .010, -.034)], .008, l, (0, -.062, -.124), (72, 0, 0), .005) for s in (-1, 1)]; q = (0, -.076, -.130); ball(.013, q, mat("cameo", "#6a2c3c", .2, coat=1), (1, .5, 1.25)); [ball(.0075, front(.0, -.196 - .042 * i, .94, .004), wood(), (1, .5, 1), seg=20) for i in range(5)]
        q = front(.052, -.216, .94, .010); [tube([(q[0] + .008 * i, q[1] - .002, q[2] - .02), (q[0] + .008 * i + .003, q[1] - .004, q[2] + .034)], .0036, (mat("chalk", "#d8d4c8", .95), mat("pencilC", "#a07a2a", .5))[i]) for i in range(2)]; growth(-.084, .94, 4, 24)
    return F, head, body, "air", "#3f5a68", sk

def odile():
    sk = "#c8a88c"; F = lambda t: Face(1.0, 1.05, .9, 1.2, .95, .95, .95, t, .9, .8)
    def head(f, t):
        carve(f, sk, seed=19); brows(f, "#8f877a", t, .85); locks("#8f877a", 1.0, .012, -.006, 11, .0092); h = hair_c("#8f877a"); [ball(.030, (s * .092, .020, .010), h, (.7, 1, 1)) for s in (-1, 1)]; [tube([(s * .108, .020 + (.022 - .008 * k) * math.cos(a), .010 + (.022 - .008 * k) * math.sin(a)) for a in [i * math.pi / 10 for i in range(20)]], .0072, h, closed=True) for s in (-1, 1) for k in range(2)]
        st = mat("strapO", "#3e2416", .55, bump=.3); tube([(.0955 * math.sin(a), .008 - .098 * math.cos(a), .058 + .008 * math.cos(a)) for a in [-1.8 + .18 * i for i in range(21)]], .0046, st); q = (.036, -.092, .066); lathe([(.016, 0), (.020, .002), (.017, .026), (.022, .030), (.020, .034), (.014, .028)], q, brass(), (78, 0, 0)); lathe([(0, .026), (.016, .028)], q, mat("lensO", "#2a3a44", .03, coat=1), (78, 0, 0), sub=0)
        crack(f, [(-.040, .066), (-.032, .040), (-.046, .018), (-.040, -.012), (-.050, -.034)], t, "air", 19)
    def body():
        neck(sk); bust(wool("shirtO", "#8f8470", 200), .98, seed=9); w = wool("vestO", "#3a2c44", 120); [setattr(drape(w, .042, -.150, .98, .002), "location", (s * .058, 0, 0)) for s in (-1, 1)]; k = wool("bowO", "#5a1c28", 200); [ball(.018, (s * .020, -.066, -.124), k, (1.3, .6, .8)) for s in (-1, 1)]; ball(.009, (0, -.072, -.124), k); g = mat("chainO", "#b8892e", .25, metal=1); tube([front(x, z, .98, .028) for x, z in ((-.050, -.250), (-.024, -.274), (.012, -.276), (.044, -.252))], .0020, g); q = front(-.010, -.292, .98, .030); lathe([(0, 0), (.022, 0), (.024, .004), (.022, .008), (0, .008)], q, g, (86, 0, 0)); lathe([(0, .0085), (.018, .0085)], q, mat("dial", "#e0d4b8", .5), (86, 0, 0), sub=0); [tube([(q[0], q[1] - .0095, q[2]), (q[0] + a, q[1] - .0095, q[2] + b)], .0010, ink()) for a, b in ((.0, .013), (-.008, .004))]; growth(.088, .98, 4, 27)
    return F, head, body, "air", "#4a5a4c", sk

def havel():
    sk = "#b88e76"; F = lambda t: Face(1.18, 1.04, 1.4, 1.2, 1.3, 1.35, 1.4, t, 1.05, .9)
    def head(f, t):
        carve(f, sk, seed=20); brows(f, "#8c857a", t, 1.7, 5); h = hair_c("#8c857a")
        for s in (-1, 1): [clump([(s * .094, -.024 + .014 * k, .046), (s * .108, -.030 + .014 * k, .004), (s * .102, -.040 + .014 * k, -.044), (s * .080, -.056 + .014 * k, -.072)], .0115, h, (.6, 1.2, 1.1, .3)) for k in range(5)]; clump([f.on(s * .002, -.038, .004), f.on(s * .024, -.042, .011), (s * .052, -.086, -.052), (s * .066, -.080, -.042)], .0110, h, (.8, 1.2, .9, .15))
        k = mat("feltH", "#121014", .75, sheen=.5, bump=.2); lathe([(0, .190), (.084, .188), (.096, .181), (.097, .140), (.100, .074), (.142, .066), (.150, .076), (.146, .060), (.100, .060)], (0, .010, .004), k, (-5, 0, 0)); lathe([(.1005, .076), (.103, .082), (.1015, .108), (.0995, .112)], (0, .010, .004), wool("ribH", "#4a161c"), (-5, 0, 0), sub=0); crack(f, [(.018, .056), (.030, .030), (.020, .004), (.034, -.018), (.024, -.044)], t, "earth", 21)
    def body():
        neck(sk); k = wool("coatH", "#17151a", 200); bust(k, 1.26, seed=10, neck=.050); c = mat("colH", "#d2c6a8", .8); lathe([(.052, -.024), (.058, .018), (.052, .02), (.048, -.02)], (0, .004, -.112), c, (6, 0, 0)); [ball(.017, (s * .018, -.070, -.128), wool("cravH", "#4a161c"), (1.2, .7, .9)) for s in (-1, 1)]
        for i, co in enumerate(("#22345e", "#cfc4a8", "#701c1e")): tube([front(x + .0, z - .016 * i, 1.26, .012) for x, z in ((-.125, -.180), (-.070, -.232), (0, -.292), (.070, -.352), (.120, -.410))], .0095, wool("sash%d" % i, co, 220))
        g = mat("chainH", "#b8892e", .25, metal=1)
        for i in range(17): u = -1 + i / 8; q = front(u * .098, -.150 - .085 * (1 - u * u), 1.26, .012); lathe([(.0055, 0), (.0085, .002), (.0055, .004)], q, g, (80, 0, 40 * (i % 2)), sub=0)
        q = front(0, -.250, 1.26, .024); lathe([(0, .004), (.020, .004), (.023, 0), (0, -.001)], q, g, (84, 0, 0)); growth(-.128, 1.26, 5, 30)
    return F, head, body, "earth", "#3a4c5c", sk

WHO = {"mme-perrot": perrot, "ambroise-marchand": ambroise, "pere-renaud": renaud, "guillaume": guillaume, "therese": therese, "old-marceau": marceau, "mathis-aubert": mathis, "colette-fabre": colette, "odile-vasseur": odile, "mayor-havel": havel}
VIEW = dict(at=(0, -1.45, .05), to=(0, 0, -.060), fov=26.5); W, H = (400, 400) if DRAFT else (800, 800)
MOODS = (("", 0.0), ("-softer", .5), ("-mended", 1.0))


def lights(el, t):
    world((.020, .020, .030), 1); k = .85 + .3 * t
    light("AREA", (-.62, -.60, .80), 12 * k, srgb("#ffdcb4"), .20, (0, 0, -.03)); light("AREA", (.05, -.65, -.42), 1.3, srgb("#ffb070"), .22, (0, 0, -.05))   # the lamp, and the cloth giving it back
    light("AREA", (.60, .40, .30), 13, srgb("#7aa0e0"), .25, (0, 0, -.05)); light("AREA", (-.62, .42, .12), 8, srgb(EL[el]), .22, (0, 0, -.05))   # the window behind, and their own light


def shoot(name):
    s = bpy.context.scene; s.render.film_transparent = True; s.render.image_settings.color_mode = "RGBA"; png = render(os.path.join(TMP, name.replace("/", "_") + ".png")); from PIL import Image
    a = np.asarray(Image.open(png).convert("RGBA"), float) / 255; c = a[..., :3] ** 2.2 * 1.15; c = (c * (2.51 * c + .03)) / (c * (2.43 * c + .59) + .14); a[..., :3] = np.clip(c, 0, 1) ** (1 / 2.2); return Image.fromarray((a * 255).astype("uint8"))


def portrait(body, head, el):
    """The two pieces, against a dark wall their own light falls on."""
    from PIL import Image
    w, h = body.size; y, x = np.mgrid[0:h, 0:w]; d = np.hypot((x - w * .5) / w, (y - h * .40) / h); k = np.clip(1 - d / .62, 0, 1)[..., None] ** 1.6
    wall = np.array([.055, .040, .042]) + k * (np.array(srgb(EL[el])) * .16 + np.array([.10, .065, .050])); im = Image.fromarray((np.clip(wall, 0, 1) * 255).astype("uint8")).convert("RGBA")
    im.alpha_composite(body); im.alpha_composite(head); c = int(h * .80); return im.convert("RGB").crop(((w - c * 3 // 4) // 2, 0, (w + c * 3 // 4) // 2, c)).resize((768, 1024), Image.LANCZOS)


def main():
    root = os.path.join(TMP if DRAFT else OUT, "sitter")
    for slug in [a for a in sys.argv[1:] if not a.startswith("--")] or WHO:
        F, head, body, el, iris, sk = WHO[slug](); d = os.path.join(root, slug); os.makedirs(d, exist_ok=True)
        def scene(fn, t): reset(W, H, 24 if DRAFT else 40); camera(VIEW["at"], VIEW["to"], VIEW["fov"]); lights(el, t); fn()
        def save(im, n): im.save(os.path.join(d, n + ".webp"), quality=90, method=6); print("wrote", slug, n, flush=True); return im
        b = None; scene(body, .5); b = save(shoot(slug + "/body"), "body")
        for suffix, t in MOODS if "--one" not in sys.argv else MOODS[1:2]:
            for n, op in (("head", .50 + .24 * t), ("lids", 0.0)) if "--one" not in sys.argv else (("head", .50 + .24 * t),):
                def fn(): was = set(bpy.data.objects); f = F(t); head(f, t); eyes(f, iris, op, sk, (0, -.06 + .06 * t)); bpy.context.view_layer.update(); group(new_since(was), (0, 0, .034), (4 - 4 * t, 0, 0), 1.30)
                scene(fn, t); im = save(shoot(slug + "/" + n + suffix), n + suffix)
                if n == "head": portrait(b, im, el).save(os.path.join(root, slug + suffix + ".webp"), quality=90, method=6)
                if DRAFT: from PIL import Image; o = Image.new("RGBA", im.size, (40, 28, 26, 255)); o.alpha_composite(b); o.alpha_composite(im); o.convert("RGB").save(os.path.join(TMP, "look_%s_%s%s.png" % (slug, n, suffix)))

if __name__ == "__main__": main()
