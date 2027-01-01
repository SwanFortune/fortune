# The pictures, rendered

**What the game looked like before `art/ink/`, which draws every picture in it now.** Run
one of these and it writes over a drawing. Still used: `glyphs.py`, by
`art/ink/readers.py` and `art/ink/tube.py`.

3D models built in
Python, rendered with Blender's Cycles. They are stand-ins. A `.png` of the same
name wins over any of them (`godot/docs/ART_GUIDE.md`).

```
python3 -m venv ven && ven/bin/pip install bpy pillow scipy fonttools
export PARLOUR_ART_TMP=/somewhere/for/scratch
ven/bin/python art/blender/cards.py the-moon --draft
```

| Script | What it writes |
|---|---|
| `room.py [table\|door\|wall]` | the three views, one picture per light, and `layout.json` |
| `sprites.py` | the cup as it empties, and what cards leave on the table. After `room.py`: it adds to `layout.json` |
| `minitel.py` | the Minitel face on, what shines on it, and where its glass is. After `room.py` too |
| `tube.py [name …]` | the pictures the Minitel can show |
| `cards.py [slug …]` | the cards |
| `readers.py` | the medallions |
| `wood.py` | the grain of the panels and buttons |
| `folk.py [slug …]` | the ten people, facing you: body, heads and eyelids in pieces, and the framed portrait (three moods each) |
| `sitters.py` | the portraits before `folk.py`; kept because `tube.py` draws the Minitel's pictures with its heads |
| `back.py`, `paper.py`, `seal.py` | what a card is made of |

`--draft` is fast and small, to look at a composition; run it again without
before committing. `lib.py` holds the props and materials, `glyphs.py` the twelve
signs as strokes. Run one script at a time: two at once write the same scratch
textures, and one of them renders with a texture missing.

After a new picture: `godot --headless --path godot --import`, then
`godot --headless --path godot -s tests/gen_art_manifest.gd`.
