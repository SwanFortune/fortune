"""The thirteen signs a reader can be: the beast or the figure itself, in a gold niche
over its element's colour, with its glyph small on the sill.

    python readers.py [sign ...] [--to DIR]     writes assets/art/reader/<sign>.webp
    python readers.py example-lantern --moods DIR    her three moods side by side, and nothing else
    python readers.py --empty [--to DIR]        writes ui/niche.webp: the niche with nobody in it

The fourteenth is the example mod's, and goes into its folder. She has her three moods like
anybody folk.py draws, and the game shows a reader in one: that one is what is written.

Drawn on 384 x 512. The tray shows it about 96 wide, and on a phone cuts it nearly
square: what matters stays between 62 and 450 from the top."""
import sys
sys.path.append(__import__("os").path.join(__import__("os").path.dirname(__import__("os").path.abspath(__file__)), "../blender"))                # last: there is a folk.py there too
from cards_b import *
from glyphs import ZODIAC, arc
KEYS = ["aries", "taurus", "gemini", "cancer", "leo", "virgo", "libra", "scorpio", "sagittarius", "capricorn", "aquarius", "pisces"]
GLYPH = dict(zip(KEYS, ZODIAC)); GLYPH["serpentarius"] = [[(-.42, -.85), (-.42, .25)] + arc(0, .25, .42, 180, 0) + [(.42, -.85)], [(-.95, .1), (-.65, -.2), (-.25, .1), (.2, -.2), (.6, .1), (.95, -.2)]]
GLYPH["example-lantern"] = [[(-.40, -.42), (-.60, .72), (.60, .72), (.40, -.42), (-.40, -.42)], arc(0, -.50, .36, 180, 360), [(0, .44), (0, .02)]]
els = {k[7:]: v["element"] for k, v in json.load(open(os.path.join(HERE, "../../godot/data/base/art_manifest.json")))["assets"].items() if k.startswith("reader/")}
els["example-lantern"] = "fire"
MOD = os.path.join(HERE, "../../godot/mods_example/example_mod/art")
class Virgo(Figure):
    """Fair, freckled, exact. She has counted the ears."""
    skin = "#f2cb98"; iris = "#3f5a34"; ew, eh = 21, 13; heavy = .55; nw, nb = 13, 5; mw, up, low = 21, 6, 9; lip = "#b8524a"; blush = .8; lash = 1
    shape = [(0, 130), (44, 134), (76, 164), (81, 206), (77, 250), (62, 298), (38, 334), (17, 350), (0, 352)]; brow = [(14, 206), (32, 196), (58, 203)]; brow_w, brow_c = 7, "#7a4a1e"
class Bearer(Figure):
    """Aquarius: a brown, amused boy who has never been thirsty."""
    skin, dusk, deep = "#a8663f", "#54202f", "#2e1026"; iris = "#2a120c"; mood = 1; ew, eh = 21, 14; heavy = .2; ny, nw, nb = 284, 19, 8; mw, up, low = 28, 8, 11; lip = "#a83a34"; blush = .5
    shape = [(0, 130), (50, 134), (82, 162), (87, 208), (84, 254), (74, 300), (50, 334), (22, 348), (0, 350)]; brow = [(12, 208), (34, 196), (64, 204)]; brow_w = 10
class Charmer(Figure):
    """The thirteenth. Old, and the snake is older."""
    skin, dusk, deep = "#dba674", "#60283a", "#34142c"; iris = "#5c7a3c"; ew, tilt, heavy, bag, lines = 21, 4, .3, .8, .7; ny, nw, nb, hook = 287, 15, 7, 4; mw, up, low = 25, 5, 7; lip = "#9a3a3a"; blush = .3
    shape = [(0, 130), (46, 134), (78, 162), (82, 206), (72, 250), (64, 296), (42, 332), (18, 352), (0, 355)]; brow = [(10, 210), (32, 196), (62, 200)]; brow_w, brow_c = 9, "#4a3a40"
class Keeper(Figure):
    """The example mod's. Sixty winters of wind off the water, and she is still looking over your shoulder at the road."""
    skin, dusk, deep = "#d99c68", "#64283a", "#36142a"; iris = "#4f7486"; ew, eh, tilt, heavy, bag, lines = 21, 13, -2, .22, .7, .62; ny, nw, nb, hook = 288, 17, 8, 3; my, mw, up, low = 315, 25, 5, 8; lip = "#a8402f"; blush = .6
    shape = [(0, 130), (48, 134), (80, 162), (86, 206), (84, 250), (74, 296), (50, 334), (22, 350), (0, 352)]; brow = [(12, 210), (34, 199), (62, 207)]; brow_w, brow_c, brow_r = 9, "#9a8c90", 0


NICHE = "M40 452V214C40 112 110 48 192 48C274 48 344 112 344 214V452Z"


