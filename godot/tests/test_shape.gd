extends "res://tests/harness.gd"
## A phone on its side: which windows count as one, that every screen a player meets
## fits on the canvas it gets, and that a finger can read a card before playing it.

const PHONE := Vector2i(844, 390)
var shape: Node
var run: Node


func setup() -> void:
	shape = root.get_node("Shape")
	run = root.get_node("Run")


func before_each(_named: String) -> void:
	root.size = PHONE
	shape.fit(Vector2(PHONE))


func teardown() -> void:
	shape.fit(Vector2(1280, 720))
	shape.by_touch = false


func _sit_down() -> void:
	run.state = run.fresh("phone")
	run.pick_reader(0)
	run.take_pick(0)
	run.choose(run.state["options"].find_custom(func(o): return o.has("sitter")))

## FIVE ENERGY stay on their side of the hand on a phone: the fifth was under a card.
func _test_the_energy_is_beside_the_hand_on_a_phone() -> void:
	var shape: Node = root.get_node("Shape")
	var run: Node = root.get_node("Run")
	var was := root.size
	root.size = Vector2i(844, 390)
	shape.by_touch = true
	await process_frame
	run.state = run.fresh("seals")
	run.pick_reader(0)
	run.take_pick(0)
	run.choose(run.state["options"].find_custom(func(o): return o.has("sitter")))
	run.state["f"]["energy"] = 5
	while run.state["f"]["hand"].size() > 6: run.state["f"]["draw"].append(run.state["f"]["hand"].pop_back())
	while run.state["f"]["hand"].size() < 6: run.state["f"]["hand"].append(run.state["f"]["draw"].pop_back())
	var page: Node = load("res://scenes/Reading.tscn").instantiate()
	root.add_child(page)
	for i in 30: await process_frame
	var row: Control = page.find_child("Energy", true, false).get_child(1)
	var last: Control = row.get_child(row.get_child_count() - 1)
	check(row.get_child_count() == 5, "five seals, %d" % row.get_child_count())
	check(last.get_global_rect().end.x < root.get_visible_rect().size.x * 0.175, "the last seal should end before the hand, ends at %.0f of %.0f" % [last.get_global_rect().end.x, root.get_visible_rect().size.x])
	page.queue_free()
	root.size = was
	shape.by_touch = false
	await process_frame
	done()



func _test_which_windows_are_a_phone() -> void:
	for row in [[Vector2(844, 390), true], [Vector2(932, 430), true], [Vector2(667, 375), true],
			[Vector2(1280, 720), false], [Vector2(1024, 600), false], [Vector2(1024, 768), false],
			[Vector2(1920, 1080), false], [Vector2(64, 64), false], [Vector2(390, 844), false]]:
		check(shape.is_low(row[0]) == row[1], "%s should %s a phone on its side" % [row[0], "be" if row[1] else "not be"])
	check(root.content_scale_size == shape.LOW, "a phone should get the small canvas, has %s" % root.content_scale_size)
	# Three pixels to a unit: the same phone, as the browser counts it.
	shape.fit(Vector2(2532, 1170), 3.0)
	check(shape.low(), "a dense screen is still a phone")
	root.size = Vector2i(1280, 720)
	shape.fit(Vector2(1280, 720))
	check(root.content_scale_size == shape.WIDE, "and a window should get the whole one back")
	done()


## Nothing that can be pressed is off the canvas, unless it is down a scroll.
func _test_every_screen_fits() -> void:
	var settings: Node = root.get_node("Settings")
	var was: Variant = settings.get_value("text_scale")
	# The largest text a player can ask for.
	settings.set_value("text_scale", float(settings.DEFS["text_scale"][2]))
	_sit_down()
	# With codes in the directory, which is a row more on the Minitel's plate.
	var minitel: Node = root.get_node("Minitel")
	# The longest last, since the last found are the ones shown: the ones found depend on
	# the evening, and it was an evening of long names that ran HANG UP off a phone.
	var codes: Array = root.get_node("Content").minitel_codes.keys()
	codes.sort_custom(func(a, b): return str(a).length() < str(b).length())
	for code in codes:
		minitel.hear(code)
	for path in ["MainMenu", "SignSelect", "Map", "Reading", "MinitelScreen", "SettingsMenu", "HowToPlay", "Records", "RunOver"]:
		var screen: Node = load("res://scenes/%s.tscn" % path).instantiate()
		root.add_child(screen)
		for i in 4:
			await process_frame
		var window := Rect2(Vector2.ZERO, root.get_visible_rect().size).grow(1.0)
		for c: Control in screen.find_children("*", "Control", true, false):
			if c.focus_mode == Control.FOCUS_NONE or not c.is_visible_in_tree() or c is ScrollContainer:
				continue
			var r := c.get_global_rect()
			check(r.position.x >= window.position.x and r.end.x <= window.end.x, "%s: %s runs off the side, %s in %s" % [path, c.get_class(), r, window])
			check(path != "RunOver" or not c is Button or not _in_a_scroll(c), "RunOver: %s is at the end of a scroll" % [c.text if c is Button else ""])
			if not _in_a_scroll(c):
				check(r.position.y >= window.position.y and r.end.y <= window.end.y, "%s: %s runs off the top or the bottom, %s in %s" % [path, c.get_class(), r, window])
		screen.queue_free()
		await process_frame
	settings.set_value("text_scale", was)
	done()


