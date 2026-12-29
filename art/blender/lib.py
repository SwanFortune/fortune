"""Shared by every script here: a clean scene, the materials the parlour is
made of, and the props that appear in more than one picture.

Run any script with a Python that has Blender as a module:
    python3 -m venv v && v/bin/pip install bpy pillow numpy scipy
    v/bin/python art/blender/room.py
Units are metres. The table top is z = 0 and the reader sits at -y."""
import math, os, random
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "godot", "assets", "art")
TMP = os.environ.get("PARLOUR_ART_TMP", "/tmp/parlour-art")
os.makedirs(TMP, exist_ok=True)


# ── scene ────────────────────────────────────────────────────────────────
def reset(w, h, samples=64, transparent=False):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    c = s.cycles
    c.device = "CPU"; c.samples = samples; c.use_adaptive_sampling = True
    c.adaptive_threshold = 0.03; c.use_denoising = True
    c.max_bounces = 6; c.diffuse_bounces = 3; c.glossy_bounces = 3
    c.transmission_bounces = 6; c.sample_clamp_indirect = 4.0
    c.caustics_reflective = False; c.caustics_refractive = False
    s.render.resolution_x = w; s.render.resolution_y = h
    s.render.film_transparent = transparent
    s.view_settings.view_transform = "Standard"
    s.view_settings.look = "None"
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "RGBA" if transparent else "RGB"
    s.render.image_settings.color_depth = "16"
    w_ = bpy.data.worlds.new("w"); s.world = w_
    w_.use_nodes = True
    bg = w_.node_tree.nodes.get("Background") or w_.node_tree.nodes.new("ShaderNodeBackground")
    bg.inputs[0].default_value = (0, 0, 0, 1)
    return s


def world(col, strength):
    n = bpy.context.scene.world.node_tree.nodes["Background"]
    n.inputs[0].default_value = (*col, 1); n.inputs[1].default_value = strength


def camera(at, to, hfov, shift=(0, 0)):
    d = bpy.data.cameras.new("cam"); o = bpy.data.objects.new("cam", d)
    bpy.context.collection.objects.link(o)
    o.location = at
    o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    d.sensor_fit = "HORIZONTAL"; d.angle = math.radians(hfov)
    d.shift_x, d.shift_y = shift
    bpy.context.scene.camera = o
    return o


def light(kind, at, power, col=(1, 1, 1), size=0.1, to=None, spot=None, blend=0.6):
    d = bpy.data.lights.new(kind, kind); o = bpy.data.objects.new(kind, d)
    bpy.context.collection.objects.link(o)
    o.location = at; d.energy = power; d.color = col
    if kind == "AREA": d.size = size
    elif kind != "SUN": d.shadow_soft_size = size
    if to is not None:
        o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    if spot: d.spot_size = math.radians(spot); d.spot_blend = blend
    return o


def render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return path


# ── materials ────────────────────────────────────────────────────────────
MATS = {}

def srgb(h):
    h = h.lstrip("#"); h = h if len(h) == 6 else "".join(c * 2 for c in h); v = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in v)