def niche(el, key, fig, y=236, r=124, disc=GLOW):
    D, E = GROUND[el]; g = [flat("M0 0H384V512H0Z", D), rays(192, y, r * 1.62, 10, 26, E)]
    for i in range(48): t = math.pi * i / 24; b = r + (22 if i % 2 else 32); g.append(line("M%.1f %.1fL%.1f %.1f" % (192 + (r + 11) * math.cos(t), y + (r + 11) * math.sin(t), 192 + b * math.cos(t), y + b * math.sin(t)), 2.6))
    g += [dot(192, y, r, disc, 4.2), dot(192, y, r - 8, "none", 1.8)] + fig
    o = [flat("M0 0H384V512H0Z", NIGHT), hatch("M0 0H384V512H0Z", 38, 9, 2, PLUM)]
    o += ["".join(at(x, 78, star(0, 0, 2.1, AIR), star(0, 0, .9, NIGHT)) for x in (42, 342)), "".join(at(x, yy, star(0, 0, .8)) for x, yy in ((84, 34), (300, 34), (18, 140), (366, 140)))]
    o += [inside(NICHE, *g), line(NICHE, 22, INK), line(NICHE, 13, AIR), line(NICHE, 2, INK, 'stroke-dasharray="1 12"'), line("M344 214V452H40", 4, AIR_D)]
    a = [line("M" + "L".join("%.1f %.1f" % (x * 19, z * 19) for x, z in ln), 5.2, GLOW) for ln in GLYPH[key]]
    return o + [shape("M22 446H362V474H22Z", AIR, 5), shape("M10 474H374V496H10Z", AIR_D, 5), at(192, 446, dot(0, 0, 38, AIR, 5), dot(0, 0, 30, NIGHT, 3.4), *a)]


def aries():
    horn = lit(sm([(30, -76, 0), (78, -112), (138, -96), (164, -40), (150, 24), (108, 50), (74, 28), (74, -12), (100, -30), (120, -12), (108, 6, 0), (98, -4), (92, 10), (108, 24), (130, 6), (136, -36), (112, -62), (72, -56), (46, -30, 0)]), PAPER, BONE, "M112 -140L140 60H200V-140Z", 6, "M84 -120L104 60H140L118 -120Z", "".join(line("M%s %sL%s %s" % q, 3.8) for q in ((58, -104, 62, -52), (92, -112, 86, -60), (126, -102, 110, -62), (150, -74, 126, -50), (164, -38, 136, -32), (160, 2, 132, -8), (140, 34, 124, 14), (106, 50, 108, 24), (76, 30, 94, 10))), gap=7)
    ear = lit(sm([(52, -30, 0), (76, -20), (92, 12), (84, 34, 0), (60, 14), (48, -4)]), BONE, STONE, "M66 -40L80 40H100V-40Z", 5.5)
    hd = both([(0, -76), (38, -70), (58, -40), (54, 0), (40, 44), (32, 78), (18, 98), (0, 102)])
    wool = both([(0, -96), (16, -104), (30, -94), (46, -92), (52, -76), (62, -62), (54, -48), (44, -44), (34, -34), (18, -40), (8, -28), (0, -34)])
    ch = both([(0, 40), (70, 40), (92, 70), (104, 110), (130, 150), (150, 260), (0, 260)])
    o = [lit(ch, PAPER, STONE, "M10 0H200V300H10Z", 6, "M-20 0H26V300H-20Z", "".join(line("M%s %sq10 14 20 0" % (x + (10 if k % 2 else 0), 90 + k * 20), 3) for k in range(8) for x in range(-130, 130, 32)), gap=7), pair(ear), flat(hd, "#ead5a8"), inside(hd, flat("M12 -100C8 -30 22 10 10 44C8 70 8 90 4 110H100V-100Z", STONE), hatch("M-10 -100C-12 -30 2 10 -10 44C-12 70 -12 90 -16 110H8C12 90 12 70 14 44C26 10 12 -30 16 -100Z", 38, 6, 2.4)), line(hd, 6), pair(line("M16 -10C18 20 20 36 18 56", 3.6), line("M8 76C14 70 22 70 24 66", 5)), line("M0 80V90M-12 92C-6 96 -2 94 0 90C2 94 6 96 12 92", 4.5), pair(horn), lit(wool, PAPER, BONE, "M6 -120H80V0H6Z", 5.5, "M-10 -120H16V0H-10Z")]
    for s in (-1, 1): e = "M%s -8C%s -20 %s -22 %s -14C%s -6 %s -4 %s -8Z" % (s * 18, s * 26, s * 40, s * 50, s * 42, s * 28, s * 18); o += [flat(e, PAPER), inside(e, dot(s * 34, -13, 7, INK)), line(e, 3.6), line("M%s -8C%s -22 %s -24 %s -14" % (s * 15, s * 26, s * 40, s * 53), 6)]
    return [at(192, 236, *o, s=.86)]


def taurus():
    ch = both([(0, 20), (80, 10), (116, 60), (140, 130), (160, 260), (0, 260)])
    return [at(192, 236, lit(ch, "#8a4a34", "#3c1a22", "M10 0H200V300H10Z", 6, "M-20 0H26V300H-20Z", gap=7), pair(*[line("M%s 60C%s 110 %s 160 %s 240" % (x, x + 8, x + 6, x + 20), 4) for x in (70, 100)]), "".join(at(x, y, "".join(dot(11 * math.cos(a), 11 * math.sin(a), 8, c, 4) for a in [k * 1.257 for k in range(5)]), dot(0, 0, 6, AIR, 3)) for x, y, c in ((-84, 118, PAPER), (-46, 142, FIRE), (0, 152, PAPER), (46, 142, FIRE), (84, 118, PAPER))), s=.92), at(192, 228, bull(6.4), s=1.08)]


