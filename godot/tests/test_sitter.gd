extends "res://tests/harness.gd"
## Whoever sits across the table: all of them in pieces, at every mood, behind the
## cloth and in front of the wall; alive while motion is on and still when it is off;
## and the friend's drawing, or a mod's, over all of it.

const SCREEN := Vector2(1280, 720)
var settings: Node
var scale_before


func setup() -> void:
	settings = root.get_node("Settings")
	scale_before = settings.get_value("animation_scale")
	root.size = Vector2i(SCREEN)


func teardown() -> void:
	settings.set_value("animation_scale", scale_before)


func _seat(who: Dictionary, was: float, now: float) -> Control:
	var room := Control.new()
	room.size = SCREEN
	root.add_child(room)
	var s: Control = load("res://scenes/Sitter.gd").new()
	s.sitter = who
	s.was = was
	s.ratio = now
	room.add_child(s)
	return s


func _test_everybody_is_in_pieces() -> void:
	var art: Node = root.get_node("Art")
	for who in root.get_node("Content").sitters:
		var seen := {}
		for ratio in [0.0, 0.5, 1.0]:
			for piece in ["head", "lids"]:
				var t: Texture2D = art.sitter_piece(who, piece, ratio)
				check(t != null, "%s has no %s at %s" % [who["name"], piece, ratio])
				seen[t] = true
		check(art.sitter_piece(who, "body") != null, "%s has no body" % who["name"])
		check(seen.size() == 6, "%s should have six faces, has %d: a mood that shows another one's never changes" % [who["name"], seen.size()])
	done()


func _test_they_sit_behind_the_table() -> void:
	settings.set_value("animation_scale", 0.0)
	var table: GDScript = load("res://scenes/Table.gd")
	var edge: float = SCREEN.y * float(table.layout()["table_far"])
	for who in root.get_node("Content").sitters:
		var s := _seat(who, 0.0, 0.0)
		await process_frame
		check(s._puppet.position == Vector2.ZERO and s._puppet.visible, "%s should be in the chair, with motion off" % who["name"])
		check(s.size.x > 1000.0 and absf(s.get_global_rect().end.y - edge) < 1.0 and s.clip_contents, "%s should stop at the cloth, at %s: %s" % [who["name"], edge, s.get_global_rect()])
		var image: Image = s._head.texture.get_image()
		if image.is_compressed():
			image.decompress()
		var used := image.get_used_rect()
		var k: float = s._head.size.y / image.get_height()
		var top: float = s._head.position.y + used.position.y * k
		var face: float = s._head.position.y + s._head.size.y * 0.55
		check(top > 14.0 and face < edge, "%s: the head runs from %d to %d, and has to be between the top of the screen and the table (%d)" % [who["name"], top, face, edge])
		s.get_parent().queue_free()
	await process_frame
	done()


func _test_they_are_alive_and_can_be_still() -> void:
	var who: Dictionary = root.get_node("Content").sitters[0]
	for on in [true, false]:
		settings.set_value("animation_scale", 1.0 if on else 0.0)
		var s := _seat(who, 0.0, 0.0)
		s.look = 1.0
		s._came = -INF    # sat down some time ago
		await process_frame
		var from: float = s._head.rotation
		s._blink = 0.0
		for i in 12:
			if on:
				s._step(0.05)
			else:
				s._process(0.05)
			if i == 0:
				check(s._lids.visible == on and s._head.visible != on, "with motion %s they should %s" % [on, "blink" if on else "keep their eyes open"])
		check((absf(s._head.rotation - from) > 0.01) == on, "with motion %s the head turned by %s toward the card" % [on, s._head.rotation - from])
		s.get_parent().queue_free()
	await process_frame
	done()


func _test_a_reading_that_lands_changes_their_face() -> void:
	settings.set_value("animation_scale", 0.0)
	var art: Node = root.get_node("Art")
	var who: Dictionary = root.get_node("Content").sitters[0]
	var s := _seat(who, 0.1, 0.9)
	await process_frame
	check(s._head.texture == art.sitter_piece(who, "head", 0.9), "they should have the mended face")
	s.get_parent().queue_free()
	await process_frame
	done()


