"""The Minitel, face on, for the screen that is one (scenes/MinitelScreen.gd).

    python minitel.py [--draft]

Its glass is dark: the game prints on it. Two pictures, because the game moves
the second: assets/art/room/minitel_front.webp is the machine under the lamp,
and minitel_glow.webp is only what shines on it (the sap, the caps), on black, to
be added back at whatever strength it is breathing. layout.json gets where the
glass is."""
import json, sys
from lib import *
from PIL import Image
from bpy_extras.object_utils import world_to_camera_view
DRAFT = "--draft" in sys.argv
W0, H0 = (580, 520) if DRAFT else (1160, 1040)
SHINES = {"sap": 2.2, "capglow": .7}
reset(W0, H0, 24 if DRAFT else 110, True); minitel(False, rot=(0, 0, 0))
node = lambda n: MATS[n].node_tree.nodes["Principled BSDF"]
for l in list(MATS["screen"].node_tree.links):
    if l.to_socket.name in ("Base Color", "Emission Color"): MATS["screen"].node_tree.links.remove(l)
b = node("screen"); b.inputs["Emission Strength"].default_value = 0; b.inputs["Base Color"].default_value = (.003, .012, .010, 1); b.inputs["Specular IOR Level"].default_value = 0; b.inputs["Roughness"].default_value = 1  # no lamp seen in it: the game prints there
camera((0, -1.75, .42), (0, -.05, .148), 13.6)
lamps = [light("AREA", (-.7, -.9, 1.1), 30, srgb("#ffd2a0"), .25, (0, 0, .1)), light("AREA", (.9, -.2, .5), 16, srgb("#7fa8e8"), .4, (0, 0, .15)), light("AREA", (0, -1.6, .2), 5.0, srgb("#ffb27c"), .8, (0, 0, .1)), light("AREA", (0, -.42, .30), .30, srgb("#46f0a0"), .12, (0, -.14, 0))]
tone = lambda c: np.clip((c * (2.51 * c + .03)) / (c * (2.43 * c + .59) + .14), 0, 1) ** (1 / 2.2)
room = os.path.join(OUT, "room") if not DRAFT else TMP; os.makedirs(room, exist_ok=True)

world((.03, .022, .02), 1)
for n, p in SHINES.items(): node(n).inputs["Emission Strength"].default_value = p * .25
a = np.asarray(Image.open(render(os.path.join(TMP, "mfront.png"))).convert("RGBA"), float) / 255
a = a.copy(); a[..., :3] = tone(a[..., :3] ** 2.2 * 1.1)
im = Image.fromarray((a * 255).astype("uint8")); cut = im.getbbox(); im = im.crop(cut); im.save(os.path.join(room, "minitel_front.webp"), quality=93, method=6)

world((0, 0, 0), 0)
for o in lamps: o.hide_render = True
for n, p in SHINES.items(): node(n).inputs["Emission Strength"].default_value = p
node("led").inputs["Emission Strength"].default_value = 0
g = np.asarray(Image.open(render(os.path.join(TMP, "mglow.png"))).convert("RGBA"), float) / 255
g = tone((g[..., :3] * g[..., 3:]) ** 2.2 * 1.1)
Image.fromarray((g * 255).astype("uint8")).crop(cut).save(os.path.join(room, "minitel_glow.webp"), quality=90, method=6)

bpy.context.view_layer.update(); s = bpy.context.scene; o = [x for x in bpy.data.objects if x.name.startswith("minitel_screen")][0]
q = [world_to_camera_view(s, s.camera, o.matrix_world @ Vector(v)) for v in o.bound_box]; xs = [p.x * W0 - cut[0] for p in q]; ys = [(1 - p.y) * H0 - cut[1] for p in q]; W, H = im.size
found = {"size": [W, H], "glass": [round(min(xs) / W, 4), round(min(ys) / H, 4), round((max(xs) - min(xs)) / W, 4), round((max(ys) - min(ys)) / H, 4)]}
print(found)
if not DRAFT:
    p = os.path.join(room, "layout.json"); L = json.load(open(p)); L["minitel_front"] = found; json.dump(L, open(p, "w"), indent=1, sort_keys=True)
