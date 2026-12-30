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
		await process_frame
		var from: float = s._head.rotation
		s._blink = 0.0
		for i in 12:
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


## Somebody nobody has drawn is a portrait at the table, not an empty chair.
func _test_a_stranger_still_has_a_face() -> void:
	var s := _seat({"name": "Nobody You Know", "role": "NOBODY", "p": "they", "el": "air"}, 0.0, 0.0)
	await process_frame
	check(s.get_node_or_null("Framed") != null and s.get_node("Framed").size.y > 100.0, "a sitter with no pieces should be there as a portrait")
	s.get_parent().queue_free()
	await process_frame
	done()
