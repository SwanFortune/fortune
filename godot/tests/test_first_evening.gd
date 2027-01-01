## WHAT SOMEBODY WHO HAS NEVER PLAYED IS SHOWN, and that it is shown once: who knocks first
## (Run.gentle_first()), and the lines the room says as things happen (scenes/Reading.gd,
## LESSONS). Every line is asked for at its moment, and refused at the wrong one.
extends "res://tests/harness.gd"

var run: Node
var content: Node
var profile: Node
var settings: Node
var mode: Node
var _kept := {}
var _work: bool

const STATS := ["known", "runs_finished", "runs_won", "best_streak_readings"]


func setup() -> void:
	run = root.get_node("Run")
	content = root.get_node("Content")
	profile = root.get_node("Profile")
	settings = root.get_node("Settings")
	mode = root.get_node("Mode")
	_work = mode.work
	for k: String in STATS:
		_kept[k] = profile.get_stat(k)
	root.size = Vector2i(1280, 720)


func before_each(_name: String) -> void:
	mode.work = false
	for k: String in STATS:
		profile.set_stat(k, [] if k == "known" else 0)


func teardown() -> void:
	mode.work = _work
	for k: String in STATS:
		profile.set_stat(k, _kept[k])


## A table with one person at it, `cards` laid by name and these in hand.
func _table(sign: String, cards: Array, hand: Array = []) -> Dictionary:
	# An evening of its own, as Run.visit() tells them apart.
	run.state = run.fresh("first")
	run.pick_reader(0)
	run.take_pick(0)
	run.start_fight({"kind": "sitter", "sitter": content.sitters[0], "quirk": content.get_sign(sign)})
	var f: Dictionary = run.state["f"]
	f["energy"] = 9
	f["hand"] = []
	for n in cards + hand:
		var c: Dictionary = content.get_card(n).duplicate(true)
		c["uid"] = "t%d" % f["hand"].size()
		f["hand"].append(c)
	for i in cards.size():
		run.lay_card("t%d" % i)
	return f


## Which line is being said, on a screen opened now; "" for none.
func _said(wait := 1.5) -> String:
	var page: Control = load("res://scenes/Reading.tscn").instantiate()
	root.add_child(page)
	await create_timer(wait).timeout
	var l: Control = page.find_child("Lesson", false, false)
	var id := str(l.get_meta("id")) if l != null else ""
	page.queue_free()
	await process_frame
	return id


func _only(id: String) -> void:
	var others: Array = ["composure", "energy", "sign", "order", "last"].filter(func(x): return x != id)
	profile.set_stat("known", others.map(func(x): return "told/" + x))


func _test_the_first_to_knock_are_gentle() -> void:
	var least: Array = content.sitters.map(func(s): return int(s["max"]))
	least.sort()
	for i in content.readers.size():
		run.state = run.fresh("first%d" % i)
		run.pick_reader(i)
		var rolls: int = run.rng.state
		var later: Array = run.state["plan"].slice(1).duplicate(true)
		run.gentle_first()
		var opts: Array = run.state["options"]
		check(run.rng.state == rolls, "no roll: the rest of the evening is the one the seed made")
		check(run.state["plan"].slice(1) == later, "nor is any other hour touched")
		check(opts.size() == 2 and run.state["plan"][0]["offers"] == ["sitter", "sitter"], "two people, as the evening's page says")
		for o in opts:
			check(int(o["sitter"]["max"]) <= least[1], "%s has more to be moved than two others" % o["sitter"]["name"])
			check(o["quirk"]["fx"] != "halfown" or o["quirk"]["el"] != run.state["reader"]["el"], "%s halves everything this reader has" % o["quirk"]["k"])
	done()


## What "gentle" means, played: two cards a reading from the left, which is how a person who
## knows nothing plays, gets nearly everybody through, whichever reader and whichever of the two.
func _test_and_a_beginner_gets_through() -> void:
	var rules: Node = root.get_node("Rules")
	for who in 2:
		var lost := 0
		var of := 0
		for i in content.readers.size():
			for n in 6:
				run.state = run.fresh("easy%d" % n)
				run.pick_reader(i)
				run.gentle_first()
				run.take_pick(0)
				run.choose(who)
				for turn in 30:
					if not run.state["res"].is_empty():
						break
					for k in 2:
						var can: Array = run.state["f"]["hand"].filter(func(c): return int(c["cost"]) <= int(run.state["f"]["energy"]))
						if not can.is_empty():
							run.lay_card(can[0]["uid"])
					run.resolve_read(rules.simulate(run.run_ctx(), run.state["f"]))
				of += 1
				lost += int(run.state["res"]["kind"] == "lose")
		check(lost * 5 <= of, "visitor %d: %d of %d lost" % [who, lost, of])
	done()


