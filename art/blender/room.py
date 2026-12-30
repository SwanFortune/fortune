"""The parlour, from the three places the game stands in it.

    python room.py [table|door|wall ...] [--draft]

Each view is rendered once PER LIGHT — the lamp, the cold from outside, the
machine's glow — because the game adds them back together itself and moves
each one: the lamp breathes, the tube flickers, a knock lets the cold in
(godot/assets/shaders/room.gdshader). Writes assets/art/room/<view>_<light>.webp
and assets/art/room/layout.json: where every thing a hand can go to ended up,
projected through this camera, so nothing in the game repeats a measurement.

THE FRAME IS BIGGER THAN THE SCREEN. The game's own 16:9 frame is the bottom
middle of the picture; a wider window shows more at the sides and a taller one
more above (OVER_W, OVER_H)."""
import sys, json
from lib import *
from bpy_extras.object_utils import world_to_camera_view

OVER_W, OVER_H = 1.35, 1.3334
DRAFT = "--draft" in sys.argv
SAFE = (640, 360) if DRAFT else (1920, 1080)
SAMPLES = 24 if DRAFT else 110
FLOOR = -.76
WALL_Y = 1.75
LAYOUT = {}


def frame(at, to, hfov):
    w, h = round(SAFE[0] * OVER_W), round(SAFE[1] * OVER_H)
    s = bpy.context.scene; s.render.resolution_x = w; s.render.resolution_y = h
    full = 2 * math.degrees(math.atan(OVER_W * math.tan(math.radians(hfov) / 2)))
    return camera(at, to, full, (0, (h - SAFE[1]) / 2 / w))


def to_safe(p):
    """A world point in the 16:9 frame: 0..1 across, 0..1 down."""
    s = bpy.context.scene; bpy.context.view_layer.update()
    v = world_to_camera_view(s, s.camera, Vector(p))
    x = (v.x - .5) * OVER_W + .5; y = 1 - v.y * OVER_H
    return [round(x, 4), round(y, 4)]


def rect_of(points):
    q = [to_safe(p) for p in points]; xs = [a[0] for a in q]; ys = [a[1] for a in q]
    return [min(xs), min(ys), round(max(xs) - min(xs), 4), round(max(ys) - min(ys), 4)]


def corners(o):
    bpy.context.view_layer.update()
    return [o.matrix_world @ Vector(c) for c in o.bound_box]


def wall(x0=-4, x1=4, y=None, top=2.2):
    y = y or WALL_Y
    wp = image_mat("wallpaper", wallpaper(), rough=.85, bump=.25, sheen=.15, repeat=((x1 - x0) / .42, (top + .02) / .63))
    sheet(x1 - x0, top + .02, wp, ((x0 + x1) / 2, y, FLOOR + .74 + (top + .02) / 2), (90, 0, 0), nx=2, ny=2)
    dw = darkwood()
    # the panelling below the paper, down to the floor
    box((x1 - x0, .03, .70), ((x0 + x1) / 2, y - .005, FLOOR + .35), dw, bevel=0)
    x = x0 + .2
    while x < x1:
        box((.40, .014, .46), (x, y - .026, FLOOR + .36), dw, bevel=.008); box((.33, .014, .39), (x, y - .032, FLOOR + .36), dw, bevel=.006); x += .47
    box((x1 - x0, .055, .035), ((x0 + x1) / 2, y - .02, FLOOR + .72), wood(), bevel=.012)
    box((x1 - x0, .045, .12), ((x0 + x1) / 2, y - .03, FLOOR + .06), wood(), bevel=.015)


def floor():
    for i in range(34):
        box((.17, 5.2, .02), (-2.9 + i * .174, -.5, FLOOR - .01 + .001 * (i % 3)), wood(), bevel=.002, seg=1, rot=(0, 0, 0))


