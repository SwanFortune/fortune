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


## A finger, the way the engine has it: the touch, turned into a mouse, through the
## viewport. This used to call the row's own handler, which left out the half of it where
## the engine moves the focus first, and said ALL PASS while every first tap in the game
## played the card.
func _tap(at: Vector2, to := Vector2.INF) -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.pressed = down
		e.position = root.get_final_transform() * (at if down or to == Vector2.INF else to)
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await process_frame


## A finger cannot hover. The first tap on a card says what it does, the second plays
## it, and one that slid was scrolling.
func _test_a_finger_reads_then_plays() -> void:
	var kit: GDScript = load("res://scenes/UIKit.gd")
	var said := []
	var other := Button.new()
	other.position = Vector2(600, 300)
	root.add_child(other)
	for look in [true, false]:
		said.clear()
		var row: Control = kit.panel_button([["words", 14]], func(): said.append(1))
		root.add_child(row)
		row.position = Vector2(40, 40)
		row.size = Vector2(200, 120)
		if look:
			row.set_meta("look_first", true)
		await process_frame
		var on := row.get_global_rect().get_center()
		other.grab_focus()
		await _tap(on, on + Vector2(0, 50))
		check(said.is_empty(), "a finger that slid pressed the row")
		other.grab_focus()
		await process_frame
		await _tap(on)
		check(row.has_focus(), "the tap should reach the row at all")
		check(said.size() == (0 if look else 1), "a first tap on something that %s ran it %d times" % ["has to be read" if look else "is a plain row", said.size()])
		await _tap(on)
		check(said.size() == (1 if look else 2), "and a second tap should run it: %d" % said.size())
		row.queue_free()
	other.queue_free()
	await process_frame
	done()


## ONE CARD UP AND ONE NOTE, under a finger: nothing stands up by itself, a tap looks,
## the button takes, and a tap on nothing puts the card down again.
func _test_a_tap_looks_and_a_button_lays() -> void:
	_sit_down()
	shape.by_touch = true
	var f: Dictionary = run.state["f"]
	f["energy"] = 3
	for c in f["hand"]:
		c["cost"] = 1
	# The last one cannot be paid for: it is read all the same, and takes no focus.
	f["hand"][-1]["cost"] = 9
	var reading: Control = load("res://scenes/Reading.tscn").instantiate()
	reading._told = ""
	root.add_child(reading)
	for k in 90:
		await process_frame
	var faces: Array = f["hand"].map(func(c): return reading._faces[c["uid"]])
	# Once they are all down: a card still in the air is not one to look at.
	for k in 2000:
		if not faces.any(func(c): return c.has_meta("_dealing")):
			break
		await create_timer(0.01).timeout
	var up := func(): return faces.filter(func(c): return c.z_index > 0)
	var strip: Control = reading.find_child("Strip", true, false)
	var put: Button = reading.find_child("Put", true, false)
	var laid: int = f["cross"].size()
	check(up.call().is_empty() and strip.modulate.a == 0.0, "%d cards stand up before one is touched" % up.call().size())
	check(reading._rules.visible, "somebody who has just sat down should have their rules open")
	for face: Control in [faces[0], faces[-1], faces[1]]:
		await _tap(face.get_global_rect().get_center())
		check(up.call() == [face], "a tap should stand that card up and no other: %d are" % up.call().size())
		check(strip.modulate.a == 1.0, "and say what it does")
		check(put.visible == (face != faces[-1]), "with a button, if it can be paid for")
		check(not reading._rules.visible, "and the rules should make way for it")
		check(run.state["f"]["cross"].size() == laid, "looking at a card laid it")
	# Eight pixels lie between two cards of five: the nearer one answers.
	for face: Control in [faces[2], faces[0]]:
		await _tap(face.get_global_rect().get_center() + Vector2(face.size.x * 0.5 + 2.0, 0))
		check(up.call() == [face], "a finger just beside a card should raise it: %d are up" % up.call().size())
	await _tap(Vector2(root.get_visible_rect().size.x * 0.5, 110))
	check(up.call().is_empty() and strip.modulate.a == 0.0 and not put.visible, "a tap on nothing should put it down")
	await _tap(reading.find_child("Plate", true, false).get_global_rect().get_center())
	check(reading._rules.visible, "a tap on the plate should have the rules back")
	# The one furthest right, whose words and button lie over the Minitel.
	var far: Control = faces[-2]
	await _tap(far.get_global_rect().get_center())
	check(put.get_global_rect().intersects(reading.touch_rect("dial", root.get_visible_rect().size)), "this is the case where they meet")
	await _tap(put.get_global_rect().get_center())
	check(run.state["f"]["cross"].size() == laid + 1, "and the button should lay it")
	check(current_scene == null or current_scene.scene_file_path.ends_with("Reading.tscn"), "a tap on the button went to %s" % (current_scene.scene_file_path if current_scene != null else ""))
	# Laying goes to the screen it leads to, which is nobody's here.
	await process_frame
	if current_scene != null:
		unload_current_scene()
	shape.by_touch = false
	reading.queue_free()
	await process_frame
	done()