## The screen is what asks for it, and only when nobody has ever sat down.
func _test_only_the_very_first_evening() -> void:
	check(await _opens_gently(""), "the first evening of all")
	check(not await _opens_gently("grandmother"), "a seed typed by hand is that evening")
	profile.set_stat("known", ["sign/leo"])
	check(not await _opens_gently(""), "somebody has sat down already")
	profile.set_stat("known", [])
	profile.set_stat("runs_finished", 1)
	check(not await _opens_gently(""), "a run is behind them")
	profile.set_stat("runs_finished", 0)
	settings._values["tell_everything"] = true
	check(not await _opens_gently(""), "everything was asked for")
	settings._values.erase("tell_everything")
	done()


func _opens_gently(seed_text: String) -> bool:
	var page: Control = load("res://scenes/SignSelect.tscn").instantiate()
	root.add_child(page)
	await process_frame
	page._seed_field.text = seed_text
	page._start(0)
	page.queue_free()
	await process_frame
	var names: Array = run.state["options"].filter(func(o): return o.has("sitter")).map(func(o): return o["quirk"]["k"])
	return names == ["virgo", "libra"] and run.state["options"].size() == 2


func _test_the_bar_is_named_while_nothing_is_laid() -> void:
	_only("composure")
	_table("leo", [], ["Ask Them To Sit"])
	check(await _said() == "composure", "it should be said when they sit down")
	_only("composure")
	_table("leo", ["Ask Them To Sit"], ["Say Their Name"])
	check(await _said() == "", "and not over a card")
	done()


func _test_seals_left_are_said_after_one_card() -> void:
	_only("energy")
	_table("leo", ["Ask Them To Sit"], ["Say Their Name"])
	check(await _said() == "energy", "one card, and seals for another")
	check(not profile.get_stat("known").has("told/energy"), "too short to have been read")
	run.lay_card("t1")
	check(await _said() == "", "nothing more is said in the same reading")
	check(profile.get_stat("known").has("told/energy"), "but it was done, and that is the end of it")
	_only("energy")
	_table("leo", ["Ask Them To Sit"], [])
	check(await _said() == "", "nothing else to say: no advice to say it")
	_only("energy")
	_table("leo", ["Ask Them To Sit", "Say Their Name"], ["Light The Lamp"])
	check(await _said() == "", "they have gone on by themselves")
	done()


func _test_the_sign_is_named_when_it_acts() -> void:
	_only("sign")
	_table("sagittarius", ["Ask Them To Sit"])
	check(await _said() == "sign", "the last card is halved")
	_only("sign")
	_table("gemini", [], ["Ask Them To Sit"])
	check(run.state["f"]["taken"] != null and await _said(6.0) == "sign", "a card has gone from the hand")
	_only("sign")
	_table("capricorn", ["Ask Them To Sit"])
	check(await _said() == "", "no fire, nothing taken: nothing to say")
	_only("sign")
	_table("taurus", ["Ask Them To Sit"])
	check(await _said() == "sign", "a wall is the sign's doing too")
	_only("sign")
	_table("sagittarius", ["Kick The Chair Over"])
	check(await _said() == "", "a card nobody has said keeps its secret")
	done()


func _test_the_order_is_named_when_a_figure_moves() -> void:
	_only("order")
	_table("capricorn", ["Light The Lamp", "Say Their Name"])
	check(await _said() == "order", "the lamp was last, and is not any more")
	profile.set_stat("known", ["told/composure", "told/last", "told/sign"])
	_table("capricorn", ["Light The Lamp"], ["Say Their Name"])
	check(await _said() == "energy", "seals first")
	run.lay_card("t1")
	check(await _said() == "order", "and the order in the same reading, because it moved now")
	_only("order")
	_table("capricorn", ["Say Their Name", "Shuffle And Cut"])
	check(await _said() == "", "nothing moved")
	done()


func _test_the_last_reading_is_called_the_last() -> void:
	_only("last")
	var f := _table("leo", [], ["Ask Them To Sit"])
	check(await _said() == "", "the first is not the last")
	f = _table("leo", [], ["Ask Them To Sit"])
	f["turn"] = f["turns"]
	check(await _said() == "last", "what is at stake, before it is lost")
	done()