## What a finger is turned into arrives before the finger does.
func _test_a_finger_is_known_from_its_first_event() -> void:
	for row in [[InputEvent.DEVICE_ID_EMULATION, true], [0, false]]:
		shape.by_touch = not row[1]
		var e := InputEventMouseButton.new()
		e.device = row[0]
		e.pressed = true
		shape._input(e)
		check(shape.by_touch == row[1], "a mouse event from device %d should %s a finger" % [row[0], "be" if row[1] else "not be"])
	done()


func _in_a_scroll(c: Node) -> bool:
	while c != null:
		if c is ScrollContainer:
			return true
		c = c.get_parent()
	return false


func _tap(at: Vector2, to := Vector2.INF) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.device = InputEvent.DEVICE_ID_EMULATION
		e.global_position = at if down or to == Vector2.INF else to
		_under.gui_input.emit(e)

var _under: Control


## A finger cannot hover. The first tap on a card says what it does, the second plays
## it, and one that slid was scrolling.
func _test_a_finger_reads_then_plays() -> void:
	var kit: GDScript = load("res://scenes/UIKit.gd")
	shape.by_touch = true
	var said := []
	var other := Button.new()
	root.add_child(other)
	for look in [true, false]:
		said.clear()
		var row: Control = kit.panel_button([["words", 14]], func(): said.append(1))
		root.add_child(row)
		if look:
			row.set_meta("look_first", true)
		await process_frame
		other.grab_focus()
		_under = row
		_tap(Vector2(10, 10), Vector2(10, 80))
		check(said.is_empty(), "a finger that slid pressed the row")
		other.grab_focus()
		_tap(Vector2(10, 10))
		check(said.size() == (0 if look else 1), "a first tap on something that %s ran it %d times" % ["has to be read" if look else "is a plain row", said.size()])
		_tap(Vector2(10, 10))
		check(said.size() == (1 if look else 2), "and a second tap should run it: %d" % said.size())
		row.queue_free()
	other.queue_free()
	await process_frame
	done()


## WHOEVER SITS DOWN, UNDER ANY SIGN, THE PLATE FINDS ITS SIZE. It is as tall as its
## words and its words are as wide as it lets them be; for some people under some signs
## those two never agreed, and the game was gone (found by test_resolutions.gd, one
## run in two).
func _test_the_plate_settles_for_everybody() -> void:
	var content: Node = root.get_node("Content")
	var settings: Node = root.get_node("Settings")
	var was: Array = [settings.get_value("text_scale"), settings.get_value("locale")]
	root.size = Vector2i(1280, 720)
	shape.fit(Vector2(1280, 720))
	settings.set_value("text_scale", float(settings.DEFS["text_scale"][2]))
	_sit_down()
	var f: Dictionary = run.state["f"]
	for locale in ["en", "fr"]:
		settings.set_value("locale", locale)
		for who: Dictionary in content.sitters:
			for sign_of: Dictionary in content.signs:
				f["sitter"] = who
				f["quirk"] = sign_of
				var screen: Node = load("res://scenes/Reading.tscn").instantiate()
				root.add_child(screen)
				var plate: Control = screen.find_child("Plate", true, false)
				var times := [0]
				plate.resized.connect(func():
					times[0] += 1
					# Stopped here, or the engine goes down with the test.
					if times[0] > 60:
						plate.get_parent().remove_child.call_deferred(plate))
				await process_frame
				await process_frame
				check(times[0] <= 60, "%s under %s (%s): the plate never finds its size" % [who["name"], sign_of.get("sign", sign_of), locale])
				screen.free()
	settings.set_value("text_scale", was[0])
	settings.set_value("locale", was[1])
	done()


