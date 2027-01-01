# Art guide — Parlour

Everything the game needs drawn, what size to draw it at, where to put the
files, and how to tell the game a piece is finished. Written for the artist;
no Godot knowledge needed, and you never have to touch code.

The authoritative checklist is **`data/base/art_manifest.json`** — it's
generated from the game's real content, so it can't drift out of date. This
document explains how to read and use it.

---

## The short version

1. Draw a piece at the size given below.
2. Save it as a PNG to `assets/art/<kind>/<slug>.png` — the `<kind>/<slug>`
   part is exactly the asset's id in `art_manifest.json`.
3. In `art_manifest.json`, find that asset and set `"status": "final"` (or
   `"wip"` while you're still iterating).
4. The game picks it up on next launch. No code change needed.

Anything with no art yet keeps rendering the current placeholder, so the game
is always runnable — art can land one piece at a time, in any order.

**Your PNG always wins.** Much of the game already has a picture: a `.webp`,
drawn by a script, status `wip` in the manifest: a tarot woodcut seen at night by one
lamp. `art/ink/reference.webp` is the look the author chose, and `art/ink/README.md` its
nine rules and its palette: start there. Those are stand-ins you can draw over, replace
or push further. Save
`the-moon.png` beside `the-moon.webp` and yours is the one shown; delete yours
and ours comes back. Never edit a `.webp`: it is written again by the
scripts in `art/ink/`.

---

## Sizes and formats

### Card art — **768 × 576 px**, 4:3 landscape, PNG (RGBA, transparency OK)

- **The whole image is shown. Nothing is cropped and nothing is drawn over
  it.** The card holds a window of exactly this shape open — you can see it as
  an empty recess on every card in the game today — and the numbers, the name
  and the badges are all outside it, above and below. There is no safe zone to
  work around because there is nothing to work around.
- It's displayed at about **108 × 81** in the player's hand, so **it has to
  read at thumbnail size**. One clear silhouette beats fine detail. The 768
  source gives us headroom for a zoomed card-inspect view later.
- A piece delivered in some other shape still works — it fills the window and
  loses whatever hangs over the edges — but 4:3 is the shape that loses
  nothing, and `tests/test_art.gd` will tell you the size was not the one asked
  for rather than let it through quietly. See "Checking a delivery" below.
- The window's shape lives in `UIKit.ART_WELL`; `tests/test_art.gd` fails if
  this line and that constant stop agreeing, so the number above cannot go
  stale without somebody being told.

### Portrait art (sitters and readers) — **768 × 1024 px**, 3:4 portrait, PNG (RGBA)

- **The whole image is shown, nothing is cropped.** The slot is the same 3:4
  shape, on the reading screen and on the sign-select list alike. The only
  thing drawn over a portrait is the composure glow, and that is a rim a few
  pixels deep at the edges — the face is never tinted.
- **Sitters** are the villagers who sit across the table from you — this is
  the face the player watches for a whole encounter, and the one that visibly
  softens as their composure fills. There can be **three faces**: `<slug>.png`
  as they arrive, `<slug>-softer.png` once a third of the way there, and
  `<slug>-mended.png` near the end. The game fades from one to the next as the
  reading lands. Only the first is needed: draw one, and it is their face
  throughout — ours never takes over from a drawing halfway.
- **Readers** are the fortune-teller the player chooses to *be*, shown on the
  sign-select screen.

### Somebody in the room — pieces, **800 × 800 px** each, PNG (RGBA)

In a reading the person is not a framed portrait: they sit behind the table, facing
you, breathing, blinking and turning toward the card you are on (`scenes/Sitter.gd`).
That is made of pictures laid over each other, all the same square, in
`assets/art/sitter/<slug>/`:

| file | what is on it |
|---|---|
| `body` | shoulders and clothes, down past the bottom edge |
| `head`, `head-softer`, `head-mended` | the head, in the three moods |
| `lids`, `lids-softer`, `lids-mended` | the closed eyelids only, over the head |

A missing mood uses the plain one. **A single drawn portrait wins over all of it**: put
`sitter/<slug>.png` in and that is what is shown, framed, as before. Ours come from
`art/ink/folk.py`, which draws the pieces and the portrait together.

### The card back — **496 × 688 px**, the card's own shape, PNG (RGBA)

- One drawing for the whole deck: `assets/art/ui/card-back.png`.
- Shown entire, nothing masked: round the corners yourself if you want them
  round.
- Seen on the pile on the table (about 61 × 85 px at 720p, a little crooked)
  and full size (124 × 172) on each card as it is dealt to the hand and turns
  over. A strong, simple silhouette reads on the pile; the detail is for the
  moment it flies.

### Marks (rings, tattoos, scars, boons) — **256 × 256 px**, square, PNG (RGBA, transparent)

- One drawing per mark or relic, `assets/art/mark/<slug>.png`; the slugs are
  the `mark/…` rows of the manifest.
- Worn on the player's hands at the bottom of the reading, where the mark's
  `on` field says: a finger, the thumb, the nails (the one drawing on all four
  fingertips), the back of the hand, the wrist, the knuckles, or held above.
- **Draw it with its top toward the fingertip.** A ring is turned to lie across
  the finger it is on, and ink to run along it.
- **Small.** A ring is about 10 px across at 720p, a tattoo on the back of the
  hand about 15. A shape and a colour, not detail.
- The studio's HANDS tab shows one mark at a time, or all of them at once.
- **The seven rings, the salt under the nails and `prop/lamplight` are not waiting
  for you.** They have no file and never had one: the game bends each ring round
  its finger, fills the nail it is under, and lays the light over the room. Their
  rows say so (`drawn_by`). A PNG of yours still wins, but the square you are given is
  as wide as a finger and half as wide as a wrist, so a ring in it stops at the
  edge of the skin: ask for the sizes in `Table.MARK_ART_SIZE` to be changed first.

### File naming

Lowercase, hyphen-separated, accents stripped — always exactly the asset id
from the manifest:

```
assets/art/card/pour-the-tea.png
assets/art/card/the-high-priestess.png
assets/art/sitter/mme-perrot.png
assets/art/sitter/pere-renaud.png      (Père Renaud — accent dropped in the filename)
assets/art/reader/serpentarius.png
```

Accents are stripped from filenames on purpose so they stay portable across
Windows/Mac/Linux and safe inside Steam Workshop archives — the accented name
still displays correctly in-game, it's only the filename that's plain.

### Animation — a card or a portrait that moves

Any asset can be animated, two ways, whichever the animation tool exports:

- **A folder of frames**: `assets/art/card/pour-the-tea/0001.png`, `0002.png`…
  — a folder named for the asset instead of the single PNG. Frames play in the
  order their names sort, the way a person counts (2 before 10). Each frame is
  the size a still would be.
- **A sprite sheet**: the usual `pour-the-tea.png` holding a grid of frames,
  each the still's size, with `"frames": [columns, rows]` in its manifest entry
  (and `"count"` if the last row is not full).

`"fps"` sets the speed (12 by default); `"loop": false` plays it once and holds
the last frame. Nothing else changes: the game gets an animated texture where
it would have got a still, so every card face and portrait slot animates
without knowing. Keep it short — 8 to 24 frames — since every frame is held
in memory at full size. `tests/test_art.gd` holds each frame, and each cell of
a sheet, to the size in the spec.

**The studio** (CREDITS → STUDIO, or `godot --path godot -- --studio`) shows
every asset as it looks now, copies the file name it wants, reloads the moment
a file is saved, and writes blank templates at these sizes. `docs/ATELIER.md`
is the same guide in French, for whoever is drawing.

### Checking a delivery

From the repository root:

```
godot --headless --path godot -s tests/test_art.gd
```

It prints how many assets are missing, delivered or work-in-progress, and it
names anything that will not reach the game:

- **a file that is not a manifest id.** `card/pour_the_tea.png` with an
  underscore, or a portrait dropped in `card/`, loads as nothing. The game shows
  its placeholder and says nothing, so this is the mistake worth catching first.
- **a size the spec did not ask for.** A card at 800×600 still works — it fills
  the window — but it is scaled to get there and reads softer than it was drawn.
- **a manifest entry marked `wip` or `final` with no file behind it**, which is
  the same mistake from the other end.

Every one of those is silent without this: the loader returns nothing, the
screen draws what it drew before, and the file looks delivered.

---

## Reading the manifest

`data/base/art_manifest.json` looks like this:

```json
{
  "spec": { ... the sizes above, in machine-readable form ... },
  "assets": {
    "card/pour-the-tea": {
      "kind": "card",
      "display": "Pour The Tea",
      "pool": "cards_minor",
      "element": "water",
      "rarity": "common",
      "archetype": "",
      "spoken": "pour the tea",
      "flavor": "It is for you as much as for them.",
      "status": "missing",
      "file": "",
      "notes": ""
    }
  }
}
```

Fields you'll **read** (generated — don't edit, they'll be overwritten):

| Field | What it tells you |
|---|---|
| `display` | The name as the player sees it. |
| `kind` | `card`, `sitter`, or `reader` — decides which size spec applies. |
| `element` | `fire` / `earth` / `air` / `water` / `none`. See the palette below. |
| `rarity` | `basic`, `common`, `uncommon`, `rare`. Rarer cards can be stranger and more elaborate. |
| `archetype` | `digging`, `switch`, `pinpoint`, `channel`, `timing`, or blank — the card's mechanical family. |
| `spoken` | The literal phrase the fortune-teller says, e.g. "pour the tea". **This is usually the single most useful field: it's the action to draw.** |
| `flavor` | The card's flavor line. Tone reference, and often the actual image idea. |
| `drawn_by` | Only on a row with no picture that is not waiting for one: what in the game draws it instead. |
| `pronoun` | (sitters) `he` / `she` / `they`. |
| `planet` | (readers) their ruling planet. |

Fields you'll **write** (yours; preserved when the file is regenerated):

| Field | What to put |
|---|---|
| `status` | `missing` → `wip` → `final`. |
| `file` | Usually leave blank — the game finds `assets/art/<id>.png` automatically. Only fill this in if a file lives somewhere non-standard. |
| `notes` | Anything you want to record — questions, "needs a redraw", references. Nothing reads this but us. |

**Regenerating:** when cards get added or renamed, someone runs
`godot --headless --path godot -s tests/gen_art_manifest.gd`. Your `status`,
`file`, and `notes` survive that. New entries appear as `missing`; removed
ones are reported in the console so nothing silently vanishes.

(The generator reads the game's *live* content, which includes any mods loaded
in dev, so it keeps only base-game records — a mod's cards and readers are its
own author's problem, and this list should be nothing but real work.)

---

## Elements — the colour language

Four elements run through everything. Each has a colour, an icon
(`data/base/icons.json`) and its name, always shown together, and a card is
dyed the colour of its own all over (`UIKit.card_face()`), so a picture sits in
a frame of that colour; art doesn't have to match the colour literally, but it should
feel like it belongs to that family.

| Element | Icon | Colour | It means | The game's own words for it |
|---|---|---|---|---|
| Fire | flame | warm orange `#D97F4C` | Empowerment, reckless action | "Take it. Refuse. Backflip. Scream. Destroy it. Action." |
| Earth | cube | green `#8FBF6B` | Anchoring, the material world | "Coins, calluses, taxes, dates, the material world." |
| Air | wind | pale gold `#D9C87A` | Understanding, intellect | "Naming it. The family, the pattern, the plot." |
| Water | drop | blue `#5B9BD5` | Feeling, emotion | "Nodding, tea, silence, sitting closer, hugging." |
| Neutral | ring | grey-beige `#B3A899` | The plain human basics | The seven "basic decency" cards every reader starts with. |

The UI background is nearly black (`#150c1c`, the dark of a plum) with bone-coloured text, so art
sitting on it wants enough internal contrast not to disappear.

---

## Tone

Small French village, somewhere with more weather than money. You are the
village fortune-teller, and you are a fraud — but the people who sit down
across from you are in real trouble, and what you do to them is basically
counselling. The comedy and the ache are the same thing.

The cards are not spells. They're what a person actually does in a room with
someone who's upset: pour the tea, ask about the family, say their name, sit
in the silence, kick the chair over. **Draw the gesture, not the magic.**
Tarot iconography is the wrapper, not the content — a card called
"The Emperor" can be a heavy kitchen table.

Melancholic, warm, a bit spooky, funny in a dry way. Not whimsical, not
grimdark.

---

## The full checklist

Everything below needs art. Counts as of the last manifest regeneration.

**Cards — 56 base game** (mods' own cards are not on this list):

- 7 **basics** — the "basic decency" cards, no element, every reader starts
  with all seven. These are seen most; worth doing first.
- 2 **chromatic** — no fixed element (they shift). Only Serpentarius starts
  with them.
- 31 **minor** — the elemental pool: 9 fire, 8 earth, 7 water, 7 air.
- 16 **arcana** — the Major Arcana. Rarest, strangest, most elaborate.

**Sitters — 10 portraits** (9 villagers + Mayor Havel, the boss). These carry
the most emotional weight in the game; the player stares at one for a whole
encounter.

**Readers — 13 portraits** — the twelve zodiac signs plus Serpentarius, the
thirteenth. Serpentarius is the odd one out by design: no fixed element,
rainbow/glitchy in the prototype, "nobody knows what you are and they come
anyway."

**Suggested order** (most player-visible first): basics → sitters → minor →
readers → arcana → chromatic.

Run this any time for the current state:

```
godot --headless --path godot -s tests/gen_art_manifest.gd
```

It prints a by-status summary (how many missing / wip / final).

---

## The room, the hands, and what is still drawn in code

| Where | What it is | Replaced by |
|---|---|---|
| `assets/art/room/` | The parlour, behind EVERY screen, in three views: the table, the closed door, and the wall | Your PNG, see below |
| `assets/art/ui/paper`, `seal`, `card-back` | The paper a card is printed on, the wax its price is pressed into, its back | `assets/art/ui/<name>.png`, at the size on its manifest row |
| `scenes/Table.gd`, `assets/shaders/hand.gdshader` | The reader's two hands, engraved in a shader | See "The hands" |
| `scenes/UIKit.gd` — `sitter_portrait()` | A drawn face, for a sitter with no picture at all (a mod's) | A portrait |
| `autoload/Icons.gd` | The small one-colour icons, from `data/base/icons.json`: the elements, the kinds of card and what an hour of the evening holds, cut like the signs on the cards; the zodiac, planet and archetype glyphs, in line, from the design document | FINISHED, not placeholders |

### The room

Each view is up to **three pictures of the same thing, one per light**, 2592 × 1440. Ours
are three for the table, two for the door and one for the wall: a light that is not there
is left out.

| File | What is lit |
|---|---|
| `<view>_lamp` | what the candle lights |
| `<view>_cold` | what the rain and the window light |
| `<view>_glow` | what shines by itself: the flame, the Minitel's tube, the shade |

`<view>` is `table`, `door` or `wall`. The game adds the three together and moves
each on its own (`scenes/Room.gd`): the lamp breathes, the rain passes over the
cold one, LIGHT THE LAMP turns the first up. To paint a view, save those you want as
PNG over a black background. If you paint a single lit picture, save it as
`_lamp`, and give plain black for any other we ship.

The frame a 16:9 screen shows is the middle of the picture, on its bottom edge;
the rest is there for wider and taller windows.

**The things on the table have to stay where they are**, or be moved in
`assets/art/room/layout.json`: it holds where the door, the cup, the Minitel and
the pile of cards are, and the game reads it to know what a click has touched.

**Every prop in it is something the game already says.** None were invented to
fill space:

| Prop | Where it comes from |
|---|---|
| The door | Someone knocks on it. A run ends when the knocking stops. |
| The coat on a hook | TAKE THEIR COAT, a basic card in every deck. |
| The cup of tea | POUR THE TEA and WARM THE CUP. |
| The Minitel | The 3615 screen (`docs/MINITEL.md`) dials it. |
| The cloth | SET DOWN THE CLOTH. |
| The lamp | LIGHT THE LAMP. |

If you add a prop, take it from the card list or the writing the same way. A
teapot is fine; a crystal ball is a different game. And everything above the
horizon is deliberately darker than the table, so it is recognised rather than
read: a prettier wall that makes a sentence hard to read is a bad trade.

### The Minitel, face on

What the 3615 screen shows is two pictures, the same size, one over the other:

| File | What it is |
|---|---|
| `room/minitel_front` | the machine under the lamp, on nothing, its glass left dark: the game prints there |
| `room/minitel_glow` | only what shines on it (the sap, the caps), on black. The game adds it over the first and makes it breathe |

It is a Minitel that grew: dark wet bark, moss, roots plaited round the glass,
branches, river stones for keys, a phial of sap at the side. No teeth and no eyes; it is a kind
thing. Paint `minitel_front.png` and our glow is left out rather than
laid on a drawing it does not follow; paint `minitel_glow.png` too and yours
breathes. If the glass moves, say where it is in `layout.json`
(`minitel_front.glass`: left, top, width, height, as fractions of the picture,
and `size`). The same machine stands on the table in the `table` view.

Its glass can show pictures: `assets/art/minitel/<name>`, about 2 to 1, high
contrast on black. Draw them any way you like; the game turns them into squares of
green light.

### The hands

The overlay that lists your relics is called YOUR HANDS, and the four kinds of
mark are rings, tattoos, scars and boons. A ring you win goes on a finger and
stays there for the rest of the run, where you can see it while you play. A
beautiful painting of hands with nothing on them would be a step backwards.

The marks can already be drawn one by one (above). The hands themselves MOVE:
they rest, lay a card, flinch (the `gestures` in `data/base/feel.json`,
`docs/FEEL_GUIDE.md`). A painted hand would need what `Table.hand_parts()` gives
today — where each finger, the thumb, the back and the wrist are — so each mark
can still be placed on it. Talk to whoever is doing the code before starting.
