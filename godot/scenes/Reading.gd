## Lay cards from hand into the spoken line (cross), then READ IT to resolve via
## Rules.simulate().
##
## THE WHOLE SCREEN IS REBUILT after every action, so there is no previous frame
## to diff against. "What changed" comes from the _prevHp/_prevEnergy/_justDrawn/
## _justDiscarded snapshots Run.gd leaves on the fight dict for this purpose —
## see Run.begin_turn().
extends Control

## Loaded by path, not by `class_name` — a bare name does not resolve on a fresh
## clone. See autoload/Content.gd's header for why, and never change these back.
const RunHeader := preload("res://scenes/RunHeader.gd")
const UIKit := preload("res://scenes/UIKit.gd")
const RoomTraces := preload("res://scenes/RoomTraces.gd")
const Table := preload("res://scenes/Table.gd")
const Deck := preload("res://scenes/Deck.gd")

## The card band, and the whole held area beneath it. The hands start where the
## cards stop and rise back over them by the difference.
##
## At 100% only. USE _band_px()/_held_px() for anything measured against a card:
## a card grows with the interface-size setting and these numbers do not, so a
## band taken literally leaves a card at the top of the range overflowing it,
## with the fingers gripping empty table above.
##
## Both are UIKit.CARD_FACE_SIZE.y plus slack (18 and 56): if the card changes
## size, they change with it. HELD_HEIGHT ends on the bottom of the screen.
const CARD_BAND := 190
const HELD_HEIGHT := 228

## How big the hands are: the band they are drawn in, up from the bottom of the
## screen, beside the fan. They were 72, a doll's, tucked under the cards.
const HAND_SIZE := 162

## The last card in hand floats instead of being held. LIFT is how far above
## the middle of the band it sits, BOB how far it drifts, OPEN_REACH how far the fingers
## reach under it — together they leave visible daylight between the fingertips
## and the card, which is what makes it read as floating rather than gripped.
## It was 14, and it grew under the pointer as well: over the line saying what it
## does. It is singled out already, so it does not grow; see _inspect().
const LIFT := 2
## How far above the cloth it hangs, which is where its shadow is.
const FLOAT := 14
const BOB := 5.0
const OPEN_REACH := 0.4


## How wide the plate about the person is, at 100%: it stops short of them.
const PLATE_WIDTH := 330.0
## And the widest the strip over a card gets before its words take a second line,
## with the room kept over the hand for two.
## Two lines reach up over the sum of what has been laid, so it is wide enough for one of
## nearly everything a card says.
const STRIP_WIDTH := 680.0
const STRIP_ROOM := 72.0
## READ IT and TAKE IT BACK, beside the hand. The same room is left on the other
## side, so the hand stays in the middle of the table.
const SAY_WIDTH := 190.0


## What is kept clear on either side of the hand, for the energy and READ IT.
static func _side_px() -> float:
	return (150.0 if Shape.low() else SAY_WIDTH + 14.0) * UIKit.text_scale


static func _band_px() -> float:
	return CARD_BAND * UIKit.card_scale()


static func _held_px() -> float:
	return HELD_HEIGHT * UIKit.card_scale()


func _ready() -> void:
	var f: Dictionary = Run.state["f"]
	var root := UIKit.root_control()
	add_child(root)
	# What the cards laid so far have become, over the room and under every word
	# on this screen. See scenes/RoomTraces.gd.
	var sitter_el = f.get("sitter", {}).get("el", "")
	root.add_child(RoomTraces.layer(f.get("room", []), int(f.get("room_jolt", 0)), str(sitter_el) if sitter_el != null else ""))
	# The deck, on the table, as thick as what is left to draw. What you draw
	# comes off the top of it; see _deal_in().
	_pile = Deck.pile(f.get("draw", []).size())
	root.add_child(_pile)
	var m := UIKit.margin(24)
	m.add_theme_constant_override("margin_top", 14)
	# No bottom margin: the hand sits on the screen's edge with the fingers
	# holding it running off it. A gap under them makes the table a panel.
	m.add_theme_constant_override("margin_bottom", 0)
	root.add_child(m)

	# THE THINGS YOU ACT ON ARE FIXED; THE THINGS YOU READ SCROLL. The header, the
	# READ IT row, the hand's line and the hand keep their places; what there is
	# to know about the person is a plate down the left, and takes what height
	# is left. The rest of the screen is the table, and stays a table: that is
	# where the deck, the cup, the door and everything a card turns into are.
	var page := UIKit.vbox(6)
	m.add_child(page)

	page.add_child(RunHeader.build(self))

	var plate := UIKit.plate(12, 0.80)
	plate.name = "Plate"
	plate.custom_minimum_size.x = PLATE_WIDTH * UIKit.text_scale
	# As tall as what it says, up to the room there is: on a squarer window it was
	# a dark panel half of which was empty, over the window and the candle.
	var slot := Control.new()
	slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(slot)
	slot.add_child(plate)
	var column := UIKit.scroll()
	# ITS BAR HAS A PLACE WHETHER OR NOT IT SHOWS. The plate is as tall as its words:
	# with the bar coming and going, the words wrapped to one more line, the plate grew,
	# the bar went, the line came back, and the plate shrank, until the engine ran out
	# of memory for it and the game was gone.
	column.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	plate.add_child(column)
	var v := UIKit.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(v)
	_held = _the_hand_box()
	var fit := func():
		plate.size = Vector2(plate.custom_minimum_size.x,
			minf(slot.size.y if not Shape.low() else _held.global_position.y - plate.global_position.y - 6.0, v.get_combined_minimum_size().y + plate.get_combined_minimum_size().y))
	slot.resized.connect(fit)
	v.minimum_size_changed.connect(fit)

	# What the cards already on the table would do, worked out once and read by
	# both the bars and the pace line under them.
	var sim: Dictionary = Rules.simulate(Run.run_ctx(), f) if not f["cross"].is_empty() else {}

	_the_person(f, root)
	var who := UIKit.block(I18n.sitter_field(f["sitter"], "name"), 22, UIKit.INK)
	v.add_child(who)
	v.add_child(_the_state(f, sim))
	_rules = _what_they_are(f)
	v.add_child(_rules)
	if Shape.low():
		_the_fold(who, plate, f)

	# Room for what a card does, said over the card itself (_say_over()).
	var clear := Control.new()
	clear.custom_minimum_size.y = STRIP_ROOM * UIKit.text_scale
	page.add_child(clear)
	var held := _held
	page.add_child(held)
	_said_so_far(f, sim, root)
	held.item_rect_changed.connect(fit)
	var hand_label := _the_strip(held)
	var focus_on := _fill_the_hand(f, hand_label, held)
	held.add_child(_the_say())
	held.add_child(_the_energy(f))

	# The hand, falling back to READ IT. The fallback is load-bearing:
	# once the energy is spent every card is disabled and a full fan holds no
	# focusable control, so without it nothing on the screen takes focus and a
	# player without a mouse cannot reach READ IT to end the turn.
	var say_it: Control = held.get_node("Say")
	# NOT UNDER A FINGER, which has nothing to do with a place to start from: the first card
	# stood up by itself after every tap, beside the one just touched.
	if not Shape.by_touch:
		# With the last card laid there is no hand to start from: the whole screen was, and
		# the highlight went to the first thing on it, which is DECK.
		UIKit.focus_first(say_it if focus_on == self and Run.can_read() else focus_on, say_it if Run.can_read() else self)
	_deal_in()
	# Last, so they are over the page's containers: the things on the table.
	_the_room_to_touch(root)
	root.add_child(_over)
	_what_slipped(f, root)
	_teach(f, sim)


## WHO IS SITTING THERE, across the table: scenes/Sitter.gd. On the Room and under
## its cup, so that what is on the table is in front of them.
func _the_person(f: Dictionary, root: Control) -> void:
	var room: Control = root.find_child("Room", false, false)
	if room == null:
		return
	var whole := maxf(1.0, float(f["max"]))
	# By path at run time, like every scene script: see CLAUDE.md.
	_sitter = (load("res://scenes/Sitter.gd") as GDScript).new()
	_sitter.sitter = f["sitter"]
	_sitter.ratio = float(f["hp"]) / whole
	_sitter.was = float(f.get("_prevHp", f["hp"])) / whole
	room.add_child(_sitter)
	room.move_child(_sitter, 0)


## THE TWO THINGS PLAYING AGAINST YOU: their JOB and their SIGN, a rule each and
## nothing else. What each is called, and its flavour, is a hover away.
##
## The job was missing from this screen entirely once. It is a rule that changes how
## the reading is played — an extra card every turn, an energy less, a card
## taken before you start — and it was visible only on the map, one screen back.
func _what_they_are(f: Dictionary) -> Control:
	var s: Dictionary = f["sitter"]
	var row := UIKit.vbox(5)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(UIKit.sign_note(f["quirk"], s, true))
	var job := UIKit.job_note(s, true)
	if job != null:
		row.add_child(job)
	return row


## ON A PHONE THE TWO RULES FOLD AWAY. They are what there is to read when somebody sits
## down; after that they stood in front of the parlour all evening. They go when a card is
## looked at, so that there is one note at a time, and a tap on the plate has them back.
func _the_fold(who: Label, plate: Control, f: Dictionary) -> void:
	var head := UIKit.hbox(8)
	head.name = "Head"
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := who.get_parent()
	v.remove_child(who)
	head.add_child(who)
	v.add_child(head)
	v.move_child(head, 0)
	var turn := Control.new()
	turn.name = "Turn"
	turn.custom_minimum_size = Vector2(16, 16) * UIKit.text_scale
	turn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	turn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	turn.draw.connect(func():
		var s := turn.size
		var up := s.y * (0.35 if _rules.visible else -0.35)
		turn.draw_polyline(PackedVector2Array([Vector2(1, s.y * 0.5 + up * 0.5), Vector2(s.x * 0.5, s.y * 0.5 - up * 0.5), Vector2(s.x - 1, s.y * 0.5 + up * 0.5)]), UIKit.GOLD, 2.5, true))
	_rules.visibility_changed.connect(turn.queue_redraw)
	head.add_child(turn)
	# Wider while it is open, up to the light behind them: the longest pair of rules is
	# five lines, and there is room for four.
	var wide := func():
		plate.custom_minimum_size.x = (PLATE_WIDTH + (66.0 if _rules.visible else 0.0)) * UIKit.text_scale
	_rules.visibility_changed.connect(wide)
	_rules.visible = f["cross"].is_empty() and _told != Run.visit()
	wide.call()
	plate.mouse_filter = Control.MOUSE_FILTER_STOP
	for c in plate.find_children("*", "Control", true, false):
		if c is Label and _rules.is_ancestor_of(c):
			# Set close: the plate stops short of the cards.
			c.add_theme_constant_override("line_spacing", -5)
		if c is Container or c is Label:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE if not c is ScrollContainer else Control.MOUSE_FILTER_PASS
	plate.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			var show := not _rules.visible
			_put_down()
			_rules.visible = show
			if not show:
				_told = Run.visit())


