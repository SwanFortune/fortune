## Headless scene smoke test. Instantiates every UI scene against a range of
## Run.state shapes (one per "screen" value, plus each pick kind) and lets
## each run one process frame, to catch _ready()-time construction errors
## (wrong node types, bad theme overrides, null derefs) that a pure state-
## machine test (test_run.gd) can't see since it never builds any UI.
##
## Run with:
##   godot --headless --path godot -s tests/test_scenes.gd
## This prints a marker before/after each scene and relies on Godot's own
## SCRIPT ERROR / ERROR output surfacing between markers — grep the output
## for "ERROR" rather than trusting exit code alone.
extends "res://tests/harness.gd"

var content: Node
var run: Node

## Every setting this file could have changed, taken before the first test and
## checked back in teardown(). Several tests here change text_scale and
## high_contrast on purpose — they have to, since the only way to check a look
## setting reaches the interface is to build a screen under it — and Settings
## writes straight to disk. That is not hypothetical: a text_scale of 1.3 was
## left behind once and quietly rendered every screenshot at the wrong size
## until somebody noticed the words looked big.
var _settings_before: Dictionary = {}


func setup() -> void:
	content = root.get_node("Content")
	run = root.get_node("Run")
	content.reload()
	_settings_before = _settings_snapshot()


func teardown() -> void:
	_check_settings_put_back(_settings_before)


## EVERY SCREEN A RUN CAN BE ON, built against the state that reaches it.
##
## Declared first because it runs first, which is the harness's whole rule: the
## order these are written in is the order they run in.
func _test_every_screen_in_a_run_builds() -> void:
	await _visit("sign", func(): run.state = run.fresh())

	await _visit("pick (gift)", func():
		run.state = run.fresh()
		run.pick_reader(0)
	)

	await _visit("map", func():
		run.state = run.fresh()
		run.pick_reader(0)
		run.take_pick(0)
	)

	await _visit("read", func():
		run.state = run.fresh()
		run.pick_reader(0)
		run.take_pick(0)
		var sitter_opt = null
		for o in run.state["options"]:
			if o["kind"] in ["sitter", "elite"]:
				sitter_opt = o
				break
		run.choose(run.state["options"].find(sitter_opt))
		var f: Dictionary = run.state["f"]
		if not f["hand"].is_empty():
			run.lay_card(f["hand"][0]["uid"])
	)

	await _visit("result (win, forced)", func():
		var f: Dictionary = run.state["f"]
		f["hp"] = f["max"]
		run.win(f)
	)

	await _visit("pick (reward)", func():
		run.after_res()
	)

	await _visit("pick (shop)", func():
		run.state["pick"] = run.build_shop()
		run.state["screen"] = "pick"
	)

	await _visit("pick (event)", func():
		run.state["pick"] = run.build_event(content.events[0])
		run.state["screen"] = "pick"
	)

	await _visit("result (lose, forced)", func():
		run.state = run.fresh()
		run.pick_reader(0)
		run.take_pick(0)
		var sitter_opt = null
		for o in run.state["options"]:
			if o["kind"] in ["sitter", "elite"]:
				sitter_opt = o
				break
		run.choose(run.state["options"].find(sitter_opt))
		var f: Dictionary = run.state["f"]
		f["turn"] = f["turns"]
		f["hp"] = 0
		run.lose(f, "left")
	)

	await _visit("over", func():
		run.after_res()
	)

	done()


func _settings_snapshot() -> Dictionary:
	var settings: Node = root.get_node("Settings")
	var out := {}
	for key in settings.DEFS:
		out[key] = settings.get_value(key)
	return out


func _check_settings_put_back(before: Dictionary) -> void:
	var settings: Node = root.get_node("Settings")
	var moved: Array = []
	for key in before:
		if settings.get_value(key) != before[key]:
			moved.append("%s %s -> %s" % [key, before[key], settings.get_value(key)])
	if moved.is_empty():
		print("--- the player's settings are as they were found ---")
		return
	check(false, "this test left the player's settings changed on disk: %s" % ", ".join(moved))


## The menus are not reachable from Run.state's "screen" field — they are
## screens, not run states — so the sweep above never built them and their
## _ready() went unchecked. That matters most for the main menu, which now has
## real branching in it (a resumable save, no save, an unreadable one) and for
## the mods screen, which reads pack metadata that only exists after a load.
## THE MENUS, which are not reachable from Run.state's "screen" field — they are
## screens, not run states — so the sweep above never built them and their
## _ready() went unchecked. That matters most for the main menu, which has real
## branching in it (a resumable save, no save, an unreadable one) and for the
## mods screen, which reads pack metadata that only exists after a load.
func _test_the_menus_and_the_saved_game_build() -> void:
	var save: Node = root.get_node("Save")

	save.clear()
	await _visit_scene("main menu (no save)", "res://scenes/MainMenu.tscn")

	# With a save present the menu grows a CONTINUE entry and a line describing
	# the run, which reaches into Content for the reader's name.
	run.state = run.fresh()
	run.pick_reader(0)
	run.take_pick(0)
	save._write()
	await _visit_scene("main menu (resumable save)", "res://scenes/MainMenu.tscn")

	# An unreadable save takes the third branch: the menu says so rather than
	# silently offering nothing.
	var f := FileAccess.open(save.PATH, FileAccess.WRITE)
	f.store_string("not a variant")
	f.close()
	print("--- the next ERROR line is expected: a deliberately corrupt save ---")
	await _visit_scene("main menu (unreadable save)", "res://scenes/MainMenu.tscn")
	save.clear()

	await _visit_scene("mods", "res://scenes/ModsScreen.tscn")
	await _visit_scene("minitel", "res://scenes/MinitelScreen.tscn")
	done()


## The Minitel screen's own wiring. test_minitel.gd drives the autoload
## directly and so would pass with an ENVOI button connected to nothing —
## which is precisely the shape of bug a screen this thin can have. Presses
## the real button and checks the code came out the other end.
func _test_minitel_screen_dials() -> void:
	var profile: Node = root.get_node("Profile")
	var minitel: Node = root.get_node("Minitel")
	var before: Array = minitel.entered()

	var instance: Node = load("res://scenes/MinitelScreen.tscn").instantiate()
	root.add_child(instance)
	await process_frame
	await process_frame

	# TYPING STARTS AT THE CODE, with the number before it already dialled: a player who
	# lands there and types four letters must not be refused over the field beside it.
	check(instance.get_viewport().gui_get_focus_owner() == instance._code_field and instance._prefix_field.text == minitel.PREFIX,
		"the minitel should open on the code with 3615 dialled")
	instance._prefix_field.grab_focus()
	# And Enter on the prefix carries on to the code rather than doing nothing.
	instance._prefix_field.text_submitted.emit("3615")
	await process_frame
	if instance.get_viewport().gui_get_focus_owner() != instance._code_field:
		check(false, "Enter on the 3615 field does not move to the code — the gesture stalls half way")

	instance._prefix_field.text = "3615"
	instance._code_field.text = "oeil"
	# I18n by get_node(), not by its global name: this script is compiled by
	# `godot -s` BEFORE the autoloads are registered, so the bare identifier
	# does not resolve here. Same trap as autoload/Nav.gd's header describes.
	var envoi := _find_button(instance, root.get_node("I18n").t("ENVOI"))
	if envoi == null:
		check(false, "the minitel screen has no ENVOI button")
	else:
		envoi.pressed.emit()
		await process_frame
		if not minitel.entered().has("OEIL"):
			check(false, "pressing ENVOI did not dial — the screen is not wired to Minitel.submit()")
		else:
			print("--- minitel screen dials (%s) ---" % [minitel.entered()])

	instance.queue_free()
	await process_frame
	profile.set_stat("codes_entered", before)
	done()


## The two pages of prose. Built here; what is ON them is checked further down.
func _test_the_reference_screens_build() -> void:
	await _visit_scene("how to play", "res://scenes/HowToPlay.tscn")
	await _visit_scene("credits", "res://scenes/Credits.tscn")
	await _visit_scene("studio", "res://scenes/Studio.tscn")
	done()


## The rules screen explains the element wheel, and a rules screen that
## explains the game wrongly is worse than none: a player follows it, loses,
## and concludes the game cheats. It is built from Content.ring rather than
## from a sentence, and this checks that Content.ring is genuinely what
## Rules.link_of() walks — the two could only be told apart by asking the
## engine, which is what this does.
func _test_the_rules_screen_matches_the_engine() -> void:
	var rules: Node = root.get_node("Rules")
	var ring: Array = content.ring
	if ring.size() < 2:
		check(false, "the element ring is too short to check")
		done()
		return

	var ctx := {}
	var fight := {}
	var wrong := 0
	for i in ring.size():
		var from := str(ring[i])
		var to := str(ring[(i + 1) % ring.size()])
		# Following the ring forward is a TURN — the exact claim the screen
		# makes in its own words.
		if rules.link_of(ctx, fight, from, {"el": to}) != "turn":
			check(false, "the rules screen says %s -> %s is a turn; the engine says '%s'"
				% [from, to, rules.link_of(ctx, fight, from, {"el": to})])
			wrong += 1
		if rules.link_of(ctx, fight, from, {"el": from}) != "same":
			check(false, "the rules screen says repeating %s is 'same'; the engine disagrees" % from)
			wrong += 1
	if wrong == 0:
		print("--- the rules screen's wheel matches the engine (%d elements) ---" % ring.size())
	done()


## A run that cannot be written to disk has to SAY SO, on screen, where the
## player is.
##
## This was the quietest failure left in the project. A full disk or a
## read-only save directory made every write fail; Save set last_error and
## pushed a console warning, and the player — mid-run, nowhere near a console —
## was told nothing. They played three nights, closed the game, and the run was
## gone: no CONTINUE on the menu, and no explanation ever, since last_error
## does not survive a relaunch.
##
## Checked by rendering the real screen and reading the labels, not by testing
## the flag. The flag was already being set correctly; what was missing was
## anyone showing it.
func _test_a_failing_save_is_visible_to_the_player() -> void:
	var save: Node = root.get_node("Save")
	save.clear()
	# A DIRECTORY where the save file belongs: every FileAccess.open(WRITE)
	# fails, which is what a full or read-only disk looks like from here.
	DirAccess.make_dir_recursive_absolute(save.PATH)

	run.state = run.fresh()
	run.pick_reader(0)
	run.take_pick(0)
	print("--- the next WARNING is expected: a deliberately unwritable save ---")
	save._write()
	if not save.write_failed:
		check(false, "precondition — the write was supposed to fail and did not")
		DirAccess.remove_absolute(save.PATH)
		done()
		return

	var instance: Node = load("res://scenes/Map.tscn").instantiate()
	root.add_child(instance)
	await process_frame
	await process_frame
	var warned := _text_of(instance).contains("NOT BEING SAVED")
	if not warned:
		check(false, "the run cannot be saved and no screen says so — the player loses it silently")
	else:
		print("--- an unwritable save is on screen ---")
	instance.queue_free()
	await process_frame

	# And it goes away once writing works again, rather than sticking around
	# and training the player to ignore it.
	DirAccess.remove_absolute(save.PATH)
	save._write()
	if save.write_failed:
		check(false, "the warning did not clear after a successful write")
	else:
		instance = load("res://scenes/Map.tscn").instantiate()
		root.add_child(instance)
		await process_frame
		if _text_of(instance).contains("NOT BEING SAVED"):
			check(false, "the warning is still on screen after a successful write")
		instance.queue_free()
		await process_frame
	save.clear()

	# The same news at the menu, where the OTHER two stores live. If user:// is
	# unwritable then settings and unlocks are not persisting either, and a
	# player would otherwise just notice their options resetting every launch
	# with no idea why.
	var settings: Node = root.get_node("Settings")
	var profile: Node = root.get_node("Profile")
	for path in [settings.PATH, profile.PATH]:
		DirAccess.remove_absolute(path)
		DirAccess.make_dir_recursive_absolute(path)
	print("--- the next two WARNINGs are expected: deliberately unwritable config ---")
	settings.save_to_disk()
	profile.save_to_disk()
	if settings.last_error == "" or profile.last_error == "":
		check(false, "a failed config write was not recorded (settings '%s', profile '%s')"
			% [settings.last_error, profile.last_error])
	instance = load("res://scenes/MainMenu.tscn").instantiate()
	root.add_child(instance)
	await process_frame
	if not _text_of(instance).contains("NOTHING IS BEING SAVED"):
		check(false, "settings and unlocks are not persisting and the menu does not say so")
	else:
		print("--- an unwritable user:// is on screen at the menu ---")
	instance.queue_free()
	await process_frame
	for path in [settings.PATH, profile.PATH]:
		DirAccess.remove_absolute(path)
	settings.save_to_disk()
	profile.save_to_disk()
	done()


## The deck and marks panels are MODAL — drawn over an in-run screen that is
## still live underneath. Everything that makes a modal a modal was missing,
## and each failure was silent:
##   - focus stayed on the card behind the scrim, so a keyboard or gamepad
##     player who opened their deck and pressed Confirm played a card they
##     could not see. That is worse than a dead highlight;
##   - pressing D again opened a SECOND deck on top of the first;
##   - Escape closed nothing;
##   - the reading's own READ IT shortcut still fired underneath.
## Driven through RunHeader.handle_shortcut(), which is the same entry point
## the in-run screens call from their _unhandled_input.
func _test_the_overlays_are_modal() -> void:
	# load() at call time, NOT preload(). preload() resolves while this test
	# script is being compiled, which is before `godot -s` has registered the
	# autoloads — and RunHeader refers to Run, UIKit and I18n. Preloading it
	# here did not merely fail locally: it left RunHeader.gd compiled to
	# nothing for the whole process, so every in-run screen lost its header and
	# six unrelated cases in this file started failing. Fifth time this trap has
	# been hit in this port; see autoload/Content.gd's header.
	var RunHeaderScript := load("res://scenes/RunHeader.gd")
	run.state = run.fresh()
	run.pick_reader(0)
	run.take_pick(0)
	for i in run.state["options"].size():
		if run.state["options"][i]["kind"] in ["sitter", "elite"]:
			run.choose(i)
			break

	var instance: Node = load("res://scenes/Reading.tscn").instantiate()
	root.add_child(instance)
	await process_frame
	await process_frame
	var before: Control = instance.get_viewport().gui_get_focus_owner()
	if before == null:
		check(false, "precondition — the reading screen focused nothing to begin with")
		instance.queue_free()
		await process_frame
		done()
		return

	var deck := InputEventAction.new()
	deck.action = "parlour_deck"
	deck.pressed = true

	RunHeaderScript.handle_shortcut(deck, instance)
	await process_frame
	await process_frame
	var layer: Node = RunHeaderScript.open_overlay(instance)
	var inside: Control = instance.get_viewport().gui_get_focus_owner()
	if layer == null:
		check(false, "the deck shortcut opened no overlay")
	elif inside == null or not layer.is_ancestor_of(inside):
		check(false, "opening the deck left focus outside it (%s) — Confirm would act on the hidden screen" % inside)
	else:
		print("--- the deck overlay takes focus ---")

	# An in-run shortcut must not reach the screen behind a modal.
	var read := InputEventAction.new()
	read.action = "parlour_read"
	read.pressed = true
	if not RunHeaderScript.handle_shortcut(read, instance):
		check(false, "READ IT was not swallowed while an overlay was open")

	# And through the screen itself, which once asked R before asking the header.
	var turn: int = run.state["f"]["turn"]
	run.state["f"]["cross"] = [run.state["f"]["hand"][0]]
	instance._unhandled_input(read)
	check(not instance._revealing and run.state["f"]["turn"] == turn, "R read the hand out from behind the deck")
	run.state["f"]["cross"] = []

	# A second press closes rather than stacking, and puts focus back.
	RunHeaderScript.handle_shortcut(deck, instance)
	await process_frame
	await process_frame
	if RunHeaderScript.open_overlay(instance) != null:
		check(false, "pressing the deck shortcut twice stacked a second overlay")
	elif instance.get_viewport().gui_get_focus_owner() != before:
		check(false, "closing the deck did not put focus back where it came from")
	else:
		print("--- closing it restores focus ---")

	# And so does ui_cancel.
	RunHeaderScript.handle_shortcut(deck, instance)
	await process_frame
	var cancel := InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	RunHeaderScript.handle_shortcut(cancel, instance)
	await process_frame
	await process_frame
	if RunHeaderScript.open_overlay(instance) != null:
		check(false, "ui_cancel did not close the overlay")
	else:
		print("--- ui_cancel closes it ---")

	instance.queue_free()
	await process_frame
	done()


## Passthrough, so the call above reads as one line. (GDScript has no way to
## name an argument at the call site.)
func shown_or(text: String) -> String:
	return text


## One field: it has to be on the screen, and in French it has to be the French.
func _expect(missing: Array[String], english: Array[String], shown: String,
		i18n: Node, locale: String, id: String, field: String,
		source: String, where: String) -> void:
	if source.strip_edges() == "":
		return
	var want: String = i18n.content(id, field, source)
	if not shown.contains(want.substr(0, EVENT_HEAD)):
		missing.append("%s: %s (\"%s…\") is not on it" % [where, field, want.substr(0, EVENT_HEAD)])
	elif locale == "fr" and want != source and shown.contains(source.substr(0, EVENT_HEAD)):
		english.append("%s: %s still reads \"%s…\"" % [where, field, source.substr(0, EVENT_HEAD)])


func _pick_screen_text(e: Dictionary) -> String:
	var text := ""
	# The choice, and then what each answer led to.
	for answer in range(-1, e["opts"].size()):
		run.state = run.fresh("event-check")
		run.pick_reader(0)
		run.take_pick(0)
		run.state["pick"] = run.build_event(e)
		run.state["screen"] = "pick"
		if answer >= 0:
			run.take_pick(answer)
		var instance: Node = load("res://scenes/PickScreen.tscn").instantiate()
		root.add_child(instance)
		for i in 3:
			await process_frame
		text += " " + _text_of(instance)
		instance.queue_free()
		await process_frame
	return text


## The map, with this event forced into the night's options, so the row that
## previews it can be read. Rolling until the event turns up would take
## thousands of runs for the rarer ones.
func _map_row_text(e: Dictionary) -> String:
	run.state = run.fresh("event-map")
	run.pick_reader(0)
	run.take_pick(0)
	run.state["options"] = [{"kind": "break", "rest": e}]
	run.state["screen"] = "map"
	var instance: Node = load("res://scenes/Map.tscn").instantiate()
	root.add_child(instance)
	for i in 3:
		await process_frame
	var text := _text_of(instance)
	instance.queue_free()
	await process_frame
	return text


