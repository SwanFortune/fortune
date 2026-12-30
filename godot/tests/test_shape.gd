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
