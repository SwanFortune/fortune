# Porting notes — Parlour v23.dc.html → Godot

This is a **vertical slice**: the full data model, the full scoring engine,
and a complete (if plain) playable loop from sign-select through three nights
to an end-of-run screen — built to prove the architecture and the mod/Workshop
story, not to be the finished game. Below is what changed on the way over,
and what's deliberately not here yet.

## A card that printed a zero the specification never prints

`Rules.auto_text()` generates the mechanical text of all fifty-six cards, and it
asked whether a field was PRESENT where `autoText()` asks whether the number is
TRUTHY. The same thing until a card carries 0, and then the port printed
"+0 more if you say it first.", "Restores 0 more if it is the only thing you
say." and "No energy back." — that last one reaching a word the specification
can never print, since "no" sits at the head of its number list only to be
skipped over.

The Library is safe: it turns a 0 into an erased field before saving. But its
own panel reads "set a value to 0 to remove that effect from the card entirely",
which teaches precisely the idiom that fails when somebody writes a pack by
hand — and hand-written packs are what docs/MODDING.md is for.

Found by tests/test_against_the_prototype.gd the first time it was pointed at
autoText(): 304 of 600 generated cards read differently, every one of them this.

## The wall that followed a field nobody reads

This section used to be called "The wall the port regrew from the wrong
number", and it described a fix that was itself the bug. What is true:

In the prototype a piercing reader takes 4 off the wall FOR THE READING — the
wall a reading faces is `max(0, f.denial - 4)` — and the wall then regrows from
its own height: `resolveRead()` (~2185) does `f.denial += f.denialUp`, and so
does the prototype's own balance sim, `simFight()` (~1647). Pierce goes through
a wall; it does not knock it down.

The prototype's `simulate()` also returns `shieldNext: denial + f.denialUp`,
computed from the PIERCED figure. Nothing reads it. v20 showed it as a preview
("denial after this"), which disagreed with its own resolveRead; v22 removed the
preview and left the field. When the differential first compared every field of
`simulate()`, this one disagreed on 215 of 2000 readings, and `next_wall()` was
changed to grow from the pierced figure to match — making pierce COMPOUND. A
pierce mark held a Pisces wall at 4 for a whole fight where the prototype grows
it 4, 8 … 28, and against Taurus the wall shrank every reading: fights the
prototype loses, the port won.

Found by the same test once it played WHOLE FIGHTS through the prototype's own
`startFight()`/`resolveRead()` instead of comparing one reading's fields. The
lesson is the repository's usual one, one level up: a field in the
specification is a claim, and whether anything acts on it has to be checked
too. `shieldNext` is now left out of the reading comparison, and a check fails
the day the prototype starts reading it again.

Measured on PARLOUR_SEED=42, 6500 fights, the whole field at the default point
in the run: Scorpio 90.1% -> 83.0%, overall 88.6% -> 88.2%, no reader under the
floor. (The 47.4% -> 59.0% quoted for the earlier change came from a run whose
sample and seed were not written down, so it is not compared here.) `pierce.spare` stays.

## How this was ported

Read directly from `project/Parlour v23.dc.html` and `project/HANDOFF.md`
(line references are in each data file's `_comment` field and in
`autoload/Rules.gd`'s doc comments). The prototype's own recommended
extraction path — open it in a browser, use the CARD TABLE → HANDOFF tab to
export `parlour-data.json`/`parlour-rules.md` — was attempted first via a
headless Chromium (Playwright) so the port could be checked against generated
output rather than hand-transcription, but the prototype loads React/Babel
from `unpkg.com`, which this environment's network policy blocks (cdnjs was
tried as a substitute and is also blocked here). Hand-porting from source with
recorded line numbers was the fallback, and every data file names exactly
where it came from. **If you have unrestricted network access**, it's worth
generating the real `parlour-data.json`/`parlour-rules.md` per HANDOFF.md and
diffing them against `data/base/*.json` as a correctness check — nothing here
should meaningfully disagree, but it hasn't been machine-diffed against the
canonical export.

The scoring engine (`Rules.simulate()`) is checked against hand-traced
expected values for a handful of card/sign/reader combinations in
`tests/test_rules.gd` (run via `godot --headless -s tests/test_rules.gd`),
not against a live run of the original JS, for the same network-access
reason. It's a faithful line-for-line translation of `simulate()`/`linkOf()`/
`elOf()` from the source (see the doc comments in `autoload/Rules.gd` for the
exact correspondence), but treat it as unverified against the original engine
until someone can run both side by side.

## Deliberate judgment calls

The user asked for best judgment on these, flagged rather than silently made:

- **The dead "nerve" event rewards were rewritten, not ported as-is.** The
  source's `nerve`/spiral stat was removed from the design in chat11 (replaced
  by "hand discards every reading" as the pacing clock) but three event
  option rewards in `EVENTS` were never migrated off it — `+10 nerve now, +2
  for the rest of the run` and similar foot text currently do nothing in
  v23. `data/base/events.json` keeps the exact flavor text and the same
  two-choices-per-event shape, but replaces the reward with a flat faith
  payout on the affected options (see that file's `_comment` for the specific
  mapping). This is the most substantive content judgment call in the port —
  worth a second look from whoever owns the actual game design.
- **The tarot-cross slot labels (BEHIND/OVER/BENEATH/AHEAD OF, roman numerals
  I–IV) were dropped.** The source's own code comment says "the cross is only
  the order you speak in" — the positional mechanic they used to represent
  was removed back in the design's momentum-era pivots, leaving them as pure
  decorative labels for what is mechanically just a left-to-right line. The
  Reading screen shows laid cards as a plain ordered list. If the tarot-cross
  framing is wanted back as flavor, it's a UI-only addition — nothing in
  `Rules.gd` needs it.
- **Title: "Parlour," not "Bad Fortune."** The prototype's own title screen
  still renders "Bad Fortune" (an old working title from the very first
  design pivot) despite the project, `HANDOFF.md`, and the generated
  `parlour-rules.md` all calling it Parlour. Went with the name every other
  artifact agrees on.
- **Signs are all unlocked from the start**, matching v23's actual (if
  possibly unintentional) behavior — every reader's `unlock` field is `null`
  and nothing in the source gates sign selection despite a design chat
  mentioning an intended lock-and-unlock system. No meta-progression exists
  in this port; see "Not in this pass" below.
- **Relics and marks stayed as two separate data pools** (`relics.json`,
  `marks.json`) even though both just populate the same runtime `state.marks`
  list of passive bonuses — that's how the source keeps them (relics from
  elite wins, marks from events/shop, otherwise identical), and unifying them
  wasn't asked for.

## Not in this pass (by design, per the agreed scope)

- **Full visual fidelity.** No hand-drawn sign/element/planet SVG art (glyphs
  use the source's own unicode fallback character instead — see
  `UIKit.el_glyph()` — not the SVG path art), no booster-pack-opening
  animation, no letter-by-letter "mumble" reveal when a reading resolves, no
  cursor-following tooltip (Godot's native hover tooltip is used instead —
  see `UIKit.KEYS`/`card_keyword_tooltip()`). Card and portrait illustration
  is **not missing so much as pending**: the pipeline for it is built and
  tested (`autoload/Art.gd`, `data/base/art_manifest.json`,
  `docs/ART_GUIDE.md`), every asset falls back to a placeholder until
  delivered, and nothing needs a code change when art lands. A fan-of-cards hand layout and a
  procedural mood-reactive sitter portrait ARE in (see `UIKit.card_face()` /
  `UIKit.sitter_portrait()`), on the Reading screen specifically — other
  screens (PickScreen's reward/shop rows) intentionally keep the roomier
  full-text row style, since a considered reward/shop choice benefits from
  everything visible at once, unlike a hand you're scanning at a glance.
  Pixel-matching the source's design beyond that is a real follow-up task,
  not a rejection of the "recreate pixel-perfectly" brief.
- **The CARD TABLE dev UI's CARDS tab** (live-editing content in a running
  game — this port edits content by editing JSON directly instead). The
  AUDIT tab equivalent IS ported — see `Rules.fx_audit()` and
  `tests/test_content_audit.gd`.
- **Full Steam Workshop / Steamworks integration** — see `docs/STEAM_WORKSHOP.md`.
- **Any actual meta-progression content.** The unlock *mechanism* is now real
  (see below) but no base reader uses it; all 13 are still available from the
  first launch, which is the source's behaviour and not mine to change.
- **Real sound design.** The audio layer and placeholder sounds are in; they
  are stand-ins, and `docs/SOUND_GUIDE.md` is the brief for replacing them,
  exactly as `docs/ART_GUIDE.md` is for the art.

Save/resume, keyboard navigation, key rebinding, sound and the unlock
mechanism were all on this list and are now done — see below.

## Keyboard and gamepad