def door(x, w=.86, h=1.98):
    """Returns the leaf's four front corners."""
    y = WALL_Y - .045
    dw = mat("doorpaint", "#33443f", .42, bump=.2, vary=.18, scale=22, coat=.25); z0 = FLOOR + .012
    for sx in (-1, 1): box((.10, .07, h + .06), (x + sx * (w / 2 + .05), y - .02, z0 + h / 2 + .03), wood(), bevel=.014)
    box((w + .24, .08, .11), (x, y - .02, z0 + h + .06), wood(), bevel=.016); box((w + .30, .10, .03), (x, y - .025, z0 + h + .13), wood(), bevel=.01)
    box((w, .035, h), (x, y - .012, z0 + h / 2), dw, bevel=.004, name="leaf")
    for px in (-1, 1):
        for z, ph in ((.34, .44), (1.04, .70), (1.70, .34)):
            cx = x + px * w * .235
            box((w * .36, .016, ph), (cx, y - .032, z0 + z), dw, bevel=.012); box((w * .29, .018, ph - .07), (cx, y - .038, z0 + z), dw, bevel=.014)
    kx = x - w / 2 + .065; kz = z0 + .98
    box((.045, .012, .20), (kx, y - .034, kz), brass(), bevel=.006); lathe([(0, 0), (.011, 0), (.010, .03), (.024, .04), (.028, .055), (.022, .068), (0, .072)], (kx, y - .038, kz + .03), brass(), (90, 0, 0), name="knob")
    lathe([(0, 0), (.005, 0), (.005, .006), (0, .006)], (kx, y - .041, kz - .05), ink(), (90, 0, 0), sub=0)
    return [(x + sx * w / 2, y - .04, zz) for sx in (-1, 1) for zz in (z0, z0 + h)]


def hooks(x, z=.86, n=3):
    y = WALL_Y
    box((.62, .022, .085), (x, y - .02, z), wood(), bevel=.01)
    out = []
    for i in range(n):
        hx = x + (i - (n - 1) / 2) * .20
        tube([(hx, y - .03, z), (hx, y - .085, z - .012), (hx, y - .10, z + .03)], .006, brass()); ball(.011, (hx, y - .10, z + .036), brass()); out.append((hx, y - .10, z + .02))
    return out


def window(x, z=.62, w=.62, h=1.0):
    """Night in it. The glass is a flat dark blue the shader rains on."""
    y = WALL_Y
    sky = mat("night", "#0c1826", .15, emit="#27506e", power=.55)
    sheet(w, h, sky, (x, y - .012, z), (90, 0, 0), nx=1, ny=1, name="glass")
    f = mat("sash", "#5b4a38", .5, bump=.2, vary=.2, scale=20)
    for sx in (-1, 1): box((.055, .05, h + .1), (x + sx * w / 2, y - .02, z), f, bevel=.01)
    for zz in (z - h / 2, z + h / 2): box((w + .1, .05, .055), (x, y - .02, zz), f, bevel=.01)
    box((.025, .03, h), (x, y - .025, z), f, bevel=.005)
    for k in (-1, 1): box((w, .03, .022), (x, y - .025, z + k * h / 6), f, bevel=.005)
    box((w + .22, .14, .03), (x, y - .06, z - h / 2 - .04), wood(), bevel=.01)
    cur = velvet()
    for s in (-1, 1):
        def fold(px, py, s=s):
            t = (py + .62) / 1.24; pinch = .45 + .55 * abs(t - .35) ** .7 * 1.35
            return (px * (pinch - 1) + s * .05 * (1 - pinch), 0, .028 * math.sin(px * 95) * (.6 + .4 * t))
        sheet(.36, 1.26, cur, (x + s * (w / 2 + .05), y - .09, z + .02), (90, 0, 0), nx=140, ny=40, f=fold)
        tube([(x + s * (w / 2 - .06), y - .13, z - .19), (x + s * (w / 2 + .05), y - .15, z - .20), (x + s * (w / 2 + .15), y - .10, z - .17)], .012, gold())
    tube([(x - w / 2 - .28, y - .10, z + .66), (x + w / 2 + .28, y - .10, z + .66)], .014, brass())
    for s in (-1, 1): ball(.028, (x + s * (w / 2 + .29), y - .10, z + .66), brass())
    return [(x + sx * w / 2, y - .012, z + sz * h / 2) for sx in (-1, 1) for sz in (-1, 1)]


