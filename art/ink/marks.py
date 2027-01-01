"""What a player wears on their hands: ink, scars, and the three small things held above
them (data/base/marks.json, relics.json).

    python marks.py [slug ...] [--to DIR]     writes assets/art/mark/<slug>.webp

On the hand the square is 20 to 40 pixels across, so eight units here are one of those: a
line under 14 is not seen, and a mark is one shape and at most one colour. The game drew
these before as a card's sign gone over twice, and they were hair on a thumb.

Everything on the skin has an edge the colour of the skin. On the hand nobody sees it but
the hatching, which stays off the ink; on the dark plate of a shop it cuts the mark out.

RINGS ARE NOT HERE, nor what is under the nails: scenes/Table.gd bends each round the
finger it is on, which a square picture cannot. All eight were drawn here once to be sure, and
looked at on both hands: the square is as wide as the finger, so the ring stopped at the edge
of the skin, and a bracelet was a sticker on the back of an arm."""
import sys
from ink import *
RED, CUT, PALE = FIRE, 15, "#fff1d2"
MARK = {}
ROOM = flat("M-20 -20H276V276H-20Z", "none")                                   # the tremble is only worked out over what is drawn, and it does not count the width of a line


def mark(fn): MARK[fn.__name__.replace("_", "-")] = fn; return fn
def worn(*d, edge=17):
    """`d`: (path, fill, stroke width). First the skin round all of it, then the ink."""
    return "".join(line(p, w + 2 * edge, FLESH) for p, f, w in d) + "".join(shape(p, f, w) if f else line(p, w) for p, f, w in d)
def turn(n, *r): return "M" + "L".join("%.1f %.1f" % (128 + r[i % len(r)] * math.sin(math.pi * 2 * i / (n * len(r))), 128 - r[i % len(r)] * math.cos(math.pi * 2 * i / (n * len(r)))) for i in range(n * len(r))) + "Z"


@mark
def smoke_in_the_throat():
    f = "M128 236C62 232 48 172 80 128C84 150 96 158 108 152C126 122 114 74 100 24C160 52 178 96 172 126C184 122 190 110 190 98C222 150 206 232 128 236Z"
    return [worn((f, RED, CUT)), flat("M130 214C100 210 98 176 124 152C128 172 154 172 152 192C150 206 142 214 130 214Z", FLESH)]


@mark
def a_tide_on_the_wrist():
    w = lambda y: "M28 %sC58 %s 78 %s 104 %sC130 %s 150 %s 176 %sC196 %s 212 %s 228 %s" % (y, y - 40, y - 40, y, y + 36, y + 36, y, y - 28, y - 32, y - 14)
    m = "M150 28C104 26 88 78 124 98C146 110 174 102 180 82C150 88 130 56 150 28Z"
    return [worn((w(156), None, 20), (w(212), None, 20), (m, RED, 6))]


@mark
def a_bird_on_the_thumb():
    b = "M20 84C62 66 96 82 120 116C126 78 150 44 206 22C190 58 188 82 172 112C188 110 204 114 216 124L240 134L214 142C206 166 178 178 150 174C126 196 92 214 46 230C62 208 66 200 74 188C58 192 42 192 28 186C60 170 84 154 96 140C80 114 56 98 20 84Z"
    return [worn((b, INK, 6)), flat("M176 146C190 146 202 144 210 142C202 160 180 168 158 164C160 154 166 148 176 146Z", RED), dot(196, 129, 6.5, FLESH)]


@mark
def a_twelve_point_star(): return [worn((turn(12, 112, 62), INK, 6)), dot(128, 128, 42, FLESH), dot(128, 128, 25, RED, 0)]


@mark
def a_split_knuckle():
    # sewn, and not by a surgeon
    c = "M16 146C56 112 92 124 124 122C160 120 196 98 242 104C206 128 170 146 132 148C92 150 54 142 16 146Z"
    return [worn((c, PALE, 11), *[("M%s %sL%s %s" % (x, y - 38, x + 14, y + 40), None, 14) for x, y in ((62, 136), (116, 134), (170, 126))], edge=12)]


@mark
def a_long_white_line(): return [worn(("M22 214C74 164 104 142 142 106C176 76 204 48 236 34C214 78 182 108 152 136C112 172 76 196 22 214Z", "#fffaf0", 13), edge=12)]


@mark
def a_wheel_in_the_palm():
    s = "".join("M%.1f %.1fL%.1f %.1f" % (128 + 26 * math.cos(a), 128 + 26 * math.sin(a), 128 + 104 * math.cos(a), 128 + 104 * math.sin(a)) for a in [math.pi * i / 3 + .26 for i in range(6)])
    return [worn((ell(128, 128, 92), None, 20), (s, None, 16)), dot(128, 128, 30, INK), dot(128, 128, 16, RED)]


