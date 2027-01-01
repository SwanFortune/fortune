## Autoload. The scoring engine — a faithful line-for-line port of
## elOf()/linkOf()/simulate() from Parlour v23.dc.html (~lines 2034-2129),
## plus the small helpers they lean on (has()/myEl()/elBonus(), ~1775-1816).
##
## Per HANDOFF.md this is meant to be THE single source of truth for scoring:
## both a live per-card preview and the actual reading resolution should call
## simulate() and nothing else. Kept pure and stateless on purpose — every
## function takes its context as parameters instead of reading a global run
## state, so it can be unit-tested head-on (see tests/test_rules.gd) without
## booting a scene tree.
##
## Context shapes, by convention (plain Dictionaries, matching the JSON schema
## in data/base/*.json so a card/sign/job/reader record can be passed straight
## from Content with no translation step):
##   run_ctx = { "reader": <reader dict>, "marks": [<mark/relic dict>, ...], "serp_el": <element key or ""> }
##   fight   = { "sitter", "quirk" (a sign dict), "job" (a job dict), "el" (sitter's element),
##               "max", "hp", "denial", "denialUp", "turn", "turns",
##               "cross": [<card dict>, ...]   -- cards laid this reading, in spoken order
##             }
extends Node


func has(run_ctx: Dictionary, fx_key: String) -> bool:
	var reader: Dictionary = run_ctx.get("reader", {})
	if reader.get("fx", "") == fx_key:
		return true
	for m in run_ctx.get("marks", []):
		if m.get("fx", "") == fx_key:
			return true
	return false


## HOW BIG a reader trait is, from data/base/fx.json. The mechanic is here; the
## size of it is a number the author can tune in one file. `fallback` is what
## the engine was written with, so a trait a mod adds without an `amount` still
## behaves.
static func trait_amount(name: String, fallback: int) -> int:
	var entry: Dictionary = Content.fx.get(name, {})
	return int(entry.get("amount", fallback)) if entry.has("amount") else fallback


## HOW BIG this gift is on whoever is wearing it. A mark that carries an `amount` of its
## own pays that; a reader, and a mark without one, pay the figure in fx.json. They shared
## it, and a number small enough for a reader who has it from the first knock and grows it
## was a mark that did nothing: +1 on the first card moved no evening that could be
## measured. Of two that do the same, the larger. Nothing in the registry for it is the
## source's rule, as everywhere else here, and the mark's figure goes with it.
func gift(run_ctx: Dictionary, fx_key: String, fallback: int) -> int:
	var usual := trait_amount(fx_key, fallback)
	if not Content.fx.has(fx_key):
		return usual
	var best := 0
	if str(run_ctx.get("reader", {}).get("fx", "")) == fx_key:
		best = usual
	for m in run_ctx.get("marks", []):
		if str(m.get("fx", "")) == fx_key:
			best = maxi(best, int(m.get("amount", usual)))
	return best


## HOW FAR A READER'S OWN GIFT HAS GROWN, from what they carry. `grows` in readers.json is
## {with, per}: one more for every `per` of
##   own    cards of their element in the deck
##   least  cards of the element the deck has least of
##   kinds  elements the deck has at least three cards of
##   coin   centimes in the saucer
## A gift that is only a number is as big on the last knock as on the first, and no card
## taken makes it better: eight readers of thirteen had one.
func grown(reader: Dictionary, deck: Array, coin: int) -> int:
	var how: Dictionary = reader.get("grows", {})
	if how.is_empty():
		return 0
	var count := {}
	for el in Content.ring:
		count[el] = 0
	for c in deck:
		var el := str(c.get("el", ""))
		if count.has(el):
			count[el] += 1
	var n := 0
	match str(how.get("with", "")):
		"own": n = int(count.get(str(reader.get("el", "")), 0))
		"least": n = int(count.values().min())
		"kinds": n = count.values().filter(func(k): return k >= 3).size()
		"coin": n = coin
	return n / maxi(1, int(how.get("per", 1)))


## What `fx` adds to its reader's own trait, and to nobody's ring that does the same.
func _more(run_ctx: Dictionary, fx: String) -> int:
	return int(run_ctx.get("grown", 0)) if str(run_ctx.get("reader", {}).get("fx", "")) == fx else 0


