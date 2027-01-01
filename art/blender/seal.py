"""A blob of sealing wax with the mark of a coin pressed into it, for a card's
price. Writes assets/art/ui/seal.webp."""
from lib import *
from PIL import Image
reset(256, 256, 96, True); camera((0, 0, 1), (0, 0, 0), 8.4); r = random.Random(4); w = mat("wax_red", "#8a1220", .28, coat=.5, sss=.15, bump=.08, scale=40)
R = [.052 + .0045 * math.sin(3 * a + .6) + .003 * math.sin(7 * a) + .002 * math.sin(11 * a + 2) for a in [i * 2 * math.pi / 160 for i in range(160)]]
prof = [(0, .0060), (.55, .0060), (.63, .0062), (.66, .0095), (.72, .0125), (.82, .0130), (.93, .0095), (.99, .0040), (1.0, 0)]; vs, fs = [], []
for k, z in prof:
    for i in range(160): a = i * 2 * math.pi / 160; q = R[i] if k > .7 else .052 + (R[i] - .052) * max(0, (k - .6) / .4); vs.append((k * q * math.cos(a), k * q * math.sin(a), z))
for j in range(len(prof) - 1):
    for i in range(160): i2 = (i + 1) % 160; fs.append((j * 160 + i, (j + 1) * 160 + i, (j + 1) * 160 + i2, j * 160 + i2))
me = bpy.data.meshes.new("seal"); me.from_pydata(vs, [], fs); o = link(me, "seal", w); m = o.modifiers.new("s", "SUBSURF"); m.levels = m.render_levels = 2
for i in range(40): a = i * math.pi / 20; ball(.0011, (.0305 * math.cos(a), .0305 * math.sin(a), .0062), w, seg=10)
light("AREA", (-.25, .28, .30), 3.2, srgb("#ffe2c0"), .10, (0, 0, 0)); light("AREA", (.3, -.25, .25), .8, srgb("#ffb080"), .2, (0, 0, 0)); world((.05, .035, .03), 1)
im = Image.open(render(os.path.join(TMP, "seal.png"))).convert("RGBA").resize((128, 128), Image.LANCZOS); im.save(os.path.join(OUT, "ui", "seal.webp"), quality=95, method=6)