## EIGHT CARDS LIE ONE OVER THE NEXT, and what each is worth has to be on the part of it
## that shows. It was in the far corner, under the next one.
func _test_a_full_hand_shows_what_each_is_worth() -> void:
	_sit_down()
	var f: Dictionary = run.state["f"]
	while f["hand"].size() < 8 and not f["draw"].is_empty():
		f["hand"].append(f["draw"].pop_back())
	check(f["hand"].size() == 8, "the test needs eight cards, has %d" % f["hand"].size())
	var reading: Control = load("res://scenes/Reading.tscn").instantiate()
	root.add_child(reading)
	for k in 90:
		await process_frame
	reading._put_down()
	for k in 20:
		await process_frame
	for i in 7:
		var face: Control = reading._faces[f["hand"][i]["uid"]]
		var next: Control = reading._faces[f["hand"][i + 1]["uid"]]
		var top: Control = (face.get_meta("between") as Control).get_parent()
		var worth: Label = top.get_children().filter(func(c): return c is Label)[-1]
		check(worth.get_global_rect().end.x <= next.get_global_rect().position.x + 1.0, "card %d's worth ends at %d, under the next at %d" % [i, worth.get_global_rect().end.x, next.get_global_rect().position.x])
	reading.queue_free()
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
			# The empty niche tells nobody's.
			var due: Array = [] if profile.reader_hidden(content.readers[i]) else [content.readers[i]]
			check(told == due, "%s: on reader %d the screen tells %d of them" % [px, i, told.size()])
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


## WHAT IS FOR SALE IS ALL ON THE SCREEN, whatever it is and however large the words: the
## third of the apothecary's was cut, and what it cost was under the edge.
func _test_the_offers_fit() -> void:
	var settings: Node = root.get_node("Settings")
	var was: Variant = settings.get_value("text_scale")
	var locale: Variant = settings.get_value("locale")
	settings.set_value("locale", "fr")
	var content: Node = root.get_node("Content")
	for scale in [1.0, float(settings.DEFS["text_scale"][2])]:
		settings.set_value("text_scale", scale)
		for size in [PHONE, Vector2i(750, 342), Vector2i(860, 480)]:
			root.size = size
			shape.fit(Vector2(size))
			for mark in [content.marks[9], content.marks[13], content.relics[2]]:
				run.state = run.fresh("fits")
				run.pick_reader(0)
				run.take_pick(0)
				run.state["pick"] = run.build_shop()
				run.state["pick"]["opts"][1]["mark"] = mark
				run.state["screen"] = "pick"
				var page: Control = load("res://scenes/PickScreen.tscn").instantiate()
				root.add_child(page)
				for k in 5:
					await process_frame
				var said := "%s at %d%%, %s" % [size, int(scale * 100), mark["n"]]
				var scroll: ScrollContainer = page.find_children("*", "ScrollContainer", true, false)[0]
				var shown := scroll.get_global_rect().grow(1.0)
				for tile: Control in page._tiles:
					check(shown.encloses(tile.get_global_rect()), "%s: an offer is cut, %s in %s" % [said, tile.get_global_rect(), shown])
				var window := Rect2(Vector2.ZERO, root.get_visible_rect().size)
				var about: Control = page.find_child("About", true, false)
				check(window.encloses(about.get_global_rect()), "%s: what is said about them runs off, %s in %s" % [said, about.get_global_rect(), window])
				page.queue_free()
				await process_frame
	settings.set_value("text_scale", was)
	settings.set_value("locale", locale)
	done()