## THE MARKS ARE ON THE HANDS, and they have to stay there.
##
## The reading screen draws the reader's own hands holding the fan, with every
## mark won this run drawn onto them — a ring on a finger, ink on the back of
## the hand, a scar across the knuckles, a boon as a light above. That is the
## payoff for a screen the game calls YOUR HANDS, and every part of it fails
## quietly: a mark placed off the control, a mark of a kind nobody draws, a
## fifth ring on a four-fingered hand, or the whole layer drawn BEHIND the cards
## it is supposed to be holding. None of those raise anything.
##
## Checked as data (Table.mark_places) plus the built screen's node order,
## because a headless run has no pixels to count.
func _test_the_marks_are_on_the_hands() -> void:
	# load(), not preload() — see _test_the_overlays_are_modal().
	var TableScript := load("res://scenes/Table.gd")

	# Every kind the content actually ships has to be one this knows how to
	# draw. An unknown kind is skipped on purpose (a mod's business), so a NEW
	# BASE KIND would silently be invisible on the hands and nowhere else.
	var kinds := {}
	for m in content.marks:
		kinds[str(m.get("kind", ""))] = true
	for kind in kinds:
		if not TableScript.KINDS.has(kind):
			check(false, "marks.json has kind '%s' and the hands cannot draw it — it would be invisible" % kind)

	# A hand is four fingers; ask for more of everything than fits on one.
	var band := 120.0
	var palm := Vector2(200, band)
	var fingers: Array = []
	for i in 4:
		var root := palm + Vector2((float(i) - 1.5) * 16.0, -0.19 * band)
		fingers.append([root, root + Vector2(0, -0.5 * band), 6.0])

	var worn: Array = []
	for kind in TableScript.KINDS:
		for i in 6:
			worn.append({"kind": kind, "n": "%s %d" % [kind, i]})
	var places: Array = TableScript.mark_places(worn, palm, fingers, band, 1.0)
	if places.size() != worn.size():
		check(false, "%d marks went onto the hands and %d came back — %d are invisible"
			% [worn.size(), places.size(), worn.size() - places.size()])

	# Two marks of one kind must not land on the same spot: stacked exactly, the
	# player sees one ring and owns two.
	var seen := {}
	for p in places:
		var key := "%s@%d,%d" % [p["kind"], roundi(p["at"].x), roundi(p["at"].y)]
		if seen.has(key):
			check(false, "two %s marks are drawn at the same point — one hides the other" % p["kind"])
		seen[key] = true

	# And a kind nobody draws draws nothing, rather than a guess.
	var invented: Array = TableScript.mark_places(
		[{"kind": "SOMETHING_A_MOD_INVENTED"}], palm, fingers, band, 1.0)
	if not invented.is_empty():
		check(false, "an unknown mark kind was given a place on the hands")

	# The hands have to be drawn IN FRONT of the cards. Behind them they are a
	# picture of hands near a fan, which is the version this replaced — and the
	# only thing that decides it is sibling order, which nothing else would
	# catch if a later edit reordered the two.
	run.state = run.fresh()
	run.pick_reader(0)
	run.take_pick(0)
	for o in run.state["options"]:
		if o["kind"] in ["sitter", "elite"]:
			run.choose(run.state["options"].find(o))
			break
	run.state["marks"] = [content.marks[0]]
	var instance: Node = load("res://scenes/Reading.tscn").instantiate()
	root.add_child(instance)
	await process_frame
	await process_frame
	# The fan's own scroller: the plate about the person is another one.
	var fan := _first_of_class(instance, "HFlowContainer")
	var hands := instance.find_child("Hands", true, false)
	if fan == null or hands == null:
		check(false, "the reading screen has no fan of cards, or no hands to hold it")
	else:
		var scroll: Node = fan
		while scroll.get_parent() != hands.get_parent():
			scroll = scroll.get_parent()
		if hands.get_index() < scroll.get_index():
			check(false, "the hands are drawn behind the cards, so nothing looks held")
		else:
			print("--- the marks are on the hands, and the hands are in front of the cards ---")
	instance.queue_free()
	await process_frame
	done()


## A MARK YOU WON IS A MARK YOU CAN SEE — measured on the built screen, in the
## window a player has. _test_the_marks_are_on_the_hands() checked that every
## mark had a place, and every one did: on the back of a hand that the reading
## laid out seventy pixels below the bottom of the window. Only the rings on
## the fingers were ever on screen. So this wears everything the base game
## hands out, all at once, on a 1280x720 reading, and asks where each one
## landed — through Table.worn(), the placement the drawing itself uses.
##
## And every mark's `on` is a place the hands know, and agrees with its name: a
## mark called "…On The Thumb" that the data put on the back of the hand is a
## player looking at their thumb for something that is not there.
func _test_every_mark_worn_is_on_the_screen() -> void:
	var TableScript := load("res://scenes/Table.gd")
	var worn_all: Array = content.marks + content.relics
	const NAMED := {"Thumb": "thumb", "Wrist": "wrist", "Knuckle": "knuckles", "Nails": "nails"}
	for m in worn_all:
		var on := str(m.get("on", ""))
		if on != "" and not TableScript.PLACES.has(on):
			check(false, "'%s' is worn on '%s', which is not a place on the hands (%s)" % [m["n"], on, TableScript.PLACES.keys()])
		for word in NAMED:
			if str(m["n"]).contains(word) and on != NAMED[word]:
				check(false, "'%s' says it is on the %s and is worn on '%s'" % [m["n"], NAMED[word], on])

	var restore_size: Vector2i = root.size
	# The design size, and a taller window: a taller window buys canvas height.
	for window in [Vector2i(1280, 720), Vector2i(1280, 960)]:
		root.size = window
		run.state = run.fresh("worn")
		run.pick_reader(0)
		run.take_pick(0)
		for o in run.state["options"]:
			if o["kind"] in ["sitter", "elite"]:
				run.choose(run.state["options"].find(o))
				break
		run.state["marks"] = worn_all
		var instance: Node = load("res://scenes/Reading.tscn").instantiate()
		root.add_child(instance)
		for i in 4:
			await process_frame
		var hands: Control = instance.find_child("Hands", true, false)
		if hands == null:
			check(false, "the reading has no hands to wear anything on")
		else:
			var places: Array = TableScript.worn(hands.size, worn_all, hands.span, hands.reach)
			check(places.size() == worn_all.size(), "%d marks worn, %d placed on the hands" % [worn_all.size(), places.size()])
			var screen := Rect2(Vector2.ZERO, hands.get_viewport_rect().size)
			for p in places:
				for point in p.get("tips", [p["at"]]):
					var at: Vector2 = hands.get_global_transform() * (point as Vector2)
					if not screen.grow(-2.0).has_point(at):
						check(false, "at %s, '%s' (%s, on the %s) is drawn at %s — off a %s screen"
							% [window, p["n"], p["kind"], p["place"], at.round(), screen.size])
		instance.queue_free()
		await process_frame
	root.size = restore_size
	print("--- everything the game hands out is worn where a player can see it ---")
	done()


## THE HANDS ARE STILL ON THE TABLE WHEN IT IS OVER, and they say how it went:
## they open when the person goes home whole, and sink when they leave as they
## came. The `open` and `sink` gestures were written before any screen had
## hands to play them on, and sat in feel.json playing on nothing.
func _test_the_hands_say_how_it_went() -> void:
	var feel: Node = root.get_node("Feel")
	var settings: Node = root.get_node("Settings")
	var speed_before = settings.get_value("animation_scale")
	settings.set_value("animation_scale", 1.0)
	root.size = Vector2i(1280, 720)
	for win in [true, false]:
		run.state = run.fresh("how-it-went")
		run.pick_reader(0)
		run.take_pick(0)
		for o in run.state["options"]:
			if o["kind"] in ["sitter", "elite"]:
				run.choose(run.state["options"].find(o))
				break
		var f: Dictionary = run.state["f"]
		if win:
			f["hp"] = f["max"]
			run.win(f)
		else:
			f["turn"] = f["turns"]
			f["hp"] = 0
			run.lose(f, "left")
		var screen: Node = load("res://scenes/ResultScreen.tscn").instantiate()
		root.add_child(screen)
		await create_timer(0.2).timeout
		var hands: Control = screen.find_child("Hands", true, false)
		check(hands != null, "the result screen should have the player's hands on it (win %s)" % win)
		var want := "open" if win else "sink"
		check(feel.gesture_on("left") == want and feel.gesture_on("right") == want,
			"%s: the hands should %s, they are doing '%s' / '%s'" % ["a win" if win else "a loss", want, feel.gesture_on("left"), feel.gesture_on("right")])
		if hands != null:
			var screen_rect := Rect2(Vector2.ZERO, hands.get_viewport_rect().size)
			for p in _worn_on(hands):
				check(screen_rect.has_point(hands.get_global_transform() * (p["at"] as Vector2)), "a mark on the result screen's hands is off the screen")
		screen.queue_free()
		await process_frame
	settings.set_value("animation_scale", speed_before)
	done()


func _worn_on(hands: Control) -> Array:
	return load("res://scenes/Table.gd").worn(hands.size, run.state.get("marks", []) + content.marks, hands.span, hands.reach)


## THE MINITEL ON THE TABLE opens the Minitel, and the reading is still there
## when you come back from it. What would go wrong quietly:
##   - the machine's hot spot covering something you act on — READ IT runs the
##     width of the table, the Minitel stands at its right-hand end;
##   - coming back to a different fight, or to the menu;
##   - coming back to the hand being dealt a second time: the cards drawn by
##     the last action stay marked as just drawn until the next one.
func _test_the_minitel_on_the_table_is_a_minitel() -> void:
	var restore_size: Vector2i = root.size
	var feel: Node = root.get_node("Feel")
	var settings: Node = root.get_node("Settings")
	var speed_before = settings.get_value("animation_scale")
	settings.set_value("animation_scale", 1.0)
	for window in [Vector2i(1280, 720), Vector2i(1280, 960)]:
		root.size = window
		run.state = run.fresh("the-machine")
		run.pick_reader(0)
		run.take_pick(0)
		for o in run.state["options"]:
			if o["kind"] in ["sitter", "elite"]:
				run.choose(run.state["options"].find(o))
				break
		var hand_before: Array = run.state["f"]["hand"].map(func(c): return c["uid"])
		root.get_tree().change_scene_to_file("res://scenes/Reading.tscn")
		for i in 4:
			await process_frame
		var reading: Node = root.get_tree().current_scene
		var machine: Control = reading.find_child("Touch_minitel", true, false)
		check(machine != null, "the reading should have the Minitel on its table")
		if machine == null:
			continue
		# EVERY thing on the table a hand can go to, not only this one: none of
		# them may sit over something a player acts on, or off the screen.
		for id in content.touch:
			var thing: Control = reading.find_child("Touch_" + str(id), true, false)
			check(thing != null, "the reading should let a hand go to the %s" % id)
			if thing == null:
				continue
			var r := thing.get_global_rect()
			check(Rect2(Vector2.ZERO, reading.get_viewport_rect().size).encloses(r), "at %s the %s's hot spot %s is off the screen" % [window, id, r])
			for n in reading.find_children("*", "Control", true, false):
				if str(n.name).begins_with("Touch_") or not (n as Control).is_visible_in_tree() or n.is_queued_for_deletion():
					continue
				var acts: bool = n is BaseButton or n is LineEdit or ((n as Control).focus_mode == Control.FOCUS_ALL and n is PanelContainer)
				if acts and (n as Control).get_global_rect().intersects(r):
					check(false, "at %s the %s's hot spot covers '%s' (%s)" % [window, id, n.get("text") if n.get("text") else n.name, (n as Control).get_global_rect()])
		# Wait out the deal, then go to the machine and come back.
		await create_timer(1.2).timeout
		machine.pressed.emit()
		for i in 3:
			await process_frame
		check(root.get_tree().current_scene != null and root.get_tree().current_scene.scene_file_path == "res://scenes/MinitelScreen.tscn",
			"pressing the Minitel should turn to the terminal")
		var backs := [0]
		var count_backs := func(n: Node) -> void:
			if n.has_meta(feel.DEALT_BACK):
				backs[0] += 1
		feel._layer.child_entered_tree.connect(count_backs)
		root.get_tree().current_scene._back()
		for i in 4:
			await process_frame
		feel._layer.child_entered_tree.disconnect(count_backs)
		var back_to: Node = root.get_tree().current_scene
		check(back_to != null and back_to.scene_file_path == "res://scenes/Reading.tscn", "BACK should return to the reading, went to %s" % (back_to.scene_file_path if back_to else "nothing"))
		check(run.state["f"]["hand"].map(func(c): return c["uid"]) == hand_before, "the fight should be the one that was left")
		check(backs[0] == 0, "coming back should not deal the hand again, %d cards flew" % backs[0])
		check(root.get_node("Nav").minitel_return_scene == "", "the way back should be forgotten once taken")
	var last: Node = root.get_tree().current_scene
	if last != null:
		last.queue_free()
	await process_frame
	settings.set_value("animation_scale", speed_before)
	root.size = restore_size
	print("--- the Minitel on the table opens the terminal, and BACK finds the reading as it was ---")
	done()


## THE DOOR AND THE CUP. Listening at the door tells you how full the bench
## outside is — and somebody knocks back only if somebody is there. The cup is
## your own, poured fresh for each person: it goes down a sip at a time, stays
## empty once it is, and is still as empty after the screen is rebuilt.
func _test_the_door_and_the_cup() -> void:
	var feel: Node = root.get_node("Feel")
	var ReadingScript := load("res://scenes/Reading.gd")
	var door: Dictionary = content.touch["door"]
	var cup: Dictionary = content.touch["cup"]
	root.size = Vector2i(1280, 720)

	# The door's line for every count a night can have left, each the one whose
	# `waiting_from` the count reaches — and every line used by some count.
	var used := {}
	for n in range(0, 8):
		var line: String = ReadingScript.door_line("door", door, n)
		check(line != "", "with %d still waiting the door says nothing" % n)
		used[line] = true
		var want := ""
		var best := -1
		for l in door["lines"]:
			if n >= int(l["waiting_from"]) and int(l["waiting_from"]) > best:
				best = int(l["waiting_from"])
				want = str(l["line"])
		check(line == want, "with %d waiting the door should say '%s', says '%s'" % [n, want, line])
	check(used.size() == door["lines"].size(), "every line the door has should be reachable, %d of %d are" % [used.size(), door["lines"].size()])

	for last_hour in [false, true]:
		run.state = run.fresh("the-door")
		run.pick_reader(0)
		run.take_pick(0)
		for o in run.state["options"]:
			if o["kind"] in ["sitter", "elite"]:
				run.choose(run.state["options"].find(o))
				break
		if last_hour:
			run.state["step"] = 7
		var reading: Node = load("res://scenes/Reading.tscn").instantiate()
		root.add_child(reading)
		for i in 3:
			await process_frame
		var knocks_before: int = feel.haptic_log.size()
		(reading.find_child("Touch_door", true, false) as Button).pressed.emit()
		await process_frame
		var whisper: Label = reading.find_child("Whisper", true, false)
		check(whisper != null and whisper.text == ReadingScript.door_line("door", door, ReadingScript.waiting()),
			"listening should whisper the door's line, whispered '%s'" % (whisper.text if whisper else "nothing"))
		var knocked: bool = feel.haptic_log.size() > knocks_before
		check(knocked == not last_hour, "somebody should knock back only while somebody is waiting (last hour %s, knocked %s)" % [last_hour, knocked])
		reading.queue_free()
		await process_frame

	# The cup: a sip at a time, then empty, and empty it stays.
	var reading: Node = load("res://scenes/Reading.tscn").instantiate()
	root.add_child(reading)
	for i in 3:
		await process_frame
	var room: Control = reading.find_child("Room", true, false)
	check(is_equal_approx(float(room.get_meta("tea", -1.0)), 1.0), "a new visit starts with a full cup")
	var sips: int = cup["lines"].size()
	for i in sips + 2:
		(reading.find_child("Touch_cup", true, false) as Button).pressed.emit()
		await create_timer(1.2).timeout
		var whisper: Label = reading.find_child("Whisper", true, false)
		var want: String = str(cup["lines"][i]) if i < sips else str(cup["empty"])
		check(whisper != null and whisper.text == want, "sip %d should say '%s', said '%s'" % [i + 1, want, whisper.text if whisper else "nothing"])
	check(int(run.state["f"].get("sips", 0)) == sips, "the cup holds %d sips, %d were taken" % [sips, run.state["f"].get("sips", 0)])
	check(is_equal_approx(float(room.get_meta("tea", -1.0)), 0.0), "the cup should be empty, the room draws %s of it" % room.get_meta("tea", -1.0))
	check(is_equal_approx(float(room.get_meta("sip", -1.0)), 0.0), "and back on its saucer")
	reading.queue_free()
	await process_frame
	# Rebuilt, as after any action: still empty.
	reading = load("res://scenes/Reading.tscn").instantiate()
	root.add_child(reading)
	await process_frame
	room = reading.find_child("Room", true, false)
	check(is_equal_approx(float(room.get_meta("tea", -1.0)), 0.0), "the cup should still be empty after the screen is rebuilt")
	reading.queue_free()
	await process_frame
	print("--- the door says how many are waiting; the cup goes down and stays down ---")
	done()


## A CARD DRAWN COMES OFF THE DECK. The pile is on the table as thick as what
## is left to draw; each card just drawn flies from it face down and turns over
## in its place in the hand (Feel.deal()). What that must not cost:
##
##   - the LAYOUT. A card is hidden by its width while it flies, never by its
##     visibility — a hidden Control is left out of its container, and the fan
##     would close up round the gap and jump open when it landed. So every
##     card is where it will be from the first frame, and is still there after;
##   - a card left face down, or a back left on the screen, when it is over;
##   - the time of anyone who asked for no motion: then the cards are simply
##     there, and nothing flies.
func _test_a_drawn_card_is_dealt_from_the_deck() -> void:
	var settings: Node = root.get_node("Settings")
	var feel: Node = root.get_node("Feel")
	var speed_before = settings.get_value("animation_scale")
	var restore_size: Vector2i = root.size
	root.size = Vector2i(1280, 720)
	for motion in [true, false]:
		settings.set_value("animation_scale", 1.0 if motion else 0.0)
		run.state = run.fresh("dealt")
		run.pick_reader(0)
		run.take_pick(0)
		for o in run.state["options"]:
			if o["kind"] in ["sitter", "elite"]:
				run.choose(run.state["options"].find(o))
				break
		var f: Dictionary = run.state["f"]
		# What the reading remembers having dealt — the same fight built twice
		# here, once per motion setting.
		load("res://scenes/Reading.gd")._dealt = ""
		# Every back that takes off, counted as it is made: headless frames are
		# long enough that the first can have landed before anything looks.
		var backs := [0]
		var count_backs := func(n: Node) -> void:
			if n.has_meta(feel.DEALT_BACK):
				backs[0] += 1
		feel._layer.child_entered_tree.connect(count_backs)
		var instance: Node = load("res://scenes/Reading.tscn").instantiate()
		root.add_child(instance)
		var pile: Control = instance.find_child("Deck", true, false)
		check(pile != null and pile.count == f["draw"].size(),
			"the deck on the table should hold what is left to draw (%d), holds %s" % [f["draw"].size(), pile.count if pile else "nothing"])
		await process_frame
		var fan := _first_of_class(instance, "HFlowContainer")
		var faces: Array = fan.get_children().filter(func(c): return c is Control) if fan else []
		check(faces.size() == f["hand"].size() and faces.size() > 1, "precondition — a fan of the %d cards drawn" % f["hand"].size())
		# Where the fan is laid out on its first frame, before the deal starts.
		var where: Array = faces.map(func(c): return (c as Control).position)
		if motion:
			check(faces.all(func(c): return (c as Control).scale.x < 0.01),
				"on the first frame every card just drawn should be face down, widths are %s" % [faces.map(func(c): return c.scale.x)])
		# Frame by frame until it is over: a card may be face up only once it
		# is no longer on its way.
		var until := Time.get_ticks_msec() + int((float(content.deal.get("stagger", 0.08)) * faces.size() + 0.9) * 1000.0)
		var shown_early := {}
		while Time.get_ticks_msec() < until:
			for c in faces:
				if feel.dealing(c) and (c as Control).scale.x > 0.01:
					shown_early[c] = true
			await process_frame
		feel._layer.child_entered_tree.disconnect(count_backs)
		check(shown_early.is_empty(), "%d card(s) showed their face while still on the way from the deck (motion %s)" % [shown_early.size(), motion])
		if motion:
			check(backs[0] == faces.size(), "a back should fly for each card drawn: %d backs for %d cards" % [backs[0], faces.size()])
		else:
			check(backs[0] == 0, "with motion off nothing should fly, %d backs did" % backs[0])
		check(faces.all(func(c): return is_equal_approx((c as Control).scale.x, (c as Control).scale.y)),
			"every card should have turned over (motion %s): %s" % [motion, faces.map(func(c): return c.scale)])
		check(not faces.any(func(c): return feel.dealing(c)), "no card should still be marked as dealing (motion %s)" % motion)
		check(not feel._layer.get_children().any(func(n): return n.has_meta(feel.DEALT_BACK) and not n.is_queued_for_deletion()),
			"no back should be left on the screen (motion %s)" % motion)
		check(where == faces.map(func(c): return (c as Control).position),
			"the fan moved while it was dealt (motion %s): %s, then %s" % [motion, where, faces.map(func(c): return c.position)])
		instance.queue_free()
		await process_frame
	settings.set_value("animation_scale", speed_before)
	root.size = restore_size
	print("--- the hand is dealt off the deck, face down, and turns over where it will stay ---")
	done()


