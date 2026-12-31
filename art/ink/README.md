# How Parlour is drawn

`reference.webp` is the answer to most questions. A tarot woodcut, seen at night by one
lamp: ink line, flat colour and hatching, in front of a great cut-paper glow.

**Rules**
1. **Line.** Everything has an ink outline (`INK`), thicker outside (3.5 to 4.5) than
   inside (1.5 to 3), with a slight tremble. No black outline round a light.
2. **Colour.** Flats, from the palette in `ink.py`. Two tones per thing: lit, and in shadow.
3. **Half-shadow is hatching**, never a gradient. The only soft things are the glow of a
   flame, of the crack, and of what is alive.
4. **Light comes from behind and from the left.** People and hands: left lit (`FLESH`),
   right in shadow (`DUSK`), a band of hatching between, a thin `RIM` line on the far edge.
   The band is `gouge()` or `cuts()`: strokes thick in the dark and running out to nothing
   in the light, never ruled lines of one width.
5. **Green light (`LIVING`) is the Minitel and what has grown on it.** Nothing else.
6. **The cards are the lightest things on the table**: paper, one flat of their element,
   one object, big. Read at 100 pixels wide or drawn again.
7. **Faces** are frontal, hieratic, with long noses, heavy lids and almond eyes, like a
   court card. Beautiful, tired, dignified. Not dolls, not caricatures, not wood.
8. Quiet around, strong in the middle. Fewer things, larger.
9. Medieval and witchy, a little biopunk: herbs, roots, moons, suns, moths, bones of
   leaves. Kind. Nothing gory.

**Making a picture**: `from ink import *`, build a list of strings, `save([...])`.
Needs `node` with Playwright, and Pillow. After: `godot --headless --path godot --import`,
then `godot --headless --path godot -s tests/gen_art_manifest.gd`.

**Whose hand**: `folk.Face` draws every human face in the game, the court cards and the
signs included. A new person is a subclass with their own bones, not a new way of drawing one.
`marks.py` is what is worn on the hands, seen 20 pixels wide.

**Weight**: a new picture is imported heavy. `python light.py`, then import again.

An illustrator's own PNG beside any of these wins over it, as before.
`art/blender/` is what the game looked like until then.
