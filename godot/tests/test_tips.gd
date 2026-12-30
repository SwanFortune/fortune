## The tooltips (autoload/Tips.gd), and the one name every card has for its kind.
##   godot --headless --path godot -s tests/test_tips.gd
extends "res://tests/harness.gd"

var tips: Node
var content: Node
var kit: GDScript


func setup() -> void:
	tips = root.get_node("Tips")
	content = root.get_node("Content")
	kit = load("res://scenes/UIKit.gd")
	root.size = Vector2i(1280, 720)
	# Shown by hand here, not by a pointer nobody is holding.
	tips.set_process(false)


func _cards() -> Array:
	return content.cards_basics + content.cards_chroma + content.cards_minor + content.cards_arcana


## The engine's own would open over ours, a second after it.
func _test_the_engines_tooltip_is_off() -> void:
	check(float(ProjectSettings.get_setting("gui/timers/tooltip_delay_sec")) > 3600.0,
		"gui/timers/tooltip_delay_sec has to keep Godot's own tooltip from ever showing")
	done()


## EVERY CARD'S TIP, IN EVERY CORNER: inside the window, wrapped to its measure,
## and not over the card it is about.
func _test_a_tip_is_a_page_beside_its_card() -> void:
	var cards: Array = _cards()
	check(cards.size() > 50, "should have the cards to look at, has %d" % cards.size())
	var corners := [Vector2(4, 4), Vector2(1150, 4), Vector2(4, 520), Vector2(1150, 520), Vector2(560, 470)]
	for i in cards.size():
		var face: Control = kit.card_face(cards[i], func(): pass)
		root.add_child(face)
		face.position = corners[i % corners.size()]
		await process_frame
		await tips.show_for(face)
		var tip: Control = tips.showing()
		var name := str(cards[i].get("n", ""))
		check(tip != null, "%s should have a tip" % name)
		if tip != null:
			var r := Rect2(tip.position, tip.size)
			check(Rect2(0, 0, 1280, 720).encloses(r), "%s: the tip runs off the window at %s" % [name, r])
			check(r.size.x <= tips.MEASURE * kit.text_scale + 40.0, "%s: the tip is %d wide" % [name, r.size.x])
			check(not r.intersects(Rect2(face.position, face.size)), "%s: the tip is over its own card (%s on %s)" % [name, r, Rect2(face.position, face.size)])
		tips._clear()
		face.queue_free()
	await process_frame
	done()


## A keyword and what it means are set as two things, and nothing is lost in it.
func _test_a_term_heads_its_meaning() -> void:
	var c := Control.new()
	c.tooltip_text = "ENERGY — what a reading can pay for.\n\nPlain words."
	c.size = Vector2(100, 20)
	root.add_child(c)
	await tips.show_for(c)
	var said: Array = tips.showing().find_children("*", "Label", true, false).map(func(l): return l.text)
	said += tips.showing().find_children("*", "RichTextLabel", true, false).map(func(l): return l.get_parsed_text())
	check(said == ["Plain words.", "ENERGY  What a reading can pay for."], "set as %s" % [said])
	tips._clear()
	c.queue_free()
	await process_frame
	done()


## A keyboard has no pointer: with a key pressed last, the tip is the focused
## control's; with the mouse moved last, it is not.
func _test_the_keyboard_gets_tips_too() -> void:
	var b := Button.new()
	b.tooltip_text = "Something."
	b.position = Vector2(500, 300)
	root.add_child(b)
	b.grab_focus()
	tips._by_keys = false
	tips._process(10.0)
	check(tips.showing() == null, "focus alone, with the mouse in use, should raise nothing")
	var key := InputEventKey.new()
	key.keycode = KEY_RIGHT
	key.pressed = true
	tips._input(key)
	tips._process(0.0)
	tips._process(10.0)
	check(tips.showing() != null, "a focused control's tip should show once the keys are in use")
	for i in 3:
		await process_frame
	b.queue_free()
	await process_frame
	tips._process(0.0)
	check(tips.showing() == null, "and go when the control does")
	tips._by_keys = false
	done()


## ONE COLOUR AND ONE DRAWING FOR WHAT A CARD IS, and not a word: the face says it by
## its paper and its icon, a neutral card by having neither. What a card does once is
## the edge burning, and what it goes through, a needle: words for those are gone too.
func _test_every_card_says_what_kind_it_is() -> void:
	var seen := {}
	for c in _cards():
		var kind: String = kit.card_kind(c)
		seen[kind] = true
		var face: Control = kit.card_face(c, func(): pass)
		var said: Array = face.find_children("*", "Label", true, false).map(func(l): return l.text)
		for word in [kit.kind_name(kind), root.get_node("I18n").t("ONCE"), root.get_node("I18n").t("PIERCE")]:
			check(not said.has(word), "%s has the word %s on its face" % [c.get("n", ""), word])
		var drawn: Array = face.find_children("*", "TextureRect", true, false).filter(func(t): return t.has_meta("kind")).map(func(t): return t.get_meta("kind"))
		check(drawn == ([] if kind == "neutral" else [kind]), "%s is '%s' and is drawn as %s" % [c.get("n", ""), kind, drawn])
		var sheet: Control = face.find_child("Sheet", true, false)
		check(sheet != null and (sheet.material != null) == bool(c.get("exhaust", false)), "%s: the edge burns on a card that is gone once said, and only there" % c.get("n", ""))
		var icon: Control = kit.kind_icon(kind, 16, Color.WHITE)
		check(icon != null, "'%s' has no icon" % kind)
		if icon != null:
			icon.free()
		face.free()
	for want in ["fire", "earth", "air", "water", "neutral", "shifting"]:
		check(seen.has(want), "no card in the game is '%s'" % want)
	var colours := {}
	for kind in ["fire", "earth", "air", "water", "neutral", "shifting", "every"]:
		colours[kit.kind_color(kind).to_html()] = kind
	check(colours.size() == 7, "two kinds share a colour: %s" % [colours])
	done()