## THE LAST CARD FLOATS. When the hand is down to one, the card is lifted clear
## of two open hands rather than clamped between fingertips — which means it
## leaves the ScrollContainer and the flow container entirely, and a Control
## outside a container is on its own for two things that a container was doing
## for it:
##
##   - its SIZE. Control.size is clamped up to the combined minimum, and a card's
##     name is an auto-wrapping Label whose minimum height depends on the width
##     it has been given — zero, before the first layout pass. The first version
##     of this came out nearly twice as tall as every other card in the game and
##     raised nothing;
##   - being REACHABLE. A floating card that cannot be focused is a hand a
##     keyboard or gamepad player cannot play, and the run is stuck.
##
## And the float itself is only a float if there is a gap: the fingertips have
## to stop BELOW the card. That is checked against Table.finger_geometry(), the
## same geometry the drawing reads, in both directions — open hands clear the
## card, closed hands cross it.
func _test_the_last_card_floats() -> void:
	# load(), not preload() — see _test_the_overlays_are_modal().
	var TableScript := load("res://scenes/Table.gd")
	var ReadingScript := load("res://scenes/Reading.gd")
	var UIKitScript := load("res://scenes/UIKit.gd")

	const COUNTS := [1, 5]
	for count: int in COUNTS:
		# SEEDED, and it tries a few. An unseeded run.fresh() deals a hand that
		# some sitters shorten — a quirk that takes a card before the reading
		# starts is in the base content — so about one run in ten was dealt four
		# cards and reported a precondition failure that was nothing but the
		# weather. Seeds make the deal reproducible; trying several means the
		# test does not depend on one lucky one still being lucky after somebody
		# edits a card.
		var f: Dictionary = {}
		for spin in 8:
			run.state = run.fresh("floats-%d-%d" % [count, spin])
			run.pick_reader(0)
			run.take_pick(0)
			for o in run.state["options"]:
				if o["kind"] in ["sitter", "elite"]:
					run.choose(run.state["options"].find(o))
					break
			f = run.state["f"]
			if not f.is_empty() and f["hand"].size() >= count:
				break
		if f.is_empty() or f["hand"].size() < count:
			check(false, "precondition — wanted %d cards in hand, no seed in eight dealt that many" % count)
			continue
		f["hand"] = f["hand"].slice(0, count)
		var alone := count == 1

		var instance: Node = load("res://scenes/Reading.tscn").instantiate()
		root.add_child(instance)
		for i in 4:
			await process_frame

		var face := _first_focusable_panel(instance)
		var hands := instance.find_child("Hands", true, false)
		if face == null or hands == null:
			check(false, "with %d card(s) in hand there is no card face (%s) or no hands (%s)"
				% [count, face, hands])
			instance.queue_free()
			await process_frame
			continue

		var want: Vector2 = UIKitScript.card_face_size()
		if alone and (absf(face.size.x - want.x) > 1.0 or absf(face.size.y - want.y) > 1.0):
			check(false, "the floating card is %s, not the %s every other card is" % [face.size, want])
		if alone and not face.has_focus():
			check(false, "the floating card never took focus — it cannot be played without a mouse")

		# Where the fingertips actually reach, read from the drawing's own
		# geometry. x is irrelevant to a tip's height, so it is left at zero.
		var reach: float = ReadingScript.OPEN_REACH if alone else 1.0
		var base := Vector2(0, hands.global_position.y + hands.size.y)
		var tip_y := INF
		for finger in TableScript.finger_geometry(base, hands.size.y, 1.0, reach):
			tip_y = minf(tip_y, finger[2].y)
		var card_bottom: float = face.global_position.y + face.size.y
		if alone:
			# THE WORST MOMENT, not this one. The card bobs BOB either side of
			# where it rests, and the hands breathe up and down: measured at
			# whatever moment the test happened to look, the gap passed here
			# and failed in CI, 4px short, with the card at the bottom of its
			# bob. So: the card at its lowest, the hands at their highest.
			var rest_y: float = roundf((ReadingScript._band_px() - want.y) * 0.5) - ReadingScript.LIFT
			card_bottom = (face.get_parent() as Control).global_position.y + rest_y + ReadingScript.BOB + want.y
			var feel_node: Node = root.get_node("Feel")
			var rest_g: Dictionary = content.gestures.get(feel_node.REST, {})
			var highest := 0.0
			for i in 41:
				highest = maxf(highest, float(feel_node.pose_of(rest_g, feel_node.gesture_length(rest_g) * i / 40.0)["lift"]))
			tip_y -= highest * hands.size.y
		if alone:
			print("--- floating: fingertips %.1f, the card at its lowest %.1f ---" % [tip_y, card_bottom])
		# Under it, or beside it with daylight between: open hands about a card.
		var beside := INF
		var bases: Array = TableScript.hand_bases(hands.size, hands.span, reach)
		for finger in TableScript.finger_geometry(bases[0], hands.size.y, 1.0, reach):
			beside = minf(beside, face.global_position.x - (hands.global_position.x + finger[2].x + finger[3]))
		if alone and tip_y <= card_bottom and beside < 6.0:
			check(false, "the fingertips reach %.0f, the floating card ends at %.0f and they are %.0f from its side — it is being held, not floating"
				% [tip_y, card_bottom, beside])
		if not alone and tip_y >= card_bottom:
			check(false, "the fingertips stop at %.0f, below the cards at %.0f — the fan is not held by anything"
				% [tip_y, card_bottom])
		instance.queue_free()
		await process_frame
	print("--- the last card floats above open hands; a fan is held by closed ones ---")
	done()


## The scrolling region a player would call "the page" — the biggest one, since
## the Library has two side by side and the smaller is the editor.
func _tallest_scroll(node: Node) -> ScrollContainer:
	var best: ScrollContainer = null
	for n in _all_of(node, []):
		if n is ScrollContainer and (best == null or (n as ScrollContainer).size.y > best.size.y):
			best = n
	return best


## THE CARD YOU ARE POINTING AT IS NOT CUT IN HALF.
##
## The fan lives in a ScrollContainer so a hand too wide for the window wraps to
## a second row you can still reach, and a ScrollContainer clips. The card under
## the pointer grows by CARD_LIFT about a pivot on its BOTTOM edge — so it grows
## upward, out of the clip rect. The top of the raised card was being cut off,
## which is where its cost and its restore are printed: the two numbers that are
## the entire reason to point at a card in the first place.
##
## Checked as geometry rather than by eye, because this is exactly the kind of
## thing a screenshot at the wrong moment does not show: the clip only bites
## while a card is raised, and it comes back down in a tenth of a second.
func _test_the_raised_card_is_not_clipped() -> void:
	# load(), not preload() — see _test_the_overlays_are_modal().
	var ReadingScript := load("res://scenes/Reading.gd")

	run.state = run.fresh()
	run.pick_reader(0)
	run.take_pick(0)
	for o in run.state["options"]:
		if o["kind"] in ["sitter", "elite"]:
			run.choose(run.state["options"].find(o))
			break
	var f: Dictionary = run.state["f"]
	# Two or more, so the fan branch runs. One card alone is _lift(), which has
	# no scroll box around it and cannot be clipped by one.
	if f["hand"].size() < 2:
		check(false, "precondition — wanted a fan, was dealt %d card(s)" % f["hand"].size())
		done()
		return

	var instance: Node = load("res://scenes/Reading.tscn").instantiate()
	root.add_child(instance)
	for i in 4:
		await process_frame

	var face := _first_focusable_panel(instance)
	if face == null:
		check(false, "no card face on the reading screen at all")
		instance.queue_free()
		await process_frame
		done()
		return

	# The box that does the clipping, found by walking up from the card rather
	# than by name: if the shape of the hand changes, this should follow it or
	# say so, not quietly pass by matching nothing.
	var clipper: Control = null
	var walk: Node = face.get_parent()
	while walk != null and walk != instance:
		if walk is ScrollContainer:
			clipper = walk
			break
		walk = walk.get_parent()
	if clipper == null:
		check(false, "the fan is not inside a ScrollContainer any more — this test is measuring nothing")
		instance.queue_free()
		await process_frame
		done()
		return

	# Where the top edge goes when the card comes up. Scale is about a pivot on
	# the bottom edge, so all of the growth is upward.
	# Its top edge WITH THE SCALE TAKEN OFF. The first version of this read
	# face.global_position, which is not where the card sits: a Control scaled
	# about a pivot has that pivot folded into its transform, so a card caught
	# part-way through its own lift reports an origin already partly raised —
	# and multiplying that by the lift again counts the growth twice. The first
	# card in the fan takes focus as the screen builds, so this is not the rare
	# case, it is every run of this test. Measured from the fan, which is never
	# scaled, plus the card's own unscaled offset within it.
	var lift: float = ReadingScript.CARD_LIFT
	var fan: Control = face.get_parent()
	var resting_top: float = fan.global_position.y + face.position.y
	var raised_top: float = resting_top - face.size.y * (lift - 1.0)
	var clip_top: float = clipper.global_position.y
	if raised_top < clip_top - 0.5:
		check(false, "a %.0fpx card resting at y=%.0f reaches y=%.0f when raised, and the box clips at y=%.0f — %.0fpx of it, cost and restore included, is cut off"
			% [face.size.y, resting_top, raised_top, clip_top, clip_top - raised_top])
	instance.queue_free()
	await process_frame
	print("--- the card under the pointer comes up inside its box, not through the top of it ---")
	done()


## THE VILLAGERS ARE DIFFERENT PEOPLE, AND THE SAME ONES EVERY TIME.
##
## The sitter portrait is drawn rather than painted, and it takes its hair,
## colouring, face width and moustache from a hash of who the sitter is. Two
## things about that fail silently and both would be bad:
##
##   - ask for the wrong field and every hash is the hash of "", so ten
##     villagers are one villager drawn ten times. This is not hypothetical: the
##     first version asked sitters for a `k` they do not have;
##   - use a hash with no promise attached — String.hash(), say — and the whole
##     village quietly rearranges its faces on a Godot upgrade. Someone you have
##     met twenty times is suddenly a stranger, and nothing in the game changed.
##
## So: the hash is pinned to known values, and the faces are counted.
func _test_the_sitters_are_different_people() -> void:
	# load(), not preload() — see _test_the_overlays_are_modal().
	var UIKitScript := load("res://scenes/UIKit.gd")

	# Pinned. If these move, every face in the game moved with them — which is
	# allowed, but it is a decision, not something to discover later.
	const PINNED := {"Mme Perrot/THE LAUNDRESS": 905259117, "Guillaume/THE POSTMAN": 54687178}
	for key: String in PINNED:
		var got: int = UIKitScript._stable_hash(key)
		if got != PINNED[key]:
			check(false, "the face hash for '%s' changed (%d, was %d) — every villager now looks like someone else"
				% [key, got, PINNED[key]])

	# Built through the REAL portrait, which is what reads the sitter's fields.
	var faces := {}
	for st in content.sitters:
		var first: Control = UIKitScript.sitter_portrait(st, 0.5)
		var again: Control = UIKitScript.sitter_portrait(st, 0.9)
		var a: Dictionary = first.get_meta("face", {})
		if a != again.get_meta("face", {}):
			check(false, "%s does not look the same twice in a row" % st.get("name", "?"))
		if a.is_empty():
			check(false, "the portrait for %s carries no face at all" % st.get("name", "?"))
			continue
		faces["%d/%s/%s/%s/%s" % [a["style"], a["skin"], a["hair"], a["cloth"], a["width"]]] = true
		first.free()
		again.free()

	# Not "all distinct" — a hash may honestly collide, and demanding otherwise
	# would be a test of luck. Most of them, though: if the count collapses, the
	# hash is being fed something constant.
	var want: int = maxi(1, int(content.sitters.size() * 0.7))
	if faces.size() < want:
		check(false, "%d sitters produce only %d different faces (wanted %d) — they are all the same person"
			% [content.sitters.size(), faces.size(), want])
	else:
		print("--- %d sitters, %d faces ---" % [content.sitters.size(), faces.size()])
	done()


## THE RULES SCREEN KNOWS ABOUT THE LADDER, AND THE MAP DRAWS THE AGENDA.
##
## Two screens that are built from live data and would go quietly stale
## otherwise. The rules screen's whole premise is that it explains the game by
## READING it rather than by restating it, so a rung added to difficulty.json
## and never mentioned is exactly the drift it exists to prevent. And the agenda
## is only worth having if it is on screen: an hour missing from the page is a
## plan the player cannot use, and nothing else in the game would notice.
func _test_the_screens_read_the_live_content() -> void:
	var instance: Node = load("res://scenes/HowToPlay.tscn").instantiate()
	root.add_child(instance)
	await process_frame
	var rules_text := _text_of(instance)
	for rung in content.difficulty:
		if int(rung.get("n", 0)) == 0:
			continue
		if not rules_text.contains(str(rung.get("name", ""))):
			check(false, "difficulty rung '%s' exists and the rules screen has never heard of it"
				% rung.get("name", "?"))
	instance.queue_free()
	await process_frame

	run.state = run.fresh("a fixed evening")
	run.pick_reader(0)
	run.take_pick(0)
	instance = load("res://scenes/Map.tscn").instantiate()
	root.add_child(instance)
	await process_frame
	await process_frame
	var map_text := _text_of(instance)
	var plan: Array = run.state.get("plan", [])
	check_not_empty(plan, "the night should have a plan")
	for slot in plan:
		if not map_text.contains(str(slot.get("at", ""))):
			check(false, "the night runs to %s and the agenda does not show that hour" % slot.get("at", "?"))
			break
	# And the last half-hour of the last night is the Mayor, said out loud —
	# the one thing a player most needs to be able to plan against.
	instance.queue_free()
	await process_frame
	run.state["night"] = 2
	run.state["step"] = 0
	run.state["plan"] = run.make_plan(2)
	instance = load("res://scenes/Map.tscn").instantiate()
	root.add_child(instance)
	await process_frame
	await process_frame
	if not _text_of(instance).contains(load("res://scenes/Map.gd").PROMISE["boss"]):
		check(false, "the mayor is at the end of the last night and the agenda does not say so")
	instance.queue_free()
	await process_frame
	print("--- the rules screen and the agenda are reading the live content ---")
	done()


## SOMEBODY KNOCKS. The map screen asks "who knocks tonight?", a run is sixteen
## knocks long and it ends the night the knocking stops — and for the whole port
## nothing ever knocked.
##
## Three things, each of which fails in silence:
##
##   - the knock has to HAPPEN. It is a timer inside a scene; nothing else in
##     the game would notice if it stopped firing;
##   - it has to happen with ANIMATION TURNED OFF too. Turning off motion should
##     not make the game go quiet, and the easy version of this feature is one
##     early return that does exactly that;
##   - it must not TAKE THE SCREEN AWAY. The options have to be there and
##     focused from the first frame, or a player on their fortieth night is
##     waiting on a cutscene to let them click.
func _test_somebody_knocks() -> void:
	var audio: Node = root.get_node("Audio")
	var settings: Node = root.get_node("Settings")
	var was: float = float(settings.get_value("animation_scale"))

	for motion: bool in [true, false]:
		settings.set_value("animation_scale", 1.0 if motion else 0.0)
		run.state = run.fresh()
		run.pick_reader(0)
		run.take_pick(0)
		audio.played.erase("knock")

		var instance: Node = load("res://scenes/Map.tscn").instantiate()
		root.add_child(instance)
		await process_frame
		await process_frame

		# Before waiting for a single knock: the choices are here and one of
		# them is focused. This is the assertion that the beat is a beat.
		var focused: Control = instance.get_viewport().gui_get_focus_owner()
		if focused == null or not instance.is_ancestor_of(focused):
			check(false, "the map is knocking and nothing is focused — the player is waiting on it")

		# The first knock is at t=0, so it has already fired; the rest are
		# timers, and this is a real display-less frame loop, so wait them out.
		await create_timer(1.0).timeout
		var heard := int(audio.played.get("knock", 0))
		var want: int = load("res://scenes/Map.gd").KNOCKS.size() if motion else 1
		if heard < want:
			check(false, "%d knock(s) with motion %s, wanted %d — nobody is at the door"
				% [heard, "on" if motion else "off", want])
		instance.queue_free()
		await process_frame

	settings.set_value("animation_scale", was)
	print("--- somebody knocks, with the animations on and off ---")
	done()