Buttons made with `UIKit.button()` were always reachable — Godot's `Button` is
focusable and works out its own focus neighbours from the layout. But every
*interesting* control in the game is a `UIKit.panel_button()` or a
`UIKit.card_face()`, and those are `PanelContainer`s, built that way for layout
reasons (see `panel_button`'s comment). A PanelContainer is not focusable and
handles no input of its own, so cards, map options, rewards, shop offers and
the Library's card list were **mouse-only**: a keyboard or gamepad player could
reach the menus and nothing else.

Both had a verbatim copy of the same click/hover block, each handling only
`InputEventMouseButton`. That is now one `UIKit.make_interactive()`, which also
sets `focus_mode`, draws a focus ring (`UIKit.FOCUS`, deliberately a different
colour from `GOLD` so a focused row is tellable from a merely gold-accented
one), and handles `ui_accept`.

Each screen then calls `UIKit.focus_first()` so the first key press does
something. The in-run screens pass their *content* container rather than
themselves — otherwise focus lands on the run header's DECK chip, which is
chrome, and the first press does nothing useful.

`tests/test_scenes.gd` asserts both halves: that every screen leaves something
focused (stub `focus_first` out and 16 screens fail; with it, none do), and
that pushing a `ui_accept` at the viewport on the reading screen actually lays
a card — driving the real routing rather than calling the handler directly,
since the routing was as much in doubt as the handler.

### Rebinding

Settings → CONTROLS lists five actions and rebinds any of them. `ui_accept` and
`ui_cancel` are Godot built-ins rather than actions this project declares —
deliberately, since `Button` responds to `ui_accept` natively and redefining it
would risk desyncing real Buttons from panel rows — but `InputMap` treats a
built-in like any other action, so they are on the list, being the two a player
is most likely to want moved.

Only an action's **keyboard** event is replaced; its gamepad button is left
alone, so a rebind never quietly costs a controller player their button.
Settings captures each action's shipped keyboard events at startup, because
applying an override erases them from the InputMap and "reset to default" would
otherwise have nothing to put back.

## Sound

`master_volume` and `muted` drove the real AudioServer master bus with nothing
on it. There is now an `Audio.gd` autoload with named moments
(`Audio.EVENTS`), a moddable `sounds` registry, and placeholder audio so the
bus carries something.

The sounds that ship are **placeholders** — synthesized by
`tests/gen_sounds.py`, marked `"status": "placeholder"`, and meant to be
replaced. This mirrors the art pipeline deliberately: `docs/SOUND_GUIDE.md` is
the composer's brief the way `docs/ART_GUIDE.md` is the artist's, and
`tests/test_audio.gd` asserts that `Audio.EVENTS` and `sounds.json` cover
exactly the same keys, so a renamed moment cannot silently stop making a noise.

Sounds fire from the **UI**, not from `Run.gd`, for the same layering reason
`Run.gd` emits translation keys rather than prose. `Reading.gd` already holds
`_justDrawn`/`_justDiscarded` snapshots for its animations, so audio and motion
read the same source and cannot disagree.

### A latent bug this uncovered

`Art.gd` resolved textures with `ResourceLoader.exists()` + `load()`, which
only works for assets **the editor has imported**. Art delivered later and
dropped into `assets/art/` has no `.import` file; art a mod ships in
`user://mods/` never can, since the importer only covers `res://` assets known
at export time. So the art pipeline worked for exactly the case that was never
going to be the interesting one — and `test_art.gd` could not see it, because
its delivered-art check skips itself while every asset is still `"missing"`,
which is always, until the artist delivers.

Both loaders now decode from bytes (`Image.load()` for art; a small RIFF/WAVE
reader plus Godot's runtime OGG/MP3 loaders for audio), and `test_art.gd`
writes its own un-imported file to `user://` to pin it down without needing any
committed art.

## The project did not work from a fresh clone

Found by bundling the repo, cloning it somewhere else and running the suite —
which nothing had done before, because this container had been warm since the
first commit.

Three of this project's scripts declare a `class_name` (`UIKit`, `RunHeader`,
`ModLoader`). A `class_name` global is only *declared* once Godot has written
`.godot/global_script_class_cache.cfg`, and that file is generated by the
**editor** and gitignored — correctly, it is a cache, not source. So on a fresh
clone none of those three names resolves. `Content.gd` failed to compile, taking
every autoload with it; every scene script failed to compile too, which meant
each scene instantiated **with no script at all**.

The failure mode is nasty precisely because it is quiet: scenes still load,
nothing crashes, and most of the suite still passes. What gave it away was the
keyboard-focus assertion — sixteen screens reporting "left nothing focused",
because the code that would have focused anything was not attached. A check
written for accessibility caught a total project failure.

All three are now `preload()`ed by path, which needs no registry. The
`class_name` declarations stay (they are useful in the editor); nothing depends
on them at runtime. This is the third time a bare global name has bitten this
port — see `Nav.gd`'s header for the other two, which were the same shape in
`-s` scripts.

`git clone` + run the suite is now part of what "green" means. It is the only
way this class of thing shows up.

## One engine version hid a bug for the whole port

The project targeted Godot 4.3 for no better reason than that 4.3 was the
binary available while it was being written. Retargeting to 4.7 turned out not
to be housekeeping: it exposed a bug that had been there since the first
commit.

JSON has no integer type, so Godot parses `"cost": 1` as `1.0`. The codebase
treats these as ints throughout — `int()` in scoring, `str()` on a card face —
and that appeared to work, because **Godot 4.3 renders an integral float as
"1"**. Godot 4.7 renders it as `"1.0"`. Under 4.7 every card in the game showed
a cost of "1.0" and a restore of "+5.0".

Nothing errored. All thirteen test files passed on 4.7 — none of them assert on
rendered card text. It took a screenshot under the new engine to see it, which
is the third time in this port that a visual check caught what the logic tests
structurally could not.

Fixed at the boundary rather than at the display sites: `ModLoader` now
converts whole-looking numbers to ints as JSON is read, so "a number that looks
whole IS an int" holds for base content and every mod at once, which is what
the code always assumed. Genuinely fractional values (an elite's `maxMul`, a
sound's `pitch_jitter`) are left alone. `tests/test_content_audit.gd` walks
every registry and fails on any whole number still stored as a float, so the
check travels to whatever engine anyone runs it on rather than depending on one
version's formatting.

4.7 is now the only version tested. Running the suite against both for a while
was worth it — it is how the above was caught in the first place — but keeping
a superseded engine green is upkeep the project is not being paid for, and the
guard that matters survived the retarget: `test_content_audit.gd` fails on a
whole number stored as a float regardless of how the engine renders it, so this
class of bug is caught by an assertion now rather than by owning two binaries.

## A soft-lock, found by playing whole runs

Every test covered a slice. `test_run.gd` drives one encounter to resolution
and stops; `test_scenes.gd` builds each screen against a state handed to it.
Nothing ever played a **whole run**, so night rollover, the boss, the shop,
elite twists, burning a card and `end_run()` had never happened in sequence —
and a state machine's bugs are exactly the ones that only appear in sequence.

`tests/test_soak.gd` now plays complete runs (40 by default), checking
invariants after every action rather than at the end: coin/faith/mended never
negative, the deck never emptied by burning, the screen always one Nav can
route, composure never past its maximum, and the run always terminating at
"over". It found one real bug immediately.

**READ IT could leave the game stuck.** `read_it()` returns early on an empty
line, faithfully copying the prototype (`readIt` does the same, and greys the
button out via `cannotRead`). But if nothing in hand is affordable *and*
nothing is laid, there is no legal action left at all — the reading cannot
resolve, the turn cannot advance, and the only way out is abandoning the run.

Two things were wrong. The port had inherited the *guard* but not the
*affordance*: the button looked live and silently did nothing, where the
prototype greys it. And the deadlock is real in both — the soak reaches it 7
times in 60 runs at `start_energy=1`, which is a supported setting, so it is
not theoretical.

`Run.can_read()` now keeps the misclick protection while a play is still
available and lifts it when there is none. Reading an empty line then costs a
reading and scores nothing: a bad move, but a legal one, and always better than
a stuck game. The soak asserts the way out actually advances the reading —
stub the fix back out and it fails rather than looping.

## Inert data, and a guard against more of it

The same bug happened four times on this port, and every time it was found by
accident: `Content.LOAD_EXAMPLE_MODS` (a constant nothing consulted, so the
setting it documented did not exist), every reader's `unlock` field, an elite's
`twist.t` sentence, and the `{S}`/`{es}` pronoun tokens. They share a shape —
data faithfully ported, plausible-looking, and inert. Nothing errors, nothing
looks wrong in a screenshot, no test fails; the feature simply is not there.

A grep finds them, so `tests/test_dead_content.gd` now does the grep on every
run: it collects every key across every record in every registry and fails on
any that appears in no `.gd` file, unless it is listed in `KNOWN` with a reason
(`dynamic` — read by variable; `dead` — genuinely unread, named so it stays
visible). It is a grep and says so in its own header: it proves a key is
mentioned, not that it is used correctly, so it under-reports. It does not
over-report, which is the direction that matters.

Running it turned up two more:

- **`card_effects`' `d`** — each effect's typical amount (draw 1, coin 3,
  next 4, solo 6). Nothing read it, so the Library's effect editor started every
  field at 0 and "give this card the solo bonus" was six clicks on a spin box.
  Now a one-click button per row.
- **`guard: 3`** on *Let Them Say The Worst Of It* — and this one is dead in
  the **prototype** too: it sits on that one card and appears in no scoring code
  on either side of the port. An abandoned mechanic, not a porting miss. Left in
  place (deleting it would discard the author's intention) and listed in `KNOWN`
  as dead (implementing it would be inventing a rule nobody wrote).

## Unlocks

Every reader carries an `unlock` field, ported faithfully and then read by
nothing — inert scaffolding. `Profile.gd` (cross-run stats at
`user://profile.cfg`, distinct from `Save.gd`'s run in progress) now evaluates
it, and the sign-select screen greys out a locked reader and says what it wants
rather than hiding it.

**No progression is invented for the base game.** All 13 base readers keep
`unlock: null`, and `tests/test_profile.gd` asserts it, so making the mechanism
work cannot quietly become a design change. The example pack ships a locked
reader so the feature is exercised rather than merely present. If a base reader
should ever be locked the obvious candidate is Serpentarius — "You were never
on the wheel" — but that is the author's call, not a porting one.

A `runs_started` stat was written and then dropped: there is no unambiguous
screen transition for it, it would have needed persistence calls inside
`Run.gd` to be honest, and no unlock condition wanted it.

## Save and resume

A run used to live only in memory: closing the game on night 2 threw away
everything. `autoload/Save.gd` now writes `Run.state` to `user://save.dat` on
every state change (coalesced to at most once a frame, plus a flush on the way
out), and the main menu grows a CONTINUE entry describing what it would resume
into. Two decisions in there are worth knowing about:

**store_var, not JSON.** `Run.state` is a plain Dictionary and JSON is the
obvious reach, but JSON has no integer type — every `hp`, `coin` and `denial`
would come back a float, and the places that render a number with `str()`
rather than `int()` would start showing "5.0". `store_var` round-trips Godot's
types exactly. `allow_objects` is false in both directions: a save file is a
file on disk that can be edited or swapped, and object deserialization would
let one execute code.

**The whole state is written verbatim; content is re-resolved on load.**
Writing it wholesale means a field added to a run later cannot be silently
dropped by a serializer nobody remembered to update. But `state` is full of
*copies* of content records, and restoring those verbatim would freeze the run
against the content as it stood when it started — a card retuned in the
Library, or a mod pack updated, would never reach the deck the player is
holding, and a deck could go on containing cards that exist nowhere. So on
load every content-derived record is looked up again by its stable identity (a
card by name, a reader or sign by key) and replaced with the current version,
keeping only what is genuinely per-run: a card's `uid`, a sitter's scaled
`max`/`denial`/`turns`, an elite's `twist`. A card that no longer resolves is
dropped and counted rather than kept as a husk — and the main menu stops on the
first CONTINUE to say how many went, rather than handing back a quietly shorter
deck.

A save is cleared rather than written whenever the screen is not a run in
progress ("sign" before one starts, "over" after one ends), so CONTINUE can
never drop a player into a finished run. `tests/test_save.gd` covers the
round trip mid-fight, the int-vs-float trap, re-resolution, a dropped card, a
corrupt file and a version-skewed one.

## The Mods screen

`ModLoader`, `CardEdits` and `Workshop` all ran with no interface at all: a
player could not see which packs were loaded, in what order, or which one
caused an error — errors were *counted* on the main menu but the messages went
to `push_warning`, so reading them meant launching from a terminal. Main menu →
MODS now lists every pack discovery found, in load order, with source,
priority, record counts and path; any pack but the base one can be switched off
(stored in the `disabled_mods` setting, keyed by pack id); load messages are
shown in full; and the Workshop section says plainly that it is not connected
rather than offering an inert button.

To make that possible `ModLoader` now *records* what it discovered
(`ModLoader.packs`, surfaced as `Content.packs`) instead of throwing the
manifests away after merging.

## Balance: Taurus and Virgo

`tests/balance_sim.gd` ports `simFight()`/`simSweep()`/`simGroup()` — the
source's own greedy-auto-player difficulty check — and runs clean against the
ported content. Two outliers came out of it, and both have now been changed;
this section records what was measured, what was changed, and what is still
open, because these are the only places the port deliberately departs from the
source's *rules* rather than its structure.

**Correcting an earlier note.** A first 600-fight pass reported "Taurus (sign)
32%" and "Virgo (reader) 100%, stands out high". The Taurus reading held up;
the Virgo one did not. At 6500 fights, Virgo is at the top of a five-reader
cluster (Virgo 100%, Aries 99.8%, Serpentarius 99.4%, Leo 99.2%, Cancer 99.0%)
rather than a lone outlier, and *four signs* sit at ~100%, not just one. The
smaller sample also conflated the Virgo reader with the Virgo sign, which are
unrelated mechanics. Treat any single cell below n≈300 as noise; run-to-run
variance at n=1300 measured ~3.5 points.

### Taurus (the sign) — 42% → 60%

Taurus is the only sign whose denial is a numeric **wall**: it starts at the
sitter's full denial and, in the source, is charged again in full every reading
while thickening without a ceiling.

Pinning the sign and sweeping all 13 readers against it showed the real
problem, which is not that it was hard but *what kind* of hard it was: win
rates ran from **18% (Gemini) to 100% (Virgo)** against the same sign. A flat
amount taken off the top of every reading turns any reading that lands under
the wall into exactly zero progress, so what decides the matchup is a reader's
*worst* reading rather than their average — which punishes precisely the
readers whose identity is building a combo, and rewards the ones with a small
reliable flat bonus. It was also a one-way spiral: falling behind thickened the
wall, which made falling further behind certain.

The wall now **drains** — whatever it absorbs is gone from it — and thickens 3
again after every reading, up to a ceiling of twice the sitter's base denial.
Same fiction (a cold shoulder you have to wear down), but a weak reading still
chips at it, so the sign is a buffer to break through against its own regrowth
instead of a toll. Measured after: Taurus **59.5%**, still comfortably the
hardest sign (next is Cancer at 73.6%), with the reader spread narrowed to
42–100%.

Both the drain and the ceiling live in the new `denial_wall` registry in
`fx.json`, and the growth rate stays in `denial_shield`, so this is retunable
(and mod-overridable) without touching engine code. An fx with no `denial_wall`
entry keeps the source's exact behaviour. Pisces (`tide`) did until whole evenings
were measured; see below.

### Virgo (the reader) — a design fix, not a win-rate fix

Virgo's passive (`white`) paid +3 to every elementless card. All seven basics
every reader starts with are elementless, so it was the only reader bonus that
was **unconditional** — no element to match, no ordering, no chain — on 7 of
the opening 10 cards. Those cards also dodge four of the twelve denials
(`norepeat`, `deadel`, `halfown`, and the sitter-element check all test
`el != ""`). It is now capped at the first two elementless cards per reading,
which puts it in the same family as Aries's "your first card restores +2" and
Cancer's "your last card restores +3". The cap is `fx.white.cap`; 0 restores
the source's behaviour.

Be clear about what this did and did not do: capping it moved Virgo from 3.28
to 3.70 average readings and **left the win rate at 100%**. Capping to 1 only
reached 98%. The ceiling is not Virgo — it is the difficulty of night 1 / step
3, which is what the source's baseline measures. Re-measured at night 2 /
step 6 the field separates properly with no 100% anywhere:

    reader:  Scorpio 26.0% … Virgo 97.2%       (overall 65.3%)
    sign:    Cancer 35.8%, Taurus 38.1% … Gemini 90.7%

So the remaining questions are the *opening* difficulty curve, four signs that
ask almost nothing early (Libra `halfown`, Virgo `norepeat`, Capricorn
`deadel`, Gemini `steal` — each of which can be a complete no-op against a deck
that happens not to care), and Scorpio the reader at 26% late. Those are design
calls on content, not port fidelity, and are left alone deliberately.

Re-measure with `godot --headless --path godot -s tests/balance_sim.gd -- <n>
[sign=<key>] [reader=<key>] [night=<n>] [step=<n>]`. Pin an axis when tuning
one cell — a whole-field sweep gives ~n/13 samples per reader and is too noisy
to read a real shift off.

### fill()/PRON — a missed port, not a balance question

Separately: sign rules are written with `{S}`/`{es}`/`{o}` pronoun tokens meant
to be substituted from the sitter's own pronoun at display time (source `PRON`
~1156, `fill()` ~1187). Nothing did the substituting, so every sign rule was
shown to the player raw — "{S} need{es} it to be a performance." The table is
now `data/base/pronouns.json` (a normal, moddable registry) and `I18n.fill()`
does the substitution *after* translation, so a locale supplies its own pronoun
words. `tests/test_i18n.gd` now asserts no sign, job or elite twist can leave a
`{token}` unfilled for any pronoun.

## The Minitel — an addition, not a port

Nothing in `Parlour v23.dc.html` has a Minitel in it. This is the one feature
in the project that is invented rather than ported, and it is recorded here so
nobody later mistakes it for something the prototype had.

It exists because the port grew two things the prototype did not have — a
profile that persists between runs, and an `unlock` field that finally does
something — and neither had a way for the player to *reach* them. A code you
type on a period-correct terminal is a way in that costs one screen.

What was deliberately NOT built:

- **A general effect language.** Three named levers (`grants`, `arms`, and the
  bare fact of having dialled) instead. Each can be validated by name; a DSL
  cannot, and the recurring failure this document keeps recording is content
  that loads clean and silently does nothing. `docs/MINITEL.md` has the
  argument at length.
- **Real content.** Two demonstrator codes ship, marked as such in their own
  `_note` fields, so the levers are exercised by the tests on real records.
  The codes worth finding are the author's to write.
- **A progress counter.** "3 of 8 services found" is a checklist, not a secret,
  and there is no honest total once a mod can add codes.

Two things fell out of building it that are worth naming. `Profile.unlock_text`
derived "Finish a run as %s" from any `includes` condition, which became wrong
the moment a second list stat existed — it now branches on the stat. And a
code's `screen` array keyed every line under one id, so a *translated* service
would have printed its first line four times over; invisible in English, where
every lookup misses and falls back. Both are guarded in
`tests/test_minitel.gd`.

## Settings, and the four rows that are not there

The settings screen grew from one scrolling column into a category rail when it
passed twenty rows. The layout is unremarkable; two decisions underneath it are
not.

**Every setting does something real, and the absences are the evidence.** There
is no music slider (there is no music), no screen-shake toggle (nothing
shakes), no gamepad-rumble row (nothing rumbles). Those are exactly the four
rows a settings menu accumulates by imitating other settings menus, and each
one would be the first control in this game that lies to the player. What did
get built is what could be wired: window mode, resolution, vsync and an fps cap
are real DisplayServer and Engine calls; the three volumes drive three real
AudioServer buses created at startup; text size and high contrast are read by
UIKit on every screen build. `tests/test_settings.gd` asserts DEFS and the
screen's section list cover each other exactly, so a setting can no longer be
added and then left unreachable — which is precisely what happened to the
`unlock` field for most of this port.

**The look settings are PULLED by UIKit, not pushed by Settings.** The obvious
design — Settings pushes `text_scale` and the palette into UIKit whenever they
change — does not work here, and the way it fails is the one this document
keeps recording. Settings is the first autoload, so when its `_ready()` runs,
I18n, Content, Rules and Art do not exist yet; UIKit refers to all four, so
`preload("res://scenes/UIKit.gd")` from Settings compiled to nothing
("Identifier not found: I18n") and every call on it failed silently. Deferring
the push would have fixed the compile and left an ordering hazard, since the
main scene is built before the first deferred call flushes. UIKit reading the
settings itself, at the top of `root_control()`, needs no ordering guarantee at
all. `tests/test_scenes.gd` asserts a built screen actually reflects both
settings, because a headless Settings test cannot load UIKit to check.

### A focus bug that only a rebuild could show

Building the rail surfaced a real bug in `UIKit.focus_first()` that had been
there since it was written. Screens rebuild by calling `queue_free()` on their
single root child and adding a new one; `is_queued_for_deletion()` reports only
on the node it is called on, so every Button inside that doomed subtree
answered "no", stayed in the tree until the end of the frame, and was the first
thing the focus walk found. Focus landed on a node that then vanished, and the
rebuilt screen had nothing focused — a keyboard or gamepad player was stuck.

It needed a screen that rebuilds itself in place to show up, and until the
settings rail there was not one. `UIKit.going_away()` now walks the ancestor
chain. A second, smaller version of the same problem sat next to it: Godot
places focus on a *disabled* Button quite happily, so the rail's disabled
"you are here" entry absorbed the focus and pressing Confirm on arrival did
nothing. `test_scenes.gd` now fails on both, and both were confirmed by
stubbing the fix and watching the test go red.

## The gamepad claim was not true

The controls pane told the player, in as many words, that the whole game is
playable on a gamepad and that rebinding a key leaves the pad button alone.
Neither sentence was true as the project loaded.

`parlour_deck` and `parlour_marks` had no joypad event at all — so there was no
button to keep, and a controller player could not open their deck or their
marks. Worse, and this is the one that matters: **`ui_accept` and `ui_cancel`
had none either**. A pad could move the highlight around every screen in the
game and never confirm anything.

The reason it stayed invisible is worth recording. `ui_left`, `ui_right`,
`ui_up` and `ui_down` DO arrive with their D-pad and stick events, so
navigation worked perfectly — which is exactly the half you notice. The comment
in `project.godot` asserting that the built-ins "already carry sensible
defaults on keyboard and gamepad" was written on the strength of that and was
half right. The existing test spot-checked `parlour_read`, which happened to be
the one action that did have a button.

`ui_accept` and `ui_cancel` are now declared explicitly with their keyboard
defaults plus A and B; the two overlay actions got the shoulder buttons.
`tests/test_settings.gd` fails if any action a player needs is left without a
joypad event, and the controls pane now SHOWS each pad button beside its key —
a promise about a button nobody can see is not much of a promise.

## The deck and marks panels were not modal

They are drawn over an in-run screen that is still live underneath, and every
single thing that makes a modal a modal was missing. Each failure was silent:

- focus stayed on the card behind the scrim, so a keyboard or gamepad player
  who opened their deck and pressed Confirm played a card they could not see —
  worse than a dead highlight, because something happens;
- pressing D again opened a second deck on top of the first;
- Escape closed nothing;
- the reading's own READ IT shortcut still fired at the board underneath.

`RunHeader.handle_shortcut()` now swallows everything while an overlay is open,
the overlay takes focus when it opens and gives it back when it closes, and the
shortcut that opened it closes it. All four are asserted in
`tests/test_scenes.gd` and each was confirmed by stubbing the fix.

### The `preload` trap, for the fifth time

Writing that test hit the same wall this document keeps describing, in its
worst form yet. `preload("res://scenes/RunHeader.gd")` inside the test script
resolves while the test is being COMPILED — before `godot -s` has registered
the autoloads — and RunHeader refers to `Run`, `UIKit` and `I18n`. It did not
merely fail locally: RunHeader stayed compiled to nothing for the whole
process, so every in-run screen lost its header and six unrelated cases in the
same file started failing. `load()` at call time is the fix, as it was the
other four times.

## Editing a card did nothing to the run you were in

`Run.state` is full of COPIES of content records — every card in the deck, the
reader, the sitter's sign. Reloading the registries does not touch them, so
after a content change a run in progress has to be put through `Save` to be
re-resolved against the new registries.

The Mods screen knew that and did it. The Library did not. So retuning a card
in the Library while a run was in progress changed the registry, left the deck
holding the old numbers, and the player watched their own edit do nothing for
the rest of the night — with the Library showing the new values the whole time.

The fix is not "add the missing calls to the Library". Four things need
reloading (Art, Audio, I18n, and the live run), the Library did two, the
Settings screen did three, and the next screen that reloads content would have
had to get the list right from scratch. `Content` now emits `reloaded` and each
subsystem connects to it in its own `_ready()`, in autoload order — so the list
cannot be got wrong once and copied wrong forever, and every caller is a single
`Content.reload()`.

## Two things about autosaving that nothing was checking

Persistence had good tests and a blind spot: every one of them wrote the save
itself and then read it back, so all of them would have passed on a build where
`Run.state_changed` was never emitted and the game autosaved nothing at all.

`test_save.gd` now plays whole runs and, after every single action, checks that
a state which actually moved also armed a save — comparing the state's own hash
before and after, so a Run method that mutates and forgets to emit is caught at
the action that did it. Deleting one `state_changed.emit()` from `lay_card()`
turns it red, which is how it was verified.

The second is the quit path. Writes coalesce through a dirty flag to one a
frame, which is right — `state_changed` fires on every card laid — but it
leaves a window where the newest action exists only in memory. A player who
lays a card and immediately closes the window is squarely in it. `_notification`
already flushed on the way out; nothing checked that it did.

## The mod loader had no test

An odd place for this project to have a hole. Mod support is what the port is
FOR, `docs/MODDING.md` makes specific promises about merge behaviour, and seven
distinct error paths had been written in the belief that a real pack would hit
them one day. None of them had ever run.

`tests/test_modloader.gd` now drives the loader with REAL PACKS written to
`user://mods/` and read back off the disk, rather than handing the merge
functions dictionaries. The promises are about files — a manifest that will not
parse, a listed file that is not there — and a test that skips the filesystem
cannot make them.

Nine of the ten checks passed on the first run, which is the good news: the
merge rules and the recovery-from-a-bad-file behaviour were genuinely correct,
including the load-bearing one — a pack with four broken files still loads its
good ones.

The tenth found this: **one unparseable `mod.json` produced four error
messages**. `_read_json` reported the parse failure and `_load_manifest` then
added "and it is not a JSON object" on top, which is a second message for one
fault; and `_load_manifest` was called twice per pack, once during discovery
for the `priority` field and again in the load pass, doubling both. The Mods
screen counts what it is handed, so a modder with one typo was told they had
four problems. Manifests are now parsed once and cached, and a null parse is
left to the message that already explained it.

## Nobody could build the game, and nothing tested that it starts

Two gaps that only showed up when the question became "what is missing for a
playable release" rather than "does this system work".

**There was no export configuration.** Not because it had been forgotten —
because `export_presets.cfg` is in the standard Godot `.gitignore` (it can hold
signing keystore paths and passwords), so anyone cloning this repo got a
project that could be run from source and not built into anything. It is
committed now, with the reason written into `.gitignore` next to it, and it
holds no secrets: codesigning is off on all three presets.

**Nothing booted the game.** `tests/test_scenes.gd` instantiates each screen
directly and drives it, which is the right way to test a screen — and means the
project's actual main scene, the one path every player takes and the only one
that runs on launch, had no coverage at all. What that cost: `Boot._ready()`
called `change_scene_to_file()` synchronously, which frees the current scene
while the tree is still adding Boot as a child, and Godot printed

    ERROR: Parent node is busy adding/removing children

on **every launch since the first commit**. Harmless, invisible to the suite,
and found only by exporting a build and running it. `tests/test_boot.gd` now
asserts the game reaches the main menu, and the README documents the one check
the suite cannot do for you — engine `ERROR` lines are not visible to GDScript,
so noticing them means running the game and reading the output.

## The interface did not scale with the window

Godot's default `stretch/mode` is `disabled`: the UI renders at 1:1 pixels
whatever the window size. Nothing had ever set it, because the whole port was
developed at the default 1152x648 — so the video settings added a commit
earlier made things worse rather than better. Going fullscreen on a 1080p
screen left the same small text stranded in more empty space, and `ui_scale`
was not a preference but the only thing making a large display usable at all.

`canvas_items` + `expand` now scales the interface with the window and gives
extra width to more view rather than to bars, which is right for a layout that
is columns and lists. `ui_scale` multiplies on top, so it goes back to meaning
"and a bit bigger than that". Checked at 1152x648 and 1920x1080 under Xvfb, and
asserted on the live Viewport in `tests/test_settings.gd` rather than on the
project setting, so a stray `content_scale_mode` assignment anywhere would
still be caught.

## The game explained itself nowhere

Every explanation in the port lived in a hover tooltip: unreachable on a
gamepad, invisible to anyone who does not think to hover, gone the moment the
mouse moves. A player opening it cold had no way to learn what composure is,
why the ORDER of the cards is the entire game, or what a sign's denial does.

`scenes/HowToPlay.gd` is that screen, and the interesting decision is that it
is mostly NOT new prose. The glossary is `UIKit.KEYS`, which the author wrote
and the locale already translates. The elements are `elements.json`. The
element wheel is drawn from `Content.ring` — the same array `Rules.link_of()`
walks — and the controls are read off the live InputMap, so a rebind appears
there immediately. Only the four sections describing the loop are written for
the screen, and they paraphrase the prototype's own `handoffRules()` ("The
loop", "Resolving one reading") for a player rather than for a porter.

That is not tidiness. A rules screen that restates the game in its own words is
wrong the first time a number changes and nothing notices, and a rules screen
that is wrong is worse than none: a player follows it, loses, and concludes the
game cheats. `tests/test_scenes.gd` asks the engine whether the wheel the
screen draws is the wheel it uses.

Two things fell out of building it. A ScrollContainer does not scroll from a
gamepad — it scrolls on the wheel and on a drag, and otherwise only moves to
keep a FOCUSED child visible. A screen made of paragraphs has no focusable
children, so on a controller it showed the first screenful and nothing else,
which for a rules screen is most of the rules missing. And the modal scrim was
inert, so the only way out of the deck panel with a mouse was to find CLOSE.

## The preload trap, made into a rule

Six times now a file has been broken by `preload()`ing a script under
`scenes/`. preload() resolves while the file containing it is COMPILED, and
anything launched with `godot -s`, plus every autoload, is compiled before the
autoloads are registered — so preloading a scene script from that position
compiles it to nothing, silently. The worst case did not even fail locally:
preloading RunHeader from a test left it compiled to nothing for the whole
process, and six unrelated cases in that file went red.

`tests/test_dead_content.gd` now refuses the pattern outright: nothing in
`autoload/` or `tests/` may preload a script under `scenes/`. It is a text
scan, not a runtime check, because the failure IS at compile time. It found a
seventh instance the moment it was written — a dead `const UIKit` in `Run.gd`
that was used by nothing at all.

## The quietest failure in the project: a run that stopped being saved

If `user://` is read-only, or the disk is full, every write fails. `Save` set
`last_error`, pushed a warning to the console, and told the player nothing at
all — and the player is mid-run, nowhere near a console. They finished three
nights, closed the game, and the run was simply gone: no CONTINUE on the menu,
and no explanation ever, because `last_error` does not survive a relaunch
either.

Reproduced by putting a DIRECTORY where the save file belongs, which is what a
full or read-only disk looks like from `FileAccess.open(WRITE)`. The run header
now carries a red line for as long as writing keeps failing, and clears it the
moment one succeeds — loud and permanent, but not a modal, because a player
mid-reading should not have their turn interrupted and must not reach the end
of the night still believing their progress is being kept.

The same silence covered the other two stores: `Profile.save_to_disk()` and
`Settings.save_to_disk()` both discarded `ConfigFile.save()`'s return value.
Smaller stakes — a lost unlock, a setting that resets every launch — and the
same fix, said once at the main menu, which is where someone would otherwise
notice their options reverting and have no idea why.

`tests/test_scenes.gd` asserts both by RENDERING THE SCREEN and reading its
labels, not by testing the flag. The flag was already being set correctly; what
was missing was anyone showing it, and a test of the flag would have passed
throughout.

## A whole visual system had not been carried over

The prototype draws real line art for every element, every zodiac sign, every
ruling planet and every card archetype — `EL_ART`, `SIGN_ART`, `PLANET_ART` and
`ARCH`, about thirty pieces of it. This port had been showing △▽◇□ instead,
which are the CHARACTER FALLBACK the source itself uses only when its own art
is unavailable. The icons were in the design the whole time and nobody had
looked for them.

They are now `data/base/icons.json`, path data verbatim, rasterised by
`autoload/Icons.gd` through `Image.load_svg_from_string()`. Nothing in this
project parses SVG: the paths go straight to Godot's renderer, which means they
stay exactly as authored (arcs and all), each icon is rasterised at the pixel
size it will actually be drawn at — so it is crisp under `text_scale` and
`ui_scale`, where a fixed-size PNG would go soft — and there is no import step,
so icons ride the ordinary content pipeline and a mod can ship its own.

**The bug that came with it is the interesting part.** `Color.to_html()` returns
bare hex digits; SVG requires a leading `#`; and an invalid colour in SVG is not
an error — the stroke simply renders as nothing. Every badge came out as an
empty tinted square, and the probe that was supposed to catch it missed because
it used a hardcoded `"#d4b038"` literal. `tests/test_icons.gd` now rasterises
every icon and COUNTS THE PIXELS, which is the only check that can tell a
drawing from a well-formed request that drew nothing; stubbing the `#` back out
turns thirty assertions red.

## Saves: atomic writes and a rolling backup

Three practices, each answering a specific way a save is lost.

**The write was not atomic.** The run went straight to `save.dat`, which means
the save WAS a half-written file for the length of every write — and this game
writes several times a minute, so that window gets sampled often. A crash or a
power cut in it left a truncated save and no run. It now goes to `save.dat.tmp`
and is RENAMED into place; a rename within one directory is atomic on every
filesystem this ships to, so the file on disk is only ever the old save or the
new one.

**There was nothing to fall back to.** The previous save now becomes
`save.dat.bak` before the new one replaces it, and a save that cannot be read
falls back to it — with a line on the menu saying the player may have lost a
step. Refusing a corrupt save while a good one from ten seconds earlier sat
beside it unused would have been a worse answer, and using it silently would
have moved someone back in time without telling them. A VERSION MISMATCH does
not fall back: a save from a newer build has a backup from that same build, and
trying it would only produce the same refusal twice. `clear()` takes the backup
with it, or an abandoned run could be resurrected by a later bad read.

`profile.cfg` and `settings.cfg` are written the same way, for the same reason
at smaller stakes.

## The game was played on a table, and there was no table

The reading screen was a dark rectangle with widgets on it. The game is a
fortune-teller sitting at a table in a village front room, dealing cards to
someone in trouble, and none of that was anywhere on screen — not the room, not
the table, not the cloth, and not the person doing it.

`scenes/Table.gd` draws all three, procedurally: a warm wooden table, a deep
green cloth inset from its edges with a worn patch rubbed into the middle, a
vignette that puts the eye where the cards are, and — the part that matters —
the reader's own two hands, coming up from the bottom of the screen and holding
the fan.

**The hands were already in the writing.** The overlay that lists your relics
is titled YOUR HANDS. The four kinds of mark are RING, TATTOO, SCAR and BOON.
The game had always described them as things on the reader's hands, and for the
entire port they had been rows in a panel. They are now on the hands: a ring
you win goes on a finger and stays there for the rest of the run, ink goes on
the back of the hand, a scar across the knuckles, and a boon — the one that is
not a mark on skin — as a small warm light held above the hand, which is why it
is not drawn as one. The colour of each is its element, or gold when it has
none.

Four things about it are worth writing down, because each was a wrong version
first:

**The hands are drawn AFTER the cards.** Behind them they are a picture of
hands near a fan. In front of them, the fingertips cross the lower edge of the
cards and the fan is held. That is entirely a matter of sibling order, so
`tests/test_scenes.gd` asserts it — nothing else would notice a reorder.

**They hold the fan, not the screen.** Nailed to fixed fractions of the window,
two hands hold a hand of two cards at arm's length and a hand of nine by the
middle. `Table.hands()` takes a callable that returns the fan's real extent,
called at DRAW time, which is after layout — so the hands find the cards
wherever the container put them. The fan is centred for the same reason.

**Every mark has to land somewhere.** `Table.mark_places()` is a pure function
returning a point per mark, separate from the drawing, so a headless test can
assert that eight marks produce eight places, that no two land on the same
point, and that a kind the base game gains but the drawing does not know about
is caught rather than silently invisible. Rings WRAP around the four fingers
rather than stopping at the fourth: a fifth ring that is simply not drawn is a
reward the player was told they had and cannot find.

**And a placeholder is still a placeholder.** It is geometry — ellipses,
tapered capsules, a few lines — not illustration, on the same terms as the
sitter portraits. `docs/ART_GUIDE.md` says what an artist replaces and what
they have to keep.

## The room, and the card that floats in it

The table came first and the rest of the room followed, because a table alone
still reads as an abstraction: a green shape with cards on it. `scenes/Table.gd`
now draws the whole parlour — a papered wall with a picture rail and a skirting
board, a closed panelled door with a brass knob, a coat hung on a hook, a
floor whose boards crowd together toward the wall, the table in perspective
with its cloth, and, standing on it, a Minitel and a cup of tea going cold.

**Nothing in it was invented.** Every prop is something the game already says:
the door is the one someone knocks on and a run ends when the knocking stops;
the coat is TAKE THEIR COAT; the cup is POUR THE TEA and WARM THE CUP; the
cloth is SET DOWN THE CLOTH; the light is LIGHT THE LAMP, drawn as the pool it
throws because the framing never shows a ceiling. The Minitel is the machine
the 3615 screen has been dialling for the whole port without ever being drawn.

Three things it got wrong first, each worth keeping written down:

**A room drawn at full strength is a room you cannot read text on.** The first
pass had a lit architrave the size of a door sitting directly under the header
and wallpaper stripes competing with the sitter's name. Everything above the
horizon is now deliberately darker than the table, the door frame is a border
rather than a filled slab, and the props are placed in the gaps the reading
screen's layout actually leaves (`MINITEL_AT`, `TEACUP_AT`). A prettier wall
that makes a sentence hard to read is a bad trade.

**The table was a shape cut out of a void.** In perspective it does not reach
the sides of the screen, and what showed in the two wedges beside it was the
flat colour of the empty UI background. Drawing a floor first — three lines of
code — is the difference between furniture standing on something and a
polygon floating on a colour.

**A rounded-rectangle helper could draw none of it.** Nothing in the room is a
rectangle: the table and the cloth are trapezoids because they are in
perspective, the Minitel's body and the cup are tapered. `_soften()` rounds
whatever polygon it is handed, using each corner as the control point of a
quadratic curve between the two edges meeting there.

### One card does not get held

When the hand is down to a single card, clamping it between two fingertips the
way five cards are clamped looked like a mistake — the hands closed on each
other around one sliver. The last card FLOATS instead: lifted clear of two open
hands, in its own pool of light, with a shadow where it would be lying if it
were on the cloth, breathing gently up and down.

Two mechanisms, both worth knowing about:

**The hands open.** `Table.hands()` takes a `reach`. At 1.0 the fingers stretch
to the top of the band and close over what is drawn there; below it they
shorten AND curl — shortening alone gives a hand with stubs on it — which is
what a pair of hands that has just let go looks like. It also raises the floor
on how close the two hands may come, because an open hand's fingers curl inward
across its own palm and need more room than a closed one's.

**The card leaves its container**, since a ScrollContainer clips (it would cut
the halo off at the band's edge and cut the card in half as it bobbed) and a
Container re-asserts its children's positions every layout pass. That buys the
freedom to tween `position` — and costs two things the container was doing:

- **Its size.** `Control.size` is clamped up to the combined minimum, and a
  card's name is an auto-wrapping Label whose minimum HEIGHT depends on the
  width it has been given — which, before the first layout pass, is zero. So it
  reported the height of a one-word-per-line column and the card came out
  nearly twice as tall as every other card in the game, silently. Re-applying
  the intended size on `minimum_size_changed` is what actually pins it.
- **Being reachable.** A floating card that cannot take focus is a hand a
  keyboard or gamepad player cannot play, and the run is stuck.

`tests/test_scenes.gd` checks all three: the floating card is the same size as
every other card, it takes focus, and the fingertips clear it — the last one
read from `Table.finger_geometry()`, the same geometry the drawing uses, and
asserted in BOTH directions, so open hands must clear the card and closed hands
must cross the fan. Every guard was verified by stubbing the fix and watching
the test go red.

## Every screen is somewhere

Drawing the parlour behind the reading screen made a new problem: the reading
screen was a room and the other thirteen were flat rectangles with widgets on
them, so the game looked half-finished in a way it had not before. The map is
seen as often as the reading is.

The room is now the backdrop to the whole game, in three views, all of the same
house:

| View | Where you are | Screens |
|---|---|---|
| `VIEW_TABLE` | At the table, looking down at the cloth | The reading, the result, rewards, the shop, events |
| `VIEW_DOOR` | Looking across the room at the closed door | The main menu, "who knocks tonight?", and the end of a run |
| `VIEW_WALL` | The papered wall and the boards, nothing else | Settings, library, mods, the rules, the credits, the Minitel, choosing a sign |

**The view is a parameter of `UIKit.root_control()`, not something each screen
does for itself.** Every screen already called it, so this was one change rather
than thirteen — and, more to the point, "every screen is somewhere" is now a
rule a fourteenth screen cannot forget, because it gets the room whether or not
whoever writes it knows the rule exists. `tests/test_scenes.gd` asserts it from
inside `_check_focus()`, which every visit in the sweep already goes through, so
the check extends to screens that do not exist yet. It also asserts the room is
BEHIND the screen: a backdrop drawn over the words is worse than no backdrop,
and nothing else would notice.

`VIEW_WALL` exists because the first pass gave the reference screens the table.
A settings list is dense with words and nothing is happening in it; a table laid
out behind a row of sliders, with a teacup showing through the gaps between
them, is something to look past rather than at. The bare wall keeps those
screens in the same house without asking anything of the reader.

### The menu became a column

With a room behind it, the main menu's stack of buttons stretched from one edge
of the window to the other was suddenly the problem: it covered the room
completely, and an 1100-pixel-wide button was never good anyway. The menu and
the run-over screen now read down a column on the left, with `UIKit.side_scrim()`
darkening only that side.

A scrim over the WHOLE backdrop was the first attempt, and it quietens the part
of the room nothing is written on exactly as much as the part that needs it —
you pay for the room and then hide it. Darken the side the words are on and
leave the rest.

The door moved to the right of the frame for the same reason, so the screens
using that view have somewhere to put their text. And what is under the door
went from a bright bar — a strip light, not a door — to a hairline at the
threshold with a soft spill on the boards in front of it, because light coming
under a door lands somewhere.

## The person across the table, and the knock at the door

Two things the writing had always described and the game had never shown.

### The sitter was a smiley face

`UIKit.sitter_portrait()` drew an oval with two rectangles and a curve in it,
which is exactly what it read as. It sat on a screen that is now a room, and
the weakest thing in that room was the one PERSON in it — the one you look at
for a whole encounter while deciding what to say to them.

It is a bust now: shoulders coming up out of the frame, a collar, a neck, a
head, hair, a face. Everything about it answers to two things:

**Composure.** The brows lift and arch, the eyes open, the mouth goes from a
flat line to something close to a smile, and the shoulders come down out of
their hunch — a person who has been got through to stops holding themselves up.
Closed off and reached should not need a number to tell apart.

**Who they are.** Hair, colouring, face width and moustache come from a hash of
the sitter's name and role. Ten villagers who all look the same are not
villagers; a face that changes between one screen and the next is not a person.
So it is derived, never random — and the hash is nine lines of ours rather than
`String.hash()`, which is an engine detail with no promise attached and would
quietly rearrange every face in the village on a Godot upgrade. The only thing
taken from the sitter's `p` field is whether they can have a moustache;
deriving more than that from a pronoun would be inventing people the writing
did not write.

Two bugs worth keeping: the first version asked sitters for a `k` field they do
not have, so every hash was the hash of `""` and the village was one person
drawn nine times. The FIRST version of the test did not catch it, because the
test derived the key for itself and so only proved that two copies of one line
agreed. The portrait now hangs the face it actually got on the node as metadata
and the test reads that back — the only version of the check that goes through
the real path.

### Nobody had ever knocked

The map screen asks "who knocks tonight?". A run is sixteen knocks long. It
ends the night the knocking stops. Nothing in the port had ever knocked.

Three raps on the door behind the screen, accelerating slightly the way a
person's knuckles do: the sound (`knock`, a placeholder in `gen_sounds.py`
like the rest), the door leaf jumping in its frame — the leaf and not the
frame, because it is the gap between them that rattles — and more of whoever is
outside coming under the door with each one. The options fade in on the beats.

**It does not take the screen away.** The choices are built and focused on the
first frame; a player can choose during the first knock. An atmosphere beat that
holds the game hostage is one you resent by the tenth night, and the test
asserts focus is placed BEFORE waiting for a single knock.

**And it still knocks with the animations off.** Turning off motion should not
make the game go quiet, and the easy version of this feature is one early return
that does exactly that. `Audio.played` — a count per event — exists so a
headless test can hear it; there was no other way to assert a sound.

## The reading is read out

READ IT resolved the whole reading between two frames and left for the next
screen. That is where the game's mechanic actually pays off — a line of cards
chained by their elements, a wall that eats the front of it, and whatever is
left landing on the person opposite — and none of it was ever visible. Which is
a fair part of why it is the hardest thing in the game to learn: the rule ran,
and the player saw a number change on a screen they had already left.

It is read out now, as a ledger that writes itself, in the order the rule
actually works:

1. a line per card, with the LINK NAMED next to what it paid. This is the only
   place in the game a player is shown *why* a card scored what it scored while
   looking at the card that did it;
2. the wall taking its share — shown only when it took something, because a
   line saying "the wall held off 0" teaches the opposite of the rule;
3. what actually reaches them, which is the number that mattered all along and
   was never once seen arriving.

**It is skippable and it never blocks.** Any key, a click, or READ IT again
jumps to the end. With animation turned off there is no ledger at all — the
old behaviour, unchanged.

**And it resolves exactly once.** That is the whole risk in this feature and it
is invisible from outside: there is now a two-second window in which the reading
has been asked for and has not happened, and everything a player can do in that
window has to land on the same resolution. Resolving twice would lay the entire
line a second time — double composure, double faith, a reading nobody played —
and the screen would look right either way. `tests/test_scenes.gd` asserts the
turn advances by exactly one.

Writing that test turned up a mistake worth recording: the first version watched
`Run.state["res"]`, which is only set when the whole ENCOUNTER ends, not after an
ordinary reading. It reported two failures that were not there. The observable
is the reading number.

## The Minitel had no Minitel in it

The screen the game names after the machine was a green rectangle with text in
it, which is a terminal emulator. The machine — the beige box, the bezel, the
curved dark glass, the scan lines, the blinking block cursor and the little red
light that says it is on — is most of what anyone remembers about a Minitel, and
the game was already drawing one on the parlour table (`scenes/Table.gd`) while
the screen named after it drew none.

Drawn rather than styled, because a StyleBox can do a rounded beige box and
cannot do any of the other four, and those four are the difference.

## Eight more evenings

`docs/STEAM_RELEASE.md` has said for a while that the shortage a player would
notice first is content, and named the number: THREE ordinary events for a
sixteen-knock run. You see one roughly every five knocks, and you have seen all
three by the middle of the first night.

There are eleven now. **The eight new ones were written during the port, not by
the game's author, and they say so**: each carries `"added": "port"`, so the
whole set can be found and replaced in one search. They follow the source's
shape exactly — a head, a title, a line, and two options that trade the
evening's money against what the village thinks of you — because that shape IS
the game: you are a fraud doing counselling, and every event is the same
question about whether you take the coin.

`test_dead_content.gd` caught the marker immediately, which is what it is for: a
field no code reads is either a mistake or a decision, and it now sits in KNOWN
as a decision, with the reason. A marker the code acted on would be a marker
that changed the game.

### An option can name its card

Two of the new events hand over a real card and one hands over a mark, which
needed something the engine did not have. An option may now say
`"card": "Pour The Tea"` instead of carrying a copy of the card object, and
`Run.resolve_named()` looks it up against whatever content is loaded.

Inlining the card would have been less code and quietly wrong: an events file
carrying a copy of a card is a SECOND COPY OF THAT CARD'S RULES. It goes stale
the moment anyone rebalances the card, a mod that rebalances it does not
rebalance the copy, and `Save.gd`'s content re-resolution cannot tell the copy
from the original. The cost of the name is that it can be misspelled, and a
misspelled name fails in the worst possible way — the option is still offered,
still reads well, and hands over nothing — so `tests/test_run.gd` walks every
name in the shipped content and asks whether anything answers to it.

`Run.resolve_named()` is called from the pick SCREEN too, not only from
`take_pick()`. Without that the row a player reads and the thing they get are
built from different objects, and a named card fell through to the branch for
options that are neither a card nor a mark: it printed its own name as flavour
text and no rules at all.

And the row shows the option's own words. Only that third branch printed
`text`, so an option that handed over a card threw its line away and read like a
shop entry — which for these events is the whole voice of them ("It smells like
her kitchen and it works, which you resent").

## The ugly rectangles

With the parlour drawn behind everything, the interface in front of it became
the problem: Godot's stock Button is a grey slab with square-ish corners, a
progress bar was two hard-edged ColorRects, a row was a flat panel with a 3px
radius, and the sliders and text fields were straight out of a settings dialog.
Nine drawn screens with a spreadsheet sitting on top of them, and the spreadsheet
won.

There is now one section at the top of `scenes/UIKit.gd` that describes what a
surface is, and everything that is a box comes out of it. The look is one
sentence: **warm dark paper, rounded a little, a hairline of ink around it and a
soft shadow under it, gold only where something is live.**

Three things that make it hold together rather than being forty hand-written
StyleBoxFlats:

**One radius and one shadow.** `RADIUS` and `SHADOW` are single numbers. A game
with three corner radii in it looks like three games.

**Everything derives from the LIVE palette**, through `warm()` — which nudges a
colour toward gold — rather than being written out. That is what keeps high
contrast working: the second palette swaps `PANEL`, `INK`, `GOLD` and `FOCUS`,
and every surface in the game follows without a second set of boxes to maintain.

**The two Buttons that were not made by `UIKit.button()`** — the run header's
chips and the keybind rows — both looked wrong, and both were found by looking
rather than by anything failing. `tests/test_scenes.gd` now sweeps every screen
and fails on any Button or LineEdit still wearing the engine default, because
the way this stops being true is not a decision anyone makes: it is somebody
writing `Button.new()` on a new screen because that is what the documentation
says. (CheckButton is exempt, with a reason: what it looks like IS the toggle.)

One thing worth writing down because it is the sort of styling change that
breaks a layout quietly: the first pass gave buttons a square 10px of padding
on every side, which made every button in the game four pixels taller, which
pushed QUIT off the bottom of the main menu on a resumable save. A button is a
line of text with air either side of it, not a square — the padding is wide and
shallow now, and the menu's own spacing came down from 18 to 12 so the last
entry is reachable at 720p with a run in progress.

## You could not see what your play would do

Three things the reading screen did not show. Each is invisible when it is
missing — the screen looks perfectly reasonable without any of them, which is
how all three survived the whole port.

### The projection, which was in the source all along

The composure bar drew one green segment. **The prototype draws three** (v23,
line ~726): green for where they are, gold for what the cards already on the
table would restore, violet for how much of that their denial would eat first.
Only the green one was ported, so the game asked a player to lay cards toward a
number they could not see coming.

That is the one affordance every deckbuilder gives you — the play you are about
to make, priced before you commit to it — and here it was not a design decision
to add, it was a line of the original that had been dropped. It is back, with
the figure printed beside the bar as well, because a bar says "about this much"
and someone deciding whether one more card is worth the energy wants the number.

Violet is used nowhere else in the game, which is the point: on that bar it is
the one segment that is not yours.

### The piles

Every deckbuilder shows how many cards are left to draw. This one did not, so
the only way to answer "should I spend this now or hold it" was to count the
discard from memory. `Left to draw` and `Set aside` sit on the same line as the
reading number.

### A card's text was mouse-only

The full rules of a card lived in Godot's hover tooltip. **A hover is something
a gamepad cannot do.** A controller player could reach every card in the game,
play them, and never once read what any of them did — and the game is navigable
end to end on a controller, which is asserted by a test, so this was a real
player having a real bad time.

The hand's caption line is live now: it prints whichever card is under the
pointer *or* has focus. Better with a mouse too, since the text lands in the
same place every time instead of following the cursor.

The text is the card's OWN TOOLTIP, flattened — not a second string built for
the purpose. Two descriptions of one card drift, and the one nobody is looking
at drifts first.

### Two bad tests, both caught by stubbing

Worth writing down because both LOOKED fine:

- the first version asked whether `"+8"` appeared anywhere on the reading
  screen. Every card in hand prints its own restore value, so it passed with
  the projection deleted. It reads the composure ROW now, and the piles line by
  itself;
- the second version laid exactly one card. Plenty of hands put down a
  0-restore card, or one the wall eats whole, and the check then skipped itself
  and passed — a coin toss dressed as a test. It lays until there is something
  to project, and stops while a card is still in hand for the focus check.

Also recorded: **`drain` is dead**, on every sitter, in both codebases. The
source uses it only for `spiralNow`, and spiral/nerve is the mechanic removed
from the design — the same story as `guard`. `test_dead_content.gd` does not
catch it because a denial-wall rule has a `drain` key too, and the lint is a
grep that cannot tell two meanings of one word apart. That is the
under-reporting its own header admits to; it is written here instead.

## Eight things other games in the genre do

The port was faithful and the game was legible, and it was still missing most
of what a player coming from Slay the Spire or Balatro would reach for on
reflex. Eight of them, in one pass. Four are UI; four changed the run.

### The agenda: the night is planned before it starts

"Who knocks tonight?" was a question asked with **no information whatsoever**.
You could not see that the Mayor was at the end of the night, that the
apothecary was at half past nine, or that you had two more callers before an
evening off. Every deckbuilder worth the name shows you the road; this one
showed one step of it.

The night is now planned as a whole (`Run.make_plan`) and drawn down the left of
the map screen as an appointment book: eight half-hours from 20:00 to 23:30,
each one written in, happening now, or still to come. Past hours carry who came
and whether they went home whole; future hours carry only the SHAPE — a caller,
someone difficult, the apothecary, an evening off, THE MAYOR — because a name
would give the night away and a shape is what a plan is.

**None of the dice changed.** An elite is still possible from the third knock,
the apothecary from the second, the last hour is still one caller with no way
out. All that moved is WHEN the rolls happen, and once they happen in advance
they can be shown in advance.

The plan holds strings and nothing else, on purpose: a plan carrying sitter or
sign objects would be a third place `Save.gd` has to re-resolve content on load,
and a stale copy of a sitter is exactly the bug that shows up three nights into
somebody's run. And `tests/test_run.gd` asserts, for every hour of every night,
that what the agenda promises is what the hour actually offers — an agenda the
game then ignores is worse than none, because a player who keeps two centimes
back for an apothecary that never arrives has been lied to by the interface.

### The seed

Every roll a run makes now comes out of one `RandomNumberGenerator`, so a seed
IS a run: the same eight hours, the same callers, the same signs, the same
shuffles. Typed on the sign screen, printed on the end screen.

Two things that would have made it quietly false. `Array.shuffle()` uses
Godot's global RNG — and it is the single most consequential roll in the game,
since it is the deck — so shuffling is Fisher-Yates against the run's own
generator now. And an empty seed box picks its new seed from the GLOBAL
`randi()`, because `rng` has not been seeded at that moment and asking it would
hand out the same "random" seed on every launch of the game, forever.

**Honest limit, stated in the code:** a seed reproduces a run FROM THE START. It
does not survive a reload mid-run, because the generator's position is not
saved. Saving it would mean writing on every roll for a feature whose value is
"play this run again", not "prove this save was untampered".

### The ladder

A run is three nights and sixteen knocks, and once you have finished it there
was nothing further to reach for. Six rungs in `data/base/difficulty.json`,
cumulative, unlocked by runs FINISHED — won or lost, because losing a run
teaches you as much. A test asserts the ladder only goes up: a mis-signed number
in a JSON file is exactly the sort of thing that makes level 4 easier than level
3, and nothing else would notice.

### The ending is about the people

The run is nine people and which of them went home whole. It ended with a tier
line and four numbers, which made it the one screen in the game that did not
know what the game was about.

Every sitter who sits down goes on the run's ledger, and the end screen prints
them all with **their own closing line** — `win` or `fail` out of
`sitters.json`, written by the source and never shown after the encounter it
belonged to. Beside it, two paragraphs from `data/base/endings.json` chosen by
how many of them left as they came: what becomes of the village, and what
becomes of you. The village learns that the back room is not a place where
things get better, and stops coming; a village is a machine for keeping things
unsaid and you were the one gap in it.

### Four smaller ones

**Take it back.** Laying a card can draw more, refund energy, exhaust itself and
shuffle the deck — so the undo is a whole-dict snapshot rather than an inverse
of `lay_card()`, which would have four ways to be subtly wrong about somebody's
run. Deliberately not in `state`, so it is never saved. You cannot un-say a
reading; that is the commitment.

**The pace.** "Still to reach: 23 over 6 readings — about 4 each." Balatro's
whole readability is "you need 300"; this is the same sentence in this game's
words. It said "with 6 readings AFTER this one" until a screenshot of reading 1
of 8 said there were eight of them after it: the shortfall already has this
reading's projection taken off, so the count includes this reading while the
cross is empty and excludes it once anything is laid. One phrase was standing in
for two different quantities. The numbers were right the whole time — nothing to
test, only a sentence to stop lying.

**How your deck lines up.** A card whose element matches the caller's sign is
worth +2 on every play of it, so "how many of mine are Water" is the one number
that decides whether a caller is easy or a wall — and the deck was thirty cards
down a menu two screens away. Counted straight off the deck, with the two
chromatics reported as unfixed rather than guessed at: a screen that guesses is
worse than one that says it does not know.

**The card under the pointer comes forward.** Scale, not position — a container
re-asserts its children's positions every layout pass and leaves scale alone —
with the pivot at the bottom of the card, so growing reads as lifting.

## Making the last batch actually usable

Three follow-ups on the eight, and one bug I had put in myself.

**A failed run lost its own headline.** `end_run("failed")` — one sitter left as
they came and the whole run stops — used to say ONE OF THEM WENT HOME AS THEY
CAME. Folding the new endings in overwrote that with the ending's own head for
both paths, which is wrong: the ending describes what became of the village, and
"one of them went home as they came" describes why you are reading it now. Both
are on the screen, in that order.

**The difficulty and the seed were invisible once the run started.** You choose
them on the sign screen and then nothing said which you were on for three
nights: a player halfway up the ladder could not tell a hard run from an
ordinary one, and a seed passed to somebody else was unverifiable at the far
end. Both are in the run header now, and both are on the CONTINUE line, so two
saves on two machines can be told apart before resuming one.

**The rules screen had never heard of any of it.** It explains the game by
READING the game — that is its whole premise — so the agenda, the projection,
taking a card back, the ladder and the seed all had to land in it. The ladder
section is generated from `difficulty.json`, and `tests/test_scenes.gd` now
fails if a rung exists that the screen does not mention.

That test was written wrong the first time in a way worth recording, because it
is the second time in two days: the first version added a rung to the JSON and
checked the screen showed it — which it always does, because the screen reads
the JSON. It proved nothing. The property to break is the READING, so the stub
that must fail is the screen hard-coding its list, and that is what was
verified. A test whose stub you cannot name is not a test.

### The lambda captures, and the rule behind them

There were ten `Lambda capture at index 0 was freed` errors printed on every run
of the suite. They are harmless in the sense that the game keeps working —
Godot nulls the capture and carries on — but this project reads its test output
by grepping for ERROR, so noise costs something. They are **zero now**, and the
reason they were hard to find is worth writing down, because an earlier version
of this section said I could not find them and blamed a tween.

The rule, which I had backwards:

- A lambda whose **own object** is freed is dropped **silently**. Godot's signal
  bookkeeping severs the connection and the body never runs. No error, no
  warning, nothing fires.
- A lambda that **captures** a freed Node is a different animal entirely. The
  connection survives, the engine nulls the capture, prints
  `Lambda capture at index N was freed`, and **calls the body anyway**. Which
  means `if is_instance_valid(room)` inside the body is too late: the error is
  printed before your first line executes.

That second half is why disabling suspects one at a time kept exonerating them.
I was looking for something that should not have run, and the culprit was
something that ran correctly while holding a corpse.

It was `Map._knock`: the door is knocked three times when the agenda opens, and
each pending knock's lambda captured `room`, the drawn parlour. Leave the map
before the third knock lands — which the scene test does on every screen — and
two captures are stale. Two per teardown, five teardowns, ten errors.

The fix is to capture the **id**, never the node:

```gdscript
var id := room.get_instance_id()
var rattle := func(v: float) -> void:
    if is_instance_id_valid(id):
        Table.set_knock(instance_from_id(id), v)
```

An int cannot be freed, so there is nothing to null and nothing to report, and
`is_instance_id_valid` is the check that actually runs in time. The same shape
is now used and commented in `UIKit.after()`, `UIKit.focus_first()`,
`UIKit.pulse()` and `Reading._lift`.

One other thing that does NOT work, recorded because it is the obvious move:
wrapping the callable in a guard lambda,
`connect(func(): if what.is_valid(): what.call())`. The wrapper CAPTURES the
callable, so it converts case one into case two — it moves the error rather than
removing it. Connect the callable directly and let the engine drop it.

### One command for the suite

There was no runner. Seventeen files were run by hand in a shell loop retyped
from memory, and "the suite is green" meant "I grepped for FAIL and saw none".
That is exactly how ten errors sat in the output for weeks: they were never
FAILs, and Godot reports a null dereference, a bad theme override, a freed
capture and a malformed scene as engine errors while carrying on.

`tests/run_all.sh` checks both halves — no FAIL lines, and no ERROR/WARNING that
is not on an explicit allow-list. The allow-list is the part that earns its
keep: the suite deliberately drives a corrupt save, an unwritable disk, a mod
with broken JSON and an option naming a card nobody has, so it cannot simply
demand silence. Every expected line is listed **with the test that causes it**,
so a new one has to be looked at and either fixed or allowed on purpose.

It was verified against both failure kinds before being trusted: reintroducing
the freed capture gave `NOT GREEN … 10 unexpected console line(s)`, and a
planted `printerr("FAIL: …")` gave a red test and `exit=1`.

### The bugs a green suite cannot see

Once `run_all.sh` was trustworthy the suite stopped being where the bugs were.
The next batch came from rendering the screens and looking at them, and they
share a shape worth naming: **none of them fails. They are all things that are
absent.** A screen with no way out looks exactly like a screen. A card clipped
at the top looks like a card. A hand pushed off the bottom of the window looks
like a screen with a lot on it. Nothing throws, nothing warns, and every
existing assertion still passes, because each of them asks whether what is
there is right and none of them asks what is missing.

Four found that way, in the order they were noticed:

- **There was no way back to the main menu.** From the moment a player pressed
  BEGIN, the Library, the Minitel, the mods list and QUIT were unreachable for
  the rest of the session — SETTINGS came back to the run it was opened from,
  and everything else led forward. The only way to leave the game was the
  window's close button.
- **The card under the pointer was clipped.** It grows about a pivot on its
  bottom edge, so it grows upward, out of a `ScrollContainer` that clips —
  losing the cost and the restore, which are the two numbers the gesture exists
  to read.
- **A wide hand hid its last cards** on a wrapped second row inside that same
  clipped box.
- **A reading with the energy spent could not be played without a mouse.**
  Focus is aimed at the hand; every card is disabled once the energy is gone; a
  disabled control cannot take focus; so `focus_first` placed nothing at all and
  a gamepad player had no way to reach READ IT. On 33 readings out of 60.

The last one is the lesson. It surfaced as an intermittent failure in an
unrelated test — "nothing is focused" on about one run in eight — and the
obvious reading was a timing flake in a test that awaits three frames. It was
not. It was the game, on more than half of all readings, and the test was right
every time it complained. **Before writing off an intermittent failure as
timing, reproduce it in a loop and look at what the failing cases have in
common.** Here they had one thing: `energy=0`, every single time.

Two tests in the same sweep really were weather, and are now seeded: an unseeded
`fresh()` deals a hand that some sitters shorten, so a precondition failed about
one run in ten and told the truth about nothing. A seeded deal is also a
reproducible one — the seed can be typed into the sign screen.

And the sweep now checks that it put the player's settings back. It changes
`text_scale` on purpose, because building a screen under a look setting is the
only way to check the setting reaches the interface, and `Settings` writes
straight to disk. A 1.3 left behind once rendered every screenshot at the wrong
size for an hour before the words looked big enough to notice.

### What the prototype has that the port does not

A line-by-line survey against `project/Parlour v23.dc.html`, done late rather
than early, which is the wrong order but produced one real finding.

**Content is complete.** Every record matches by name, not merely by count:
7 basics, 2 chromatics, 31 minors, 16 arcana, 13 readers, 6 relics, 13 marks,
5 elite twists, 9 sitters, 12 signs, and all 36 fx keys — no key in one and not
the other, in either direction.

**One thing was genuinely missing: the reading was not a sentence.** Every card
carries an `sp` clause — "pour the tea" beside the name "Pour The Tea" — and
`sentence()` (v23 ~2131) joins the laid ones into what the reader has actually
said: *"Ask them to sit, turn the top card and set down the cloth."* The port
read that field nowhere. It showed card names with their scores, which is the
same information about a different game: this one is about saying things to a
person, and it had been reduced to playing cards at a number.

`tests/test_dead_content.gd` should have caught it years earlier and did not,
for a reason worth keeping: its haystack was the whole of `res://`, so a field
touched only by `tests/gen_art_manifest.gd` counted as read. A dev tool is not
the game. Narrowed to `autoload/` and `scenes/`, it flags exactly one field —
`sp` — which is both the fix and the proof that nothing else is hiding there.

**Three things are vestigial in the PROTOTYPE and correctly absent here.**
Worth recording so nobody ports them later in good faith:

- `SLOTS`, the four named positions of the cross — BEHIND / OVER / BENEATH /
  AHEAD OF, each with a Roman numeral and a grid area. Declared in v20, v22 and
  v23; referenced by none of them. An abandoned spread.
- `nerve`, a tunable with a default of 30 and a range, plus rest options footed
  "+10 nerve now, +2 for the rest of the run". Nothing reads the prop and
  `takePick` has no branch for `rest: 'nerve'` — the footer is a promise the
  source does not keep. (`rest: 'coin'` IS honoured, and is ported.)
- `mercy`, returned by `cfg()` and read by nothing.

`guard: 3` was already on this list, in test_dead_content's KNOWN.

**One presentational difference was found and closed.** A sign's rule and a
job's text are written flavour-first — "She works while she talks. You draw one
more card every reading." — and the source shows only the mechanic on the board,
keeping the first sentence for a hover (v23 ~730, ~2712). The port ran both
together on one dim line and, on the reading screen, did not show the job at
all: an extra card every turn, or one energy less, was visible only on the map
one screen back. Both screens now show it the source's way, in the
source's colours — the job in gold, the sign in violet.

They are TWO FIELDS here rather than one string cut at its first full stop: a
sign carries `rule` and `fl`, a job carries `t` and `fl`, the same shape a card
has always had. Splitting at display time works on the twelve signs and ten jobs
that exist, and is a trap for everything after them — a rule with no full stop
in the right place loses half of itself, and a translator is handed one string
they have to punctuate correctly instead of two they simply translate. A pack
that supplies only `rule` still degrades safely: the whole string shows as the
mechanic and the hover is empty.

## The profile kept records and showed them to nobody

`Profile.gd` has recorded runs finished, best faith, people mended, readers
taken to the end and Minitel codes dialled since it was written, and no screen
had ever displayed a single one of them. The only place a stat surfaced was as
an unlock condition on a locked reader — so a player could learn a number
existed only by failing to meet it.

RECORDS, off the main menu. Totals, which readers have been taken to the end
(named, not counted: "6 of 13" tells you a number, the list tells you which one
to try next), and three streaks.

**The streaks are the point.** A total says what you have done; a streak says
what you are in the middle of, and it is the one number that makes stopping cost
something. People mended one after another — ACROSS runs, because a run ending
does not break it, somebody leaving does. Runs finished whole, one after
another. And calendar days you finished a run on.

**Watched off the ledger, not off a call from Run.gd.** The ledger grows by one
every time somebody gets up from the table and carries what became of them, so
Profile can read it and Run needs to know nothing — the rule the rest of that
file already followed. Three things had to be got right and each is a test:

  - it grows MID-SCREEN. Nobody changes screen when a reading ends, the result
    is drawn over the same one, so the handler could not keep its "only on a
    screen change" shortcut;
  - a redraw must not count anybody twice, and `state_changed` fires on every
    action;
  - **a resumed run must not count its whole ledger again.** A run loaded from
    disk arrives carrying readings that were counted the day they happened.
    Keyed on the run's seed: a ledger belonging to a run we were not already
    watching is history, not news. Verified by stubbing that guard out — the
    test reports a streak of 3 that nobody played.

The day streak had its own bug, and its own rule: it read zero on the very
first day of a profile, because a broken streak restarts at zero and a day you
played on counts. `_streak()` takes what a broken one restarts at; for days it
is one.

## Thirteen readers, from 14% to 94%

A player picks a reader before they know anything about the game. Measured at
the point where the field separates — night 2, hour 6, difficulty 2 — they ran
from Scorpio at 14% to Serpentarius at 94%. That is not a choice, it is a
ranking with a trap at one end.

**First, the magnitudes came out of the engine.** Every reader trait was a
literal in `Rules.gd` — `b += 2` for the opener, `b += 3` for the closer,
`pierce_trait := 4`. They are `amount` in `fx.json` now, read through
`Rules.trait_amount(name, fallback)`, which keeps the mechanic in code and puts
the size of it in one file the author can read and revert. A trait with no
`amount` falls back to the number the engine was written with, so a mod's own
trait needs no entry.

**Then the outlier that was not about numbers.** Scorpio's whole trait is going
through a denial wall — and a wall only exists for the two signs that raise one,
so in ten matchups out of twelve Scorpio was a reader with no trait at all, and
measured at exactly that: the field's floor. No amount of raising the pierce
number fixes a trait that does not fire. `pierce` now carries a `spare`: what
the first card restores instead when the way is already clear. Same shape as the
difficulty ladder's dead rung — a rule that reads well and almost never happens.

Where the field ended up, same measurement, before → after:

| | before | after |
|---|---|---|
| SCORPIO | 16% | 47% |
| SAGITTARIUS | 21% | 48% |
| TAURUS | 44% | 48% |
| LIBRA | 50% | 51% |
| AQUARIUS | 55% | 57% |
| PISCES | 46% | 58% |
| CANCER | 81% | 68% |
| VIRGO | 88% | 71% |
| ARIES | 84% | 72% |
| SERPENTARIUS | 90% | 74% |
| LEO | 78% | 75% |

74 points of spread down to about 35. Every rule's wording moved with its
number — a game that lies about its own rules is worse than an unbalanced one.

**Two readers are exempt, and named rather than quietly dropped.** CAPRICORN's
trait is money and this simulator never shops: five centimes a sitter is about
eighty a run, five or six things off the apothecary's shelf, and none of it is
in the number. GEMINI's trait is a bigger hand, and the auto-player is greedy
and one ply deep — it lays whichever single card scores best right now and never
plans a reading, so extra choice buys it almost nothing and buys a person a lot.
Both are floors, not verdicts. Neither excuses a third name appearing on that
list.

**And it is held in place.** `tests/test_balance.gd` plays 5200 fights at that
same point and fails if any base reader falls under 35% or over 85%, or if the
field spans more than 45 points — a band, not a target. It is the slowest test
in the suite by a distance (about sixteen seconds) and it earns it: a balance
pass with nothing holding it comes undone the next time somebody tunes a number,
and nothing else would say a word. The greedy engine now lives in
`tests/sim_engine.gd` so the report and the test share one player rather than
two copies of it. Verified red by putting Virgo's and Scorpio's old numbers
back: it names both, and the 71-point spread.

## Two endings out of four that no run could reach

Surveying the port against the prototype turned up nothing missing on the
prototype's side — the content is exact (7 basics, 2 chromatics, 31 minors, 16
arcana, 13 readers, 9 sitters, 12 signs, 6 relics, 13 marks, the boss), every
one of its game functions has a counterpart, and the two things deliberately
left out are named in Run.gd's header. What it turned up instead was in my own
additions.

The four endings were chosen by **how many people left as they came**, `up_to`
ascending. One person leaving as they came ENDS THE RUN — "one is all it takes"
is the game's own line for it — so a ledger never holds more than one failure,
and the lines covering two and five failures were unreachable at any count.
Measured over 60 played-out runs: most failures in a single run, 1; endings ever
seen, 2 of 4.

They are keyed on `mended` now — how many of them you got through to —
descending, best first, from 17 / 10 / 4 / 0. That is a number with room in it:
over 115 played-out runs `mended` spreads from 0 to 21. All four now turn up
(20 / 29 / 12 / 14 in 75 runs).

**The old test agreed with the bug.** It read the file's own ordering back and
checked it was ascending, then checked the last line covered "a run where every
single one of them left" — a condition no run can produce. A test written from
the data's shape rather than from what the game can do. It now asks
`Run.ending_for()` for every count a run can reach (0 to 24, three nights of
eight hours) and fails if any ending is never returned; stubbing two lines onto
the same threshold makes it name the one that went dark.

## Thirteen portraits nobody would ever have seen

Having fixed the card, the same question asked of the other two kinds of art the
manifest commissions found worse.

**The reader portraits were never displayed anywhere.** `Art.reader_texture()`
existed and was called from no screen at all; the sign-select list drew a sign
badge and nothing else. An artist could have drawn every reader in the game and
never seen one of them in it. The list shows the portrait now, in place of the
badge — the row's own title already says TAURUS, so both would say it twice.

**A delivered sitter portrait was a different size from the placeholder it
replaces**: 96x96 against 112x148, so the reading screen's header would have
shifted the day the first one was finished. And the doc comment said the 3:4
image was cropped square "biased to the top where the face is" —
`KEEP_ASPECT_COVERED` centres, there is no bias, so it took the middle and cut
the top of the head off. The slot is 3:4 now and nothing is cropped. Exactly
3:4: 112x148 is 1.32, not 1.33, and the guide had just been made to promise the
whole image is shown.

**The composure glow that comment promised "so the they're-softening read
survives" was drawn UNDER an opaque covering texture.** It survived nowhere. It
is a rim at the edges now, drawn over the art, a few pixels deep — the face is
never tinted.

All three were invisible because no portrait has been delivered yet, which is
the whole difficulty with art paths: they are dead code until the moment they
matter, and then they matter to somebody else's work. So `test_dead_content` now
asks the manifest what kinds it commissions and fails if any kind has no screen
calling for it. The needle is `Art.<kind>_texture(` **with the prefix** — without
it the definition inside `Art.gd` matches the check made of it and every kind
passes forever, which is exactly how the first version of this test passed with
the reader portraits still displayed nowhere.

**And the artist's list had a mod's card on it.** `gen_art_manifest.gd` reads
live content, which includes whatever packs are enabled on the machine that runs
it, so `card/warm-the-cup` from the example mod had been sitting in the manifest
— with the guide carrying a paragraph telling the artist to ignore it. It keeps
base records only now, and that paragraph is gone. Art commissioned for content
that is not in the game is not a wart to document.

## The card had nowhere to put a drawing

The card face was 122x158 with the name floating in the middle of it — no place
for a picture at all — and the code that handled a delivered picture put it
behind the WHOLE face and scrimmed the name back over the bottom third of it.
Both are the same mistake in two directions: the layout had no space set aside,
so art had to take somebody else's. An artist would have found that out months
later, in their own work.

There is a place now. `UIKit.ART_WELL` is a window of fixed shape held open on
every card whether or not there is anything in it yet, and **nothing is ever
drawn over it** — not the name, not a badge, not a scrim. The numbers sit above
it, the name and the badges below. The card grew from 158 to 184 to pay for it,
and CARD_BAND/HELD_HEIGHT moved with it, since the drawn hands are measured off
the card.

**Empty, it is a recess and nothing else.** No glyph, no motif, no placeholder
illustration — a drawing put there to fill the gap is a drawing somebody has to
argue with later, and an empty frame is an invitation.

**184 is measured, not chosen.** A card's content is tallest, relative to the
card, at the SMALLEST interface size, where the fixed paddings stop shrinking
but the words keep going: 162 needed against 155 declared at 85%, against
222/218 at 130%. 184 is the declared height that covers the worst of them.

**The window is 4:3, and the guide now says so.** It was asking for 512x512
squares with a safe zone, a 36px frame overlap and "the top ~52px carries the
numbers" — advice for a design that no longer exists. It asks for 768x576 and
promises the whole of it is shown. `tests/test_art.gd` fails if that line and
`UIKit.ART_WELL` stop agreeing, and fails if anything on the card face overlaps
the window (both verified by stubbing: a scrim over the face, and the old square
spec back in the guide).

The reward and shop rows carry the same window at three quarters, beside the
row. A full face there pushes the third option below the fold — that is why
those rows are text — but the one screen where a card is chosen for the rest of
a run should show the picture that will be on it.

## Every common resolution, and a test that has seen them

The window-size setting offered five sizes, all 16:9, and nothing had ever built
a screen at any of them but the one the game is drawn for. "The interface
scales" was checked by reading the stretch settings back, which is not the same
as looking at what comes out.

The list is now thirteen: 1024x768, 1280x720, 1280x800, 1366x768, 1440x900,
1600x900, 1680x1050, 1920x1080, 1920x1200, 2560x1080, 2560x1440, 3440x1440,
3840x2160 — 4:3, both 16:10 laptop shapes, 16:9, and two ultrawides.

**Why that is fewer cases than it looks.** With `canvas_items` stretch and
aspect `expand`, the canvas is scaled by the smaller of the two ratios against
1280x720 and the leftover on the other axis becomes more canvas. So the canvas
is never SMALLER than the size the game is drawn for: a taller screen buys
canvas height, a wider one buys canvas width, and the thirteen sizes collapse to
four shapes — 1280x720, 1280x800, 1280x960 and 1706x720. 1280x720 is therefore
the worst case for everything, which is why nothing had broken.

`tests/test_resolutions.gd` builds all twelve screens in every one of the
thirteen, at both interface sizes, and asserts two things per screen: every
focusable control that is not inside a ScrollContainer lies inside the canvas —
a button past the edge is a button nobody can press — and the room covers the
canvas, since the parlour is drawn from its own Control's size and an anchor
that does not follow the window shows as bare background down one side. Both
verified by stubbing: a 2000px-wide button and a room pinned to 400x400 produce
572 failures between them.

`tests/screenshot.gd` now takes any argument shaped WxH, so a screen can be
looked at in a shape the setting actually offers. Which is worth doing: at 4:3
the extra 240 units of canvas height go to the table, and at 21:9 the extra 440
of width let a ten-card hand lay out without the cards overlapping at all.

## The game was drawing itself in the corner of its own window

Looking at the frames the export smoke test leaves behind — which is the whole
reason it keeps them — every one had a black band across the top and its bottom
seventy pixels missing, cards cut off mid-face. The obvious reading was that the
capture was cropping the window, and it would have been easy to stop there.

It was not the capture. The window was at 0,0 and 1280x720; the game was drawing
1152x648 into it:

```
boot:   window=(1280, 720)  root=(1152, 648)
resize: window=(1000, 600)  root=(1152, 648)
```

`project.godot` had never set a canvas size, so it sat on Godot's 1152x648
default, while Settings' default `resolution` is 1280x720 — so the first launch
of every build opened the canvas at one size and immediately asked the OS for a
window at another. Where the display server hands that resize straight back
(any ordinary desktop) `canvas_items` stretch absorbs it and nobody notices.
Where it does not — this project's own Xvfb, and the second line above says
later resizes never arrive either — the viewport keeps the old size and the game
sits in the corner of a black window.

The fix is that the two numbers now have to agree: the canvas is 1280x720, and
`test_settings` checks it against Settings' default resolution, so the pair
cannot drift apart again. `_apply_display()` also stops asking for a resize to
the size it already is, which on boot is now every time.

Two things this cost, both worth naming. The headless suite never opens a
window, so nothing in it could ever have seen this — the only reason it surfaced
is that something looks at the pictures. And `test_scenes`' hand-overflow guard
had 648 typed into it; it now reads the canvas from the project, because a test
measuring the window against a number copied from an older canvas is measuring
an edge the player does not have.

## A rung of the difficulty ladder that did nothing

The ladder in `data/base/difficulty.json` is mine, not the source's — and until
now nothing had ever measured that climbing it makes the game harder. It does
now, because `tests/balance_sim.gd` takes `level=<n>` and `elite=1` and plays
the ladder through Run's own `level_fx()` rather than a copy of it.

The first thing that fell out is that **rung 1 did nothing**. "Every denial wall
is two thicker" is a true sentence about a mechanic almost nobody meets: a
sitter's wall only exists for the two signs that raise one, so `denial_add: 2`
cost the field 0.2 points — and Taurus, alone, ten. Measured, at night 1 step 3,
2000 fights a rung:

| rung | before | after |
|------|--------|-------|
| 0 AN ORDINARY WEEK | 86.9% | 87.4% |
| 1 WORD HAS GOT ROUND | 86.7% | 80.0% |
| 2 A HARD WINTER | 86.6% | 81.0% |
| 3 THEY COME LATE | 79.7% | 71.9% |
| 4 THE DIFFICULT ONES | 78.8% | 71.5% |
| 5 YOU ARE TIRED | 75.8% | 68.2% |

Rung 1 now also carries `max_mul: 1.1` — everyone takes a tenth more moving,
which is the one key every encounter feels. At the hard point (night 2, step 6)
the same ladder runs 63.4% → 52.8% → 40.2% → 37.3%, and the last hour of the
last night on the top rung is 35.6%, right on the source's own "close to
unwinnable" line. That is where the top of a ladder unlocked after nine finished
runs belongs, and the simulator is a greedy auto-player with no marks and no
shopping, so a real player at that rung has more than it does.

**Two rungs this cannot measure, and neither is a fault in them.** `coin_sub`
(rung 2) only moves the purse a run opens with, and the simulator never shops —
which is why rung 2 reads as noise above. `elite_chance` (rung 4) only changes
how OFTEN a difficult caller is offered, and here the fight is handed over
rather than chosen; `elite=1` says what one costs when you sit with it (86.9% →
68.0% at night 1 step 3), and that number times how often one turns up is the
rung's real weight.

The fold in `level_fx()` needed a list, not a type test: JSON has no integer
type, so `2` and `1.1` both arrive as floats, and the "amounts add up" branch
turned a 1.1 multiplier into 1 — a rung that silently does nothing, which is
exactly the bug this whole exercise was about. `Run.SET_OUTRIGHT` names the keys
a higher rung replaces instead of adding to, and `test_run.gd` checks every
declared value survives the fold.

## Whole evenings, which nothing had ever played

`tests/balance_sim.gd` prices one fight, on the ten cards a run starts with. A
player meets something else: the deck grows and marks pile up while the callers
get harder, and ONE of them leaving as they came is the end of the run. So
`tests/run_sim.gd` plays the real `Run` from the first pick to the last knock
(`python3 tests/run_sim.py 40 level=3 policy=greedy`), with something that
searches the orders its hand can be said in, and something that lays one best
card at a time, which is how a beginner plays.

Three things were wrong, none visible one fight at a time:

- **Once learned, the game asked nothing.** The planner finished 96% of evenings
  with 67% of its readings to spare. The callers' composure climbed in a
  straight line and a deck does not. The climb is now data (`evening` in
  `fx.json`: `per_knock` 0.018 and `bend` 0.0070, since moved, twice: see "Gifts that could not grow" and "Two nights nobody could lose"; the source has 0.045 and 0).
- **One sign ended most of the evenings that were lost.** Pisces' wall thickened
  4 after every reading with no ceiling: 22 of 30 defeats for the beginner, and
  half of the planner's. It now comes in by 3 and stops at the sitter's own
  denial (`denial_wall.tide.cap` 1).
- **The beginner died of Pisces, not of playing badly**, so softening it helped
  the player who needed it while the climb caught the one who did not.

Over 39 seeded evenings: the planner finishes 77%, the beginner 41%, and no one
sign is behind more than a fifth of the defeats. The ladder falls as it should
for the planner, over 64 evenings a rung: 69% on the first, 58% on the third,
53% on the fifth, 41% on the sixth. Read those as give or take six points: two
sweeps of 56 had the fourth and the sixth level with each other. The 77% and the
69% are the same rung on different evenings. `tests/test_evenings.gd` holds the
first rung.

All of it is in `fx.json`, so the differential test still compares the rules with
the prototype's own arithmetic: it empties the registry and gets the source's
line back. `tests/test_balance.gd` now measures the readers at the fifth knock of
the second night, because the old position had moved up the new curve.

## The parlour stopped being drawn in code

The room was polygons. It is now a 3D model (`art/blender/`), rendered once per
light and added back together in a shader, so the lamp can still breathe and the
rain still pass. The same camera writes `layout.json` — where the door, the cup,
the Minitel, the pile and every spot on the table are — so what a player can
touch cannot drift from what they see.

Restyling the interface turned up a quieter one. The locale said 99% French while
every card's spoken line, the difficulty names, the rewards and the agenda were
in English: they never passed through a list the coverage was counted against.
`tests/test_leaks.gd` renders the game in a masked language and reads every
label on 471 screens for a word that came through unmasked.

## One name for each kind of thing, and a tooltip that is a page

The author played it and said three things: the cards should be the colour of
their type, the type should be the same everywhere, the tooltips were ugly.

- **An element had two signs.** The drawn icons were added beside the
  specification's shapes (△ ▽ ◇ □) and never replaced them, so a fire card wore
  a flame and was called △ in every rule about it. `Rules.auto_text()` still
  prints the shapes, because it is compared with the prototype letter for
  letter; `UIKit.in_words()` turns them into the element's name on the way to
  the screen. `tests/test_leaks.gd` fails if one reaches a player.
- **A card is dyed.** `UIKit.card_kind()` is the one place that says what a card
  is: an element, neutral, shifting, or every. Its colour is the card's stock,
  its icon and word are in the same place on each face. The archetype badge came
  off the face, being a second system of icons in the same corner; it is in the
  tip, in words.
- **The tooltips are ours** (`autoload/Tips.gd`). Godot's is one unwrapped line
  in the engine's font. Every screen still sets `tooltip_text` and nothing else.
  They answer to focus too when the keys are in use.
- **A card you could not afford could not be read.** Disabled rows ignored the
  mouse, which took their tip away along with their click.
- **Colour marks, ink says.** Rules were set in violet and gold on a dark
  ground. They are in ink now with a coloured edge, on the map and in the
  reading alike (`UIKit.rule_note()`).
- **The element beside a sitter's name was the wrong one.** `sitters.json`
  gives each of them an `el` and `Rules.simulate()` pays +2 for the element of
  their SIGN, which is drawn separately; so the priest was marked WATER while
  the cards he answered to were Air. Found when the author asked for the element
  and the sign to be one line, since a sign belongs to an element.
  `UIKit.sign_note()` says "AIR · AQUARIUS — THE ABSENCE", and the job's rule
  stands under the job's own name. A sitter's `el` only lights their portrait.

## Where to look

- `autoload/Rules.gd` — the scoring engine, pure and stateless, the intended
  single source of truth per `HANDOFF.md`.
- `autoload/Run.gd` — the run/turn state machine.
- `autoload/Save.gd` — run persistence and content re-resolution on load.
- `autoload/Profile.gd` — what persists between runs, and unlock conditions.
- `autoload/Minitel.gd` — the 3615 secret-code channel; see `docs/MINITEL.md`.
- `autoload/Settings.gd` — every player setting, what it applies to, and the
  section list the settings screen renders.
- `autoload/Audio.gd` — named game moments; see `docs/SOUND_GUIDE.md`.
- `autoload/Content.gd` + `autoload/ModLoader.gd` — content loading and the
  mod-pack merge logic; see `docs/MODDING.md`.
- `autoload/Workshop.gd` — the Steam Workshop stub; see `docs/STEAM_WORKSHOP.md`,
  and `docs/STEAM_RELEASE.md` for what a Steam release needs beyond it.
- `autoload/Art.gd` — resolves art ids to textures, null when undelivered;
  see `docs/ART_GUIDE.md` (artist-facing) and `tests/gen_art_manifest.gd`.
- `scenes/` — the playable UI.
- `tests/` — headless tests, runnable without a display. Run them all with
  `tests/run_all.sh` (from `godot/`), which is the only thing that should be
  believed about whether the suite is green: it checks for FAIL lines AND for
  unexpected ERROR/WARNING output, against a named allow-list. Individually:
  `godot --headless --path godot -s tests/test_rules.gd` (scoring engine),
  `tests/test_run.gd` (state machine, plays random full encounters),
  `tests/test_scenes.gd` (instantiates every screen against every game state),
  `tests/test_content_audit.gd` (fx cross-check, the AUDIT tab equivalent),
  `tests/test_minitel.gd` (the 3615 code channel, incl. the guarantee that a
  secret event cannot be met without its code),
  `tests/test_modloader.gd` (pack discovery, the merge rules, and every error
  path, driven with real packs on disk),
  `tests/test_boot.gd` (the game starts — the main scene had no coverage at
  all until a build was exported and run),
  `tests/test_art.gd` (art manifest -> texture pipeline, incl. the
  "runs fine with zero art delivered" guarantee),
  `tests/balance_sim.gd -- <n>` (difficulty report, the BALANCE tab equivalent),
  `tests/gen_art_manifest.gd` (regenerates the artist's checklist from live
  content), `tests/gen_test_art.gd` (dev-only: fake gradient art to exercise
  the delivered-art path),
  `tests/screenshot.gd <scenario> <out.png>` (dev-only: renders one scenario
  under a real Xvfb + software-GL display and saves a PNG — how every UI
  layout claim in this file and in commit messages was actually verified,
  not guessed at; requires `xvfb-run`, not part of the pass/fail test suite).

## You choose first and find out afterwards

The author's rule, and the largest thing the port does that the prototype does not. The
first choices are made without being told what they do; doing a thing once teaches it, and
what is known stays known in every later run (`Profile.knows()`, fed by `Run.met`).

- A CARD keeps its number and its rule until it has been READ OUT. Laying it is not
  enough: a laid card can be taken back, and would have taught for nothing. The sum on the
  bar says "+?" while such a card is in it. When it is read, its rule is written under its
  number and held a little longer.
- A MARK until it has been put on, A SIGN until somebody of it has sat down. At the table
  the sign's rule is always written in full: it is the choice at the door that is blind.
- AN EVENT shows its answers and nothing of what they give, then a page says what came of
  it. An answer given before, in any run, has its gains written on it.
- The seven basics are known from the start, so that a first reading has something to
  stand on. The work view knows everything; "Tell me everything" in the settings does too.

The card that burns is chosen by the player. It was the lowest number, which measured as
one of the best cards in the deck more often than not.

Measured with a player who lays one card at a time and takes a card it does not know for a
plain 3 (390 evenings, five in a row for each new player): 15% finished on the first
evening, 23, 28, 26 and 36% on the fifth, by which time it knows 39 cards of 56. The same
player told everything finishes 40%. So what is learned IS the progression, and nothing
else is handed out for it.

## Gifts that could not grow

Aries' +1 on the first card is +1 on the first knock and on the last, whatever has been
taken in between; eight readers of thirteen were like that, and a reward for them was only
ever a card. Seven of them grow now. `grows` in `readers.json` is {with, per}: one more for every `per` cards of
their element (Aries, Cancer, Virgo, Scorpio), of the element they have least
of (Libra, who is for balance), for every element with three cards (Serpentarius, who has
no element), or for every so many centimes kept (Capricorn, which makes spending a
choice). `Rules.grown()` counts, `Run.run_ctx()` carries it, YOUR DECK says how far it is.

Over 585 evenings with nothing growing, a planner finished 73%, from 44% (Serpentarius) to
96% (Sagittarius). The first version of this left 63% to 93%, and 93 is a sign you pick to
win. Now, over 650: 67%, from 58% (Aries, Aquarius, Libra) to 76% (Gemini), with fifty each,
so give or take seven. A beginner finishes 32%.

What it took: the climb at 0.018 / 0.0084. Leo's extra energy is worth more than anything
else a reader is given, with or without a +1 on fire (87% to 89%), and is paid for with a
card in hand (`hand`: -1; 67%). Gemini and Pisces came out short of the steeper climb:
Gemini's air restores 2 (`own`). Sagittarius does not grow: two readings from the start is
70%, and one that grew was 74% over an evening but 22% with its first ten cards. Taurus'
chain is worth 5, Aquarius' each-other 2. A mark that does the same as a gift does not grow.

tests/test_balance.gd plays the ten starting cards alone, against that climb, so its band
is wide and says only that nobody starts with cards that cannot play.

Those figures, and the bands, have moved since: see the next section.

## Two nights nobody could lose

The evenings came out even, and a study of what they were like to play said they were not
interesting for the right reasons. Every figure is from something that searches its
sentences, opens to whoever looks easiest and goes to the apothecary up to four times,
unless it says otherwise; "a beginner" lays one best card at a time. Plus or minus is 95%.

What was found, over about three thousand seeded evenings:

- **Nothing was ever lost on the first night**, by anybody: 0 of 192, and 0 of 195 for a
  beginner. On the second, 2 and 26. Sixteen knocks got ready for a danger that was all in
  the last eight, where one visit took 6.1 readings against 2.4 at the start, for a
  composure six times as large and sentences not twice as strong.
- **The difficult caller was always the answer.** They leave a ring and asked a third
  more. Letting them in every time finished 84% (+-6) against 65% (+-7), so the figure we
  had been tuning to was not what a good player does.
- **Three marks did nothing that could be measured.** They shared their number with a
  reader's gift, which is small because it is there from the first knock and grows.
- **Plain cards were beaten by other plain cards**, at the same price and element.

What was changed:

- Every sitter stays two readings less and the Mayor too (`turns`). The climb is 0.04 /
  0.0037: nearly as much line as bend, so the second night is already a question.
- A difficult caller asks 1.68 times a plain one's composure, and HAS SAT WITH A READER
  BEFORE 1.93 (`maxMul` in `elite_twists.json`; 1.35 and 1.55 before).
- A mark can carry its own `amount` (`Rules.gift()`): the first card, the last card and the
  first card with no element restore 5. The reader's gift is untouched. Nothing in the
  registry still means the source's rule, which is how the differential test sees none of
  this.
- Cards: Agree That It Is Unfair restores 4, Cry A Little With Them 9, Strength 12; Send Them
  Out The Back Door, Read Their Palm and Ask Them Why restore 8 and cost 2; Lay The Stones
  Out opens for 4. (Agree at 5 gave Cancer 88% with the ten cards it starts with.)
- Four readers, each by their own number, where the shorter visit moved them. Taurus'
  chain is worth 7. Capricorn grows every 30 centimes and not 70. Sagittarius no longer has
  +1 on fire: two readings more out of five was 81%. Aquarius' own element restores 3.
- The ladder: a reading out of five costs far more than one out of seven did, and the top
  rung stood at 3%. The first rung asks a twentieth more and not a tenth; the third, which
  takes a reading away, and the fifth, which takes a card, ask for less composure along
  with it; the fourth sends fewer difficult ones (0.75, and both at once 0.05).

| | before | after | evenings after |
|---|---|---|---|
| planner, the easiest caller | 65% +-7 | 63% +-3 | 1326 |
| planner, the difficult one every time | 84% +-6 | 69% +-5 | 390 |
| a beginner | 34% +-7 | 33% +-5 | 390 |
| planner who never shops | 61% +-7 | 42% +-6 | 234 |
| readings in a visit, by night | 2.4, 3.8, 6.1 | 2.3, 3.1, 4.8 | 1326 |
| a beginner lost on night 1, 2, 3 | 0, 26, 102 of 195 | 6, 43, 213 of 390 | |

By rung, 234 evenings each (+-6): 52, 47, 39, 32, 21%, from 63 on the lowest. By reader, 102
each (+-9): Leo 71, Scorpio 70, Serpentarius 70, Capricorn 68, Sagittarius 66, Cancer 65,
Pisces 65, Gemini 64, Taurus 62, Aries 61, Virgo 61; Aquarius 64 (+-5, 390) and Libra 55
(+-6, 297), who is the one to watch. On the same 390 evenings the difficult caller is worth
7 points more (+-6).

How sure: the planner's row, the rungs, the beginner's and that of who never shops were
measured with difficult callers at 1.65 and Aquarius weaker; the last numbers were played
over 390 of the same evenings and moved the planner by one point (+-2), and the three
harder rungs by 1 to 4 (+-6). The machine is never surprised and knows every card, so none
of this says what an evening feels like.

Two things it brought out. Who never shops falls much further behind than they did: marks
carry an evening more than they used to. Eight visits instead of four are worth 3 points
(+-8), so it is going at all that counts. And **these simulators had been playing with the
example mod's card**, which is loaded whenever the game runs from its source. They play the
base pack alone now (`SimEngine.base_game()`), so older figures in this file have it in.

`tests/run_sim.gd` takes `door=hard`, `shops=N` and `from=I`.

## The room stopped being a photograph of a model

`art/blender/` rendered the parlour as wood and cloth, and the people in it as carved
dolls. The author liked neither the dolls nor, once three others stood beside it, the
look. `art/ink/` draws all of it again as SVG, rasterised by Chromium: same names, same
pieces, same places in `layout.json`, so nothing in the game had to learn it, except:

- The glow behind whoever is sitting is not in a picture. `room.gdshader` cuts it, so that
  it burns tooth by tooth, opens as they mend, and follows `Sitter.TALL` and `HIDDEN`.
- The table's far edge went from 0.386 to 0.440 of the frame, and people are larger.
- Flats and hatching are smaller lossless in 64 colours than lossy, and sharper; the
  pictures with a real glow in them stay lossy (`cards_a.py`).
- On the door's screen the words of an elite with three rules pushed LET THEM IN off the
  bottom, on some evenings (test_resolutions, unseeded). What is not a rule now makes
  room: `Map._make_room()`.

`art/blender/glyphs.py` is still where the twelve signs come from.
