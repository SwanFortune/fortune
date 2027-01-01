## Headless smoke test. Run with:
##   godot --headless --path godot -s tests/test_rules.gd
## Exits 0 and prints "ALL PASS" if every assertion holds, exits 1 and prints
## the first failure otherwise. Not a Godot-native GUT test suite (none is
## installed) — a minimal SceneTree script is enough to boot autoloads
## (Content/Rules/etc.) headlessly and exercise them without any UI.
##
## Autoloads are fetched via get_node() at runtime (root.get_node("Content"))
## rather than referenced by their bare global name (Content.foo): a script
## passed to Godot via -s is compiled before the engine registers autoloads
## as global script identifiers, so the bare names aren't resolvable from
## this particular file (they work fine from ordinary scene scripts, which
## load only after the game has finished booting).
extends "res://tests/harness.gd"

var content: Node
var rules: Node


func setup() -> void:
	content = root.get_node("Content")
	rules = root.get_node("Rules")
	# Loaded explicitly rather than trusted to node lifecycle: this used to run
	# before any frame had been processed, when the registries were still empty.
	# The harness awaits a frame first, so this is now belt and braces — and it
	# is the cheap half of the pair.
	content.reload()
	print("[test] Content load errors: ", content.load_errors)


func _test_content_loaded() -> void:
	check(content.signs.size() == 12, "expected 12 signs, got %d" % content.signs.size())
	# Base readers by key rather than a count of the merged list: the example
	# pack now adds a fourteenth to demonstrate the unlock field, and a mod
	# adding a reader is the point of the pipeline rather than a regression.
	for key in ["aries", "taurus", "gemini", "cancer", "leo", "virgo", "libra",
			"scorpio", "sagittarius", "capricorn", "aquarius", "pisces", "serpentarius"]:
		check(not content.get_reader(key).is_empty(), "base reader '%s' should be loaded" % key)
	check(content.jobs.size() == 10, "expected 10 jobs, got %d" % content.jobs.size())
	check(content.sitters.size() == 9, "expected 9 sitters, got %d" % content.sitters.size())
	check(content.has_card("Pour The Tea"), "base card Pour The Tea should be loaded")
	check(content.cards_basics.size() == 7, "expected 7 basic cards, got %d" % content.cards_basics.size())
	done()


func _test_mod_pack_merged() -> void:
	check(bool(root.get_node("Settings").get_value("load_example_mods")),
		"the load_example_mods setting must be on for this test run")
	check(content.has_card("Warm The Cup"), "example mod's new card should have merged in")
	check(content.has_card("Pour The Tea"), "merging a mod pack should not drop base cards")
	done()


## The Mods screen's one real power: switching a pack off has to actually
## unload its records, and switching it back on has to bring them back. The
## base pack is exempt — there is no game left without it — so that is checked
## too rather than left to trust.
func _test_pack_can_be_disabled() -> void:
	var settings: Node = root.get_node("Settings")
	var restore: Array = Array(settings.get_value("disabled_mods")).duplicate()

	check(content.has_card("Warm The Cup"), "precondition: the example pack's card should be loaded")
	var base_records: int = content.cards_minor.size()

	settings.set_value("disabled_mods", ["example.a_new_card"])
	content.reload()
	check(not content.has_card("Warm The Cup"), "a disabled pack's card should be gone")
	check(content.has_card("Pour The Tea"), "disabling a mod must not touch base content")
	check(content.cards_minor.size() == base_records - 1,
		"exactly the disabled pack's records should go, got %d vs %d" % [content.cards_minor.size(), base_records - 1])
	for p in content.packs:
		if str(p.get("id", "")) == "example.a_new_card":
			check(not bool(p["enabled"]), "the pack should still be listed, marked off")

	# The base pack ignores the list entirely.
	settings.set_value("disabled_mods", ["parlour.base"])
	content.reload()
	check(content.has_card("Pour The Tea"), "the base pack must not be disableable")

	settings.set_value("disabled_mods", restore)
	content.reload()
	check(content.has_card("Warm The Cup"), "re-enabling should bring the pack back")
	done()