## YOU CAN SEE WHAT YOUR PLAY WILL DO BEFORE YOU COMMIT TO IT.
##
## Three things the reading screen now shows and did not, each of which is
## invisible when it breaks — the screen looks perfectly reasonable without
## any of them, which is how they were missing for the whole port:
##
##   - THE PROJECTION on the composure bar: what the cards already on the table
##     would restore, and how much of it the sitter's denial would eat first.
##     This is the source prototype's own three-segment bar (v23 line ~726) and
##     it was not ported. Checked against the engine, not against itself: the
##     number on screen has to be the number Rules.simulate() produces, or the
##     bar is a decoration that lies;
##   - THE PILES. Every deckbuilder shows how many cards are left to draw;
##   - A CARD'S TEXT WITHOUT A MOUSE. It lived in a hover tooltip, and a hover
##     is something a gamepad cannot do, so a controller player could reach
##     every card, play them, and never read what one of them did.
func _test_the_reading_shows_its_own_maths() -> void:
	var rules: Node = root.get_node("Rules")
	# Autoloads are not bare identifiers in a `godot -s` script — the tree is
	# reachable, the globals are not. Same reason every other test here says
	# root.get_node("Save").
	var i18n: Node = root.get_node("I18n")
	# ONE card laid, not the whole hand: the projection needs something on the
	# table, and the card-text check needs something still IN hand to focus. A
	# first pass reused the "lay everything" helper, left an empty fan, and
	# reported that nothing was focused — which was true and not the point.
	run.state = run.fresh()
	run.pick_reader(0)
	run.take_pick(0)
	for o in run.state["options"]:
		if o["kind"] in ["sitter", "elite"]:
			run.choose(run.state["options"].find(o))
			break
	# Lay until there is something to project, and stop while a card is still in
	# hand to focus. Laying exactly one card was the first version and it is a
	# coin toss: plenty of hands put a 0-restore card down, or one the wall eats
	# whole, and the check then skips itself and passes with the feature
	# deleted — which is what happened.
	var f: Dictionary = run.state["f"]
	while int(rules.simulate(run.run_ctx(), run.state["f"]).get("applied", 0)) < 1:
		f = run.state["f"]
		if f["hand"].size() <= 1:
			break
		var laid_one := false
		for c in f["hand"].duplicate():
			if int(c.get("cost", 0)) <= int(f["energy"]):
				run.lay_card(c["uid"])
				laid_one = true
				break
		if not laid_one:
			break
	f = run.state["f"]
	# AND ENOUGH ENERGY LEFT FOR ONE OF THEM. An unaffordable card is disabled,
	# and a disabled control cannot take focus — so without this the hand can
	# hold five cards and none of them can be focused to read.
	var cheapest := 99
	for c in f["hand"]:
		cheapest = mini(cheapest, int(c.get("cost", 0)))
	if not f["hand"].is_empty() and int(f["energy"]) < cheapest:
		f["energy"] = cheapest
	var sim: Dictionary = rules.simulate(run.run_ctx(), f)
	var room: int = maxi(0, int(f["max"]) - maxi(0, int(f["hp"])))
	var expect_land: int = mini(int(sim.get("applied", 0)), room)
	var draw_left: int = f["draw"].size()

	var instance: Node = load("res://scenes/Reading.tscn").instantiate()
	root.add_child(instance)
	for i in 3:
		await process_frame
	# Read THE ROW, not the whole screen. Asking whether "+8" appears anywhere
	# on a reading screen is not a test: every card in hand prints its own
	# restore value, so the first version of this passed happily with the
	# projection deleted. Same for the pile counts against a screen full of
	# numbers.
	var composure := _text_of(instance.find_child("Composure", true, false).get_parent())
	if expect_land >= 1 and not composure.contains("+%d" % expect_land):
		check(false, "this reading would restore %d and the composure row says '%s'"
			% [expect_land, composure.strip_edges()])
	var piles := _line_containing(instance, i18n.t("Left to draw"))
	if not piles.contains("%s %d" % [i18n.t("Left to draw"), draw_left]):
		check(false, "%d cards are left to draw and the line says '%s'" % [draw_left, piles.strip_edges()])

	# A CARD IS READABLE WITHOUT A POINTER. Driven by focusing a card outright
	# rather than by reading whatever focus_first happened to land on: where
	# focus starts is a different property with its own test, and depending on
	# it here made this one report a card carrying no text when it was in fact
	# looking at a header chip.
	var card: Control = null
	for node in _all_of(instance, []):
		if node is PanelContainer and (node as Control).focus_mode == Control.FOCUS_ALL \
				and node.get_parent() is HFlowContainer:
			card = node
			break
	if card == null:
		check(false, "no playable card in the hand to read")
	else:
		card.grab_focus()
		await process_frame
		var tip: String = card.tooltip_text
		# The rule, when it has one: the first paragraph after the price, which is
		# on the card's own corners and is not said twice.
		var parts := tip.split("\n\n")
		var opening: String = (parts[1] if parts.size() > 1 else parts[0]).split("\n")[0].substr(0, 20) if tip != "" else ""
		if opening == "":
			check(false, "a card in hand carries no text at all, so there is nothing to show")
		elif not _text_of(instance).contains(opening):
			check(false, "the focused card says '%s...' and nothing on screen does — its text is mouse-only"
				% opening)
	instance.queue_free()
	await process_frame
	print("--- the reading prices itself before you commit ---")
	done()


## THE READING IS READ OUT — and, crucially, is resolved EXACTLY ONCE.
##
## READ IT used to resolve the whole reading between two frames and leave for
## the next screen. It now writes a ledger first: a line per card with its link
## named, then the wall taking its share, then what reaches them. Which means
## there is a window, a couple of seconds long, in which the reading has been
## asked for and has not happened — and in that window the player can press READ
## IT again, press a key, or click. Every one of those has to land on the same
## resolution.
##
## Resolving twice would lay the whole line a second time: double composure,
## double faith, a reading the player never played. It is the one thing about
## this that would be a real bug rather than a cosmetic one, and it is invisible
## from the outside — the screen looks right either way.
func _test_the_reading_is_read_out_once() -> void:
	var settings: Node = root.get_node("Settings")
	var was: float = float(settings.get_value("animation_scale"))

	for motion: bool in [true, false]:
		settings.set_value("animation_scale", 1.0 if motion else 0.0)
		_lay_a_reading()
		# A reading advancing is the observable, not Run.state["res"] — `res` is
		# only set when the whole ENCOUNTER ends, so a first pass at this test
		# asserted against a field that is empty after every ordinary reading and
		# reported two failures that were not there.
		var turn_before := int(run.state["f"]["turn"])

		var instance: Node = load("res://scenes/Reading.tscn").instantiate()
		root.add_child(instance)
		await process_frame
		await process_frame

		instance._read_it()
		await process_frame
		var reveal := instance.find_child("Reveal", true, false)

		if motion:
			if _turn_now() != turn_before:
				check(false, "READ IT resolved the reading before reading it out — nobody sees the ledger")
			if reveal == null:
				check(false, "READ IT with motion on shows no ledger at all")
			# Everything a player can do in that window ends the SAME reading.
			instance._read_it()
			instance._read_it()
			await process_frame
			var after := _turn_now()
			if after == turn_before:
				check(false, "pressing READ IT during the ledger did not finish the reading")
			elif after > turn_before + 1:
				check(false, "the reading advanced %d turns from one READ IT — it resolved more than once"
					% (after - turn_before))
		else:
			if _turn_now() == turn_before:
				check(false, "with motion off READ IT did not resolve — the player is waiting on nothing")
			if reveal != null:
				check(false, "motion is off and the ledger is animating anyway")
		instance.queue_free()
		await process_frame

	settings.set_value("animation_scale", was)
	print("--- the reading is read out, and resolves exactly once ---")
	done()


## THE COUNT ON THE TABLE ENDS ON WHAT REACHES THEM, wall included, with the hand out of
## the way and every card laid lit. It is a sum done in front of the player.
func _test_the_count_comes_out_right() -> void:
	var settings: Node = root.get_node("Settings")
	var was: float = float(settings.get_value("animation_scale"))
	settings.set_value("animation_scale", 1.0)
	var restore_size: Vector2i = root.size
	root.size = Vector2i(1280, 720)
	for sign_ in content.signs:
		run.state = run.fresh("count")
		run.pick_reader(0)
		run.start_fight({"sitter": content.sitters[0], "quirk": sign_, "kind": "normal"})
		run.state["f"]["energy"] = 9
		for k in 3:
			run.lay_card(run.state["f"]["hand"][0]["uid"])
		var sim: Dictionary = root.get_node("Rules").simulate(run.run_ctx(), run.state["f"])
		var paid: int = sim["rows"].reduce(func(n, r): return n + int(r["total"]), 0)
		check(paid - int(sim["absorbed"]) == int(sim["applied"]), "%s: the cards add up to %d, less %d, and %d reaches them" % [sign_["k"], paid, sim["absorbed"], sim["applied"]])
		if sign_["fx"] != "shield":
			continue
		check(int(sim["absorbed"]) > 0, "this wants a wall that takes something")
		var reading: Node = load("res://scenes/Reading.tscn").instantiate()
		root.add_child(reading)
		await process_frame
		reading._read_it()
		var over: Node = reading.find_child("Reveal", true, false)
		var sum: Label = over.get_child(0)
		await create_timer(0.05 + 3 * reading.REVEAL_LINE + reading.REVEAL_WALL - reading.REVEAL_LINE + 0.2).timeout
		check(sum.text == "+%d" % sim["applied"], "the count stops at %s, and %d reaches them" % [sum.text, sim["applied"]])
		check(reading.find_child("Held", true, false).modulate.a < 0.05, "the hand should be out of the way")
		check(reading._chips.size() == 3 and reading._chips.all(func(c): return c.modulate.a == 1.0), "every card laid should be lit by then")
		reading.queue_free()
		await process_frame
	root.size = restore_size
	settings.set_value("animation_scale", was)
	done()


## WHAT MAY STILL COME can be looked up in the middle of a reading, and the marks on the
## hands say what they do, one at a time.
func _test_the_piles_and_the_marks_can_be_read() -> void:
	run.state = run.fresh("piles")
	run.pick_reader(0)
	run.take_pick(0)
	run.choose(run.state["options"].find_custom(func(o): return o.has("sitter")))
	run.state["marks"] = content.marks.duplicate(true)
	run.lay_card(run.state["f"]["hand"][0]["uid"])
	var f: Dictionary = run.state["f"]
	var reading: Node = load("res://scenes/Reading.tscn").instantiate()
	root.add_child(reading)
	await process_frame
	var header: GDScript = load("res://scenes/RunHeader.gd")
	header._show_deck(reading)
	await process_frame
	var said := _text_of(header.open_overlay(reading))
	check(said.contains("Left to draw · %d" % f["draw"].size()), "the deck should say what is left to draw, says %s" % said.left(300))
	check(said.contains("In your hand · %d" % (f["hand"].size() + f["cross"].size())), "and what is in the hand or laid")
	header._close(header.open_overlay(reading))
	await process_frame
	header._show_marks(reading)
	await process_frame
	var over: Node = header.open_overlay(reading)
	var rule: Node = over.find_child("Rule", true, false)
	var tiles: Array = over.find_children("*", "PanelContainer", true, false).filter(func(c): return c.focus_mode == Control.FOCUS_ALL)
	check(tiles.size() == content.marks.size(), "every mark should have its tile, %d of %d" % [tiles.size(), content.marks.size()])
	tiles[-1].grab_focus()
	for field in ["n", "text"]:
		var want: String = root.get_node("I18n").content("mark/" + root.get_node("Art").slug(content.marks[-1]["n"]), field, content.marks[-1][field])
		check(_text_of(rule).contains(want), "the one you are on should say its %s, says %s" % [field, _text_of(rule)])
	reading.queue_free()
	await process_frame
	done()


## THE NOTEBOOK shows whose evenings were taken to the end and nobody else's: the others
## are its doors (tests/test_notebook.gd). And a setting says what it does
## when it is the one you are on, not before.
func _test_the_records_and_the_settings_show_one_thing_at_a_time() -> void:
	var profile: Node = root.get_node("Profile")
	var kept = profile.get_stat("readers_finished")
	var first: String = content.readers[0]["k"]
	profile._put("readers_finished", [first])
	# Nothing unread: the notebook opens on that first.
	var known = profile.get_stat("known")
	profile._put("known", [])
	var page: Node = load("res://scenes/Records.tscn").instantiate()
	root.add_child(page)
	await process_frame
	var lit: Array = page.find_children("Reader_*", "", true, false)
	check(lit.size() == 1 and lit[0].name == "Reader_" + first, "one medallion should be there, %d are" % lit.size())
	page.queue_free()
	profile._put("readers_finished", kept)
	profile._put("known", known)
	var settings_page: Node = load("res://scenes/SettingsMenu.tscn").instantiate()
	root.add_child(settings_page)
	await process_frame
	settings_page._select(settings_page._sections().find_custom(func(s): return s["id"] == "interface"))
	await process_frame
	await process_frame
	var line: Label = settings_page.find_children("Help", "Label", true, false).filter(func(c): return not c.is_queued_for_deletion())[-1]
	var rows: Array = settings_page.find_children("*", "HBoxContainer", true, false).filter(func(c): return str(c.get_meta("setting", "")) == "text_scale")
	rows[-1].find_children("*", "Slider", true, false)[0].grab_focus()
	check(line.text == str(rows[-1].get_meta("help")) and line.text != "", "the line should say what the text size does, says %s" % line.text)
	settings_page.queue_free()
	await process_frame
	done()


## AN OPTION'S OWN WORDS ARE ON THE ROW. Several of the events hand over a card
## or a mark and say something about it in their own voice; the row that shows a
## card printed the CARD's rules and flavour and threw the option's line away,
## which turned an event into a shop entry. Nothing raises when a line of
## writing is dropped — it just is not there.
func _test_an_events_own_words_are_shown() -> void:
	var wanted := {}
	for e in content.events:
		for o in e.get("opts", []):
			if (o.get("card") is String or o.get("mark") is String) and str(o.get("text", "")) != "":
				wanted[e.get("title", "?")] = str(o["text"])
				break
	if wanted.is_empty():
		check(false, "no event hands over a card or mark with anything to say — nothing to check")
		done()
		return

	for title: String in wanted:
		for e in content.events:
			if str(e.get("title", "")) != title:
				continue
			run.state = run.fresh()
			run.pick_reader(0)
			run.take_pick(0)
			run.state["pick"] = run.build_event(e)
			run.state["screen"] = "pick"
			# Said once it has been chosen (tests/test_knowing.gd).
			run.take_pick(e["opts"].find_custom(func(o): return str(o.get("text", "")) == wanted[title]))
			var instance: Node = load("res://scenes/PickScreen.tscn").instantiate()
			root.add_child(instance)
			await process_frame
			await process_frame
			# The first few words are enough, and survive wrapping.
			var opening: String = str(wanted[title]).substr(0, 28)
			if not _text_of(instance).contains(opening):
				check(false, "'%s' says \'%s...\' about what it gives, and the row does not show it"
					% [title, opening])
			instance.queue_free()
			await process_frame
			break
	print("--- %d event(s) hand over a card or a mark and get to say why ---" % wanted.size())
	done()


## The settings screen shows one section at a time, so the sweep above only
## ever built the first. Every other pane's construction went unchecked — and a
## pane is exactly where a bad theme override or a null deref lives.
##
## Each section is reached the way a player reaches it: one instance, then
## _select() for each category in turn. That matters — driving it by setting
## _section before the first build would have missed the bug this test found,
## which only happens on a REBUILD (see UIKit.going_away()).
func _test_every_settings_section_builds() -> void:
	var settings: Node = root.get_node("Settings")
	var instance: Node = load("res://scenes/SettingsMenu.tscn").instantiate()
	root.add_child(instance)
	await process_frame
	for i in settings.SECTIONS.size():
		instance._select(i)
		await process_frame
		await process_frame
		_check_focus("settings/" + str(settings.SECTIONS[i]["id"]), instance)
	instance.queue_free()
	await process_frame

	# The rail path above always focuses the freshly built pane. The OTHER
	# rebuild path — a control that rebuilds the whole screen in place, which
	# is what RESET THIS SECTION, the window-mode dropdown, the high-contrast
	# toggle and the language picker all do — focuses the screen from the top,
	# and that is where focus was being lost: the walk found the doomed
	# subtree's first button (queue_free() flags only the root it was called
	# on) and then, once past that, the rail's DISABLED selected entry, on
	# which grab_focus() does nothing at all. Both are checked here because
	# both silently produce the same symptom.
	instance = load("res://scenes/SettingsMenu.tscn").instantiate()
	root.add_child(instance)
	await process_frame
	instance._reset_section()
	await process_frame
	await process_frame
	_check_focus("settings after an in-place rebuild", instance)
	instance.queue_free()
	await process_frame
	print("--- all %d settings sections build and keep focus ---" % settings.SECTIONS.size())
	done()


## Every Label in the row that begins with `caption`, joined. A "row" is an
## HBoxContainer.
func _row_text(node: Node, caption: String) -> String:
	if node is HBoxContainer:
		var first := ""
		for child in node.get_children():
			if child is Label:
				first = (child as Label).text
				break
		if first == caption:
			return _text_of(node)
	for child in node.get_children():
		var found := _row_text(child, caption)
		if found != "":
			return found
	return ""


## text_scale and high_contrast are read by UIKit, which a headless Settings
## test cannot even load (UIKit refers to four autoloads, so `godot -s` cannot
## compile it — see Settings._apply_look()'s comment). So the assertion that
## they actually reach the interface has to live here, where real scenes are
## built. Without it the pull could quietly stop happening and every screen
## would just carry on at 100%.
func _test_look_settings_reach_a_built_screen() -> void:
	var settings: Node = root.get_node("Settings")
	var restore_scale = settings.get_value("text_scale")
	var restore_hc = settings.get_value("high_contrast")

	var plain := await _sample_label(1.0, false)
	var big := await _sample_label(1.3, true)

	if plain.is_empty() or big.is_empty():
		check(false, "could not find a Label to measure on the main menu")
	else:
		if int(big["size"]) <= int(plain["size"]):
			check(false, "text_scale 1.3 did not enlarge the interface (%d -> %d px)" % [plain["size"], big["size"]])
		else:
			print("--- text_scale reaches the screen (%d -> %d px) ---" % [plain["size"], big["size"]])
		if big["color"] == plain["color"]:
			check(false, "high_contrast did not change the palette (both %s)" % plain["color"])
		else:
			print("--- high_contrast reaches the screen (%s -> %s) ---" % [plain["color"], big["color"]])

	settings.set_value("text_scale", restore_scale)
	settings.set_value("high_contrast", restore_hc)
	done()


