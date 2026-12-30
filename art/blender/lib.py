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


def grown(size, at=(0, 0, 0), m=None, n=5.0, rough=.006, grain=(1, 1, .25), cuts=70, name="grown", seed=0, calm=None):
    """A box that was not made but grew: rounded off all over, ridged along its
    grain. `calm(p)` -> 0..1 says where it lies smooth."""
    from mathutils import noise
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=2); bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=cuts, use_grid_fill=True)
    for v in bm.verts:
        p = v.co.copy(); k = (abs(p.x) ** n + abs(p.y) ** n + abs(p.z) ** n) ** (1 / n); p /= k
        q = Vector((p.x * size[0], p.y * size[1], p.z * size[2])) * .5
        w = Vector((q.x * grain[0], q.y * grain[1], q.z * grain[2])) + Vector((seed, 0, 0))
        big = noise.noise(w * 14) * 1.4; ridge = 1 - abs(noise.noise(w * 46 + Vector((0, 0, big)))) * 2.2; fine = noise.noise(w * 130)
        k = calm(q) if calm else 1
        v.co = q + p.normalized() * rough * (big + ridge * .8 + fine * .3) * k
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    return link(me, name, m, True, at)


def bark():
    """Bark, with moss wherever it faces up."""
    if "bark" in MATS: return MATS["bark"]
    m = mat("bark", "#241a16", .50, bump=1.0, vary=.7, coat=.25, scale=70, stretch=(1, 1, .22)); nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    base = b.inputs["Base Color"].links[0].from_socket
    g = nt.nodes.new("ShaderNodeNewGeometry"); sp = nt.nodes.new("ShaderNodeSeparateXYZ"); nt.links.new(g.outputs["Normal"], sp.inputs[0])
    nz = nt.nodes.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 38; nz.inputs["Detail"].default_value = 5
    ad = nt.nodes.new("ShaderNodeMath"); ad.operation = "MULTIPLY_ADD"; ad.inputs[1].default_value = 1.1; nt.links.new(nz.outputs[0], ad.inputs[0]); nt.links.new(sp.outputs["Z"], ad.inputs[2])
    r = nt.nodes.new("ShaderNodeValToRGB"); r.color_ramp.elements[0].position = .93; r.color_ramp.elements[1].position = 1.0; nt.links.new(ad.outputs[0], r.inputs[0])
    r.color_ramp.elements[0].color = (0, 0, 0, 1); r.color_ramp.elements[1].color = (1, 1, 1, 1)
    sc = nt.nodes.new("ShaderNodeMath"); sc.operation = "MULTIPLY"; sc.inputs[1].default_value = .72; nt.links.new(ad.outputs[0], sc.inputs[0]); nt.links.new(sc.outputs[0], r.inputs[0])
    mx = nt.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"; nt.links.new(r.outputs[0], mx.inputs[0]); nt.links.new(base, mx.inputs[6]); mx.inputs[7].default_value = (*srgb("#1d2614"), 1)
    nt.links.new(mx.outputs[2], b.inputs["Base Color"])
    return m


root_ = lambda: mat("root", "#2b1e18", .42, bump=.8, vary=.6, coat=.3, scale=60, stretch=(1, 1, 1))
moss = lambda: mat("moss", "#232d18", .95, sheen=.25, bump=.9, vary=.5, scale=260)
# What runs in it. Two of them so that the game can move the light: see EMITTERS.
sap = lambda: mat("sap", "#5fe0b0", .3, emit="#22c98c", power=2.2)
capglow = lambda: mat("capglow", "#2f5650", .35, sss=.6, coat=.3, emit="#14806e", power=.5)