func my_el(run_ctx: Dictionary) -> String:
	var reader: Dictionary = run_ctx.get("reader", {})
	if has(run_ctx, "serpent"):
		var se: String = run_ctx.get("serp_el", "")
		return se if se != "" else reader.get("el", "")
	return reader.get("el", "")


## Mirrors elBonus(el) (~1813): the flat table-wide bonus a card of element
## `el` gets from elemental marks/relics plus the reader's own-element bonus
## (own3/serpent give +3 instead of the default +1).
func el_bonus(run_ctx: Dictionary, el: String) -> int:
	if el == "":
		return 0
	var own := el == my_el(run_ctx)
	var mark_bonus := 0
	for m in run_ctx.get("marks", []):
		if m.get("fx", "") == "el" and m.get("el", "") == el:
			mark_bonus += trait_amount("el", 2)
	var own_bonus := 0
	if own:
		if has(run_ctx, "serpent"):
			own_bonus = trait_amount("serpent", 3) + _more(run_ctx, "serpent")
		elif has(run_ctx, "own3"):
			own_bonus = trait_amount("own3", 3)
		else:
			# `own` in readers.json, for one whose gift is enough without it.
			own_bonus = int(run_ctx.get("reader", {}).get("own", 1))
	return mark_bonus + own_bonus


## Mirrors elOf(f, c) (~2034): the *effective* element of a laid card given the
## current fight — chroma cards take the reader's current element, wild/any
## cards take the sitter's element, everything else is just its own el.
func el_of(run_ctx: Dictionary, fight: Dictionary, card: Dictionary) -> String:
	if card.get("chroma", false):
		return my_el(run_ctx)
	if card.get("wild", false) or card.get("any", false):
		return fight.get("el", "")
	return card.get("el", "") if card.get("el") != null else ""


## Mirrors linkOf(f, carried, cur) (~2037): classifies how `cur`'s element
## relates to the element `carried` over from the previous non-neutral card.
func link_of(run_ctx: Dictionary, fight: Dictionary, carried: String, cur: Dictionary) -> String:
	var b := el_of(run_ctx, fight, cur)
	if b == "" or cur.get("neutral", false):
		return "flat"
	if carried == "":
		return "open"
	if carried == b:
		return "same"
	var elements: Dictionary = Content.next_el
	if elements.get(carried, "") == b:
		return "turn"
	if elements.get(b, "") == carried:
		return "back"
	return "break"