## A GIFT GROWS with what is carried, by what its rule says and at the rate it says, and
## the reading pays it (Rules.grown()).
func _test_a_readers_gift_grows_with_the_deck() -> void:
	var by := {"aries": 0, "cancer": 0, "virgo": 0, "libra": 0, "scorpio": 0, "capricorn": 0, "serpentarius": 0}
	for r in content.readers:
		if str(r.get("_pack", "parlour.base")) != "parlour.base":
			continue
		var grows: Dictionary = r.get("grows", {})
		check(by.has(r["k"]) == not grows.is_empty(), "%s: grows %s" % [r["k"], grows])
		if grows.is_empty():
			continue
		check(rules.grown(r, [], 0) == 0, "%s: nothing from nothing" % r["k"])
		var full: Array = []
		for el in content.ring:
			for i in 12: full.append({"n": "x", "el": el, "f": 1})
		check(rules.grown(r, full, 200) >= 2, "%s: a deck full of everything should bring it on" % r["k"])
		# Paid, in a reading that touches every trait: two elements in the order of the
		# wheel, one card with none, no wall.
		var i := 0
		var line: Array = [content.cards_basics[1].duplicate()]
		for el in [r["el"], content.ring[(content.ring.find(r["el"]) + 1) % content.ring.size()]]:
			line.append({"n": "y%d" % i, "el": el, "f": 1})
			i += 1
		var f := {"cross": line, "hp": 0, "max": 500, "denial": 0, "quirk": {}, "job": {}, "el": ""}
		var ctx := {"reader": r, "marks": [], "serp_el": r["el"], "grown": 0}
		var before := int(rules.simulate(ctx, f)["gross"])
		ctx["grown"] = 3
		var after := int(rules.simulate(ctx, f)["gross"])
		check(after == before + 3, "%s: grown by 3, the reading goes from %d to %d" % [r["k"], before, after])
	done()


func _mk_run_ctx(reader_key: String, marks: Array = []) -> Dictionary:
	return {"reader": content.get_reader(reader_key), "marks": marks, "serp_el": ""}


func _mk_fight(sitter_el: String, sign_key: String, cross: Array, hp: int = 0, denial: int = 0, max_hp: int = 100) -> Dictionary:
	var sign: Dictionary = content.get_sign(sign_key) if sign_key != "" else {"fx": ""}
	return {
		"el": sitter_el, "quirk": sign, "job": {"fx": ""}, "hp": hp, "max": max_hp,
		"denial": denial, "denialUp": 0, "cross": cross,
	}


## A plain line with no reader passives, no sign denial: total should just be
## the sum of each card's base f (+2 for matching the sitter's element, per
## the "el === f.el" rule in simulate()).
func _test_simulate_basic_line() -> void:
	var ctx := _mk_run_ctx("gemini")  # air reader, no relevant passive for this line
	var tea: Dictionary = content.get_card("Pour The Tea")      # water, f=3
	var palm: Dictionary = {"n": "An earth card", "el": "earth", "f": 3, "cost": 1}
	var fight := _mk_fight("water", "", [tea, palm])
	var sim: Dictionary = rules.simulate(ctx, fight)
	# tea: f=3, el=water=fight.el -> +2 => 5. palm: f=3, el=earth != water -> 3.
	check(sim["rows"][0]["total"] == 5, "tea should score 5 (3 base +2 own-element), got %s" % sim["rows"][0]["total"])
	check(sim["rows"][1]["total"] == 3, "palm should score 3 (earth, off-element), got %s" % sim["rows"][1]["total"])
	check(sim["gross"] == 8, "gross should be 8, got %s" % sim["gross"])
	check(sim["hpAfter"] == 8, "hpAfter should be 8 (denial=0), got %s" % sim["hpAfter"])
	done()


## Taurus sitter (shield fx): a numeric wall absorbs the first `denial` points
## of non-pierced total. cross = [f=5 pierce card, f=3 plain card], denial=4.
## Reader (taurus, earth) and sitter element (earth) are both chosen to NOT
## match the air card, so no incidental own-element bonus muddies the numbers
## (every reader's elBonus gives +1 to their own element regardless of their
## unique fx — see el_bonus() — so this has to be picked deliberately).
func _test_simulate_shield_denial() -> void:
	var ctx := _mk_run_ctx("taurus")
	var name_card: Dictionary = content.get_card("Say Their Name")  # f=5, pierce:true, neutral
	var why_card: Dictionary = {"n": "An air card", "el": "air", "f": 3, "cost": 1}
	var fight := _mk_fight("earth", "taurus", [name_card, why_card], 0, 4)
	var sim: Dictionary = rules.simulate(ctx, fight)
	# gross = 5 + 3 = 8. pierced = 5 (from the pierce card). soft = gross-pierced = 3.
	# absorbed = min(denial=4, soft=3) = 3. applied = pierced + max(0, soft-absorbed) = 5 + 0 = 5.
	check(sim["gross"] == 8, "gross should be 8, got %s" % sim["gross"])
	check(sim["pierced"] == 5, "pierced should be 5, got %s" % sim["pierced"])
	check(sim["absorbed"] == 3, "absorbed should be 3, got %s" % sim["absorbed"])
	check(sim["applied"] == 5, "applied should be 5 (pierce bypasses the wall), got %s" % sim["applied"])
	done()