def gemini():
    h = "M46 -78C20 -132 -40 -128 -84 -112L-84 170C-50 130 -20 100 -26 70C-30 40 -10 30 -8 0C-4 -30 10 -56 46 -78Z"
    st = ["M36 -80C-10 -80 -40 -50 -44 0C-46 50 -52 80 -54 160", "M20 -98C-20 -98 -50 -70 -56 -20"]
    cl = lambda c, d: lit("M-70 170C-70 130 -50 118 -36 122C-20 140 0 140 14 126C60 136 90 160 100 260H-70Z", c, d, "M20 100H140V300H20Z", 6, "M-10 100H36V300H-10Z", gap=7)
    A = [cl(PAPER, BONE), side(w=6, shadow=False), locks(h, "#8a3a22", "#8a3a22", 6, strands=st)]; B = [cl(EARTH, EARTH_D), side(DUSK, DEEP, w=6, shadow=False, lip="#a03038"), line("M52 -52C50 -30 74 0 82 18M60 80C56 96 40 102 26 98", 3.4, RIM), locks(h, HAIR_D, HAIR_D, 6, strands=[]), *[line(s, 3.2, "#8a4a4a") for s in st]]
    wr = "".join(at(192 + x, y, shape("M0 0C-10 -12 -8 -26 2 -32C12 -22 10 -8 0 0Z", LIVING_D if i % 2 else EARTH, 3.4), r=a) for i, (x, y, a) in enumerate(((-62, 152, -70), (-40, 142, -60), (-16, 136, -50), (16, 136, 50), (40, 142, 60), (62, 152, 70))))
    return [at(234, 252, *B), at(150, 252, '<g transform="scale(-1 1)">%s</g>' % "".join(A)), wr, at(192, 128, star(0, 0, 3.0, INK), star(0, 0, 2.1, "#fff0c0"))]


def cancer():
    leg = lambda y0, x1, y1, x2, y2: "M%s %sL%s %sL%s %s" % (58, y0, x1, y1, x2, y2)
    L = pair("".join(limb([(d, 10)], FIRE if 1 else 0, 4.5) for d in (leg(20, 108, 14, 128, 52), leg(36, 104, 46, 116, 86), leg(50, 90, 74, 92, 112))))
    arm = limb([("M52 -26C84 -34 104 -50 100 -78", 17)], FIRE, 4.8) + lit("M84 -76C56 -100 52 -146 84 -170C80 -146 88 -132 98 -124C104 -140 118 -152 128 -152C146 -120 130 -78 104 -70Z", FIRE, FIRE_D, "M108 -180H160V-60H100Z", 5.5, "M88 -180H112V-60H84Z")
    sh = both([(0, -46), (40, -48), (78, -28), (94, 6), (76, 44), (40, 68), (0, 74)])
    o = [L, pair(arm), pair(line("M18 -44V-66", 12), line("M18 -44V-66", 5, FIRE), dot(18, -72, 10, PAPER, 4.5), dot(18, -72, 4.6, INK)), lit(sh, FIRE, FIRE_D, "M8 -80C24 -20 14 30 6 100H120V-80Z", 6, "M-14 -80C2 -20 -8 30 -16 100H12C20 30 30 -20 14 -80Z", gap=7), line("M-70 -8C-40 -22 40 -22 70 -8", 4.4), shape("M0 -2C-22 6 -22 40 0 48C-10 34 -10 16 0 -2Z", GLOW, 4), "".join(dot(x, y, 4, GLOW) for x, y in ((-48, 10), (48, 10), (-36, 34), (36, 34), (-22, -30), (22, -30))), line("M-20 58C-8 64 8 64 20 58", 4)]
    sea = lit("M-10 392C20 376 40 376 64 392C88 408 108 376 128 380C150 384 168 408 192 392C216 376 236 376 256 392C280 408 300 376 320 380C344 384 360 404 394 392V520H-10Z", "#5f8fbe", WATER_D, "M210 340H394V520H190Z", 5, "M176 340H230V520H160Z") + line("M40 420C60 408 76 420 92 420M250 424C270 412 290 424 306 422M110 440C124 432 140 440 150 438", 4, "#cfe0ea")
    return [at(192, 262, *o, s=1.0), sea]


def leo(): return [at(192, 240, lion(6, mane="#e8963c", dark=RUST, inner="#8a2f26"), s=1.12)]