## Mirrors simulate(f) (~2048-2129): resolves the whole laid line (fight.cross)
## in spoken order and returns the same shape the source does — rows (per-card
## breakdown), gross/pierced/absorbed/applied totals, bank (faith-only cards),
## over (composure overflow -> faith), hpAfter, extraTurns, coin, and
## shieldNext (what the sitter's denial wall grows to for their next reading).
func simulate(run_ctx: Dictionary, fight: Dictionary) -> Dictionary:
	var quirk: Dictionary = fight.get("quirk", {})
	var laid: Array = fight.get("cross", [])
	var pierce_trait := trait_amount("pierce", 4) + _more(run_ctx, "pierce") if has(run_ctx, "pierce") else 0
	var blank := {
		"rows": [], "gross": 0, "pierced": 0, "absorbed": 0, "applied": 0, "bank": 0, "over": 0,
		"hpAfter": fight.get("hp", 0), "extraTurns": 0, "coin": 0, "halveNote": null,
		"denial": max(0, fight.get("denial", 0) - pierce_trait),
	}
	blank["shieldNext"] = next_wall(fight, blank)
	if laid.is_empty():
		return blank

	var pending := 0
	var gross := 0
	var pierced := 0
	var bank := 0
	var extra_turns := 0
	var coin := 0
	var rows: Array = []
	var said: Array = []
	var job: Dictionary = fight.get("job", {})
	var no_bonus: bool = quirk.get("fx", "") == "nobonus"
	# How many elementless cards may still take the "white" reader bonus this
	# reading. NOT a straight port: the source pays it on every one, which made
	# the seven elementless basics an unconditional +3 each and Virgo the only
	# reader whose bonus asks nothing of the player (docs/PORTING_NOTES.md).
	# 0 or absent in fx.json restores the source's uncapped behaviour.
	var white_cap: int = int(Content.fx.get("white", {}).get("cap", 0))
	var white_used := 0

	var carried := ""
	for n in laid.size():
		var c: Dictionary = laid[n]
		var prev: Dictionary = laid[n - 1] if n > 0 else {}
		var link := link_of(run_ctx, fight, carried, c)
		var is_last := n == laid.size() - 1
		var el := el_of(run_ctx, fight, c)
		var follows_kind: String = c.get("follows", "")
		var follows: bool = c.has("follows") and not prev.is_empty() and (
			(follows_kind == "same" and link == "same") or (follows_kind == "turn" and link == "turn")
		)

		var b: int = int(c.get("f", 0)) + el_bonus(run_ctx, el) + pending
		pending = 0
		if c.has("perEl") and c.has("perAmt"):
			var count := 0
			for x in laid:
				if x != c and el_of(run_ctx, fight, x) == c["perEl"]:
					count += 1
			b += int(c["perAmt"]) * count
		if c.has("bonusFlat"):
			b += int(c["bonusFlat"])
		if c.has("solo") and laid.size() == 1:
			b += int(c["solo"])
		if c.has("perLaid"):
			b += int(c["perLaid"]) * n
		if follows and not no_bonus:
			b += int(c.get("bonus", 0))
		if not no_bonus and n == 0:
			if c.has("opener"):
				b += int(c["opener"])
			if has(run_ctx, "opener"):
				b += gift(run_ctx, "opener", 2) + _more(run_ctx, "opener")
			b += _more(run_ctx, "usury")
			# PIERCE WITH NOTHING TO PIERCE. A wall only exists for the two signs
			# that raise one, so a reader whose whole trait is going through walls
			# had nothing to do in ten matchups out of twelve and measured at the
			# bare floor — the same win rate as a reader with no trait at all.
			# `spare` is what the first card restores instead when the way is
			# already clear. 0 or absent restores the source's behaviour exactly.
			if has(run_ctx, "pierce") and int(fight.get("denial", 0)) <= pierce_trait:
				b += int(Content.fx.get("pierce", {}).get("spare", 0)) + _more(run_ctx, "pierce")
			if job.get("fx", "") == "opener3":
				b += 3
		if not no_bonus and is_last:
			if c.has("closer"):
				b += int(c["closer"])
			if has(run_ctx, "closer"):
				b += gift(run_ctx, "closer", 3) + _more(run_ctx, "closer")
			if job.get("fx", "") == "closer3":
				b += 3
		if link == "same":
			if has(run_ctx, "steady"):
				b += trait_amount("steady", 2)
			if job.get("fx", "") == "steady3":
				b += 3
		if link == "turn" and has(run_ctx, "switch2"):
			b += trait_amount("switch2", 2) + _more(run_ctx, "switch2")
		if el != "" and has(run_ctx, "perOwn") and el == my_el(run_ctx):
			var count2 := 0
			for x in laid:
				if x != c and el_of(run_ctx, fight, x) == el:
					count2 += 1
			b += count2 * trait_amount("perOwn", 1)
		if c.get("neutral", false) and has(run_ctx, "white") and (white_cap <= 0 or white_used < white_cap):
			b += gift(run_ctx, "white", 3) + _more(run_ctx, "white")
			white_used += 1
		if el != "" and el == fight.get("el", ""):
			b += 2

		var total: int = max(0, b)
		var qfx: String = quirk.get("fx", "")
		if qfx == "mutefirst" and n == 0:
			total = 0
		if qfx == "lasthalf" and is_last:
			total = int(floor(total / 2.0))
		if qfx == "halfown" and el == fight.get("el", ""):
			total = int(floor(total / 2.0))
		if qfx == "deadel" and el == quirk.get("dead", ""):
			total = 0
		if qfx == "norepeat" and el != "" and said.has(el):
			total = 0
		if el != "":
			said.append(el)

		if c.has("turn"):
			extra_turns += int(c["turn"])
		if c.has("coin"):
			coin += int(c["coin"])
		var is_bank: bool = c.get("bank", false)
		if is_bank:
			bank += total
		else:
			gross += total
			if c.get("pierce", false):
				pierced += total

		if c.has("next"):
			pending = int(c["next"])
		if el != "" and not c.get("neutral", false):
			carried = el

		var notes: Array = []
		if n == 0:
			notes.append("opens")
		elif is_last:
			notes.append("closes")
		if follows:
			notes.append("follows well")
		if c.get("pierce", false):
			notes.append("past denial")
		if is_bank:
			notes.append("into your faith")
		rows.append({
			"i": n, "name": c.get("n", ""), "el": el, "total": total,
			"bank": is_bank, "pierce": c.get("pierce", false), "link": link,
			"note": " · ".join(notes),
		})

	if quirk.get("fx", "") == "halfbest" and not rows.is_empty():
		var bi := 0
		for n in rows.size():
			if rows[n]["total"] > rows[bi]["total"]:
				bi = n
		var cut: int = rows[bi]["total"] - int(floor(rows[bi]["total"] / 2.0))
		if cut > 0 and not rows[bi]["bank"]:
			rows[bi]["total"] -= cut
			rows[bi]["note"] = (rows[bi]["note"] + " · " if rows[bi]["note"] != "" else "") + "taken back inside"
			gross = max(0, gross - cut)
			if rows[bi]["pierce"]:
				pierced = max(0, pierced - cut)

	var halve_note = null
	if quirk.get("fx", "") == "minthree" and laid.size() < 3:
		gross = 0
		pierced = 0
		halve_note = "fewer than three — wants a performance"

	var denial: int = max(0, fight.get("denial", 0) - pierce_trait)
	var soft: int = gross - pierced
	var absorbed: int = min(denial, soft)
	var applied: int = pierced + max(0, soft - absorbed)
	var max_hp: int = fight.get("max", 0)
	var hp_after: int = min(max_hp, fight.get("hp", 0) + applied)
	var over: int = max(0, fight.get("hp", 0) + applied - max_hp)

	var out := {
		"rows": rows, "gross": gross, "pierced": pierced, "denial": denial, "absorbed": absorbed,
		"applied": applied, "bank": bank, "over": over, "hpAfter": hp_after, "extraTurns": extra_turns,
		"coin": coin, "halveNote": halve_note,
	}
	out["shieldNext"] = next_wall(fight, out)
	return out


