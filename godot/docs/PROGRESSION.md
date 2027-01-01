# What carries over

Two things go from one evening to the next, and they are not the same kind of thing.

| | **What you have done** | **What you know** |
|---|---|---|
| In a word | counted, in the open | never counted, never announced |
| It opens | to whoever has played enough | to whoever knows, at once, on any profile |
| Says how far off it is | always: "7 of 25" | never; not even that it exists |
| Could be given to a friend | no | yes, out loud |
| Kept in | `Profile.STATS` | the player's head; the notebook only remembers |
| Written in | `unlock` on a reader, `unlock_at` on a week | `data/base/secrets.json`, and the Minitel's codes |
| Code | `autoload/Profile.gd` | `autoload/Secrets.gd`, `autoload/Minitel.gd` |

**The test for which side something belongs on:** if somebody starting today could do it by
being told, it is knowledge, and the game must let them. If they could not, it is counted,
and the game must say how far along they are.

## What you have done

Somebody new has four signs, one of each element. Eight more stand in the tray, dimmed, with
what opens them and how far along it is. A lost evening counts: what opens the first ones is
finishing and people sent home whole, not winning. The harder weeks open by evenings finished.

**How fast they open was measured**, on 180 evenings by each of three simulated players
(`tests/run_sim.gd`), replayed in random order. Median evening each opens on:

| | Lion | Virgin | Fish | Water Bearer | Scorpion | Archer | Scales | Goat |
|---|---|---|---|---|---|---|---|---|
| plans the sentence | 1 | 2 | 3 | 4 | 4 | 2 | 2 | 2 |
| lays the best card at a time | 1 | 2 | 3 | 4 | 5 | 3 | 3 | 6 |
| ends early, most evenings | 1 | 4 | 8 | 4 | 13 | 10 | never | never |

The first numbers were guesses, and opened five of the eight on the first evening. The last two
want a good evening and not only many of them.

- `Profile.ahead()`: the doors in sight, nearest first, as `{reader, now, of, text}`.
- `Profile.just_opened`: what the last run to end opened, for its last page.
- A sign played to the end is never taken away, whatever a later version asks.
- **Open every door** in the settings opens all of it. Nothing here is worth keeping from
  somebody who does not want to earn it.

Opened things are never stronger, only other: what is counted must not make the game easier,
or the numbers in `PORTING_NOTES.md` stop meaning anything. Cards and marks are not locked,
because an evening with a number on it has to be the same evening for two people.

## What you know

**What things do.** A card, a mark, a sign, an answer shows its effect once it has been used
(`Profile.knows()`), and who has sat at the table is remembered too.

**Secrets.** Each has:

- a **key** anybody can turn at any time: a code dialled, cards said in an order, things on the
  table touched one after another;
- a **clue**, left by somebody going home. It says there is something to know and never what
  to do;
- what it **told** once done.

What it opens names the secret, so one may open several things and a pack can hang a door on
a secret it did not write:

| to open | write |
|---|---|
| a sign | `"unlock": {"secret": "thirteenth", "hidden": true}` on the reader |
| a Minitel code | `"found": {"secret": "manners"}` on the code |
| a secret event | `"arms": "its title"` on the secret |

`hidden` makes it an empty place on the wall instead of a locked door.

**They chain.** A clue leads to a secret, which gives a code, whose page may be read as a clue
to another. `Père Renaud → DIEU → TREIZE → the thirteenth sign` is the first such chain.

**How many are left is never said.** "3 of 8" turns a secret into a chore, and a pack can add
its own.

## On the screen

| where | what it shows | what it never shows |
|---|---|---|
| **The notebook** (`scenes/Records.gd` on `scenes/Book.gd`), on the menu and behind MENU during an evening | the first flag is what you have done, with the doors in sight; the others are what you know, one thing at a time on the right page | a flag with nothing under it, an empty frame, a count of what is known |
| **Choosing a sign** (`scenes/SignSelect.gd`) | a shut sign in the dark with its measure on the sill; chosen, what it does, what opens it, "7 of 25" | of a hidden one, anything: `ui/niche` is an arch with nobody in it |
| **The last page** (`scenes/RunOver.gd`, `_what_carries_over()`) | whom the evening opened, what it taught (`Run.state["learned"]`), the nearest door | that somebody can still be found |
| **A leaf under MENU** (`autoload/Slips.gd`) | that the notebook has a new page; for a secret done, what it told | over a choice, a count, an open menu, a rule being told |

**A page is unread** until it has been looked at (`Secrets.unread()`, kept in the `pages_read`
stat). It puts a drop of red wax on the way to it, the notebook opens on it, and a clue whose
secret is done since is unread again. A leaf nobody saw is therefore never lost.

"Tell me everything" shows every card, sign, mark and answer in the notebook, and no secret, no
person and no secret hour: those are told by having happened. `tests/test_notebook.gd` holds all
of this.

## Adding one

1. Write it in `data/base/secrets.json` (or a pack's own file, under `"secrets"`).
2. Hang something on it, from the table above.
3. `tests/gen_locale_template.gd`, then the French.
4. `tests/test_progression.gd` checks by itself that the key can be turned, that the clue can
   be met, that it opens something, and that it opens for somebody who never met the clue.

The four there are first drafts. They are the author's to rewrite.