def mat(name, col, rough=0.6, metal=0.0, bump=0.0, scale=60.0, vary=0.0, sheen=0.0,
        coat=0.0, emit=None, power=0.0, sss=0.0, alpha=1.0, kind="noise", stretch=(1, 1, 1), trans=0.0):
    """A principled surface with, optionally, a second colour mottled through it
    and a bump — because nothing in an old parlour is one flat colour."""
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    if isinstance(col, str): col = srgb(col)
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Sheen Weight"].default_value = sheen
    b.inputs["Coat Weight"].default_value = coat
    b.inputs["Transmission Weight"].default_value = trans
    b.inputs["Alpha"].default_value = alpha
    if sss:
        b.inputs["Subsurface Weight"].default_value = sss
        b.inputs["Subsurface Radius"].default_value = (0.02, 0.008, 0.004)
    if emit is not None:
        if isinstance(emit, str): emit = srgb(emit)
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = power
    if bump or vary:
        tc = nt.nodes.new("ShaderNodeTexCoord"); mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = [scale * k for k in stretch]
        nt.links.new(tc.outputs["Object"], mp.inputs[0])
        if kind == "wave":
            t = nt.nodes.new("ShaderNodeTexWave"); t.inputs["Distortion"].default_value = 6
            t.inputs["Detail"].default_value = 4; t.inputs["Scale"].default_value = 1
        else:
            t = nt.nodes.new("ShaderNodeTexNoise"); t.inputs["Scale"].default_value = 1
            t.inputs["Detail"].default_value = 6
        nt.links.new(mp.outputs[0], t.inputs["Vector"])
        fac = t.outputs["Fac"] if "Fac" in t.outputs else t.outputs[0]
        if vary:
            r = nt.nodes.new("ShaderNodeValToRGB")
            lo = tuple(x * (1 - vary) for x in col); hi = tuple(min(1, x * (1 + vary)) for x in col)
            r.color_ramp.elements[0].color = (*lo, 1); r.color_ramp.elements[1].color = (*hi, 1)
            r.color_ramp.elements[0].position = 0.3; r.color_ramp.elements[1].position = 0.7
            nt.links.new(fac, r.inputs[0]); nt.links.new(r.outputs[0], b.inputs["Base Color"])
        if bump:
            bp = nt.nodes.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = bump
            bp.inputs["Distance"].default_value = 0.004
            nt.links.new(fac, bp.inputs["Height"]); nt.links.new(bp.outputs[0], b.inputs["Normal"])
    MATS[name] = m
    return m