## The one place that decides what a sitter's denial wall becomes after a
## reading. Run.resolve_read() and tests/balance_sim.gd both call this rather
## than doing the arithmetic themselves, and simulate() reports its answer as
## `shieldNext` so the UI's preview of next reading's wall can never disagree
## with what actually happens.
##
## NOT a straight port. In the source a wall is a toll charged again in full
## every reading and growing without a ceiling, which made Taurus both the
## hardest sign by a wide margin and, worse, the one that punished the combo
## readers specifically: a flat amount taken off the top of each reading turns
## every below-the-wall reading into exactly zero progress, so what matters is
## a reader's WORST reading, not their average. Measured, that put Gemini at
## 18% and Aries at 93% against the same sign. Here the wall drains: what it
## absorbs is gone from it, so a weak reading still chips away and the sign
## becomes a buffer to break through against its own regrowth. Both the drain
## and the ceiling come from the `denial_wall` registry, so this stays a data
## question rather than a code one, and an fx with no entry there keeps the
## source's behaviour exactly.
##
## THE WALL REGROWS FROM ITS OWN HEIGHT, not from what a piercing reader left
## of it for one reading. Pierce is "goes past the shield entirely; none of it is
## held off": it takes 4 off the wall a reading faces (`sim.denial`) and does not
## knock the wall down. That is the prototype's resolveRead() (~2185,
## `f.denial += f.denialUp`) and its own balance sim, simFight() (~1647), both
## growing the raw figure.
##
## For a while this grew from `sim.denial`, on the strength of the prototype's
## simulate() returning `shieldNext: denial + f.denialUp` from the pierced
## figure. That field is WRITTEN AND NEVER READ in v23 — v20 showed it as a
## preview, which disagreed with its own resolveRead, and v22 dropped the
## preview. Following it made pierce compound: against Pisces a pierce mark held
## the wall at 4 for the whole fight where the prototype grows it 4, 8 … 28, and
## against Taurus the wall SHRANK every reading. Found by
## tests/test_against_the_prototype.gd once it played whole fights through the
## prototype's own flow rather than comparing one reading's fields.
func next_wall(fight: Dictionary, sim: Dictionary) -> int:
	var wall: int = int(fight.get("denial", 0))
	var up: int = fight.get("denialUp", 0)
	if up == 0 and wall == 0:
		return 0
	var rule: Dictionary = Content.denial_wall.get(fight.get("quirk", {}).get("fx", ""), {})
	if bool(rule.get("drain", false)):
		wall = max(0, wall - int(sim.get("absorbed", 0)))
	wall += up
	var cap: int = int(rule.get("cap", 0))
	if cap > 0:
		wall = min(wall, int(fight.get("sitter", {}).get("denial", 0)) * cap)
	return wall