def frame_pic(x, z, w=.2, h=.26, seed=0):
    y = WALL_Y
    for sx in (-1, 1): box((.022, .02, h + .02), (x + sx * w / 2, y - .015, z), gold(), bevel=.007)
    for sz in (-1, 1): box((w + .02, .02, .022), (x, y - .015, z + sz * h / 2), gold(), bevel=.007)
    sheet(w, h, mat("sepia%d" % seed, "#6e5638", .5, vary=.5, scale=9 + seed), (x, y - .008, z), (90, 0, 0), nx=1, ny=1)
    ball(.034, (x, y - .008, z + .03), mat("sit", "#c0a47c", .8), (1, .1, 1.25)); ball(.07, (x, y - .008, z - .09), ink(), (1, .06, .8))


def hanging_lamp(x, y, z):
    """The lamp over the table: silk, fringed, hung low enough to be seen."""
    silk = mat("silk", "#8a3a24", .8, sss=.2, emit="#ff7a34", power=1.1, bump=.2, scale=200)
    lathe([(.045, .15), (.10, .12), (.165, .05), (.20, -.005)], (x, y, z), silk, n=96)
    for i in range(12):
        a = i * math.pi / 6; tube([(x + r * math.cos(a), y + r * math.sin(a), z + h) for r, h in ((.046, .152), (.101, .122), (.166, .052), (.202, -.004))], .0025, gold())
    n = 150
    for i in range(n):
        a = 2 * math.pi * i / n; L = .045 + .006 * math.sin(i * 7.7)
        tube([(x + .2 * math.cos(a), y + .2 * math.sin(a), z - .004), (x + .2 * math.cos(a), y + .2 * math.sin(a), z - L)], .0016, gold(), poly=True)
    tube([(x, y, z + .15), (x, y, z + 2)], .005, brass()); ball(.03, (x, y, z + .16), brass())
    ball(.03, (x, y, z + .035), mat("bulb", "#ffffff", .5, emit="#ffd9a0", power=14))