## A FINGER HITS WHAT IS THIRTY-SIX UNITS HIGH: the sliders were eighteen.
func _test_everything_is_as_tall_as_a_finger() -> void:
	_sit_down()
	for path in ["MainMenu", "SettingsMenu", "HowToPlay", "Records", "Credits", "RunOver", "PickScreen", "ModsScreen"]:
		if path == "PickScreen":
			run.state["pick"] = run.build_shop()
		var screen: Node = load("res://scenes/%s.tscn" % path).instantiate()
		root.add_child(screen)
		for part in (screen._sections().size() if path == "SettingsMenu" else 1):
			if path == "SettingsMenu":
				screen._select(part)
			for i in 3:
				await process_frame
			for c: Control in screen.find_children("*", "Control", true, false):
				if c.focus_mode == Control.FOCUS_NONE or not c.is_visible_in_tree() or c is ScrollContainer or c.is_queued_for_deletion():
					continue
				# The header's have room round them that is theirs (RunHeader.Chip).
				if c is Button and c.get_script() != null:
					continue
				check(c.size.y >= 35.5, "%s %d: %s '%s' is %d high" % [path, part, c.get_class(), c.text if c is Button else "", c.size.y])
		screen.queue_free()
		await process_frame
	done()


## THE CARD THEIR SIGN TOOK is seen going, once, clear of the plate and of the hand.
func _test_a_card_that_slips_is_seen_going() -> void:
	for size in [PHONE, Vector2i(1280, 720)]:
		root.size = size
		shape.fit(Vector2(size))
		_sit_down()
		var f: Dictionary = run.state["f"]
		run.state["seed"] = "slips %s" % size
		f["taken"] = f["hand"].pop_back()["n"]
		for again in 2:
			var reading: Control = load("res://scenes/Reading.tscn").instantiate()
			root.add_child(reading)
			for k in 5:
				await process_frame
			var gone: Control = reading.find_child("Slipped", true, false)
			check((gone != null) == (again == 0), "%s: built %d times, it should be said once" % [size, again + 1])
			if gone != null:
				# Where it comes to rest, not on its way there.
				await create_timer(1.2).timeout
				var here := gone.get_global_rect()
				check(Rect2(Vector2.ZERO, root.get_visible_rect().size).encloses(here), "%s: off the screen at %s" % [size, here])
				for other in ["Plate", "Strip"]:
					check(not here.intersects((reading.find_child(other, true, false) as Control).get_global_rect()), "%s: it is over the %s" % [size, other])
				for face: Control in reading._faces.values():
					check(not here.intersects(face.get_global_rect()), "%s: it is over a card, %s on %s" % [size, here, face.get_global_rect()])
			reading.queue_free()
			await process_frame
	done()


## A code found waits until nothing is being chosen, comes up on the Minitel and over
## nothing else, goes when there is something to do, and one is enough for an hour.
func _test_a_slip_is_out_of_the_way() -> void:
	var slips: Node = root.get_node("Slips")
	var codes: Array = root.get_node("Content").minitel_codes.keys()
	for size in [PHONE, Vector2i(1280, 720)]:
		root.size = size
		shape.fit(Vector2(size))
		_sit_down()
		slips.clear()
		run.state["pick"] = run.build_shop()
		var page: Control = load("res://scenes/PickScreen.tscn").instantiate()
		root.add_child(page)
		root.get_node("Minitel").heard.emit(codes[0])
		root.get_node("Minitel").heard.emit(codes[1])
		for k in 6:
			await process_frame
		check(slips.showing() == null, "%s: a code comes up while something is being chosen" % size)
		page.free()
		run.win(run.state["f"])
		page = load("res://scenes/ResultScreen.tscn").instantiate()
		root.add_child(page)
		for k in 6:
			await process_frame
		check(slips.showing() != null, "%s: a code is not shown once there is nothing to choose" % size)
		if slips.showing() != null:
			var view := root.get_visible_rect().size
			var machine: Rect2 = load("res://scenes/Table.gd").minitel_rect(view).grow(24.0)
			for it: Control in slips.showing().get_children():
				var here := it.get_global_rect()
				check(here.intersects(machine) and here.end.x <= view.x and here.end.y <= machine.end.y + 20.0, "%s: %s is at %s, off the Minitel at %s" % [size, it.name, here, machine])
				check(not here.intersects(page.find_child("Plate", true, false).get_global_rect()), "%s: %s is on what is being read" % [size, it.name])
			slips._since = slips.SHOWN_FOR
			for k in 6:
				await process_frame
			check(slips.showing() == null and slips._waiting.size() == 1, "%s: two codes in one hour" % size)
		page.free()
		slips.clear()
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