## THE HAND CANNOT BE PUSHED OFF THE BOTTOM OF THE WINDOW.
##
## The reading screen used to be one column: header, sitter, bars, pace, what
## has been said so far, READ IT, and the hand last. So everything above the
## hand pushed it down — a long sign rule, a card that slipped out before the
## reading started, a hint line that wrapped to two — and at the largest
## interface size, which exists so that people can read the game, it pushed the
## cards clean off the screen. Measured across forty readings before the fix:
## fifteen lost the cards entirely, the worst by 261 pixels, with no way to
## scroll to them. The setting for players who need bigger text made the game
## unplayable, and nothing in the suite noticed, because nothing failed.
##
## Run at BOTH sizes: at 100% the old layout was fine on almost every hand, so
## a check at the default alone would have gone green over the whole bug.
##
## The window has to be set explicitly. A headless SceneTree's root is square
## (1152x1152), which is not a shape any player has, and it hides the fault
## completely — this measured zero overflow at that size while the real window
## was losing a quarter of the screen.
func _test_the_hand_stays_on_screen() -> void:
	var settings: Node = root.get_node("Settings")
	var restore_scale = settings.get_value("text_scale")
	var restore_hand = settings.get_value("hand_size")
	var restore_size: Vector2i = root.size
	# THE WINDOW THE GAME SHIPS AT, read from the project rather than typed in
	# here: with canvas_items stretch the tree is laid out in canvas units, so a
	# number copied from an older canvas measures the hand against a bottom edge
	# that is not the one the player has.
	var window := Vector2i(
		int(ProjectSettings.get_setting("display/window/size/viewport_width", 1152)),
		int(ProjectSettings.get_setting("display/window/size/viewport_height", 648)))
	root.size = window
	# The widest hand the game can deal, which is the case that broke: eight is
	# the top of the hand-size setting and a reader can add one on top of it. A
	# seeded sample of ordinary hands would mostly miss it, and a test that does
	# not contain the shape it is guarding against is decoration.
	settings.set_value("hand_size", int(settings.DEFS["hand_size"][2]))
	await process_frame

	for scale: float in [1.0, 1.3]:
		settings.set_value("text_scale", scale)
		var worst := 0.0
		var lost := 0
		var tried := 0
		for attempt in 16:
			# SEEDED, so the twelve-odd readings are the same ones every run. An
			# unseeded version of this found a real overflow on about one run in
			# ten and passed on the others, which is a test that reports the
			# weather. A seed also means a failure can be reproduced by typing it
			# into the sign screen.
			run.state = run.fresh("hand-fits-%d" % attempt)
			run.pick_reader(attempt % content.readers.size())
			run.take_pick(0)
			var picked := false
			for o in run.state["options"]:
				if o["kind"] in ["sitter", "elite"]:
					run.choose(run.state["options"].find(o))
					picked = true
					break
			if not picked:
				continue
			# The busiest the screen gets: everything affordable already on the
			# table, which is what the said-so-far row and the hint line grow with.
			var f: Dictionary = run.state["f"]
			for c in f["hand"].duplicate():
				if int(c.get("cost", 0)) <= int(f["energy"]) and f["hand"].size() > 1:
					run.lay_card(c["uid"])

			var instance: Node = load("res://scenes/Reading.tscn").instantiate()
			root.add_child(instance)
			for i in 4:
				await process_frame
			tried += 1
			var bottom := 0.0
			for node in _all_of(instance, []):
				if node is PanelContainer and (node as Control).focus_mode == Control.FOCUS_ALL \
						and node.get_parent() is HFlowContainer:
					var c: Control = node
					bottom = maxf(bottom, c.global_position.y + c.size.y)
			if bottom > float(window.y):
				lost += 1
				worst = maxf(worst, bottom - float(window.y))
			instance.queue_free()
			await process_frame
		if tried == 0:
			check(false, "precondition — no reading with a fan was dealt at text_scale %.2f" % scale)
		elif lost > 0:
			check(false, "at text_scale %.2f, %d of %d readings put the hand off the bottom of a %dx%d window (worst %.0fpx) — those cards cannot be played"
				% [scale, lost, tried, window.x, window.y, worst])
	settings.set_value("text_scale", restore_scale)
	settings.set_value("hand_size", restore_hand)
	root.size = restore_size
	await process_frame
	print("--- the hand stays on the table at every interface size ---")
	done()


func _line_containing(node: Node, needle: String) -> String:
	if node is Label and (node as Label).text.contains(needle):
		return (node as Label).text
	for child in node.get_children():
		var found := _line_containing(child, needle)
		if found != "":
			return found
	return ""


## A READING WITH NO ENERGY LEFT IS STILL PLAYABLE WITHOUT A MOUSE.
##
## The reading screen aims focus at the hand, which is right — that is where a
## player acts. But once the energy is spent every card in the hand is disabled,
## and a disabled control cannot take focus, so a fan of five perfectly visible
## cards contained nothing focusable at all and focus_first quietly placed
## nothing. Not a card, not READ IT, not the header: NOTHING on the screen had
## focus, so a player on a keyboard or a gamepad was holding a controller that
## did nothing and no way to end the turn. It happened on more than half of all
## readings — measured, not guessed — and it was invisible with a mouse, which
## is how it survived the whole port.
##
## Driven to the actual state rather than faked: cards are laid until the energy
## really is gone, and then the screen is built from Run.state like any other.
func _test_a_spent_reading_can_still_be_played() -> void:
	var checked := 0
	for attempt in 10:
		run.state = run.fresh("spent-%d" % attempt)
		run.pick_reader(attempt % content.readers.size())
		run.take_pick(0)
		for o in run.state["options"]:
			if o["kind"] in ["sitter", "elite"]:
				run.choose(run.state["options"].find(o))
				break
		var f: Dictionary = run.state["f"]
		if f.is_empty():
			continue
		# Spend it down. Cards are laid one at a time because laying one changes
		# what the rest cost against.
		var spending := true
		while spending:
			spending = false
			for c in run.state["f"]["hand"].duplicate():
				if int(c.get("cost", 0)) <= int(run.state["f"]["energy"]) and int(c.get("cost", 0)) > 0:
					run.lay_card(c["uid"])
					spending = true
					break
		f = run.state["f"]
		if int(f["energy"]) > 0 or f["hand"].is_empty():
			continue   # not the state under test

		var instance: Node = load("res://scenes/Reading.tscn").instantiate()
		root.add_child(instance)
		for i in 4:
			await process_frame
		checked += 1
		var focused: Control = instance.get_viewport().gui_get_focus_owner()
		if focused == null:
			check(false, "a reading with %d unaffordable card(s) and no energy left focused nothing — there is no way to reach READ IT without a mouse"
				% f["hand"].size())
		elif not instance.is_ancestor_of(focused):
			check(false, "focus went outside the reading screen (%s)" % focused)
		instance.queue_free()
		await process_frame
	if checked == 0:
		check(false, "precondition — no reading ran out of energy with cards still in hand, so this checked nothing")
	else:
		print("--- a reading with the energy spent still has somewhere to put focus (%d checked) ---" % checked)
	done()


## The reading number, or -1 once the encounter itself has ended (a reading big
## enough to mend them takes the fight with it, and there is no `f` left to ask).
func _turn_now() -> int:
	if not run.state.get("res", {}).is_empty():
		return -1
	return int(run.state.get("f", {}).get("turn", -2))


## A reading with everything affordable already laid, ready for READ IT.
func _lay_a_reading() -> void:
	run.state = run.fresh()
	run.pick_reader(0)
	run.take_pick(0)
	for o in run.state["options"]:
		if o["kind"] in ["sitter", "elite"]:
			run.choose(run.state["options"].find(o))
			break
	var f: Dictionary = run.state["f"]
	for c in f["hand"].duplicate():
		if int(c.get("cost", 0)) <= int(run.state["f"]["energy"]):
			run.lay_card(c["uid"])


## A CARD YOU ARE OFFERED SAYS WHAT IT COSTS AND WHAT IT RESTORES.
##
## The reward and shop rows carried the name, whatever extra rule the card had,
## and the flavour — and not the two numbers that define it. Rules.auto_text()
## only describes what a card does BEYOND restoring, so a plain card had an
## empty rules line and the row read: a name, a blank, and a line of flavour.
## Choosing which card joins your deck for the rest of the run is the most
## consequential decision in a deckbuilder, and it was being made blind.
##
## Checked against the CONTENT, not against the screen's own idea of itself: the
## numbers on the row have to be the ones in the card dictionary, which is what
## makes this fail if the face is dropped, greyed out, or wired to the wrong
## card. And checked on a plain card specifically — one with no extra rule is
## the case that was worst and the one a sample of three might well miss.
func _test_an_offered_card_shows_its_price() -> void:
	var plain := {}
	for c in content.cards_minor:
		if str(c.get("a", "")) == "" and not c.has("text") and int(c.get("cost", 0)) > 0:
			plain = c
			break
	if plain.is_empty():
		check(false, "precondition — no plain card in the content to offer")
		done()
		return

	run.state = run.fresh("offer")
	run.pick_reader(0)
	run.take_pick(0)
	# One option, and it is the card whose numbers we know.
	run.state["pick"] = {
		"head": "", "title": "Take one", "kind": "reward", "body": "",
		"opts": [{"card": plain.duplicate(true), "kind": "", "cost": 0}],
		"skippable": true,
	}
	run.state["screen"] = "pick"

	var instance: Node = load("res://scenes/PickScreen.tscn").instantiate()
	root.add_child(instance)
	for i in 4:
		await process_frame
	# BOTH numbers, on the card's own face where the card is offered — not either
	# digit loose somewhere on a screen that also holds a coin purse and a faith
	# score. The face is what carries the art window.
	var cost := str(plain.get("cost", 0))
	var restore := str(plain.get("f", 0))
	var said := ""
	for well in _all_of(instance, []):
		if well.name != "ArtWell":
			continue
		var on_face := _all_of(well.get_parent(), []).filter(func(n): return n is Label).map(func(n): return n.text)
		if on_face.has(cost) and on_face.has("+" + restore):
			said = " / ".join(on_face)
			break
	instance.queue_free()
	await process_frame

	if said == "":
		check(false, "'%s' costs %s and restores %s, and no face on the offer says both"
			% [plain.get("n", "?"), cost, restore])
	else:
		print("--- a card you are offered says what it costs and what it restores ('%s') ---" % said.strip_edges())
	done()


## THE READING IS A SENTENCE SOMEBODY SAYS, not a row of card names.
##
## Every card carries an `sp` clause — "pour the tea" against the name "Pour The
## Tea" — and the source composes them into one spoken line (sentence(), v23
## ~2131). The port read that field nowhere: the screen listed card names with
## their scores, which is the same information and a different game.
##
## Checked against the CONTENT: the clause of each laid card has to be on the
## screen, in the order it was said. Not against the wording of the join, so
## rephrasing "and" or translating it does not break this.
func _test_the_reading_is_a_sentence() -> void:
	run.state = run.fresh("spoken")
	run.pick_reader(0)
	run.take_pick(0)
	for o in run.state["options"]:
		if o["kind"] in ["sitter", "elite"]:
			run.choose(run.state["options"].find(o))
			break
	var f: Dictionary = run.state["f"]
	if f.is_empty():
		check(false, "precondition — no encounter to read")
		done()
		return
	# Two cards at least, so the joining is exercised rather than just the
	# single-clause case.
	var laid := 0
	for c in f["hand"].duplicate():
		if laid < 2 and int(c.get("cost", 0)) <= int(run.state["f"]["energy"]):
			run.lay_card(c["uid"])
			laid += 1
	f = run.state["f"]
	if f["cross"].size() < 2:
		check(false, "precondition — could only lay %d card(s)" % f["cross"].size())
		done()
		return

	var instance: Node = load("res://scenes/Reading.tscn").instantiate()
	root.add_child(instance)
	for i in 3:
		await process_frame
	# The lines of the sheet, read on from one to the next, are ONE SENTENCE: every clause
	# in order, with what joins them. Card names alone would not do: a name lowercased is
	# usually its own clause, and that version of this test passed with the sentence gone.
	var i18n_node: Node = root.get_node("I18n")
	var want: Array[String] = []
	for c in f["cross"]:
		var said: String = i18n_node.card_spoken(c).to_lower()
		if said == "":
			check(false, "'%s' has no spoken clause at all" % c.get("n", "?"))
			done()
			return
		want.append(said)

	var read := ""
	for chip: Control in instance._chips:
		for l in chip.find_children("*", "Label", true, false):
			if not l.text.begins_with("+"):
				read += " " + l.text
	read = read.strip_edges()
	var whole: String = ", ".join(want.slice(0, -1)) + ", " + i18n_node.t("and") + " " + want[-1] + "."
	var spoken := read if read.to_lower() == whole and read.left(1) == read.left(1).to_upper() else ""
	instance.queue_free()
	await process_frame

	if spoken == "":
		check(false, "nothing on the reading says %s as one line — the reading is a list of cards, not a sentence"
			% str(want))
		done()
		return
	print("--- the reading reads back as one sentence: \"%s\" ---" % spoken)
	done()


## THE RULE IS ON THE BOARD; ONLY THE FLAVOUR IS ON THE HOVER.
##
## A sign and a job each carry two fields: the mechanic (`rule` / `t`) and the
## flavour (`fl`). The source shows only the mechanic on the board and keeps the
## flavour for a hover (v23 ~730). The port ran both together on one dim line
## and did not show the JOB on the reading screen at all — an extra card every
## turn, or one less energy, visible only on the map one screen back.
##
## Two things checked, at two levels:
##
##   - EVERY sign and job carries both fields, and neither is empty. A missing
##     `fl` costs a line of writing; a missing `rule` costs a rule the player
##     cannot see, which is the one that matters;
##   - the mechanic of this encounter's job AND sign reach the reading screen,
##     and the sign's flavour does not.
func _test_the_rule_is_visible_and_the_flavour_is_not() -> void:
	var i18n_node: Node = root.get_node("I18n")

	for sign in content.signs:
		if str(sign.get("rule", "")).strip_edges() == "":
			check(false, "sign '%s' has no rule — its mechanic would be invisible" % sign.get("k", "?"))
		if str(sign.get("fl", "")).strip_edges() == "":
			check(false, "sign '%s' has no flavour, so its hover says nothing" % sign.get("k", "?"))
	for role in content.jobs:
		var job: Dictionary = content.jobs[role]
		if str(job.get("t", "")).strip_edges() == "":
			check(false, "job '%s' has no mechanic text" % role)
		if str(job.get("fl", "")).strip_edges() == "":
			check(false, "job '%s' has no flavour, so its hover says nothing" % role)

	run.state = run.fresh("split")
	run.pick_reader(0)
	run.take_pick(0)
	for o in run.state["options"]:
		if o["kind"] in ["sitter", "elite"]:
			run.choose(run.state["options"].find(o))
			break
	var f: Dictionary = run.state["f"]
	if f.is_empty():
		check(false, "precondition — no encounter")
		done()
		return
	var s: Dictionary = f["sitter"]
	var role_name := str(s.get("role", ""))
	var pronoun := str(s.get("p", "they"))
	var job: Dictionary = content.get_job(role_name)
	var job_rule: String = i18n_node.fill(i18n_node.job_text(role_name, job), pronoun)
	var sign_rule: String = i18n_node.sign_rule(f["quirk"], s)
	var sign_flavour: String = i18n_node.sign_flavour(f["quirk"], s)

	var instance: Node = load("res://scenes/Reading.tscn").instantiate()
	root.add_child(instance)
	for i in 3:
		await process_frame
	var screen := _text_of(instance)
	instance.queue_free()
	await process_frame

	if job_rule != "" and not screen.contains(job_rule):
		check(false, "the job does '%s' and the reading screen never says so" % job_rule)
	if not screen.contains(sign_rule):
		check(false, "the sign does '%s' and the reading screen never says so" % sign_rule)
	if sign_flavour != "" and screen.contains(sign_flavour):
		check(false, "'%s' is flavour and is printed on the board — it belongs on the hover" % sign_flavour)
	print("--- the job and the sign show their rule, and keep their flavour for the hover ---")
	done()


func check_not_empty(a: Array, why: String) -> void:
	check(not a.is_empty(), why)


## The one Label containing `needle`, or "".
## THE AGENDA TELLS THE TRUTH ABOUT AN HOUR.
##
## It named the single heaviest thing on offer, and every hour but the last also
## has somebody at the door — so an hour holding a caller AND the apothecary
## read as "the apothecary" and nothing else. Three of those in a row is an
## ordinary night, and it made the plan down the left of the map look like a
## shopping list while hiding the only question the hour asks: answer the door,
## or spend the half hour on yourself.
func _test_the_agenda_names_the_whole_hour() -> void:
	run.state = run.fresh("agenda")
	run.pick_reader(0)
	run.take_pick(0)
	# A hand-built plan, so this tests the agenda and not the odds: hour 2 holds
	# a caller and the apothecary, and both have to be on the line.
	var plan: Array = run.state["plan"]
	plan[2] = {"at": plan[2].get("at", "21:00"), "offers": ["sitter", "shop"]}
	run.state["plan"] = plan

	var instance: Node = load("res://scenes/Map.tscn").instantiate()
	root.add_child(instance)
	for i in 3:
		await process_frame
	# get_node, not the bare autoload name: this file is run by `godot -s`.
	var i18n: Node = root.get_node("I18n")
	# EVERY hour still to come, against what the plan says it holds: as many marks as
	# offers, and its words on the hover.
	var hours: Array = _all_of(instance, []).filter(func(n): return n is Label and str(n.text).match("??:??"))
	check(hours.size() == plan.size(), "the agenda should have %d hours, has %d" % [plan.size(), hours.size()])
	for k in range(1, mini(hours.size(), plan.size())):
		var row: Control = hours[k].get_parent()
		var marks: Array = row.get_children().filter(func(n): return n is TextureRect and n.texture != null)
		check(marks.size() == plan[k]["offers"].size(), "%s holds %s and is drawn with %d mark(s)" % [plan[k]["at"], plan[k]["offers"], marks.size()])
	var third: String = hours[2].get_parent().tooltip_text
	check(third.contains(i18n.t("a caller")) and third.contains(i18n.t("the apothecary")), "an hour holding a caller and the apothecary should name both, says \"%s\"" % third)
	instance.queue_free()
	await process_frame
	print("--- the agenda names everything an hour holds ---")
	done()


## The card faces are PanelContainers that take focus; every other focusable
## thing on the reading screen is a Button. Nothing else identifies a card.
func _first_focusable_panel(node: Node) -> Control:
	if node is PanelContainer and (node as Control).focus_mode == Control.FOCUS_ALL:
		return node
	for child in node.get_children():
		var found := _first_focusable_panel(child)
		if found != null:
			return found
	return null


func _first_of_class(node: Node, cls: String) -> Node:
	if node.is_class(cls):
		return node
	for child in node.get_children():
		var found := _first_of_class(child, cls)
		if found != null:
			return found
	return null


## Every Label's text in a built screen, joined — for asserting that something
## a player must see is actually rendered somewhere.
func _text_of(node: Node) -> String:
	var out := ""
	if node is Label:
		out += (node as Label).text + "\n"
	for child in node.get_children():
		out += _text_of(child)
	return out


## A READING'S TALLY READS AS PAIRS.
##
## The rows were EXPAND_FILL across the whole screen, so on a 1280 window
## "Composure" sat at the left margin and "36 / 36" eleven hundred pixels away
## at the right, with the teacup and the Minitel drawn between them — and the
## number half over the artwork. Geometry, not wording, so it is checked as
## geometry: the label and its number have to be near enough to read as one line.
func _test_a_readings_tally_reads_as_pairs() -> void:
	# A REAL WINDOW. A headless root is 64 wide, in which everything fits and
	# nothing is ever too far from anything, so this measures nothing at all
	# until the window is the shape a player has. Same reason the hand-overflow
	# test sets one.
	var restore_size: Vector2i = root.size
	root.size = Vector2i(
		int(ProjectSettings.get_setting("display/window/size/viewport_width", 1280)),
		int(ProjectSettings.get_setting("display/window/size/viewport_height", 720)))
	await process_frame
	run.state = run.fresh("tally")
	run.pick_reader(0)
	run.take_pick(0)
	for o in run.state["options"]:
		if o["kind"] in ["sitter", "elite"]:
			run.choose(run.state["options"].find(o))
			break
	var f: Dictionary = run.state["f"]
	f["hp"] = f["max"]
	run.win(f)

	var instance: Node = load("res://scenes/ResultScreen.tscn").instantiate()
	root.add_child(instance)
	for i in 3:
		await process_frame
	var found := false
	for node in _all_of(instance, []):
		var l := node as Label
		if l == null or not l.text.contains(str(root.get_node("I18n").t("Faith earned"))):
			continue
		found = true
		var row := l.get_parent() as Control
		if row == null or row.size.x > root.size.x * 0.6:
			check(false, "the tally row is %s wide in a %s window — the number is not next to its words"
				% [row.size.x if row != null else -1, root.size.x])
	if not found:
		check(false, "the result screen should show what the visit earned")
	instance.queue_free()
	root.size = restore_size
	await process_frame
	print("--- a reading's tally reads as pairs ---")
	done()


