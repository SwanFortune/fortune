"""What the Minitel's tube can show (`image` in data/base/minitel.json): woodcuts in
green light, black where the tube is dark.

    python tube.py [name ...] [--to DIR]     writes assets/art/minitel/<name>.webp

The glass makes squares of it, four units of this drawing each (assets/shaders/
videotex.gdshader): a line under 5 is lost, and there are four strengths of light, so
there are four here. The glass is wider than this and cuts a twelfth off the top and
as much off the bottom, so everything is drawn on 440 x 228 and then drawn in by FIT.
Any picture will do in its place."""
import sys
sys.path.append(__import__("os").path.join(__import__("os").path.dirname(__import__("os").path.abspath(__file__)), "../blender"))                # last: there is a folk.py there too
from cards_b import *
from glyphs import ZODIAC
W, H, FIT = 440, 228, .83
K, D, M, L, P = "#000000", "#3c3c3c", "#7c7c7c", "#c4c4c4", "#ffffff"     # how bright, not which colour: the ramp below is the tube's
RAMP = ((0, (5, 16, 13)), (60, (18, 66, 50)), (124, (44, 150, 112)), (196, (92, 240, 184)), (255, (214, 255, 236)))
BACK = flat("M-60 -60H500V290H-60Z", K)


def bernard():
    mo = both([(0, 40), (16, 36), (40, 44), (66, 60), (84, 52, 0), (74, 74), (44, 80), (16, 72), (0, 62)])
    fig = [rays(0, 0, 150, 7, 24, D), body(L, M, detail=line("M-90 150L-40 260M90 150L40 260", 6, K)), shape("M-18 158H18L30 300H-30Z", K, 4, K), "".join(flat("M-22 %sL22 %sV%sL-22 %sZ" % (y + 14, y, y + 9, y + 23), P) for y in (182, 214)), neck(L, M), shape("M-54 132L0 176L-40 204L-78 150ZM54 132L0 176L40 204L78 150Z", P, 7, K), pair(shape(sm([(82, -30), (106, -34), (110, 0), (86, 14)]), M, 7, K)), face(L, M, w=8, d=JAW, lids=.15, white=P, blush=False, glow=False, lip=K), pair(locks(sm([(78, -74), (100, -50), (104, -14), (84, -10), (80, -40)]), M, M, 6)), shape(mo, P, 7, K), line("M-40 60L-24 68M40 60L24 68", 5, K), pair(dot(39, -14, 30, "none", 8, K), dot(39, -14, 30, "none", 0)), line("M-9 -18C-4 -24 4 -24 9 -18", 7, K)]
    return [BACK, at(220, 88, *fig, s=.7)]


def chat():
    m = lambda x: line(x, 5, K)
    head = both([(0, -44), (24, -48), (40, -84, 0), (62, -40), (68, -4), (50, 30), (20, 44), (0, 46)])
    o = [lit(head, P, M, "M14 -100C8 -30 24 0 12 60H90V-100Z", 6, "M-10 -100C-14 -30 2 0 -10 60H16C28 0 12 -30 18 -100Z", gap=9), pair(flat("M34 -50L42 -68L52 -40Z", K), line("M22 18L92 8M22 24L90 30", 4.5, P)), line("M-14 -46V-26M0 -46V-22M14 -46V-26", 6, K)]
    for s in (-1, 1): e = "M%s -4C%s -20 %s -22 %s -8C%s 2 %s 4 %s -4Z" % (s * 10, s * 18, s * 38, s * 48, s * 38, s * 20, s * 10); o += [flat(e, P), line(e, 5, K), line("M%s -14V0" % (s * 28), 9, K)]
    o += [flat("M-9 12H9L0 22Z", K), line("M0 20C-2 30 -14 30 -18 26M0 20C2 30 14 30 18 26", 5, K)]
    paw = lambda x: at(x, 134, shape("M-20 -4C-20 -22 20 -22 20 -4V18C20 30 -20 30 -20 18Z", P, 6, K), m("M-6 14V26M7 14V26"))
    tail = line("M286 130C318 122 306 82 324 62C334 50 348 56 346 68", 26, K) + line("M286 130C318 122 306 82 324 62C334 50 348 56 346 68", 14, L)
    box = lit("M94 132H346L330 236H110Z", M, D, "M240 120H350V240H236Z", 6, "M214 120H250V240H210Z", gap=9) + shape("M94 132L56 160L84 176L106 146Z", L, 6, K) + shape("M346 132L384 160L356 176L334 146Z", M, 6, K) + line("M122 210V178M108 190L122 174L136 190", 7, K) + line("M166 210V178M152 190L166 174L180 190", 7, K)
    return [BACK, rays(220, 96, 104, 6, 26, D), tail, shape("M160 140C160 90 280 90 280 140Z", M, 6, K), at(220, 84, *o, s=1.0), box, paw(176), paw(264)]