## A chip in the header is drawn half as high as a finger is wide: it answers past its edge.
func _test_a_finger_finds_the_header() -> void:
	_sit_down()
	var page: Control = load("res://scenes/Map.tscn").instantiate()
	root.add_child(page)
	await process_frame
	await process_frame
	var chips: Array = page.find_children("*", "Button", true, false).filter(func(b): return b.get_global_rect().end.y < 60.0)
	check(chips.size() == 3, "three chips in the header, found %d" % chips.size())
	var per: float = root.get_final_transform().get_scale().y
	for b: Button in chips:
		var tall := range(-60, 100).filter(func(y): return b._has_point(Vector2(b.size.x * 0.5, y))).size()
		check(tall * per >= 36.0, "%s answers over %d units of a finger's 36" % [b.text, tall * per])
	page.queue_free()
	await process_frame
	done()


## AN HOUR THAT IS OVER IS NOT CUT IN THE MIDDLE OF A WORD: L'APOTHICAIR, and an E under it.
func _test_the_agenda_breaks_no_word() -> void:
	var settings: Node = root.get_node("Settings")
	var was: Variant = settings.get_value("locale")
	settings.set_value("locale", "fr")
	for px: Vector2i in [PHONE, Vector2i(1280, 720)]:
		root.size = px
		shape.fit(Vector2(px))
		run.state = run.fresh("agenda")
		run.pick_reader(0)
		run.take_pick(0)
		run.state["step"] = 2
		run.state["log"] = [{"kind": "sitter", "name": "Ambroise Marchand", "outcome": "mended"},
			{"kind": "break", "shop": true, "name": "THE APOTHECARY", "title": ""}]
		var page: Control = load("res://scenes/Map.tscn").instantiate()
		root.add_child(page)
		for k in 3:
			await process_frame
		var seen := 0
		for l: Label in page.find_children("*", "Label", true, false):
			if l.autowrap_mode == TextServer.AUTOWRAP_OFF or l.size.x > 260.0:
				continue
			seen += 1
			for word in l.text.split(" ", false):
				var wide: float = l.get_theme_font("font").get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
				check(wide <= l.size.x + 1.0, "%s: '%s' is %d wide in %d" % [px, word, wide, l.size.x])
		check(seen > 0, "nothing was looked at")
		page.queue_free()
		await process_frame
	settings.set_value("locale", was)
	done()


## Everybody, going home as they came, in the longer language: the plate and its button
## stay on the phone, and off whoever is getting up behind the table.
func _test_the_goodbye_is_seen_and_so_is_the_way_on() -> void:
	var settings: Node = root.get_node("Settings")
	var tongue: Variant = settings.get_value("locale")
	settings.set_value("locale", "fr")
	var page_size := root.get_visible_rect().size
	for who in root.get_node("Content").sitters:
		_sit_down()
		var f: Dictionary = run.state["f"]
		f["sitter"] = who
		run.lose(f, "left")
		var page: Control = load("res://scenes/ResultScreen.tscn").instantiate()
		root.add_child(page)
		for k in 4:
			await process_frame
		var plate: Rect2 = page.find_child("Plate", true, false).get_global_rect()
		check(plate.end.y <= page_size.y, "%s: the plate ends at %.0f of %.0f" % [who["name"], plate.end.y, page_size.y])
		check(plate.end.x <= page_size.x * 0.42, "%s: the plate reaches %.0f of %.0f, over their face" % [who["name"], plate.end.x, page_size.x])
		page.queue_free()
		await process_frame
	settings.set_value("locale", tongue)
	done()


## The last page fits, with the Mayor on it: what he is known by is a sentence, and on
## one line it made his sheet twice as wide as the phone, THE MENU with it.
func _test_the_last_page_fits_with_everybody_on_it() -> void:
	var settings: Node = root.get_node("Settings")
	var content: Node = root.get_node("Content")
	var tongue: Variant = settings.get_value("locale")
	var was: Variant = settings.get_value("text_scale")
	settings.set_value("locale", "fr")
	for scale in [1.0, float(settings.DEFS["text_scale"][2])]:
		settings.set_value("text_scale", scale)
		_sit_down()
		var ledger: Array = []
		for who: Dictionary in content.sitters + [content.boss]:
			ledger.append({"name": who["name"], "role": who["role"], "outcome": "mended", "night": 2, "at": "23:30", "said": who["win"]})
		run.state["over"] = {"head": "", "title": "", "body": "", "lines": [], "ledger": ledger}
		var page: Control = load("res://scenes/RunOver.tscn").instantiate()
		root.add_child(page)
		for k in 6:
			await process_frame
		var window := root.get_visible_rect().size
		for c: Control in page.find_children("*", "Label", true, false) + page.find_children("*", "Button", true, false):
			check(c.get_global_rect().end.x <= window.x, "at %.1f '%s' ends at %.0f of %.0f" % [scale, c.text.left(30), c.get_global_rect().end.x, window.x])
		page.queue_free()
		await process_frame
	settings.set_value("text_scale", was)
	settings.set_value("locale", tongue)
	done()