func _test_the_reading_screens_are_centred() -> void:
	var restore_size: Vector2i = root.size
	var pages := {
		"how to play": "res://scenes/HowToPlay.tscn",
		"credits": "res://scenes/Credits.tscn",
		"mods": "res://scenes/ModsScreen.tscn",
	}
	# The window the game ships at, and an ultrawide. With canvas_items stretch
	# the second one buys canvas WIDTH, so it is the shape that makes an
	# off-centre column look worst and the one a build-time-only fix fails at.
	for window: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1080)]:
		root.size = window
		await process_frame
		var canvas: Vector2 = root.get_visible_rect().size
		for label: String in pages:
			var instance: Node = load(pages[label]).instantiate()
			root.add_child(instance)
			for i in 3:
				await process_frame
			var box := Rect2()
			var found := false
			for node in _all_of(instance, []):
				if not (node is Label):
					continue
				var l: Label = node
				if l.autowrap_mode == TextServer.AUTOWRAP_OFF or l.text.strip_edges() == "":
					continue
				var r := Rect2(l.global_position, l.size)
				box = r if not found else box.merge(r)
				found = true
			instance.queue_free()
			await process_frame
			if not found:
				check(false, "%s at %dx%d has no wrapping text at all" % [label, window.x, window.y])
				continue
			var off: float = absf(box.get_center().x - canvas.x * 0.5)
			if off > CENTRED_SLACK:
				check(false, "%s at %dx%d puts its text %.0fpx off centre (column %.0f..%.0f in a %.0f-wide canvas) — the page reads as cropped"
					% [label, window.x, window.y, off, box.position.x, box.end.x, canvas.x])
			# A stripe of single letters at one end, a full-bleed page at the
			# other. Both are pages nobody can read a line of.
			if box.size.x < 400.0:
				check(false, "%s at %dx%d is %.0fpx wide — the column collapsed to its minimum instead of holding a measure"
					% [label, window.x, window.y, box.size.x])
			elif box.size.x > canvas.x - 100.0:
				check(false, "%s at %dx%d spans %.0fpx of a %.0f-wide canvas — the line is too long to read"
					% [label, window.x, window.y, box.size.x, canvas.x])
	root.size = restore_size
	await process_frame
	print("--- the pages of prose are centred and hold their measure ---")
	done()


## THE LIBRARY ALWAYS HAS A CARD OPEN, AND IT IS ONE THE LIST IS SHOWING.
##
## Half the screen is the editor, and it opened on "Pick a card on the left to
## edit it." — six hundred pixels of black explaining that the screen is empty.
## It also went back to that the moment a filter moved the selected card out of
## the list, so choosing a pool you were not already looking at blanked the
## editor with nothing said about why.
##
## The invariant that fixes both is one sentence: the selected card is a card
## the list is currently showing. Checked at every pool, because the filters are
## how the selection gets lost, and by reading the editor rather than the
## variable — a selection the editor has not caught up with is the same bug from
## the player's side.
func _test_the_library_always_shows_a_card() -> void:
	var edits: Node = root.get_node("CardEdits")
	var instance: Node = load("res://scenes/Library.tscn").instantiate()
	root.add_child(instance)
	for i in 3:
		await process_frame

	var filters: Array = ["all"]
	filters.append_array(edits.POOLS)
	for pool: String in filters:
		instance._pool_filter = pool
		instance._rebuild_list()
		await process_frame

		var name: String = instance._selected_name
		if name == "":
			check(false, "the library shows no card at all with the '%s' filter" % pool)
			continue
		var listed := false
		for r in instance._visible_rows():
			if r["pool"] == instance._selected_pool and str(r["card"]["n"]) == name:
				listed = true
				break
		if not listed:
			check(false, "the library's '%s' filter leaves '%s' open in the editor, and that card is not in the list beside it"
				% [pool, name])
		# And the editor is actually showing it, not merely pointed at it.
		var shown := false
		for node in _all_of(instance._editor_box, []):
			if node is Label and (node as Label).text.contains(name):
				shown = true
				break
		if not shown:
			check(false, "with the '%s' filter the library has '%s' selected but its editor does not name it — the right-hand half is blank or stale"
				% [pool, name])
	instance.queue_free()
	await process_frame
	print("--- the library always has a card open, from the list beside it ---")
	done()


## CHANGING A NUMBER DOES NOT DESTROY THE CONTROL YOU CHANGED IT WITH.
##
## Every edit wrote the card and then rebuilt the whole editor — which freed the
## very spin box whose value_changed handler was running. With a mouse, the next
## click of a series landed on a node that no longer existed; with a keyboard,
## the focus ended up on nothing that was on the screen any more, so a player was
## thrown out of the panel after every press.
##
## Both halves are asserted, because either alone is passable by accident. The
## control has to survive — an editor that rebuilds itself fails that. And the
## readouts have to follow the number — an editor that refreshes NOTHING passes
## the first half trivially, and is a screen where the card face and the printed
## text quietly stop matching the values under them.
##
## The stamp is the readout under test: an untouched card carries no CHANGED,
## and one edit is enough to earn it.
func _test_editing_a_card_does_not_destroy_the_control() -> void:
	var edits: Node = root.get_node("CardEdits")
	# From a clean slate, and put back afterwards: this writes a real mod pack to
	# the user directory, exactly as the screen does for a player.
	edits.revert_all()
	content.reload()

	var instance: Node = load("res://scenes/Library.tscn").instantiate()
	root.add_child(instance)
	for i in 3:
		await process_frame

	var spin := _first_of_class(instance.get("_editor_box"), "SpinBox") as SpinBox
	if spin == null:
		check(false, "the library's editor has no spin box to change")
		instance.queue_free()
		done()
		return
	# A SPIN BOX CANNOT TAKE THE FOCUS — focus_mode NONE, and grab_focus() on it
	# warns and does nothing. What a player is actually on is the LineEdit
	# inside, which is what this has to hold on to.
	var field_edit := spin.get_line_edit()
	field_edit.grab_focus()
	await process_frame
	var held := field_edit.get_instance_id()

	spin.value = spin.value + 1
	for i in 4:
		await process_frame

	if not is_instance_id_valid(held):
		check(false, "changing a card's number freed the control that changed it")
	var owner := root.gui_get_focus_owner()
	if owner == null or owner.get_instance_id() != held:
		check(false, "changing a card's number moved the focus off the field being edited (now %s) — a keyboard player is thrown out of the panel on every press"
			% ("nothing" if owner == null else owner.get_class()))

	# I18n by node, not by bare name: an autoload's global identifier does not
	# resolve in a `godot -s` script. See Content.gd's header.
	var i18n: Node = root.get_node("I18n")
	var changed_word: String = i18n.t("CHANGED")
	var stamped := false
	for node in _all_of(instance.get("_editor_box"), []):
		if node is Label and (node as Label).text.contains(changed_word):
			stamped = true
			break
	if not stamped:
		check(false, "a card was edited and the editor never said CHANGED — the readouts do not follow the numbers under them")

	instance.queue_free()
	await process_frame
	edits.revert_all()
	content.reload()
	print("--- editing a card leaves the control you are using alone ---")
	done()


## A SCREEN OPENS AT THE TOP OF ITSELF, AND THE WHEEL MOVES IT.
##
## Two claims nobody had ever asked out loud, both broken, and the first one by
## the fix for something else. Turning on ScrollContainer.follow_focus — which a
## keyboard player needs, since Godot will not hand focus to a control that is
## off screen — made every long screen open somewhere other than its beginning:
## focus_first defers itself by a frame, which is enough for the tree but not
## for a GridContainer still working out how tall thirteen reader tiles in two
## columns are, so the scroll measured against a height it was about to outgrow
## and clamped to the far end. The sign screen opened on readers seven to
## thirteen with the FIRST one focused ninety pixels above the top edge. The
## mods screen opened with its first pack's title cut off.
##
## Neither shows up in a test that builds a screen and reads its labels: every
## string was there, correct and translated, on a page nobody would have
## scrolled back up.
##
## The wheel half is here because it is the other way a player moves a long
## page and the arrow keys are the only one the suite had ever pressed. A screen
## whose scroll is driven entirely by focus would pass every other check and be
## unusable with a mouse.
func _test_a_screen_opens_at_the_top_and_the_wheel_moves_it() -> void:
	var pages := {
		"sign": "res://scenes/SignSelect.tscn",
		"mods": "res://scenes/ModsScreen.tscn",
		"library": "res://scenes/Library.tscn",
		"how to play": "res://scenes/HowToPlay.tscn",
		"credits": "res://scenes/Credits.tscn",
		"records": "res://scenes/Records.tscn",
	}
	run.state = run.fresh()
	# A REAL CANVAS. Headless starts 64px wide, and earlier tests in this sweep
	# set and restore their own window — so without this the scroll's rect is a
	# few pixels across, the wheel event is pushed at a point outside it, and the
	# page reports itself unscrollable by mouse when it is not. Measured: the
	# same two screens passed standalone and failed inside the sweep.
	var restore_size: Vector2i = root.size
	root.size = Vector2i(1280, 720)
	await process_frame
	for label: String in pages:
		var instance: Node = load(pages[label]).instantiate()
		root.add_child(instance)
		# Five, not two: focus_first defers, and the scroll it corrects defers
		# once more behind it. Reading at four frames measured the wrong number.
		for i in 5:
			await process_frame

		var scroll := _tallest_scroll(instance)
		if scroll == null:
			check(false, "%s has no scrolling region — this test is measuring the wrong screen" % label)
			instance.queue_free()
			await process_frame
			continue
		var over: float = scroll.get_v_scroll_bar().max_value - scroll.size.y
		if scroll.scroll_vertical != 0:
			check(false, "%s opens %dpx down its own content (of %dpx scrollable) — the top of the page is above the screen before the player has touched anything"
				% [label, scroll.scroll_vertical, int(over)])
		if over <= 0.0:
			# Nothing to scroll: the wheel has nothing to prove here.
			instance.queue_free()
			await process_frame
			continue

		var before := scroll.scroll_vertical
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
		wheel.pressed = true
		wheel.position = scroll.get_global_rect().get_center()
		wheel.global_position = wheel.position
		root.push_input(wheel)
		for i in 3:
			await process_frame
		if scroll.scroll_vertical <= before:
			check(false, "the wheel does nothing on %s — %dpx of it are below the fold and a mouse cannot reach them"
				% [label, int(over)])
		instance.queue_free()
		await process_frame
	root.size = restore_size
	await process_frame
	print("--- every long screen opens at its top, and the wheel moves it ---")
	done()


## THE STATE EVERY PLAYER SEES FIRST, AND THE ONLY ONE NEVER RENDERED.
##
## Every screen in this file was built against a profile with forty-five runs in
## it, because that is the profile this machine has. Nobody's first launch looks
## like that: no runs finished, no readers taken to the end, no best of anything,
## no difficulty ever cleared. That is the state where a per-run average divides
## by zero, where "the hardest week you have finished" names a rung nobody has
## cleared, and where a page of records is a page of noughts.
##
## So: the profile is emptied, every screen that reads it is built, and the
## records page is asked to admit that it is empty. The suite's runner fails on
## any unexpected ERROR line, so a division by zero or a null in a fresh-profile
## branch is caught by building the screen at all — which is the point, since
## none of these screens had ever been built this way.
##
## The profile is put back afterwards, values and all. It is the player's real
## file on a real machine, and a test that costs somebody forty-five evenings is
## not a test anybody will run twice.
func _test_the_very_first_launch() -> void:
	var profile: Node = root.get_node("Profile")
	var kept: Dictionary = profile._values.duplicate(true)
	profile._values.clear()

	var screens := {
		"records": "res://scenes/Records.tscn",
		"main menu": "res://scenes/MainMenu.tscn",
		"sign": "res://scenes/SignSelect.tscn",
		"credits": "res://scenes/Credits.tscn",
	}
	run.state = run.fresh()
	for label: String in screens:
		var instance: Node = load(screens[label]).instantiate()
		root.add_child(instance)
		for i in 3:
			await process_frame
		_check_focus("first launch: " + label, instance)
		if label == "records":
			var i18n: Node = root.get_node("I18n")
			var empty_line: String = i18n.t("Nothing here yet. The first evening you see through writes this page.")
			var said := false
			for node in _all_of(instance, []):
				if node is Label and (node as Label).text == empty_line:
					said = true
					break
			if not said:
				check(false, "on a fresh profile the records page shows a dozen noughts and does not say it is empty")
			# And it must not report a difficulty as cleared when none has been.
			var hardest := _row_text(instance, i18n.t("Hardest week finished"))
			if hardest.contains("0 ·"):
				check(false, "a fresh profile's records claim a hardest week finished (%s) when no run has been finished at all" % hardest)
		instance.queue_free()
		await process_frame

	profile._values = kept
	profile.save_to_disk()
	print("--- the screens a first launch shows are built and honest ---")
	done()


func _test_every_event_says_everything_it_carries() -> void:
	var i18n: Node = root.get_node("I18n")
	var settings: Node = root.get_node("Settings")
	var before_locale = settings.get_value("locale")
	var missing: Array[String] = []
	var english: Array[String] = []

	for locale in ["en", "fr"]:
		settings.set_value("locale", locale)
		i18n.reload()
		for e in content.events:
			var title := str(e.get("title", "?"))
			var id: String = "event/" + str(root.get_node("Art").slug(title))

			# The choice screen owns head, title, line, and every option.
			var shown := await _pick_screen_text(e)
			var want := {"head": "head", "title": "title", "line": "body"}
			for field: String in want:
				_expect(missing, english, shown, i18n, locale, id, field,
					str(e.get(field, "")), "%s (the choice screen)" % title)
			var oi := 0
			for o in e.get("opts", []):
				# An option that hands over a card or a mark shows THAT name, not
				# its own — `c.n || o.name` in the prototype (v23 ~1981), and the
				# port follows it. Asserting the option's name there would be
				# asserting a divergence from the source into place.
				var names_itself: bool = not (o.has("card") or o.has("mark"))
				for field in ["kind", "name", "text"]:
					if field == "name" and not names_itself:
						continue
					_expect(missing, english, shown, i18n, locale,
						"%s/opt%d" % [id, oi], field, str(o.get(field, "")),
						"%s option %d (the choice screen)" % [title, oi])
				oi += 1

			# The map row owns the other sentence.
			var row := await _map_row_text(e)
			_expect(missing, english, shown_or(row), i18n, locale, id, "body",
				str(e.get("body", "")), "%s (the map row)" % title)

	settings.set_value("locale", before_locale)
	i18n.reload()
	if not missing.is_empty():
		check(false, "%d thing(s) an event says never reach the player: %s"
			% [missing.size(), " · ".join(missing.slice(0, 3))])
	if not english.is_empty():
		check(false, "%d line(s) show the English source in a French build — the translation exists and the screen looks it up under the wrong scheme: %s"
			% [english.size(), " · ".join(english.slice(0, 3))])
	if missing.is_empty() and english.is_empty():
		print("--- all %d events say every word they carry, on the right screen, in both languages ---" % content.events.size())
	done()


## NOTHING SHOWS A PLAYER A {token}.
##
## Pronoun tokens are filled at DISPLAY time, by whoever draws the sentence, and
## a screen that forgets simply prints the braces. The existing check walks the
## CONTENT — signs, twists, jobs — which only covers tokens the English source
## put there. A TRANSLATION may need tokens the English does not: French writes
## "repart comme {s} est venu{e}" for a sentence whose English, "leaves as they
## came", needs no agreement at all, and the result screen was not filling
## anything. Every woman who walked out of a French game did it as "il est
## venu", one line above the sentence that correctly said "Elle".
##
## So this looks at the finished screens, in French, and refuses a brace. It is
## the end-to-end half: the other check proves every token CAN be filled, this
## one proves somebody actually did.
##
## Run in French deliberately — in English most of these sentences have no
## tokens at all, so an English pass would prove nothing.
func _test_no_screen_shows_a_raw_token() -> void:
	var settings: Node = root.get_node("Settings")
	var i18n: Node = root.get_node("I18n")
	var before = settings.get_value("locale")
	settings.set_value("locale", "fr")
	i18n.reload()

	# Every pronoun, on the screens that describe one person by name. A sitter's
	# own `p` decides it, so the three are forced rather than waited for.
	for pronoun in ["she", "he", "they"]:
		for outcome in ["win", "lose"]:
			run.state = run.fresh("token-%s" % pronoun)
			run.pick_reader(0)
			run.take_pick(0)
			for i in run.state["options"].size():
				if run.state["options"][i]["kind"] in ["sitter", "elite"]:
					run.choose(i)
					break
			var f: Dictionary = run.state["f"]
			f["sitter"]["p"] = pronoun
			if outcome == "win":
				f["hp"] = f["max"]
				run.win(f)
			else:
				f["turn"] = f["turns"]
				f["hp"] = 0
				run.lose(f, "left")
			var instance: Node = load("res://scenes/ResultScreen.tscn").instantiate()
			root.add_child(instance)
			for i in 3:
				await process_frame
			for node in _all_of(instance, []):
				if node is Label and (node as Label).text.contains("{"):
					check(false, "the %s screen shows a raw token to a '%s' sitter: \"%s\""
						% [outcome, pronoun, (node as Label).text.substr(0, 70)])
			instance.queue_free()
			await process_frame

	settings.set_value("locale", before)
	i18n.reload()
	print("--- no screen shows a player a raw {token} ---")
	done()


## ALL TWELVE EVENTS, EVERY WORD THEY CARRY, ON THE SCREEN THAT OWNS IT — AND
## IN THE PLAYER'S LANGUAGE.
##
## An event is twelve pieces of writing in twelve shapes, and only one had ever
## been on a screen. Two things were wrong and neither could be seen from the
## English build or from the coverage number.
##
##   - THE MAP SHOWED THE WRONG SENTENCE. An event carries a `body` (the
##     situation: "Twenty minutes before the next one knocks.") and a `line`
##     (the choice: "Spend them on yourself or on the money."). The prototype
##     puts `body` on the map row and `line` on the screen you get to; the port
##     put `line` in both, so the map said what the next screen was about to say
##     and the other sentence was shown nowhere in the game.
##   - EVERY EVENT WAS IN ENGLISH IN A FRENCH BUILD. Content is keyed by slug
##     (event/your-own-chair-for-once/line) and both screens looked it up as an
##     interface string (ui/"Spend them on yourself…"), which exists for no
##     locale, so the fallback English was shown. Around a hundred and thirty
##     translated strings, correct in the file, read by nobody — with the
##     coverage counter at a hundred per cent, because the table was complete
##     and the lookup was in the wrong table.
##
## So this asks each screen for the fields that screen owns, walking the events
## rather than naming them, and then asks the same question in French: no line
## may come back as the English source when a translation exists. That second
## half is the one that generalises — it is a check that the two key schemes
## have not been mixed up again, anywhere on these screens.
const EVENT_HEAD := 24