def virgo():
    hair = both([(0, -124), (62, -118), (104, -60), (108, 20), (120, 90), (130, 150), (60, 170), (0, 170)])
    fig = [locks(hair, "#c98a3a", AIR_D, strands=["M%s -40C%s 20 %s 80 %s 160" % (s * a, s * (a + 10), s * (a + 6), s * (a + 18)) for s in (-1, 1) for a in (88,)]), neck(Virgo.skin, Virgo.dusk), body("#7a9a86", "#2c4a44", detail=flat("M-54 132L0 230L54 132Z", PAPER) + hatch("M0 150L0 230L54 132Z", 38, 7, 3) + line("M-58 132L0 234L58 132", 6)), who(Virgo, fat=1.5), locks("M0 -122C-64 -126 -104 -80 -98 0C-90 -20 -88 -50 -60 -72C-40 -84 -14 -90 0 -102C14 -90 40 -84 60 -72C88 -50 90 -20 98 0C104 -80 64 -126 0 -122Z", "#c98a3a", AIR_D),
        "".join(at(96 * math.sin(t) , -40 - 82 * math.cos(t), shape("M0 0C-12 -8 -12 -26 0 -36C12 -26 12 -8 0 0Z", EARTH if k % 2 else "#86a352", 4.6), r=math.degrees(t) + (24 if k % 2 else -24)) for k, t in enumerate([math.radians(a) for a in range(-75, 76, 15)])), "".join(at(96 * math.sin(t), -42 - 82 * math.cos(t), "".join(dot(11 * math.cos(a), 11 * math.sin(a), 8, PAPER, 4.4) for a in [k * 1.257 for k in range(5)]), dot(0, 0, 6.5, AIR, 3.4)) for t in [math.radians(a) for a in (-56, 0, 56)])]
    sheaf = "".join(at(0, 0, veins(0, 0, L, 6, 1.0, c), r=a) for a, L, c in ((-22, 150, "#f0bf58"), (18, 156, AIR), (-2, 172, "#f0bf58")))
    return [at(192, 226, *fig, s=.86), at(98, 420, sheaf, s=1.0, r=-3), at(104, 384, hand("hold", Virgo.skin), s=1.25, r=6), at(290, 456, at(0, 0, "".join(at(0, 0, veins(0, 0, L, 6, 1.0, c), r=a) for a, L, c in ((-16, 156, AIR), (20, 140, "#f0bf58")))), r=4)]


def libra():
    pan = lambda x, y, z: at(x, y, line("M0 -118L-40 0M0 -118L40 0", 9), line("M0 -118L-40 0M0 -118L40 0", 3.4, AIR), z, lit("M-50 0H50C46 32 22 42 0 42C-22 42 -46 32 -50 0Z", AIR, AIR_D, "M6 -10H70V60H6Z", 5.5, "M-12 -10H16V60H-12Z"), line("M-46 9H46", 3.4))
    sun = "".join(at(0, -24, shape("M-7 -22L0 -38L7 -22Z", AMBER, 3.6), r=a) for a in range(0, 360, 45)) + dot(0, -24, 23, "#ffd05a", 4.8) + line("M-9 -26H-4M4 -26H9M-7 -16C-3 -12 3 -12 7 -16", 3)
    moon = lit("M8 -62C-28 -62 -44 -20 -18 -2H26C32 -6 36 -14 36 -22C22 -10 -2 -12 -6 -32C-8 -46 0 -56 8 -62Z", PAPER, BONE, "M-40 -14C-10 -6 20 -4 40 -20V10H-40Z", 4.8)
    arm = lit("M160 34C156 70 160 90 166 118H218C224 90 228 70 224 34Z", WINE, DEEP, "M198 0H240V130H196Z", 5.5, "M184 0H204V130H180Z") + line("M160 118H224", 17) + line("M160 118H224", 8, AIR)
    beam = gold("M192 150V376", 9, AIR, 5) + shape("M192 360C172 376 152 384 148 396H236C232 384 212 376 192 360Z", AIR, 5.5)
    b2 = at(192, 192, gold("M-88 14C-66 -12 -34 0 0 0C34 0 66 -18 88 -14", 9, "#f0bf58", 5), dot(0, 0, 17, FIRE, 5.5), dot(-5, -5, 4.4, PAPER))
    fist = at(192, 120, "".join(limb([("M%s 0C%s 12 %s 22 %s 32" % (x, x, x * .9, x * .8), 14)], c, 4.6) for x, c in ((-24, FLESH), (-8, FLESH), (8, "#c98a68"), (24, DUSK))))
    return [stars((192, 84, .1), (132, 160, .7), (252, 156, .7), (152, 352, .6), (236, 350, .6)), pan(104, 324, sun), pan(280, 296, moon), beam, b2, arm, fist]