def image_mat(name, path, rough=0.8, bump=0.0, sheen=0.0, repeat=(1, 1), tint=None, metal_from=None, emit=0.0):
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = rough; b.inputs["Sheen Weight"].default_value = sheen
    tc = nt.nodes.new("ShaderNodeTexCoord"); mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (*repeat, 1)
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(path)
    nt.links.new(tc.outputs["UV"], mp.inputs[0]); nt.links.new(mp.outputs[0], t.inputs[0])
    nt.links.new(t.outputs[0], b.inputs["Base Color"])
    if emit:
        nt.links.new(t.outputs[0], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = emit
    if bump:
        bp = nt.nodes.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = bump
        bp.inputs["Distance"].default_value = 0.003
        nt.links.new(t.outputs[0], bp.inputs["Height"]); nt.links.new(bp.outputs[0], b.inputs["Normal"])
    MATS[name] = m
    return m


wood = lambda: mat("wood", "#6b4227", 0.42, bump=0.25, vary=0.45, scale=9, stretch=(1, 9, 9), coat=0.15)
darkwood = lambda: mat("darkwood", "#4a2e1d", 0.45, bump=0.2, vary=0.4, scale=9, stretch=(9, 1, 9), coat=0.2)
brass = lambda: mat("brass", "#b98a3c", 0.28, metal=1.0, bump=0.08, scale=40, vary=0.2)
gold = lambda: mat("gold", "#e0ac4a", 0.24, metal=1.0, bump=0.12, scale=25, vary=0.15)
iron = lambda: mat("iron", "#2a2826", 0.5, metal=0.8, bump=0.3, scale=60, vary=0.3)
china = lambda: mat("china", "#e9e0cd", 0.18, coat=0.6, sss=0.1)
paper = lambda: mat("paper", "#d9c9a3", 0.85, bump=0.15, vary=0.12, scale=30)
linen = lambda: mat("linen", "#cfc3a8", 0.9, bump=0.3, vary=0.1, scale=400, sheen=0.3)
velvet = lambda: mat("velvet", "#3a0f1c", 0.9, sheen=0.9, bump=0.15, vary=0.35, scale=30)
baize = lambda: mat("baize", "#1f4a39", 0.95, sheen=0.5, bump=0.25, vary=0.2, scale=250)
glass = lambda: mat("glass", "#ffffff", 0.03, trans=1.0)
clay = lambda: mat("clay", "#a85f3c", 0.75, bump=0.3, vary=0.2, scale=30)
wax = lambda: mat("wax", "#e8dcc0", 0.5, sss=0.5)
flame = lambda: mat("flame", "#ffb050", 1.0, emit="#ff9a3c", power=28)
ink = lambda: mat("ink", "#15100e", 0.6)
tea = lambda: mat("tea", "#5a2508", 0.05, coat=1.0)
red = lambda: mat("red", "#8e2418", 0.7, bump=0.2, vary=0.2, scale=60)
skin = lambda: mat("skin", "#c08a68", 0.55, sss=0.25, bump=0.12, vary=0.08, scale=40)


# ── geometry ─────────────────────────────────────────────────────────────
def link(me, name, m=None, smooth=True, at=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    o.location = at; o.rotation_euler = [math.radians(a) for a in rot]; o.scale = scale
    if m: me.materials.append(m)
    if smooth:
        for p in me.polygons: p.use_smooth = True
    return o


def box(size, at=(0, 0, 0), m=None, rot=(0, 0, 0), bevel=0.004, name="box", seg=3):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts: v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = link(me, name, m, False, at, rot)
    if bevel:
        b = o.modifiers.new("b", "BEVEL"); b.width = min(bevel, min(size) * 0.45); b.segments = seg
        b.harden_normals = False
        for p in me.polygons: p.use_smooth = True
        o.modifiers.new("wn", "WEIGHTED_NORMAL")
    return o


def lathe(profile, at=(0, 0, 0), m=None, rot=(0, 0, 0), n=64, name="lathe", scale=(1, 1, 1), sub=1):
    """A profile [(radius, z), …] turned about z."""
    vs, fs = [], []
    for r, z in profile:
        for i in range(n):
            a = 2 * math.pi * i / n; vs.append((r * math.cos(a), r * math.sin(a), z))
    for j in range(len(profile) - 1):
        for i in range(n):
            k = (i + 1) % n
            fs.append((j * n + i, j * n + k, (j + 1) * n + k, (j + 1) * n + i))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs)
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    o = link(me, name, m, True, at, rot, scale)
    if sub:
        s = o.modifiers.new("s", "SUBSURF"); s.levels = sub; s.render_levels = sub
    return o


def ball(r, at=(0, 0, 0), m=None, scale=(1, 1, 1), rot=(0, 0, 0), name="ball", seg=48):
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=seg // 2, radius=r)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    return link(me, name, m, True, at, rot, scale)


def tube(points, r, m=None, name="tube", closed=False, taper=None, at=(0, 0, 0), rot=(0, 0, 0), poly=False):
    c = bpy.data.curves.new(name, "CURVE"); c.dimensions = "3D"
    c.bevel_depth = r; c.bevel_resolution = 6; c.resolution_u = 16; c.use_fill_caps = True
    sp = c.splines.new("POLY" if poly else "NURBS"); sp.points.add(len(points) - 1)
    for i, p in enumerate(points):
        sp.points[i].co = (*p, 1); sp.points[i].radius = taper[i] if taper else 1
    if not poly: sp.order_u = min(4, len(points)); sp.use_endpoint_u = not closed
    sp.use_cyclic_u = closed
    o = bpy.data.objects.new(name, c); bpy.context.collection.objects.link(o)
    o.location = at; o.rotation_euler = [math.radians(a) for a in rot]
    if m: c.materials.append(m)
    return o


def shape(points, depth, m=None, at=(0, 0, 0), rot=(0, 0, 0), bevel=0.003, holes=(), name="shape"):
    """A flat outline given thickness: anything cut out of card or beaten metal."""
    c = bpy.data.curves.new(name, "CURVE"); c.dimensions = "2D"; c.fill_mode = "BOTH"
    c.extrude = depth / 2; c.bevel_depth = bevel; c.bevel_resolution = 3
    for pts in [points, *holes]:
        sp = c.splines.new("POLY"); sp.points.add(len(pts) - 1); sp.use_cyclic_u = True
        for i, p in enumerate(pts): sp.points[i].co = (p[0], p[1], 0, 1)
    o = bpy.data.objects.new(name, c); bpy.context.collection.objects.link(o)
    o.location = at; o.rotation_euler = [math.radians(a) for a in rot]
    if m: c.materials.append(m)
    return o


def sheet(w, h, m=None, at=(0, 0, 0), rot=(0, 0, 0), nx=60, ny=60, f=None, name="sheet", thick=0.0):
    """A subdivided plane with UVs, displaced by f(x, y) -> (dx, dy, dz)."""
    vs, fs = [], []
    for j in range(ny + 1):
        for i in range(nx + 1):
            x = (i / nx - 0.5) * w; y = (j / ny - 0.5) * h
            d = f(x, y) if f else (0, 0, 0)
            vs.append((x + d[0], y + d[1], d[2]))
    for j in range(ny):
        for i in range(nx):
            a = j * (nx + 1) + i; fs.append((a, a + 1, a + nx + 2, a + nx + 1))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs)
    uv = me.uv_layers.new(name="UVMap")
    for p in me.polygons:
        for li in p.loop_indices:
            v = me.loops[li].vertex_index
            uv.data[li].uv = ((v % (nx + 1)) / nx, (v // (nx + 1)) / ny)
    o = link(me, name, m, True, at, rot)
    if thick:
        s = o.modifiers.new("t", "SOLIDIFY"); s.thickness = thick
    return o


def group(objs, at=(0, 0, 0), rot=(0, 0, 0), scale=1.0, name="group"):
    e = bpy.data.objects.new(name, None); bpy.context.collection.objects.link(e)
    for o in objs:
        if o.parent is None: o.parent = e
    e.location = at; e.rotation_euler = [math.radians(a) for a in rot]
    e.scale = (scale,) * 3 if not isinstance(scale, (tuple, list)) else scale
    return e


def new_since(before):
    return [o for o in bpy.data.objects if o not in before and o.parent is None]


def made(fn):
    """A prop: builds at the origin, then is placed as one thing."""
    def wrap(*a, at=(0, 0, 0), rot=(0, 0, 0), scale=1.0, **k):
        before = set(bpy.data.objects)
        fn(*a, **k)
        return group(new_since(before), at, rot, scale, fn.__name__)
    wrap.__name__ = fn.__name__
    return wrap


# ── props ────────────────────────────────────────────────────────────────
@made
def saucer(m=None):
    m = m or china()
    lathe([(0, .004), (.028, .004), (.030, .007), (.055, .013), (.074, .021), (.076, .020), (.056, .009), (.030, 0), (0, 0)], m=m, name="saucer")
    lathe([(.0725, .0212), (.0745, .0218), (.0745, .0212), (.0725, .0206)], m=gold(), name="rim", sub=0)


@made
def cup(level=1.0, m=None, handle=1):
    m = m or china()
    prof = [(0, .003), (.020, .003), (.022, 0), (.025, 0), (.026, .005), (.037, .020), (.044, .040), (.047, .062),
            (.0455, .062), (.0425, .040), (.035, .021), (.022, .009), (0, .008)]
    lathe(prof, m=m, name="cup")
    lathe([(.0452, .0612), (.0475, .0632), (.0472, .0600)], m=gold(), name="rim", sub=0)
    s = handle
    tube([(.043 * s, 0, .052), (.060 * s, 0, .056), (.070 * s, 0, .040), (.056 * s, 0, .024), (.038 * s, 0, .024)], .0036, m)
    if level > 0.01:
        z = .010 + .044 * level; r = .023 + (.0445 - .023) * min(1, level * 1.05) ** 0.6
        lathe([(0, z), (r, z)], m=tea(), name="tea", sub=0)
    else:
        lathe([(.021, .0105), (.024, .012)], m=mat("stain", "#6b3a18", .5), sub=0)


@made
def teapot():
    m = mat("enamel", "#27506a", 0.2, coat=0.7, vary=0.15, scale=20)
    lathe([(0, 0), (.05, 0), (.058, .004), (.082, .03), (.092, .06), (.082, .092), (.055, .112), (.04, .116)], m=m)
    lathe([(.043, .115), (.036, .126), (.012, .134), (.006, .138), (.012, .146), (.010, .154), (0, .156)], m=m)
    tube([(.075, 0, .045), (.12, 0, .055), (.128, 0, .10), (.155, 0, .122)], .014, m, taper=[1.3, 1.0, .75, .6])
    tube([(-.078, 0, .092), (-.13, 0, .10), (-.135, 0, .05), (-.085, 0, .035)], .007, m)
    lathe([(.0905, .058), (.0935, .061), (.0905, .064)], m=gold(), sub=0)


@made
def candle(h=.12, lit=True):
    lathe([(0, 0), (.045, 0), (.048, .006), (.02, .012), (.013, .02), (.013, .04), (.022, .045), (.022, .05), (0, .05)], m=brass())
    lathe([(0, .05), (.0125, .05), (.0125, .05 + h), (.009, .053 + h), (0, .050 + h)], m=wax())
    tube([(0, 0, .05 + h), (.001, 0, .062 + h)], .0012, ink())
    if lit:
        ball(.008, (0, 0, .076 + h), flame(), (0.8, .8, 2.0))
        light("POINT", (0, 0, .085 + h), 3.5, srgb("#ffb066"), .012)


@made
def oil_lamp(lit=True):
    g = mat("opaline", "#efe6cf", .3, sss=.6, emit="#ffc37a", power=5.0 if lit else 0.0)
    lathe([(0, 0), (.06, 0), (.062, .008), (.03, .02), (.02, .04), (.05, .07), (.058, .09), (.04, .115), (.02, .12), (.02, .135)], m=brass())
    lathe([(.018, .135), (.034, .16), (.036, .19), (.018, .24), (.016, .30)], m=glass())
    lathe([(.040, .285), (.115, .20), (.118, .195)], m=g)
    if lit: light("POINT", (0, 0, .19), 14, srgb("#ffb970"), .03)


CARD_W, CARD_H = .070, .1055

def card_image(name, front):
    return image_mat("card_" + name, front, rough=.45)

@made
def playing_card(front=None, bend=0.0):
    f = (lambda x, y: (0, 0, bend * (x * x + .3 * y * y))) if bend else None
    sheet(CARD_W, CARD_H, front or paper(), nx=12, ny=12, f=f, thick=.0006)


@made
def coins(n=5, spread=.5, seed=1):
    r = random.Random(seed)
    for i in range(n):
        lathe([(0, 0), (.0115, 0), (.012, .0006), (.012, .0016), (.0115, .002), (.0095, .002), (.0093, .0017), (0, .0017)],
              (r.uniform(-1, 1) * .004 * spread, r.uniform(-1, 1) * .004 * spread, .0021 * i), gold() if i % 3 else brass(),
              (0, 0, r.uniform(0, 90)), 40, sub=0)


@made
def chair():
    w = wood()
    for x in (-.2, .2):
        box((.036, .036, .45), (x, -.19, .225), w); box((.036, .036, .95), (x, .19, .475), w, (-4, 0, 0))
        box((.024, .36, .024), (x, 0, .18), w)
    box((.46, .44, .032), (0, 0, .46), w, bevel=.012)
    for z in (.62, .74, .86): box((.38, .018, .06), (0, .20 + (z - .46) * .07, z), w, bevel=.008)
    box((.38, .024, .024), (0, -.19, .24), w)


@made
def book(m=None, w=.13, h=.19, t=.03):
    m = m or red()
    box((w, h, t), (0, 0, t / 2), m, bevel=.003)
    box((w - .006, h - .010, t - .008), (.005, 0, t / 2), paper(), bevel=0)


@made
def letter(text=True, seal=True):
    sheet(.15, .105, paper(), nx=20, ny=14, f=lambda x, y: (0, 0, .25 * x * x + .0008 * math.sin(40 * x)), thick=.0005)
    if text:
        rr = random.Random(4)
        for j in range(7):
            L = rr.uniform(.07, .115) if j < 6 else .05
            y = .036 - j * .011
            pts = [(-.062 + L * i / 60, y + .0016 * math.sin(i * 1.3 + j) * rr.uniform(.4, 1), .25 * (-.062 + L * i / 60) ** 2 + .0009) for i in range(61)]
            tube(pts, .0005, ink(), poly=True)
    if seal: ball(.011, (.045, -.033, .002), red(), (1, 1, .25))


@made
def coat(col="#2f3346", len_=.95):
    """A coat hung by its collar, from the origin down."""
    m = mat("coat" + col, col, .92, sheen=.4, bump=.4, vary=.22, scale=120)
    def f(u, v):  # u in 0..1 around, v in 0..1 down
        a = u * 2 * math.pi
        w = .07 + .17 * min(1, v * 4.5) ** .6 + .05 * v; d = .035 + .055 * min(1, v * 4) + .03 * v
        fold = (1 + .10 * v * math.sin(a * 7 + 1.2) + .05 * v * math.sin(a * 13))
        return (w * math.cos(a) * fold, d * math.sin(a) * fold - .05, -len_ * v - .02 * abs(math.cos(a)) * (1 - v))
    n, k = 120, 60; vs = []; fs = []
    for j in range(k + 1):
        for i in range(n): vs.append(f(i / n, j / k))
    for j in range(k):
        for i in range(n):
            i2 = (i + 1) % n; fs.append((j * n + i, j * n + i2, (j + 1) * n + i2, (j + 1) * n + i))
    me = bpy.data.meshes.new("coat"); me.from_pydata(vs, [], fs); link(me, "coat", m)
    for s in (-1, 1):
        tube([(s * .13, -.06, -.06), (s * .235, -.06, -.20), (s * .255, -.075, -.42), (s * .245, -.09, -.60)], .052, m, taper=[1, 1.05, .95, .88])
        shape([(0, 0), (s * .075, .03), (s * .085, -.05), (s * .02, -.21)], .008, m, (0, -.105, -.05), (84, 0, 0), .003)
    for i in range(4): ball(.009, (.012, -.150 - .008 * i, -.27 - i * .13), brass(), (1, .5, 1))
    tube([(0, -.10, -.22), (.003, -.155, -.5), (0, -.17, -len_)], .003, ink())


@made
def minitel(on=True):
    b = mat("abs", "#a8997c", .5, bump=.12, vary=.06, scale=300); d = mat("absdark", "#40382c", .55, bump=.1, scale=300)
    box((.255, .24, .215), (0, .05, .150), b, (0, 0, 0), .022, "minitel_body", 6)
    box((.20, .09, .15), (0, .20, .145), b, bevel=.03, seg=6)
    box((.225, .02, .175), (0, -.066, .155), d, bevel=.012, name="bezel")
    scr = image_mat("screen", minitel_screen(), rough=.12, emit=2.6 if on else 0.0)
    sheet(.182, .135, scr, (0, -.0765, .160), (90, 0, 0), f=lambda x, y: (0, 0, .011 - .75 * (x * x + y * y)), name="minitel_screen")
    box((.27, .135, .022), (0, -.155, .018), b, (7, 0, 0), .009, "minitel_kb", 4)
    key = mat("key", "#cfc2a4", .5); fn = mat("keyfn", "#5a6e63", .5)
    for r in range(5):
        for c in range(11):
            m = fn if c > 8 else key
            box((.0165, .0155, .008), (-.104 + c * .0205, -.200 + r * .0195, .0245 + r * .0024), m, (7, 0, 0), .003, "key", 2)
    ball(.004, (.108, -.0775, .083), mat("led", "#ff3020", .3, emit="#ff2a18", power=9))
    for i in range(12): box((.0035, .004, .03), (-.10 + i * .010, -.0705, .245), d, bevel=0)


def minitel_screen():
    from PIL import Image, ImageDraw
    p = os.path.join(TMP, "minitel.png")
    im = Image.new("RGB", (364, 270), (3, 14, 8)); d = ImageDraw.Draw(im); g = (110, 230, 140)
    r = random.Random(7)
    def row(y, words, col=g):
        x = 26
        for w in words:
            for _ in range(w): d.rectangle([x, y, x + 6, y + 9], fill=col); x += 9
            x += 9
    d.rectangle([20, 20, 344, 44], fill=(70, 170, 95)); row(27, [8, 12], (3, 20, 10))
    for i, w in enumerate([[5, 9, 4], [11, 3], [], [7, 2, 8, 3], [4, 6, 5], [], [9, 4]]): row(66 + i * 22, w)
    d.rectangle([26, 226, 38, 240], fill=g)
    im.save(p); return p


def table_cloth(size, res=2048):
    """The baize, with the zodiac wheel worked into it in gold thread."""
    from PIL import Image, ImageDraw, ImageFilter
    p = os.path.join(TMP, "cloth.png")
    rng = np.random.default_rng(3); W, H = res, int(res * size[1] / size[0])
    base = np.array([28, 74, 57], float)
    n = rng.normal(0, 1, (H, W)); from scipy.ndimage import gaussian_filter as gf
    big = gf(rng.normal(0, 1, (H, W)), 60); big /= big.std(); weave = gf(n, .8); weave /= weave.std()
    a = base[None, None] * (1 + .07 * big + .06 * weave)[..., None]
    im = Image.fromarray(np.clip(a, 0, 255).astype("uint8")); d = ImageDraw.Draw(im); th = (196, 150, 70); th2 = (140, 104, 52)
    c = (W / 2, H * .50); px = W / size[0]
    def ring(r, w, col=th): d.ellipse([c[0] - r * px, c[1] - r * px, c[0] + r * px, c[1] + r * px], outline=col, width=w)
    for r, w in ((.42, 6), (.405, 2), (.31, 3), (.30, 2), (.12, 4)): ring(r, w)
    for i in range(12):
        t = i * math.pi / 6
        d.line([c[0] + .30 * px * math.cos(t), c[1] + .30 * px * math.sin(t), c[0] + .42 * px * math.cos(t), c[1] + .42 * px * math.sin(t)], fill=th, width=3)
    for i in range(72):
        t = i * math.pi / 36; r0 = .405; r1 = .398 if i % 6 else .385
        d.line([c[0] + r0 * px * math.cos(t), c[1] + r0 * px * math.sin(t), c[0] + r1 * px * math.cos(t), c[1] + r1 * px * math.sin(t)], fill=th2, width=2)
    from glyphs import ZODIAC
    for i, g in enumerate(ZODIAC):
        t = (i + .5) * math.pi / 6; gx = c[0] + .352 * px * math.cos(t); gy = c[1] + .352 * px * math.sin(t); s = .034 * px
        for ln in g:
            d.line([(gx + x * s, gy + y * s) for x, y in ln], fill=th, width=5, joint="curve")
    for i in range(16):  # a sun in the middle
        t = i * math.pi / 8; r1 = .275 if i % 2 == 0 else .205
        for s in (-1, 1):
            d.line([c[0] + .125 * px * math.cos(t + s * .09), c[1] + .125 * px * math.sin(t + s * .09), c[0] + r1 * px * math.cos(t), c[1] + r1 * px * math.sin(t)], fill=th, width=3)
    m = 30
    for off, w in ((m, 7), (m + 16, 2), (m + 60, 3)): d.rectangle([off, off, W - off, H - off], outline=th, width=w)
    k = 0
    for x in range(m + 38, W - m - 20, 44):
        for y in (m + 38, H - m - 38): d.regular_polygon((x, y, 9), 4, fill=th2)
    for y in range(m + 82, H - m - 60, 44):
        for x in (m + 38, W - m - 38): d.regular_polygon((x, y, 9), 4, fill=th2)
    im = im.filter(ImageFilter.GaussianBlur(.7)); im.save(p); return p


def wallpaper(res=768, ground=(58, 40, 44), fig=(88, 58, 54), line=(142, 106, 68)):
    """A printed damask: one ogee repeat, mirrored, in three inks."""
    from PIL import Image, ImageDraw, ImageFilter
    p = os.path.join(TMP, "paper.png"); S = res * 2; im = Image.new("RGB", (S, int(S * 1.5)), ground); d = ImageDraw.Draw(im)
    H = im.height
    def drop(cx, cy, w, h, col, edge=None):
        # a tulip bud: round below, drawn up to a point
        pts = []
        for i in range(48):
            t = 2 * math.pi * i / 48; y = -math.cos(t); k = (1 - max(0, y * -1) ** 1.6 * .75)
            pts.append((cx + w * math.sin(t) * k, cy + h * y))
        d.polygon(pts, fill=col); 
        if edge: d.line(pts + pts[:1], fill=edge, width=max(3, int(w * .05)))
    def scroll(cx, cy, s, sgn, a0, r0, w):
        # an acanthus arm: a stem that curls in on itself, with a bead at the end
        pts = [(cx + sgn * (r0 * (1 - u * .82)) * math.cos(a0 + u * 4.6) * s, cy + (r0 * (1 - u * .82)) * math.sin(a0 + u * 4.6) * s) for u in np.linspace(0, 1, 50)]
        for i in range(len(pts) - 1):
            ww = w * s * (1 - .6 * i / 50); d.ellipse([pts[i][0] - ww, pts[i][1] - ww, pts[i][0] + ww, pts[i][1] + ww], fill=fig)
        d.line(pts, fill=line, width=max(2, int(s * .007)))
        d.ellipse([pts[-1][0] - s * .03, pts[-1][1] - s * .03, pts[-1][0] + s * .03, pts[-1][1] + s * .03], fill=line)
    def motif(cx, cy, s):
        for sgn in (-1, 1):
            scroll(cx + sgn * s * .30, cy + s * .16, s, sgn, 2.6, .17, .026)
            scroll(cx + sgn * s * .22, cy - s * .26, s, sgn, 2.2, .12, .020)
            pts = [(cx + sgn * s * (.03 + .20 * math.sin(u * 2.2)), cy + s * (.46 - .52 * u)) for u in np.linspace(0, 1, 30)]
            d.line(pts, fill=fig, width=int(s * .035)); d.line(pts, fill=line, width=int(s * .008))
        drop(cx, cy - s * .02, s * .17, s * .30, fig, line); drop(cx, cy + s * .03, s * .105, s * .20, ground, line); drop(cx, cy + s * .07, s * .055, s * .115, line)
        d.ellipse([cx - s * .022, cy - s * .40, cx + s * .022, cy - s * .356], fill=line)
        for k in range(3): d.ellipse([cx - s * .016, cy + s * (.36 + k * .05), cx + s * .016, cy + s * (.392 + k * .05)], fill=line)
        # the ogee that frames it
        for sgn in (-1, 1):
            pts = [(cx + sgn * S * .25 * (1 + .92 * math.cos(math.pi * 2 * (u - .5))) , cy + (u - .5) * H) for u in np.linspace(0, 1, 60)]
            d.line(pts, fill=fig, width=int(s * .05)); d.line(pts, fill=line, width=int(s * .012))
    for cx, cy in ((S / 2, H / 2), (0, 0), (S, 0), (0, H), (S, H)): motif(cx, cy, S * .62)
    im = im.resize((res, int(res * 1.5)), Image.LANCZOS)
    a = np.asarray(im, float); rng = np.random.default_rng(1); a *= 1 + .05 * rng.normal(0, 1, a.shape[:2])[..., None]
    Image.fromarray(np.clip(a, 0, 255).astype("uint8")).save(p); return p