## next_wall(): the port's own rule (NOT in the source), driven by the
## denial_wall registry — a Taurus wall is worn down by whatever it absorbs and
## thickens 2 again after every reading, and never passes base denial x cap.
## Pisces (tide) is not worn down either, as in the source, but comes in only as far
## as the sitter's own denial: without a shore it ended two evenings in three.
func _test_simulate_wall_growth() -> void:
	var base := 10
	var f := {
		"quirk": content.get_sign("taurus"), "sitter": {"denial": base},
		"denial": base, "denialUp": 2,
	}
	check(rules.next_wall(f, {"absorbed": 0}) == base + 2, "an untouched wall just thickens, got %s" % rules.next_wall(f, {"absorbed": 0}))
	check(rules.next_wall(f, {"absorbed": 6}) == base - 6 + 2, "absorbing should wear the wall down before it thickens, got %s" % rules.next_wall(f, {"absorbed": 6}))
	check(rules.next_wall(f, {"absorbed": 99}) == 2, "a wall worn through cannot go negative, got %s" % rules.next_wall(f, {"absorbed": 99}))

	# Ceiling: at base x cap (2) the wall stops, however many readings bounce.
	f["denial"] = base * 2 - 1
	check(rules.next_wall(f, {"absorbed": 0}) == base * 2, "growth should clamp to base x cap, got %s" % rules.next_wall(f, {"absorbed": 0}))
	f["denial"] = base * 2
	check(rules.next_wall(f, {"absorbed": 0}) == base * 2, "a capped wall should stop growing, got %s" % rules.next_wall(f, {"absorbed": 0}))

	# Pisces: no drain, and a shore.
	var t := {"quirk": content.get_sign("pisces"), "sitter": {"denial": 7}, "denial": 3, "denialUp": 3}
	check(rules.next_wall(t, {"absorbed": 3}) == 6, "tide should not be worn down by what it absorbs, got %s" % rules.next_wall(t, {"absorbed": 3}))
	t["denial"] = 6
	check(rules.next_wall(t, {"absorbed": 0}) == 7, "the tide should stop at their denial, got %s" % rules.next_wall(t, {"absorbed": 0}))

	# A sign with no wall at all must stay at 0 rather than picking up a rule.
	var none := {"quirk": content.get_sign("leo"), "sitter": {"denial": 7}, "denial": 0, "denialUp": 0}
	check(rules.next_wall(none, {"absorbed": 0}) == 0, "a sign with no wall should stay at 0, got %s" % rules.next_wall(none, {"absorbed": 0}))

	# simulate() must report the same number Run will actually set, including
	# for a Scorpio reader, whose pierce trait lowers the *displayed* denial but
	# not the wall itself — these two used to disagree by exactly 4.
	var ctx := _mk_run_ctx("scorpio")
	var why_card: Dictionary = content.get_card("Ask Them Why")
	var fight := _mk_fight("earth", "taurus", [why_card], 0, base)
	fight["denialUp"] = 2
	fight["sitter"] = {"denial": base}
	var sim: Dictionary = rules.simulate(ctx, fight)
	check(sim["shieldNext"] == rules.next_wall(fight, sim),
		"shieldNext must equal what Run will set the wall to, got %s" % sim["shieldNext"])
	done()


## Virgo reader (fx:'white'): elementless cards restore +3, but only the first
## `fx.white.cap` of them in a reading. NOT the source's rule — see the comment
## on white_cap in Rules.simulate().
## HOW MUCH is data now (fx.json's `amount`/`cap`, see Rules.trait_amount) and
## this reads it from there. WHICH CARD and WHEN is the mechanic, and that is
## what these hand-traced cases are for — a test that hard-codes the magnitude
## goes red on every balance pass and teaches nobody anything.
func _test_simulate_white_cap() -> void:
	var cap: int = int(content.fx.get("white", {}).get("cap", 0))
	var amt: int = rules.trait_amount("white", 3)
	check(cap >= 1 and amt >= 1, "the white trait should pay something to at least one card, got %d x %d" % [cap, amt])
	var ctx := _mk_run_ctx("virgo")
	# Three elementless cards, all with a plain base f and no conditional
	# bonuses of their own that would muddy the arithmetic.
	var a: Dictionary = content.get_card("Say Their Name")   # f=5, neutral, pierce
	var b: Dictionary = content.get_card("Take Their Coat")  # f=1, neutral
	var c: Dictionary = content.get_card("Take Their Coat")
	var fight := _mk_fight("earth", "", [a, b, c])
	var sim: Dictionary = rules.simulate(ctx, fight)
	check(sim["rows"][0]["total"] == 5 + amt,
		"the 1st elementless card takes the white bonus, got %s" % sim["rows"][0]["total"])
	check(sim["rows"][1]["total"] == 1 + (amt if cap > 1 else 0),
		"the 2nd elementless card takes it only within the cap, got %s" % sim["rows"][1]["total"])
	check(sim["rows"][2]["total"] == 1 + (amt if cap > 2 else 0),
		"the 3rd elementless card is past the cap and takes nothing, got %s" % sim["rows"][2]["total"])
	done()