## Mirrors fxAudit() (~1114): cross-checks every fx key referenced by a
## reader/relic/mark ("trait"), sign ("sign"), or job ("job") against the FX
## registry — catches a typo'd fx key, one borrowed from the wrong category
## (e.g. a sign using a job-only fx), or an "el"-flavored fx (like the
## generic elemental relic bonus) missing its element. This is exactly the
## check the source's dev-only AUDIT tab ran continuously while the content
## was being authored; nothing calls it automatically here, so run it via
## `godot --headless -s tests/test_content_audit.gd` after editing any
## data/base/*.json or mod pack.
func fx_audit() -> Array[String]:
	var bad: Array[String] = []
	var fx: Dictionary = Content.fx

	# TRUTHY, the way the prototype asks `!(e.el || e.dead)` — not PRESENT. An
	# element written as "" is no element: the engine finds nothing to match it
	# against, so the relic quietly does nothing, and this is the one check that
	# could have said so. See truthy().
	var check_list = func(list: Array, on: String, name_fn: Callable):
		for e in list:
			# A pack can write "fx": null. Typed straight into a String that was a
			# script error, which aborted the audit's own loop and dropped the very
			# record it was there to report. The prototype prints it as "".
			var raw = e.get("fx")
			var key: String = str(raw) if truthy(raw) else ""
			if not fx.has(key):
				bad.append("%s → unknown fx \"%s\"" % [name_fn.call(e), key])
			elif fx[key].get("on", "") != on:
				bad.append("%s → fx \"%s\" belongs to %s" % [name_fn.call(e), key, fx[key]["on"]])
			elif fx[key].get("needsEl", false) and not (truthy(e.get("el")) or truthy(e.get("dead"))):
				bad.append("%s → fx \"%s\" needs an element" % [name_fn.call(e), key])

	check_list.call(Content.readers, "trait", func(r): return r.get("sign", r.get("k", "?")))
	check_list.call(Content.relics, "trait", func(r): return r.get("n", "?"))
	check_list.call(Content.marks, "trait", func(m): return m.get("n", "?"))
	check_list.call(Content.signs, "sign", func(s): return s.get("n", "?"))

	var job_list: Array = []
	for job_key in Content.jobs.keys():
		var j: Dictionary = Content.jobs[job_key].duplicate()
		j["_k"] = job_key
		job_list.append(j)
	check_list.call(job_list, "job", func(j): return j.get("_k", "?"))

	return bad


## Mirrors autoText(c) (~1251): generates a card's printed effect text from its
## mechanical fields, so a moddable card never needs its text hand-written
## unless it explicitly sets custom=true.
##
## EVERY FRAGMENT GOES THROUGH I18n.t(). This is the mechanical text of all
## fifty-six cards — on the face, in the hand's hint line, on every shop and
## reward row — and it was built from bare English literals, so a French build
## read "Restores 9 more if it is the only thing you say." in the middle of an
## otherwise French sentence. The format strings are the keys, which is the
## source-as-key scheme used everywhere else.
## A NUMBER A CARD DOES NOT CARRY, and zero is not carrying it.
##
## This asked whether the key was PRESENT, and the prototype asks whether the
## number is truthy. Same thing until a card says 0, and then the port printed
## "+0 more if you say it first." and "No energy back." — that last one reaching
## a word ("no", at the head of the number list) that the specification can
## never print, because it only formats a number it has already found truthy.
##
## Reached by a mod, not by the Library: the Library turns a 0 into an erased
## field before it saves (Library.gd, the SpinBox's value_changed). But its own
## panel says "set a value to 0 to remove that effect from the card entirely",
## which teaches exactly the idiom that does NOT work when a pack is written by
## hand — and hand-written packs are the thing docs/MODDING.md exists for.
## Found by tests/test_against_the_prototype.gd — 304 of 600 generated cards
## read differently, every one of them this.
func _says(card: Dictionary, key: String) -> bool:
	return truthy(card.get(key))


