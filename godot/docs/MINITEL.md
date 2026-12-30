# The Minitel

A terminal that took root on the sideboard. You dial **3615**, type a **code**,
press **ENVOI**, and the glass answers. It is the game's secret-code channel and
its only meta-progression surface that is not a run.

Not in the source prototype; added during the port. See
`docs/PORTING_NOTES.md` for the entry.

## For a player

Main menu → MINITEL, or the Minitel itself, on the table during a reading:
point at it and its screen lights, press it and you turn to the terminal, and
BACK returns to the reading exactly as it was. Type `3615` in the left field,
the code in the right (two letters to twelve), press ENVOI (or Enter). The screen
prints what the service has to say, at the machine's own speed (any key finishes
the page). A service of several pages says so in the corner of the glass; SUITE
and RETOUR (or Page Down and Page Up) turn them, and SOMMAIRE goes back to the
start.

**Codes are found.** Somebody goes home whole and leaves a scrap of paper; one is
folded under a chair leg, on a receipt, at the bottom of another service's page.
A slip slides in with the number and what it was written on
(`autoload/Slips.gd`), and the number is kept in the directory. Until one has been
found there is no directory. The codes found and not yet tried are keys beside the
machine, so a pad can dial them. There is no counter of the ones still out there,
deliberately: a "3 of 8" line turns a secret into a chore, and once a mod can add
its own there is no honest total to print anyway.

Codes survive between runs. They live in the profile, not the save file, so
starting a new run does not spend them.

## For an author or modder

`autoload/Minitel.gd` validates, records and applies; the services themselves
are data, in `data/base/minitel.json`. Most are **the classics** (the weather,
the horoscope, the trains, Ulla, Father Christmas), which pull no lever and are
there to be read. `OEIL` and `SOUS` are marked DEMONSTRATOR in their own `_note`
fields: they exist so the tests exercise the levers on real records. Replace
them.

`found` says where a code turns up and `note` what it is written on
(`Minitel.occasion()` is the list of moments it looks at). One an hour at most: a
visitor whose name has one and whose sign has another gives the first, and keeps
the second for next time. A code with no `found` answers anybody who guesses it;
`ATEL`, the workshop's, is one, and tools are never in the directory. `also` holds
other spellings: codes were four letters once, and METE still reaches METEO.

**A page can show a picture**: `image` beside `screen`, or a page written
`{"image": id, "lines": [...]}`. The id is any picture's (`minitel/bernard`,
`card/the-moon`), and the glass draws it in squares of its own light
(`assets/shaders/videotex.gdshader`), so a drawing needs no preparation: high
contrast on black reads best. The ones here come from `art/blender/tube.py`.

`tests/test_minitel.gd` checks that every place exists and gives its code, that
every picture is there, and that every page fits the glass: eight lines of
thirty-odd characters, or a picture and two.

The schema and the three levers are documented in `docs/MODDING.md` under
**Minitel codes**. In short:

| lever | what it does |
|---|---|
| `grants` | adds to a numeric `Profile.STATS` key |
| `arms` | makes a `"secret": true` event eligible on the map |
| (entering it) | recorded in `codes_entered`, which any `unlock` can test |

### Why only three

The obvious next step is an effect language — "give the player 2 relics and
start night 2 with a mark". It is not here, and not because it would be hard to
write: it would be impossible to *check*. Every other content registry in this
port has a headless test that says a record is well-formed and does what it
claims; a general effect DSL has no such shape, and the failure this project
keeps rediscovering (see `docs/PORTING_NOTES.md`) is content that loads clean
and silently does nothing.

Three named levers can each be validated by name. A code that arms an event
nobody wrote, or adds to a stat that does not exist, gets a warning on the
console and on the Mods screen's load messages — it does not fail quietly.

If a fourth lever is genuinely wanted, add it the same way: a named field, a
check that its target resolves, and a line in `tests/test_minitel.gd`.

### Secret events

`arms` is the interesting one, and it is the only lever that needs anything
outside this file. An event in `events.json` carrying `"secret": true` is
excluded from `Run.ordinary_events()`, which is what the map draws from — so
it is unreachable by any route except a code that arms it. Once armed it is
injected into the map's options at a low rate, so it arrives as a night that
happens to go strangely rather than as a reward screen.

`tests/test_minitel.gd` asserts both halves: that no secret event is in the
ordinary pool, and that an armed one does eventually turn up. The first of
those is the load-bearing one — a bug there would show the player the payoff
for a code they never found.

## The line's speed

`terminal.cps` in `minitel.json` is how many characters a second the tube
prints: 120, which is what a Minitel's 1200 bauds came to at ten bits a
character. The whole page is one stream, in reading order, so a long first line
delays the second as it did on the real thing. With motion off the page is
simply there. `tests/test_minitel.gd` checks that it prints, that a key finishes
it, and that it is not so slow a first page takes more than three seconds.

## What it is made of

The parlour is older than the machine, and the machine has settled in: it grew.
The outline is a real Minitel's; the bark, the sap and the stones are
`art/blender/lib.py` (`minitel()`), and how to repaint them is in
`docs/ART_GUIDE.md`. A new page sends a ring across the glass and the sap runs
bright; between pages it breathes. With motion off it is lit, and still.

## The terminal speaks French

The lines the machine itself prints (`SAY_*` in `autoload/Minitel.gd`) are the
only strings in the game not run through `I18n`. A Minitel is not part of the
interface; it is a French object in the room, and it printed unaccented
capitals because its character set could do nothing else. Translating
`ANNUAIRE ELECTRONIQUE` would not be translating anything.

The chrome *around* the machine — the menu entry, the list of services reached,
the flavour line under the title — is ordinary UI and is translated normally.
A code's own `screen` text is content, and is translatable per line: a pack set
somewhere other than 1980s France will want its own terminal.

## Files

| file | what |
|---|---|
| `autoload/Minitel.gd` | validation, persistence, the three levers |
| `data/base/minitel.json` | the services |
| `scenes/MinitelScreen.gd` | the terminal UI — a thin shell, no rules: pages, keys, the line's speed |
| `autoload/Slips.gd` | the scrap of paper a found code comes on |
| `scenes/Reading.gd` | the machine on the table, one of room.json's `touch` things |
| `tests/test_minitel.gd` | the codes, the levers, the pages and the speed, including the secret-event guard |
| `autoload/Profile.gd` | `codes_entered`, and `meets()` reading it |
| `autoload/Run.gd` | `ordinary_events()` and the armed-event injection |