## THEY COME IN BY THE DOOR, once. Every action builds the screen again, and somebody who
## walked in at every card would never be sitting down.
func _test_they_come_in_once() -> void:
	settings.set_value("animation_scale", 1.0)
	var feel: Node = root.get_node("Feel")
	feel._seen.clear()
	var who: Dictionary = root.get_node("Content").sitters[1]
	var s := _seat(who, 0.0, 0.0)
	check(s._walk() == Vector2.ONE and s.busy(), "they should start in the doorway, edge-on: %s" % s._walk())
	feel.clock += 0.3
	s._pose()
	check(s.door() > 0.9 and s._puppet.position.x > 100.0 and s._puppet.visible, "a moment later the door is open (%.2f) and they are in it (%s)" % [s.door(), s._puppet.position])
	feel.clock += s.ARRIVE
	s._pose()
	check(s._puppet.position.is_zero_approx() and s.door() == 0.0 and s.presence() == 1.0, "and then they sit, at %s, the door shut and the glow lit" % s._puppet.position)
	var again := _seat(who, 0.0, 0.0)
	check(not again.busy() and again._puppet.position.is_zero_approx(), "the next screen of the same visit should find them sitting")
	s.get_parent().free()
	again.get_parent().free()
	done()


## A READING LANDS ACROSS TWO SCREENS: the one it was read on, where they shut their
## eyes, and the next, where they open them. Between the two they must stay shut.
func _test_a_reading_lands_across_two_screens() -> void:
	settings.set_value("animation_scale", 1.0)
	var feel: Node = root.get_node("Feel")
	var art: Node = root.get_node("Art")
	var who: Dictionary = root.get_node("Content").sitters[0]
	feel._when.clear()
	feel.first_time("sat", "%s@%s" % [who["name"], root.get_node("Run").visit()])
	var s := _seat(who, 0.1, 0.1)
	s._came = -INF
	feel.play("reading_resolve")
	feel.clock += 0.2
	s._process(0.2)
	s._pose()
	check(s._lids.visible, "their eyes should shut on a reading that lands")
	s.get_parent().free()
	feel.clock += 0.3
	s = _seat(who, 0.1, 0.9)
	s._came = -INF
	s._pose()
	check(s._lids.visible and s._light.visible, "still shut on the next screen, and light on its way down the crack")
	check(s.mended() > 0.1 and s.mended() < 0.9, "the glow opens as it lands, not before: %.2f" % s.mended())
	feel.clock += 0.6
	s._shut = 0.0
	s._pose()
	check(s._head.visible and s._head.texture == art.sitter_piece(who, "head", 0.9), "and they open them with the face it made")
	feel.clock += 2.0
	s._pose()
	check(not s._light.visible and not s.busy(), "and then it is over")
	s.get_parent().free()
	done()


## AND ONCE. What a reading moved stays said until the next card is laid, so a screen built
## again with nothing done in between (back from the Minitel, the settings) had them shut
## their eyes on it a second time.
func _test_a_reading_lands_once() -> void:
	settings.set_value("animation_scale", 1.0)
	var feel: Node = root.get_node("Feel")
	var who: Dictionary = root.get_node("Content").sitters[0]
	for heard in [true, false]:
		feel._seen.clear()
		feel._when.clear()
		if heard:
			feel.play("reading_resolve")
			feel.clock += 0.2
		var s := _seat(who, 0.1, 0.9)
		check(s._ago(s._landed) < s.REACHED, "the reading should land on the first screen after it")
		s.get_parent().free()
		feel.clock += 30.0
		s = _seat(who, 0.1, 0.9)
		check(s._ago(s._landed) > s.REACHED, "and not again on the same screen built later (heard: %s)" % heard)
		s.get_parent().free()
	done()


