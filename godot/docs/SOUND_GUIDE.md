# Sound — what the game asks for, and how to deliver it

The companion to `docs/ART_GUIDE.md`, and built the same way: the game runs
with **no audio at all**, every sound is looked up by name and falls back to
silence when it is missing, and it improves one file at a time as real work
lands. Nothing here ever needs a code change.

## The short version

1. Look at `godot/data/base/sounds.json`. Every key is a moment in the game.
2. Put your file at `godot/assets/audio/<key>.wav` (or `.ogg`, or `.mp3`).
3. Set that entry's `"status"` to `"final"` (or `"wip"` while it is still a
   rough take).
4. Run the tests. `tests/test_audio.gd` will tell you if it does not load, if
   the file is somewhere no cue looks for it, or if an entry claims a file that
   is not there.

You do not need to open the Godot editor and you do not need to import
anything — the loader reads audio files from bytes at runtime, precisely so
that dropping a file in a folder is all it takes. (Same for a mod's audio in
`user://mods/`, which the editor's import pipeline can never reach.)

## Everything the game announces

Listed in `Audio.EVENTS` in `godot/autoload/Audio.gd`, which is the authority:
`sounds.json` must cover exactly those keys and no others, and
`tests/test_audio.gd` fails if the two lists drift apart in either direction.

**What you hear is the table**: paper, wood, china, brass, an ember, breath, low
strings, a small music box. Close, warm, never shrill. Nobody in this game is
frightening, and losing is somebody disappointed, not a buzzer.

| key | when it is heard | notes |
| --- | --- | --- |
| `knock` | three raps on the map; one when you listen at the door | the sound the whole run is counted in |
| `door_open` `door_shut` | somebody comes in, or goes out | quiet: it is behind them |
| `unfold` | a paper person opens in the doorway, or gets up | four folds in a quarter of a second |
| `step` | each foot, on the drawing that puts it down | 2 coming, 3 going home, 4 slower ones going away |
| `sit` | they come down into the chair | the only one of these with motion off |
| `card_draw` | a card arriving in hand | **once per card**, five in half a second |
| `card_raise` | a card standing up under the pointer | nearly nothing: it follows the mouse |
| `card_lay` | a card leaving the hand; and each card as the reading is read out | the most-heard sound in the game |
| `card_back` | the last card taken back | |
| `card_link` | read out: the card carries on the line | **one note.** The game climbs it (`climb`), so deliver only the lowest |
| `card_pierce` | read out: straight through their denial | |
| `ember` | read out: a ONCE card spoken for good | short |
| `wall_hold` | read out: their denial holds some of it off | not a no, a not yet |
| `card_discard` | the hand swept; also under `wall_hold` and `burn` | one per reading |
| `reading_resolve` | the reading lands on them | the one moment that should feel like an event |
| `reading_held` | the same moment, when nothing got through | the same beginning, and it does not open |
| `light_runs` | light runs down the crack in their face | starts 0.28 s after the reading lands, and the light takes 0.67 s |
| `sitter_win` | they go home whole | the evening's tune, **finished**: the only place it is |
| `sitter_lose` | they leave as they came | half of the same tune, low |
| `coin` | centimes changing hands; and a card paid as faith | |
| `mark_on` | a mark comes onto your hand to stay | |
| `note_found` | a scrap of paper with a Minitel code | |
| `minitel_page` | a page coming down the line | |
| `burn` | the card you chose goes in the fire | |
| `sip` | your own cup | up at 0, back on its saucer at 1.05 s |
| `cup` | a cup put down for somebody (POUR THE TEA) | china on wood through a cloth, lower than your own; as the cup lands, half a second after the card |
| `coat` | their coat going up on the hook (TAKE THEIR COAT, THE SUN) | wool, and a wooden peg |
| `petals` | the light coming down in petals, behind somebody mended | cut paper, under `sitter_win` and never over it; not heard where there are none to see |
| `chair` | the chair kicked over, and what is on the table rattling | a drag, then the back of it. Not a crash |
| `ui_move` | keyboard/gamepad focus moving | **every** arrow key: the quietest thing in the game |
| `ui_press` | a button or row being activated | not heard when the press lays a card |

Some are asked for by the screen they happen on. Some are named in `feel.json`
(`"sound"`), and are heard on the instant something sparks or shakes. A thing that a card
leaves in the room is named in `room.json`, on its line of `props` (`"sound"`), and is heard
as it lands. The rest
`Audio.gd` notices for itself; see the end of that file.

With motion off nobody walks, so there are no steps and no door, and no petals come
down; everything else is still heard.

## Spec

- **Format**: WAV (uncompressed PCM, 8- or 16-bit, mono or stereo), OGG
  Vorbis, or MP3. OGG is the sensible default for anything longer than a
  second; WAV is fine and lowest-friction for the short ones.
- **Sample rate**: 44.1 kHz, or 22.05 for anything with nothing above 10 kHz in
  it, which is all of ours: the page is downloaded on phones, and it is half the
  weight.
- **Weight**: all of the audio together stays under 1.35 MB as it is packed (a WAV
  goes in at about a fifth of its size, an OGG at a tenth more than its own). A test adds it up.
- **Mono** for everything in the table above. These are diegetic objects on a
  table, not a score; stereo width on a card flip mostly reads as a mistake.
- **Length**: the card and UI sounds want to be under ~250 ms. `sitter_win`
  and `sitter_lose` can run to a second and a half.
- **Level**: every file equally LOUD, and `gain_db` says how loud it is in the game.
  Ours are at −24 dB over their loudest tenth of a second, A-weighted, peaks under
  −3 dBFS; `tests/hear_sounds.py` measures it. Matching peaks instead makes a knock
  half as loud as a note.
- **On a phone** there is nothing below about 350 Hz. A door made only of its low
  notes is silence there.
- **No silence at the head.** A leading gap reads as input lag.

## The registry

`data/base/sounds.json`, one entry per event:

```json
"card_lay": { "status": "final", "gain_db": -6.0, "pitch_jitter": 0.05 }
```

- `status` — `placeholder` → `wip` → `final`, and it must be one of those three
  words (`tests/test_audio.gd` checks every entry against `Audio.STATUSES`, and
  checks that this list and that one still say the same thing). `placeholder` is
  a synthesised stand-in, `wip` is a real recording that is not yet the one that
  ships, `final` is delivered. It does not change playback — but it is not only
  bookkeeping either: the credits screen counts it, so a track marked `final`
  with no file behind it is a claim the game makes to the player, and the same
  test fails on it.
- `file` — optional. Defaults to `assets/audio/<key>.wav`. A bare filename
  resolves under `assets/audio/`; a `res://` or `user://` path is taken as-is,
  which is how a mod points at its own folder.
- `takes` — how many recordings there are: `card_lay.wav`, `card_lay_2.wav`,
  `card_lay_3.wav`. The same one never comes twice running, which is what stops a
  hand of cards sounding like a machine. **If you deliver one take where there were
  four, set this to 1**, or yours is shuffled in with the stand-ins.
- `gap` — seconds in which a second one is not heard. For what is announced twice.
- `over` — what it stands in for when both come from one touch: `card_lay` is heard
  instead of the click that laid it.
- `climb` — semitones, one further along at each play while the line holds.
- `gain_db` — trims a sound that lands too loud without re-rendering it.
- `pitch_jitter` — varies pitch by ± that fraction on each play. It exists for
  `card_draw`: five identical clicks in a row sound like a machine gun, and
  0.07 is enough to stop that. Leave it at 0 for anything melodic.

---

## The score and the room

Two more channels, added after the one-shots: **music** (five cues) and
**ambience** (the room tone under everything). They live in
`data/base/music.json`, on their own AudioServer buses with their own sliders,
and they loop until something replaces them — a screen change crossfades rather
than cutting.

| Cue | Kind | Where it plays | What it is |
|---|---|---|---|
| `parlour` | music | menu, sign, records, library, rules, credits, Minitel, mods | A room with the lamp on and nobody in it yet. |
| `the_evening` | music | the map, and every choice screen | The night's plan in front of you. Walking pace, a little expectant. |
| `the_table` | music | a reading | The quietest of them by a distance. Somebody is talking over this and the cards are the event. |
| `the_table_warm` | layer | over `the_table` | **As loud as the person is mended.** Silent when they sit down, all there when they are whole. |
| `the_mayor` | music | the last half hour of the third night | The only track allowed to be uncomfortable. Asked for by **who is at the door**, not by the screen. |
| `after` | music | the end of a run, win or lose | What is left when the knocking stops. |
| `rain` | ambience | all night, under everything | The room: weather on the far side of the glass. |
| `fire` | layer | over `the_table` and `the_mayor` | The glow behind them, as embers. A third of it is always there; the rest comes as they are mended. |

**A layer** is an entry with `with`: the cues it plays over. It begins on the same
instant as they do, and its volume runs from `least` (0..1) of itself to all of
itself, by how mended whoever is at the table is. `the_table_warm` must be **exactly
as long as** `the_table` (a test checks), so that the two stay in step.

**Spec for these.** OGG Vorbis, 44.1 kHz, **stereo is right here** (unlike the
one-shots), and they must **come round in silence**: fade to nothing in the
last second or two, and begin from nothing. On a desktop the join is exact, but a
browser starts the file again a few hundredths of a second late (measured: 70 ms),
and a note held over the join is cut and struck again. A test checks this too.
Nothing needs to be through-composed. Normalize
to about −6 dBFS and let `gain_db` do the trim: the defaults in the registry sit
between −13 and −22 dB, because this is a game somebody plays in the evening
with the volume low.

**Tone.** Small French village, more weather than money, 1980-something. Warm
and melancholic, a little spooky, funny in a dry way — the same brief as the
art. An upright piano nobody has tuned in a while, a bit of tape hiss, a room
with hard walls. Not orchestral, not synth-wave, not sad-piano-over-nothing.

**Length of the ambience** matters more than its content: `rain` is under the
whole game, and two minutes is what it takes before the ear stops finding the
seam. Ours is 40 seconds, for the sake of the download, with a lull at the join.

### Where a stock track can come from

Royalty-free is fine and probably right for the first pass. The sources worth
knowing, in order of how little they ask of you:

- **freesound.org**, filtered to **CC0** — the best place for rain, a fire, a
  room tone, a clock. Attribution not required on CC0, but the credits screen
  will take it anyway.
- **OpenGameArt.org**, filtered to **CC0** — game music written to be looped,
  which is the hard part.
- **Pixabay** and **Mixkit** — their own licences, no attribution required, no
  account needed. Quality varies wildly; listen to the loop point.
- **Kevin MacLeod / incompetech** — CC-BY, so it must be credited. Enormous,
  well-recorded, and a lot of it is exactly this register.
- **Free Music Archive**, filtered to CC0 or CC-BY.

Whatever you take, **write the licence down**: put the source and the terms in
that cue's `notes` in `data/base/music.json`, and the credit line goes in
`Version.credits()` — the credits screen already has a "Music and sound" line
waiting for it.

## About the sounds that are in there now

They are **placeholders, and nobody has listened to them.** They are made by
arithmetic (`tests/gen_sounds.py` for the moments, `tests/gen_music.py` for the
loops), each out of a model of what it is: ticks for paper, the few notes of a plank
for wood, a clamped bar for the music box. They share one small room, one scale (A
minor without its two arguing notes) and one little tune. What could be measured was:

```
python3 tests/hear_sounds.py --sheet /tmp/sounds.png
```

prints the level, the brightness, when each first speaks, and what a phone's speaker
loses of it, and draws every one. That says a sound is not late, not shrill, not cut
off and not louder than its neighbour. It does not say it is any good.

**Judge these five first**, on a phone and then with headphones:

1. `card_lay`, twenty times running. It is most of what this game sounds like.
2. `reading_resolve` followed by `light_runs`: the moment the reading pays.
3. The three `knock`s: somebody at a door, and not a threat.
4. `the_table` with `the_table_warm` coming up over it, for ten minutes: is it
   company, or is it a hum?
5. `card_link` climbing over a line of four or five cards: a small pleasure, or a toy?

Every one is marked `"status": "placeholder"`, so the list of what is still stand-in
is the list of entries with that status. Dropping a real file in is one copy, one
`status`, and `takes` if there were several. The scripts need numpy, and ffmpeg for
the loops; nothing in the game does.
