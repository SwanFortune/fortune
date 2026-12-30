"""One picture for every card in the game.

    python cards.py [slug ...] [--draft]

The cards the reader says are STILL LIFES: the thing the sentence is about, on
the table, under the lamp. The arcana are BEATEN GOLD on velvet, so a player
can tell a borrowed power from a thing you do before reading a word. The rim
light is the card's element. Writes assets/art/card/<slug>.webp."""
import sys, json, zlib
from lib import *

DRAFT = "--draft" in sys.argv
EL = {"fire": "#ff6a30", "earth": "#8fd05a", "air": "#ffe08a", "water": "#4aa8ff", "none": "#d2bf9e"}
SCENE = {}

def card(slug, **k):
    def deco(fn): SCENE[slug] = (fn, k); return fn
    return deco


def stage(el, cam=((0, -.62, .30), (0, 0, .06)), fov=30, top="wood", key=9.0, back="#1b1216", rim=5.0, lampx=-.35, s=1.0):
    """`s` is how much bigger than a teacup the thing is: the lights stand back by it."""
    camera(cam[0], cam[1], fov)
    m = {"wood": wood(), "baize": baize(), "velvet": velvet(), "linen": linen()}[top]
    sheet(4, 3.0, m, (0, .6, 0), nx=80, ny=60, f=(lambda x, y: (0, 0, .004 * math.sin(x * 21 + y * 9) + .003 * math.sin(y * 33))) if top in ("velvet", "linen") else None)
    sheet(6, 3, mat("back", back, .95, vary=.25, scale=3), (0, 1.35 * max(1, s * .6), 1.0), (90, 0, 0), nx=1, ny=1)
    key *= {"wood": .82, "baize": .62, "velvet": .8, "linen": .36}[top]
    light("AREA", (lampx, -.25, .75), key, srgb("#ffd9b0"), .22, (0, 0, .04))
    light("AREA", (.55 * s, .45 * s, .32 * s), rim, srgb(EL[el]), .25 * s, (0, 0, .07 * s))
    light("AREA", (-.6 * s, .55 * s, .25 * s), rim * .45, srgb(EL[el]), .25 * s, (0, 0, .07 * s))
    light("AREA", (0, -1.2, .6), 1.6 * (.4 if top == "linen" else 1), srgb("#ffc9a0"), .9, (0, 0, .05))
    world((.02, .014, .02), .5)


def dof(at, f=2.8):
    c = bpy.context.scene.camera; c.data.dof.use_dof = True
    c.data.dof.focus_distance = (Vector(at) - c.location).length; c.data.dof.aperture_fstop = f


@made
def hand(curl=0.0, spread=1.0, sleeve="#2c3350", lines=False, right=1, m=None):
    """A hand, palm up, fingers toward +y. Capsules fused and smoothed: clay
    before it is a person's."""
    sk = m or skin(); parts = []
    def bone(a, b, r0, r1):
        n = 9
        for i in range(n + 1):
            t = i / n; p = [a[k] + (b[k] - a[k]) * t for k in range(3)]; parts.append(ball(r0 + (r1 - r0) * t, p, sk, seg=20))
    for x, y, r in ((-.022, .0, .021), (0, .004, .022), (.022, .0, .021), (-.020, .03, .020), (.004, .034, .020), (.024, .028, .018), (-.012, -.028, .021), (.014, -.028, .021), (0, .012, .020)):
        parts.append(ball(r, (x * right, y, 0), sk, (1, 1.15, .62), seg=24))
    L = [(.030, .040, .058, -.05), (.0105, .046, .066, 0), (-.0095, .045, .062, .035), (-.028, .036, .048, .10)]
    for i, (x, y, ln, a) in enumerate(L):
        a = a * spread * right * -1; x *= right; p = (x, y, 0); up = curl * (1 + .12 * i); r = .0098 - .0008 * i
        ang = .10 + up * .9
        for seg_len, dr in ((ln * .5, .0004), (ln * .30, .0008), (ln * .24, .0010)):
            q = (p[0] + seg_len * math.sin(a) * math.cos(ang), p[1] + seg_len * math.cos(a) * math.cos(ang), p[2] + seg_len * math.sin(ang))
            bone(p, q, r, r - dr); p = q; r -= dr; ang += up * 1.0 + .06
    p0 = (.030 * right, -.012, .003); p1 = (.056 * right, .018, .012 + .02 * curl); p2 = (.066 * right, .046, .016 + .04 * curl)
    bone(p0, p1, .0155, .0115); bone(p1, p2, .0115, .0090)
    bone((0, -.030, 0), (0, -.12, -.002), .0245, .0265)
    bpy.context.view_layer.update()
    for o in bpy.context.selected_objects: o.select_set(False)
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]; bpy.ops.object.join(); o = parts[0]
    r = o.modifiers.new("r", "REMESH"); r.mode = "VOXEL"; r.voxel_size = .0022
    s = o.modifiers.new("s", "SMOOTH"); s.iterations = 9; s.factor = .5
    for p in o.data.polygons: p.use_smooth = True
    r.use_smooth_shade = True
    lathe([(.030, 0), (.036, .004), (.037, .10), (.035, .105)], (0, -.085, -.002), mat("slv" + sleeve, sleeve, .9, sheen=.4, bump=.4, scale=200), (90, 0, 0), sub=1)
    lathe([(.029, 0), (.0335, .002), (.0335, .012)], (0, -.078, -.002), linen(), (90, 0, 0))
    if lines:
        c = mat("crease", "#7a4630", .7)
        for pts in ([(.030, .020, .0145), (.012, .026, .0150), (-.012, .020, .0150), (-.034, .010, .0130)], [(.033, .012, .0145), (.012, .010, .0152), (-.014, -.004, .0150), (-.024, -.016, .0140)], [(.028, .012, .0150), (.014, -.004, .0160), (.010, -.022, .0150), (.012, -.036, .0140)], [(-.002, .032, .0140), (-.004, .010, .0150), (.000, -.030, .0145)]):
            tube([(x * right, y, z) for x, y, z in pts], .0010, c)


@made
def deck(n=14, off=0.0, seed=2):
    r = random.Random(seed); back = back_mat()
    for i in range(n): playing_card(back, at=(r.uniform(-1, 1) * .0012 + off * i, r.uniform(-1, 1) * .0012, .0008 * i + .0006), rot=(0, 0, r.uniform(-1.4, 1.4)))


def back_mat():
    p = os.path.join(OUT, "ui", "card-back.webp")
    if not os.path.exists(p):
        import back; back.make()
    return image_mat("cardback", p, rough=.42)


def face(slug_, sym="sun"):
    from PIL import Image, ImageDraw
    p = os.path.join(TMP, f"face_{sym}.png"); im = Image.new("RGB", (420, 633), (226, 210, 172)); d = ImageDraw.Draw(im)
    d.rectangle([18, 18, 402, 615], outline=(120, 74, 40), width=5); d.rectangle([32, 32, 388, 601], outline=(170, 124, 70), width=2); c = (210, 300)
    if sym == "sun":
        for i in range(24):
            t = i * math.pi / 12; r1 = 150 if i % 2 == 0 else 112
            d.polygon([(c[0] + 78 * math.cos(t - .1), c[1] + 78 * math.sin(t - .1)), (c[0] + r1 * math.cos(t), c[1] + r1 * math.sin(t)), (c[0] + 78 * math.cos(t + .1), c[1] + 78 * math.sin(t + .1))], fill=(196, 92, 40))
        d.ellipse([c[0] - 74, c[1] - 74, c[0] + 74, c[1] + 74], fill=(222, 164, 62), outline=(120, 64, 30), width=5)
        for s in (-1, 1): d.arc([c[0] + s * 28 - 14, c[1] - 22, c[0] + s * 28 + 14, c[1]], 200, 340, fill=(90, 46, 22), width=5)
        d.arc([c[0] - 26, c[1] + 4, c[0] + 26, c[1] + 36], 20, 160, fill=(90, 46, 22), width=5)
    elif sym == "moon":
        d.ellipse([c[0] - 110, c[1] - 110, c[0] + 110, c[1] + 110], fill=(58, 82, 116)); d.ellipse([c[0] - 60, c[1] - 128, c[0] + 140, c[1] + 72], fill=(226, 210, 172))
    else:
        for i in range(8):
            t = i * math.pi / 4 - math.pi / 2; r1 = 140 if i % 2 == 0 else 80
            d.polygon([(c[0] + 34 * math.cos(t - .39), c[1] + 34 * math.sin(t - .39)), (c[0] + r1 * math.cos(t), c[1] + r1 * math.sin(t)), (c[0] + 34 * math.cos(t + .39), c[1] + 34 * math.sin(t + .39))], fill=(150, 50, 44), outline=(90, 30, 26))
    d.rectangle([120, 520, 300, 570], outline=(120, 74, 40), width=3); im.save(p)
    return image_mat("face_" + sym, p, rough=.45)


