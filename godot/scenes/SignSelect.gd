extends Control

## Loaded by path, not by `class_name` — a bare name does not resolve on a fresh
## clone. See autoload/Content.gd's header for why, and never change these back.
const UIKit := preload("res://scenes/UIKit.gd")
const Table := preload("res://scenes/Table.gd")


## CHOOSE A SIGN, AND THEN READ ABOUT IT. The screen printed every reader's rule, line
## and cards at once: thirteen descriptions to read before touching one. It is a tray of
## medallions now, and beside it the one you are on.

## A medallion in the tray, and the picture's own shape.
const MEDAL := Vector2(96, 122)
const MEDAL_LOW := Vector2(82, 84)
const ACROSS := 5
## How wide what there is to know about one of them is.
const ABOUT := 540.0
const ABOUT_LOW := 424.0

var _at := 0
var _tiles: Array[PanelContainer] = []
var _about: VBoxContainer
var _begin: Button


func _ready() -> void:
	var low := Shape.low()
	var root := UIKit.root_control(Table.VIEW_WALL)
	add_child(root)
	var m := UIKit.margin(32)
	root.add_child(m)
	var v := UIKit.vbox(6 if low else 16)
	m.add_child(v)

	# A HEADING AND A WAY BACK, on the same line. This screen had neither a run
	# header nor an exit: pressing BEGIN on the menu — by accident or to see what
	# was here — left a player on a screen whose only move was forward into a run.
	# Nothing is lost by going back; the run is not made until a reader is picked.
	var top := UIKit.hbox(14)
	var heading := UIKit.block(I18n.t("CHOOSE YOUR SIGN"), 22 if low else 26, UIKit.GOLD)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(heading)
	top.add_child(_which_evening())
	var back := UIKit.button(I18n.t("BACK"), func(): Nav.goto_main_menu())
	back.add_to_group(UIKit.WAY_OUT)
	top.add_child(back)
	v.add_child(top)

	var both := UIKit.hbox(14 if low else 32)
	both.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(both)

	# The tray scrolls: a pack can add any number of readers.
	var scroll := UIKit.scroll()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	both.add_child(scroll)
	var tray := GridContainer.new()
	# As many as there is room for: a large text setting widens both halves.
	var gap := 4.0 if low else 10.0
	var each := _medal().x + (8.0 if low else 12.0) + gap
	var room := get_viewport_rect().size.x - 64.0 - _about_wide() - (14.0 if low else 32.0) - 20.0
	tray.columns = clampi(int((room + gap) / each), 2, ACROSS)
	tray.add_theme_constant_override("h_separation", 4 if low else 10)
	tray.add_theme_constant_override("v_separation", 4 if low else 10)
	tray.size_flags_horizontal = Control.SIZE_SHRINK_CENTER | Control.SIZE_EXPAND
	scroll.add_child(tray)
	for i in Content.readers.size():
		tray.add_child(_medallion(i))

	var plate := UIKit.plate(12 if low else 22, 0.84)
	plate.custom_minimum_size.x = _about_wide()
	both.add_child(plate)
	var side := UIKit.vbox(6 if low else 14)
	plate.add_child(side)
	_about = UIKit.vbox(5 if low else 10)
	_about.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# In a scroll that is not needed at the ordinary text size: whatever a pack or a
	# large text setting makes of the words, BEGIN stays on the screen.
	var words := UIKit.scroll()
	words.name = "Words"
	words.size_flags_vertical = Control.SIZE_EXPAND_FILL
	words.add_child(_about)
	side.add_child(words)
	side.add_child(_before_you_start())
	_begin = UIKit.button(I18n.t("BEGIN A READING"), func(): _pick(_at))
	_begin.name = "Begin"
	_begin.custom_minimum_size.y = 40 if low else 50
	UIKit.style_primary(_begin)
	side.add_child(_begin)

	_show(0)
	# The tray, not the screen: focus_first takes the first focusable thing in tree
	# order, which would be the way out.
	UIKit.focus_first(tray)


func _medal() -> Vector2:
	return (MEDAL_LOW if Shape.low() else MEDAL) * lerpf(1.0, UIKit.text_scale, 0.4)