## Once, and for nobody who has understood.
func _test_never_twice_and_never_to_who_knows() -> void:
	_table("leo", [], ["Ask Them To Sit"])
	check(await _said(3.4) == "composure", "said")
	check(profile.get_stat("known").has("told/composure"), "and remembered once it has been read")
	_table("leo", [], ["Ask Them To Sit"])
	check(await _said() == "", "never again")
	for how: String in ["best_streak_readings", "runs_won"]:
		profile.set_stat("known", [])
		profile.set_stat(how, 3)
		_table("leo", [], ["Ask Them To Sit"])
		check(await _said() == "", "not to somebody with %s behind them" % how)
		profile.set_stat(how, 0)
	settings._values["tell_everything"] = true
	_table("leo", [], ["Ask Them To Sit"])
	check(await _said() == "", "nor with everything told")
	settings._values.erase("tell_everything")
	done()


## On a phone a card held up is read where the line is: one of the two at a time, and the
## line is back when the card is put down.
func _test_a_card_held_up_has_the_floor() -> void:
	root.size = Vector2i(844, 390)
	_only("energy")
	_table("virgo", ["Light The Lamp"], ["Shuffle And Cut", "Ask Them To Sit", "Sit With The Silence"])
	var page: Control = load("res://scenes/Reading.tscn").instantiate()
	root.add_child(page)
	await create_timer(1.5).timeout
	var line: Control = page.find_child("Line", true, false)
	check(line != null and line.visible, "nothing said on the phone")
	if line != null:
		var met := false
		for uid in page._faces:
			var face: Control = page._faces[uid]
			(face.get_meta("look") as Callable).call()
			for k in 3:
				await process_frame
			var over: bool = (page._over.get_node("Strip") as Control).get_global_rect().intersects(line.get_global_rect())
			met = met or over
			check(line.visible != over, "the words of a card and the line: one %s the other" % ("over" if over else "hidden without"))
		check(met, "no card's words come near the line: this measures nothing")
		page._put_down()
		for k in 3:
			await process_frame
		check(line.visible, "not back once the card is down")
	page.queue_free()
	await process_frame
	root.size = Vector2i(1280, 720)
	done()


## It stands in nobody's way: no click, no focus, nothing under it that is pressed, and it is
## inside the window in both shapes, on a full table.
func _test_it_stops_nothing() -> void:
	for at: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
		root.size = at
		for laid: Array in [[], ["Ask Them To Sit", "Light The Lamp", "Say Their Name"], ["Shuffle And Cut", "Ask Them To Sit", "Take Their Coat", "Light The Lamp", "Shuffle And Cut", "Turn The Top Card", "Say Their Name"]]:
			_only("sign" if not laid.is_empty() else "composure")
			_table("sagittarius", laid, ["Set Down The Cloth", "Kick The Chair Over"])
			var page: Control = load("res://scenes/Reading.tscn").instantiate()
			root.add_child(page)
			await create_timer(1.5).timeout
			var lesson: Control = page.find_child("Lesson", false, false)
			check(lesson != null, "%s, %d laid: nothing said" % [at, laid.size()])
			if lesson != null:
				var l: Control = lesson.get_child(0)
				var r := l.get_global_rect()
				check(lesson.mouse_filter == Control.MOUSE_FILTER_IGNORE and l.mouse_filter == Control.MOUSE_FILTER_IGNORE and l.focus_mode == Control.FOCUS_NONE, "it takes a press")
				check(Rect2(Vector2.ZERO, page.size).encloses(r), "%s: out of the window at %s" % [at, r])
				for other: String in ["Plate", "Said", "Say", "Energy"]:
					var o: Control = page.find_child(other, true, false)
					if o != null:
						var box := o.get_global_rect()
						check(not box.intersects(r), "%s, %d laid: over %s" % [at, laid.size(), other])
				for face in page._faces.values():
					check(not face.get_global_rect().intersects(r), "%s, %d laid: over a card" % [at, laid.size()])
				var mid := page.size.x * 0.5
				check(not Rect2(mid - 60, 60, 120, 90).intersects(r), "%s, %d laid: over their face" % [at, laid.size()])
			page.queue_free()
			await process_frame
	root.size = Vector2i(1280, 720)
	done()