def steam(at, h=.16, s=1.0):
    m = bpy.data.materials.new("steam"); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    o = nt.nodes.new("ShaderNodeOutputMaterial"); v = nt.nodes.new("ShaderNodeVolumePrincipled"); n = nt.nodes.new("ShaderNodeTexNoise"); r = nt.nodes.new("ShaderNodeValToRGB"); tc = nt.nodes.new("ShaderNodeTexCoord"); mp = nt.nodes.new("ShaderNodeMapping")
    g = nt.nodes.new("ShaderNodeTexGradient"); g.gradient_type = "SPHERICAL"; mu = nt.nodes.new("ShaderNodeMath"); mu.operation = "MULTIPLY"; m2 = nt.nodes.new("ShaderNodeMath"); m2.operation = "MULTIPLY"; m2.inputs[1].default_value = 60
    mp.inputs["Scale"].default_value = (2.2, 2.2, .8); n.inputs["Scale"].default_value = 1.6; n.inputs["Detail"].default_value = 5; n.inputs["Distortion"].default_value = 1.6
    r.color_ramp.elements[0].position = .50; r.color_ramp.elements[1].position = .72
    nt.links.new(tc.outputs["Object"], mp.inputs[0]); nt.links.new(mp.outputs[0], n.inputs[0]); nt.links.new(n.outputs[0], r.inputs[0]); nt.links.new(tc.outputs["Object"], g.inputs[0])
    nt.links.new(r.outputs[0], mu.inputs[0]); nt.links.new(g.outputs[1], mu.inputs[1]); nt.links.new(mu.outputs[0], m2.inputs[0]); nt.links.new(m2.outputs[0], v.inputs["Density"]); v.inputs["Color"].default_value = (.9, .9, .95, 1); nt.links.new(v.outputs[0], o.inputs["Volume"])
    ball(1, (at[0], at[1], at[2] + h * .5), m, (.035 * s, .03 * s, h * .55), seg=24)


# ── the things you say ───────────────────────────────────────────────────
@card("pour-the-tea")
def _(el):
    stage(el, ((0, -.66, .30), (.01, 0, .115)), 32)
    teapot(at=(-.105, .02, .115), rot=(0, 34, 0), scale=.95); saucer(at=(.095, 0, .004)); cup(.7, at=(.095, 0, .012))
    tube([(.056, .018, .175), (.082, .008, .150), (.094, .002, .11), (.096, 0, .045)], .0042, tea(), taper=[1.2, 1, .85, .8]); steam((.095, 0, .07), .14)

@card("warm-the-cup")
def _(el):
    stage(el, ((0, -.52, .24), (0, 0, .05)), 28); saucer(at=(0, 0, .004)); cup(.85, at=(0, 0, .012)); steam((0, 0, .07), .17, 1.2)
    hand(.55, at=(-.115, -.03, .035), rot=(0, 60, -62), sleeve="#4a2a2a"); hand(.55, at=(.115, -.03, .035), rot=(0, -60, 62), right=-1, sleeve="#4a2a2a")

@card("take-their-coat")
def _(el):
    camera((0, -1.5, .10), (0, 0, .0), 34); world((.02, .014, .02), .5)
    sheet(3, 2.4, image_mat("wp", wallpaper(), rough=.85, bump=.25, repeat=(3 / .42, 2.4 / .63)), (0, .16, 0), (90, 0, 0), nx=1, ny=1)
    box((1.4, .03, .10), (0, .13, .40), wood(), bevel=.012)
    for x in (-.34, 0, .34): tube([(x, .11, .40), (x, .04, .385), (x, .02, .43)], .009, brass()); ball(.016, (x, .02, .44), brass())
    coat("#5b2f2a", 1.0, at=(0, .05, .41)); light("AREA", (-.9, -1.1, 1.0), 38, srgb("#ffc890"), .35, (0, 0, 0)); light("AREA", (1.1, -.2, .1), 12, srgb(EL[el]), .4, (0, 0, 0))
    lathe([(0, .10), (.075, .10), (.09, .07), (.092, .0), (.15, -.008), (.155, .0)], (.34, .0, .44), ink(), (18, 0, 8))

@card("ask-them-to-sit")
def _(el):  # a chair turned towards you, its cushion warm under the lamp
    stage(el, ((.10, -2.0, 1.15), (.0, 0, .47)), 32, key=0, rim=60, s=3.4); chair(at=(0, 0, 0), rot=(0, 0, 24)); c = mat("cushion", "#7a1624", .8, sheen=.15, bump=.4, vary=.2)
    ball(.2, (0, -.01, .485), c, (.95, .92, .24)); light("SPOT", (-.7, -1.2, 2.3), 190, srgb("#ffd09a"), .1, (0, 0, .4), 30, .8); light("AREA", (0, -1.8, .9), 16, srgb("#ffc890"), .8, (0, 0, .5))

@card("kick-the-chair-over")
def _(el):
    stage(el, ((.1, -2.3, 1.15), (.0, 0, .22)), 30, key=0, rim=80, s=3.4); chair(at=(.42, .10, .215), rot=(0, -90, 28)); light("SPOT", (-.9, -.7, 2.4), 70, srgb("#ffcfa0"), .1, (0, 0, .2), 38, .7)
    cup(0, at=(-.42, -.28, .045), rot=(0, 78, 40), scale=1.7); 
    lathe([(0, .002), (.16, .002), (.17, 0)], (-.55, -.34, .001), tea(), scale=(1.2, .6, 1), sub=0)

@card("stand-up-mid-sentence")
def _(el):  # both your hands flat on the table, and the cup that felt it
    stage(el, ((0, -.52, .52), (0, .035, .0)), 34, key=9)
    for s in (-1, 1): hand(.04, 1.5, at=(s * .125, -.045, .024), rot=(180, 0, 180 + s * -10), right=s, sleeve="#4a2430", scale=1.12)
    cup(0, at=(.02, .125, .038), rot=(0, 78, 60), scale=1.0); lathe([(0, .002), (.058, .002), (.062, 0)], (-.045, .10, .0005), tea(), scale=(1.4, .7, 1), sub=0)

@card("light-the-lamp")
def _(el):
    stage(el, ((0, -.95, .28), (0, 0, .15)), 28, key=3); oil_lamp(); tube([(.11, -.05, .006), (.165, -.075, .006)], .0022, linen()); ball(.0034, (.108, -.049, .006), ink())

@card("say-their-name")
def _(el):
    stage(el, ((0, -.5, .22), (0, 0, .03)), 26); box((.20, .012, .075), (0, 0, .042), brass(), (-18, 0, 0), .006); box((.21, .05, .012), (0, .01, .006), darkwood())
    pts = [(-.07 + .14 * i / 90, -.0105 - .0, .030 + .040 * 0) for i in range(2)]
    w = []; r = random.Random(5)
    for i in range(120):
        # a signature: loops leaning into each other, tall first and trailing off
        t = i / 119; a = t * 46; H = .021 * (1 - .75 * t) + .004; w.append((-.070 + .132 * t + H * .55 * math.sin(a), 0, .040 + H * (.5 - .5 * math.cos(a)) * (.7 + .3 * math.cos(a * .37)) + .22 * (H * .5) * math.sin(a * .5)))
    tube([(x, -.013 + (z - .042) * .32, z) for x, _, z in w] + [(.078, -.017, .036), (.03, -.0185, .031), (-.05, -.0185, .032)], .0010, ink(), poly=True); candle(at=(.155, .10, 0), h=.07)

@card("set-down-the-cloth")
def _(el):  # half opened: the far side still rolled, the hem worked in red
    stage(el, ((.02, -.62, .40), (0, .01, .015)), 32, key=8); R = .034; red = mat("floss", "#a02030", .7)
    def lay(x, y):
        z = .004 + .0025 * math.sin(x * 34 + y * 11) * math.sin(y * 29)
        if x > .07: u = (x - .07) / R; q = R * (1 - .04 * u); return (.07 + q * math.sin(u) - x, 0, z + q * (1 - math.cos(u)))
        return (0, 0, z)
    a = math.radians(-10); at = lambda x, y, up=.0025: (lambda d: ((x + d[0]) * math.cos(a) - y * math.sin(a), (x + d[0]) * math.sin(a) + y * math.cos(a), d[2] + up))(lay(x, y))
    sheet(.56, .30, linen(), (0, 0, 0), (0, 0, -10), nx=150, ny=60, f=lay, thick=.002)
    for y in (-.135, -.122, .135, .122): tube([at(-.27 + i * .0068, y) for i in range(50)], .0011, red, poly=True)
    for i in range(13):
        x = -.262 + i * .027; tube([at(x, -.105), at(x + .0135, -.085), at(x + .027, -.105)], .0012, red, poly=True); tube([at(x, .105), at(x + .0135, .085), at(x + .027, .105)], .0012, red, poly=True)
    for x in (-.268, -.256): tube([at(x, -.135 + i * .0054) for i in range(51)], .0011, red, poly=True)
    for i in range(-24, 25):
        p = at(-.28, i * .006, 0); tube([p, (p[0] - .014, p[1] + .001 * math.sin(i * 5), .002)], .0009, linen())

@card("shuffle-and-cut")
def _(el):
    stage(el, ((0, -.42, .24), (0, 0, .015)), 28, top="baize"); deck(18, at=(-.052, .0, 0), rot=(0, 0, 9)); deck(12, seed=5, at=(.052, .012, 0), rot=(0, 0, -13)); playing_card(back_mat(), bend=2, at=(.0, -.055, .012), rot=(0, 9, 48))

@card("turn-the-top-card")
def _(el):
    stage(el, ((.0, -.42, .20), (.005, 0, .030)), 28, top="baize"); deck(20, at=(-.03, 0, 0), rot=(0, 0, 6)); playing_card(face("sun", "sun"), bend=7, at=(.036, -.008, .046), rot=(14, -38, 4))

@card("stir-the-soup")
def _(el):
    stage(el, ((0, -.72, .46), (0, 0, .09)), 32); lathe([(0, 0), (.12, 0), (.145, .02), (.15, .15), (.157, .155), (.144, .155), (.137, .03), (0, .015)], m=iron()); lathe([(0, .125), (.143, .125)], m=mat("soup", "#b5641c", .25, coat=.6, vary=.4, scale=60, bump=.4), sub=0)
    for s in (-1, 1): tube([(s * .15, -.03, .13), (s * .19, -.02, .135), (s * .19, .02, .135), (s * .15, .03, .13)], .007, iron())
    tube([(.02, -.02, .11), (.10, .03, .21), (.17, .06, .31)], .007, wood()); ball(.03, (.01, -.028, .118), wood(), (1, 1, .5)); steam((-.02, .02, .14), .26, 2.8)
    for i in range(9): ball(.009, (.09 * math.cos(i * 2.4), .09 * math.sin(i * 2.4), .127), mat("carrot%d" % (i % 2), ["#d9701c", "#6f8a34"][i % 2], .4), (1, 1, .4))