## What the door answers a finger: above the cards, on its own dark flat, and without a
## tip beside it saying that it is a door.
func _test_a_finger_at_the_door_is_answered_once() -> void:
	shape.by_touch = true
	_sit_down()
	var page: Control = load("res://scenes/Reading.tscn").instantiate()
	root.add_child(page)
	for k in 10:
		await process_frame
	var door: Button = page.find_child("Touch_door", true, false)
	door.pressed.emit()
	await process_frame
	check(door.has_meta("tip_off"), "a finger at the door gets the tip as well as the answer")
	var said: Label = page.find_child("Whisper", true, false)
	check(said.get_global_rect().end.y <= page._held.global_position.y, "the answer ends at %.0f, over the cards that begin at %.0f" % [said.get_global_rect().end.y, page._held.global_position.y])
	check(said.get_theme_stylebox("normal") is StyleBoxFlat, "the answer lies on the picture with nothing under it")
	page.queue_free()
	await process_frame
	shape.by_touch = false
	done()


## What an elite leaves you is named on the plate without the plate going over their face.
func _test_what_they_left_you_fits_beside_them() -> void:
	var settings: Node = root.get_node("Settings")
	var tongue: Variant = settings.get_value("locale")
	settings.set_value("locale", "fr")
	var page_size := root.get_visible_rect().size
	for relic: Dictionary in root.get_node("Content").relics:
		_sit_down()
		run.win(run.state["f"])
		run.state["res"]["lines"].append({"left": "Off a hard one", "right": run._named("mark", relic["n"], "n"), "note": ["it stays on your hands"]})
		var page: Control = load("res://scenes/ResultScreen.tscn").instantiate()
		root.add_child(page)
		for k in 4:
			await process_frame
		var plate: Rect2 = page.find_child("Plate", true, false).get_global_rect()
		check(plate.end.x <= page_size.x * 0.42, "%s: the plate reaches %.0f of %.0f, over their face" % [relic["n"], plate.end.x, page_size.x])
		page.queue_free()
		await process_frame
	settings.set_value("locale", tongue)
	done()


## TWELVE CARDS ARE ONE ROW. The tenth and after wrapped onto a second, which is below the
## screen: cards in the hand that could not be seen or laid.
func _test_a_very_full_hand_is_one_row() -> void:
	_sit_down()
	var f: Dictionary = run.state["f"]
	for i in 12 - f["hand"].size():
		var more: Dictionary = f["hand"][i % 3].duplicate(true)
		more["uid"] = "more%d" % i
		f["hand"].append(more)
	var reading: Control = load("res://scenes/Reading.tscn").instantiate()
	root.add_child(reading)
	for k in 90:
		await process_frame
	var rows := {}
	for face: Control in reading._faces.values():
		rows[roundi(face.position.y)] = true
	check(reading._faces.size() == 12 and rows.size() == 1, "%d cards lie in %d rows" % [reading._faces.size(), rows.size()])
	reading.queue_free()
	await process_frame
	done()