## THE ELEMENT ON SHOW IS THE ONE THAT PAYS. Rules.simulate() gives +2 to the
## element of the sitter's SIGN; the sitter has one of their own that no rule
## reads, and it stood beside their name on both screens as the one to play to.
func _test_the_element_on_show_is_the_signs() -> void:
	var run: Node = root.get_node("Run")
	var mine := ""
	run.state = run.fresh("tips")
	run.pick_reader(0)
	run.take_pick(0)
	for o in run.state["options"]:
		if o.has("sitter"):
			o["sitter"]["el"] = "water"
			o["quirk"] = content.get_sign("aquarius")
			mine = str(o["quirk"]["el"])
	check(mine == "air", "this wants a sitter of one element and a sign of another")
	var map: Node = load("res://scenes/Map.tscn").instantiate()
	root.add_child(map)
	await process_frame
	_says_only(map, "the map")
	map.queue_free()
	run.choose(run.state["options"].find_custom(func(o): return o.has("sitter")))
	check(run.state["f"]["el"] == mine, "the fight should be of the sign's element, is %s" % run.state["f"]["el"])
	var reading: Node = load("res://scenes/Reading.tscn").instantiate()
	root.add_child(reading)
	await process_frame
	_says_only(reading.find_child("Plate", true, false), "the reading")
	reading.queue_free()
	await process_frame
	done()


func _says_only(where: Node, name: String) -> void:
	var said: String = " | ".join(where.find_children("*", "Label", true, false).map(func(l): return l.text))
	var drawn: Array = where.find_children("*", "TextureRect", true, false).filter(func(t): return t.has_meta("kind")).map(func(t): return t.get_meta("kind"))
	check(drawn.has("air"), "%s should show the sign's element, shows %s" % [name, drawn])
	check(not drawn.has("water"), "%s shows the sitter's own element, which no rule reads" % name)
	check(not said.contains(kit.el_tag("water")), "%s names the sitter's own element, which no rule reads: %s" % [name, said])


## THE PLATE ABOUT THE PERSON SHOWS ALL OF ITSELF at 720p: before a card is laid,
## when a sign that takes one says which, and with everything laid that can be,
## when the pills under the sentence take a second row off it. It scrolled, and
## the line below the fold was the one about the card that was taken.
func _test_the_plate_does_not_scroll() -> void:
	var settings: Node = root.get_node("Settings")
	var before := {"locale": settings.get_value("locale"), "animation_scale": settings.get_value("animation_scale")}
	settings.set_value("animation_scale", 0.0)
	root.size = Vector2i(1280, 720)
	var run: Node = root.get_node("Run")
	var content: Node = root.get_node("Content")
	run.state = run.fresh()
	run.pick_reader(0)
	var took := 0
	for locale in ["en", "fr"]:
		settings.set_value("locale", locale)
		for i in content.signs.size():
			run.start_fight({"sitter": content.sitters[i % content.sitters.size()], "quirk": content.signs[i], "kind": "normal"})
			for laid in [false, true]:
				while laid and _lay_one(run):
					pass
				var f: Dictionary = run.state["f"]
				took += int(f.get("taken", null) != null)
				var reading: Node = load("res://scenes/Reading.tscn").instantiate()
				root.add_child(reading)
				for k in 3:
					await process_frame
				var column: Control = reading.find_child("Plate", true, false).get_child(0)
				var hidden: float = column.get_child(0).get_combined_minimum_size().y - column.size.y
				check(hidden < 1.0, "%s, %s, %d cards laid: %d px of the plate are under the fold" % [locale, content.signs[i]["k"], f["cross"].size(), hidden])
				reading.queue_free()
				await process_frame
	check(took > 0, "one of the signs should have taken a card")
	for k in before:
		settings.set_value(k, before[k])
	done()


## Lays the first card there is energy for. False when there is none.
func _lay_one(run: Node) -> bool:
	for c in run.state["f"]["hand"]:
		if int(c.get("cost", 0)) <= int(run.state["f"]["energy"]):
			var before: int = run.state["f"]["cross"].size()
			run.lay_card(c["uid"])
			return run.state["f"]["cross"].size() > before
	return false


## ONE THING SAYS IT. The rule of the selected card is on the strip over the hand; a
## tip under the pointer said it a second time, over the cards.
func _test_a_card_in_the_hand_has_no_second_tip() -> void:
	var run: Node = root.get_node("Run")
	run.state = run.fresh("tips")
	run.pick_reader(0)
	run.take_pick(0)
	run.choose(run.state["options"].find_custom(func(o): return o.has("sitter")))
	var screen: Node = load("res://scenes/Reading.tscn").instantiate()
	root.add_child(screen)
	for i in 4:
		await process_frame
	var hand: Array = screen.find_children("*", "Control", true, false).filter(func(c): return c.has_meta("look_first"))
	check(hand.size() >= 5, "should have a hand to look at, has %d" % hand.size())
	for face: Control in hand:
		check(tips.speaker(face) == null, "%s raises a tip as well as the strip" % face.get_meta("line", "?"))
	screen.queue_free()
	await process_frame
	done()