@card("whatever-is-in-season")
def _(el):
    stage(el, ((0, -.66, .30), (0, 0, .07)), 30); lathe([(0, 0), (.05, 0), (.055, .01), (.12, .045), (.15, .075), (.146, .078), (.11, .05), (0, .02)], m=china())
    pear = mat("pear", "#b8a03a", .4, vary=.35, scale=14, bump=.1, sss=.2); ap = mat("apple", "#9c2a1c", .25, vary=.5, scale=12, coat=.4)
    def pr(at, rot): lathe([(0, 0), (.022, .003), (.036, .022), (.036, .042), (.022, .066), (.013, .084), (0, .092)], at, pear, rot); 
    pr((-.055, -.02, .05), (0, 18, 0)); pr((.05, .03, .055), (14, -28, 0)); pr((.105, -.12, .036), (0, 82, 24))
    for x, y, z in ((.015, -.055, .078), (-.01, .055, .082), (.075, -.035, .085)): ball(.036, (x, y, z), ap, (1, 1, .9)); tube([(x, y, z + .028), (x + .004, y, z + .045)], .0016, ink())
    for i in range(16): ball(.0095, (-.15 + .013 * (i % 5) + .005 * (i // 5), -.075 + .013 * (i // 5), .009 + .011 * (i // 7)), mat("grape", "#3a1c40", .3, coat=.4))

@card("agree-that-it-is-unfair")
def _(el):  # somebody's thumb is on it
    balance(el, 17); hand(.30, at=(.218, -.040, .172), rot=(168, -8, 248), sleeve="#33291f", scale=.86)

@card("weigh-what-they-brought")
def _(el): balance(el, 0)

def balance(el, tip):
    stage(el, ((0, -.85, .28), (0, 0, .15)), 30); lathe([(0, 0), (.07, 0), (.072, .008), (.03, .02), (.012, .035), (.009, .06), (.014, .15), (.008, .20), (.008, .27), (0, .28)], m=brass()); ball(.013, (0, 0, .285), brass())
    t = math.radians(tip); L = .145
    tube([(-L * math.cos(t), 0, .262 + L * math.sin(t)), (0, 0, .270), (L * math.cos(t), 0, .262 - L * math.sin(t))], .0052, brass())
    for s in (-1, 1):
        ex, ez = s * L * math.cos(t), .262 - s * L * math.sin(t); pz = ez - .15
        for k in range(3):
            a = k * 2.094 + .5; tube([(ex, 0, ez), (ex + .052 * math.cos(a), .052 * math.sin(a), pz + .012)], .0010, gold(), poly=True)
        lathe([(0, 0), (.035, .002), (.054, .013), (.056, .013), (.036, 0), (0, -.002)], (ex, 0, pz), brass())
        if tip:
            if s > 0:
                for i, (x, y) in enumerate(((0, 0), (.02, .012), (-.018, .014), (.004, -.02))): ball(.017, (ex + x, y, pz + .017 + .006 * (i % 2)), iron())
            else: tube([(ex - .02, 0, pz + .006), (ex, .004, pz + .008), (ex + .025, -.004, pz + .012)], .0014, linen()); shape([(.03 * math.sin(a / 12 * math.pi) * (1 if a < 13 else -1) * .3, .04 * a / 12 if a < 13 else .04 * (24 - a) / 12) for a in range(24)], .0004, linen(), (ex - .01, 0, pz + .008), (20, 30, -70), 0)
        elif s > 0: letter(at=(ex, 0, pz + .012), rot=(0, 0, 20), scale=.55)
        else: coins(5, 1, at=(ex, 0, pz + .004), scale=1.3)

@card("ask-about-the-family")
def _(el):
    stage(el, ((0, -.6, .20), (0, 0, .075)), 32)
    for i, (x, y, r, w, h) in enumerate(((-.095, .03, 14, .085, .115), (.02, .06, -3, .10, .14), (.115, .0, -20, .07, .09))):
        before = set(bpy.data.objects); gm = [gold(), brass(), wood()][i]
        for s in (-1, 1): box((.011, .012, h + .011), (s * w / 2, 0, h / 2 + .006), gm, bevel=.004); box((w + .011, .012, .011), (0, 0, h / 2 + .006 + s * h / 2), gm, bevel=.004)
        sheet(w, h, mat("sep", "#8a7350", .5, vary=.35, scale=20), (0, -.001, h / 2 + .006), (90, 0, 0), nx=1, ny=1)
        for px, sc in (((-.018, 1), (.02, .9), (.0, .6)) if i == 1 else ((0, 1.1),)):
            ball(.0115 * sc, (px, -.003, h * .60 * (.7 + .3 * sc)), mat("fc", "#c9ae82", .8), (1, .15, 1.25)); ball(.024 * sc, (px, -.002, h * .60 * (.7 + .3 * sc) - .036 * sc), ink(), (.9, .1, 1.0))
        group(new_since(before), (x, y, 0), (-10, 0, r))

@card("ask-them-why")
def _(el):
    camera((0, -.55, 0), (0, 0, 0), 26); world((0, 0, 0), 0); sheet(1, 1, mat("dp", "#33443f", .42, bump=.25, vary=.25, scale=22, coat=.25), (0, .01, 0), (90, 0, 0), nx=1, ny=1)
    out = [(.030 * math.cos(math.radians(a)), .062 + .030 * math.sin(math.radians(a))) for a in range(0, 181, 12)] + [(-.030, -.055)] + [(.030 * math.cos(math.radians(a)), -.062 + .030 * math.sin(math.radians(a))) for a in range(180, 361, 12)]
    kh = [(.0105 * math.cos(math.radians(a)), .012 + .0105 * math.sin(math.radians(a))) for a in range(-55, 236, 10)] + [(-.011, -.030), (.011, -.030)]
    shape(out, .006, brass(), (0, 0, 0), (90, 0, 0), .0025, [kh]); shape([(x * 1.05, y * 1.05) for x, y in kh], .001, mat("kl", "#fff", 1, emit="#ffc46a", power=9), (0, .004, 0), (90, 0, 0), 0)
    for z in (.078, -.080): ball(.0045, (0, -.004, z), brass(), (1, .5, 1))
    light("SPOT", (0, .0, .0), .0, to=(0, -1, 0)); light("AREA", (0, -.02, .005), .10, srgb("#ffc46a"), .02, (0, -.5, -.05)); light("AREA", (-.4, -.5, .4), 6, srgb("#ffc890"), .2, (0, 0, 0)); light("AREA", (.5, -.3, -.1), 2.5, srgb(EL[el]), .2, (0, 0, 0))

@card("ask-what-it-costs")
def _(el):
    stage(el, ((0, -.46, .24), (0, 0, .03)), 30); m = mat("leather", "#5a2f1c", .55, bump=.4, vary=.3, scale=70)
    ball(.062, (-.045, .025, .045), m, (1.05, .85, .78)); lathe([(.030, 0), (.026, .012), (.044, .034), (.040, .036), (.022, .012)], (-.045, .025, .082), m); tube([(-.045 + .027 * math.cos(a / 3), .025 + .027 * math.sin(a / 3), .094) for a in range(20)], .0026, gold())
    r = random.Random(3)
    for i in range(15): coins(1, at=(r.uniform(-.01, .12), r.uniform(-.09, .03), .001 + .0022 * (i % 3)), rot=(r.uniform(-9, 9), r.uniform(-9, 9), 0), scale=1.25)
    coins(1, at=(.075, .035, .016), rot=(78, 0, 30), scale=1.25)

@card("count-it-out-in-coins")
def _(el):
    stage(el, ((0, -.46, .22), (0, 0, .025)), 28, top="baize")
    for i, n in enumerate((3, 6, 9, 12, 15)): coins(n, 1, i, at=(-.10 + .05 * i, .035 - .012 * i, 0), scale=1.5)
    hand(.35, at=(.135, -.10, .06), rot=(180, 10, 22), sleeve="#33291f", scale=.95)

@card("ask-what-the-village-would-say")
def _(el):
    camera((0, -1.7, .75), (0, .1, .16), 34); world((.03, .045, .10), .8); sheet(6, 5, mat("ground", "#2c3a30", .95, bump=.4, vary=.3, scale=12), (0, .6, 0), nx=60, ny=60, f=lambda x, y: (0, 0, .05 * math.sin(x * 2) * math.cos(y * 1.6)))
    r = random.Random(8); wl = mat("plaster", "#8c7f6c", .9, bump=.3, vary=.2, scale=20); rf = mat("tiles", "#5e2c22", .8, bump=.6, vary=.3, scale=60); wn = mat("win", "#fff", 1, emit="#ffb64e", power=5)
    def house(x, y, a, w=.2, d=.16, h=.15):
        b = set(bpy.data.objects); box((w, d, h), (0, 0, h / 2), wl, bevel=.004)
        shape([(-w / 2 - .02, 0), (w / 2 + .02, 0), (0, .12)], d + .03, rf, (0, 0, h), (90, 0, 0), .003); box((.025, .025, .08), (w * .28, .02, h + .08), wl)
        for k in (-1, 1):
            if r.random() < .8: box((.034, .004, .045), (k * w * .25, -d / 2 - .001, h * .55), wn, bevel=0)
        group(new_since(b), (x, y, 0), (0, 0, a))
    for x, y, a in ((-.55, .1, 12), (-.28, -.06, -8), (.02, -.14, 5), (.34, -.04, -14), (.62, .14, 9), (-.42, .42, 4), (.46, .46, -6), (.16, .24, 20), (-.75, .5, 0), (.85, .55, 14)): house(x, y, a, r.uniform(.17, .24))
    box((.15, .15, .36), (-.1, .42, .18), wl, bevel=.004); lathe([(.125, 0), (0, .34)], (-.1, .42, .36), mat("slate", "#2c3440", .6, bump=.4), (0, 0, 45), n=4, sub=0); box((.3, .2, .18), (.09, .46, .09), wl); box((.03, .004, .07), (-.1, .343, .27), wn, bevel=0)
    tube([(-.1, .42, .69), (-.1, .42, .77)], .004, iron()); tube([(-.125, .42, .745), (-.075, .42, .745)], .004, iron()); light("SUN", (0, 0, 3), 1.1, srgb("#8fb4ff"), .02, (.6, .9, 0)); light("AREA", (-1.2, -1, .9), 14, srgb("#ff9f5a"), .5, (0, 0, .1)); ball(.11, (.62, 3.2, 1.05), mat("mn", "#fff", 1, emit="#fff1c8", power=2.2))

@card("ask-who-told-them-that")
def _(el):
    stage(el, ((0, -.62, .27), (0, 0, .075)), 30); b = mat("bake", "#17120f", .18, coat=.8)
    box((.17, .13, .05), (0, 0, .027), b, bevel=.02, seg=6); box((.12, .09, .04), (0, .008, .065), b, bevel=.016, seg=6); lathe([(0, 0), (.040, 0), (.042, .006), (.036, .012), (0, .012)], (0, -.045, .060), brass(), (38, 0, 0))
    for i in range(10): a = i * .55 + .3; lathe([(0, 0), (.0052, 0), (.0052, .0013), (0, .0013)], (.028 * math.cos(a), -.045 - .0076 + .022 * math.sin(a), .0705 + .0172 * math.sin(a)), ink(), (38, 0, 0), sub=0, n=20)
    for s in (-1, 1): tube([(s * .04, .01, .08), (s * .046, .01, .105)], .008, b)
    tube([(-.09, .01, .118), (-.04, .01, .132), (.04, .01, .132), (.09, .01, .118)], .0115, b)
    for s in (-1, 1): lathe([(0, 0), (.026, 0), (.028, .010), (.016, .028), (0, .03)], (s * .092, .01, .092), b, (0, s * -8, 0))
    tube([(-.085, .05, .01), (-.13, .06, .006), (-.15, 0, .006), (-.11, -.06, .006), (-.16, -.09, .006), (-.22, -.05, .006)], .0035, ink())

@card("burn-the-letter")
def _(el):
    stage(el, ((0, -.56, .28), (0, 0, .055)), 30, key=4.0); lathe([(0, 0), (.09, .002), (.12, .014), (.122, .014), (.09, -.002)], m=iron())
    letter(at=(-.005, 0, .036), rot=(12, -24, 18), seal=False)
    ch = mat("char", "#0c0806", .95, bump=.8, scale=90, emit="#ff3a08", power=.35); sheet(.045, .10, ch, (.062, .012, .072), (12, -30, 18), nx=30, ny=30, f=lambda x, y: (.008 * math.sin(y * 170), 0, .006 * math.sin(y * 90 + x * 70)), thick=.0006)
    r = random.Random(2); fm = mat("fire", "#ff7a20", 1, emit="#ff5a14", power=9); fc = mat("fireb", "#ffd070", 1, emit="#ffc050", power=20)
    for i in range(9):
        x = .045 + r.uniform(-.02, .035); y = r.uniform(-.035, .04); h = r.uniform(.045, .10)
        lathe([(0, 0), (.0085, h * .16), (.0075, h * .4), (.003, h * .8), (0, h)], (x, y, .070), fm if i % 3 else fc, (r.uniform(-10, 10), r.uniform(-8, 14), 0), n=20)
    light("POINT", (.06, 0, .15), 3.4, srgb("#ff8a3a"), .03)
    for i in range(26): ball(r.uniform(.0007, .0016), (.05 + r.uniform(-.07, .09), r.uniform(-.06, .06), .12 + r.uniform(0, .13)), fc, seg=8)

def calendar_tex(ring):
    from PIL import Image, ImageDraw, ImageFont
    p = os.path.join(TMP, "cal.png"); im = Image.new("RGB", (600, 720), (228, 214, 180)); d = ImageDraw.Draw(im); d.rectangle([0, 0, 600, 150], fill=(130, 34, 28))
    f = ImageFont.load_default(74); g = ImageFont.load_default(46); d.text((300, 75), "NOVEMBRE", fill=(236, 220, 186), font=f, anchor="mm")
    for i in range(30):
        x = 70 + (i + 1) % 7 * 77; y = 210 + (i + 1) // 7 * 98; d.text((x, y), str(i + 1), fill=(60, 34, 26) if (i + 1) % 7 != 6 else (150, 40, 30), font=g, anchor="mm")
    x = 70 + ring % 7 * 77; y = 210 + ring // 7 * 98
    for k in range(3): d.arc([x - 44 - k * 2, y - 40 + k, x + 44, y + 42 + k * 2], 20 * k, 350 + 20 * k, fill=(170, 24, 20), width=6)
    im.save(p); return image_mat("cal", p, rough=.8)

@card("check-the-date")
def _(el):
    stage(el, ((.03, -.58, .27), (.02, 0, .078)), 30); b = set(bpy.data.objects); box((.15, .010, .182), (0, .007, .091), wood(), bevel=.003); sheet(.138, .166, calendar_tex(17), (0, 0, .088), (90, 0, 0), nx=20, ny=20, f=lambda x, y: (0, 0, .7 * max(0, -y - .04) ** 1.5))
    group(new_since(b), (-.01, .03, 0), (-24, 0, 8)); tube([(.07, -.06, .005), (.17, -.035, .005)], .0045, red()); lathe([(.0045, 0), (.0012, .013), (0, .014)], (.07, -.06, .005), linen(), (0, -90, 14))

@card("make-them-promise-a-date")
def _(el):
    stage(el, ((0, -.42, .30), (0, 0, .01)), 28, top="velvet"); lathe([(0, 0), (.046, 0), (.052, .006), (.052, .012), (.047, .016), (.046, .013), (0, .013)], m=gold()); lathe([(0, .0132), (.0458, .0132)], m=mat("dial", "#efe5cc", .5), sub=0)
    for i in range(12): a = i * math.pi / 6; box((.0018 if i % 3 else .003, .007, .0006), (.038 * math.sin(a), .038 * math.cos(a), .0136), ink(), (0, 0, -math.degrees(a)), 0)
    for a, l, w in ((118, .034, .0016), (-52, .024, .0026)): t = math.radians(a); tube([(0, 0, .0148), (l * math.cos(t), l * math.sin(t), .0148)], w * .6, ink())
    ball(.0026, (0, 0, .0148), gold()); tube([(0, .05, .008), (0, .062, .008)], .006, gold()); tube([(.012 * math.cos(a / 8 * math.pi), .074 + .012 * math.sin(a / 8 * math.pi), .008) for a in range(16)], .0022, gold(), closed=True)
    pr = None
    for i in range(34):
        t = i / 33; x = .10 * math.sin(t * 5.2) + .02 + .05 * t; y = .088 - .20 * t; tube([(x + .0042 * math.cos(a / 5 * math.pi) * 1.4, y + .0042 * math.sin(a / 5 * math.pi) * .8, .004 + .0018 * math.sin(a / 5 * math.pi + i * 1.57)) for a in range(10)], .0011, gold(), closed=True)

@card("cry-a-little-with-them")
def _(el):  # held, not folded: a handkerchief that has been used
    stage(el, ((0, -.50, .36), (0, -.005, .035)), 30, key=7); hand(.42, at=(0, -.055, .022), rot=(0, 0, 0), sleeve="#2c4a55", scale=1.12); r = lambda x, y: math.sqrt(x * x + y * y)
    sheet(.24, .24, linen(), (.004, .000, .030), (0, 0, 31), nx=130, ny=130, thick=.0008, f=lambda x, y: (-x * .42 + .006 * math.sin(y * 70), -y * .42 + .006 * math.sin(x * 64), .040 * math.exp(-160 * r(x, y) ** 2) + .017 * math.sin(6 * math.atan2(y, x) + 22 * r(x, y)) * min(1, r(x, y) * 16) - .05 * max(0, r(x, y) - .10)))
    w = mat("water", "#dff0ff", .0, trans=1.0)
    for x, y, q in ((-.105, -.05, .010), (-.125, -.015, .007), (.115, -.055, .012), (.135, -.02, .006), (.095, -.085, .006)): ball(q, (x, y, .003), w, (1, 1, .6))

@card("draw-the-house-on-paper")
def _(el):
    stage(el, ((0, -.42, .33), (0, 0, .0)), 28); sheet(.24, .17, paper(), (0, 0, .004), (0, 0, -7), nx=40, ny=30, f=lambda x, y: (0, 0, .35 * x * x + .002 * math.sin(y * 30)), thick=.0005); i_ = mat("pencil", "#2a2622", .8)
    def ln(pts, w=.0008): a = math.radians(-7); q = []; [q.append((x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a), .0056 + .35 * x * x + .002 * math.sin(y * 30))) for x, y in pts]; tube(q, w, i_, poly=True)
    for pts in ([(-.05, -.05), (-.05, .02), (0, .058), (.05, .02), (.05, -.05), (-.05, -.05)], [(-.05, .02), (.05, .02)], [(-.012, -.05), (-.012, -.016), (.012, -.016), (.012, -.05)], [(-.038, -.02), (-.038, .002), (-.020, .002), (-.020, -.02), (-.038, -.02)], [(.020, -.02), (.020, .002), (.038, .002), (.038, -.02), (.020, -.02)], [(.028, .037), (.028, .062), (.038, .062), (.038, .029)], [(-.10, -.052), (-.06, -.0505), (.09, -.052)], [(.033, .066), (.040, .072), (.033, .078)]): ln(pts)
    tube([(.045, -.085, .008), (.145, -.02, .008)], .0042, mat("pb", "#a8742a", .4, coat=.3)); lathe([(.0042, 0), (.001, .012), (0, .013)], (.045, -.085, .008), wood(), (0, -90, 33))

@card("give-them-one-instruction")
def _(el):
    stage(el, ((0, -.58, .28), (.015, 0, .070)), 30); lathe([(0, 0), (.06, 0), (.062, .006), (.058, .010), (0, .010)], m=darkwood()); lathe([(.052, .012), (.050, .020), (.040, .042), (.020, .055), (0, .058)], m=gold()); lathe([(0, .058), (.006, .058), (.0065, .068), (.011, .071), (.010, .077), (0, .079)], m=gold())
    hand(.12, at=(.088, -.03, .112), rot=(180, -14, 64), sleeve="#7a2a20", scale=.86)

@card("hold-their-hand")
def _(el):
    stage(el, ((0, -.44, .30), (0, .0, .03)), 32, top="linen", key=8); hand(.25, at=(-.045, -.035, .022), rot=(0, 0, -46), sleeve="#2c4a55"); hand(.42, at=(.055, .035, .062), rot=(180, 0, 128), sleeve="#5b2f2a", right=-1)

@card("read-their-palm")
def _(el): stage(el, ((0, -.40, .34), (0, .0, .01)), 30, top="baize", key=8); hand(.10, 1.2, lines=True, at=(0, -.02, .024), rot=(0, 0, 0), sleeve="#33291f", scale=1.1); candle(at=(-.15, .12, 0), h=.05)

@card("look-at-their-hands")
def _(el): stage(el, ((0, -.44, .33), (0, .01, .0)), 32, key=8); hand(.22, at=(-.07, -.03, .024), rot=(0, 0, -24), sleeve="#40342a"); hand(.22, at=(.07, -.03, .024), rot=(0, 0, 24), sleeve="#40342a", right=-1)

@card("lay-the-stones-out")
def _(el):
    stage(el, ((0, -.44, .30), (0, .0, .0)), 30, top="baize"); r = random.Random(6)
    for j in range(3):
        for i in range(5):
            c = ["#77746c", "#4f5450", "#9a9184", "#5e4c40"][r.randrange(4)]; ball(.0165, (-.088 + i * .044, -.05 + j * .046, .009), mat("st" + c, c, .35, bump=.15, vary=.3, scale=60, coat=.25), (r.uniform(.9, 1.2), r.uniform(.8, 1.0), .58), (0, 0, r.uniform(0, 180)))

@card("let-them-say-the-worst-of-it")
def _(el):
    stage(el, ((0, -.50, .28), (0, 0, .015)), 30, top="linen"); g = glass(); lathe([(0, 0), (.026, 0), (.029, .004), (.029, .034), (.018, .044), (.016, .052), (.021, .055), (.019, .056), (.013, .050), (.015, .042), (.025, .032), (.025, .006), (0, .004)], (-.05, .035, .030), g, (0, 86, -22)); n = mat("inkwet", "#05060c", .04, coat=1)
    pts = []
    for i in range(60): a = i / 60 * 2 * math.pi; rr = .062 * (1 + .22 * math.sin(3 * a + 1) + .12 * math.sin(7 * a)); pts.append((rr * math.cos(a) * 1.35, rr * math.sin(a) * .85))
    shape(pts, .0012, n, (.055, -.02, .0052), (0, 0, 0), .001); 
    for x, y, r in ((.17, -.05, .008), (.155, .035, .005), (-.05, -.075, .006), (.10, -.095, .009), (.19, -.015, .004)): ball(r, (x, y, .005), n, (1, 1, .2))
    tube([(-.13, -.07, .01), (-.03, -.10, .012)], .0024, wood())

@card("mention-the-mother")
def _(el):
    stage(el, ((0, -.52, .26), (0, 0, .045)), 30); y = mat("yarn", "#8a3f4c", .95, sheen=.5, bump=.3, scale=300); ball(.050, (0, .01, .052), y); r = random.Random(1)
    for k in range(46):
        a, b = r.uniform(0, 6.28), r.uniform(0, 3.14); M = Matrix.Rotation(a, 3, "Z") @ Matrix.Rotation(b, 3, "X"); tube([tuple(M @ Vector((.0515 * math.cos(t / 12 * math.pi), .0515 * math.sin(t / 12 * math.pi), .004 * math.sin(t))) + Vector((0, .01, .052))) for t in range(24)], .0018, y, closed=True)
    for a, z in ((28, 0), (-24, .004)): t = math.radians(a); tube([(-.12 * math.cos(t), -.03 - .12 * math.sin(t) * .3, .020 + z), (.12 * math.cos(t), .05 + .12 * math.sin(t) * .3, .118 + z)], .0024, wood()); ball(.0055, (.12 * math.cos(t), .05 + .12 * math.sin(t) * .3, .118 + z), red())
    tube([(.045, -.02, .012), (.09, -.05, .003), (.06, -.09, .003), (.12, -.10, .003), (.18, -.06, .003)], .0019, y); sheet(.09, .08, y, (-.115, -.035, .004), (0, 0, 18), nx=60, ny=60, f=lambda x, y: (0, 0, .0022 * abs(math.sin(x * 330)) + .001 * math.sin(y * 420)))

@card("name-the-feeling")
def _(el):
    stage(el, ((0, -.44, .28), (0, 0, .012)), 28, top="linen"); cushion(.052, at=(-.02, .012, .004), rot=(0, 0, 12)); s = gold()
    r = random.Random(9)
    for x, y in ((-.045, .025), (-.02, .032), (.004, .03), (-.03, .005), (-.004, .006), (-.018, -.016)): a, b = r.uniform(-.01, .01), r.uniform(-.01, .01); tube([(x, y, .034), (x + a, y + b, .058)], .0007, iron()); ball(.0034, (x + a, y + b, .058), [red(), china(), s][r.randrange(3)])
    box((.075, .030, .0012), (.085, -.055, .006), paper(), (0, 0, -14), 0); tube([(.052, -.045, .008), (.03, -.03, .012), (.0, -.03, .03)], .0009, s)
    tube([(.062 + .046 * t / 60, -.052 - .011 * t / 60 + .0045 * math.sin(t * .75), .0075) for t in range(61)], .0007, ink(), poly=True)

@made
def cushion(s):
    """A heart stuffed with wool: the outline swept inward and up."""
    h = heart(s); n = len(h); vs, fs = [], []; rings = 14
    for top in (1, -1):
        for j in range(rings + 1):
            t = j / rings; k = 1 - t ** 1.6; z = s * .42 * math.sqrt(max(0, 1 - k ** 3.2)) * (1 if top > 0 else .35) * top
            for x, y in h: vs.append((x * k, y * k + s * .05 * t, z))
    for top in (0, 1):
        o = top * (rings + 1) * n
        for j in range(rings):
            for i in range(n): a, b = o + j * n + i, o + j * n + (i + 1) % n; fs.append((a, b, b + n, a + n) if not top else (b, a, a + n, b + n))
    me = bpy.data.meshes.new("cushion"); me.from_pydata([(x, y, z + s * .15) for x, y, z in vs], [], fs); link(me, "cushion", mat("rosevelvet", "#8e1f34", .85, sheen=.8, bump=.2, vary=.2, scale=60)); tube([(x * 1.01, y * 1.01, s * .15) for x, y in h], .0018, gold(), closed=True)

def heart(s): return [(s * 16 * math.sin(t) ** 3 / 16, s * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 16) for t in [i * 2 * math.pi / 72 for i in range(72)]]

@card("point-out-the-pattern")
def _(el):
    stage(el, ((0, -.42, .34), (0, 0, .0)), 28); box((.30, .21, .012), (0, 0, .006), mat("cork", "#9a6a3c", .95, bump=.8, vary=.4, scale=130), bevel=.003); P = [(-.11, -.05), (-.06, .055), (-.015, -.01), (.045, .06), (.07, -.035), (.12, .025), (.01, -.07)]
    for i, (x, y) in enumerate(P): tube([(x, y, .012), (x, y, .030)], .0008, iron()); ball(.0052, (x, y, .032), red() if i % 2 else gold())
    for a, b in ((0, 1), (1, 2), (2, 3), (3, 5), (5, 4), (4, 2), (4, 6), (6, 0)): tube([(*P[a], .027), (*P[b], .027)], .0009, red())
    box((.045, .032, .0008), (-.085, .008, .0128), paper(), (0, 0, 12), 0); box((.040, .030, .0008), (.095, .068, .0128), paper(), (0, 0, -9), 0); box((.034, .046, .0008), (.03, .012, .0128), mat("sep", "#8a7350", .5, vary=.35, scale=20), (0, 0, -16), 0)

@card("read-for-yourself")
def _(el):
    stage(el, ((0, -.52, .24), (0, 0, .06)), 30, top="velvet"); b = set(bpy.data.objects); mir = mat("mirror", "#ffffff", .02, metal=1)
    lathe([(0, 0), (.055, 0)], (0, 0, 0), mir, (90, 0, 0), sub=0); lathe([(.053, 0), (.055, .006), (.062, .006), (.065, -.002), (.058, -.006)], (0, 0, 0), gold(), (90, 0, 0)); tube([(0, 0, -.062), (0, 0, -.13)], .008, gold(), taper=[1.3, .8]); ball(.012, (0, 0, -.135), gold())
    group(new_since(b), (-.01, .07, .115), (-14, 8, 6)); playing_card(face("m", "moon"), at=(.0, -.055, .034), rot=(62, 0, -12)); playing_card(back_mat(), at=(.10, -.02, .003), rot=(0, 0, -34)); playing_card(back_mat(), at=(-.12, -.05, .003), rot=(0, 0, 28))

@card("say-nothing-at-all")
def _(el):
    stage(el, ((0, -.55, .22), (0, 0, .085)), 28, key=5.5); candle(h=.05, lit=False); steam((.004, 0, .115), .20, .8); ball(.0016, (.001, 0, .112), mat("ember", "#ff4a10", 1, emit="#ff4a10", power=12))

@card("sit-in-the-silence")
def _(el):
    stage(el, ((0, -.60, .22), (0, 0, .095)), 28); box((.17, .075, .022), (0, 0, .011), darkwood(), bevel=.006); box((.135, .06, .12), (0, 0, .08), wood(), bevel=.008); lathe([(0, 0), (.0675, 0), (.0675, .058), (0, .058)], (0, .029, .138), wood(), (90, 0, 0), sub=0)
    lathe([(0, 0), (.044, 0)], (0, -.0312, .118), mat("dial", "#efe5cc", .5), (90, 0, 0), sub=0); lathe([(.042, 0), (.046, .005), (.050, 0)], (0, -.031, .118), gold(), (90, 0, 0))
    for i in range(12): a = i * math.pi / 6; box((.002, .0008, .007), (.036 * math.sin(a), -.0318, .118 + .036 * math.cos(a)), ink(), (0, math.degrees(a), 0), 0)
    for a, l in ((14, .031), (-72, .021)): t = math.radians(a); tube([(0, -.033, .118), (l * math.sin(t), -.033, .118 + l * math.cos(t))], .0012, ink())
    for s in (-1, 1): lathe([(.006, 0), (.009, .005), (.006, .012), (.006, .10), (.009, .11), (.006, .115)], (s * .077, -.026, .022), gold())

@card("send-them-out-the-back-door")
def _(el):
    camera((-.25, -2.1, .95), (.05, 0, .82), 40); world((.005, .006, .012), 1); w = image_mat("wp", wallpaper(), rough=.85, bump=.25, repeat=(3, 3.4)); sheet(1.4, 2.4, w, (-1.13, .1, 1.2), (90, 0, 0), nx=1, ny=1); sheet(1.4, 2.4, w, (1.13, .1, 1.2), (90, 0, 0), nx=1, ny=1); sheet(4, 4, wood(), (0, -.8, 0), nx=1, ny=1)
    for s in (-1, 1): box((.07, .08, 1.9), (s * .44, .08, .95), wood())
    box((.95, .08, .08), (0, .08, 1.9), wood()); b = set(bpy.data.objects); box((.80, .035, 1.84), (.40, 0, .92), mat("doorpaint", "#33443f", .42, bump=.2, vary=.18, scale=22)); ball(.026, (.74, -.05, .92), brass()); ball(.026, (.74, .05, .92), brass())
    for z, h in ((.42, .55), (1.25, .75)): box((.56, .05, h), (.40, 0, z), mat("doorpaint", "#33443f"), bevel=.015)
    group(new_since(b), (-.40, .08, 0), (0, 0, 62)); sheet(5, 3, mat("dusk", "#000000", 1, emit="#2d5f9a", power=.55), (0, 3, 1.2), (90, 0, 0), nx=1, ny=1); sheet(4, 3, mat("snow", "#6f86a8", .9, bump=.4, scale=8), (0, 1.7, -.01), nx=1, ny=1); ball(.13, (.18, 2.9, 1.55), mat("mn", "#fff", 1, emit="#e8f0ff", power=3)); light("AREA", (.1, 1.6, 2.0), 70, srgb("#8fc0ff"), .5, (0, -.6, 0)); light("AREA", (-.9, -1.5, 1.6), 14, srgb("#ff9c54"), .4, (0, 0, .8))

@card("tell-them-to-go")
def _(el):
    stage(el, ((.15, -.92, .40), (0, 0, .11)), 30); m = mat("case", "#6a3c20", .5, bump=.35, vary=.25, scale=50); box((.34, .12, .22), (0, 0, .115), m, (0, 0, -14), .022, seg=6)
    b = set(bpy.data.objects)
    for x in (-.10, .10): box((.022, .126, .226), (x, 0, .115), darkwood(), bevel=.005); box((.030, .006, .020), (x, -.064, .150), brass(), bevel=.003)
    for x in (-.155, .155):
        for z in (.022, .208): box((.045, .127, .04), (x, 0, z), brass(), bevel=.010)
    tube([(-.05, 0, .228), (-.045, 0, .262), (.045, 0, .262), (.05, 0, .228)], .008, darkwood()); box((.06, .002, .035), (.0, -.0618, .10), paper(), (0, 8, 0), 0); group(new_since(b), (0, 0, 0), (0, 0, -14)); lathe([(0, .075), (.055, .075), (.068, .055), (.070, .008), (.115, 0), (.118, .006)], (.20, -.16, .004), mat("felt", "#25282e", .9, sheen=.4), (0, 0, 0))

@card("tell-them-to-have-it-out")
def _(el):
    stage(el, ((0, -.52, .36), (0, 0, .0)), 30); r = random.Random(12); n = 9; cuts = sorted(r.uniform(0, 6.28) for _ in range(n)); c = (.012, -.006)
    for i in range(n):
        a0 = cuts[i]; a1 = cuts[(i + 1) % n] + (6.283 if i == n - 1 else 0)
        if a1 - a0 < .12: continue
        pts = [c] + [(.115 * math.cos(a0 + (a1 - a0) * k / 14), .115 * math.sin(a0 + (a1 - a0) * k / 14)) for k in range(15)]; mid = (a0 + a1) / 2; g = r.uniform(.006, .026); shape(pts, .004, china(), (g * math.cos(mid), g * math.sin(mid), .007 + r.uniform(0, .004)), (r.uniform(-7, 7), r.uniform(-7, 7), r.uniform(-4, 4)), .0012)
        tube([(g * math.cos(mid) + .098 * math.cos(a0 + (a1 - a0) * k / 10), g * math.sin(mid) + .098 * math.sin(a0 + (a1 - a0) * k / 10), .0135) for k in range(1, 10)], .0012, mat("blueband", "#2b4d80", .3))
    for i in range(12): a = r.uniform(0, 6.28); d = r.uniform(.13, .20); shape([(0, 0), (.012, .003), (.005, .011)], .003, china(), (d * math.cos(a), d * math.sin(a) * .8, .004), (0, 0, r.uniform(0, 360)), .0008)


# ── the arcana: beaten gold ──────────────────────────────────────────────
def arcana(el, back=None):
    camera((0, -.60, .06), (0, 0, .0), 26); world((.03, .02, .03), .5); c = {"fire": "#4a1010", "earth": "#1c3018", "air": "#3c3010", "water": "#10264a", "none": "#2c241a"}[el]
    v = mat("vel" + el, c, .92, sheen=1.0, bump=.25, vary=.4, scale=26); sheet(1.2, .9, v, (0, .02, 0), (90, 0, 0), nx=80, ny=60, f=lambda x, y: (0, 0, .004 * math.sin(x * 26 + 2 * math.sin(y * 9)) * math.sin(y * 14)))
    light("AREA", (-.38, -.42, .42), 11, srgb("#ffd6a0"), .16, (0, 0, 0)); light("AREA", (.45, -.25, -.12), 6, srgb(EL[el]), .22, (0, 0, 0)); light("AREA", (0, -.7, .5), 4, srgb("#ffb27c"), .5, (0, 0, 0))
    for r, w in ((.124, .0022), (.117, .0010)): tube([(r * math.cos(i / 32 * math.pi), .004, r * math.sin(i / 32 * math.pi)) for i in range(64)], w, gold(), closed=True)
    for i in range(24): a = i * math.pi / 12; ball(.0024, (.1205 * math.cos(a), .003, .1205 * math.sin(a)), gold(), seg=12)

def relief(pts, d=.010, at=(0, 0), rot=0, m=None, bevel=.0035, holes=(), y=0): return shape(pts, d, m or gold(), (at[0], y, at[1]), (90, rot, 0), bevel, holes)
def disc(r, c=(0, 0), n=48): return [(c[0] + r * math.cos(i * 2 * math.pi / n), c[1] + r * math.sin(i * 2 * math.pi / n)) for i in range(n)]
def star_(n, r0, r1, rot=math.pi / 2): return [((r1 if i % 2 == 0 else r0) * math.cos(rot + i * math.pi / n), (r1 if i % 2 == 0 else r0) * math.sin(rot + i * math.pi / n)) for i in range(2 * n)]
def crescent(r, off=.42, k=.86, n=40):
    a = math.acos(max(-1, min(1, (1 + off * off - k * k) / (2 * off)))); b = math.pi - math.acos(max(-1, min(1, (k * k + off * off - 1) / (2 * k * off))))
    return [(r * math.cos(a + (2 * math.pi - 2 * a) * i / n), r * math.sin(a + (2 * math.pi - 2 * a) * i / n)) for i in range(n + 1)] + [(r * (off + k * math.cos(t)), r * k * math.sin(t)) for t in [2 * math.pi - b - (2 * math.pi - 2 * b) * i / n for i in range(n + 1)]]
def wire(pts, r=.003, y=-.008, closed=False, m=None): return tube([(x, y, z) for x, z in pts], r, m or gold(), closed=closed)
def bead(x, z, r=.005, y=-.008, m=None): return ball(r, (x, y, z), m or gold(), (1, .7, 1), seg=20)
def rays(n, r0, r1, w, r2=None):
    for i in range(n): a = i * 2 * math.pi / n; R = r1 if i % 2 == 0 or r2 is None else r2; relief([(r0 * math.cos(a - w), r0 * math.sin(a - w)), (R * math.cos(a), R * math.sin(a)), (r0 * math.cos(a + w), r0 * math.sin(a + w))], .006, bevel=.0018)
def crown(at=(0, 0), s=1.0, m=None):
    pts = [(-.045, -.02), (-.055, .035), (-.030, .008), (-.018, .042), (0, .010), (.018, .042), (.030, .008), (.055, .035), (.045, -.02)]; relief([(x * s, y * s) for x, y in pts], .012, at); 
    for x, y in ((-.055, .038), (-.018, .046), (.018, .046), (.055, .038)): bead(at[0] + x * s, at[1] + y * s, .0055 * s)
    for x in (-.028, 0, .028): bead(at[0] + x * s, at[1] - .008 * s, .0055 * s, -.011, m or mat("ruby", "#c01028", .05, coat=1, sss=.2))

@card("the-sun")
def _(el):
    arcana(el); rays(24, .048, .100, .10, .076); relief(disc(.048), .016, bevel=.006)
    for s in (-1, 1): wire([(s * .018 - .009, .012), (s * .018, .017), (s * .018 + .009, .012)], .0016, -.015); wire([(s * .018 - .007, .004), (s * .018, .001), (s * .018 + .007, .004)], .0012, -.015)
    wire([(0, .006), (-.004, -.008), (.003, -.009)], .0015, -.016); wire([(-.014, -.018), (0, -.025), (.014, -.018)], .0018, -.015)
@card("the-moon")
def _(el):
    arcana(el); relief([(-x, y) for x, y in crescent(.076)], .014, (.012, 0), bevel=.005); wire([(-.026, .018), (-.036, .010), (-.034, .0), (-.042, -.006), (-.034, -.012), (-.036, -.022)], .0016, -.013); bead(-.044, .018, .0032, -.012)
    for x, y, r in ((.045, .03, .015), (.066, -.028, .011), (.024, -.042, .008), (.030, .068, .007)): relief(star_(4, r * .32, r), .005, (x, y), bevel=.001)
    for i in range(6): a = -.9 + i * .36; bead(.020 + .03 * math.sin(a * 2), -.075 - .004 * (i % 2), .0028)
@card("the-star")
def _(el):
    arcana(el); relief(star_(8, .036, .092), .012, bevel=.004); relief(star_(8, .016, .046, math.pi / 2 + math.pi / 8), .010, bevel=.003, y=-.010); bead(0, 0, .009, -.018)
    for i in range(7): a = i * 2 * math.pi / 7 + .5; relief(star_(4, .003, .0095), .004, (.103 * math.cos(a) * .98, .103 * math.sin(a) * .98), bevel=.0008)
@card("the-world")
def _(el):
    arcana(el); lv = gold()
    for i in range(34):
        a = i * 2 * math.pi / 34; R = .092; t = a + (.65 if i % 2 else -.65) + math.pi / 2; relief([(.0165 * math.cos(k / 16 * 2 * math.pi), .0055 * math.sin(k / 16 * 2 * math.pi)) for k in range(16)], .003, (R * math.cos(a), R * math.sin(a)), -math.degrees(t), bevel=.001)
    ball(.050, (0, .012, 0), mat("lapis", "#123a78", .25, coat=.6, vary=.3, scale=30)); 
    for t in (-60, -20, 20, 60): r = math.radians(t); wire([(.0505 * math.sin(r) * math.cos(k / 10 * math.pi - math.pi / 2), .0505 * math.sin(k / 10 * math.pi - math.pi / 2)) for k in range(11)], .0011, -.0385 * math.cos(r) + .010)
    for z in (-.026, 0, .026): q = math.sqrt(.0505 ** 2 - z * z); tube([(q * math.cos(math.pi + k / 12 * math.pi), .012 + q * math.sin(math.pi + k / 12 * math.pi), z) for k in range(13)], .0011, gold())
@card("the-chariot")
def _(el):
    arcana(el); relief(disc(.056), .010, holes=[disc(.044)], bevel=.003); relief(disc(.013), .018, bevel=.004)
    for i in range(8): a = i * math.pi / 4; wire([(.010 * math.cos(a), .010 * math.sin(a)), (.047 * math.cos(a), .047 * math.sin(a))], .0032, 0)
    for s in (-1, 1):
        for k in range(5): a = .72 - k * .24; L = .066 - k * .007; x, y = s * (.050 + .002 * k), .012 - k * .012; q = [(0, -.004), (L * .5, -.0075), (L, 0), (L * .5, .0065), (0, .004)]; relief([(x + s * (u * math.cos(a) - v * math.sin(a)), y + u * math.sin(a) + v * math.cos(a)) for u, v in q], .005, bevel=.0015, y=.003 - .001 * k)
@card("the-devil")
def _(el):
    arcana(el)
    relief([(0, -.075), (.022, -.045), (.030, -.010), (.040, .012), (.022, .024), (0, .030), (-.022, .024), (-.040, .012), (-.030, -.010), (-.022, -.045)], .016, bevel=.006)
    for s in (-1, 1):
        tube([(s * .014, -.002, .024), (s * .030, -.006, .062), (s * .070, -.004, .078), (s * .088, 0, .050), (s * .072, 0, .034)], .0095, gold(), taper=[1.2, 1.1, .85, .5, .2]); relief([(s * .036, .014), (s * .082, .008), (s * .050, -.006)], .006, bevel=.002); bead(s * .014, .002, .0055, -.013, mat("ruby", "#ff2010", .1, emit="#ff2a10", power=2.5)); bead(s * .006, -.044, .0026, -.014, ink())
    tube([(0, -.014, .024), (0, -.017, -.030)], .003, gold())
    for i in range(9): x = -.064 + i * .016; relief(disc(.0095, n=20), .003, (x, -.090 + .010 * abs(i - 4) / 4 * 1.2), 0, iron(), .0012, [disc(.0058, n=20)], -.002 * (i % 2))
@card("the-emperor")
def _(el):
    arcana(el); crown((0, .030), 1.25); wire([(-.058, -.085), (.030, .0 - .02)], .0050, 0); wire([(.058, -.085), (-.030, -.02)], .0050, 0); bead(.034, -.016, .010, 0); bead(-.034, -.016, .010, 0); relief([(-.034 - .004, -.016 + .008), (-.034 + .004, -.016 + .008), (-.030, .0), (-.038, .0)], .006); box((.11, .012, .012), (0, 0, -.092), gold())
@card("the-empress")
def _(el):
    arcana(el); relief(disc(.030, (0, .014)), .010, holes=[disc(.019, (0, .014))], bevel=.003); box((.010, .012, .050), (0, 0, -.040), gold(), bevel=.003); box((.036, .012, .010), (0, 0, -.040), gold(), bevel=.003); crown((0, .068), .62)
    for s in (-1, 1):
        wire([(s * .018, -.088), (s * .060, -.050), (s * .072, .020)], .0018, 0)
        for k in range(8): t = k / 7; x = s * (.052 + .022 * t - .0 * t); z = -.050 + .085 * t; relief([(.010 * math.cos(i / 6 * math.pi), .0040 * math.sin(i / 6 * math.pi)) for i in range(12)], .004, (x + s * .006, z), -s * 52, bevel=.0012); relief([(.010 * math.cos(i / 6 * math.pi), .0040 * math.sin(i / 6 * math.pi)) for i in range(12)], .004, (x - s * .007, z), s * -112, bevel=.0012)
@card("the-fool")
def _(el):
    arcana(el); tube([(-.078, -.010, -.080), (.0, -.014, .0), (.062, -.008, .062)], .0048, wood()); ball(.034, (.056, -.018, .022), red(), (1, .7, .95)); r = random.Random(2)
    for i in range(9): bead(.056 + r.uniform(-.022, .022), .022 + r.uniform(-.022, .020), .0032, -.0415, linen())
    tube([(.052, -.012, .050), (.058, -.020, .062), (.070, -.014, .070), (.088, -.010, .058)], .0055, red(), taper=[1, 1.2, .9, .3]); relief(star_(4, .005, .016), .004, (-.050, .050), bevel=.001); relief(star_(4, .003, .010), .004, (-.074, .012), bevel=.001)
    tube([(-.040, -.02, -.050), (-.018, -.02, -.062), (.010, -.02, -.052), (.036, -.02, -.066)], .0016, linen())
@card("the-hermit")
def _(el):
    arcana(el); fr = brass(); g = mat("lglass", "#ffd890", .1, emit="#ffae48", power=3.2)
    for z in (-.052, .024): lathe([(0, 0), (.036, 0), (.040, .004), (.036, .009), (0, .009)], (0, -.02, z), fr, n=6, sub=0)
    lathe([(.036, 0), (.012, .026), (.010, .034), (0, .034)], (0, -.02, .033), fr, n=6, sub=0); tube([(.012 * math.cos(i / 6 * math.pi), -.02, .078 + .012 * math.sin(i / 6 * math.pi)) for i in range(12)], .0022, fr, closed=True); lathe([(.026, -.043), (.026, .024)], (0, -.02, 0), glass(), n=6, sub=0)
    for i in range(6): a = i * math.pi / 3; tube([(.032 * math.cos(a), -.02 + .032 * math.sin(a), -.046), (.032 * math.cos(a), -.02 + .032 * math.sin(a), .026)], .0022, fr)
    ball(.011, (0, -.02, -.014), g, (.7, .7, 1.7)); light("POINT", (0, -.02, -.010), 1.2, srgb("#ffb050"), .01); rays(0, 0, 0, 0)
    for i in range(12): a = i * math.pi / 6 + .26; relief([(.074 * math.cos(a - .03), .074 * math.sin(a - .03)), (.098 * math.cos(a), .098 * math.sin(a)), (.074 * math.cos(a + .03), .074 * math.sin(a + .03))], .004, bevel=.001)
@card("the-hierophant")
def _(el):
    arcana(el)
    for s in (-1, 1):
        b = set(bpy.data.objects); tube([(0, 0, -.070), (0, 0, .040)], .0048, gold())
        for c in ((0, .062), (-.013, .046), (.013, .046)): relief(disc(.0125, c, 24), .006, holes=[disc(.0065, c, 24)], bevel=.0018)
        relief([(.003, -.068), (.030, -.068), (.030, -.050), (.022, -.050), (.022, -.058), (.016, -.058), (.016, -.044), (.003, -.044)], .006, bevel=.0015); group(new_since(b), (0, -.004 * s, 0), (0, 38 * s, 0), (s, 1, 1))
    relief([(-.020, .058), (-.013, .092), (0, .102), (.013, .092), (.020, .058)], .008, bevel=.003, y=.002)
@card("the-high-priestess")
def _(el):
    arcana(el)
    for s, m in ((-1, ink()), (1, china())): lathe([(.017, 0), (.017, .008), (.012, .013), (.011, .10), (.016, .107), (.017, .115)], (s * .070, -.004, -.058), m); ball(.008, (s * .070, -.004, .064), gold())
    c = crescent(.040, .5, .9); relief([(y, -x - .0) for x, y in c], .010, (0, .016), bevel=.004); relief(disc(.018), .012, (0, .026), bevel=.005, m=mat("pearl", "#e8ecf6", .15, coat=1, sss=.4)); sheet(.052, .044, paper(), (0, -.012, -.050), (72, 0, 0), nx=20, ny=8, f=lambda x, y: (0, 0, -.006 * math.cos(x * 60))); 
    for z in (-.040, -.048, -.056): wire([(-.018, z), (.018, z)], .0006, -.0205 + (z + .048) * .3, m=ink())
@card("the-lovers")
def _(el):
    arcana(el); r = mat("rose", "#d88a6a", .22, metal=1)
    for s, m in ((-1, gold()), (1, r)):
        ps = []
        for i in range(48): t = i / 24 * math.pi; x = s * .026 + .042 * math.cos(t); z = -.006 + .042 * math.sin(t); ps.append((x, -.006 - .006 * s * math.sin(t * 1 + (0 if s > 0 else math.pi)) , z))
        tube(ps, .0062, m, closed=True)
    relief(heart(.019), .010, (0, .066), bevel=.004, m=mat("ruby", "#c01028", .08, coat=1, sss=.2)); 
    for s in (-1, 1): wire([(s * .020, .072), (s * .045, .082), (s * .062, .070)], .0018, 0); bead(s * .064, .068, .0036, 0)
@card("the-magician")
def _(el):
    arcana(el); wire([(.036 * math.cos(t) / (1 + math.sin(t) ** 2) * 1.25, .068 + .036 * math.sin(t) * math.cos(t) / (1 + math.sin(t) ** 2) * 1.35) for t in [i / 24 * math.pi for i in range(48)]], .0034, 0, True)
    wire([(0, .040), (0, -.082)], .0046, 0); bead(0, .042, .0085, 0); bead(0, -.084, .0065, 0)
    lathe([(0, 0), (.013, 0), (.004, .008), (.004, .016), (.014, .026), (.016, .042), (.014, .042), (.011, .028), (0, .02)], (-.052, -.004, .000), gold()); relief([(-.003, -.030), (-.003, .016), (0, .024), (.003, .016), (.003, -.030)], .004, (.052, .016), bevel=.001); relief([(-.012, -.032), (.012, -.032), (.012, -.028), (-.012, -.028)], .005, (.052, .016), bevel=.001); wire([(.052, -.016), (.052, -.028)], .0026, 0)
    relief(disc(.017), .006, (-.050, -.050), bevel=.002); relief(star_(5, .005, .0125), .004, (-.050, -.050), bevel=.001, y=-.006); wire([(.036, -.072), (.066, -.034)], .0042, 0, m=wood()); wire([(.058, -.046), (.068, -.048)], .002, 0, m=mat("leaf", "#5f9a3c", .5)); bead(.070, -.048, .004, 0, mat("leaf", "#5f9a3c", .5))
@card("judgement")
def _(el):
    arcana(el); lathe([(.0042, 0), (.0046, .085), (.008, .105), (.018, .122), (.032, .130), (.031, .131), (.016, .124), (.006, .106)], (.056, -.012, .052), gold(), (0, 228, 0)); lathe([(.0042, 0), (.008, -.004), (.008, -.007), (0, -.006)], (.056, -.012, .052), gold(), (0, 228, 0)); sheet(.046, .046, linen(), (.030, -.016, -.004), (90, -42, 0), nx=30, ny=30, f=lambda x, y: (0, 0, .005 * math.sin(x * 150 + y * 40)), thick=.0008)
    for x, z, w in ((.030, -.004, .034),): box((w, .002, .007), (x, -.0225, z), red(), (0, 42, 0), 0); box((.007, .002, w), (x, -.0225, z), red(), (0, 42, 0), 0)
    for k in range(3): R = .030 + k * .014; wire([(-.050 + R * math.cos(math.radians(a)), -.040 + R * math.sin(math.radians(a))) for a in range(188, 264, 12)], .0018, 0)
    for s, h in ((-.070, .030), (-.046, .044), (-.020, .036)): pass
    relief(star_(4, .005, .017), .004, (-.050, .058), bevel=.001); relief(star_(4, .003, .010), .004, (-.080, .020), bevel=.001)
@card("strength")
def _(el):
    arcana(el)
    for i in range(18): a = i * math.pi / 9; L = .082 if i % 2 else .072; tube([(.034 * math.cos(a), .002, .034 * math.sin(a)), (.056 * math.cos(a + .14), -.004, .056 * math.sin(a + .14)), (L * math.cos(a + .02), 0, L * math.sin(a + .02))], .0095, gold(), taper=[1.3, 1.1, .25])
    relief([(.036 * math.cos(t) * (1 - .10 * math.sin(t)), .038 * math.sin(t)) for t in [i / 24 * math.pi for i in range(48)]], .020, bevel=.008, y=-.006)
    for s in (-1, 1): bead(s * .015, .010, .0048, -.024, mat("amber", "#ff9a20", .1, emit="#ff8a10", power=1.2)); wire([(s * .006, .018), (s * .016, .021), (s * .026, .014)], .0028, -.022); ball(.0125, (s * .009, -.022, -.016), gold(), (1, .6, .85)); ball(.011, (s * .030, -.008, .032), gold(), (1, .6, 1))
    relief([(-.009, .000), (.009, .000), (.003, -.010), (-.003, -.010)], .006, bevel=.002, y=-.030, m=darkwood()); wire([(0, -.010), (0, -.020)], .0014, -.032, m=darkwood()); wire([(-.014, -.026), (0, -.022), (.014, -.026)], .0014, -.029, m=darkwood())
    wire([(.030 * math.cos(t) / (1 + math.sin(t) ** 2) , .100 + .026 * math.sin(t) * math.cos(t) / (1 + math.sin(t) ** 2)) for t in [i / 24 * math.pi for i in range(48)]], .0022, -.004, True)


def elements():
    d = json.load(open(os.path.join(ROOT, "godot/data/base/art_manifest.json")))["assets"]
    return {k[5:]: v.get("element") or "none" for k, v in d.items() if k.startswith("card/")}


# The example mod's card, and its picture, live in the mod (Art._from_a_pack()).
MODDED = {"warm-the-cup": ("water", "godot/mods_example/example_mod/art/card")}


def main():
    from PIL import Image
    els = elements(); want = [a for a in sys.argv[1:] if not a.startswith("--")] or sorted(els) + sorted(MODDED)
    missing = [s for s in els if s not in SCENE]
    if missing: print("NO SCENE FOR", missing)
    out = os.path.join(OUT, "card") if not DRAFT else os.path.join(TMP, "card"); os.makedirs(out, exist_ok=True)
    for slug in want:
        if slug not in SCENE: continue
        reset(384 if DRAFT else 768, 288 if DRAFT else 576, 20 if DRAFT else 64)
        try: SCENE[slug][0](MODDED[slug][0] if slug in MODDED else els.get(slug, "none"))
        except Exception as e:
            import traceback; print("FAILED", slug); traceback.print_exc(); continue
        png = render(os.path.join(TMP, slug + ".png")); im = Image.open(png).convert("RGB")
        a = np.asarray(im, float) / 255; a = a ** 2.2 * 1.25; a = (a * (2.51 * a + .03)) / (a * (2.43 * a + .59) + .14)
        im = Image.fromarray((np.clip(a, 0, 1) ** (1 / 2.2) * 255).astype("uint8")); to = os.path.join(ROOT, MODDED[slug][1]) if slug in MODDED and not DRAFT else out; os.makedirs(to, exist_ok=True); im.save(os.path.join(to, slug + ".webp"), quality=90, method=6); print("wrote", slug, flush=True)

if __name__ == "__main__": main()
