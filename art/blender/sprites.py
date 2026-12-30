"""What comes and goes on the table: the reader's cup as it empties, and
everything a laid card turns into. Rendered IN the parlour (room.view_table),
under its lamp and through its camera, with the room itself hidden from the
lens, so each one lands with its own shadow at the right size.

    python sprites.py [name ...]

Writes assets/art/prop/<id>.webp and assets/art/room/cup_<n>.webp, and adds
each one's place to layout.json under `sprites`: [x, y, w, h] from its spot, in
the 16:9 frame."""
import sys, json, random
import room
from room import *

SPOT = {}

@made
def ash():
    r = random.Random(3); g = mat("ashm", "#4a4540", .95, bump=.8, vary=.5, scale=90)
    sheet(.13, .09, g, (0, 0, .002), nx=60, ny=50, f=lambda x, y: (0, 0, max(0, .012 * (1 - (x / .055) ** 2 - (y / .036) ** 2)) + .0016 * math.sin(x * 210) * math.sin(y * 180) - .003))
    for i in range(16): a = r.uniform(0, 6.3); d = r.uniform(.02, .06); sheet(r.uniform(.006, .016), r.uniform(.005, .012), mat("char2", "#120d0a", .9), (d * math.cos(a), d * .7 * math.sin(a), .007), (r.uniform(-30, 30), r.uniform(-30, 30), r.uniform(0, 180)), nx=4, ny=4, thick=.0006)
    sheet(.034, .026, paper(), (.018, .006, .013), (18, -12, 30), nx=10, ny=10, f=lambda x, y: (0, 0, 9 * x * x), thick=.0005)

@made
def linen_cloth():
    sheet(.34, .25, linen(), (0, 0, .004), (0, 0, -9), nx=110, ny=80, f=lambda x, y: (0, 0, .0016 * math.sin(x * 55 + 2 * math.sin(y * 31)) + .0022 * math.exp(-(x / .008) ** 2) + .0022 * math.exp(-(y / .007) ** 2)), thick=.0014)
    a = math.radians(-9)
    for i in range(110):
        t = i / 110 * 1.18; x, y = ((-.17 + t, -.125) if t < .34 else (.17, -.125 + t - .34) if t < .59 else (.17 - (t - .59), .125) if t < .93 else (-.17, .125 - (t - .93))); lathe([(.0046, 0), (.0066, .001), (.0046, .002)], (x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a), .004), linen(), sub=0, n=14)

@made
def stones():
    r = random.Random(6)
    for i in range(5): c = ["#77746c", "#4f5450", "#9a9184", "#5e4c40", "#6a6f78"][i]; ball(.0165, (-.088 + i * .044, .006 * (i % 2), .009), mat("st" + c, c, .35, bump=.15, vary=.3, scale=60, coat=.25), (r.uniform(.9, 1.2), r.uniform(.8, 1.0), .58), (0, 0, r.uniform(0, 180)))

@made
def house():
    sheet(.17, .13, paper(), (0, 0, .004), (0, 0, 8), nx=30, ny=24, f=lambda x, y: (0, 0, .4 * x * x + .0015 * math.sin(y * 40)), thick=.0005); i_ = mat("pencil", "#2a2622", .8); a = math.radians(8)
    for pts in ([(-.04, -.04), (-.04, .014), (0, .044), (.04, .014), (.04, -.04), (-.04, -.04)], [(-.04, .014), (.04, .014)], [(-.009, -.04), (-.009, -.014), (.009, -.014), (.009, -.04)], [(-.030, -.016), (-.030, .002), (-.016, .002), (-.016, -.016), (-.030, -.016)], [(-.07, -.0415), (.07, -.041)]):
        tube([(x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a), .0056 + .4 * x * x + .0015 * math.sin(y * 40)) for x, y in pts], .0009, i_, poly=True)

@made
def money():
    r = random.Random(3)
    for i, n in enumerate((4, 2, 1)): coins(n, 1, i, at=(-.03 + i * .034, .008 - i * .014, .001), scale=1.35)

@made
def their_cup(): saucer(); cup(.9, at=(0, 0, .009), handle=-1)

HUNG = {"their_coat"}

def clean(im, soft=.09):
    """No edge to the shadow. The catcher darkens the cloth a little everywhere,
    so a crop of it was a faint square round the cup: take off what is left at
    the border, and let the last of the shadow fade before it gets there."""
    from PIL import Image
    a = np.array(im.convert("RGBA"), float); al = a[..., 3] / 255; h, w = al.shape
    rim = np.concatenate([al[0], al[-1], al[:, 0], al[:, -1]]); e = np.percentile(rim, 80)
    y, x = np.mgrid[0:h, 0:w]; d = np.minimum(np.minimum(x, w - 1 - x) / w, np.minimum(y, h - 1 - y) / h) / soft; f = np.clip(d, 0, 1); f = f * f * (3 - 2 * f)
    out = np.clip((al - e) / (1 - e), 0, 1) if e < .6 else al
    a[..., 3] = 255 * np.where(al > .97, out, out * f); return Image.fromarray(a.astype("uint8"))