## Builds the main menu under the given look settings and reports the first
## Label's font size and colour.
func _sample_label(scale: float, high_contrast: bool) -> Dictionary:
	var settings: Node = root.get_node("Settings")
	settings.set_value("text_scale", scale)
	settings.set_value("high_contrast", high_contrast)
	var instance: Node = load("res://scenes/MainMenu.tscn").instantiate()
	root.add_child(instance)
	await process_frame
	var found := _first_label(instance)
	var out := {}
	if found != null:
		out = {"size": found.get_theme_font_size("font_size"), "color": found.get_theme_color("font_color")}
	instance.queue_free()
	await process_frame
	return out


func _first_label(node: Node) -> Label:
	if node is Label and not (node as Label).text.is_empty():
		return node
	for child in node.get_children():
		var found := _first_label(child)
		if found != null:
			return found
	return null


## The last two, built after everything that changes a look setting has run and
## put it back — a screen built under somebody else's leftover text_scale would
## be a screen nobody ships.
func _test_the_settings_and_library_screens_build() -> void:
	await _visit_scene("settings", "res://scenes/SettingsMenu.tscn")
	await _visit_scene("library", "res://scenes/Library.tscn")
	done()


## THE PAGES OF PROSE SIT IN THE MIDDLE OF THE SCREEN, AND ARE THE WIDTH THEY
## MEANT TO BE.
##
## Two bugs, one measurement, and neither of them shows up in any test that only
## asks whether a screen built:
##
##   1. the rules, the credits and the mods list all held their text to a
##      readable measure and then pinned it to the left margin, so four hundred
##      pixels of a 1280 canvas — and nine hundred of an ultrawide one — were
##      empty while the words sat in the corner;
##   2. the fix for that, on its first attempt, dropped the width the column was
##      relying on, and a ScrollContainer leaves its child at minimum width
##      unless the child asks to fill. Minimum width for a wrapping label is one
##      character, so the whole rules screen came out as a vertical stripe of
##      single letters. It still built. It still had every label, every string
##      and every button, so a structural test called it fine.
##
## Both are the same measurement: where is the text, and how wide. The union of
## the wrapping labels' rectangles gives it. Its centre must be near the canvas
## centre — that is (1) — and its width must be a real measure rather than a
## stripe or a full-bleed sprawl, which is (2) and also catches the original
## bug's opposite, a page that gave up and used the whole window.
##
## Checked at the shipping canvas and at an ultrawide one, because the centring
## has to survive a resize: it is recomputed on the parent's `resized` signal,
## and a version that only ran once at build time would pass the first and fail
## the second.
const CENTRED_SLACK := 60.0

func _find_button(node: Node, text: String) -> Button:
	if node is Button and (node as Button).text == text:
		return node
	for child in node.get_children():
		var found := _find_button(child, text)
		if found != null:
			return found
	return null


func _visit_scene(label: String, scene_path: String) -> void:
	print("--- BEGIN ", label, " ---")
	var packed: PackedScene = load(scene_path)
	var instance: Node = packed.instantiate()
	root.add_child(instance)
	await process_frame
	# focus_first() defers a frame, so give it one more before looking.
	await process_frame
	_check_focus(label, instance)
	instance.queue_free()
	await process_frame
	print("--- END ", label, " (", scene_path, ") ---")


## Focus being placed is only half of it: the focused thing has to actually do
## something when activated. Cards and map options are PanelContainers, not
## Buttons, so nothing about that is free — it is the ui_accept branch in
## UIKit.make_interactive(), and without it a keyboard player could tab around
## a hand of cards and never play one.
##
## Drives the real path (a key event pushed at the viewport, routed by Godot to
## whatever holds focus) rather than calling the handler directly, since what is
## in doubt is the routing as much as the handler.
func _test_keyboard_can_play() -> void:
	run.state = run.fresh()
	run.pick_reader(0)
	run.take_pick(0)
	for i in run.state["options"].size():
		if run.state["options"][i]["kind"] in ["sitter", "elite"]:
			run.choose(i)
			break

	var instance: Node = load("res://scenes/Reading.tscn").instantiate()
	root.add_child(instance)
	await process_frame
	await process_frame

	var laid_before: int = run.state["f"]["cross"].size()
	var focused: Control = instance.get_viewport().gui_get_focus_owner()
	if focused == null:
		check(false, "the reading screen focused nothing, so ui_accept has nowhere to land")
	else:
		var press := InputEventAction.new()
		press.action = "ui_accept"
		press.pressed = true
		instance.get_viewport().push_input(press)
		await process_frame
		var laid_after: int = run.state["f"]["cross"].size()
		if laid_after <= laid_before:
			check(false, "ui_accept on a focused card laid nothing (%d -> %d) — the hand is mouse-only" % [laid_before, laid_after])
		else:
			print("--- keyboard can lay a card (%d -> %d) ---" % [laid_before, laid_after])

	instance.queue_free()
	await process_frame
	done()


## Every screen has to leave keyboard focus somewhere, or the first Tab or
## D-pad press does nothing and a player without a mouse is simply stuck. This
## is cheap to assert and easy to lose: focus_first() takes the first focusable
## Control it finds, so a screen whose interactive rows stop being focusable —
## which is exactly what every card and every map option was until now — fails
## to place it and nothing else notices.
##
## Screens with genuinely no interactive controls would be exempt, listed by
## name rather than waved through by a null check, so that adding a button to
## one and forgetting to focus it still fails here. There are none today.
const NO_CONTROLS: Array[String] = []


func _check_focus(label: String, instance: Node) -> void:
	_check_room(label, instance)
	_check_styled(label, instance)
	_check_presses(label, instance)
	var focused: Control = instance.get_viewport().gui_get_focus_owner()
	if focused == null:
		if not NO_CONTROLS.has(label):
			check(false, "%s left nothing focused — keyboard and gamepad players cannot start here" % label)
	elif not instance.is_ancestor_of(focused):
		check(false, "%s focused a node outside itself (%s)" % [label, focused])
	elif focused is BaseButton and (focused as BaseButton).disabled:
		# Godot places focus on a disabled Button quite happily, so "something
		# is focused" is not enough — a player pressing Confirm on arrival would
		# get nothing and have no way to know why. The settings rail disables
		# its selected entry, which put it first in line for focus.
		check(false, "%s focused a DISABLED control (%s) — pressing Confirm there does nothing" % [label, focused])


## EVERY SCREEN A RUN CAN BE ON HAS A WAY OFF IT.
##
## For most of the port there was none. Pressing BEGIN on the main menu took you
## to the sign screen, which had no BACK; picking a reader took you into a run,
## whose header offered DECK, MARKS, RULES and SETTINGS — and SETTINGS came back
## to the run it was opened from. The ending offered BEGIN AGAIN. So from the
## moment a player pressed BEGIN, the Library, the Minitel, the mods list and
## QUIT were unreachable for the rest of the session, and the only way to leave
## the game was the window's close button.
##
## Nothing about that is visible: a screen with no exit looks exactly like a
## screen. Hence a check that runs on every screen the sweep builds rather than
## one written per screen, so a fourteenth screen inherits it.
##
## Asked as a GROUP rather than by matching button text, so it cannot be
## satisfied by a label that happens to read MENU, and it does not break the
## first time somebody translates one.
func _check_way_out(label: String, instance: Node) -> void:
	# load(), not preload() — see _test_the_overlays_are_modal().
	var UIKitScript := load("res://scenes/UIKit.gd")
	var out: Array = []
	for node in _all_of(instance, []):
		if node.is_in_group(UIKitScript.WAY_OUT):
			out.append(node)
	if out.is_empty():
		check(false, "%s has no way back to the main menu — from here the Library, the Minitel and QUIT are all unreachable" % label)
		return
	# Present is not the same as usable. Disabled is the one this can really
	# check: UIKit.button() connects a sound wrapper to every button it makes, so
	# "has a connection" is true of any button built the normal way and only
	# catches a bare Button.new() dropped into the group. Kept for that case, and
	# named honestly rather than treated as proof the exit goes anywhere.
	for node in out:
		if node is BaseButton and (node as BaseButton).disabled:
			check(false, "%s has a way out that is disabled" % label)
		elif node is BaseButton and (node as BaseButton).pressed.get_connections().is_empty():
			check(false, "%s has a way-out control that nothing at all is connected to (%s)" % [label, node])


## EVERY SCREEN IS SOMEWHERE. The game is set in one room and every screen is a
## view of it — the table, the door, or the bare wall — so no screen should be a
## rectangle of flat colour with widgets on it. That is what the whole game was
## before, and the way back to it is not a decision anyone makes: it is somebody
## adding a fourteenth screen and not knowing there was anything to remember.
##
## Called from _check_focus(), so every scene the sweep above visits is checked,
## including any added later. The room comes from UIKit.root_control() precisely
## so a screen cannot forget it — this is the assertion that that stays true.
##
## It also has to be BEHIND the screen. A backdrop drawn over the words is worse
## than no backdrop, and nothing else would notice.
func _check_room(label: String, instance: Node) -> void:
	var room := instance.find_child("Room", true, false)
	if room == null:
		check(false, "%s has no room behind it — it is a flat rectangle with widgets on it" % label)
		return
	var siblings: int = room.get_parent().get_child_count()
	if room.get_index() > 1:
		check(false, "%s draws its room at position %d of %d — it is over the screen, not behind it"
			% [label, room.get_index(), siblings])


## NOTHING WEARS GODOT'S DEFAULT THEME.
##
## The game is a drawn parlour, and Godot's stock Button is a grey slab with
## square-ish corners and no relationship to anything else on screen. Every
## Button and LineEdit goes through UIKit.style_button() / style_field()
## instead — and the way that stops being true is not a decision anyone makes,
## it is somebody writing `Button.new()` on a new screen because that is what
## the engine's documentation says. Two already existed when this was written
## (the run header's chips and the keybind rows) and both looked wrong.
##
## Called from _check_focus(), so every scene the sweep visits is checked,
## including ones added later.
func _check_styled(label: String, instance: Node) -> void:
	for node in _all_of(instance, []):
		# CheckButton and CheckBox are exempt: what they look like IS the
		# toggle graphic, and a panel behind one reads as a button that also
		# happens to have a switch on it.
		if node is CheckBox or node is CheckButton:
			continue
		if node is Button and not (node as Button).has_theme_stylebox_override("normal"):
			check(false, "%s has an unstyled Button ('%s') — it is wearing Godot's grey default"
				% [label, (node as Button).text])
			return
		if node is LineEdit and not (node as LineEdit).has_theme_stylebox_override("normal"):
			check(false, "%s has an unstyled LineEdit — it is wearing Godot's grey default" % label)
			return


## A PICTURE ON A THING TO PRESS LETS THE PRESS THROUGH. A bare Control keeps the mouse
## to itself, so a press on somebody's face at the door did nothing at all, by mouse or
## by finger: only the strip with their name under it let them in.
func _check_presses(label: String, instance: Node) -> void:
	for node in _all_of(instance, []):
		if not (node is PanelContainer and (node as Control).focus_mode == Control.FOCUS_ALL):
			continue
		for inside in _all_of(node, []):
			if inside != node and inside is Control and not inside is BaseButton \
					and (inside as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
				check(false, "%s: '%s' on '%s' keeps the press to itself" % [label, inside.name, _text_of(node).strip_edges().left(40)])


func _all_of(node: Node, out: Array) -> Array:
	out.append(node)
	for child in node.get_children():
		_all_of(child, out)
	return out


## The in-run SETTINGS chip has to remember which screen to come back to,
## or a player who opens settings mid-run gets dumped at the main menu with
## their run still live but unreachable. Checks the handoff Nav does, rather
## than the scene swap itself (which is deferred to idle and so isn't
## observable from inside the frame that triggers it).
## THE CREDITS SAY WHERE THE LOG IS, AND IT IS THERE. A player with a bug has
## nothing to send unless a screen tells them where to look; OPEN.md carried
## "nothing on screen tells them where it is" until this. Both directions: with
## file logging on (the default, and this very run is writing one) the folder
## the credits name exists and holds a .log; with it off, the section goes,
## rather than pointing at a file that will never be written.
func _test_the_way_out_is_behind_the_menu() -> void:
	run.state = run.fresh("menu")
	run.pick_reader(0)
	run.take_pick(0)
	var map: Node = load("res://scenes/Map.tscn").instantiate()
	root.add_child(map)
	await process_frame
	var header: GDScript = load("res://scenes/RunHeader.gd")
	var doors: Array = map.find_children("*", "Button", true, false).filter(func(b): return b.is_in_group("way_out"))
	check(doors.size() == 1, "one door, %d found" % doors.size())
	doors[0].pressed.emit()
	await process_frame
	var said: Array = header.open_overlay(map).find_children("*", "Button", true, false).map(func(b): return b.text)
	for word in ["RULES", "SETTINGS", "LEAVE THE TABLE"]:
		check(said.has(word), "the menu should offer %s, says %s" % [word, said])
	var rules: Button = header.open_overlay(map).find_children("*", "Button", true, false).filter(func(b): return b.text == "RULES")[0]
	rules.pressed.emit()
	await process_frame
	var layers: Array = map.get_children().filter(func(c): return c.is_in_group(header.OVERLAY_GROUP) and not c.is_queued_for_deletion())
	check(layers.size() == 1 and _text_of(layers[0]).contains("HOW TO PLAY"), "RULES should open the rules in its place")
	map.queue_free()
	await process_frame
	done()


## The result was the one screen of a run without its bar, and had THE MENU as a second
## button as big as the way on.
func _test_the_result_has_the_bar_of_a_run_and_one_way_on() -> void:
	run.state = run.fresh("result")
	run.pick_reader(0)
	run.take_pick(0)
	run.choose(run.state["options"].find_custom(func(o): return o.has("sitter")))
	run.state["f"]["hp"] = run.state["f"]["max"]
	run.win(run.state["f"])
	var page: Node = load("res://scenes/ResultScreen.tscn").instantiate()
	root.add_child(page)
	await process_frame
	var words: Array = page.find_children("*", "Button", true, false).map(func(b): return b.text)
	check(words.has("MENU") and not words.has("THE MENU") and words.size() == 4, "DECK, MARKS, MENU and the way on, found %s" % [words])
	page.queue_free()
	await process_frame
	done()


## A MARK FOR SALE is shown on a hand, and the Minitel is ready for the code.
func _test_a_mark_is_shown_worn_and_the_number_is_dialled() -> void:
	run.state = run.fresh("worn")
	run.pick_reader(0)
	run.take_pick(0)
	run.state["pick"] = {"kind": "x", "opts": content.marks.slice(0, 3).map(func(m): return {"kind": "RING", "mark": m})}
	run.state["screen"] = "pick"
	var page: Node = load("res://scenes/PickScreen.tscn").instantiate()
	root.add_child(page)
	await process_frame
	var shown: Array = page.find_children("OnAHand", "Control", true, false)
	check(shown.size() == 3, "three marks, three hands, found %d" % shown.size())
	for i in shown.size():
		check(shown[i].get_child(0).marks[0]["n"] == content.marks[i]["n"], "each hand should wear its own mark")
	page.queue_free()
	var tube: Node = load("res://scenes/MinitelScreen.tscn").instantiate()
	root.add_child(tube)
	await process_frame
	await process_frame
	check(tube._prefix_field.text == "3615" and root.gui_get_focus_owner() == tube._code_field, "the number should be dialled and the code waiting")
	tube.queue_free()
	await process_frame
	done()


## EVERY RING IS A DIFFERENT RING, and the bird on the thumb is not behind one: six gold
## bands, and a picture nobody could see.
func _test_no_two_rings_are_alike() -> void:
	var TableScript := load("res://scenes/Table.gd")
	var seen := {}
	for m in content.marks + content.relics:
		if m["kind"] != "RING":
			continue
		check(TableScript.RINGS.has(m["n"]), "'%s' has no look of its own" % m["n"])
		var look: Dictionary = TableScript.ring_look(m)
		for part in ["metal", "set"]:
			var key := "%s %s" % [part, look[part]]
			check(not seen.has(key), "'%s' and '%s' have the same %s" % [m["n"], seen.get(key, ""), part])
			seen[key] = m["n"]
	var h := 120.0
	var worn: Array = [{"kind": "RING", "on": "thumb", "n": "a"}, {"kind": "TATTOO", "on": "thumb", "n": "b"}, {"kind": "RING", "on": "thumb", "n": "c"}]
	var hand: Dictionary = TableScript.hand_parts(Vector2(300, h), h, 1.0, 1.0)
	var places: Array = TableScript.mark_places(worn, hand["palm"], hand["fingers"], h, 1.0, hand["thumb"])
	var ink: Vector2 = places[1]["at"]
	for i in [0, 2]:
		# Half of the picture, and half of the band.
		var room: float = (TableScript.MARK_ART_SIZE["thumb"] * 0.5 + 0.02) * h
		check(ink.distance_to(places[i]["at"]) > room, "ring %d lies on the ink of the thumb: %s from it, wants %s" % [i, ink.distance_to(places[i]["at"]), room])
	done()


## With everything on at once no picture on a hand lies on another: the sailor's anchor was
## drawn over the flame, and the thread over the tide.
func _test_the_ink_on_a_hand_can_be_told_apart() -> void:
	var TableScript := load("res://scenes/Table.gd")
	var h := 120.0
	var by_hand := {}
	for p in TableScript.worn(Vector2(900, h), content.marks + content.relics):
		if p["place"] in ["back", "wrist"] and p["kind"] != "RING":
			by_hand.get_or_add(p["hand"], []).append(p)
	check(by_hand.size() == 2, "both hands should have ink on them")
	for hand in by_hand:
		var on: Array = by_hand[hand]
		for i in on.size():
			for j in i:
				check(on[i]["at"].distance_to(on[j]["at"]) > 0.08 * h, "'%s' lies on '%s'" % [on[i]["n"], on[j]["n"]])
	done()


## ONE CLICK LOOKS AND TWO TAKE, and so does Enter: a click on the way to reading what a
## thing does bought it.
func _test_a_click_does_not_buy() -> void:
	for way in ["two clicks", "enter", "the button"]:
		run.state = run.fresh("click")
		run.pick_reader(0)
		run.take_pick(0)
		run.state["coin"] = 60
		run.state["pick"] = run.build_shop()
		run.state["screen"] = "pick"
		var page: Control = load("res://scenes/PickScreen.tscn").instantiate()
		root.add_child(page)
		for k in 3:
			await process_frame
		var second: Control = page._tiles[1]
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		second.gui_input.emit(click)
		check(int(run.state["coin"]) == 60, "one click bought it")
		for face: Control in page.find_children("Stand", "Control", true, false):
			var tip: Control = root.get_node("Tips").speaker(face.get_child(0))
			check(tip == null or page._tiles.has(tip), "a card's tip says again what the plate says")
		check(page._on == 1, "and it should be the one that is looked at, that is %d" % page._on)
		check(page._told.get_child(1).modulate.a == 1.0 and page._told.get_child(0).modulate.a == 0.0, "and the one that is told about")
		match way:
			"two clicks":
				click.double_click = true
				second.gui_input.emit(click)
			"enter":
				var key := InputEventAction.new()
				key.action = "ui_accept"
				key.pressed = true
				second.gui_input.emit(key)
			"the button":
				page.find_child("Go", true, false).pressed.emit()
		check(int(run.state["coin"]) < 60, "%s should have taken it" % way)
		page.queue_free()
		await process_frame
	done()


func _test_the_credits_say_where_the_log_is() -> void:
	var version: Node = root.get_node("Version")
	var i18n: Node = root.get_node("I18n")
	var key := "debug/file_logging/enable_file_logging.pc"
	var was = ProjectSettings.get_setting(key)

	var folder := _log_folder_in_the_credits(version, i18n)
	check(folder != "", "the credits should have a section saying where the log is")
	if folder != "":
		check(DirAccess.dir_exists_absolute(folder), "the credits name %s, which does not exist" % folder)
		var logs := Array(DirAccess.get_files_at(folder)).filter(func(f): return str(f).ends_with(".log"))
		check(not logs.is_empty(), "the folder the credits name, %s, holds no .log" % folder)

	ProjectSettings.set_setting(key, false)
	check(_log_folder_in_the_credits(version, i18n) == "",
		"with file logging off, the credits should not point at a log that is never written")
	ProjectSettings.set_setting(key, was)
	done()


func _log_folder_in_the_credits(version: Node, i18n: Node) -> String:
	for block in version.credits():
		if str(block[0]) == i18n.t("IF SOMETHING GOES WRONG"):
			for line in block[1]:
				if str(line).begins_with("· "):
					return str(line).substr(2)
	return ""


func _test_settings_return_path() -> void:
	var nav: Node = root.get_node("Nav")
	nav.settings_return_scene = ""
	nav.goto_settings("res://scenes/Map.tscn")
	if nav.settings_return_scene != "res://scenes/Map.tscn":
		check(false, "Nav should record the return scene, got '%s'" % nav.settings_return_scene)
	else:
		print("--- settings return path OK ---")
	nav.settings_return_scene = ""
	done()


func _visit(label: String, setup: Callable) -> void:
	print("--- BEGIN ", label, " ---")
	setup.call()
	var scene_path: String = Nav.SCENES.get(run.state["screen"], "res://scenes/MainMenu.tscn")
	if run.state["screen"] == "read" and not run.state.get("res", {}).is_empty():
		scene_path = "res://scenes/ResultScreen.tscn"
	var packed: PackedScene = load(scene_path)
	var instance: Node = packed.instantiate()
	root.add_child(instance)
	await process_frame
	# focus_first() defers a frame, so give it one more before looking.
	await process_frame
	_check_focus(label, instance)
	# Only the screens a RUN can be on, which is what _visit builds. The menus
	# _visit_scene reaches are what a way out leads TO, and each has its own BACK.
	_check_way_out(label, instance)
	instance.queue_free()
	await process_frame
	print("--- END ", label, " (", scene_path, ") ---")


## WHERE A PAD IS LEFT when nothing in the hand can be paid for: on READ IT. It was
## the first button on the screen, so Confirm opened the deck.
func _test_out_of_energy_is_on_read_it() -> void:
	run.state = run.fresh()
	run.pick_reader(0)
	run.start_fight({"sitter": content.sitters[0], "quirk": content.signs[3], "kind": "normal"})
	var f: Dictionary = run.state["f"]
	f["cross"] = [f["hand"].pop_back()]
	f["energy"] = 0
	for c in f["hand"]:
		c["cost"] = 1
	# Whatever screen the test before left closing has let go by then.
	for i in 3:
		await process_frame
	var reading: Node = load("res://scenes/Reading.tscn").instantiate()
	root.add_child(reading)
	await process_frame
	await process_frame
	var on: Control = reading.get_viewport().gui_get_focus_owner()
	check(on is Button and on.text == root.get_node("I18n").t("READ IT"), "with no energy left the highlight is on %s" % (on.text if on is Button else on))
	reading.queue_free()
	# And with the whole hand laid, when there is no card at all: it was on DECK.
	f["cross"] += f["hand"]
	f["hand"] = []
	for i in 3:
		await process_frame
	reading = load("res://scenes/Reading.tscn").instantiate()
	root.add_child(reading)
	await process_frame
	await process_frame
	on = reading.get_viewport().gui_get_focus_owner()
	check(on is Button and on.text == root.get_node("I18n").t("READ IT"), "with the whole hand laid the highlight is on %s" % (on.text if on is Button else on))
	reading.queue_free()
	await process_frame
	done()


## WHAT THE ROAD PROMISES IS WHAT THE TABLE GIVES: readings counted once, job and
## rings included, and a wall announced only by somebody who puts one up.
func _test_the_road_tells_the_truth() -> void:
	run.state = run.fresh()
	run.pick_reader(0)
	for s in content.sitters:
		for quirk in content.signs:
			run.start_fight({"sitter": s, "quirk": quirk, "kind": "normal"})
			check(run.readings_for(s) == run.state["f"]["turns"], "%s: %d on the road, %d at the table" % [s["name"], run.readings_for(s), run.state["f"]["turns"]])
	var map: Node = load("res://scenes/Map.gd").new()
	for quirk in content.signs:
		var row: Control = map._about({"kind": "sitter", "sitter": content.sitters[0], "quirk": quirk})
		var text: String = " ".join(row.find_children("*", "Label", true, false).map(func(l): return l.text))
		check(("wall " in text.get_slice("readings", 1).left(14)) == (quirk["fx"] in ["shield", "tide"]), "%s: %s" % [quirk["k"], text])
		row.free()
	map.free()
	done()


## Asked twice, on the same button. The question put the highlight on CONTINUE, and
## the second press went back into the evening it was asked to end.
func _test_the_question_stays_under_the_finger() -> void:
	run.state = run.fresh()
	run.pick_reader(0)
	root.get_node("Save").flush()
	var menu: Node = load("res://scenes/MainMenu.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	menu._begin()
	await process_frame
	await process_frame
	var on: Control = menu.get_viewport().gui_get_focus_owner()
	check(on is Button and on.text == menu._begin_label(), "asked to end the run, the highlight is on %s" % (on.text if on is Button else on))
	menu.queue_free()
	root.get_node("Save").clear()
	await process_frame
	done()


## They breathe, and with animations off they are a picture again.
func _test_the_sitter_breathes() -> void:
	var speed = settings_value("animation_scale")
	var picture := ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGB8))
	for scale: float in [1.0, 0.0]:
		root.get_node("Settings").set_value("animation_scale", scale)
		var port: Control = load("res://scenes/UIKit.gd").sitter_portrait_art("fire", 0.5, picture)
		var mat: ShaderMaterial = (port.get_child(0) as TextureRect).material
		check(mat != null and mat.get_shader_parameter("alive") == scale, "at animation speed %s they should be %s" % [scale, "alive" if scale > 0.0 else "still"])
		port.free()
	root.get_node("Settings").set_value("animation_scale", speed)
	done()


