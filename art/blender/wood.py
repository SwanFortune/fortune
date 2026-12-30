"""What the panels and the buttons are cut from: a plank of old walnut, waxed. Grey
round a mean of one half, and it repeats, so any size of panel is cut from it; the
colour is the panel's own (assets/shaders/wood.gdshader). Writes
assets/art/ui/wood.webp."""
import os, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as gf, map_coordinates as mc
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(os.path.dirname(os.path.dirname(HERE)), "godot/assets/art/ui")
W, H = 1024, 512; r = np.random.default_rng(23)
def n(*s): a = gf(r.normal(0, 1, (H, W)), s, mode="wrap"); return a / a.std()
yy, xx = np.mgrid[0:H, 0:W].astype(float)
bend = 9 * n(26, 150) + 2 * n(8, 60)
rings = np.sin(2 * np.pi * (yy + bend * 1.6) * 14 / H + 1.3 * n(20, 200))          # the year rings, bent
def flow(a): return mc(a, [yy + bend, xx], order=1, mode="grid-wrap")
fibre = flow(n(.7, 26)); streak = flow(n(3.2, 120)); pore = np.clip(flow(n(.55, 7)) - 1.5, 0, 2)
v = .5 + .040 * rings + .045 * fibre + .060 * streak + .030 * n(60, 200) - .10 * pore
v += .5 - v.mean()
Image.fromarray((np.clip(v, 0, 1) * 255).astype("uint8")).convert("RGB").save(os.path.join(OUT, "wood.webp"), quality=90, method=6)
