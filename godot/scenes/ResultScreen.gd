extends Control

## Loaded by path, not by `class_name` — a bare name does not resolve on a fresh
## clone. See autoload/Content.gd's header for why, and never change these back.
const UIKit := preload("res://scenes/UIKit.gd")
const Table := preload("res://scenes/Table.gd")
const Reading := preload("res://scenes/Reading.gd")
const RunHeader := preload("res://scenes/RunHeader.gd")

## How wide the reading's tally is allowed to be. Wide enough for the longest
## label and its number, narrow enough that they read as one line.
const STAT_WIDTH := 350

## The sitter's pronoun key, for the lines and notes that speak of them.
var _says := "they"


func _ready() -> void:
	var res: Dictionary = Run.state["res"]
	var kind: String = res.get("kind", "")
	var win: bool = kind == "win"
	# ONCE A VISIT: back from the settings they went home again, music and all.
	var now := Feel.first_time("gone_home", Run.visit())
	if now:
		Audio.play("sitter_win" if win else "sitter_lose")

	var root := UIKit.root_control()
	add_child(root)
	# YOUR HANDS, still on the table, with nothing in them now: the reading is
	# over. They open when the person goes home whole and sink when they leave
	# as they came (the `open` and `sink` gestures, started by the moment
	# below). The same band the reading draws them in, so they have not moved.
	var hands: Control = Table.hands(Run.state.get("marks", []),
		func() -> Vector2: return Vector2(root.size.x * 0.34, root.size.x * 0.66), Reading.OPEN_REACH)
	var band := Reading.HAND_SIZE * UIKit.card_scale()
	hands.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hands.offset_top = -band
	root.add_child(hands)
	var m := UIKit.margin(24)
	root.add_child(m)
	var v := UIKit.vbox(14 if not Shape.low() else 5)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.custom_minimum_size.x = UIKit.fit(STAT_WIDTH * UIKit.text_scale, 36)
	# The same bar as every other screen of a run, with the way out in it: this one had
	# THE MENU instead, as big as the way on.
	var page := UIKit.vbox(10)
	m.add_child(page)
	page.add_child(RunHeader.build(self))
	# To the left: they are getting up behind the table, and the door they leave by is
	# to the right of them. It used to be in the middle, with their framed portrait in it.
	var plate := UIKit.on_plate(v)
	plate.name = "Plate"
	plate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	plate.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	page.add_child(plate)

	# FILLED WITH THIS SITTER'S PRONOUN. These lines are about one person by
	# name, and the prototype writes them that way — "SHE PUTS HER COAT ON",
	# "Mme Perrot leaves as she came" (v23 ~2194-2226). The port had rewritten
	# them to need no pronoun ("PUTS THE COAT BACK ON", "leaves as they came" for
	# anybody), which is the author's writing changed, and French could not
	# follow it anyway: the participle agrees. The head is capitals AFTER it is
	# filled, as the prototype's .toUpperCase() is.
	var sitter: Dictionary = res.get("sitter", {})
	_says = str(sitter.get("p", "they"))
	var says := _says
	var head := UIKit.block(I18n.fill(UIKit.tr_line(res.get("head")), says).to_upper(), 15, UIKit.GREEN if win else UIKit.RED)
	v.add_child(head)
	# A beat later, not now: the head has no place on screen until it has been
	# laid out, and the burst is centred on it.
	if now:
		Feel.play_later(0.05, "sitter_win" if win else "sitter_lose", head)
	v.add_child(UIKit.block(I18n.fill(UIKit.tr_line(res.get("title")), says), 27 if not Shape.low() else 19, UIKit.INK))
	var said_field: String = "win" if win else "fail"
	v.add_child(UIKit.block(
		I18n.sitter_field(sitter, said_field) if not sitter.is_empty() else res.get("said", ""),
		13, UIKit.DIM))

	# A COLUMN, not the window. These rows were EXPAND_FILL, so on a 1280 screen
	# "Composure" sat at the far left and "36 / 36" at the far right, eleven
	# hundred pixels away with the teacup and the Minitel drawn between them —
	# a pair of numbers nobody can read as a pair, half of it over the artwork.
	var stats := UIKit.vbox(4 if not Shape.low() else 1)
	# BEGIN, not CENTER: everything else on this screen starts at the left
	# margin, and a tally floating in the middle of the table reads as a
	# different screen from the sentence above it.
	stats.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	stats.custom_minimum_size.x = UIKit.fit(STAT_WIDTH * UIKit.text_scale, 36)
	v.add_child(stats)
	for line in res.get("lines", []):
		var row := UIKit.hbox(12)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var left := UIKit.label(UIKit.tr_line(line["left"]), 13, UIKit.DIM)
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(left)
		var right := UIKit.label(_right_text(line), 13, UIKit.GOLD)
		# On a phone the name of what they left you and the words after it made the plate
		# as wide as half the screen, over the face of the person going home whole.
		if Shape.low() and left.get_combined_minimum_size().x + right.get_combined_minimum_size().x + 12.0 > stats.custom_minimum_size.x:
			right.text = _right_text({"right": line.get("right", "")})
		right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(right)
		stats.add_child(row)

	var next := UIKit.button(UIKit.tr_line(res.get("cta")), _continue)
	UIKit.style_primary(next)
	v.add_child(next)
	UIKit.focus_first(next)


## Nothing to choose here: a code found may be shown (Slips.gd).
func quiet() -> bool:
	return true


func _unhandled_input(event: InputEvent) -> void:
	if RunHeader.handle_shortcut(event, self):
		get_viewport().set_input_as_handled()


func _continue() -> void:
	Run.after_res()
	Nav.goto_for_state()


## A line's right side is usually a bare value (a number or a name, which
## must NOT be translated), but may also use the [format_key, args]
## convention when the value needs a word attached to it ("%s cards"), and
## may carry a separate translated `note` clause appended after an em-dash.
func _right_text(line: Dictionary) -> String:
	var raw = line.get("right", "")
	var value: String = UIKit.tr_line(raw) if raw is Array or raw is Dictionary else str(raw)
	var note: String = I18n.fill(UIKit.tr_line(line.get("note")), _says)
	if note == "":
		return value
	return note if value == "" else "%s — %s" % [value, note]