func settings_value(key: String) -> Variant:
	return root.get_node("Settings").get_value(key)


## WHAT THE STRIP SAYS IS ALL THERE, OVER THE CARD, for every card there is. Its longest
## sentences wrapped, and each of those was a black panel as tall as the window.
func _test_the_strip_is_as_tall_as_its_words() -> void:
	var content: Node = root.get_node("Content")
	var kit := load("res://scenes/UIKit.gd")
	run.state = run.fresh("strip")
	run.pick_reader(0)
	run.take_pick(0)
	run.choose(run.state["options"].find_custom(func(o): return o.has("sitter")))
	var cards: Array = content.registries.keys().filter(func(k): return str(k).begins_with("cards")).reduce(
		func(all, k): return all + Array(content.registries[k]), [])
	check(cards.size() > 40, "should have the cards to look at, has %d" % cards.size())
	var wrapped := 0
	for i in range(0, cards.size(), 5):
		var hand: Array = []
		for c: Dictionary in cards.slice(i, i + 5):
			var one := c.duplicate(true)
			one["uid"] = "strip%d" % hand.size()
			hand.append(one)
		run.state["f"]["hand"] = hand
		var screen: Node = load("res://scenes/Reading.tscn").instantiate()
		root.add_child(screen)
		for k in 3:
			await process_frame
		var strip: Control = screen.find_child("Strip", true, false)
		var label: Label = strip.get_child(0)
		for face: Control in screen._faces.values():
			face.focus_entered.emit()
			await process_frame
			var lines := label.text.split("\n")
			check(" ".join(lines) == str(face.get_meta("line")).replace("\n", " "), "the strip lost words of: %s" % face.get_meta("line"))
			check(strip.size.y <= lines.size() * 34.0 * kit.text_scale + 24.0, "the strip is %d tall for %d line(s): %s" % [strip.size.y, lines.size(), label.text])
			check(strip.size.x <= 720.0 * kit.text_scale, "the strip is %d wide: %s" % [strip.size.x, label.text])
		# And one nobody has written yet, too long for a line: every card's own fits on one.
		var long := "Restores 3 more for every other thing of the same kind already said in this reading, and as much again if it closes."
		screen._say_over(label, screen._faces.values()[0], long)
		await process_frame
		wrapped += int(label.text.contains("\n"))
		check(label.text.replace("\n", " ") == long, "the strip lost words of a long line: %s" % label.text)
		check(strip.size.x <= 720.0 * kit.text_scale, "a long line makes the strip %d wide" % strip.size.x)
		screen.free()
	check(wrapped > 0, "nothing needed a second line, so this looked at nothing")
	done()


## ESCAPE GOES BACK WITHOUT A FAULT. Six screens left first and said the key was dealt
## with after, by which time they had no viewport to say it to.
func _test_escape_leaves_a_screen_cleanly() -> void:
	run.state = run.fresh("escape")
	for path in ["SettingsMenu", "HowToPlay", "Records", "Credits", "ModsScreen", "MinitelScreen"]:
		var screen: Node = load("res://scenes/%s.tscn" % path).instantiate()
		root.add_child(screen)
		current_scene = screen
		for k in 3:
			await process_frame
		if screen.has_method("finish_printing"):
			screen.finish_printing()
		var key := InputEventAction.new()
		key.action = "ui_cancel"
		key.pressed = true
		# The fault is an engine error, which fails the run by itself.
		root.push_input(key)
		for k in 3:
			await process_frame
		check(current_scene != null and current_scene.scene_file_path != "res://scenes/%s.tscn" % path, "Escape does not leave %s" % path)
		if current_scene != null:
			current_scene.free()
	done()


## A rule read out in full is a sentence, and stays on the middle of the cloth.
func _test_a_rule_read_out_stays_in_the_middle() -> void:
	var settings: Node = root.get_node("Settings")
	var was: float = float(settings.get_value("animation_scale"))
	settings.set_value("animation_scale", 1.0)
	var restore_size: Vector2i = root.size
	root.size = Vector2i(1280, 720)
	_lay_a_reading()
	var reading: Control = load("res://scenes/Reading.tscn").instantiate()
	root.add_child(reading)
	await process_frame
	reading._read_it()
	var why: Label = reading.find_child("Reveal", true, false).get_child(1)
	why.text = "It reads as the element they answer to, and so on to the end. What you say next restores 5 more than it would have."
	for k in 2:
		await process_frame
	check(absf(why.get_global_rect().get_center().x - reading.size.x * 0.5) < 2.0, "the rule is centred on %.0f of %.0f" % [why.get_global_rect().get_center().x, reading.size.x])
	reading.queue_free()
	await process_frame
	root.size = restore_size
	settings.set_value("animation_scale", was)
	done()


## THE HANDS HOLD THE HAND THAT IS COMING. A card being turned over is a line for a moment,
## and the span was measured on the line.
func _test_the_hands_do_not_close_on_a_card_turning_over() -> void:
	var restore_size: Vector2i = root.size
	root.size = Vector2i(1280, 720)
	run.state = run.fresh("span")
	run.pick_reader(0)
	run.take_pick(0)
	run.choose(run.state["options"].find_custom(func(o): return o.has("sitter")))
	var reading: Control = load("res://scenes/Reading.tscn").instantiate()
	root.add_child(reading)
	for k in 5:
		await process_frame
	var cards: Array = reading._faces.values()
	for c: Control in cards:
		c.scale = Vector2.ONE
	var open: Vector2 = reading._span_of(cards, reading)
	for c: Control in cards:
		c.scale = Vector2(0.02, 1.0)
	var turning: Vector2 = reading._span_of(cards, reading)
	check(open.distance_to(turning) < 2.0, "the hands hold %s, and %s while the cards turn" % [open, turning])
	# And no bar down the side of them, whatever the row comes to.
	var fan: Control = cards[0].get_parent()
	var at: Node = fan
	while not at is ScrollContainer:
		at = at.get_parent()
	check((at as ScrollContainer).vertical_scroll_mode == ScrollContainer.SCROLL_MODE_SHOW_NEVER, "the hand can put a scroll bar on the table")
	reading.queue_free()
	await process_frame
	root.size = restore_size
	done()


## THE WORDS OF THE CARD IN HAND ARE CLEAR OF WHAT IS SAID ALREADY, and of what it pays.
func _test_the_strip_is_clear_of_the_sum() -> void:
	var settings: Node = root.get_node("Settings")
	var tongue: Variant = settings.get_value("locale")
	settings.set_value("locale", "fr")
	var restore_size: Vector2i = root.size
	root.size = Vector2i(1280, 720)
	run.state = run.fresh("sum")
	run.pick_reader(0)
	run.take_pick(0)
	run.choose(run.state["options"].find_custom(func(o): return o.has("sitter")))
	var f: Dictionary = run.state["f"]
	f["energy"] = 9
	for k in 10:
		var c: Dictionary = f["hand"][0].duplicate(true)
		c["uid"] = "laid%d" % k
		f["cross"].append(c)
	var cards: Array = content.registries.keys().filter(func(k): return str(k).begins_with("cards")).reduce(
		func(all, k): return all + Array(content.registries[k]), [])
	for i in range(0, cards.size(), 5):
		f["hand"] = cards.slice(i, i + 5).map(func(c): return c.duplicate(true))
		for k in f["hand"].size():
			f["hand"][k]["uid"] = "sum%d" % k
		var reading: Node = load("res://scenes/Reading.tscn").instantiate()
		root.add_child(reading)
		for k in 3:
			await process_frame
		var strip: Control = reading.find_child("Strip", true, false)
		var said: Control = reading.find_child("Said", true, false)
		check(reading._chips.size() == 10, "ten are laid, and %d are written down" % reading._chips.size())
		for face: Control in reading._faces.values():
			face.focus_entered.emit()
			await process_frame
			check(not strip.get_global_rect().intersects(said.get_global_rect()), "the strip at %s is over what was said at %s: %s" % [strip.get_global_rect(), said.get_global_rect(), strip.get_child(0).text])
		reading.free()
	root.size = restore_size
	settings.set_value("locale", tongue)
	done()


## THE NUMBER STANDS WHERE NOTHING ELSE DOES, and says why like a sentence: it was on the
## tablecloth, and half of its reason was in capitals.
func _test_the_count_stands_clear() -> void:
	var settings: Node = root.get_node("Settings")
	var was: float = float(settings.get_value("animation_scale"))
	settings.set_value("animation_scale", 1.0)
	var restore_size: Vector2i = root.size
	root.size = Vector2i(1280, 720)
	_lay_a_reading()
	var reading: Control = load("res://scenes/Reading.tscn").instantiate()
	root.add_child(reading)
	for k in 4:
		await process_frame
	reading._read_it()
	var sum: Label = reading.find_child("Reveal", true, false).get_child(0)
	var Table := load("res://scenes/Table.gd")
	for spot: String in Table.layout()["spots"]:
		for thing: String in Table.layout()["sprites"]:
			var there: Rect2 = Table.sprite_rect(thing, Table.layout()["spots"][spot], reading.size)
			if spot in ["middle", "left", "their_side"] and there.size.y < 150.0:
				check(not there.grow(-6.0).intersects(Rect2(sum.position, sum.size)), "%s at '%s' is under the number" % [thing, spot])
	for link in ["open", "same", "turn", "close", "break", "flat"]:
		for note in ["", "opens", "opens · past denial"]:
			var why: String = reading._why_of({"link": link, "note": note})
			check(why == "" or (why.left(1) == why.left(1).to_upper() and why.substr(1) == why.substr(1).to_lower()), "a reason in two ways of writing: %s" % why)
	reading.queue_free()
	await process_frame
	root.size = restore_size
	settings.set_value("animation_scale", was)
	done()


## What a card on offer says is on the plate under it, what its words mean with it: as a
## tip that lay over the question being asked.
func _test_an_offer_has_no_tip_over_the_question() -> void:
	var restore_size: Vector2i = root.size
	root.size = Vector2i(1280, 720)
	_lay_a_reading()
	run.state["pick"] = run.build_reward(run.state["f"])
	for o: Dictionary in run.state["pick"]["opts"]:
		if o.has("card"):
			o["card"]["exhaust"] = true
	var page: Control = load("res://scenes/PickScreen.tscn").instantiate()
	root.add_child(page)
	for k in 4:
		await process_frame
	var tips: Node = root.get_node("Tips")
	for tile: Control in page._tiles:
		check(tips.speaker(tile) == null, "an offer still puts up a tip")
	var kit := load("res://scenes/UIKit.gd")
	var means: String = kit.card_keyword_tooltip(run.state["pick"]["opts"][0]["card"]).split("\n\n")[0]
	check(means != "" and page._told.find_children("*", "Label", true, false).any(func(l): return l.text == means), "and the plate does not say what its words mean")
	page.queue_free()
	await process_frame
	root.size = restore_size
	done()


## WHO YOU END UP AS IS NOT BROKEN IN THE MIDDLE OF A WORD: l'arrière- and salle.
func _test_a_title_is_not_broken_at_a_hyphen() -> void:
	var kit := load("res://scenes/UIKit.gd")
	var l: Label = kit.block(kit.unbroken("Vous êtes toujours celle de l'arrière-salle"), 25, Color.WHITE)
	root.add_child(l)
	for wide in range(200, 700, 20):
		l.custom_minimum_size.x = wide
		l.size = Vector2(wide, 0)
		await process_frame
		# A line that ends in a hyphen ends where the next begins with "salle".
		var at := l.text.find("salle")
		check(l.get_character_bounds(at).position.y == l.get_character_bounds(at - 4).position.y, "broken at the hyphen at %d wide" % wide)
	l.queue_free()
	var page := FileAccess.get_file_as_string("res://scenes/RunOver.gd")
	check(page.contains("UIKit.unbroken(UIKit.tr_line(over.get(\"title\")))"), "the last page does not ask for it")
	done()