def scorpio():
    seg = lambda x, y, k, r: at(x, y, lit("M-24 -14C-26 10 -14 20 0 20C14 20 26 10 24 -14C10 -20 -10 -20 -24 -14Z", FIRE, FIRE_D, "M4 -30H40V30H4Z", 5.4 / k, "M-7 -30H10V30H-7Z"), s=k, r=r)
    tail = [(270, 300, 1.05, 60), (300, 276, 1.0, 26), (313, 242, .95, 0), (310, 206, .9, -18), (294, 174, .85, -40), (268, 151, .8, -62), (238, 140, .76, -80)]
    leg = lambda c, dx: "".join(limb([("M%s 316C%s 296 %s 300 %s 320L%s 384" % (x + dx, x + dx - 8 * z, x + dx + z * 16, x + dx + z * 26, x + dx + z * 38), 9)], c, 4.6) for x, z in ((158, -1.5), (182, -.7), (214, .7), (240, 1.5)))
    claw = lambda c, d: limb([("M44 30C30 40 4 40 0 14", 15)], c, 4.8) + lit("M-12 18C-40 -4 -40 -48 -12 -70C-14 -48 -10 -36 2 -26C8 -40 20 -48 32 -48C46 -20 32 14 8 22Z", c, d, "M4 -90H60V40H-2Z", 5.4, "M-12 -90H8V40H-14Z")
    bod = sm([(112, 306), (126, 280), (170, 266), (224, 268), (268, 284), (282, 306), (262, 328), (214, 342), (154, 338), (120, 326)])
    o = [leg(FIRE_D, 14), at(158, 246, claw(FIRE_D, "#4a1420"), s=.84, r=22), leg(FIRE, -4), "".join(seg(*t) for t in tail), at(208, 142, lit("M-16 12C-22 -10 -8 -26 0 -54C4 -26 22 -10 16 12C6 20 -6 20 -16 12Z", AIR, AIR_D, "M2 -60H30V30H2Z", 5), r=-112), lit(bod, FIRE, FIRE_D, "M90 312C160 330 230 322 300 300V360H90Z", 6, "M90 300C160 314 230 306 300 284V306C230 326 160 334 90 316Z", "".join(line("M%s 262C%s 290 %s 320 %s 346" % (x, x + 10, x + 10, x), 4) for x in (170, 200, 230, 256)), gap=6), dot(134, 296, 6.5, PAPER, 4), dot(134, 296, 2.6, INK), at(82, 302, claw(FIRE, FIRE_D), s=1.12, r=-14)]
    return [at(12, -8, *o)]


def sagittarius():
    H, HD = "#8a4a34", "#3c1a22"
    leg = lambda d, c: limb([(d, 15)], c, 4.8)
    hoof = lambda x, y, r=0: at(x, y, shape("M-10 -8H10L13 8H-13Z", INK, 3), r=r)
    tail = shape(sm([(96, 288, 0), (72, 278), (54, 300), (58, 344), (44, 372, 0), (76, 360), (84, 328), (96, 312, 0)]), INK, 4)
    far = leg("M232 322C252 334 276 330 284 344L276 372", HD) + hoof(272, 378, 20) + leg("M126 324C140 344 146 360 138 392", HD) + hoof(136, 398)
    near = leg("M222 326C224 350 214 372 212 396", H) + hoof(211, 402) + leg("M108 318C96 346 114 362 100 394", H) + hoof(98, 400)
    trunk = lit(sm([(88, 294), (108, 270), (150, 276), (184, 268), (190, 236, 0), (240, 232, 0), (250, 270), (246, 318), (216, 336), (160, 328), (116, 338), (90, 324)]), H, HD, "M80 310C140 300 200 316 220 300C232 280 226 250 220 220H270V350H80Z", 5.6, "M80 294C140 288 190 300 208 284C214 270 212 250 208 226H224C228 260 230 290 214 306C180 316 140 304 80 316Z")
    tors = lit(sm([(186, 244, 0), (180, 210), (176, 176), (196, 160, 0), (230, 160, 0), (246, 178), (244, 214), (244, 244, 0), (214, 254)]), EARTH, EARTH_D, "M220 150L216 260H260V150Z", 5.2, "M204 150L200 260H222L226 150Z") + line("M184 240C204 250 226 248 246 240", 13) + line("M184 240C204 250 226 248 246 240", 6, AIR)
    head = at(208, 124, side(w=8), locks("M46 -76C20 -124 -70 -130 -96 -70C-112 -30 -100 30 -70 60C-56 58 -40 50 -30 34C-34 10 -10 20 -8 0C-14 -30 10 -50 46 -76Z", HAIR_D, INK, 8), line("M50 -72C10 -92 -50 -90 -98 -62", 20), line("M50 -72C10 -92 -50 -90 -98 -62", 9, AIR), s=.44, r=-8)
    bow = gold("M290 92C342 118 344 200 300 240", 8, "#c9803c", 4.6) + line("M290 92L168 168L300 240", 7) + line("M290 92L168 168L300 240", 2.6, PAPER)
    arrow = line("M166 168L334 156", 11) + line("M166 168L334 156", 4.4, PAPER) + shape("M330 142L362 154L332 170Z", AIR, 4.4)
    arms = sleeve("M236 180C262 178 280 172 300 162", 17, FLESH, "#c98a68", 4.8) + sleeve("M190 180C164 196 140 192 146 180C150 172 160 170 168 168", 17, FLESH, "#c98a68", 4.8) + at(312, 156, limb([("M-6 -8V10M4 -8V10", 9)], FLESH, 3.6))
    quiver = at(172, 186, lit("M-14 -30H14V44H-14Z", FIRE, FIRE_D, "M2 -40H20V60H2Z", 4.6), "".join(shape("M%s -30V-46L%s -56L%s -46V-30Z" % (x - 4, x, x + 4), PAPER, 3) for x in (-8, 2, 11)), r=-24)
    return [at(-6, 14, tail, far, quiver, trunk, near, bow, tors, arrow, head, arms)]