## TEN CARDS LAID, at both sizes: what was said is on its own ground. Not on the candle, the
## deck, the glass of the Minitel, the plate about them, or the hand.
func _test_ten_cards_said_lie_on_nothing() -> void:
	var settings: Node = root.get_node("Settings")
	var tongue: Variant = settings.get_value("locale")
	settings.set_value("locale", "fr")
	var table := load("res://scenes/Table.gd")
	for size in [PHONE, Vector2i(1280, 720)]:
		root.size = size
		shape.fit(Vector2(size))
		_sit_down()
		var f: Dictionary = run.state["f"]
		for k in 10:
			var c: Dictionary = f["hand"][k % f["hand"].size()].duplicate(true)
			c["uid"] = "laid%d" % k
			f["cross"].append(c)
		var page: Control = load("res://scenes/Reading.tscn").instantiate()
		root.add_child(page)
		for k in 8:
			await process_frame
		var said: Rect2 = page.find_child("Said", true, false).get_global_rect()
		var view := root.get_visible_rect().size
		var wick: Vector2 = table.at(table.layout()["wick"], view)
		var deck: Vector2 = table.at(table.layout()["deck_quad"][0], view)
		var in_the_way := {"the glass": table.rect("minitel_screen", view), "the plate": page.find_child("Plate", true, false).get_global_rect(),
			"the candle": Rect2(wick.x - view.y * 0.06, wick.y - 20.0, view.y * 0.12, view.y * 0.2), "the deck": Rect2(deck, Vector2(80, 50)),
			"the energy": page.find_child("Energy", true, false).get_global_rect()}
		for what: String in in_the_way:
			check(not said.intersects(in_the_way[what]), "%s: what was said, at %s, is on %s at %s" % [size, said, what, in_the_way[what]])
		check(said.position.y > 0.0 and said.end.x <= view.x and page._chips.size() == 10, "%s: all ten, on the screen: %s" % [size, said])
		page.queue_free()
		await process_frame
	settings.set_value("locale", tongue)
	done()


## A phone has no window to size, and the settings do not offer to.
func _test_a_phone_is_not_asked_about_its_window() -> void:
	var settings: Node = root.get_node("Settings")
	var i18n: Node = root.get_node("I18n")
	for size in [PHONE, Vector2i(1280, 720)]:
		root.size = size
		shape.fit(Vector2(size))
		var page: Control = load("res://scenes/SettingsMenu.tscn").instantiate()
		root.add_child(page)
		await process_frame
		var v := VBoxContainer.new()
		page.add_child(v)
		page._pane_video(v)
		var said: Array = v.find_children("*", "Label", true, false).map(func(l): return l.text)
		for what in ["Window mode", "Window size", "V-Sync"]:
			check(said.has(i18n.t(what)) == (size != PHONE), "%s: %s is %s" % [size, what, "offered" if said.has(i18n.t(what)) else "missing"])
		check(said.has(i18n.t("Interface scale")), "%s: and the rest is still there" % size)
		page.queue_free()
		await process_frame
	done()


## Nobody at the door, past or behind a lock, has a name too small or too short to read.
func _test_names_are_read_on_a_phone() -> void:
	var settings: Node = root.get_node("Settings")
	var tongue: Variant = settings.get_value("locale")
	settings.set_value("locale", "fr")
	var page: Control = load("res://scenes/SignSelect.tscn").instantiate()
	root.add_child(page)
	for k in 3:
		await process_frame
	var least := 99
	for tile: Control in page._tiles:
		for l: Label in tile.find_children("*", "Label", true, false):
			least = mini(least, l.get_theme_font_size("font_size"))
	check(least >= 11, "a name in the tray is set at %d" % least)
	page.free()
	for who: Dictionary in root.get_node("Content").sitters:
		run.state = run.fresh("names")
		run.pick_reader(0)
		run.take_pick(0)
		run.state["step"] = 1
		run.state["log"] = [{"kind": "sitter", "name": who["name"], "outcome": "mended"}]
		page = load("res://scenes/Map.tscn").instantiate()
		root.add_child(page)
		for k in 3:
			await process_frame
		var name_: String = root.get_node("I18n").content("sitter/" + root.get_node("Art").slug(who["name"]), "name", who["name"])
		for l: Label in page.find_children("*", "Label", true, false):
			if l.text == name_ and l.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
				var wide: float = l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
				check(wide <= l.size.x, "%s is %d wide in %d" % [l.text, wide, l.size.x])
		page.free()
	settings.set_value("locale", tongue)
	done()