def fantome():
    d = "M150 236C162 190 156 150 160 104C164 56 188 18 222 18C258 18 280 52 286 92C300 84 306 62 312 46C320 34 336 40 334 56C332 90 318 126 292 138C292 170 300 200 312 236L286 216L262 238L238 214L212 238L188 214Z"
    return [BACK, rays(222, 100, 112, 7, 26, D), "".join(star(x, y, k, M) for x, y, k in ((60, 50, 1.3), (96, 150, .9), (372, 150, 1.3), (392, 60, .9))), lit(d, P, M, "M236 0C250 80 240 160 250 240H340V130L300 140L284 92L262 20Z", 6, "M208 0C224 80 214 160 220 240H256C246 160 254 80 240 0Z", line("M186 130C182 170 184 190 178 214M214 150C212 180 214 196 212 226M270 146C268 176 276 200 280 214", 5, K), gap=9), flat(ell(200, 78, 10, 15), K), flat(ell(240, 78, 10, 15), K), flat(ell(220, 108, 8, 10), K), line("M344 34C354 40 358 50 356 62M360 22C374 32 378 48 374 66", 5.5, L)]


def gants():
    def one(x):
        g = sm([(-34, 60, 0), (-40, 24), (-42, -10), (-46, -52), (-34, -60), (-24, -50), (-22, -24, 0), (-20, -72), (-8, -84), (2, -72), (2, -26, 0), (4, -74), (16, -82), (26, -70), (22, -20, 0), (30, -54), (42, -58), (48, -46), (40, -4), (38, 14, 0), (56, -6), (70, -10), (72, 6), (52, 34), (34, 60, 0)])
        return at(x, 104, lit(g, P, M, "M14 -100C6 -40 16 20 10 70H90V-100Z", 6, "M-10 -100C-16 -40 -6 20 -14 70H14C20 20 10 -40 18 -100Z", gap=9), line("M-16 -8V24M0 -10V24M16 -8V24", 5, K), shape("M-38 58H38V92H-38Z", L, 6, K), line("M-24 64V88M-10 64V88M4 64V88M18 64V88", 5, K), dot(0, 0, 0, K))
    return [BACK, line("M-60 24H500", 6, M), "".join(at(x, 24, line("M0 -8V22", 13, K), line("M0 -8V22", 7, M)) for x in (82, 220, 358)), one(80), one(218), one(356)]


def loup():
    # his own shadow, thrown on the wall by the lamp behind him
    b = sm([(150, 232, 0), (156, 176), (146, 136), (150, 98), (172, 78), (180, 56), (184, 20, 0), (200, 38), (214, 36), (230, 10, 0), (238, 42), (262, 54), (298, 66), (304, 76), (294, 84), (268, 88), (252, 100, 0), (268, 122), (300, 126), (322, 112), (334, 118), (324, 140), (290, 152), (262, 146), (256, 170), (262, 232, 0)])
    tail = sm([(160, 170, 0), (124, 168), (98, 140), (92, 104), (72, 84, 0), (64, 120), (76, 168), (112, 196), (158, 200, 0)])
    sl = lambda x: at(x, 212, shape("M-30 14C-34 -10 -16 -20 6 -14C28 -8 46 -2 46 14Z", P, 6, K), line("M-16 -14C-8 -2 4 2 14 -4", 5, K), dot(38, -12, 11, L, 5, K))
    return [flat("M-60 -60H500V290H-60Z", D), "".join(line("M%s -60V228" % x, 5, K) for x in range(-60, 500, 40)), rays(214, 100, 132, 8, 28, M), dot(214, 100, 112, P, 0), flat(tail, K), flat(b, K), line("M268 88L280 80L288 88", 4, P), flat("M222 58C228 50 238 52 242 60C234 64 228 64 222 58Z", P), "".join(line("M%s %sL%s %s" % q, 5, K) for q in ((322, 114, 332, 100), (330, 118, 344, 108), (330, 126, 346, 122))), flat("M-60 222H500V290H-60Z", K), sl(176), sl(246)]