func _about_wide() -> float:
	return ABOUT_LOW if Shape.low() else ABOUT * lerpf(1.0, UIKit.text_scale, 0.6)


## One reader in the tray: their medallion and their name. Being on it shows them;
## pressing it goes to BEGIN, so a press never starts a run nobody has read about.
func _medallion(i: int) -> Control:
	var r: Dictionary = Content.readers[i]
	var locked: bool = Profile.reader_locked(r)
	# AN EMPTY PLACE ON THE WALL says nothing: not a name, nor a lock, nor the colour of an element.
	var hidden: bool = Profile.reader_hidden(r)
	var tile := UIKit.panel_button([], func(): _begin.grab_focus() if not _begin.disabled else _show(i), true, "", null, Color(UIKit.GOLD, 0.0) if hidden else _tint(r))
	tile.name = "Reader%d" % i
	tile.size_flags_horizontal = Control.SIZE_FILL
	(tile.get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(4 if Shape.low() else 6)
	for c in tile.get_children():
		tile.remove_child(c)
		c.free()
	var col := UIKit.vbox(2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var size := _medal()
	col.add_child(_niche(size) if hidden else _likeness(r, size, locked))
	if locked and not hidden:
		_mark_how_far(col.get_child(0), r)
	var name_ := UIKit.label("" if hidden else I18n.reader_field(r, "name"), 11 if Shape.low() else 13, Color(UIKit.INK, 0.8) if locked else UIKit.INK)
	# A long name is set smaller rather than cut: "Le Serpentai…" on a phone. One of several
	# words that would have to be very small goes on two lines at the size of the others, and
	# the picture gives it the second.
	var px := name_.get_theme_font_size("font_size")
	var face := name_.get_theme_font("font")
	if face.get_string_size(name_.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x > size.x:
		name_.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_.add_theme_constant_override("line_spacing", -4)
		var lines := roundi(face.get_multiline_string_size(name_.text, HORIZONTAL_ALIGNMENT_CENTER, size.x, px).y / face.get_height(px))
		(col.get_child(0) as Control).custom_minimum_size.y -= (lines - 1) * (face.get_height(px) - 4.0)
	while px > 8 and name_.autowrap_mode == TextServer.AUTOWRAP_OFF and face.get_string_size(name_.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > size.x:
		px -= 1
	name_.add_theme_font_size_override("font_size", px)
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if name_.autowrap_mode == TextServer.AUTOWRAP_OFF:
		name_.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_.custom_minimum_size.x = size.x
	col.add_child(name_)
	tile.add_child(col)
	tile.focus_entered.connect(_show.bind(i))
	_tiles.append(tile)
	return tile


func _tint(r: Dictionary) -> Color:
	return UIKit.GOLD if bool(r.get("wild", false)) else UIKit.el_color(str(r.get("el", "")))


## Their picture, or their sign when nobody has drawn one.
func _likeness(r: Dictionary, size: Vector2, locked: bool) -> Control:
	var face := Art.reader_texture(r)
	var out: Control
	if face != null:
		var pic := TextureRect.new()
		pic.texture = face
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		out = pic
	else:
		out = CenterContainer.new()
		var badge := UIKit.icon_badge("sign", str(r.get("k", "")), int(size.x * 0.7), _tint(r))
		# A pack's reader may have neither: their initial, in their own colour.
		out.add_child(badge if badge != null else UIKit.label(str(r.get("name", "?")).trim_prefix("The ").left(1), int(size.x * 0.5), _tint(r)))
	out.custom_minimum_size = size
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if locked:
		out.modulate = Color(1, 1, 1, 0.35)
	return out


func _niche(size: Vector2) -> Control:
	var pic := TextureRect.new()
	pic.texture = Art.ui_texture("niche")
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.custom_minimum_size = size
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.modulate = Color(1, 1, 1, 0.7)
	return pic


## How far along a shut one is, on the sill of its niche. Over the picture, at full
## strength: the picture is what is in the dark.
func _mark_how_far(likeness: Control, r: Dictionary) -> void:
	var p: Dictionary = Profile.progress(r.get("unlock", null))
	if p.is_empty():
		return
	var bar := UIKit.measure(p["now"], p["of"], 0.0, 8.0)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 10
	bar.offset_right = -10
	bar.offset_top = -9
	bar.offset_bottom = -1
	# Its own strength, under a parent that is mostly see-through.
	likeness.self_modulate = likeness.modulate
	likeness.modulate = Color.WHITE
	for c in likeness.get_children():
		(c as Control).modulate = likeness.self_modulate
	likeness.add_child(bar)


## Everything there is to know about reader `i`, and nobody else.
func _show(i: int) -> void:
	_at = i
	for k in _tiles.size():
		# Which one is chosen stays lit when the focus has gone on to BEGIN.
		_tiles[k].modulate = Color.WHITE if k == i else Color(0.84, 0.81, 0.80)
	for c in _about.get_children():
		_about.remove_child(c)
		c.queue_free()
	var low := Shape.low()
	var r: Dictionary = Content.readers[i]
	var locked: bool = Profile.reader_locked(r)
	_begin.disabled = locked
	if Profile.reader_hidden(r):
		var nobody := UIKit.block(I18n.t("Nobody is standing here."), 18, UIKit.DIM)
		nobody.add_theme_font_override("font", UIKit.font("italic"))
		_about.add_child(nobody)
		return
	var kind := "every" if bool(r.get("wild", false)) else str(r["el"])
	var head := UIKit.hbox(12)
	head.add_child(UIKit.label(I18n.reader_field(r, "name"), 22 if low else 28, UIKit.INK))
	head.add_child(UIKit.kind_row(kind, 20 if low else 24, UIKit.kind_color(kind)))
	_about.add_child(head)
	_about.add_child(UIKit.block(I18n.reader_field(r, "rule"), 14 if low else 17, UIKit.INK))
	# SHUT: what they do, what opens them, and how far along that is. Their cards and what is
	# said of them are for whoever has opened them.
	if locked:
		_about.add_child(_the_door(r))
		return
	# A phone has room for what they do, or for what is said of them.
	if not low:
		var line := UIKit.block(I18n.reader_field(r, "line"), 14, UIKit.DIM)
		line.add_theme_font_override("font", UIKit.font("italic"))
		_about.add_child(line)
	# THE TWO CARDS THAT ARE THEIRS, as cards. Their names said nothing to anybody who
	# had not met them; what each does is a hover away, as everywhere.
	var cards := UIKit.hbox(12)
	cards.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	for n in r.get("deck", []):
		var c: Dictionary = Content.get_card(str(n))
		if not c.is_empty():
			var face := UIKit.big_card(c, 0.68 if low else 0.98)
			cards.add_child(face)
	_about.add_child(cards)


func _the_door(r: Dictionary) -> Control:
	var low := Shape.low()
	var box := UIKit.vbox(4 if low else 8)
	box.name = "Door"
	box.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var wants := UIKit.block(Profile.unlock_text(r.get("unlock", null)), 17 if low else 22, UIKit.GOLD)
	wants.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(wants)
	var p: Dictionary = Profile.progress(r.get("unlock", null))
	if not p.is_empty():
		var bar := UIKit.measure(p["now"], p["of"], 230.0 if low else 320.0, 14.0 if low else 18.0)
		bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(bar)
		var how := UIKit.block(I18n.t("%d of %d") % [p["now"], p["of"]], 15, UIKit.INK)
		how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(how)
	return box


## The two things that are decided before a run rather than during it: how hard
## it will be, and which evening it will be.
##
## Both here rather than in Settings, because neither is a preference — they are
## part of the run, they are written into the save, and changing them means
## starting again. A difficulty buried in an options menu is one nobody finds.
var _seed_field: LineEdit
var _level := 0


## THE SEED. Every roll a run makes comes out of it, so this box is the whole run: hand
## it to somebody else and they play the same three nights. Behind a button, because
## hardly anybody has one to type and everybody was reading a field about it.
##
## "WHICH EVENING", not "THE EVENING", which is what the agenda on the map is headed.
func _which_evening() -> Control:
	var both := UIKit.hbox(0)
	_seed_field = LineEdit.new()
	UIKit.style_field(_seed_field)
	_seed_field.placeholder_text = I18n.t("leave empty for a new one")
	_seed_field.custom_minimum_size.x = 260 * UIKit.text_scale
	_seed_field.visible = false
	var ask := UIKit.button(I18n.t("WHICH EVENING"), func(): pass)
	ask.name = "WhichEvening"
	ask.pressed.connect(func():
		_seed_field.visible = true
		_seed_field.grab_focus()
		ask.visible = false
	)
	both.add_child(ask)
	both.add_child(_seed_field)
	return both


func _before_you_start() -> Control:
	var box := UIKit.vbox(4 if Shape.low() else 8)

	# THE LADDER. A run is three nights and twenty-four knocks, and once you have
	# finished it there is nothing further to reach for — the shortage every
	# roguelike solves the same way. Levels are cumulative and unlock by runs
	# FINISHED, won or lost, because losing a run teaches you as much.
	var rungs: Array = Content.difficulty
	if rungs.size() > 1:
		_level = clampi(int(Profile.get_stat("best_level")), 0, rungs.size() - 1)
		while _level > 0 and not Run.level_open(rungs[_level]):
			_level -= 1
		var row := UIKit.hbox(10)
		row.add_child(UIKit.label(I18n.t("HOW HARD"), 11, UIKit.GOLD))
		var what := UIKit.label("", 12, UIKit.INK)
		# Centred in a box of its own, so the two buttons sit either side of the
		# name instead of a hand's width apart with the words against the left
		# edge of the gap between them.
		what.custom_minimum_size.x = (200 if Shape.low() else 240) * UIKit.text_scale
		what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		what.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var explain := UIKit.block("", 11, UIKit.DIM)
		var show := func() -> void:
			var rung: Dictionary = rungs[_level]
			var open: bool = Run.level_open(rung)
			what.text = "%d · %s" % [_level, I18n.t(str(rung.get("name", "")))]
			what.add_theme_color_override("font_color", UIKit.INK if open else UIKit.DIM)
			# The ordinary week has nothing to explain.
			explain.visible = _level > 0
			explain.text = I18n.t(str(rung.get("text", ""))) if open else \
				I18n.t("Evenings finished: %d of %d") % [int(Profile.get_stat("runs_finished")), int(rung.get("unlock_at", 0))]
			explain.add_theme_color_override("font_color", UIKit.DIM if open else UIKit.GOLD)
		var down := UIKit.button("−", func():
			_level = clampi(_level - 1, 0, rungs.size() - 1)
			show.call()
		)
		var up := UIKit.button("+", func():
			_level = clampi(_level + 1, 0, rungs.size() - 1)
			show.call()
		)
		for b: Button in [down, up]:
			b.custom_minimum_size.x = 44
		row.add_child(down)
		row.add_child(what)
		row.add_child(up)
		# WIRED TO EACH OTHER BY HAND, which is not decoration. Godot's own
		# directional search from + going left picks the SEED FIELD on the row
		# below: that field's rect overlaps the + horizontally, so "left" finds
		# it at almost no distance while − sits 240px away on the far side of the
		# difficulty's name. Measured by walking the screen with real key
		# presses — NOTHING on it could reach −, from any direction, so the
		# ladder only ever went up for a player without a mouse.
		#
		# After both are in the row, not before: a relative path between two
		# nodes that do not share a parent yet is not a path to anything.
		down.focus_neighbor_right = down.get_path_to(up)
		up.focus_neighbor_left = up.get_path_to(down)
		box.add_child(row)
		box.add_child(explain)
		show.call()

	return box


func _pick(i: int) -> void:
	_start(i)
	Nav.goto_for_state()


func _start(i: int) -> void:
	# The run is REMADE here, with the seed and the level from the boxes above.
	# The menu already built a fresh state to get this screen on screen; that
	# one was made before the player had said anything about which evening they
	# wanted, so it is not the one they play.
	var rungs: Array = Content.difficulty
	var level: int = _level if (not rungs.is_empty() and Run.level_open(rungs[_level])) else 0
	Run.state = Run.fresh(_seed_field.text if _seed_field != null else "", level)
	Run.pick_reader(i)
	if Profile.first_evening() and (_seed_field == null or _seed_field.text.strip_edges() == ""):
		Run.gentle_first()