## JAVASCRIPT'S TRUTHINESS — what the prototype means every time it writes
## `if (c.draw)` or `e.el || e.dead`: null, "", false and 0 are nothing, and
## anything else is something.
##
## ONE DEFINITION. There were three — here as `int(x) != 0`, in fx_audit() as a
## lambda, and in Feel as _truthy() — each written after the port was caught
## asking whether a field was PRESENT where the prototype asks whether it is
## truthy, three separate times. The `int()` one also crashed on a mod card that
## wrote "draw": null — int(null) is a script error, and the card printed no
## text at all.
static func truthy(v) -> bool:
	match typeof(v):
		TYPE_NIL:
			return false
		TYPE_STRING, TYPE_STRING_NAME:
			return v != ""
		TYPE_BOOL, TYPE_INT, TYPE_FLOAT:
			return bool(v)
	return true


func auto_text(card: Dictionary) -> String:
	var el: Dictionary = Content.elements
	var glyph_of = func(k): return el.get(k, {}).get("glyph", "")
	# THE NUMBER WORDS, each translated on its own. "Draw two." is assembled
	# here rather than written on the card, so without this a French build says
	# "Piochez two."
	var numw = ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]
	var word = func(n: int) -> String: return I18n.t(numw[n]) if n >= 0 and n < numw.size() else str(n)
	var capw = func(s: String) -> String: return s.substr(0, 1).to_upper() + s.substr(1)
	var prev_el := {"earth": "fire", "air": "earth", "water": "air", "fire": "water"}

	var p: Array = []
	if card.get("wild", false):
		p.append(I18n.t("Counts as every element."))
	if card.get("chroma", false):
		p.append(I18n.t("Counts as whatever your element is now."))
	if card.get("any", false):
		p.append(I18n.t("Reads as whatever element they answer to."))
	if _says(card, "bonusFlat"):
		p.append(I18n.t("Restores %d more.") % card["bonusFlat"])
	if card.has("follows") and _says(card, "bonus"):
		var target_el: String = card.get("el", "") if card["follows"] == "same" else prev_el.get(card.get("el", ""), "")
		p.append(I18n.t("+%d more if it follows %s.") % [card["bonus"], glyph_of.call(target_el)])
	if _says(card, "opener"):
		p.append(I18n.t("+%d more if you say it first.") % card["opener"])
	if _says(card, "closer"):
		p.append(I18n.t("+%d more if you say it last.") % card["closer"])
	if _says(card, "solo"):
		p.append(I18n.t("Restores %d more if it is the only thing you say.") % card["solo"])
	if _says(card, "perLaid"):
		p.append(I18n.t("Restores %d more for every card said before it.") % card["perLaid"])
	if card.has("perEl") and _says(card, "perAmt"):
		p.append(I18n.t("+%d for every other %s in the reading.") % [card["perAmt"], glyph_of.call(card["perEl"])])
	if _says(card, "next"):
		p.append(I18n.t("Whatever you say next restores %d more.") % card["next"])
	if _says(card, "energy"):
		p.append(I18n.t("%s energy back.") % capw.call(word.call(int(card["energy"]))))
	if _says(card, "draw"):
		p.append(I18n.t("Draw %s.") % word.call(int(card["draw"])))
	if _says(card, "coin"):
		p.append(I18n.t("%s centimes.") % capw.call(word.call(int(card["coin"]))))
	if _says(card, "turn"):
		p.append(I18n.t("One reading longer.") if card["turn"] == 1 else I18n.t("%s readings longer.") % capw.call(word.call(int(card["turn"]))))
	if card.get("bank", false):
		p.append(I18n.t("Restores faith instead of composure."))
	if card.get("pierce", false):
		p.append(I18n.t("Straight through their denial."))
	if card.get("exhaust", false):
		p.append(I18n.t("Once."))
	return " ".join(p)