def pendule():
    x, y, R = 220, 88, 72
    case = lit("M128 236V60C128 28 150 34 164 14C186 -8 254 -8 276 14C290 34 312 28 312 60V236Z", M, D, "M240 -20H330V240H236Z", 6, "M216 -20H250V240H212Z", gap=9)
    h = lambda t, l, w: line("M%s %sL%.1f %.1f" % (x, y, x + l * math.sin(t), y - l * math.cos(t)), w, K)
    tk = "".join(line("M%.1f %.1fL%.1f %.1f" % (x + a * math.sin(t), y - a * math.cos(t), x + 63 * math.sin(t), y - 63 * math.cos(t)), w, K) for i in range(12) for t in [i * math.pi / 6] for a, w in [(48, 9) if i % 3 == 0 else (54, 5)])
    return [BACK, rays(220, 96, 158, 8, 34, D), case, dot(x, y, R + 6, L, 6, K), dot(x, y, R - 2, P, 5, K), tk, h(2 * math.pi * (10 + 4 / 60) / 12, 34, 11), h(2 * math.pi * 4 / 60, 50, 7), dot(x, y, 8, K), shape("M164 176H276V240H164Z", K, 5, L), line("M214 168L196 214", 6, L), dot(194, 218, 17, P, 5, K), line("M66 60C54 76 54 100 66 116M46 48C28 72 28 104 46 128M374 60C386 76 386 100 374 116M394 48C412 72 412 104 394 128", 6, M)]


def pizza():
    c = (206, 126); A = lambda t, r, k=.55: (c[0] + r * math.cos(t), c[1] + r * math.sin(t) * k)
    p = [A(math.radians(a), 150) for a in range(-34, 35, 4)]; q = [A(math.radians(a), 124) for a in range(34, -35, -4)]
    sl = pl([c] + p); cr = pl(p + q)
    box = shape("M52 40L388 40L424 214L16 214Z", K, 6, L) + shape("M52 40L388 40L380 4L60 4Z", D, 6, L)
    ham = "".join(shape(ell(x, y, 13, 9), M, 5, K) for x, y in ((262, 124), (300, 98), (306, 148)))
    crumbs = "".join(flat(ell(x, y, k, k * .7), L) for x, y, k in ((120, 100, 5), (150, 146, 6), (96, 150, 4), (176, 70, 5), (130, 180, 5), (204, 184, 4), (76, 112, 4), (238, 62, 4)))
    ring = flat(ell(206, 126, 160, 82), D) + line("M" + "L".join("%.1f %.1f" % A(math.radians(a), 146) for a in range(48, 314, 6)), 6, M, 'stroke-dasharray="14 16"')
    return [BACK, box, ring, crumbs, at(8, 4, flat(sl, K), s=1), shape(sl, P, 6, K), ham, line("M250 112H252", 5, K), shape(cr, L, 6, K), "".join(line("M%s %sL%s %s" % (*A(t, 130), *A(t, 146)), 5, K) for t in (-.36, 0, .36))]


def pluie():
    r = random.Random(5); o = [BACK, flat("M92 14H348V206H92Z", D)]
    o += [dot(152, 62, 26, L), dot(164, 54, 24, D), shape("M92 160C130 120 170 128 206 146C250 104 300 112 348 140V206H92Z", K, 5, M), hatch("M92 172C130 140 170 144 206 160C250 124 300 128 348 156V206H92Z", 38, 11, 4, D)]
    o += [shape("M250 134L282 104L314 134V178H250Z", M, 6, K), shape("M242 138L282 100L322 138", "none", 8, L), flat("M272 142H294V166H272Z", P), line("M283 142V166M272 154H294", 4, K)]
    for i in range(46): x, y = 100 + (i * 61) % 246, 16 + (i * 37) % 176 + r.uniform(-6, 6); o.append(line("M%.0f %.0fl-5 20" % (x, y), 4.6, P if i % 3 else L) if not (236 < x < 326 and y > 78) else "")
    fr = "M80 2H360V218H80Z M102 24V100H210V24Z M230 24V100H338V24Z M102 118V196H210V118Z M230 118V196H338V118Z"
    cur = lambda: lit("M-12 -10H86C80 60 50 110 30 134C34 170 30 200 34 240H-12Z", L, M, "M50 -10H90V150H30V240H20C16 180 20 130 50 -10Z", 6, "M30 -10H56C30 100 24 180 26 240H4C4 160 10 90 30 -10Z", line("M24 -4C22 60 16 100 8 130M56 -4C50 50 36 90 22 124", 5, K), gap=9) + line("M-10 134L36 126", 12, K) + line("M-10 134L36 126", 6, P)
    return o + [flat(fr, L, 'fill-rule="evenodd"'), line(fr, 5, K), shape("M64 206H376V222H64Z", P, 5, K), cur(), at(440, 0, '<g transform="scale(-1 1)">%s</g>' % cur())]