## Whose rules have been read and put away, across the rebuilds of this screen.
static var _told := ""
var _rules: Control
var _held: Control


## WHERE THE READING STANDS: how far they have come, and how many readings are left.
## The energy is by your own hand (_the_energy()).
func _the_state(f: Dictionary, sim: Dictionary) -> Control:
	var v := UIKit.vbox(3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.tooltip_text = I18n.t(UIKit.KEYS["composure"])
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	var whole: float = maxf(1.0, float(f["max"]))
	var hp_ratio := float(f["hp"]) / whole
	var prev_hp_ratio := float(f.get("_prevHp", f["hp"])) / whole

	# What the cards already laid would do, drawn onto the composure bar before
	# the player commits: gold for what reaches them, violet for what the denial
	# eats first. The source's three-segment bar (v23 ~726); see UIKit.bar().
	var room := maxf(0.0, float(f["max"]) - maxf(0.0, float(f["hp"])))
	var will_land: float = minf(float(sim.get("applied", 0)), room)
	# A card nobody has said yet keeps the sum to itself.
	var sure: bool = f["cross"].all(func(c): return Profile.knows_card(c))
	if not sure:
		will_land = 0.0
	var will_stop: float = minf(float(sim.get("absorbed", 0)), maxf(0.0, room - will_land)) if sure else 0.0
	_gauge = UIKit.bar(prev_hp_ratio, hp_ratio, UIKit.AMBER, PLATE_WIDTH * UIKit.text_scale - 26.0, 9, 0.5,
		will_land / whole, will_stop / whole)
	v.add_child(_gauge)

	var line := UIKit.hbox(8)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(line)
	var at := UIKit.label("%s / %s" % [f["hp"], f["max"]], 14, UIKit.INK)
	at.name = "Composure"
	at.add_theme_font_override("font", UIKit.font("bold"))
	line.add_child(at)
	if not is_equal_approx(prev_hp_ratio, hp_ratio):
		UIKit.pulse(at, UIKit.GREEN if hp_ratio > prev_hp_ratio else UIKit.RED)
	# As a number as well as a length: a player deciding whether one more card is
	# worth the energy wants the figure.
	if will_land >= 1.0:
		line.add_child(UIKit.label("+%d" % int(will_land), 14, UIKit.GOLD))
	elif not sure:
		line.add_child(UIKit.label("+?", 14, UIKit.GOLD))
	# A wall of nothing is not worth a place on the line.
	if int(f["denial"]) > 0:
		var wall := UIKit.label("%s %s" % [I18n.t("Denial wall"), f["denial"]], 13, UIKit.VIOLET.lightened(0.35))
		wall.tooltip_text = I18n.t(UIKit.KEYS["denial"])
		wall.mouse_filter = Control.MOUSE_FILTER_PASS
		line.add_child(wall)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(gap)
	line.add_child(UIKit.label("%s %s / %s" % [I18n.t("Reading"), f["turn"], f["turns"]], 13,
		UIKit.RED if int(f["turn"]) >= int(f["turns"]) else UIKit.DIM))
	return v


## YOUR ENERGY, by your left hand: a wax seal each, the one a card has its price
## on, and the spent ones pressed flat. With what is left in the deck over them,
## clear of the fingers.
func _the_energy(f: Dictionary) -> Control:
	var v := UIKit.vbox(4)
	v.name = "Energy"
	v.tooltip_text = "%s %s / %s. %s" % [I18n.t("Energy"), f["energy"], f["energyMax"], I18n.t(UIKit.KEYS["energy"])]
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	# Over the seals, one count to a line: side by side they ran under the first card of
	# a full hand.
	v.offset_top = -_band_px() * 0.05 - (0.0 if Shape.low() else 16.0 * UIKit.text_scale)
	var piles := UIKit.label("%s %d\n%s %d" % [I18n.t("Left to draw"), f["draw"].size(), I18n.t("Set aside"), f["disc"].size()], 12, UIKit.DIM)
	# On a phone the plate comes down to here.
	piles.self_modulate.a = 0.0 if Shape.low() else 1.0
	piles.add_theme_color_override("font_outline_color", Color(UIKit.BG, 0.8))
	piles.add_theme_constant_override("outline_size", 4)
	piles.mouse_filter = Control.MOUSE_FILTER_STOP if not Shape.low() else Control.MOUSE_FILTER_IGNORE
	piles.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	piles.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			RunHeader._show_deck(self))
	v.add_child(piles)
	var row := UIKit.hbox(4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(row)
	var have := int(f["energy"])
	var had := int(f.get("_prevEnergy", have))
	var most := maxi(int(f["energyMax"]), have)
	# Smaller past five, so that they stay on their side of the hand; on a phone past three,
	# where the hand begins sooner and the fifth was under a card.
	var d := minf(40.0, (122.0 if Shape.low() else 184.0) / float(maxi(1, most))) * UIKit.text_scale
	for i in most:
		var wax := UIKit.wax(d, i < have)
		row.add_child(wax)
		if i >= have and i < had and not UIKit.motion_off():
			wax.modulate = Color(2.2, 1.7, 1.1)
			UIKit.bound_tween(wax).tween_property(wax, "modulate", Color.WHITE, UIKit.dur(0.5))
	return v


## THE CARD THEIR SIGN TOOK, going. It leaves the hand for the person who has it now, in
## the empty air beside them, with a line under it, and is gone in the time it takes to be
## read. It was a sentence in brackets on the plate about the person: cut there on a phone,
## and under what the first card says.
##
## Once a reading, however often this screen is built again: it is news, not a state.
const SLIP_FOR := 3.2

func _what_slipped(f: Dictionary, root: Control) -> void:
	var this := "%s|%s" % [Run.visit(), f["turn"]]
	# What the last reading discarded is heard, and counted in "Set aside".
	if not f.get("_justDiscarded", []).is_empty() and Feel.first_time("swept", this):
		Audio.play("card_discard")
	if f.get("taken", null) == null or not f["cross"].is_empty() or not Feel.first_time("slipped", this):
		return
	var low := Shape.low()
	var gone := UIKit.vbox(4)
	gone.name = "Slipped"
	gone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The card by its name in the player's language, not the English key it
	# is stored under.
	var taken: Dictionary = Content.get_card(str(f["taken"]))
	var called: String = I18n.card_name(taken) if not taken.is_empty() else str(f["taken"])
	if not taken.is_empty():
		gone.add_child(UIKit.big_card(taken, 0.66 if low else 0.9))
	var line := UIKit.label(I18n.t("%s slips out of your hand.") % called, 14, UIKit.INK)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var plate := UIKit.on_plate(line, 6, 0.9)
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	gone.add_child(plate)
	root.add_child(gone)
	gone.reset_size()
	# And again once the name on the card has been laid out: until then it is a word a line.
	get_tree().process_frame.connect(gone.reset_size, CONNECT_ONE_SHOT)
	# To the right of their face and clear of the hand, where nothing is said yet.
	var screen := get_viewport_rect().size
	var at := Vector2(clampf(screen.x * 0.5 + (FACE_HALF if low else 190.0) * UIKit.text_scale, 0.0, screen.x - gone.size.x - 10.0),
		(54.0 if low else 84.0) * UIKit.text_scale)
	gone.position = at
	if UIKit.motion_off():
		get_tree().create_timer(SLIP_FOR).timeout.connect(gone.queue_free)
		return
	gone.modulate.a = 0.0
	gone.position = at + Vector2(0, 90)
	var t := UIKit.bound_tween(gone)
	t.set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(gone, "modulate:a", 1.0, UIKit.dur(0.25))
	t.tween_property(gone, "position", at, UIKit.dur(0.7))
	t.chain().tween_interval(SLIP_FOR)
	t.chain().tween_property(gone, "modulate:a", 0.0, UIKit.dur(0.5))
	t.tween_property(gone, "position", at + Vector2(-60, -24), UIKit.dur(0.5)).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(gone.queue_free)


## WHAT HAS BEEN SAID, AND WHAT IT COMES TO, in one place: a sheet under the one about the
## person, where nothing stands on the table. The sentence is its own column of figures: a
## card to a line, the words going on from one line to the next.
##
## They were a sentence and a row of labels across the middle, each naming every card: five
## of them lay on the candle, the deck and the Minitel, and there was no room for ten.
func _said_so_far(f: Dictionary, sim: Dictionary, root: Control) -> void:
	_chips.clear()
	# Nothing said yet is nothing to write.
	if f["cross"].is_empty():
		return
	var low := Shape.low()
	var words := UIKit.spoken_pieces(f["cross"])
	_said = UIKit.plate(6 if low else 7, 0.80)
	_said.name = "Said"
	var lines := GridContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override("h_separation", 12)
	lines.add_theme_constant_override("v_separation", 0)
	_said.add_child(lines)
	for i in f["cross"].size():
		var c: Dictionary = f["cross"][i]
		var row: Dictionary = sim["rows"][i] if i < sim.get("rows", []).size() else {}
		var chip := UIKit.hbox(5)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := UIKit.kind_icon(UIKit.card_kind(c), int(15 * UIKit.text_scale), UIKit.kind_color(UIKit.card_kind(c)))
		if icon != null:
			chip.add_child(icon)
		if not low:
			var said := UIKit.label(words[i], 14, UIKit.INK)
			said.add_theme_font_override("font", UIKit.font("italic"))
			said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			said.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			chip.add_child(said)
		var worth := UIKit.label("+%s" % (row.get("total", "?") if Profile.knows_card(c) else "?"), 14, UIKit.GREEN.lightened(0.25))
		worth.add_theme_font_override("font", UIKit.font("bold"))
		chip.add_child(worth)
		chip.set_meta("worth", worth)
		lines.add_child(chip)
		_chips.append(chip)
	root.add_child(_said)
	if low:
		# At the top, past the person, and beside the plate about them: the sum alone, in
		# two rows at most. What was said is heard when it is read.
		lines.columns = maxi(5, ceili(_chips.size() * 0.5))
		_said.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		_said.anchor_left = 0.5
		_said.anchor_right = 0.5
		_said.offset_left = FACE_HALF
		_said.offset_top = 58.0 * UIKit.text_scale
	else:
		var about: Control = root.find_child("Plate", true, false)
		var place := _place_the_said.bind(about, lines)
		about.item_rect_changed.connect(place)
		_held.item_rect_changed.connect(place)
		place.call_deferred()
	# Only the just-laid card is new: the rest were on screen before this rebuild.
	UIKit.animate_in(_chips[-1])


## Under `about`, as wide as it, and down to the energy: in smaller letters before it is in
## two columns, where a line is cut short.
func _place_the_said(about: Control, lines: GridContainer) -> void:
	if not is_instance_valid(about) or not is_instance_valid(lines) or _chips.is_empty():
		return
	var at := about.get_global_rect()
	var floor_ := _held.global_position.y - 30.0 * UIKit.text_scale
	var wide := at.size.x
	var room := maxf(20.0, floor_ - at.end.y - 24.0)
	var cols := 1
	for px: int in [14, 13, 12]:
		for l: Label in _said.find_children("*", "Label", true, false):
			l.add_theme_font_size_override("font_size", UIKit.type_size(px))
		# Ten of them lie close: there is air enough in the height of a letter.
		var close := 0 if px == 14 else -3
		lines.add_theme_constant_override("v_separation", close)
		cols = clampi(ceili(_chips.size() * (_chips[0].get_combined_minimum_size().y + close) / room), 1, 3)
		if cols == 1:
			break
	var inside := wide - _said.get_theme_stylebox("panel").get_minimum_size().x
	for chip in _chips:
		chip.custom_minimum_size.x = floorf((inside - 12.0 * (cols - 1)) / cols)
	lines.columns = cols
	_said.size = Vector2(wide, 0)
	_said.global_position = Vector2(at.position.x, at.end.y + 6.0)


## READ IT, and TAKE IT BACK beside it when there is something to take back.
##
## READ IT is greyed while a play is still available and nothing is laid, which
## is the source's `cannotRead`. Without the greying the button looks live and
## silently does nothing.
func _the_say() -> Control:
	# TO THE RIGHT OF THE HAND, where the eye and the pointer already are when the
	# last card has been laid, and one press right of the last card on a pad.
	var say := UIKit.vbox(8)
	say.name = "Say"
	say.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	say.offset_left = -(SAY_WIDTH if not Shape.low() else 140.0) * UIKit.text_scale
	say.offset_top = _band_px() * 0.02
	var read_btn := UIKit.button(I18n.t("READ IT"), _read_it)
	read_btn.disabled = not Run.can_read()
	read_btn.custom_minimum_size.y = 52 * UIKit.text_scale
	UIKit.style_text(read_btn, 21)
	UIKit.style_primary(read_btn)
	say.add_child(read_btn)
	# Offered only while a card can be taken back. The reading itself, once read
	# out, cannot be.
	if Run.can_unlay():
		say.add_child(UIKit.button(I18n.t("TAKE IT BACK"), _unlay))
	return say


## WHAT A CARD DOES, on a strip over the card itself: the one description of it on
## this screen. There were two, a line across the table and a tip on the card, saying
## the same thing in two places.
##
## FOCUS AS WELL AS HOVER, always: a keyboard or gamepad cannot hover, and on
## hover alone a controller player can reach every card, play them, and never read
## what any of them does.
func _the_strip(held: Control) -> Label:
	var strip := UIKit.plate(9, 0.90)
	strip.name = "Strip"
	strip.modulate.a = 0.0
	strip.z_index = 2
	# OVER THE THINGS IN THE ROOM, which are over the page: the button lay on the Minitel,
	# and a finger on LAY IT dialled it. What is drawn on top (z_index) is not what is
	# pressed first; the order in the tree is.
	_over = Control.new()
	_over.name = "Over"
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	held.item_rect_changed.connect(func(): _over.position = held.global_position)
	_over.add_child(strip)
	var l := UIKit.label("", 15, UIKit.INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if Shape.low():
		l.add_theme_constant_override("line_spacing", -5)
	strip.add_child(l)
	# WHAT A FINGER LAYS IT WITH: a tap looks and a button takes, as everywhere else. A
	# second tap on the card still lays it, for whoever has found that out.
	_put = UIKit.button(I18n.t("LAY IT"), func():
		if is_instance_valid(_up) and _up.has_meta("uid"):
			_lay(str(_up.get_meta("uid"))))
	_put.name = "Put"
	_put.visible = false
	_put.focus_mode = Control.FOCUS_NONE
	_put.z_index = 2
	UIKit.style_primary(_put)
	_over.add_child(_put)
	return l


## Puts `text` over `face`, on one line or two, and inside the window.
func _say_over(l: Label, face: Control, text: String) -> void:
	var strip: Control = l.get_parent()
	var held := _held
	l.set_meta("of", face.get_instance_id())
	# THE LINES ARE BROKEN HERE, not by the label. A label that wraps says how tall it is
	# at the width it HAS, and before it is laid out that is none: one word to a line,
	# and a black panel from the hand to the ceiling over every card whose words ran to
	# a second line.
	var low := Shape.low()
	var takes: bool = low and face.focus_mode == Control.FOCUS_ALL
	var beside := _put.get_combined_minimum_size().x + 4.0 if takes else 0.0
	var half := held.size.x * 0.5
	var widest := minf(STRIP_WIDTH * UIKit.text_scale, held.size.x - 24.0) if held.size.x > 0.0 else STRIP_WIDTH * UIKit.text_scale
	if low and half > FACE_HALF:
		widest = minf(widest, half - FACE_HALF - beside - 24.0)
	l.text = _in_lines(text, l.get_theme_font("font"), l.get_theme_font_size("font_size"), widest)
	strip.size = strip.get_combined_minimum_size()
	if takes:
		strip.size.y = maxf(strip.size.y, 44.0)
	var mid := face.global_position.x + UIKit.card_face_size().x * 0.5 - held.global_position.x
	var from := 0.0
	var to := held.size.x - strip.size.x - beside
	if low:
		# ON THIS SIDE OF THEIR FACE OR ON THAT ONE, never over it: a phone has no room
		# between the cards and their chin.
		if mid < half:
			to = minf(to, half - FACE_HALF - strip.size.x - beside)
		else:
			from = half + FACE_HALF
	var up := -strip.size.y - UIKit.card_face_size().y * (CARD_LIFT - 1.0) - 6.0
	if not low and is_instance_valid(_said) and _said.get_global_rect().end.y > held.global_position.y + up:
		# Past what has been said, where that comes down to here.
		from = _said.get_global_rect().end.x + 8.0 - held.global_position.x
	strip.position = Vector2(clampf(mid - (strip.size.x + beside) * 0.5, from, maxf(from, to)),
		up).round()
	# Not over a card that is still face down: _settle() shows it.
	_show_strip(not face.has_meta("_dealing"))
	_put.visible = takes
	_put.position = strip.position + Vector2(strip.size.x + 4.0, 0.0)
	_put.size = Vector2(beside - 4.0, strip.size.y)
	if low and _rules.visible:
		_rules.visible = false
		_told = Run.visit()
	if is_instance_valid(_sitter) and held.size.x > 0.0:
		_sitter.look = (mid / held.size.x - 0.5) * 2.4


## The card standing up, if one is. ONE AT A TIME: the focus was on one and the pointer on
## another, both stood up, and only one of them was what the strip was about.
var _up: Control
var _put: Button

## Where the strip and its button are: over the room, at the hand.
var _over: Control

## Half of what the person takes of the width of a phone, from the middle.
const FACE_HALF := 84.0


## Nothing is being looked at.
func _put_down() -> void:
	if not is_instance_valid(_up):
		return
	if _up.has_focus():
		_up.release_focus()
	else:
		_away(_up)


## `face` is no longer looked at, and whatever has the focus in the hand is again.
func _away(face: Control) -> void:
	if not is_instance_valid(face) or face.has_focus() or _up != face:
		return
	_up = null
	_raise(face, 1.0)
	_show_strip(false)
	_put.visible = false
	for uid in _faces:
		var other = _faces[uid]
		if is_instance_valid(other) and other != face and (other as Control).has_focus():
			(other.get_meta("look") as Callable).call()


## Under a finger it takes the tap while it shows, or reading the words again would press
## what they are lying on.
func _show_strip(on: bool) -> void:
	var strip: Control = _over.get_node("Strip")
	strip.modulate.a = 1.0 if on else 0.0
	strip.mouse_filter = Control.MOUSE_FILTER_STOP if on and Shape.low() else Control.MOUSE_FILTER_IGNORE


## `face` stands up, and whichever was up sits down.
func _stand(face: Control, lift: float) -> void:
	if is_instance_valid(_up) and _up != face:
		_raise(_up, 1.0)
	_up = face
	face.set_meta("lift", lift)
	_raise(face, lift)


## A finger put down on nothing puts the card down.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and Shape.by_touch and is_instance_valid(_up):
		var at: Vector2 = (event as InputEventMouseButton).position
		for thing in _faces.values() + [_put, _over.get_node("Strip")]:
			if is_instance_valid(thing) and (thing as Control).is_visible_in_tree() and (thing as Control).modulate.a > 0.0 and (thing as Control).get_global_rect().grow(6.0).has_point(at):
				return
		_put_down()


## A finger between two cards means the nearer one. Five cards leave eight pixels between
## them, and a tap there did nothing.
func _between_two(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and Shape.by_touch):
		return
	var at: Vector2 = (event as InputEventMouseButton).global_position
	for face in _faces.values():
		if is_instance_valid(face) and face != _up and not (face as Control).get_global_rect().has_point(at) and (face as Control).get_global_rect().grow(6.0).has_point(at):
			if (face as Control).focus_mode == Control.FOCUS_ALL:
				(face as Control).grab_focus()
			else:
				(face.get_meta("look") as Callable).call()
			return


## `text` on one line if it is no wider than `widest`, or on as few even ones as it takes.
static func _in_lines(text: String, font_: Font, px: int, widest: float) -> String:
	var wide := font_.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if wide <= widest:
		return text
	# Even lines rather than a full one and a word.
	var aim := minf(widest, wide / ceilf(wide / widest) + 30.0)
	var lines: Array[String] = [""]
	for word in text.split(" ", false):
		var longer := (lines[-1] + " " + word).strip_edges()
		if lines[-1] != "" and font_.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > aim:
			lines.append(word)
		else:
			lines[-1] = longer
	return "\n".join(lines)


## The box the hand lives in: a plain Control stacking the drawn hands behind the
## cards they hold. Filled by _fill_the_hand().
func _the_hand_box() -> Control:
	var held := Control.new()
	held.name = "Held"
	# Reserves the WHOLE held area, hands included, down to where the back of
	# each hand meets the bottom edge. It reserved only the card band once, and
	# the hands ran on off the screen below it — which put the back of the hand,
	# the knuckles and the wrist, where every tattoo, scar and bracelet is worn,
	# seventy pixels under the bottom edge. The fingertips were all a player
	# ever saw of them. tests/test_scenes.gd now asks the built screen whether
	# every mark is inside the window. The wrists still run off the bottom:
	# Table.gd's palm sits on the band's bottom edge, so half of it is below.
	held.custom_minimum_size = Vector2(0, _held_px())
	held.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Exactly its own height, never the leftover: the hands are drawn relative to
	# this box, so a box that grew with the window would walk them away from the
	# cards they are holding.
	held.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return held


## Puts the cards into `held`, draws the hands that hold them, and returns the
## node focus should be aimed at.
func _fill_the_hand(f: Dictionary, hand_label: Control, held: Control) -> Node:
	var just_drawn: Array = f.get("_justDrawn", [])
	# THE LAST CARD IS NOT HELD IN A FAN — one card clamped between fingertips
	# reads as the hands closing on nothing. It floats instead; see _lift().
	var alone: bool = f["hand"].size() == 1
	var focus_on: Node = self
	var span: Callable
	var hand_reach := 1.0

	if alone:
		var only: Dictionary = f["hand"][0]
		var face := _lift(held, only, int(only.get("cost", 0)) <= int(f["energy"]))
		face.set_meta("uid", only["uid"])
		_inspect(face, hand_label, 1.0)
		if just_drawn.has(only["uid"]):
			_will_deal(face)
		span = _card_span.bind(face, held)
		hand_reach = OPEN_REACH
		focus_on = face
	else:
		var scroll := UIKit.scroll()
		scroll.set_anchors_preset(Control.PRESET_TOP_WIDE)
		# No bar: a hand is one row, and one unit too many drew a brown stroke down the table.
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		# ROOM FOR THE CARD TO COME UP IN. The fan lives in a ScrollContainer, and
		# a ScrollContainer CLIPS. The card under the pointer grows about a pivot
		# on its bottom edge, so it grows upward, out of the clip rect — cutting
		# off the cost and the restore, the only reason to point at it.
		# _fit_headroom() opens the room; see it for why the fan is not simply
		# moved down instead.
		scroll.offset_bottom = _band_px()
		scroll.offset_left = _side_px()
		scroll.offset_right = -scroll.offset_left
		held.add_child(scroll)
		var headroom := MarginContainer.new()
		headroom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(headroom)
		var fan := HFlowContainer.new()
		fan.gui_input.connect(_between_two)
		fan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# Centred, so the hands drawn to hold the fan stay symmetric about the
		# middle of the table.
		fan.alignment = FlowContainer.ALIGNMENT_CENTER
		fan.add_theme_constant_override("h_separation", FAN_GAP)
		fan.add_theme_constant_override("v_separation", 8)
		headroom.add_child(fan)
		for c in f["hand"]:
			var afford := int(c.get("cost", 0)) <= int(f["energy"])
			var face := UIKit.card_face(c, _lay.bind(c["uid"]), afford)
			face.set_meta("uid", c["uid"])
			_inspect(face, hand_label)
			fan.add_child(face)
			_faces[c["uid"]] = face
			Feel.dress_card(face, c, _feel_ctx(c, f, afford))
			if just_drawn.has(c["uid"]):
				_will_deal(face)
		span = _fan_span.bind(fan, held)
		if fan.get_child_count() > 0:
			focus_on = fan
		# CONNECTED TO THE CARDS, not only to the fan. Opening the headroom moves
		# the fan without changing its size, so `fan.resized` never fires a second
		# time — and the first pass runs before the cards have been laid out at
		# all, so its answer would stand forever.
		var fit := func() -> void:
			_fit_fan(fan)
			_fit_headroom(fan, headroom, scroll)
		for child in fan.get_children():
			if child is Control:
				(child as Control).resized.connect(fit)
		fan.resized.connect(fit)
		# A CONTAINER RESETS ITS CHILDREN'S SCALE every time it lays them out
		# (Container.fit_child_in_rect()), and a card on its way from the deck is
		# hidden by its width. So after every layout, the cards still face down
		# are put back face down — or the first sort shows the whole hand before
		# it has been dealt, which it did.
		fan.sort_children.connect(func():
			for child in fan.get_children():
				if Feel.dealing(child):
					(child as Control).scale.x = 0.0)
		fit.call()

	# Added AFTER the cards, and the order matters: the fingertips have to draw
	# in FRONT of the cards' lower edge, or they are a picture of hands near a
	# fan rather than hands holding one.
	var hands := Table.hands(Run.state.get("marks", []), span, hand_reach)
	hands.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hands.offset_top = _held_px() - HAND_SIZE * UIKit.card_scale()
	hands.offset_bottom = _held_px()
	held.add_child(hands)
	# The cards are laid out by a container, so their width settles a frame after
	# they are built and again on every window change. Without these redraws the
	# hands are drawn once, against a width that is zero on the first frame.
	held.resized.connect(func(): hands.queue_redraw())
	for child in held.get_children():
		if child is Container:
			(child as Container).sort_children.connect(func(): hands.queue_redraw())

	return focus_on


## Wires a card face to the hand label, so hovering or focusing it prints what
## the card does, and raises the card while it is the one being read.
##
## The text is the card's OWN, made beside its tooltip out of the same parts
## (UIKit.card_face(), the "line" meta) — never a second string built here. Two
## descriptions of one card drift apart, and the one nobody is looking at drifts
## first.
func _inspect(face: Control, into: Label, lift: float = CARD_LIFT) -> void:
	# The strip says it. A tip as well said it twice.
	face.set_meta("tip_off", true)
	face.set_meta("look_first", true)
	var full := str(face.get_meta("line", face.tooltip_text)).replace("\n", " ")
	if full.strip_edges() == "":
		return
	# SCALE, never position: an HFlowContainer re-asserts its children's positions
	# on every layout pass and leaves scale alone (see UIKit.animate_in). The
	# pivot sits on the card's bottom edge, so growing reads as lifting.
	#
	# The is_instance_valid guards below are not optional. The label and the card
	# are freed together when the screen rebuilds, and whichever goes first
	# leaves the other's handler holding a dead reference — which Godot nulls and
	# then calls the body with anyway.
	face.pivot_offset = Vector2(UIKit.card_face_size().x * 0.5, UIKit.card_face_size().y)
	var look := func():
		if is_instance_valid(into):
			_stand(face, lift)
			_say_over(into, face, full)
	face.set_meta("look", look)
	face.focus_entered.connect(look)
	face.mouse_entered.connect(func():
		# The pointer brings the focus with it, or the card that has it keeps its gold
		# beside the one being pointed at. Without the sound of a key moving.
		if face.focus_mode == Control.FOCUS_ALL and not face.has_focus() and not Shape.by_touch:
			face.set_meta("quiet", true)
			face.grab_focus()
			face.remove_meta("quiet")
		else:
			look.call())
	# Leaving card A fires AFTER entering card B when the pointer slides between them:
	# _away() asks whether this card is still the one being shown.
	for signal_name: String in ["mouse_exited", "focus_exited"]:
		face.connect(signal_name, _away.bind(face))


## The gap between two cards in a hand that fits, and the least of a card that
## may still show in one that does not. It stopped at half, and then wrapped: with cards
## that draw cards a hand reaches ten, and on a phone the last of them were a second row
## that nobody could see. A sliver to press is better, and the card it is stands up whole.
const FAN_GAP := 8
const CARD_MIN_SHOWS := 0.2


## Makes the hand fit on one row by OVERLAPPING the cards, via negative
## separation. Later children draw over earlier ones, so the cards tuck under
## each other left to right; the one under the pointer comes to the front by
## itself because _raise() gives it a z_index.
##
## Necessary because an HFlowContainer WRAPS, and the fan sits in a box one card
## tall — so a wrapped second row is clipped out of sight, present in the layout
## and invisible to the player. Eight cards at the largest interface size is
## enough to trigger it, and eight is a hand the settings can deal.
##
## The cost: an overlapped card loses its top-RIGHT corner, the restore value.
## Stacking the other way would lose the top-left corner, the cost — and a cost
## you cannot see is a card you cannot tell whether you can play.
func _fit_fan(fan: Control) -> void:
	if not is_instance_valid(fan):
		return
	var n := fan.get_child_count()
	if n < 2 or fan.size.x <= 0.0:
		return
	# The widest there is, not the size they are meant to have: at a small scale the
	# words on one can need two units more, and the hand wrapped for the want of them.
	var card_w := UIKit.card_face_size().x
	for child in fan.get_children():
		card_w = maxf(card_w, (child as Control).get_combined_minimum_size().x)
	var gap := float(FAN_GAP)
	var need := n * card_w + (n - 1) * gap
	if need > fan.size.x:
		gap = (fan.size.x - n * card_w) / float(n - 1)
		gap = maxf(gap, -card_w * (1.0 - CARD_MIN_SHOWS))
	var want := int(floor(gap))
	for child in fan.get_children():
		UIKit.pack_figures(child, want < 0)
	if fan.get_theme_constant("h_separation") != want:
		fan.add_theme_constant_override("h_separation", want)


## Opens room above the fan for the raised card to grow into, and lifts the clip
## rect by the same amount so the cards themselves do not move.
##
## Runs on every relayout of the fan, so it must not CAUSE one: writing a theme
## constant or an anchor offset marks the control dirty even when the value is
## unchanged, and `fan.resized` then fires again next pass. Hence the comparison
## before each write.
func _fit_headroom(fan: Control, headroom: MarginContainer, scroll: Control) -> void:
	if not is_instance_valid(fan) or not is_instance_valid(headroom) or not is_instance_valid(scroll):
		return
	var tallest := 0.0
	for child in fan.get_children():
		if child is Control:
			# Whichever is known. On the frame the screen is built a card has no
			# size yet but does have a minimum; once laid out it has both, and a
			# card given more room than its minimum is the one that matters.
			var c: Control = child
			tallest = maxf(tallest, maxf(c.size.y, c.get_combined_minimum_size().y))
	if tallest <= 0.0:
		return
	var head := int(ceil(tallest * (CARD_LIFT - 1.0) + UIKit.MOUNT * CARD_LIFT)) + 1
	# And half as much of its width on either side: a card grows both ways, and the
	# first and last of a full hand lost an edge to the clip.
	var side := int(ceil(UIKit.card_face_size().x * (CARD_LIFT - 1.0) * 0.5 + UIKit.MOUNT * CARD_LIFT)) + 1
	if headroom.get_theme_constant("margin_left") != side:
		headroom.add_theme_constant_override("margin_left", side)
		headroom.add_theme_constant_override("margin_right", side)
	if headroom.get_theme_constant("margin_top") != head:
		headroom.add_theme_constant_override("margin_top", head)
	if int(scroll.offset_top) != -head:
		scroll.offset_top = -head


## How far the card under the pointer comes off the table.
const CARD_LIFT := 1.14

## Scales `face` to `to`, and puts it in front of its neighbours while it is up.
func _raise(face: Control, to: float) -> void:
	if not is_instance_valid(face):
		return
	# Still face down on its way from the deck: raising it would show it before
	# it has turned over. _settle() raises it once it has.
	if Feel.dealing(face):
		return
	# In front only while raised: left at a high z_index a card would keep
	# covering the one beside it after the pointer had gone.
	face.z_index = 1 if to > 1.0 else 0
	if UIKit.motion_off():
		face.scale = Vector2(to, to)
		return
	UIKit.bound_tween(face).tween_property(face, "scale", Vector2(to, to), UIKit.dur(0.10)) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## One card, alone, floating between two open hands instead of clamped in them.
##
## It is a plain Control rather than the usual ScrollContainer + flow: a single
## card never needs scrolling, and a ScrollContainer CLIPS, which would cut the
## halo off at the band's edge and cut the card in half as it bobs above it.
## Outside a container the card also owns its own `position`, so it can be
## tweened without a layout pass snapping it back — which is exactly why the
## fan's cards are animated with modulate and scale and never with position.
##
## Returns the card face, so the caller can focus it and measure it.
func _lift(held: Control, card: Dictionary, afford: bool) -> Control:
	var band := Control.new()
	band.set_anchors_preset(Control.PRESET_TOP_WIDE)
	band.offset_bottom = _band_px()
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	held.add_child(band)

	var face := UIKit.card_face(card, _lay.bind(card["uid"]), afford)
	_faces[card["uid"]] = face
	var face_size := UIKit.card_face_size()

	# The light it hangs in, and the shadow it casts on the cloth below. Both
	# stay put while the card bobs: they are the lamp and the table, and neither
	# of those moves. A halo that rose and fell with the card would read as a
	# sticker attached to it.
	var glow := Control.new()
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.draw.connect(func(): _draw_lift(glow, face_size))
	glow.resized.connect(func(): glow.queue_redraw())
	band.add_child(glow)
	band.add_child(face)

	face.position.y = roundf((_band_px() - face_size.y) * 0.5) - LIFT
	var settle := func() -> void:
		# Guarded because this is also called DEFERRED, a frame later, and a
		# screen torn down inside that frame leaves the lambda holding freed
		# captures — which Godot reports as an ERROR before the body runs, so
		# checking inside the body is not enough on its own. See the id dance in
		# UIKit.focus_first() for the same problem solved the same way.
		if not (is_instance_valid(face) and is_instance_valid(band)):
			return
		if face.size != face_size:
			face.size = face_size
		face.position.x = roundf((band.size.x - face_size.x) * 0.5)
	band.resized.connect(settle)
	# Outside a container a card does NOT simply keep the size it is given.
	# Control.size is clamped up to the combined minimum, and the card's name is
	# an auto-wrapping Label whose minimum HEIGHT depends on the width it has
	# been given — which, before the first layout pass, is zero. So it reports
	# the height of a one-word-per-line column and the card comes out nearly
	# twice as tall as every other card in the game. Re-applying the intended
	# size whenever the minimum changes is what actually pins it; the y is left
	# alone because the bob tween owns it.
	face.minimum_size_changed.connect(settle)
	settle.call()
	settle.call_deferred()

	# And it breathes. Position is safe to drive here for the reason in the
	# docstring; UIKit.dur() folds in the animation-speed setting, and motion_off
	# leaves it hanging perfectly still rather than removing the lift.
	if not UIKit.motion_off():
		var rest := face.position.y
		var t := UIKit.bound_tween(face)
		t.set_loops()
		t.tween_property(face, "position:y", rest - BOB, UIKit.dur(2.1)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		t.tween_property(face, "position:y", rest + BOB, UIKit.dur(2.1)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return face


## The pool of light behind a lifted card, and its shadow on the cloth.
func _draw_lift(c: Control, face_size: Vector2) -> void:
	if c.size.x < 4.0:
		return
	var mid := Vector2(c.size.x * 0.5, roundf((_band_px() - face_size.y) * 0.5) - LIFT + face_size.y * 0.5)
	for i in range(10, 0, -1):
		var f := float(i) / 10.0
		c.draw_circle(mid, face_size.x * 1.15 * f, Color(UIKit.GOLD, 0.016))
	# The shadow sits where the card WOULD be if it were lying on the cloth,
	# which is what says it is not.
	var floor_y := mid.y + FLOAT + face_size.y * 0.42
	for i in range(5, 0, -1):
		var f := float(i) / 5.0
		_shadow(c, Vector2(mid.x, floor_y), face_size.x * 0.46 * f, face_size.y * 0.09 * f)


static func _shadow(c: Control, at: Vector2, rx: float, ry: float) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := float(i) / 24.0 * TAU
		pts.append(at + Vector2(cos(a) * rx, sin(a) * ry))
	c.draw_colored_polygon(pts, Color(0, 0, 0, 0.055))


## Where the fan actually starts and stops, in the coordinates of the hands
## drawn under it. `origin` is the box both of them are anchored across, which
## is how a position measured on the cards becomes one the hands can use.
##
## Returns a zero span when there is nothing laid out yet — no cards, or a fan
## the container has not measured — and Table.hands() falls back to fixed
## fractions of the screen rather than drawing two hands on top of each other.
func _fan_span(fan: Control, origin: Control) -> Vector2:
	return _span_of(fan.get_children(), origin)


## The same, for the single lifted card, which has no container around it to
## enumerate. Passing its `band` instead would measure the full-width glow
## behind it and set the hands at the edges of the screen.
func _card_span(face: Control, origin: Control) -> Vector2:
	return _span_of([face], origin)


func _span_of(cards: Array, origin: Control) -> Vector2:
	if cards.is_empty() or not is_instance_valid(origin):
		return Vector2.ZERO
	var left := INF
	var right := -INF
	for child in cards:
		if child is Control:
			var r: Control = child
			# A card turning over is a line for a moment, and is as wide as ever to the hand
			# that will hold it: the hand came in over the first one and went out again.
			var half := r.size.x * 0.5 * maxf(1.0, r.scale.x)
			var mid: float = (r.get_parent() as Control).global_position.x + r.position.x + r.size.x * 0.5
			left = minf(left, mid - half)
			right = maxf(right, mid + half)
	if left > right:
		return Vector2.ZERO
	var at := origin.global_position.x
	return Vector2(left - at, right - at)


## THE THINGS ON THE TABLE ARE THINGS. The room draws them (Table.gd); this
## puts a hand on the ones room.json's `touch` names. Pointing at one lights
## it; pressing it does what the thing does — the Minitel is dialled, the door
## is listened at, your own tea is sipped. A thing in the room that does what it
## is, rather than a menu that happens to have its name.
##
## `does` is one of DOES; a `touch` entry naming anything else is reported at
## load (Feel.room_problems()) and left alone here.
const DOES := ["dial", "listen", "sip"]


## Where a hand goes for each `does`, on a screen of size `s`: the same
## measurements the room draws with.
static func touch_rect(does: String, s: Vector2) -> Rect2:
	match does:
		"dial":
			return Table.minitel_rect(s)
		"listen":
			return Table.door_rect(s)
		"sip":
			return Table.cup_rect(s)
	return Rect2()


func _the_room_to_touch(root: Control) -> void:
	_room = root.find_child("Room", false, false)
	if _room != null:
		_room.set_meta("tea", _tea_left())
		_room.set_meta("lit", 1.0 if Run.state.get("f", {}).get("room", []).any(
			func(t): return str(t.get("prop", "")) == "lamplight") else 0.0)
	for id in Content.touch:
		var rec: Dictionary = Content.touch[id]
		if DOES.has(str(rec.get("does", ""))):
			root.add_child(_touchable(str(id), rec))


## One thing on the table a hand can go to. Its size follows the room's, which
## is the screen's, every time the screen changes shape.
func _touchable(id: String, rec: Dictionary) -> Control:
	var does := str(rec.get("does", ""))
	var b := Button.new()
	b.name = "Touch_" + id
	b.flat = true
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = I18n.content("room/" + id, "hint", str(rec.get("hint", "")))
	for style in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	var place := func() -> void:
		var r := touch_rect(does, get_viewport_rect().size)
		b.position = r.position
		b.size = r.size
	place.call()
	get_viewport().size_changed.connect(place)
	# Lit while a pointer or the focus is on it, the way a thing is when you
	# lean toward it.
	b.draw.connect(func():
		if b.is_hovered() or b.has_focus():
			_draw_lit(b, does))
	for sig in ["mouse_entered", "mouse_exited", "focus_entered", "focus_exited"]:
		b.connect(sig, b.queue_redraw)
	b.pressed.connect(_touch.bind(id, b.get_instance_id()))
	return b


func _draw_lit(b: Control, does: String) -> void:
	if does == "dial":
		# The tube glows, phosphor green.
		var glass := Rect2(b.size * Vector2(0.14, 0.12), b.size * Vector2(0.72, 0.62))
		for i in 4:
			b.draw_rect(glass.grow(float(i) * 3.0), Color(0.36, 0.70, 0.41, 0.10 - float(i) * 0.02))
		b.draw_rect(glass, Color(0.63, 0.94, 0.68, 0.35), false, 1.5)
		return
	# Everything else catches the lamp.
	var lamp := Color(1.0, 0.82, 0.52)
	for i in 4:
		b.draw_rect(Rect2(Vector2.ZERO, b.size).grow(float(i) * 2.0), Color(lamp, 0.05 - float(i) * 0.01))
	b.draw_rect(Rect2(Vector2.ZERO, b.size), Color(lamp, 0.22), false, 1.0)


func _touch(id: String, button_id: int) -> void:
	var rec: Dictionary = Content.touch.get(id, {})
	var button = instance_from_id(button_id)
	var where: Rect2 = (button as Control).get_global_rect() if is_instance_valid(button) else Rect2()
	# A finger that has just listened at the door does not want telling it is a door.
	if Shape.by_touch and is_instance_valid(button):
		button.set_meta("tip_off", true)
	Secrets.touched(id)
	match str(rec.get("does", "")):
		"dial":
			Audio.play("ui_press")
			Nav.goto_minitel(scene_file_path)
		"listen":
			_listen(id, rec, where)
		"sip":
			_sip(id, rec, where)


## How many are still waiting tonight, after the one sitting here: the hours of
## the night left to go.
static func waiting() -> int:
	return maxi(0, 7 - int(Run.state.get("step", 0)))


## The line the door gives for `n` still waiting: the entry with the highest
## `waiting_from` that `n` reaches.
static func door_line(id: String, rec: Dictionary, n: int) -> String:
	var best := -1
	var at := -1
	var lines: Array = rec.get("lines", [])
	for i in lines.size():
		var from := int(lines[i].get("waiting_from", 0))
		if n >= from and from > best:
			best = from
			at = i
	if at < 0:
		return ""
	return I18n.content("room/" + id, "line%d" % at, str(lines[at].get("line", "")))


## LISTENING AT THE DOOR. If anybody is still out there, somebody knocks back,
## softly — the door rattles in its frame and the knock is felt — and either
## way the door says how full the bench is.
func _listen(id: String, rec: Dictionary, where: Rect2) -> void:
	var n := waiting()
	if n > 0:
		Feel.play(str(rec.get("feel", "")), null, {"at": where.get_center()})
		Audio.play("knock")
		if _room != null and not UIKit.motion_off():
			var room_id := _room.get_instance_id()
			var rattle := func(v: float) -> void:
				if is_instance_id_valid(room_id):
					Table.set_knock(instance_from_id(room_id), v)
			var t := UIKit.bound_tween(_room)
			t.tween_method(rattle, 0.0, 0.6, UIKit.dur(0.03))
			t.tween_method(rattle, 0.6, 0.0, UIKit.dur(0.25)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_whisper(door_line(id, rec, n), where)


## How much tea is left, 1 to 0, from the sips this visit (`f.sips`). The
## reader's own cup, poured fresh for each person who sits down. Cosmetic, like
## the room: nothing in the rules reads it.
static func tea_left_after(sips: int, of: int) -> float:
	return 1.0 - clampf(float(sips) / float(maxi(1, of)), 0.0, 1.0)


func _tea_left() -> float:
	var rec: Dictionary = Content.touch.get("cup", {})
	return tea_left_after(int(Run.state.get("f", {}).get("sips", 0)), rec.get("lines", []).size())


## A SIP. The cup comes up off the saucer, a breath of steam, a tick in the
## hands, and it goes back down with less in it. Once it is empty it stays
## empty until the next person sits down.
func _sip(id: String, rec: Dictionary, where: Rect2) -> void:
	var f: Dictionary = Run.state.get("f", {})
	var lines: Array = rec.get("lines", [])
	var sips := int(f.get("sips", 0))
	if sips >= lines.size():
		Audio.play("cup")
		_whisper(I18n.content("room/" + id, "empty", str(rec.get("empty", ""))), where)
		return
	f["sips"] = sips + 1
	Feel.play(str(rec.get("feel", "")), null, {"at": where.get_center()})
	_whisper(I18n.content("room/" + id, "line%d" % sips, str(lines[sips])), where)
	if _room == null:
		return
	var left := tea_left_after(sips + 1, lines.size())
	if UIKit.motion_off():
		_room.set_meta("tea", left)
		_room.queue_redraw()
		return
	var room_id := _room.get_instance_id()
	var lift := func(v: float) -> void:
		if is_instance_id_valid(room_id):
			var r: Control = instance_from_id(room_id)
			r.set_meta("sip", v)
			r.queue_redraw()
	var t := UIKit.bound_tween(_room)
	t.tween_method(lift, 0.0, 1.0, UIKit.dur(0.35)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_callback(func():
		if is_instance_id_valid(room_id):
			(instance_from_id(room_id) as Control).set_meta("tea", left))
	t.tween_method(lift, 1.0, 0.0, UIKit.dur(0.45)).set_delay(UIKit.dur(0.25)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## A line said quietly by the thing you touched, under it, for a few seconds.
## One at a time: a second replaces the first.
func _whisper(text: String, under: Rect2) -> void:
	# Out of the tree at once, not at the end of the frame: a queued node is
	# still a child, and the new whisper beside it would be renamed.
	if is_instance_valid(_whispered):
		if _whispered.get_parent() != null:
			_whispered.get_parent().remove_child(_whispered)
		_whispered.queue_free()
	if text == "":
		return
	var l := UIKit.block(text, 12, UIKit.INK)
	l.name = "Whisper"
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# As wide as what is said, up to that: two words lay in the middle of a long bar.
	var wide := l.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x + 16.0
	l.custom_minimum_size.x = minf(wide, WHISPER_WIDTH * UIKit.text_scale)
	l.size = Vector2(l.custom_minimum_size.x, 0)
	# On a dark flat: what the door says comes out across the cup and the edge of the table.
	var flat := UIKit.surface(Color(UIKit.BG, 0.92), Color(UIKit.GOLD, 0.55), 1, 0)
	flat.set_content_margin_all(5)
	l.add_theme_stylebox_override("normal", flat)
	add_child(l)
	_whispered = l
	var screen := get_viewport_rect().size
	l.position = Vector2(clampf(under.get_center().x - l.custom_minimum_size.x * 0.5, 8.0, screen.x - l.custom_minimum_size.x - 8.0),
		minf(under.end.y + 6.0, screen.y - 60.0))
	# On a phone the hand begins just under the table's edge: over the cards it hid their prices.
	if Shape.low():
		l.position.y = minf(l.position.y, _held.global_position.y - l.get_combined_minimum_size().y - 2.0)
	if UIKit.motion_off():
		get_tree().create_timer(WHISPER_FOR).timeout.connect(l.queue_free)
		return
	l.modulate.a = 0.0
	var t := UIKit.bound_tween(l)
	t.tween_property(l, "modulate:a", 1.0, UIKit.dur(0.25))
	t.tween_interval(WHISPER_FOR)
	t.tween_property(l, "modulate:a", 0.0, UIKit.dur(0.6))
	t.tween_callback(l.queue_free)


# ── said once ───────────────────────────────────────────────────────────

## WHAT THE ROOM SAYS ONCE, to somebody who has never sat here, when it is true of what is
## in front of them: one line, and a light round the thing it is about. It stays until they
## do something, it stops nothing, and it is never said again (Profile.may_tell()).
##
## One while nothing is laid and one after a card, a reading; and the order whenever it shows,
## because it is the whole game and a figure does not move every time. There is no order to
## them but this one, which is how badly not knowing it costs.
const LESSONS := ["last", "composure", "energy", "sign", "order"]
## Read before it counts as told: somebody quicker than this gets it the next reading.
const TOLD_AFTER := 1.6
## After the hand has been dealt, or nobody looks at it.
const TELL_AFTER := 1.1

static var _taught := ""
static var _taught_what := ""
var _lesson: Control
var _about: Array = []


func _teach(f: Dictionary, sim: Dictionary) -> void:
	var this := "%s|%s|%s" % [Run.visit(), f["turn"], f["cross"].is_empty()]
	if _taught == this:
		# Told there were energy left, and laid another: done is as good as read.
		if _taught_what == "energy" and f["cross"].size() > 1:
			Profile.told("energy")
	for id: String in LESSONS:
		if not Profile.may_tell(id) or (_taught == this and id != "order"):
			continue
		var what := _lesson_of(id, f, sim)
		if what.is_empty():
			continue
		var wait := TELL_AFTER if f["cross"].is_empty() and not UIKit.motion_off() else 0.25
		# A card their sign took is news already, and in the same place on a phone.
		if find_child("Slipped", true, false) != null:
			wait += SLIP_FOR + 0.8
		UIKit.after(wait, _tell.bind(id, this, what))
		return


## {line, about: the controls it is about}, or nothing when it is not the moment.
func _lesson_of(id: String, f: Dictionary, sim: Dictionary) -> Dictionary:
	var laid: Array = f["cross"]
	match id:
		"last":
			if laid.is_empty() and int(f["turn"]) >= int(f["turns"]):
				return {"line": I18n.t("This is the last reading. If they leave as they came, it all ends here."), "about": [_gauge.get_parent()]}
		"composure":
			if laid.is_empty() and int(f["hp"]) < int(f["max"]):
				return {"line": I18n.t("This is their composure. You have %d readings to fill it.") % (int(f["turns"]) - int(f["turn"]) + 1), "about": [_gauge.get_parent()]}
		"energy":
			if laid.size() == 1 and int(f["energy"]) > 0 and f["hand"].any(func(c): return int(c.get("cost", 0)) <= int(f["energy"])):
				return {"line": I18n.t("You have energy left: say something more first. It comes back every reading."), "about": [_held.get_node("Energy").get_child(1)]}
		"sign":
			if _sign_acts(f, sim):
				return {"line": I18n.t("That is their sign. It bends one rule for the whole visit."), "about": [_rules.get_child(0)]}
		"order":
			var moved := _moved(f, sim)
			if not moved.is_empty():
				return {"line": I18n.t("A figure has changed: the order counts. %s gives you the last card again.") % I18n.t("TAKE IT BACK"), "about": moved}
	return {}


## Their sign has taken a card, or something off what is laid. Silent while a card nobody has said is
## in it: that figure is a secret (_the_state()).
func _sign_acts(f: Dictionary, sim: Dictionary) -> bool:
	if f["cross"].is_empty():
		return f.get("taken", null) != null
	if not f["cross"].all(func(c): return Profile.knows_card(c)):
		return false
	var without := f.duplicate()
	without["quirk"] = {}
	return int(sim.get("absorbed", 0)) > 0 or int(Rules.simulate(Run.run_ctx(), without)["applied"]) != int(sim["applied"])


## The figures of the cards already laid that the last one has changed.
func _moved(f: Dictionary, sim: Dictionary) -> Array:
	var laid: Array = f["cross"]
	if laid.size() < 2 or not Run.can_unlay():
		return []
	var before := f.duplicate()
	before["cross"] = laid.slice(0, -1)
	var was: Array = Rules.simulate(Run.run_ctx(), before)["rows"]
	var out := []
	for i in was.size():
		if Profile.knows_card(laid[i]) and i < _chips.size() and was[i]["total"] != sim["rows"][i]["total"]:
			out.append(_chips[i].get_meta("worth"))
	return out


func _tell(id: String, this: String, what: Dictionary) -> void:
	if not is_inside_tree() or _revealing or is_instance_valid(_lesson):
		return
	# On a phone the rules fold away when a card is looked at: this line is about one.
	if id == "sign":
		_rules.visible = true
	_lesson = Control.new()
	_lesson.name = "Lesson"
	_lesson.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lesson.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lesson.set_meta("id", id)
	var l := UIKit.block(str(what["line"]), 14, UIKit.INK)
	l.name = "Line"
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", UIKit.font("italic"))
	l.size = Vector2(LESSON_WIDTH * UIKit.text_scale, 0)
	var flat := UIKit.surface(Color(UIKit.BG, 0.94), UIKit.GOLD, 1, 0)
	flat.set_content_margin_all(8 if not Shape.low() else 5)
	l.add_theme_stylebox_override("normal", flat)
	_lesson.add_child(l)
	add_child(_lesson)
	_about = what["about"]
	_lesson.draw.connect(_light)
	_place_lesson()
	if not UIKit.motion_off():
		_lesson.modulate.a = 0.0
		UIKit.bound_tween(_lesson).tween_property(_lesson, "modulate:a", 1.0, UIKit.dur(0.4))
	_taught = this
	_taught_what = id
	_later(TOLD_AFTER, _lesson, func(): Profile.told(id))


const LESSON_WIDTH := 236.0


func _hush() -> void:
	if is_instance_valid(_lesson):
		_lesson.queue_free()


## Every frame while there is one: the plate it is about grows and folds under it, and the
## hand is laid out late.
func _process(_delta: float) -> void:
	if is_instance_valid(_lesson) and not _lesson.is_queued_for_deletion():
		_place_lesson()


## By what it is about, and clear of the hand and of their face. On a phone there is one
## place for all of them: past the person, under the sum.
func _place_lesson() -> void:
	var l: Control = _lesson.get_child(0)
	var wide := LESSON_WIDTH * UIKit.text_scale
	var at := Vector2.ZERO
	var said_to := _said.get_global_rect().end if is_instance_valid(_said) else Vector2.ZERO
	if Shape.low():
		at = Vector2(size.x * 0.5 + FACE_HALF, maxf(58.0 * UIKit.text_scale, said_to.y + 6.0))
		wide = minf(wide, size.x - at.x - 12.0)
	l.size = Vector2(wide, 0)
	l.size.y = l.get_combined_minimum_size().y
	if not Shape.low():
		var plate: Rect2 = (find_child("Plate", true, false) as Control).get_global_rect()
		var seals: float = (_held.get_node("Energy") as Control).global_position.y - 8.0
		at = Vector2(plate.position.x, maxf(plate.end.y, said_to.y) + 8.0)
		if str(_lesson.get_meta("id")) == "energy":
			at.y = maxf(at.y, seals - l.size.y)
		# No room left under what has been said: past the person, over the door.
		if at.y + l.size.y > seals + 1.0:
			at = Vector2(minf(size.x * 0.5 + 190.0 * UIKit.text_scale, size.x - wide - 10.0), plate.position.y)
	l.position = at.round()
	# A card held up has the floor: its words came down over the line on a phone, and half
	# of it was left showing above them.
	var strip: Control = _over.get_node("Strip")
	l.visible = strip.modulate.a == 0.0 or not strip.get_global_rect().intersects(l.get_global_rect())
	_lesson.queue_redraw()


## A light round what it is about, breathing; still, for whoever asked for stillness.
func _light() -> void:
	var glow := 0.85 if UIKit.motion_off() else 0.65 + 0.3 * sin(Time.get_ticks_msec() / 260.0)
	for c in _about:
		if is_instance_valid(c) and c.is_visible_in_tree():
			var r: Rect2 = (c as Control).get_global_rect().grow(3.0)
			_lesson.draw_rect(r, Color(UIKit.GOLD, 0.10 * glow))
			_lesson.draw_rect(r, Color(UIKit.GOLD.lightened(0.3), glow), false, 2.0)


## How long a whisper stays, in seconds, and how wide it is allowed to be.
const WHISPER_FOR := 3.5
const WHISPER_WIDTH := 260.0

var _room: Control
var _whispered: Control


## Face down from the moment it is built, before anything can focus it: focus
## comes before the deal, and a card raised by it is a card shown early.
func _will_deal(face: Control) -> void:
	_to_deal.append(face)
	if not UIKit.motion_off() and not _already_dealt():
		face.set_meta("_dealing", true)
		face.scale.x = 0.0


## WHAT HAS BEEN DEALT ALREADY. `_justDrawn` says which cards the last action
## drew, and it stays said until the next action — so a screen rebuilt with no
## action between (back from the Minitel, the settings, F12) would deal the
## same hand a second time. Remembered across rebuilds, by the moment of the
## fight it was dealt at: the turn, the cards laid so far, and what was drawn.
static var _dealt := ""


func _deal_key() -> String:
	var f: Dictionary = Run.state.get("f", {})
	return "%s|%s|%s|%s" % [Run.visit(), f.get("turn", 0), f.get("cross", []).size(), f.get("_justDrawn", [])]


func _already_dealt() -> bool:
	return _dealt == _deal_key()


## THE CARDS JUST DRAWN COME OFF THE DECK, one after another, and turn over in
## the hand (Feel.deal()). Hidden at once — by width, see Feel.deal() — so no
## card shows for the frame before the deal starts; dealt a frame later, once
## the fan has been laid out and each card knows where it is going.
func _deal_in() -> void:
	var faces := _to_deal
	_to_deal = []
	if faces.is_empty() or _already_dealt():
		return
	_dealt = _deal_key()
	# With motion off the cards are simply there; the click of each still is.
	if UIKit.motion_off():
		for face in faces:
			_deal_sound(0.0)
		return
	# Two frames on, through a signal rather than an await: laying a card in the
	# first of them frees this screen, and a connection to a freed node is
	# dropped where a suspended function would be resumed on nothing.
	get_tree().process_frame.connect(_deal_after.bind(faces, 2), CONNECT_ONE_SHOT)


func _deal_after(faces: Array, frames: int) -> void:
	# Taken off the screen without being freed — a test that builds a screen
	# and removes it — has nowhere to deal to, and no tree to wait on.
	if not is_inside_tree():
		return
	if frames > 1:
		get_tree().process_frame.connect(_deal_after.bind(faces, frames - 1), CONNECT_ONE_SHOT)
		return
	var stagger := float(Content.deal.get("stagger", 0.08))
	var n: int = _pile.count if is_instance_valid(_pile) else 0
	for i in faces.size():
		var face: Control = faces[i]
		if not is_instance_valid(face):
			continue
		face.scale.x = 1.0
		var from := Deck.top_rect(get_viewport_rect().size, n)
		var shows: float = Feel.deal(face, i * stagger, from, Deck.PILE_TURN, _settle.bind(face))
		_deal_sound(shows)


## Once a dealt card has turned over: if the pointer or the focus is already on
## it, it comes up as any card under them does. _raise() waited for it.
func _settle(face: Control) -> void:
	if is_instance_valid(face) and face == _up:
		_raise(face, float(face.get_meta("lift", CARD_LIFT)))
	if is_instance_valid(face) and _over.get_node("Strip").get_child(0).get_meta("of", 0) == face.get_instance_id():
		_show_strip(true)


## One click per card dealt, staggered to match the deal animation. Uses the
## same delay the tween does, so a hand riffles rather than arriving as one
## thud — and goes silent with the animations when motion is turned off.
func _deal_sound(delay: float) -> void:
	if UIKit.motion_off() or delay <= 0.0:
		Audio.play("card_draw")
		Feel.play("card_draw")
		return
	UIKit.after(delay, func(): Audio.play("card_draw"))
	Feel.play_later(delay, "card_draw")


func _lay(card_uid: String) -> void:
	Audio.play("card_lay")
	# Before the lay: the screen is rebuilt straight after, and the face goes
	# with it. The burst is on Feel's own layer, so it outlives the rebuild.
	var face = _faces.get(card_uid)
	var card: Dictionary = {}
	for c in Run.state.get("f", {}).get("hand", []):
		if c["uid"] == card_uid:
			card = c
	var affordable := card.is_empty() or int(card.get("cost", 0)) <= int(Run.state["f"]["energy"])
	# WHAT IT BECOMES. Some cards turn into a thing in the room (room.json):
	# the tea into a cup, their coat onto the hook. Decided before the lay, while
	# the face is still on screen to be turned into it.
	var rule: Dictionary = Feel.trace_rule(card, {"affordable": affordable}) if affordable else {}
	if affordable and str(rule.get("becomes", "")) == "":
		Feel.play("card_lay", face if is_instance_valid(face) else null, {"el": _el_of(card)})
	Run.lay_card(card_uid)
	# Only if it was actually laid — a card that could not be paid for stays.
	var laid: bool = not Run.state.get("f", {}).get("hand", []).any(func(c): return c["uid"] == card_uid)
	if laid and not rule.is_empty():
		if bool(rule.get("shakes", false)):
			Run.jolt_room()
			Feel.rumble(str(rule.get("haptic", "")))
		var trace := Run.leave_trace(rule, Feel.arrival_of(rule))
		if not trace.is_empty() and is_instance_valid(face):
			Feel.become(face, rule, RoomTraces.where(trace, get_viewport_rect().size))
		elif not trace.is_empty():
			Feel.rumble(str(rule.get("haptic", "")))
		elif str(rule.get("becomes", "")) != "":
			# Already there — their coat only comes off the once. An ordinary lay.
			Feel.play("card_lay", face if is_instance_valid(face) else null, {"el": _el_of(card)})
	Nav.goto_for_state()


## READ IT resolved the whole reading in one frame and left for the next
## screen. That is where the game's mechanic actually pays off — a line of cards
## chained by their elements, a wall that eats the front of it, and whatever is
## left landing on the person opposite — and all of it happened between two
## frames. Nobody could see the rule they had just used, which is the reason it
## is the hardest thing in the game to learn.
##
## It is read out now, in the order the rule works: card by card with each link
## named, then the wall taking its share, then what actually reaches them.
const REVEAL_LINE := 0.30        ## per card
const REVEAL_FOUND := 1.3        ## more, for a card said for the first time
const REVEAL_WALL := 0.38        ## the wall taking its share
const REVEAL_LAND := 0.55        ## what reaches them
const REVEAL_HOLD := 0.45        ## before the screen changes

## Set for the length of the reveal, so a second READ IT (or the shortcut, or a
## click) skips to the end rather than resolving the reading twice.
var _revealing := false
## The cards laid, as drawn under the sentence, and the bar they fill: see _reveal().
var _chips: Array[Control] = []
var _gauge: Control = null
## The sheet they are on, when there are any.
var _said: PanelContainer = null

## The hand's faces by card uid, so laying a card can put its burst where the
## card WAS — the screen is rebuilt the moment it is laid.
var _sitter: Control
var _faces := {}

## The deck on the table, and the faces just drawn from it, which arrive from
## it once the hand has been laid out (_deal_in()).
var _pile: Control
var _to_deal: Array = []


## What a card cannot say about itself, for Feel's card_states rules: whether it
## can be paid for now, and the link it would make laid next — the same words
## Rules.link_of() and the reading ledger use.
func _feel_ctx(c: Dictionary, f: Dictionary, afford: bool) -> Dictionary:
	var carried := ""
	for laid in f.get("cross", []):
		var e := Rules.el_of(Run.run_ctx(), f, laid)
		if e != "" and not laid.get("neutral", false):
			carried = e
	return {"affordable": afford, "link": Rules.link_of(Run.run_ctx(), f, carried, c), "el": _el_of(c)}


func _el_of(c: Dictionary) -> String:
	if c.is_empty():
		return ""
	return Rules.el_of(Run.run_ctx(), Run.state.get("f", {}), c)


## What one line of the ledger feels like, in order of how much it matters: a
## card going through the wall beats one paid as faith beats a link. A ONCE
## card also smoulders as it is spoken for good.
func _feel_row(at: float, line: Control, row: Dictionary, f: Dictionary) -> void:
	var cross: Array = f.get("cross", [])
	var i := int(row.get("i", -1))
	var card: Dictionary = cross[i] if i >= 0 and i < cross.size() else {}
	var ctx := {"el": str(row.get("el", "")) if row.get("el") != null else ""}
	var event := ""
	if row.get("pierce", false):
		event = "card_pierce"
	elif row.get("bank", false):
		event = "card_bank"
	elif str(row.get("link", "")) in ["same", "turn"]:
		event = "card_link_" + str(row["link"])
	if event != "":
		Feel.play_later(at, event, line, ctx)
	if card.get("exhaust", false):
		Feel.play_later(at, "card_exhaust", line, ctx)


func _unlay() -> void:
	Run.unlay()
	Nav.goto_for_state()


func _read_it() -> void:
	if _revealing:
		_finish_read()
		return
	if UIKit.motion_off():
		_finish_read()
		return
	_revealing = true
	_hush()
	_put_down()
	_reveal()


func _finish_read() -> void:
	_revealing = false
	Audio.play("reading_resolve")
	Run.read_it()
	Nav.goto_for_state()


## THE READING, READ OUT, WHERE IT LIES. Each card laid lights up in its turn and what it
## paid goes onto one number, with the rule that paid it written under; the wall takes its
## share off it, and what is left goes to them.
##
## It was a ledger in a window over the whole screen, every reading: it said the names of
## the cards a third time, and stood in front of the person at the moment they heard it.
func _reveal() -> void:
	var f: Dictionary = Run.state["f"]
	var sim: Dictionary = Rules.simulate(Run.run_ctx(), f)
	var rows: Array = sim.get("rows", [])
	var over := Control.new()
	over.name = "Reveal"
	over.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Eats clicks, so the cards underneath cannot be played mid-reading.
	over.mouse_filter = Control.MOUSE_FILTER_STOP
	over.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			_finish_read()
	)
	add_child(over)
	# The hand is done with, and a card in it that has the focus is raised over everything.
	var hand: Control = find_child("Held", true, false)
	if hand != null:
		UIKit.bound_tween(hand).tween_property(hand, "modulate:a", 0.0, UIKit.dur(0.18))

	for chip in _chips:
		if is_instance_valid(chip):
			chip.modulate.a = 0.35
	# On the cloth the hand has just left, where a card never puts anything down: higher up
	# the number stood on the tablecloth, and on a phone across the light of the Minitel.
	var spot := Vector2(size.x * 0.5, _held.global_position.y + 24.0)
	var sum := _big(over, 74, UIKit.GOLD.lightened(0.15), "bold")
	var why := _big(over, 19, UIKit.INK, "bold")
	# A rule said in full is a sentence or two: on one line it grew to the right of its
	# own middle, and across the tentacles.
	why.autowrap_mode = TextServer.AUTOWRAP_WORD
	why.size.x = minf(why.size.x, size.x - 48.0)
	var tall := 90.0 * UIKit.text_scale
	sum.position = spot - Vector2(sum.size.x * 0.5, 0.0)
	why.position = spot + Vector2(-why.size.x * 0.5, tall)

	var at := 0.05
	var so_far := 0
	for k in rows.size():
		var row: Dictionary = rows[k]
		so_far += int(row.get("total", 0))
		var chip: Control = _chips[k] if k < _chips.size() else null
		# SAID FOR THE FIRST TIME, and so found out: its number, and the rule in full.
		var card: Dictionary = f["cross"][k]
		var found := not Profile.knows_card(card)
		var rule := UIKit.card_rule(card) if found else ""
		_strike(at, sum, "+%d" % so_far, why, rule if rule != "" else _why_of(row), UIKit.el_color(str(row.get("el", ""))).lightened(0.2), chip)
		if found and chip != null:
			var worth: Label = chip.get_meta("worth")
			_later(at, worth, func(): worth.text = "+%s" % row.get("total", 0))
		_beat(at, "card_lay")
		_feel_row(at, chip.get_meta("worth") if chip != null else sum, row, f)
		at += REVEAL_LINE + (REVEAL_FOUND if rule != "" else 0.0)

	# The wall, which is the part players get wrong. It is only shown when it
	# actually took something — a line saying "the wall held off 0" teaches the
	# opposite of the rule.
	var absorbed := int(sim.get("absorbed", 0))
	var applied := int(sim.get("applied", 0))
	if absorbed > 0:
		at += REVEAL_WALL - REVEAL_LINE
		_strike(at, sum, "+%d" % applied, why, "%s  −%d" % [I18n.t("Their denial holds it off"), absorbed], UIKit.RED.lightened(0.2), null)
		Feel.play_later(at, "wall_absorb", sum)

	# And what actually reaches them, which is the number that mattered all along: it
	# goes to the bar it fills.
	at += REVEAL_LAND
	if applied > 0:
		var to := _gauge.get_global_rect().get_center() - Vector2(sum.size.x, tall) * 0.5
		_later(at, sum, func():
			why.text = ""
			var t := UIKit.bound_tween(sum).set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			t.tween_property(sum, "position", to, UIKit.dur(REVEAL_HOLD))
			t.tween_property(sum, "scale", Vector2.ONE * 0.35, UIKit.dur(REVEAL_HOLD))
			t.tween_property(sum, "modulate:a", 0.0, UIKit.dur(0.12)).set_delay(UIKit.dur(REVEAL_HOLD - 0.12)))
		Feel.play_later(at, "reading_resolve", _gauge)
	else:
		_strike(at, sum, "+0", why, I18n.t("Nothing reaches them"), UIKit.DIM, null)
	_beat(at, "reading_resolve")
	UIKit.after(at + REVEAL_HOLD, func():
		if _revealing:
			_finish_read()
	)


## The rule that paid a card, in a word or two: the link it made and what else it did.
## Written like any sentence: the link was in capitals and the rest was not.
func _why_of(row: Dictionary) -> String:
	var parts: Array[String] = []
	if str(row.get("link", "")) not in ["", "flat"]:
		parts.append(I18n.t(str(row["link"])).to_lower())
	# One phrase at a time: "opens · past denial" is two, and no locale has the pair.
	for n in str(row.get("note", "")).split(" · ", false):
		parts.append(I18n.t(n))
	var told := " · ".join(parts)
	return told.left(1).to_upper() + told.substr(1)


## Words in the open, over the room: outlined, centred on their own width.
func _big(over: Control, px: int, tint: Color, face: String) -> Label:
	var l := UIKit.label("", px, tint)
	l.add_theme_font_override("font", UIKit.font(face))
	l.add_theme_color_override("font_outline_color", Color(UIKit.BG, 0.9))
	l.add_theme_constant_override("outline_size", maxi(6, px / 6))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size = Vector2(620.0, px * 1.3) * UIKit.text_scale
	l.pivot_offset = l.size * 0.5
	over.add_child(l)
	return l


## At `at`: the number becomes `text` and jumps, `reason` is under it, and the card it
## came from lights up.
func _strike(at: float, sum: Label, text: String, why: Label, reason: String, tint: Color, chip: Control) -> void:
	_later(at, sum, func():
		sum.text = text
		why.text = reason
		why.add_theme_color_override("font_color", tint)
		_jump(sum, 1.28)
		if is_instance_valid(chip):
			# The line lights, and its figure jumps: a whole line did, off its sheet.
			chip.modulate.a = 1.0
			var worth: Label = chip.get_meta("worth")
			worth.pivot_offset = worth.size * 0.5
			_jump(worth, 1.35))


func _jump(c: Control, to: float) -> void:
	c.scale = Vector2.ONE * to
	UIKit.bound_tween(c).tween_property(c, "scale", Vector2.ONE, UIKit.dur(0.24)) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## `what`, `delay` seconds from now, on a clock that dies with `on`.
func _later(delay: float, on: Control, what: Callable) -> void:
	var t := UIKit.bound_tween(on)
	t.tween_interval(UIKit.dur(delay))
	t.tween_callback(what)


## One sound, `delay` seconds from now. Same shape as _deal_sound().
func _beat(delay: float, event: String) -> void:
	UIKit.after(delay, func(): Audio.play(event))


## Whether there is nothing to choose or to count, and a code may be shown: Slips.gd.
func quiet() -> bool:
	return Run.state.get("f", {}).get("cross", []).is_empty() and not _revealing and not is_instance_valid(_up)


func _unhandled_input(event: InputEvent) -> void:
	# Any key at all skips the reading being read out. A player on their
	# fortieth reading knows what the wall does.
	if _revealing and (event is InputEventKey or event is InputEventJoypadButton) \
			and event.is_pressed() and not event.is_echo():
		get_viewport().set_input_as_handled()
		_finish_read()
		return
	# The header first: it swallows everything while the deck or the rules are open
	# over this screen, and R asked first read the hand out from behind them.
	if RunHeader.handle_shortcut(event, self):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("parlour_read"):
		get_viewport().set_input_as_handled()
		_read_it()