def outgrowth():
    """WHAT THE MINITEL HAS STARTED. It stood on the cloth like something put there;
    now it has been there a while. Roots go out over the baize, behind the pile of cards
    and never as far as the cup, with a thread of sap in them; moss where they fork; and
    two or three of its mushrooms have come up where nobody planted them, on the books
    and at the foot of the candle."""
    rnd = random.Random(11)
    barks = [root_(), mat("root2", "#3a2a20", .42, coat=.3, bump=.7, vary=.45, scale=70)]
    def run(x, y, a, r, n, turn, deep=0):
        pts = []
        for i in range(n):
            pts.append((x, y, .004 + r * (.55 + .5 * math.sin(i * .9 + a))))
            a += turn + rnd.uniform(-.24, .24); x += .017 * math.cos(a); y += .017 * math.sin(a)
            if abs(x - .44) < .085 and abs(y - .06) < .11: a += .5 if y > .06 else -.5
            if i > 2 and deep < 2 and rnd.random() < .22: run(x, y, a + rnd.choice((-1, 1)) * rnd.uniform(.5, .9), r * .62, max(4, (n - i) * 2 // 3), -turn, deep + 1)
        if len(pts) < 4: return
        thin = [1.2 - 1.12 * i / (len(pts) - 1) for i in range(len(pts))]
        tube(pts, r, rnd.choice(barks), "creeper", taper=thin)
        if deep < 1:
            k = len(pts) * 2 // 3  # a thread, and it gives out before the root does
            if k > 3: tube([(px, py - r * .5 * t, pz + r * t * .80) for (px, py, pz), t in zip(pts[:k], thin)], r * .085, sap(), "sap", taper=[1 - .85 * i / (k - 1) for i in range(k)])
        ex, ey, _ = pts[len(pts) // 3]
        for _i in range(9): ball(rnd.uniform(.003, .007), (ex + rnd.gauss(0, .012), ey + rnd.gauss(0, .010), .005), moss(), (1, 1, .55), seg=10, name="moss")
    for x, y, a, r, n, turn in ((.70, .24, 2.95, .0125, 18, .015), (.69, .17, 3.25, .0095, 13, -.02), (.71, .31, 2.6, .0088, 13, .03),
            (.735, .055, 3.5, .0085, 12, .05), (.98, .16, -.2, .0105, 9, -.05), (.96, .02, -.7, .0080, 8, .02), (.86, .38, 1.9, .0070, 9, .06)): run(x, y, a, r, n, turn)
    for at, h, r, lean in (((.625, .245, .006), .030, .014, (-.005, -.004)), ((.605, .232, .006), .018, .009, (.004, -.003)), ((.655, .10, .006), .016, .008, (-.004, -.003)),
            ((.52, .29, .006), .013, .007, (.003, -.002)), ((-.725, .27, .066), .022, .011, (.004, -.004)), ((-.705, .262, .066), .012, .007, (.004, -.002)), ((-.255, .435, .006), .016, .008, (.004, -.003)), ((-.243, .428, .006), .009, .005, (.003, -.002))): toadstool(at, h, r, lean)


# ── the three views ──────────────────────────────────────────────────────
def view_table():
    # THE BACK WALL IS SUNK. From a chair, a table this deep hides a real door up
    # to its knob, and the door is one of the things a hand goes to. The floor it
    # stands on is never seen, so the wall is set lower and further off, and the
    # whole door, its coat and the window come over the far edge of the cloth.
    global FLOOR, WALL_Y
    FLOOR, WALL_Y = -1.42, 2.5
    frame((0, -1.32, .53), (0, .0, .035), 72)
    wall(-6, 6, y=WALL_Y, top=2.6); floor()
    leaf = door(.80, w=.80); hk = hooks(1.66, z=.22, n=3)
    c = coat(at=(hk[1][0], hk[1][1] + .02, hk[1][2] - .01), scale=.95)
    glass_ = window(-.38, z=.16, w=.66, h=.92)
    frame_pic(.28, .16, .2, .26, seed=0)
    frame_pic(-1.45, .16, .28, .36, seed=2); frame_pic(-1.95, .22, .22, .22, seed=1)
    # the table, and the cloth over it
    tw, td = 2.30, 1.55; ty = -.15
    box((tw, td, .035), (0, ty, -.022), wood(), bevel=.01)
    for sx in (-1, 1): lathe([(.05, FLOOR), (.03, FLOOR + .1), (.055, FLOOR + .3), (.03, FLOOR + .5), (.05, -.04)], (sx * 1.0, ty + .5, 0), wood())
    cw, cd = 1.98, 1.50
    cl = image_mat("cloth", table_cloth((cw, cd)), rough=.95, bump=.2, sheen=.35)
    sheet(cw, cd, cl, (0, ty - .045, .002), nx=160, ny=120, f=lambda x, y: (0, 0, .0022 + .0016 * math.sin(x * 9 + y * 5) * math.sin(y * 7) + .001 * math.sin(x * 31)), name="cloth")
    for i in range(150):
        x = -cw / 2 + cw * i / 149
        tube([(x, ty - .045 + cd / 2, .004), (x + .003 * math.sin(i), ty - .02 + cd / 2, .003)], .0022, gold(), poly=True)
    mt = minitel(at=(.83, .22, .004), rot=(0, 0, -21), scale=1.05)
    sc = saucer(at=(.235, .30, .006)) 
    LAYOUT["cup_base"] = to_safe((.235, .30, .012)); LAYOUT["cup_scale"] = round(abs(to_safe((.285, .30, .012))[0] - to_safe((.185, .30, .012))[0]), 5)
    candle(at=(-.30, .47, .004), h=.10, lit=False)
    book(at=(-.80, .32, .004), rot=(0, 0, 14)); book(m=mat("bk2", "#23413a", .7, bump=.2), at=(-.79, .325, .034), rot=(0, 0, 4), scale=.9)
    outgrowth()
    hanging_lamp(.0, .50, .47)
    bpy.context.view_layer.update()
    body = [o for o in bpy.data.objects if o.name.startswith("minitel_body")][0]; scr = [o for o in bpy.data.objects if o.name.startswith("minitel_screen")][0]
    LAYOUT.update({"door": rect_of(leaf), "minitel": rect_of(corners(body)), "minitel_screen": rect_of(corners(scr)),
        "window": rect_of(glass_), "hook": to_safe(hk[0]), "hook_scale": round(abs(to_safe((hk[0][0], hk[0][1], hk[0][2] - .9))[1] - to_safe(hk[0])[1]), 4),
        "lamp": to_safe((0, .50, .47)), "wick": to_safe((-.30, .47, .166)), "table_far": to_safe((0, ty + td / 2, 0))[1],
        # The pile of cards the hand is dealt from, turned a little on the cloth:
        # its four corners on the table, and how far one centimetre of cards rises.
        "deck_quad": [to_safe((.44 + x * math.cos(.2) - y * math.sin(.2), .06 + x * math.sin(.2) + y * math.cos(.2), .006)) for x, y in ((-.052, .078), (.052, .078), (.052, -.078), (-.052, -.078))],
        "deck_up": round(to_safe((.44, .06, .006))[1] - to_safe((.44, .06, .016))[1], 5),
        "metre": round((to_safe((.285, .30, .012))[0] - to_safe((.185, .30, .012))[0]) * 10, 4),
        "spots": {k: to_safe((*p, .01)) for k, p in {"deck": (.44, .06), "their_side": (.02, .34), "middle": (.10, .12), "beside": (.30, .10), "left": (-.14, .16), "front": (.14, -.06), "lamp": (0, .22)}.items()} | {"hook": to_safe(hk[0])}})
    return {"lamp": lambda: (light("POINT", (0, .50, .50), 30, srgb("#ffc08a"), .05), light("SPOT", (0, .30, 1.5), 60, srgb("#ffcfa0"), .15, (0, -.02, 0), 66, .95), light("AREA", (0, -1.2, 1.9), 60, srgb("#ffb27c"), 1.4, (0, 2.4, 0))),
        "cold": lambda: (light("AREA", (-.38, WALL_Y - .16, .25), 16, srgb("#6fa8dc"), .6, (-.25, 0, 0)), light("AREA", (.80, WALL_Y - .11, FLOOR + .02), 1.2, srgb("#8fb4e0"), .5, (.80, .6, FLOOR))),
        "glow": lambda: (light("AREA", (.78, .10, .17), .55, srgb("#4fe6a0"), .15, (.5, -.6, .02)),)}


def view_door():
    global FLOOR, WALL_Y
    FLOOR, WALL_Y = -.76, 1.75
    frame((-.35, -2.0, .62), (.12, 1.75, .36), 52)
    wall(-4.5, 4.5); floor()
    leaf = door(.62, w=.86); hk = hooks(1.62, z=.92)
    coat(at=(hk[1][0], hk[1][1] + .02, hk[1][2] - .01), scale=.98)
    frame_pic(-.22, .82, .24, .30, seed=0); frame_pic(-.22, .42, .17, .17, seed=1); frame_pic(-.62, .70, .28, .22, seed=2)
    box((.95, .34, .04), (-1.75, WALL_Y - .2, .04), wood(), bevel=.012)
    for z in (-.30, -.52): box((.9, .32, .2), (-1.75, WALL_Y - .2, z), darkwood(), bevel=.01); 
    for x in (-1.95, -1.55): ball(.014, (x, WALL_Y - .37, -.30), brass()); ball(.014, (x, WALL_Y - .37, -.52), brass())
    oil_lamp(at=(-1.62, WALL_Y - .2, .06), scale=1.25); teapot(at=(-1.95, WALL_Y - .2, .06))
    # the bench, an umbrella, wet boots
    box((.5, .26, .035), (-.45, WALL_Y - .22, FLOOR + .44), wood(), bevel=.01)
    for x in (-.64, -.26): box((.035, .22, .43), (x, WALL_Y - .22, FLOOR + .21), wood())
    tube([(1.16, WALL_Y - .10, FLOOR), (1.13, WALL_Y - .055, FLOOR + .72)], .022, ink(), taper=[.2, 1]); tube([(1.13, WALL_Y - .055, FLOOR + .70), (1.128, WALL_Y - .05, FLOOR + .84), (1.10, WALL_Y - .07, FLOOR + .87), (1.075, WALL_Y - .09, FLOOR + .83)], .008, wood())
    rug = image_mat("rug", rug_tex(), rough=.95, bump=.3, sheen=.3)
    sheet(1.5, 1.0, rug, (.58, .85, FLOOR + .012), nx=40, ny=30, f=lambda x, y: (0, 0, .003 * math.sin(x * 14) * math.sin(y * 9)))
    LAYOUT.update({"door_leaf": rect_of(leaf)})
    return {"lamp": lambda: (light("POINT", (-1.62, WALL_Y - .2, .32), 22, srgb("#ffb878"), .04), light("AREA", (-.3, -2.0, 1.7), 170, srgb("#ffbd86"), 1.0, (.4, 1.6, 0))),
        "cold": lambda: (light("AREA", (.62, WALL_Y - .12, FLOOR + .012), 5, srgb("#8fc0f0"), .72, (.62, .4, FLOOR)),)}


def rug_tex():
    from PIL import Image, ImageDraw
    p = os.path.join(TMP, "rug.png"); im = Image.new("RGB", (1200, 800), (92, 30, 28)); d = ImageDraw.Draw(im)
    for o, c, w in ((20, (180, 140, 90), 10), (46, (32, 46, 60), 34), (92, (180, 140, 90), 6)): d.rectangle([o, o, 1200 - o, 800 - o], outline=c, width=w)
    for i in range(7):
        s = 300 - i * 42; d.polygon([(600 - s * 1.5, 400), (600, 400 - s), (600 + s * 1.5, 400), (600, 400 + s)], fill=[(32, 46, 60), (180, 140, 90), (120, 44, 34)][i % 3])
    for x in range(120, 1100, 60):
        for y in (66, 734): d.regular_polygon((x, y, 13), 4, fill=(180, 140, 90))
    im.save(p); return p


def view_wall():
    global FLOOR, WALL_Y
    FLOOR, WALL_Y = -.76, 1.75
    frame((0, -2.0, .55), (0, 1.75, .42), 50)
    wall(-4.5, 4.5); floor()
    box((9, .06, .04), (0, WALL_Y - .02, 1.42), wood(), bevel=.012)
    return {"lamp": lambda: (light("AREA", (.4, -1.4, 2.3), 120, srgb("#ffb884"), .8, (.3, 1.7, .3)), light("POINT", (2.35, 1.35, .95), 7, srgb("#ffb066"), .05)),
        "cold": lambda: (light("AREA", (-3.2, .4, 1.2), 26, srgb("#6fa8dc"), 1.0, (-1.2, 1.7, .4)),)}


EMITTERS = {"lamp": ["silk", "bulb", "opaline", "flame"], "cold": ["night"], "glow": ["screen", "led", "sap", "capglow"]}

def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")] or ["table", "door", "wall"]
    from PIL import Image
    out = os.path.join(OUT, "room") if not DRAFT else TMP; os.makedirs(out, exist_ok=True)
    lp = os.path.join(out, "layout.json")
    if os.path.exists(lp): LAYOUT.update(json.load(open(lp)))
    for v in want:
        reset(64, 64, SAMPLES)
        passes = globals()["view_" + v]()
        power = {}
        for ms in EMITTERS.values():
            for n in ms:
                if n in MATS: power[n] = MATS[n].node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value
        stray = [o for o in bpy.data.objects if o.type == "LIGHT"]
        for name, make in passes.items():
            for n, p in power.items(): MATS[n].node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = p if n in EMITTERS[name] else 0
            for o in stray: o.hide_render = True
            ls = make(); png = os.path.join(TMP, f"{v}_{name}.png"); render(png)
            for o in ls: bpy.data.objects.remove(o)
            im = Image.open(png).convert("RGB"); im.save(os.path.join(out, f"{v}_{name}.webp"), quality=92, method=6); print("wrote", v, name, im.size, flush=True)
        json.dump(LAYOUT, open(lp, "w"), indent=1, sort_keys=True)

if __name__ == "__main__": main()