def toadstool(at, h, r, lean=(0, 0), m=None):
    """One of the small lit ones: a stem, a cap, and the light under it."""
    x, y, z = at; top = (x + lean[0], y + lean[1], z + h)
    tube([at, (x + lean[0] * .3, y + lean[1] * .3, z + h * .5), top], r * .20, mat("stem", "#5b5044", .6, sss=.3, bump=.2), taper=[1.3, .9, .8])
    lathe([(0, r * .72), (r * .45, r * .64), (r * .82, r * .36), (r, 0), (r * .92, -r * .10), (r * .3, r * .06), (0, r * .08)], top, m or capglow(), (lean[1] * -500, lean[0] * 500, 0), 32, "cap")


def fiddlehead(at, h, r, side=1, turns=1.7):
    """A fern that has not opened."""
    x, y, z = at; pts = [(x, y, z), (x - side * h * .10, y, z + h * .45), (x, y, z + h * .85)]
    for i in range(22):
        t = i / 21; a = math.pi - t * turns * 2 * math.pi; k = r * (1 - t * .82)
        pts.append((x + side * (r + k * math.cos(a)), y - .002 * t, z + h + k * math.sin(a)))
    tube(pts, r * .20, mat("fern", "#26331d", .6, bump=.3, vary=.3, scale=90, sss=.2), taper=[1.2, 1.1, 1] + [1 - .6 * i / 21 for i in range(22)])