def capricorn():
    F1, F2 = "#6aa08a", LIVING_D
    tail = sm([(170, 328, 0), (130, 330), (92, 306), (80, 268), (92, 228), (104, 204, 0), (72, 190), (62, 158, 0), (94, 164), (112, 176, 0), (118, 152), (144, 134, 0), (148, 168), (132, 206), (120, 236), (124, 262), (148, 272), (180, 256), (210, 250, 0), (226, 330, 0), (200, 330)])
    scal = "".join(line("M%s %sq8 10 16 0" % (90 + c * 16 + (8 if r % 2 else 0), 224 + r * 13), 2.8) for r in range(9) for c in range(9))
    neck_ = sm([(176, 330, 0), (180, 280), (196, 230), (214, 190), (250, 186), (262, 220), (272, 262), (268, 300), (240, 334, 0)])
    leg = lambda d, c: limb([(d, 15)], c, 4.8)
    o = [leg("M246 306C272 306 292 312 294 330L278 356", STONE), at(274, 362, shape("M-10 -8H10L13 8H-13Z", INK, 3), r=24), lit(tail, F1, F2, "M70 280C120 330 190 304 240 290V340H70ZM108 180L112 226L150 130Z", 5.4, "M74 254C120 306 190 280 240 270V300C190 310 130 330 84 290Z", scal), lit(neck_, PAPER, STONE, "M232 170C226 230 230 280 200 340H290V170Z", 5.4, "M212 170C206 230 206 280 176 340H204C234 280 230 230 236 170Z"), leg("M232 318C236 340 226 366 222 388", "#ead5a8"), at(221, 394, shape("M-10 -8H10L13 8H-13Z", INK, 3)), "".join(line("M%s %sl10 12l10 -10" % (x, y), 3) for x, y in ((198, 268), (212, 292)))]
    horn = lambda c, d: lit(sm([(218, 150, 0), (206, 110), (176, 80), (134, 78, 0), (160, 94), (182, 120), (194, 160, 0)]), c, d, "M190 60L206 170H240V60Z", 5, "M170 60L190 170H208L196 60Z", "".join(line("M%s %sL%s %s" % q, 3.4) for q in ((150, 70, 152, 100), (170, 74, 166, 108), (190, 86, 176, 120), (204, 102, 184, 132), (212, 122, 190, 146))))
    hd = sm([(194, 160), (214, 140), (240, 146), (262, 170), (292, 192), (302, 208), (294, 224), (274, 226), (250, 220), (234, 226), (208, 222), (192, 196)])
    o += [at(24, 8, horn(BONE, STONE)), lit(hd, PAPER, BONE, "M190 214C230 210 260 216 310 206V240H190Z", 5.4, "M196 200C230 198 262 206 306 198V214C262 220 230 212 196 218Z"), horn("#e8cf98", BONE), shape(sm([(200, 172, 0), (178, 170), (156, 186), (150, 200, 0), (174, 204), (198, 192, 0)]), BONE, 4.6), shape("M262 222C258 246 266 262 260 284C280 272 286 246 280 224Z", BONE, 4.6), line("M286 212C278 214 272 212 266 208", 4), line("M288 198L292 200", 5), shape("M226 172C234 162 248 162 254 174C246 182 234 182 226 172Z", GLOW, 4), dot(241, 172, 5.4, INK), line("M222 170C232 158 248 158 258 172", 5.6)]
    sea = lit("M-10 400C20 384 40 384 64 400C88 416 108 384 128 388C150 392 168 416 192 400C216 384 236 384 256 400C280 416 300 384 320 388C344 392 360 412 394 400V520H-10Z", EARTH, EARTH_D, "M210 340H394V520H190Z", 5, "M176 340H230V520H160Z")
    return [at(-22, 24, *o, s=1.04), sea]


def aquarius():
    B = Bearer; ring_ = random.Random(3); curls = [(math.sin(t) * k * 92, -34 - math.cos(t) * k * 84, ring_.uniform(20, 27)) for k, n in ((1.02, 11), (.72, 7)) for t in [math.radians(-104 + 208 * i / (n - 1)) for i in range(n)]]
    fig = [folk.clumps([c for c in curls], "#3a2030", INK, "#7a4a5c", 7, 14), neck(B.skin, B.dusk), body(WATER, WATER_D, detail=line("M-60 134C-30 190 30 190 60 134", 20) + line("M-60 134C-30 190 30 190 60 134", 9, PAPER)), who(B, fat=1.5), folk.clumps([(x * .92, y + 4, z * .92) for x, y, z in curls[1:10]], "#3a2030", INK, "#7a4a5c", 7, 14)]
    jar = shape("M-30 -72H30V-54H-30Z", AIR, 5.4) + lit(sm([(-24, -56, 0), (24, -56, 0), (18, -42), (48, -20), (54, 16), (32, 50), (24, 62, 0), (-24, 62, 0), (-32, 50), (-54, 16), (-48, -20), (-18, -42)]), FIRE, FIRE_D, "M10 -80H70V80H4Z", 5.8, "M-14 -80H20V80H-18Z", line("M-60 -8H60M-60 20H60", 4.4) + line("M-54 13L-40 -1L-27 13L-13 -1L0 13L13 -1L27 13L40 -1L54 13", 5.4, AIR), gap=8)
    w = lambda k, c, z: line("M%s 196C%s 206 %s 224 %s 252C%s 290 %s 320 %s 356C%s 392 %s 420 %s 470" % (296 + k, 316 + k, 322 + k, 318 + k, 308 + k, 328 + k, 320 + k, 310 + k, 324 + k, 318 + k), z, c)
    return [at(142, 236, *fig, s=.80), w(0, INK, 60), w(0, "#5f8fbe", 48), w(-13, "#cfe0ea", 6.5), w(8, PAPER, 5.4), w(-2, WATER_D, 3.8), at(244, 208, jar, r=74, s=1.08), sleeve("M168 440C196 420 222 384 230 322", 42, "#24446e", WATER_D, 5.6, into="#24446e"), at(232, 268, limb([("M0 44V0", 24)], B.skin, 5) + hand("open", B.skin, w=5, cut=False), s=1.12, r=6), line("M210 318L254 324", 17), line("M210 318L254 324", 7.5, PAPER)]