## CHOOSING A SIGN SAYS ONE SIGN AT A TIME, and whichever it is, all of it and the button
## that starts the run are on the screen, on the hardest week, whose words are there too.
func _test_one_sign_is_told_at_a_time() -> void:
	var content: Node = root.get_node("Content")
	var i18n: Node = root.get_node("I18n")
	var profile: Node = root.get_node("Profile")
	var was: Dictionary = profile._values.duplicate(true)
	profile._values["best_level"] = content.difficulty.size() - 1
	profile._values["runs_finished"] = 99
	var settings: Node = root.get_node("Settings")
	var tongue: Variant = settings.get_value("locale")
	settings.set_value("locale", "fr")
	for px: Vector2i in [PHONE, Vector2i(1280, 720)]:
		root.size = px
		shape.fit(Vector2(px))
		var screen: Control = load("res://scenes/SignSelect.tscn").instantiate()
		root.add_child(screen)
		for k in 4:
			await process_frame
		var words: ScrollContainer = screen.find_child("Words", true, false)
		var begin: Control = screen.find_child("Begin", true, false)
		for i in content.readers.size():
			screen._show(i)
			for k in 3:
				await process_frame
			var told: Array = content.readers.filter(func(r): return _says(screen, i18n.reader_field(r, "rule")))
			check(told == [content.readers[i]], "%s: on reader %d the screen tells %d of them" % [px, i, told.size()])
			var over := words.get_v_scroll_bar().max_value - words.size.y
			check(over < 1.0, "%s: %s is %dpx too tall for the plate" % [px, content.readers[i]["name"], over])
			check(root.get_visible_rect().encloses(begin.get_global_rect()), "%s: BEGIN is off the screen, at %s" % [px, begin.get_global_rect()])
		screen.queue_free()
		await process_frame
	settings.set_value("locale", tongue)
	profile._values = was
	done()


func _says(at: Node, words: String) -> bool:
	if at.is_queued_for_deletion():
		return false
	if at is Label and (at as Label).text == words:
		return true
	return at.get_children().any(func(c): return _says(c, words))


## THE DOOR TELLS ONE AT A TIME. A finger's press reads them and the button lets them in;
## with a pointer, being on them reads them and a press lets them in.
func _test_the_door_is_read_before_it_is_opened() -> void:
	run.state = run.fresh("the door")
	run.pick_reader(0)
	run.take_pick(0)
	var i18n: Node = root.get_node("I18n")
	var names: Array = run.state["options"].map(func(o): return i18n.sitter_field(o["sitter"], "name") if o.has("sitter") else "")
	check(names.size() > 1 and names[1] != "", "this wants two people at the door")
	var map: Control = load("res://scenes/Map.tscn").instantiate()
	root.add_child(map)
	for k in 3:
		await process_frame
	var about: Node = map.find_child("About", true, false)
	var people: Array = map.find_child("People", true, false).get_children()
	check(_says(about, names[0]) and not _says(about, names[1]), "the first one should be told, and only them")
	shape.by_touch = true
	# The one already looked at: a finger that lands there has read nothing yet.
	for tile: Control in [people[0], people[1]]:
		_touch(tile)
		await process_frame
		check(run.state["screen"] == "map", "a finger's first press let somebody in")
	check(_says(about, names[1]) and not _says(about, names[0]), "a press on the second should tell the second")
	check(map.find_child("Go", true, false) != null, "and there should be a button to let them in")
	shape.by_touch = false
	map.queue_free()
	await process_frame
	done()


