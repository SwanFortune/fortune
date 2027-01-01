## The two things that carry over from one evening to the next: what has been done, which
## opens signs in the open, and what is known, which opens to whoever knows it.
##   godot --headless --path godot -s tests/test_progression.gd
##
## docs/PROGRESSION.md is the design. What is under test is its promises: somebody new has
## four signs and can see what opens the others; nobody is ever shown that a secret exists
## before they have met its clue; and a secret opens on a profile made this minute, to
## somebody who was only told.
extends "res://tests/harness.gd"

var content: Node
var run: Node
var profile: Node
var minitel: Node
var secrets: Node


func setup() -> void:
	content = root.get_node("Content")
	run = root.get_node("Run")
	profile = root.get_node("Profile")
	minitel = root.get_node("Minitel")
	secrets = root.get_node("Secrets")
	root.get_node("Settings")._values["load_example_mods"] = false
	content.reload()


func before_each(_name: String) -> void:
	profile.reset()
	secrets._touched.clear()
	root.get_node("Slips").clear()
	run.state = run.fresh("progress")


func teardown() -> void:
	root.get_node("Slips").clear()
	profile.reset()
	root.get_node("Settings")._values.erase("load_example_mods")
	content.reload()


func _open() -> Array:
	return content.readers.filter(func(r): return not profile.reader_locked(r)).map(func(r): return r["k"])


## One of each element, and the other nine are to come.
func _test_somebody_new_has_one_sign_of_each_element() -> void:
	check(_open() == ["aries", "taurus", "gemini", "cancer"], "open from the start: %s" % [_open()])
	var els: Array = _open().map(func(k): return content.get_reader(k)["el"])
	for el in ["fire", "earth", "air", "water"]:
		check(els.has(el), "nobody of %s to begin with" % el)
	done()


## Every door in sight says what it wants and how far along that is; and doing it opens it,
## and only it is announced.
func _test_every_door_in_sight_can_be_opened_and_says_how_far() -> void:
	var seen: Array = profile.ahead().map(func(a): return a["reader"]["k"])
	check(content.get_reader(seen[0])["unlock"]["at_least"] == 1 and seen[-1] == "capricorn", "with nothing done yet, the shortest is not first: %s" % [seen])
	check(seen.size() == 8 and not seen.has("serpentarius"), "in sight: %s" % [seen])
	for a in profile.ahead():
		var u: Dictionary = a["reader"]["unlock"]
		check(str(a["text"]) != "" and a["now"] == 0 and a["of"] == int(u["at_least"]), "%s: %s" % [a["reader"]["k"], a])
		profile.reset()
		var list: bool = profile.STATS[u["stat"]] is Array
		var nearly := int(u["at_least"]) - 1
		profile._values[u["stat"]] = range(nearly).map(str) if list else nearly
		check(profile.reader_locked(a["reader"]), "%s opens one short" % a["reader"]["k"])
		profile._values[u["stat"]] = range(nearly + 1).map(str) if list else nearly + 1
		check(not profile.reader_locked(a["reader"]), "%s does not open" % a["reader"]["k"])
	profile.reset()
	profile._values["total_mended"] = 24
	check(profile.ahead()[0]["reader"]["k"] == "virgo", "the nearest is not first")
	done()


## The last page is told what the evening opened, once, and a lost evening opens things too.
func _test_an_evening_says_what_it_opened() -> void:
	run.pick_reader(0)
	run.state["mended"] = 25
	run.state["ledger"] = [{"name": "Mme Perrot", "outcome": "left"}]
	run.end_run("failed")
	check(profile.just_opened["readers"] == ["leo", "virgo"], "opened: %s" % [profile.just_opened])
	check(int(profile.just_opened["level"]) == 1, "and the first harder week: %s" % [profile.just_opened])
	run.state = run.fresh("another")
	run.pick_reader(0)
	run.state["ledger"] = [{"name": "Mme Perrot", "outcome": "left"}]
	run.end_run("failed")
	check(profile.just_opened["readers"] == [], "said twice: %s" % [profile.just_opened])
	done()


## A profile from before there were doors keeps everybody it has played.
func _test_nobody_played_is_taken_away() -> void:
	profile._values["readers_finished"] = ["scorpio", "serpentarius"]
	check(_open().has("scorpio") and _open().has("serpentarius"), "taken away: %s" % [_open()])
	done()


func _test_every_door_can_be_opened_in_the_settings() -> void:
	var settings: Node = root.get_node("Settings")
	settings._values["open_everything"] = true
	check(_open().size() == content.readers.size(), "still shut: %s" % [profile._shut()])
	settings._values.erase("open_everything")
	done()


# ── what is known ───────────────────────────────────────────────────────