def pisces():
    F = lambda c, d, l: "".join([lit(sm([(-104, -6), (-84, -34), (-40, -50), (10, -44), (56, -20), (84, -6, 0), (118, -34), (128, -30, 0), (116, 0), (128, 32, 0), (112, 32), (84, 8, 0), (52, 24), (4, 40), (-46, 38), (-86, 20)]), c, d, "M-120 6C-40 20 40 6 140 0V60H-120Z", 5.6, "M-120 -8C-40 4 40 -8 140 -10V6C40 14 -40 28 -120 12Z", "".join(line("M%s %sq-9 9 0 18" % (x + (9 if r % 2 else 0), -44 + r * 17), 3) for r in range(5) for x in range(-34, 70, 18))), shape(sm([(-36, -48, 0), (-14, -76), (30, -70), (40, -34, 0)]), l, 4.8), line("M-14 -66L-10 -50M4 -70L8 -48M22 -68L24 -44", 3), shape(sm([(-20, 36, 0), (-14, 62), (14, 66), (16, 36, 0)]), l, 4.8), line("M-52 -44C-38 -20 -38 14 -54 36", 4.6), dot(-76, -10, 9, PAPER, 4.4), dot(-76, -10, 4.2, INK), line("M-102 2C-94 6 -90 6 -84 4", 4.4)])
    return [line("M88 170C40 250 140 216 192 242C244 268 350 226 296 314", 13), line("M88 170C40 250 140 216 192 242C244 268 350 226 296 314", 5.4, AIR), at(188, 152, F("#dfe6e0", "#7f93b4", AIR), s=1.0, r=-8), at(196, 326, '<g transform="scale(-1 1)">%s</g>' % F(FIRE, FIRE_D, AMBER), s=1.0, r=-8), "".join(dot(x, y, k, "#cfe0ea", 3.6) for x, y, k in ((300, 232, 7), (316, 214, 5), (92, 262, 7), (76, 280, 5)))]


def serpentarius():
    hair = both([(0, -122), (66, -116), (108, -56), (108, 40), (120, 110), (80, 130), (0, 100)])
    fig = [locks(hair, "#d8cdb8", STONE), neck(Charmer.skin, Charmer.dusk), body(PLUM, NIGHT, detail=line("M-60 134L0 250L60 134", 20) + line("M-60 134L0 250L60 134", 9, AIR)), who(Charmer, fat=1.5), locks("M0 -120C-64 -126 -106 -80 -100 -4C-90 -24 -88 -52 -60 -72C-34 -86 -12 -84 0 -98C12 -84 34 -86 60 -72C88 -52 90 -24 100 -4C106 -80 64 -126 0 -120Z", "#d8cdb8", STONE), line("M-92 -56C-40 -78 40 -78 92 -56", 17), line("M-92 -56C-40 -78 40 -78 92 -56", 7, AIR), dot(0, -72, 12, FIRE, 5)]
    G, GD = "#86a352", EARTH_D
    sn = "M70 176C52 210 96 226 84 270C72 312 66 348 120 356C176 364 190 316 236 322C286 330 316 350 318 304C320 262 288 250 306 212C316 190 340 176 324 150C314 134 298 136 288 144"
    snake = line(sn, 33) + line(sn, 23, G) + line(sn, 23, GD, 'stroke-dasharray="7 9" stroke-linecap="butt"').replace('stroke-linecap="round"', "", 1) + line(sn, 9, "#c9d48a")
    hd = at(284, 142, lit(sm([(20, -14), (0, -20), (-26, -12), (-44, 2), (-28, 14), (0, 18), (20, 12)]), G, GD, "M-50 4H30V30H-50Z", 5), dot(-14, -5, 5.4, GLOW, 3.4), dot(-14, -5, 2, INK), line("M-42 3H-26", 3.4), line("M-44 3L-60 0M-60 0L-68 -7M-60 0L-68 6", 3.6, FIRE), r=-8)
    return [at(192, 224, *fig, s=.82), snake, shape("M70 176C60 168 62 150 72 136C80 150 84 164 78 178Z", G, 4.6), hd, at(76, 300, hand("hold", Charmer.skin), s=1.3, r=8), at(312, 300, '<g transform="scale(-1 1)">%s</g>' % hand("hold", Charmer.dusk), s=1.3, r=-8)]


