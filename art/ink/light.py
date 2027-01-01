"""How much each picture weighs in the game a player downloads.

    python light.py        after a new picture's first import; then import again

Godot packs its own copy of every picture, made as the .import file beside it says, and
its own settings are for a painting. These are flat colours in an ink line: they lose
nothing that shows at a lower quality, and a card is never shown wider than 200 pixels.
The files in assets/art keep their full size: an illustrator works over those."""
import glob, os, re
from ink import OUT
# folder: (longest side, 0 for as drawn; quality)
KEEP = {"card": (512, .66), "reader": (512, .66), "sitter": (512, .66), "pieces": (0, .66), "room": (0, .68),
        "minitel": (0, .66), "prop": (0, .72), "ui": (0, .80), "mark": (0, .72)}
for f in glob.glob(os.path.join(OUT, "**/*.webp.import"), recursive=True):
    at = os.path.relpath(f, OUT).split(os.sep); side, q = KEEP["pieces" if len(at) == 3 else at[0]]; was = open(f).read(); t = was
    for key, v in (("compress/mode", 1), ("compress/lossy_quality", q), ("process/size_limit", side), ("mipmaps/generate", "true")): t = re.sub("(?m)^%s=.*$" % key, "%s=%s" % (key, v), t)
    if t != was: open(f, "w").write(t); print("lighter", os.path.join(*at))