## The whole deck is on the table when one of them is to burn, however many there are.
func _test_what_may_burn_is_all_in_sight() -> void:
	var content: Node = root.get_node("Content")
	var all: Array = []
	for kind in content.registries:
		if str(kind).begins_with("cards"):
			all.append_array(Array(content.registries[kind]))
	for size in [PHONE, Vector2i(1280, 720)]:
		root.size = size
		shape.fit(Vector2(size))
		for n in [10, 13, 20, 30, -30]:
			_sit_down()
			run.state["deck"] = all.slice(0, absi(n)).map(func(c): return c.duplicate(true))
			for k in absi(n):
				run.state["deck"][k]["uid"] = "deck%d" % k
			# From an event too, which says what it is over them.
			var from: Dictionary = run.build_shop() if n > 0 else run.build_event(content.events[content.events.find_custom(func(e): return e["opts"][0].get("reward", {}).has("burn"))])
			run.state["pick"] = run.build_burn(from, 0, 0)
			var page: Control = load("res://scenes/PickScreen.tscn").instantiate()
			root.add_child(page)
			for k in 6:
				await process_frame
			var fan: Control = page.find_child("Deck", true, false)
			var about: Rect2 = page.find_child("About", true, false).get_global_rect()
			var low := 0.0
			for face: Control in fan.get_children():
				low = maxf(low, face.get_global_rect().end.y)
			check(fan.get_child_count() == absi(n) and low <= about.position.y, "%s: %d cards come down to %d, and the plate is at %d" % [size, fan.get_child_count(), low, about.position.y])
			page.free()
	done()


## WHAT A DIFFICULT ONE LEAVES is on the plate exactly when they leave it: every level is
## asked, and then they are sent home and what they left is counted.
func _test_the_bargain_is_said_at_the_door() -> void:
	var content: Node = root.get_node("Content")
	var said := {}
	for level: Array in content.difficulty.map(func(d): return [int(d["n"]), false]) + [[0, true]]:
		for hard in [true, false]:
			run.state = run.fresh("bargain", level[0])
			run.pick_reader(0)
			run.take_pick(0)
			if level[1]:
				run.state["marks"] = content.relics.duplicate()
			var s: Dictionary = content.sitters[0].duplicate(true)
			run.state["options"] = [{"kind": "elite" if hard else "sitter", "sitter": run.elite_of(s, hard), "quirk": content.signs[0]}]
			var map: Control = load("res://scenes/Map.tscn").instantiate()
			root.add_child(map)
			await process_frame
			var line: Control = map.find_child("Leaves", true, false)
			var told := line != null and line.is_visible_in_tree()
			map.queue_free()
			await process_frame
			var worn: int = run.state["marks"].size()
			run.choose(0)
			run.win(run.state["f"])
			var left: bool = run.state["marks"].size() > worn
			check(told == left, "level %d%s, %s: the plate says %s and they leave %s" % [level[0], ", every mark worn" if level[1] else "", "a difficult one" if hard else "a plain one", "a mark" if told else "nothing", "one" if left else "nothing"])
			said[told] = true
	check(said.size() == 2, "it was the same every time: this measures nothing")
	done()


## Every hour of the page that is drawn and not written answers a finger with its words,
## the second time as the first, and nobody is let in by it.
func _test_the_hours_answer_a_finger() -> void:
	run.state = run.fresh("hours")
	run.pick_reader(0)
	run.take_pick(0)
	run.state["step"] = 2
	run.state["log"] = [{"kind": "break", "shop": true, "name": "THE APOTHECARY", "title": ""},
		{"kind": "sitter", "name": "Ambroise Marchand", "outcome": "mended"}]
	var tips: Node = root.get_node("Tips")
	var map: Control = load("res://scenes/Map.tscn").instantiate()
	root.add_child(map)
	for k in 3:
		await process_frame
	var hours: Array = run.state["plan"].map(func(slot): return map.find_children("*", "Label", true, false).filter(func(l): return l.text == str(slot["at"]))[0].get_parent())
	check(hours.size() == 8, "eight hours, found %d" % hours.size())
	for i in hours.size():
		var row: Control = hours[i]
		if i > 0:
			check(row.get_global_rect().position.y - hours[i - 1].get_global_rect().end.y < 1.0, "a finger between two hours touches neither")
		check((row.tooltip_text != "") == (i != 1), "%s says '%s': the drawn ones have words, and a name written out needs none" % [run.state["plan"][i]["at"], row.tooltip_text])
		if row.tooltip_text == "":
			continue
		for time in 2:
			await _tap(row.get_global_rect().get_center())
			for k in 3:
				await process_frame
			var tip: Control = tips.showing()
			var words: Array = tip.find_children("*", "Label", true, false).map(func(l): return l.text) if tip != null else []
			check(words == [row.tooltip_text], "%s, tap %d: says %s, not '%s'" % [run.state["plan"][i]["at"], time + 1, words, row.tooltip_text])
	check(run.state["screen"] == "map" and is_instance_valid(map), "and the page is still there")
	tips._clear()
	shape.by_touch = false
	map.queue_free()
	await process_frame
	done()