func _test_the_secrets_are_whole() -> void:
	check(content.secrets.size() >= 4, "%d secrets" % content.secrets.size())
	check(secrets.problems().is_empty(), "\n".join(secrets.problems()))
	# And the check can see: one of each thing that can be wrong.
	content.secrets["broken"] = {"key": {"say": ["No Such Card"]}, "told": ""}
	check(secrets.problems().size() == 3, "a broken one has %d problems: %s" % [secrets.problems().size(), secrets.problems()])
	content.secrets.erase("broken")
	# Every clue is somewhere, and every wall is one that can be reached.
	for id in content.secrets:
		var where: Dictionary = content.secrets[id].get("found", {})
		check(where.size() == 1, "%s has no clue, or two" % id)
		if where.has("sitter"):
			check(not content.get_sitter(str(where["sitter"])).is_empty(), "%s: nobody is called %s" % [id, where["sitter"]])
	done()


## THE WHOLE POINT. Nobody has met a clue, no run has been finished, and somebody who was told
## does it: it opens.
func _test_whoever_knows_can_open_it_at_once() -> void:
	for id in content.secrets:
		profile.reset()
		secrets._touched.clear()
		check(not secrets.solved(id), "%s is done on a new profile" % id)
		_do(id)
		check(secrets.solved(id), "%s: knowing it is not enough" % id)
		for what in secrets.opens(id):
			if what.has("reader"):
				check(not profile.reader_locked(content.get_reader(what["reader"])), "%s does not open %s" % [id, what["reader"]])
			if what.has("code"):
				check(minitel.heard_of().has(what["code"]), "%s does not give 3615 %s" % [id, what["code"]])
		var page: Dictionary = secrets.pages()[0]
		check(page["clue"] == "" and page["told"] != "", "the notebook: %s" % page)
	done()


## Done as a player does it: the Minitel, a reading, a hand on the table.
func _do(id: String) -> void:
	var key: Dictionary = content.secrets[id]["key"]
	if key.has("dial"):
		minitel.submit("3615", key["dial"])
	for t in key.get("touch", []):
		secrets.touched(t)
	if key.has("say"):
		_read(key["say"])


func _read(names: Array) -> void:
	run.state = run.fresh("said")
	run.pick_reader(0)
	run.take_pick(0)
	run.choose(0)
	run.state["f"]["cross"] = names.map(func(n):
		var c: Dictionary = content.get_card(n).duplicate(true)
		c["uid"] = run.uid()
		return c)
	run.read_it()


## The order counts, others may come between unless it says `only`, and near is not enough.
func _test_a_key_is_turned_exactly() -> void:
	_read(["Pour The Tea", "Ask Them To Sit", "Take Their Coat"])
	check(not secrets.solved("manners"), "said backwards, it opened")
	_read(["Take Their Coat", "Ask Them To Sit"])
	check(not secrets.solved("manners"), "without the tea, it opened")
	_read(["Say Their Name", "Ask Them To Sit"])
	check(not secrets.solved("the_name"), "with something after the name, it opened")
	_read(["Take Their Coat", "Light The Lamp", "Ask Them To Sit", "Pour The Tea"])
	check(secrets.solved("manners"), "with the lamp between, it should still open")
	for t in ["door", "door", "cup", "door", "cup"]:
		secrets.touched(t)
	check(not secrets.solved("knocking_back"), "three knocks with a sip between")
	done()


## Nobody is told that there is something to find. The thirteenth is an empty place, not a
## locked door, and the notebook has no page for what has not been met.
func _test_what_is_not_known_is_not_counted() -> void:
	var thirteenth: Dictionary = content.get_reader("serpentarius")
	check(profile.reader_hidden(thirteenth), "the thirteenth is in sight")
	check(secrets.pages().is_empty(), "pages before anything was met")
	check(profile.reader_locked(content.get_reader("leo")) and not profile.reader_hidden(content.get_reader("leo")), "the Lion should be in sight, and shut")
	profile.learn(["clue/manners"])
	check(secrets.pages().size() == 1 and secrets.pages()[0]["told"] == "" and secrets.pages()[0]["clue"] != "", "one clue, one page: %s" % [secrets.pages()])
	# Telling everything about the cards is not doing it.
	var settings: Node = root.get_node("Settings")
	settings._values["tell_everything"] = true
	check(not secrets.solved("manners") and secrets.pages().size() == 1, "the setting did the secret")
	settings._values.erase("tell_everything")
	done()


## Somebody goes home whole and leaves a clue, once; and the run knows what it taught.
func _test_a_clue_is_left_by_somebody() -> void:
	run.pick_reader(0)
	run.take_pick(0)
	run.choose(0)
	run.state["f"]["sitter"] = run.scale_sitter(content.get_sitter("Mme Perrot"), 0, 0)
	run.win(run.state["f"])
	check(secrets.clue_met("manners"), "she said nothing of the coat, the chair and the tea")
	run.state_changed.emit()
	check(secrets.pages().size() == 1, "met twice, or two at once")
	var learned: Array = run.state.get("learned", [])
	check(learned.has("clue/manners") and learned.has("sitter/mme-perrot"), "the run has learned %s" % [learned])
	check(not learned.any(func(id): return str(id).begins_with("told/")), "what the room said is not learned")
	done()