## Aries reader has fx:'opener' -> first card spoken restores +2 (on top of
## any card-level opener bonus). Card here has no opener field of its own.
func _test_simulate_reader_opener_passive() -> void:
	var ctx := _mk_run_ctx("aries")
	var why_card: Dictionary = {"n": "An air card", "el": "air", "f": 3, "cost": 1}  # no opener of its own
	var fight := _mk_fight("earth", "", [why_card])   # off-element, sitter is earth not air
	var sim: Dictionary = rules.simulate(ctx, fight)
	# base 3, no el_bonus (air != earth, air != reader.el fire), the opener
	# amount for being spoken first, no own-el +2.
	var opener: int = rules.trait_amount("opener", 2)
	check(opener >= 1, "the opener trait should be worth something, got %d" % opener)
	check(sim["rows"][0]["total"] == 3 + opener,
		"the opener passive should add %d to the first card, got %s" % [opener, sim["rows"][0]["total"]])
	done()


## A MARK'S OWN FIGURE. What it pays is on the mark and not in the gift it shares with a
## reader, its words say the same number, in every language, and a reader's own is not
## touched by it.
func _test_a_mark_pays_what_it_says() -> void:
	var card := {"n": "A bare card", "el": null, "neutral": true, "f": 3, "cost": 1}
	var other := {"n": "An air card", "el": "air", "f": 3, "cost": 1}
	# Which card of the two each gift lands on.
	var where := {"opener": 0, "white": 0, "closer": 1}
	var seen := 0
	for m in content.marks + content.relics:
		if not m.has("amount"):
			continue
		seen += 1
		var fx := str(m["fx"])
		check(where.has(fx), "%s carries an amount, and Rules.gift() is not asked about '%s'" % [m["n"], fx])
		if not where.has(fx):
			continue
		var ctx := _mk_run_ctx("gemini")
		var fight := _mk_fight("earth", "", [other, card] if fx == "closer" else [card, other])
		var bare: int = rules.simulate(ctx, fight)["rows"][where[fx]]["total"]
		ctx["marks"] = [m]
		var worn: int = rules.simulate(ctx, fight)["rows"][where[fx]]["total"]
		check(worn - bare == int(m["amount"]), "%s should pay %d and pays %d" % [m["n"], m["amount"], worn - bare])
		var said := "+%d" % int(m["amount"])
		check(said in str(m["text"]), "%s pays %s and says '%s'" % [m["n"], said, m["text"]])
		var fr := str(JSON.parse_string(FileAccess.get_file_as_string("res://data/base/locale/fr.json"))["locale_fr"].get("mark/%s/text" % root.get_node("Art").slug(str(m["n"])), ""))
		check(said in fr, "%s pays %s and says '%s' in French" % [m["n"], said, fr])
	check(seen >= 3, "only %d mark(s) carry a figure of their own" % seen)

	var usual: int = rules.trait_amount("opener", 2)
	var aries := _mk_run_ctx("aries")
	check(rules.gift(aries, "opener", 2) == usual, "a reader pays their own figure, not a mark's")
	aries["marks"] = [{"n": "x", "fx": "opener"}]
	check(rules.gift(aries, "opener", 2) == usual, "a mark with no figure pays the usual one, once")
	check(rules.gift(_mk_run_ctx("gemini"), "opener", 2) == 0, "nobody wears it and it pays")
	done()


## Virgo (norepeat fx): a sign already spoken in this reading restores nothing
## the *second* time. Two water cards in a row -> second one scores 0.
func _test_simulate_norepeat_sign() -> void:
	var ctx := _mk_run_ctx("gemini")
	var tea: Dictionary = content.get_card("Pour The Tea")               # water, f=3
	var agree: Dictionary = content.get_card("Agree That It Is Unfair")  # water
	var fight := _mk_fight("earth", "virgo", [tea, agree])
	var sim: Dictionary = rules.simulate(ctx, fight)
	check(sim["rows"][0]["total"] == 3, "first water card should score normally (3), got %s" % sim["rows"][0]["total"])
	check(sim["rows"][1]["total"] == 0, "second water card should score 0 under norepeat, got %s" % sim["rows"][1]["total"])
	done()


func _test_auto_text() -> void:
	var name_card: Dictionary = content.get_card("Say Their Name")
	var text: String = rules.auto_text(name_card)
	check(text == "Straight through their denial.", "auto_text for a pierce card, got: %s" % text)
	done()