@mark
def a_thread_around_the_wrist():
    band = "M6 150C60 172 90 160 128 150C166 160 200 172 250 150"; bow = "M128 146C96 84 40 78 42 114C44 146 92 154 128 146C164 154 212 146 214 114C216 78 160 84 128 146"; ends = "M124 150C112 176 100 192 80 222M134 150C146 178 160 190 182 214"
    o = [line(d, 34, INK) for d in (band, ends, bow)] + [line(d, 17, RED) for d in (band, ends, bow)]
    return [line(d, 48, FLESH) for d in (band, ends, bow)] + o + [dot(128, 148, 20, RED, 9)]


@mark
def ash_rubbed_into_the_wrist():
    # two fingers of it, dragged, and it has not gone out
    k = ([(44, 226), (70, 160), (92, 104), (132, 40)], [(110, 236), (128, 176), (152, 122), (196, 66)], [(176, 224), (188, 184), (204, 152), (232, 118)]); ash = "#4a3a4c"
    return [brush(p, 66, FLESH, .5, .5, .3) for p in k] + [brush(p, 42, ash, .4, .05, .3) for p in k] + [brush([(x - 9, y - 3) for x, y in p[:3]], 9, "#8a7684") for p in k] + [dot(66, 72, 17, RED, 9), dot(170, 26, 13, AMBER, 8)]


@mark
def a_drowned_sailors_mark():
    return [worn(("M128 74V222", None, 24), ("M78 104H178", None, 22), ("M34 156C44 236 212 236 222 156", None, 24), ("M16 182L34 146L62 172M194 172L222 146L240 182", None, 17), (ell(128, 46, 24), None, 17)), line("M94 80C140 96 160 124 112 146C82 160 108 190 158 192", 25, INK), line("M94 80C140 96 160 124 112 146C82 160 108 190 158 192", 11, RED)]


# ---- held above: not on the skin, so in full colour, with a line of light where the skin was
def held(*o): return list(o)


@mark
def a_steady_voice():
    b = "M128 48C172 48 182 90 186 134C188 162 204 176 222 190H34C52 176 68 162 70 134C74 90 84 48 128 48Z"
    return held(line(b + ell(128, 206, 18) + ell(128, 40, 13), 40, NIGHT), dot(128, 208, 21, AIR_D, 13), dot(128, 36, 15, AIR, 12), shape(b, AIR, 15), inside(b, flat("M146 30C156 100 156 150 166 200H240V30Z", AIR_D), gouge("M112 30C124 100 124 150 126 200H170C160 150 160 100 150 30Z", 38, 21, 13), line("M94 88C90 110 90 126 86 146", 13, GLOW)), line(b, 15), line("M40 186H216", 14), line("M14 74C4 104 4 130 12 156M242 74C252 104 252 130 244 156", 12, RIM))


@mark
def a_glass_of_water():
    g = "M58 34H198L180 226H76Z"; w = "M54 104C84 90 104 118 132 104C160 90 178 114 206 100L190 240H60Z"
    return held(line(g, 36, NIGHT), flat(g, "#d9ecf0"), inside(g, shape(w, "#5f8fbe", 13), flat("M144 112C152 100 180 112 206 100V240H140Z", WATER), gouge("M120 116H152V230H116Z", 38, 21, 13), line("M82 126L90 190", 13, "#e4f0f4")), line(g, 15))


@mark
def usury():
    c = lambda x, y: dot(x, y, 66, NIGHT, 14, NIGHT) + dot(x, y, 60, AIR_D, 14) + inside(ell(x, y, 54), dot(x - 11, y - 6, 54, AIR), dot(x - 11, y - 6, 40, "none", 6, AIR_D)) + star(x - 6, y - 2, 2.7, INK) + line("M%s %sC%s %s %s %s %s %s" % (x - 40, y - 8, x - 38, y - 26, x - 30, y - 36, x - 16, y - 42), 11, GLOW)
    return held(c(92, 98), c(164, 162))


HELD = ("a-steady-voice", "a-glass-of-water", "usury")
def k_of(name): return name.split("/")[-1]


def bleed(im, col):
    """The colour of the edge, carried on under what is transparent. Shown at a tenth of
    its size, the black that was there came through as a grey line round every tattoo."""
    from PIL import Image
    im = im.convert("RGBA"); a = im.getchannel("A"); under = Image.new("RGB", im.size, col)
    under.paste(im.convert("RGB"), mask=a.point(lambda v: 255 if v > 250 else 0)); under.putalpha(a); return under


if __name__ == "__main__":
    a = sys.argv[1:]; to = a.pop(a.index("--to") + 1) if "--to" in a else OUT; a = [x for x in a if x != "--to"]
    for name, im in draw([("mark/" + k, [ROOM] + MARK[k](), 256, 256, True, 5.0) for k in a or MARK]).items():
        p = os.path.join(to, name + ".webp"); os.makedirs(os.path.dirname(p), exist_ok=True); bleed(im, NIGHT if k_of(name) in HELD else FLESH).save(p, lossless=True, exact=True, method=6); print("wrote", name, os.path.getsize(p), flush=True)
