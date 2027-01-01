## YOU CHOOSE FIRST AND FIND OUT AFTERWARDS (Profile.knows()): what a card, a mark, a sign
## or an answer does is not shown until it has been done once, in any run. And the two
## choices that changed with it: which card burns, and what came of an event.
extends "res://tests/harness.gd"

var run: Node
var content: Node
var profile: Node
var mode: Node
var _known: Array
var _work: bool


func setup() -> void:
	run = root.get_node("Run")
	content = root.get_node("Content")
	profile = root.get_node("Profile")
	mode = root.get_node("Mode")
	_known = profile.get_stat("known")
	_work = mode.work


func before_each(_name: String) -> void:
	mode.work = false
	profile.set_stat("known", [])
	run.state = run.fresh("knowing")
	run.pick_reader(0)
	run.take_pick(0)


func teardown() -> void:
	mode.work = _work
	profile.set_stat("known", _known)


func _said(n: Node) -> String:
	var out := str((n as Label).text) if n is Label else ""
	for c in n.get_children():
		out += " | " + _said(c)
	return out


func _open(path: String) -> Node:
	var page: Node = load(path).instantiate()
	root.add_child(page)
	for i in 3: await process_frame
	return page


func _sit_down() -> void:
	run.choose(run.state["options"].find_custom(func(o): return o.has("sitter")))


func _test_a_card_says_what_it_does_once_it_has_been_said() -> void:
	var kit = load("res://scenes/UIKit.gd")
	var mine: Dictionary = run.state["deck"].filter(func(c): return c["n"] == "Kick The Chair Over")[0]
	var basic: Dictionary = content.cards_basics[0]
	check(profile.knows_card(basic), "the seven everybody starts with are known")
	check(not profile.knows_card(mine), "a card nobody has said is not")
	var rule: String = kit.card_rule(mine)
	check(rule != "" and not kit.card_text(mine).contains(rule), "and does not say its rule")
	var face: Control = kit.card_face(mine, func(): pass)
	check(_said(face).contains("?") and not _said(face).contains("+%s" % mine["f"]), "nor its number: %s" % _said(face))
	check(not (face.tooltip_text + str(face.get_meta("tip")) + str(face.get_meta("line"))).contains(rule), "nor anywhere on it")
	face.free()
	_sit_down()
	run.state["f"]["cross"] = [mine]
	run.resolve_read(root.get_node("Rules").simulate(run.run_ctx(), run.state["f"]))
	check(profile.knows_card(mine), "read out, it is known")
	check(kit.card_text(mine) == rule, "and says so: %s" % kit.card_text(mine))
	run.state = run.fresh("another")
	check(profile.knows_card(mine), "in the next run too")
	done()


## Laying a card and taking it back is free: it must not teach anything, and nor may the sum.
func _test_laying_is_not_saying() -> void:
	_sit_down()
	var f: Dictionary = run.state["f"]
	f["denial"] = 0
	f["quirk"] = content.get_sign("aries")
	var mine: Dictionary = run.state["deck"].filter(func(c): return c["n"] == "Kick The Chair Over")[0]
	f["cross"] = [content.cards_basics[1].duplicate(), mine]
	var page := await _open("res://scenes/Reading.tscn")
	check(not profile.knows_card(mine), "laid is not read")
	check(_said(page).contains("+?"), "the sum should keep the secret")
	page.queue_free()
	await process_frame
	done()


func _test_a_sign_is_known_once_somebody_of_it_sat_down() -> void:
	var o: Dictionary = run.state["options"].filter(func(x): return x.has("sitter"))[0]
	run.state["options"] = [o]
	var rule: String = root.get_node("I18n").sign_rule(o["quirk"], o["sitter"])
	var door := await _open("res://scenes/Map.tscn")
	check(not _said(door).contains(rule), "the door should not say what a sign nobody met does")
	door.queue_free()
	run.choose(0)
	check(profile.knows(run.sign_id(o["quirk"])), "sitting down with them teaches it")
	var table := await _open("res://scenes/Reading.tscn")
	check(_said(table).contains(rule), "and the table says it in full")
	table.queue_free()
	await process_frame
	done()


## In the back room the answer comes first: nothing on it says what it gives, the page
## after does, and the next time it is written on it.
func _test_an_event_is_told_after_the_answer() -> void:
	for e in content.events:
		if e.get("secret", false):
			continue
		for i in e["opts"].size():
			profile.set_stat("known", [])
			run.state["pick"] = run.build_event(e)
			run.state["screen"] = "pick"
			var o: Dictionary = e["opts"][i]
			var gives := []
			for k in o.get("reward", {}):
				if k != "burn": gives.append("+%d" % int(o["reward"][k]))
			var page := await _open("res://scenes/PickScreen.tscn")
			var words := _said(page)
			check(not words.contains(str(o["text"])), "%s: told before it is chosen" % e["title"])
			for g in gives:
				check(not words.contains(g), "%s: %s shown before it is chosen" % [e["title"], g])
			page.queue_free()
			run.take_pick(i)
			if run.state["pick"].get("kind", "") == "burn":
				run.skip_pick()
				continue
			check(run.state["pick"].get("kind", "") == "after", "%s: something should come of it" % e["title"])
			page = await _open("res://scenes/PickScreen.tscn")
			words = _said(page)
			check(words.contains(str(o["text"])), "%s: and be told: %s" % [e["title"], words])
			for g in gives:
				check(words.contains(g), "%s: %s given and not said" % [e["title"], g])
			page.queue_free()
			run.state["pick"] = run.build_event(e)
			page = await _open("res://scenes/PickScreen.tscn")
			for g in gives:
				check(_said(page).contains(g), "%s: known, %s should be on it" % [e["title"], g])
			page.queue_free()
			await process_frame
	done()


## The card that burns is the one chosen, and it is paid for when it burns.
func _test_the_player_says_what_burns() -> void:
	run.state["coin"] = 50
	run.state["pick"] = run.build_shop()
	run.state["screen"] = "pick"
	var at: int = run.state["pick"]["opts"].size() - 1
	var price := int(run.state["pick"]["opts"][at]["cost"])
	run.take_pick(at)
	check(run.state["pick"]["kind"] == "burn" and int(run.state["coin"]) == 50, "asked first, not paid yet")
	run.skip_pick()
	check(run.state["pick"].get("kind", "") == "shop", "changing one's mind goes back to the shelf")
	run.take_pick(at)
	var page := await _open("res://scenes/PickScreen.tscn")
	var go: Button = page.find_child("Go", true, false)
	check(go.disabled, "nothing burns until a card is held out")
	page._hold_out(3, page.find_child("Deck", true, false))
	check(not go.disabled, "and then it can")
	page.queue_free()
	var gone: Dictionary = run.state["pick"]["opts"][3]["card"]
	var before: int = run.state["deck"].size()
	run.take_pick(3)
	check(run.state["deck"].size() == before - 1, "one card fewer")
	check(not run.state["deck"].any(func(c): return c["uid"] == gone["uid"]), "and it is %s" % gone["n"])
	check(int(run.state["coin"]) == 50 - price, "paid once: %d" % int(run.state["coin"]))
	await process_frame
	done()


## Anybody who would rather read first can ask for it.
func _test_the_setting_tells_everything() -> void:
	var settings: Node = root.get_node("Settings")
	var mine: Dictionary = content.get_card("Kick The Chair Over")
	check(not profile.knows_card(mine), "unknown to begin with")
	settings._values["tell_everything"] = true
	check(profile.knows_card(mine), "asked for, told")
	settings._values.erase("tell_everything")
	done()