## THE SAME SEED TYPED AGAIN is another evening: the header offers it for exactly that. The
## first caller is the same person at the same hour, and they come in by the door again.
func _test_the_same_seed_is_another_evening() -> void:
	settings.set_value("animation_scale", 1.0)
	var feel: Node = root.get_node("Feel")
	var run: Node = root.get_node("Run")
	var before: Dictionary = run.state
	var who: Dictionary = root.get_node("Content").sitters[1]
	feel._seen.clear()
	for time in ["first", "second"]:
		run.state = run.fresh("again")
		for screen in 2:
			var s := _seat(who, 0.0, 0.0)
			check(s.busy() == (screen == 0), "the %s evening, screen %d: they are %s" % [time, screen, "coming in" if s.busy() else "sitting"])
			s.get_parent().free()
			feel.clock += 30.0
	# And the reading's own memory: rules read and put away, cards already dealt.
	run.state = run.fresh("again")
	run.pick_reader(0)
	run.take_pick(0)
	var keys := []
	for time in 2:
		keys.append([run.visit()])
		var reading: Control = load("res://scenes/Reading.gd").new()
		keys[-1].append(reading._deal_key())
		reading.free()
		var st: Dictionary = run.state
		run.fresh("again")
		run.state = st
	check(keys[0][0] != keys[1][0] and keys[0][1] != keys[1][1], "two evenings on one seed are told apart by nothing: %s" % [keys])
	run.state = before
	done()


## Every break somebody has been drawn with, the light can find: art/ink/alive.py.
func _test_the_light_knows_every_crack() -> void:
	for who in root.get_node("Content").sitters:
		var line: PackedVector2Array = load("res://scenes/Sitter.gd")._crack_of(who)
		check(line.size() > 4, "%s has no crack in data/base/cracks.json: run art/ink/alive.py cracks" % who["name"])
		for p in line:
			check(Rect2(0.2, 0.05, 0.6, 0.6).has_point(p), "%s: the crack leaves their face, at %s" % [who["name"], p])
	done()


## THE VISIT IS OVER, and the Room sees them out: mended, or not. Once, and not at all
## when motion is off, when the chair is simply empty.
func _test_they_leave_by_the_door() -> void:
	var feel: Node = root.get_node("Feel")
	var run: Node = root.get_node("Run")
	var before: Dictionary = run.state
	var who: Dictionary = root.get_node("Content").sitters[2]
	var audio: Node = root.get_node("Audio")
	for kind in ["win", "lose"]:
		feel._seen.clear()
		audio.played.clear()
		audio._last_at.clear()
		run.state = run.fresh("goodbye")
		run.state["f"] = {"hp": 0, "_prevHp": 0, "max": 30}
		run.state["res"] = {"kind": kind, "sitter": who}
		settings.set_value("animation_scale", 1.0)
		var room := _room()
		var s: Control = room.get_node_or_null("Sitter")
		check(s != null and s.going == ("home" if kind == "win" else "away"), "%s: they should be there to leave" % kind)
		await process_frame
		check(int(audio.played.get("petals", 0)) == (1 if kind == "win" else 0), "%s: the petals were heard %d times" % [kind, audio.played.get("petals", 0)])
		if s != null:
			var plan: Array = s.HOME if kind == "win" else s.AWAY
			feel.clock += float(plan[0]) + float(plan[1]) * 0.5
			s._pose()
			check(s._puppet.visible and s._puppet.position.x > 20.0, "%s: half way there they are on their way: %s" % [kind, s._puppet.position])
			feel.clock += float(plan[1]) * 0.5 + 0.1
			check(s.door() > 0.5, "%s: the door opens for them: %.2f" % [kind, s.door()])
			feel.clock += 1.0
			s._pose()
			check(not s._puppet.visible and not s.busy() and s.door() == 0.0, "%s: and they are gone, the door shut" % kind)
			check((s.presence() > 0.5) == (kind == "win"), "%s: the glow they leave behind them is %.2f" % [kind, s.presence()])
		room.free()
		room = _room()
		check(room.get_node_or_null("Sitter") == null, "%s: they leave once, not every time the screen is built" % kind)
		room.free()
		feel._seen.clear()
		settings.set_value("animation_scale", 0.0)
		room = _room()
		check(room.get_node_or_null("Sitter") == null, "%s: with motion off the chair is empty" % kind)
		room.free()
	run.state = before
	done()


func _room() -> Control:
	var room: Control = load("res://scenes/Table.gd").background()
	root.add_child(room)
	return room


## Somebody nobody has drawn is a portrait at the table, not an empty chair.
func _test_a_stranger_still_has_a_face() -> void:
	var s := _seat({"name": "Nobody You Know", "role": "NOBODY", "p": "they", "el": "air"}, 0.0, 0.0)
	await process_frame
	check(s.get_node_or_null("Framed") != null and s.get_node("Framed").size.y > 100.0, "a sitter with no pieces should be there as a portrait")
	s.get_parent().queue_free()
	await process_frame
	done()
