"""The stock the cards are printed on: old ivory, darker at the edge, with a
fibre in it. One sheet for every card; the game rules its border in the card's
element (scenes/UIKit.gd, card_face()). Writes assets/art/ui/paper.webp."""
import os, numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter as gf
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(os.path.dirname(os.path.dirname(HERE)), "godot/assets/art/ui")
W, H = 366, 552; r = np.random.default_rng(11)
def n(s): a = gf(r.normal(0, 1, (H, W)), s); return a / a.std()
yy, xx = np.mgrid[0:H, 0:W]; d = np.minimum(np.minimum(xx, W - 1 - xx), np.minimum(yy, H - 1 - yy))
edge = np.exp(-d / 22.0) * (1 + .35 * n(9)); fibre = gf(r.normal(0, 1, (H, W)), (.5, 5)); fibre /= fibre.std()
v = 1 + .018 * n(30) + .012 * n(4) + .012 * fibre - .20 * np.clip(edge, 0, 1.2)
fox = np.clip(n(7) - 2.1, 0, 1) * .10
c = np.array([232, 218, 184])[None, None] * v[..., None] * (1 - fox[..., None] * np.array([.5, 1, 1.6]))
al = Image.new("L", (W * 4, H * 4), 0); ImageDraw.Draw(al).rounded_rectangle([0, 0, W * 4 - 1, H * 4 - 1], 21 * 4, fill=255)
im = Image.fromarray(np.clip(c, 0, 255).astype("uint8")).convert("RGBA"); im.putalpha(al.resize((W, H), Image.LANCZOS)); im.save(os.path.join(OUT, "paper.webp"), quality=95, method=6)