## Back from the settings, they have already gone home: no music, no burst. The next one has.
func _test_the_goodbye_is_played_once() -> void:
	var audio: Node = root.get_node("Audio")
	var feel: Node = root.get_node("Feel")
	_sit_down()
	for visit in 2:
		if visit == 1:
			run.state["step"] = int(run.state["step"]) + 1
		run.state["res"] = {}
		run.win(run.state["f"])
		for time in 2:
			audio.played.erase("sitter_win")
			feel._when.erase("sitter_win")
			var page: Control = load("res://scenes/ResultScreen.tscn").instantiate()
			root.add_child(page)
			await create_timer(0.2).timeout
			check(audio.played.has("sitter_win") == (time == 0), "visit %d, opened %d times: %s" % [visit + 1, time + 1, "heard" if audio.played.has("sitter_win") else "silent"])
			check(feel._when.has("sitter_win") == (time == 0), "visit %d, opened %d times: %s" % [visit + 1, time + 1, "played" if feel._when.has("sitter_win") else "still"])
			page.queue_free()
			await process_frame
	done()


## A window pulled shorter with somebody already told: the button stays on the screen, and
## what made way for it is back when there is room again.
func _test_room_is_made_again_in_another_window() -> void:
	var content: Node = root.get_node("Content")
	var settings: Node = root.get_node("Settings")
	var tongue: Variant = settings.get_value("locale")
	settings.set_value("locale", "fr")
	shape.fit(Vector2(1280, 960))
	root.size = Vector2i(1280, 960)
	run.state = run.fresh("window")
	run.pick_reader(0)
	run.take_pick(0)
	run.state["options"] = range(3).map(func(i): return {"kind": "elite", "sitter": run.elite_of(content.sitters[i].duplicate(true), true), "quirk": content.signs[i]})
	var map: Control = load("res://scenes/Map.tscn").instantiate()
	root.add_child(map)
	# As far down as the door is on a page with more on it.
	map.find_child("People", true, false).get_parent().add_theme_constant_override("separation", 110)
	var seen := []
	for tall in [960, 720, 960]:
		root.size = Vector2i(1280, tall)
		for k in 8:
			await process_frame
		var brings: Control = map.find_child("Brings", true, false)
		var face: Control = map.find_child("Face", true, false)
		var foot: float = map.find_child("Go", true, false).get_global_rect().end.y
		check(foot <= root.get_visible_rect().size.y, "%d tall: the button ends at %.0f of %.0f" % [tall, foot, root.get_visible_rect().size.y])
		seen.append([brings.visible, face.custom_minimum_size])
	check(seen[0][0] and not seen[1][0], "the quotation should be what makes way: %s" % [seen])
	check(seen[2] == seen[0], "and be back with the height: %s" % [seen])
	map.queue_free()
	await process_frame
	settings.set_value("locale", tongue)
	done()


## The plate under the offers says something of every card, said before or not: one with no
## rule of its own, met again, was an empty plate with a button on it.
func _test_no_card_on_offer_is_dumb() -> void:
	var content: Node = root.get_node("Content")
	var kit: GDScript = load("res://scenes/UIKit.gd")
	var settings: Node = root.get_node("Settings")
	settings._values["tell_everything"] = true
	var cards: Array = (content.cards_basics + content.cards_chroma + content.cards_minor + content.cards_arcana).filter(func(c): return str(c.get("fl", "")) != "")
	var plain := 0
	for at in range(0, cards.size(), 3):
		run.state = run.fresh("dumb")
		run.pick_reader(0)
		run.state["screen"] = "pick"
		run.state["pick"] = {"kind": "reward", "title": "", "opts": cards.slice(at, at + 3).map(func(c): return {"kind": "", "card": c})}
		var page: Control = load("res://scenes/PickScreen.tscn").instantiate()
		root.add_child(page)
		await process_frame
		for i in run.state["pick"]["opts"].size():
			var c: Dictionary = cards[at + i]
			plain += int(kit.card_text(c) == "")
			check(page._told.get_child(i).get_children().any(func(l): return l is Label and l.text.strip_edges() != ""), "%s has nothing said of it" % c["n"])
		page.queue_free()
		await process_frame
	check(plain > 0, "no card without a rule: this measures nothing")
	settings._values.erase("tell_everything")
	done()