## Whoever is at the door, what there is to know about them ends on the screen, and so
## does the button. In French, whose sentences are the longer ones.
func _test_whoever_knocks_fits() -> void:
	var content: Node = root.get_node("Content")
	var settings: Node = root.get_node("Settings")
	var tongue: Variant = settings.get_value("locale")
	settings.set_value("locale", "fr")
	run.state = run.fresh("fits")
	run.pick_reader(0)
	run.take_pick(0)
	var all: Array = []
	for i in content.signs.size():
		var s: Dictionary = content.sitters[i % content.sitters.size()].duplicate(true)
		all.append({"kind": "elite", "sitter": run.elite_of(s, true), "quirk": content.signs[i]})
	for e in content.events + [content.shop]:
		all.append({"kind": "break", "rest": e})
	all.append({"kind": "boss", "sitter": content.boss, "quirk": content.signs[0]})
	for px: Vector2i in [PHONE, Vector2i(1280, 720)]:
		root.size = px
		shape.fit(Vector2(px))
		for k in range(0, all.size(), 4):
			run.state["options"] = all.slice(k, k + 4)
			var map: Control = load("res://scenes/Map.tscn").instantiate()
			root.add_child(map)
			await process_frame
			for who: Label in map.find_children("Who", "Label", true, false):
				check(map._longest_word(who) <= who.size.x + 0.5, "%s: a word of \"%s\" is cut, %d in %d" % [px, who.text, map._longest_word(who), who.size.x])
			for i in run.state["options"].size():
				map._look_at(i)
				for f in 3:
					await process_frame
				var foot: float = map.find_child("About", true, false).get_global_rect().end.y
				check(map.get_combined_minimum_size().x <= root.get_visible_rect().size.x and _widest(map) <= root.get_visible_rect().size.x, "%s: %s pushes the page %dpx wide" % [px, _of(run.state["options"][i]), _widest(map)])
				check(foot <= root.get_visible_rect().size.y, "%s: %s runs %dpx off the bottom" % [px, _of(run.state["options"][i]), foot - root.get_visible_rect().size.y])
			map.queue_free()
			await process_frame
	settings.set_value("locale", tongue)
	done()


func _of(o: Dictionary) -> String:
	return "%s, %s" % [o["sitter"]["name"], o["quirk"]["k"]] if o.has("sitter") else str(o["rest"]["title"])



func _widest(page: Node) -> float:
	return page.find_children("*", "Button", true, false).reduce(func(far, b): return maxf(far, b.get_global_rect().end.x), 0.0)


func _touch(tile: Control) -> void:
	for down in [true, false]:
		var tap := InputEventMouseButton.new()
		tap.button_index = MOUSE_BUTTON_LEFT
		tap.pressed = down
		tap.position = tile.get_global_rect().get_center()
		tap.global_position = tap.position
		tile.gui_input.emit(tap)


## A finger that wanted to know what a thing does used to have bought it.
func _test_a_finger_looks_before_it_buys() -> void:
	run.state = run.fresh("shop")
	run.pick_reader(0)
	run.take_pick(0)
	run.state["coin"] = 60
	run.state["pick"] = run.build_shop()
	run.state["screen"] = "pick"
	var screen: Control = load("res://scenes/PickScreen.tscn").instantiate()
	root.add_child(screen)
	for k in 3:
		await process_frame
	shape.by_touch = true
	var go: Button = screen.find_child("Go", true, false)
	check(go != null and not go.disabled and screen._on == 0, "a phone should have a button that takes what is outlined, the first one")
	var offers: Array = screen.find_children("*", "PanelContainer", true, false).filter(func(c): return c.focus_mode == Control.FOCUS_ALL and c.has_node("Lines"))
	check(offers.size() == run.state["pick"]["opts"].size(), "should find the offers, found %d" % offers.size())
	_touch(offers[1])
	_touch(offers[1])
	check(run.state["coin"] == 60, "a finger's press bought it")
	check(screen._on == 1, "and the button should be on the second now, is on %d" % screen._on)
	shape.by_touch = false
	screen.queue_free()
	await process_frame
	done()


## On a phone the plate about the person comes down as far as the cards, and both the sum
## and what a card does were written across it.
func _test_nothing_is_written_over_the_plate() -> void:
	_sit_down()
	var f: Dictionary = run.state["f"]
	f["energy"] = 9
	run.lay_card(f["hand"][0]["uid"])
	run.lay_card(run.state["f"]["hand"][0]["uid"])
	var reading: Control = load("res://scenes/Reading.tscn").instantiate()
	root.add_child(reading)
	for k in 6:
		await process_frame
	var plate: Rect2 = reading.find_child("Plate", true, false).get_global_rect()
	for name_ in ["Said", "Strip"]:
		var it: Control = reading.find_child(name_, true, false)
		check(it != null and it.size.x > 0.0, "%s should be on the screen" % name_)
		check(it != null and not plate.intersects(it.get_global_rect()), "%s is over the plate: %s on %s" % [name_, it.get_global_rect() if it != null else null, plate])
	reading.queue_free()
	await process_frame
	done()