def lantern(m=None):
    """Hers is the only lamp in the book that is for somebody else."""
    blue, blued, hair, haird = "#35588a", "#182448", "#b9aaa4", "#5c4858"
    hood = both([(0, -142), (60, -134), (110, -86), (122, -10), (118, 70), (140, 150), (60, 176), (0, 170)])
    rim = "M0 -128C-62 -126 -100 -80 -100 -10C-100 50 -84 96 -58 140"
    parted = "M0 -112C-54 -112 -92 -78 -92 -8C-90 24 -86 44 -80 60C-76 20 -78 -20 -62 -48C-44 -72 -16 -82 0 -96C16 -82 44 -72 62 -48C78 -20 76 20 80 60C86 44 90 24 92 -8C92 -78 54 -112 0 -112Z"
    strands = ["M%s -106C%s -92 %s -60 %s 10" % (s * 8, s * 46, s * 76, s * 84) for s in (-1, 1)] + ["M%s -100C%s -86 %s -66 %s -40" % (s * 6, s * 30, s * 54, s * 70) for s in (-1, 1)]
    fig = [lit(hood, blue, blued, "M14 -200H300V300H14Z", 7, "M-12 -200H32V300H-12Z", gap=7), flat("M0 -128C-62 -126 -100 -80 -100 -10C-100 50 -84 96 -58 140H58C84 96 100 50 100 -10C100 -80 62 -126 0 -128Z", INK), neck(Keeper.skin, Keeper.dusk), body(blue, blued), who(Keeper, fat=1.5, m=m), locks(parted, hair, haird, 6, strands=strands), pair(line(rim, 17)) + pair(line(rim, 7.5, AIR))]
    clasp = at(0, 158, dot(0, 0, 17, AIR, 6), star(0, 0, 1.0, INK))
    ring = "M-17 -70C-30 -128 30 -128 17 -70"
    lamp = [lit("M-36 -46L-14 -74H14L36 -46Z", AIR, AIR_D, "M4 -90H50V-30H10Z", 5.2), shape("M-31 -46H31L37 46H-37Z", "#fff3cf", 5.2), flat("M8 -46H31L37 46H14Z", "#f5c56a"), shape("M0 -26C17 -4 19 10 15 22C11 34 -11 34 -15 22C-19 10 -9 2 0 -26Z", AMBER, 3.8), flat("M0 2C8 12 8 20 5 25C2 29 -2 29 -5 25C-8 20 -5 12 0 2Z", "#fffbe6"), line("M-12 -46L-14 46M12 -46L14 46", 3.6), lit("M-44 46H44V62H-44Z", AIR, AIR_D, "M8 40H60V70H8Z", 5.2)]
    return [at(214, 222, *fig, clasp, s=.80), sleeve("M150 470C124 420 102 360 96 300", 44, blue, blued, 5.6), at(98, 352, glow(0, 0, 92, "#ffb84a", .30), line(ring, 11), line(ring, 4.6, AIR)), at(96, 274, hand("hold", Keeper.skin), s=1.12, r=-8), at(98, 352, *lamp)]


def empty():
    """A place on the wall for somebody nobody has met: no light in it, no colour that says an element, no sign on the sill."""
    back = "M78 408V226C78 138 134 88 196 88C258 88 304 142 304 226V408Z"
    dark = [flat("M0 0H384V512H0Z", "#4a2346"), flat("M0 0H150V512H0Z", "#2e1534"), flat("M40 452L78 408H304L344 452Z", "#6b3a3e"), line("M40 452L78 408M304 408L344 452", 3.4), flat(back, "#1d0f26"),
            inside(back, hatch("M78 60H170C120 150 112 300 150 408H78Z", 38, 9, 3), hatch("M200 60H310V190C290 130 250 110 200 100Z", 38, 9, 2.4, "#3a1d40"), line("M262 250V330M284 226V350M240 300V322", 2.4, "#3a1d40")), line(back, 4.6)]
    o = niche("fire", "aries", [])
    o[next(i for i, x in enumerate(o) if NICHE in x)] = inside(NICHE, *dark)
    o[-1] = at(192, 446, dot(0, 0, 38, AIR, 5), dot(0, 0, 30, NIGHT, 3.4), hatch(ell(0, 0, 26), 38, 7, 2, PLUM))
    return o


FIG = {**{f.__name__: f for f in (aries, taurus, gemini, cancer, leo, virgo, libra, scorpio, sagittarius, capricorn, aquarius, pisces, serpentarius)}, "example-lantern": lantern}
if __name__ == "__main__":
    a = sys.argv[1:]; bare = "--empty" in a; to = a.pop(a.index("--to") + 1) if "--to" in a else None; moods = a.pop(a.index("--moods") + 1) if "--moods" in a else None; a = [x for x in a if x[:2] != "--"]
    job = lambda k, name, fig: (name, bolder(niche(els[k], k, fig, disc=PLUM if k == "libra" else GLOW)), 384, 512, False, 2.6)
    if bare: save([("ui/niche", bolder(empty()), 384, 512, False, 2.6)], 2, 86, to or OUT); sys.exit()
    if moods: save([job("example-lantern", "example-lantern" + n, lantern(m)) for n, m in folk.MOODS], 2, 90, moods); sys.exit()
    for root, some in ((OUT, [k for k in a or FIG if k != "example-lantern"]), (MOD, [k for k in a or FIG if k == "example-lantern"])):
        if some: save([job(k, "reader/" + k, FIG[k]()) for k in some], 2, 86, to or root)
