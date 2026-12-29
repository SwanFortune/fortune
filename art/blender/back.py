"""The back of every card: wine lacquer, a gold rule, and the moon in the wheel
of the twelve signs. Drawn, not rendered, at the manifest's 488x736."""
import math, os
from PIL import Image, ImageDraw, ImageFilter
import numpy as np
from glyphs import ZODIAC
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(os.path.dirname(os.path.dirname(HERE)), "godot/assets/art/ui")

def make():
    os.makedirs(OUT, exist_ok=True); K = 3; W, H = 488 * K, 736 * K; g = Image.new("L", (W, H), 0); d = ImageDraw.Draw(g); cx, cy = W / 2, H / 2
    def ring(r, w): d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=255, width=w)
    for o, w in ((20, 5), (30, 2), (50, 2)): o *= K; d.rounded_rectangle([o, o, W - o, H - o], 16 * K, outline=255, width=w * K)
    for i in range(int((W - 120 * K) / (14 * K)) + 1):
        for y in (40 * K, H - 40 * K): x = 60 * K + i * 14 * K; d.regular_polygon((x, y, 3.4 * K), 4, fill=200)
    for i in range(int((H - 120 * K) / (14 * K)) + 1):
        for x in (40 * K, W - 40 * K): y = 60 * K + i * 14 * K; d.regular_polygon((x, y, 3.4 * K), 4, fill=200)
    R = 168 * K
    for r, w in ((R, 4), (R - 7 * K, 1), (R - 46 * K, 3), (R - 52 * K, 1)): ring(r, w * K)
    for i in range(12):
        t = i * math.pi / 6; d.line([cx + (R - 46 * K) * math.cos(t), cy + (R - 46 * K) * math.sin(t), cx + (R - 7 * K) * math.cos(t), cy + (R - 7 * K) * math.sin(t)], fill=255, width=2 * K)
        t += math.pi / 12; q = (R - 26 * K); s = 11.5 * K
        for ln in ZODIAC[i]: d.line([(cx + q * math.cos(t) + x * s, cy + q * math.sin(t) + y * s) for x, y in ln], fill=235, width=int(2.4 * K), joint="curve")
    for i in range(24):
        t = i * math.pi / 12; r0, r1 = 70 * K, (106 if i % 2 == 0 else 88) * K; d.polygon([(cx + r0 * math.cos(t - .06), cy + r0 * math.sin(t - .06)), (cx + r1 * math.cos(t), cy + r1 * math.sin(t)), (cx + r0 * math.cos(t + .06), cy + r0 * math.sin(t + .06))], fill=235)
    ring(64 * K, 2 * K); m = Image.new("L", (W, H), 0); md = ImageDraw.Draw(m); r = 50 * K; md.ellipse([cx - r, cy - r, cx + r, cy + r], fill=255); md.ellipse([cx - r + 24 * K, cy - r - 8 * K, cx + r + 14 * K, cy + r - 14 * K], fill=0); g.paste(255, mask=m)
    def star(x, y, a, b=.3): d.polygon([(x + (a if i % 2 == 0 else a * b) * math.cos(i * math.pi / 4 - math.pi / 2), y + (a if i % 2 == 0 else a * b) * math.sin(i * math.pi / 4 - math.pi / 2)) for i in range(8)], fill=255)
    star(cx + 16 * K, cy - 8 * K, 15 * K); star(cx + 30 * K, cy + 16 * K, 8 * K)
    for sy in (-1, 1):
        for sx in (-1, 1):
            x, y = cx + sx * 150 * K, cy + sy * 262 * K; star(x, y, 22 * K); [d.arc([x - q * K, y - q * K, x + q * K, y + q * K], 0, 360, fill=170, width=K) for q in (28, 32)]
        y = cy + sy * 236 * K
        for k in range(-3, 4):  # the moon's phases along the top and bottom
            x = cx + k * 32 * K; q = 10.5 * K; d.ellipse([x - q, y - q, x + q, y + q], outline=255, width=2 * K); f = 1 - abs(k) / 3.2
            for yy in range(int(-q), int(q)):
                h = math.sqrt(q * q - yy * yy); a = h * (1 - 2 * f); d.line([(x + (a if k <= 0 else -h), y + yy), (x + (h if k <= 0 else -a), y + yy)], fill=255) if k else d.line([(x - h, y + yy), (x + h, y + yy)], fill=255)
    a = np.asarray(g.resize((488, 736), Image.LANCZOS), float) / 255; rng = np.random.default_rng(4); from scipy.ndimage import gaussian_filter as gf
    n = gf(rng.normal(0, 1, a.shape), 18); n /= n.std(); f = gf(rng.normal(0, 1, a.shape), .9); f /= f.std(); yy, xx = np.mgrid[0:736, 0:488]; v = 1 - .42 * (((xx - 244) / 244) ** 2 * .5 + ((yy - 368) / 368) ** 2 * .5)
    base = np.array([98, 22, 34])[None, None] * (v * (1 + .07 * n + .03 * f))[..., None]; gy, gx = np.gradient(gf(a, 1.1)); emb = (-gx - gy) * 2.2
    gold = np.array([226, 176, 88])[None, None] * (1 + .10 * n + .05 * f)[..., None] + emb[..., None] * 150; sh = gf(np.roll(a, (2, 2), (0, 1)), 1.2) * .5
    o = base * (1 - sh)[..., None]; o = o * (1 - a[..., None]) + gold * a[..., None]; al = Image.new("L", (488 * 4, 736 * 4), 0); ImageDraw.Draw(al).rounded_rectangle([0, 0, 488 * 4 - 1, 736 * 4 - 1], 26 * 4, fill=255)
    im = Image.fromarray(np.clip(o, 0, 255).astype("uint8")).convert("RGBA"); im.putalpha(al.resize((488, 736), Image.LANCZOS)); im.save(os.path.join(OUT, "card-back.webp"), quality=95, method=6)

if __name__ == "__main__": make()
