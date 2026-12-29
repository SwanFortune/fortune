"""The Minitel, face on, for the screen that is one (scenes/MinitelScreen.gd).
Its tube is dark: the game prints on it. Writes assets/art/room/minitel_front.webp
and, in layout.json, where the glass is in it."""
import json
from lib import *
from PIL import Image
from bpy_extras.object_utils import world_to_camera_view
reset(1160, 1040, 96, True); minitel(False, rot=(0, 0, 0))
MATS["screen"].node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 0
for l in list(MATS["screen"].node_tree.links):
    if l.to_socket.name == "Base Color": MATS["screen"].node_tree.links.remove(l)
b = MATS["screen"].node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (.004, .012, .007, 1); b.inputs["Coat Weight"].default_value = 1; b.inputs["Roughness"].default_value = .25
camera((0, -1.75, .42), (0, -.05, .118), 11.2)
light("AREA", (-.7, -.9, 1.1), 26, srgb("#ffc890"), .4, (0, 0, .1)); light("AREA", (.9, -.2, .5), 9, srgb("#7fb4e8"), .4, (0, 0, .15)); light("AREA", (0, -1.6, .2), 3.5, srgb("#ffb27c"), .8, (0, 0, .1)); light("AREA", (0, -.42, .30), .30, srgb("#63f08a"), .12, (0, -.14, 0)); world((.03, .022, .02), 1)
# No lamp seen in the glass: the game prints there.
for o in bpy.data.objects:
    if o.type == "LIGHT": o.visible_glossy = False
    elif o.type == "MESH" and o.dimensions.z < .035 and o.dimensions.x < .005 and o.location.z > .2: o.hide_render = True  # the vents belong on top
im = Image.open(render(os.path.join(TMP, "mfront.png"))).convert("RGBA"); a = np.asarray(im, float) / 255; c = a[..., :3] ** 2.2 * 1.1; a[..., :3] = np.clip((c * (2.51 * c + .03)) / (c * (2.43 * c + .59) + .14), 0, 1) ** (1 / 2.2)
bx = Image.fromarray((a * 255).astype("uint8")); box_ = bx.getbbox(); bx = bx.crop(box_); os.makedirs(os.path.join(OUT, "room"), exist_ok=True); bx.save(os.path.join(OUT, "room", "minitel_front.webp"), quality=93, method=6)
bpy.context.view_layer.update(); s = bpy.context.scene; o = [x for x in bpy.data.objects if x.name.startswith("minitel_screen")][0]
q = [world_to_camera_view(s, s.camera, o.matrix_world @ Vector(v)) for v in o.bound_box]; xs = [p.x * 1160 - box_[0] for p in q]; ys = [(1 - p.y) * 1040 - box_[1] for p in q]; W, H = bx.size
p = os.path.join(OUT, "room", "layout.json"); L = json.load(open(p)); L["minitel_front"] = {"size": [W, H], "glass": [round(min(xs) / W, 4), round(min(ys) / H, 4), round((max(xs) - min(xs)) / W, 4), round((max(ys) - min(ys)) / H, 4)]}; json.dump(L, open(p, "w"), indent=1, sort_keys=True); print(L["minitel_front"])