@made
def minitel(on=True):
    """THE MINITEL, WHICH GREW. The machine everybody knows, in outline: a set
    with a screen and a keyboard under it. What it is made of came up through
    the sideboard: bark and moss, roots plaited round the glass, sap for a
    current, river stones for keys. Gentle on purpose: nothing on it has teeth."""
    from mathutils.bvhtree import BVHTree
    rnd = random.Random(4); b = bark(); rt = root_(); CZ = .163
    face = lambda q: .3 if q.y < -.09 and abs(q.x) < .118 and abs(q.z - .013) < .096 else 1
    body = grown((.268, .235, .238), (0, .05, .150), b, 4.2, .0085, name="minitel_body", calm=face)
    for v in body.data.vertices:  # it leans, swells at the foot and has a shoulder
        p = v.co; k = face(p); up = (p.z + .119) / .238
        p.x += (k - .3) / .7 * (.010 * math.sin(p.z * 22 + 1) + (.020 * (1 - up) ** 2 + .012 * max(0, p.x) / .134 * up) * (1 if p.x > 0 else -1))
        p.z += (k - .3) / .7 * (.012 * math.sin(p.x * 17 + .8) * max(0, up))
    trunk = lambda x, z: bvh.ray_cast(Vector((x, -.4, z)), Vector((0, 1, 0)))[0]
    grown((.21, .13, .16), (0, .19, .142), b, 3.0, .007, name="hump", seed=9, cuts=40)
    # the roots it stands on
    for x, y, dx, dy in ((-.112, -.045, -.026, -.026), (.112, -.045, .028, -.024), (-.12, .08, -.03, .02), (.12, .09, .03, .03), (-.05, -.055, -.02, -.022), (.055, -.055, .025, -.02)):
        tube([(x * .92, y + .012, .10), (x, y, .055), (x + dx * .4, y + dy * .5, .018), (x + dx, y + dy, .005), (x + dx * 1.6, y + dy * 1.2, .001)], .0115, rt, taper=[.8, 1.1, 1, .7, .15])
    # the dark the glass sits in, and the plait round it
    box((.216, .016, .170), (0, -.066, CZ), mat("hollow", "#120c0a", .8, bump=.3), bevel=.02, seg=5, name="bezel")
    W_, H_ = .1085, .0862
    def rim(t, off):
        # once round a rounded rectangle, t in 0..1
        a = 2 * math.pi * t; c, s_ = math.cos(a), math.sin(a); n = 6; k = (abs(c) ** n + abs(s_) ** n) ** (-1 / n)
        return c * k * (W_ + off), s_ * k * (H_ + off)
    plaits = [rt, mat("root2", "#3a2a20", .42, coat=.3, bump=.7, vary=.45, scale=70), mat("root3", "#1c1513", .42, coat=.3, bump=.7, vary=.4, scale=70)]
    for j in range(3):
        pts = []; tp = []
        for i in range(168):
            t = i / 168; ph = 2 * math.pi * (t * 11 + j / 3) + .5 * math.sin(t * 25)
            x, z = rim(t, .0042 * math.cos(ph) + .0014 * math.sin(t * 40 + j)); pts.append((x, -.0785 - .0042 * math.sin(ph), z + CZ)); tp.append(1 + .3 * math.sin(t * 31 + j * 2))
        tube(pts, .0043, plaits[j], "plait", True, tp)
    for i in range(9):  # rootlets that let go of the plait
        t = rnd.random(); x, z = rim(t, .002); ux, uz = x / W_, z / H_
        tube([(x, -.081, z + CZ), (x + ux * .010 + rnd.uniform(-.006, .006), -.083, z + CZ + uz * .010), (x + ux * .015 + rnd.uniform(-.012, .012), -.078, z + CZ + uz * .016 - .004)], .0022, rt, taper=[1, .7, .1])
    scr = image_mat("screen", minitel_screen(), rough=.12, emit=2.6 if on else 0.0)
    sheet(.196, .150, scr, (0, -.0765, CZ), (90, 0, 0), f=lambda x, y: (0, 0, .011 - .68 * (x * x + y * y)), name="minitel_screen")

    # THE SAP. It starts at the glass and finds its way out over the bark, dividing.
    bvh = BVHTree.FromPolygons([v.co + body.location for v in body.data.vertices], [p.vertices[:] for p in body.data.polygons])
    def vein(x, z, a, r, left):
        pts = []
        for i in range(left):
            # over the ridges, not through them: the nearest of what is round it
            hits = [bvh.ray_cast(Vector((x + u, -.4, z + w)), Vector((0, 1, 0)))[0] for u, w in ((0, 0), (.003, 0), (-.003, 0), (0, .003), (0, -.003))]
            if any(h is None or h.y > .02 for h in hits): break
            pts.append((x, min(h.y for h in hits) - r * .6, z)); a += rnd.uniform(-.55, .55); x += .0055 * math.cos(a); z += .0055 * math.sin(a)
            if i > 0 and r > .0004 and rnd.random() < .34: vein(x, z, a + rnd.choice((-1, 1)) * rnd.uniform(.6, 1.0), r * .68, left - i)
        if len(pts) > 2: tube(pts, r, sap(), "sap", taper=[1 - .75 * i / (len(pts) - 1) for i in range(len(pts))])
    for i in range(20):
        t = (i + rnd.uniform(.2, .8)) / 20; x, z = rim(t, .0045); vein(x, z + CZ, math.atan2(z * 1.3, x), .00095, 11)
    # THE ROOTS THAT HOLD IT, up over the shoulders and round the sides, forking
    def climb(x, z, a, rad, left, turn):
        pts = []
        for i in range(left):
            h = trunk(x, z); pts.append((x, (h.y if h and h.y < .06 else .02) - rad * .45, z))
            a += turn + rnd.uniform(-.22, .22); x += .0125 * math.cos(a); z += .0125 * math.sin(a)
            if abs(x) < .117 and abs(z - CZ) < .098: x = math.copysign(.117, x) if abs(x) / .117 > abs(z - CZ) / .098 else x; z = z if abs(x) >= .117 else CZ + math.copysign(.098, z - CZ)
            if i > 2 and rad > .003 and rnd.random() < .22: climb(x, z, a + rnd.choice((-1, 1)) * .7, rad * .6, left - i, -turn)
        if len(pts) > 3: tube(pts, rad, rnd.choice(plaits), "climber", taper=[1.15 - .95 * i / (len(pts) - 1) for i in range(len(pts))])
    for x, a, rad, n, turn in ((-.140, 1.5, .0085, 20, -.02), (-.126, 1.7, .0055, 17, -.03), (.142, 1.6, .0095, 19, .02), (.128, 1.4, .0050, 18, .03), (-.060, 2.6, .0060, 12, -.05), (.040, .5, .0060, 13, .05)): climb(x, .030, a, rad, n, turn)
    for i in range(13):  # and what hangs from the top: threads, not teeth
        x = rnd.uniform(-.118, .118); z = .262 + rnd.uniform(-.004, .002); n = rnd.uniform(.012, .034) * (1.6 if abs(x) > .10 else .7)
        tube([(x, -.076, z), (x + rnd.uniform(-.003, .003), -.087, z - n * .4), (x + rnd.uniform(-.005, .005), -.089, z - n)], .0010, moss(), "thread", taper=[1.4, 1, .3])
    for x, z, w in ((-.139, .196, .024), (-.143, .180, .017), (.146, .222, .020), (-.137, .092, .015)):  # shelves of bracket fungus
        lathe([(0, .0035), (w * .6, .0030), (w, 0), (w * .92, -.0025), (0, -.0045)], (x, -.030, z), mat("bracket", "#4a3a30", .5, bump=.6, vary=.6, scale=120, coat=.2), (12, 8 if x < 0 else -8, 0), 32, "bracket", (1, .8, 1))
    # moss in cushions, along the top and in the corners
    for i in range(150):
        x = rnd.uniform(-.122, .122); ball(rnd.uniform(.003, .009), (x, rnd.uniform(-.050, .12), .2675 + rnd.uniform(-.004, .001) - (abs(x) / .125) ** 4 * .014), moss(), (1, 1, .5), seg=12, name="moss")
    for i in range(34): ball(rnd.uniform(.002, .0055), (rnd.choice((-1, 1)) * rnd.uniform(.104, .126), -.066, rnd.choice((.058, .256)) + rnd.uniform(-.012, .010)), moss(), (1, .7, .8), seg=10, name="moss")
    # what lives on it
    for at, h, r, lean in (((-.098, -.030, .268), .026, .015, (-.006, -.004)), ((-.076, -.040, .270), .015, .010, (.005, -.003)), ((-.114, -.048, .260), .011, .007, (-.006, -.004)), ((-.083, .02, .270), .033, .011, (.004, 0)), ((.052, -.042, .270), .010, .0065, (.002, -.003)), ((.062, -.046, .269), .007, .005, (.003, -.003))): toadstool(at, h, r, lean)
    fiddlehead((.092, -.02, .266), .026, .011, 1); fiddlehead((.074, .01, .268), .018, .008, -1); fiddlehead((.110, .02, .260), .016, .007, 1)
    # a moon over the glass, beaten out of brass
    tube([(.0115 * math.cos(t), -.0885, CZ + H_ + .0115 + .0115 * math.sin(t)) for t in np.linspace(math.radians(150), math.radians(390), 24)], .0030, gold(), "moon", taper=[.12 + .88 * math.sin(math.pi * i / 23) for i in range(24)])
    ball(.0027, (0, -.0895, CZ + H_ + .0150), sap(), name="sap")
    # A PHIAL OF THE SAP, tapped in at the side: brass at both ends, a root to feed it.
    px, py = .1660, -.052
    lathe([(.0075, 0), (.0092, .004), (.0092, .044), (.0062, .052), (.0046, .058)], (px, py, .105), mat("phial", "#cfeee0", .04, trans=1.0), name="phial")
    lathe([(0, 0), (.0070, .0005), (.0080, .004), (.0080, .029), (0, .029)], (px, py, .1055), sap(), name="sap")
    for z0 in (.101, .160): lathe([(0, 0), (.0100, 0), (.0104, .003), (.0100, .006), (0, .006)], (px, py, z0), brass(), name="collar")
    tube([(px, py, .166), (px, py, .182), (px - .012, py, .192), (px - .026, py, .190)], .0026, brass(), "pipe"); tube([(px, py, .102), (px, py, .086), (px - .010, py - .006, .074), (px - .028, py, .070)], .0040, rt, "feed", taper=[.8, 1, 1.2, 1.3])
    # the lamp that says it is on is a seed, held in brass
    tube([(.112 + .0062 * math.cos(a), -.0790, .0610 + .0062 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 14)[:-1]], .0013, brass(), closed=True)
    ball(.0046, (.112, -.0785, .0610), mat("led", "#c06a1c", .3, emit="#ff7a14", power=3), (1, .8, 1.15))
    # the keyboard: a slice of the same wood, and stones
    grown((.282, .136, .026), (0, -.152, .016), b, 3.6, .0062, (.3, 1, 1), 60, "minitel_kb", 5, lambda q: .15 if q.z > .004 and abs(q.x) < .122 and abs(q.y) < .056 else 1)
    stone = [mat("stone%d" % i, c, .3, bump=.15, vary=.25, scale=90, coat=.35) for i, c in enumerate(("#4a443c", "#393531", "#5a5247", "#2d2b2a"))]; fn = mat("stonefn", "#142b25", .24, bump=.1, vary=.3, scale=70, coat=.6)
    from glyphs import ZODIAC
    for r_ in range(5):
        for c in range(11):
            k = rnd.uniform(.92, 1.06); x = -.1035 + c * .0207 + rnd.uniform(-.0007, .0007); y = -.192 + r_ * .0205 + rnd.uniform(-.0007, .0007); z = .0315 + r_ * .0011
            ball((.0092 if c > 8 else .0094 * rnd.uniform(.82, 1.05)) * k, (x, y, z), fn if c > 8 else rnd.choice(stone), (rnd.uniform(.96, 1.06), rnd.uniform(.90, 1.0), .50), (3, 0, rnd.uniform(0, 180) if c < 9 else 0), "key", 24)
            if c > 8:  # ten of the twelve signs, cut into the green ones
                for ln in ZODIAC[(c - 9) * 5 + r_]: tube([(x + u * .0046, y - .001 - v * .0060, z + .0050 * k) for u, v in ln], .00040, sap(), "sap", poly=True)
    for i in range(9):  # roots along its edge, holding the slab together
        x0 = -.155 + i * .034 + rnd.uniform(-.008, .008); n = rnd.uniform(.05, .10); y0 = -.214 - rnd.uniform(0, .007)
        tube([(x0, y0 + .012, .024), (x0 + n * .25, y0 - .002, .022 + rnd.uniform(-.006, .004)), (x0 + n * .6, y0 - .003, .012 + rnd.uniform(-.006, .006)), (x0 + n, y0 + .003, rnd.uniform(.002, .010))], rnd.uniform(.0028, .0055), rnd.choice(plaits), "climber", taper=[.5, 1, .8, .2])
    for sgn in (-1, 1):
        tube([(sgn * .140, -.09, .012), (sgn * .148, -.13, .020), (sgn * .143, -.18, .022), (sgn * .128, -.215, .010), (sgn * .09, -.224, .004)], .0058, plaits[1], "climber", taper=[.8, 1.1, 1, .8, .2])
    for sgn in (-1, 1):  # what joins the two
        tube([(sgn * .10, -.06, .035), (sgn * .118, -.080, .022), (sgn * .125, -.10, .024), (sgn * .12, -.13, .026)], .0065, rt, taper=[1.2, 1, .8, .3])


def minitel_screen():
    from PIL import Image, ImageDraw
    p = os.path.join(TMP, "minitel.png")
    im = Image.new("RGB", (364, 270), (3, 15, 11)); d = ImageDraw.Draw(im); g = (110, 232, 172)
    r = random.Random(7)
    def row(y, words, col=g):
        x = 26
        for w in words:
            for _ in range(w): d.rectangle([x, y, x + 6, y + 9], fill=col); x += 9
            x += 9
    d.rectangle([20, 20, 344, 44], fill=(66, 170, 122)); row(27, [8, 12], (3, 20, 10))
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