def main():
    from PIL import Image
    reset(64, 64, 80); passes = view_table(); bpy.context.view_layer.update()
    s = bpy.context.scene; s.render.film_transparent = True; s.render.image_settings.color_mode = "RGBA"
    s.render.use_border = True; s.render.use_crop_to_border = True
    room_ = [o for o in bpy.data.objects if o.type in ("MESH", "CURVE")]
    for o in room_: o.visible_camera = False
    for o in room_:
        if o.name.startswith("cloth") or o.name.startswith("saucer"): o.visible_camera = True; o.is_shadow_catcher = True
    for n, make in passes.items(): make()
    L = LAYOUT["spots"]; lay = json.load(open(os.path.join(OUT, "room", "layout.json"))); lay.setdefault("sprites", {})
    pos = {"their_side": (.02, .34), "middle": (.10, .12), "beside": (.30, .10), "left": (-.14, .16), "front": (.14, -.06)}
    cup_at = (.235, .30, .015); hook = None
    jobs = {"cup_%d" % i: (lambda i=i: cup(i / 4, at=cup_at), cup_at, .085, .115) for i in range(5)}
    jobs |= {"their_cup": (lambda: their_cup(at=(*pos["their_side"], .006)), (*pos["their_side"], .01), .10, .12), "cloth": (lambda: linen_cloth(at=(*pos["middle"], .005)), (*pos["middle"], .01), .23, .16),
        "coins": (lambda: money(at=(*pos["beside"], .005)), (*pos["beside"], .01), .09, .08), "stones": (lambda: stones(at=(*pos["left"], .005)), (*pos["left"], .01), .13, .07),
        "ash": (lambda: ash(at=(*pos["front"], .005)), (*pos["front"], .01), .10, .08), "house": (lambda: house(at=(*pos["middle"], .005)), (*pos["middle"], .01), .12, .10)}
    hx, hy, hz = 1.66 - .20, room.WALL_Y - .12, .24
    jobs["their_coat"] = (lambda: (coat("#5a3226", .80, at=(hx, hy + .02, hz - .01), scale=.82), light("AREA", (hx - .5, hy - 1.2, .6), 5, srgb("#ffc08a"), .5, (hx, hy, -.2))), (hx, hy, hz), .34, .95)
    want = sys.argv[1:] or list(jobs)
    W, H = s.render.resolution_x, s.render.resolution_y
    for name in want:
        make, base, half_w, tall = jobs[name]
        # What catches this one's shadow. The saucer is the cup's alone: it was left
        # in for all of them and drew itself across the coins and the cloth. A coat on
        # a dark wall needs none, and taking the dark out afterwards took half the coat.
        for o in room_:
            if o.name.startswith("saucer"): o.hide_render = not name.startswith("cup_")
            if o.name.startswith("cloth"): o.visible_camera = name not in HUNG
        before = set(bpy.data.objects); make(); bx, by = to_safe(base)
        l, _ = to_safe((base[0] - half_w, base[1], base[2])); r, _ = to_safe((base[0] + half_w, base[1], base[2]))
        if name in HUNG: t = by - .02; b = to_safe((base[0], base[1], base[2] - tall))[1]
        else: t = to_safe((base[0], base[1], base[2] + tall))[1]; b = to_safe((base[0], base[1] - half_w * 1.0, base[2]))[1] + .012
        full = lambda x, y: ((x - .5) / OVER_W + .5, (1 - y) / OVER_H)
        s.render.border_min_x, s.render.border_max_y = full(l, t); s.render.border_max_x, s.render.border_min_y = full(r, b)
        png = render(os.path.join(TMP, name + ".png")); im = Image.open(png).convert("RGBA"); a = np.asarray(im, float) / 255
        c = a[..., :3] ** 2.2; c = (c * (2.51 * c + .03)) / (c * (2.43 * c + .59) + .14); a[..., :3] = np.clip(c, 0, 1) ** (1 / 2.2)
        im = clean(Image.fromarray((a * 255).astype("uint8"))); d = "room" if name.startswith("cup_") else "prop"; os.makedirs(os.path.join(OUT, d), exist_ok=True)
        im.save(os.path.join(OUT, d, name.replace("their_", "their-") + ".webp"), quality=92, method=6)
        lay["sprites"][name] = [round(l - bx, 4), round(t - by, 4), round(r - l, 4), round(b - t, 4)]; print("wrote", name, im.size, flush=True)
        for o in list(bpy.data.objects):
            if o not in before: bpy.data.objects.remove(o)
    json.dump(lay, open(os.path.join(OUT, "room", "layout.json"), "w"), indent=1, sort_keys=True)

if __name__ == "__main__": main()