def treize():
    c = (220, 114); o = [BACK, rays(*c, 116, 3, 52, D), dot(*c, 108, K, 6, L), dot(*c, 62, K, 6, L)]
    for i in range(13):
        t = -math.pi / 2 - math.pi / 13 + i * 2 * math.pi / 13; o.append(line("M%.1f %.1fL%.1f %.1f" % (c[0] + 62 * math.cos(t), c[1] + 62 * math.sin(t), c[0] + 108 * math.cos(t), c[1] + 108 * math.sin(t)), 5, L)); u = t + math.pi / 13; x, y = c[0] + 85 * math.cos(u), c[1] + 85 * math.sin(u)
        if i: o += [line("M" + "L".join("%.1f %.1f" % (x + a * 14, y + b * 14) for a, b in ln), 4.6, P) for ln in ZODIAC[i - 1]]
    o += [dot(*c, 34, P)] + [at(*c, flat("M-9 -40L0 -56L9 -40Z", P), r=a) for a in range(0, 360, 30)] + [line("M%s %sC%s %s %s %s %s %s" % q, 5, K) for q in ((201, 110, 205, 116, 211, 116, 214, 110), (226, 110, 229, 116, 235, 116, 239, 110), (208, 126, 214, 134, 226, 134, 232, 126))] + [line("M220 106V120", 4.4, K)]
    return o + ["".join(star(x, y, k, M) for x, y, k in ((60, 60, 1.6), (380, 60, 1.6), (90, 170, 1.0), (350, 170, 1.0), (30, 130, .8), (410, 130, .8)))]


def voiture():
    # the four-door everybody's uncle had, and the dog
    car = sm([(66, 166, 0), (62, 120), (74, 104), (96, 98, 0), (116, 46), (134, 38), (268, 38), (286, 48), (312, 98, 0), (364, 106), (380, 118), (382, 166, 0)])
    pane = lambda d: shape(d, K, 5, K)
    whl = lambda x: dot(x, 172, 31, K) + dot(x, 172, 25, D, 5, L) + dot(x, 172, 10, P, 0)
    dog = at(170, 74, lit(sm([(-24, 28, 0), (-24, 0), (-18, -20), (0, -28), (18, -22), (28, -10), (48, -6), (52, 6), (40, 12), (22, 12), (20, 28, 0)]), P, M, "M-30 16H60V40H-30Z", 5), shape(sm([(-18, -22), (-34, -8), (-32, 14), (-18, 10), (-10, -10)]), M, 5, K), dot(12, -10, 4.6, K), dot(49, -2, 5.4, K))
    o = [BACK, flat("M-60 192H500V290H-60Z", D), "".join(line("M%s 212H%s" % (x, x + 46), 7, L) for x in (-76, 14, 104, 194, 284, 374, 464)), lit(car, L, D, "M60 136H390V180H60Z", 6, "M60 118H390V142H60Z", gap=9), pane("M126 96L138 54H196V96Z"), pane("M210 96V54H262L286 96Z"), dog, shape("M118 96H204V102H118Z", L, 0), line("M112 100H312", 5, K), line("M203 50V160M302 104L296 156", 5, K), line("M182 116H194M282 116H292", 6, K), dot(366, 126, 12, P, 5, K), shape("M56 148H390V160H56Z", M, 5, K), whl(122), whl(316), line("M0 140H34M10 120H44M0 160H26", 6, M)]
    return o + ["".join(line("M400 %sL%s %s" % (124 + a, 432, 122 + b), 6, P) for a, b in ((-8, -22), (0, 0), (8, 22)))]


SHOTS = {f.__name__: f for f in (bernard, chat, fantome, gants, loup, pendule, pizza, pluie, treize, voiture)}
if __name__ == "__main__":
    a = sys.argv[1:]; to = a.pop(a.index("--to") + 1) if "--to" in a else OUT; a = [x for x in a if x != "--to"]
    from PIL import Image
    lut = [tuple(round(p[1][c] + (q[1][c] - p[1][c]) * (v - p[0]) / (q[0] - p[0])) for c in range(3)) for v in range(256) for p, q in [next((p, q) for p, q in zip(RAMP, RAMP[1:]) if p[0] <= v <= q[0])]]
    for n, im in draw([(k, [at(W * (1 - FIT) / 2, H * (1 - FIT) / 2, *SHOTS[k](), s=FIT)], W, H, False, 2.0) for k in a or SHOTS], 2).items():
        im = im.convert("L").resize((W, H), Image.LANCZOS); g = Image.merge("RGB", [im.point([t[c] for t in lut]) for c in range(3)])
        p = os.path.join(to, "minitel", n + ".webp"); os.makedirs(os.path.dirname(p), exist_ok=True); g.save(p, quality=86, method=6); print("wrote", n, flush=True)
