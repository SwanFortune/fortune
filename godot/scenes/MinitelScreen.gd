## The Minitel terminal. Dial 3615, type a code, press ENVOI.
##
## The screen is a thin shell over autoload/Minitel.gd — it composes what the
## player typed, hands it to submit(), and prints what comes back. It holds no
## rules of its own on purpose: the tests drive Minitel directly, so anything
## that lived here would be untested by construction.
##
## The PREFIX is a field and not decoration on the case, so that another number can be
## tried and refused; it is dialled already, because what a player came to type is the
## code, and four digits before every one of them was a toll.
extends Control

## Loaded by path, not by `class_name` — see autoload/Content.gd's header.
const UIKit := preload("res://scenes/UIKit.gd")
const Table := preload("res://scenes/Table.gd")

## The terminal's own palette, local to this screen. Everything else in the
## game is ink-on-dark parchment; this is lit from inside, by whatever runs in it.
const PHOSPHOR := Color(0.62, 0.95, 0.78)
const PHOSPHOR_DIM := Color(0.62, 0.95, 0.78, 0.5)
const PHOSPHOR_WARN := Color(0.95, 0.78, 0.42)

## The machine itself, a picture (room/minitel_front, art/ink/room.py) with a
## dark tube the game prints on. Where the glass is in it comes from the same drawing,
## by way of layout.json.
##
## Over it lies room/minitel_glow: the sap and the caps, alone, on black. The
## machine is alive, and this is how it says so (sap.gdshader): the light runs from
## the roots up to the caps, which open one after another, and all of it runs brighter
## while a page is coming in.
const MACHINE_HEIGHT := 652.0
const GLOW_REST := 0.20
const GLOW_FULL := 0.46
## How many times brighter it is as a page comes in.
const GLOW_BUSY := 1.7
const SPORES := 10
## How tall a picture is on the glass, and the squares it is made of.
const PICTURE_HEIGHT := 170.0
const PICTURE_CELL := 3.0
const GLASS_PAD := 20.0
## How round the roots make the corners of the glass.
const GLASS_ROUND := 46.0
## What there is to press, beside the machine rather than under it.
const PANEL_WIDTH := 430
## The last few found are keys; older ones are in the directory.
const UNTRIED_SHOWN := 6

var _return_scene: String = "res://scenes/MainMenu.tscn"

## The last submit()'s result, or {} before the first one. Only ever produced
## by Minitel.submit() — this screen never builds one itself.
var _last: Dictionary = {}

var _prefix_field: LineEdit
var _code_field: LineEdit

## Which page of the last answer is on the tube.
var _page := 0
## Whether the next fill of the tube prints at the line's speed: only when
## something new arrives, never when the screen is merely rebuilt.
var _arriving := false
var _lines_box: VBoxContainer
var _page_mark: Label
var _keys: Dictionary = {}
var _print_tween: Tween
## 0..1, how far the ring a new page makes on the glass has spread.
var _ring := 1.0
var _skin: Control
var _glow: TextureRect
var _motes: Control
var _drawn := -1


func _ready() -> void:
	if Nav.minitel_return_scene != "":
		_return_scene = Nav.minitel_return_scene
	_build()


func _build() -> void:
	for c in get_children():
		c.queue_free()

	var root := UIKit.root_control(Table.VIEW_WALL)
	add_child(root)
	var m := UIKit.margin(32)
	root.add_child(m)

	var row := UIKit.hbox(14 if Shape.low() else 36)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m.add_child(row)
	# As wide as the panel leaves it. A picture wider than that goes off to the left,
	# branches first: it pushed the keys off the right of the window instead.
	var machine := _terminal()
	var berth := Control.new()
	var panel := 300 if Shape.low() else PANEL_WIDTH
	berth.custom_minimum_size = Vector2(minf(machine.custom_minimum_size.x,
		float(ProjectSettings.get_setting("display/window/size/viewport_width")) - 64.0 - 36.0 - PANEL_WIDTH), machine.custom_minimum_size.y)
	berth.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	berth.mouse_filter = Control.MOUSE_FILTER_IGNORE
	machine.position.x = berth.custom_minimum_size.x - machine.custom_minimum_size.x
	if Shape.low():
		# On a phone, close to the glass: the roots and the keyboard run off.
		var glass: Control = machine.find_child("Glass", true, false)
		berth.custom_minimum_size = Vector2(518, 452)
		berth.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		berth.clip_contents = true
		machine.position = berth.custom_minimum_size * Vector2(0.5, 0.48) - (glass.position + glass.size * 0.5)
	berth.add_child(machine)
	row.add_child(berth)

	var plate := UIKit.plate()
	plate.custom_minimum_size.x = panel
	plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(plate)
	var outer := UIKit.vbox(14)
	plate.add_child(outer)

	outer.add_child(UIKit.block(I18n.t("MINITEL"), 26, UIKit.GOLD))
	# A phone has not the height for the story and a row of codes.
	if not Shape.low():
		outer.add_child(UIKit.block(
			I18n.t("It took root on the sideboard, where the telephone used to be. Nobody paid the bill, and it never stopped growing."),
			12, UIKit.DIM))
	outer.add_child(_composer())
	outer.add_child(_function_keys())
	var found := _found()
	if found != null:
		outer.add_child(found)

	var actions := UIKit.hbox(10)
	actions.add_child(UIKit.button(I18n.t("HANG UP"), _back))
	outer.add_child(actions)

	# The CODE: the number before it is dialled already.
	if _code_field != null:
		_code_field.call_deferred("grab_focus")
	else:
		UIKit.focus_first(self)


# ── the tube ────────────────────────────────────────────────────────────

## The printed area. Always says something — before the first dial it prints
## the service's own idle line, so the screen is never a blank rectangle the
## player has to guess at.
func _terminal() -> Control:
	var front: Dictionary = Table.layout().get("minitel_front", {})
	var shape: Array = front.get("size", [1010, 1040])
	var part: Array = front.get("glass", [0.18, 0.15, 0.64, 0.45])
	var stack := Control.new()
	var tall := MACHINE_HEIGHT if not Shape.low() else 740.0
	stack.custom_minimum_size = Vector2(tall * float(shape[0]) / float(shape[1]), tall)
	var glass := Rect2(
		Vector2(part[0], part[1]) * stack.custom_minimum_size, Vector2(part[2], part[3]) * stack.custom_minimum_size)

	var body := TextureRect.new()
	body.texture = Art.room_texture("minitel_front")
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	body.stretch_mode = TextureRect.STRETCH_SCALE
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(body)
	_glow = _sap()
	if _glow != null:
		stack.add_child(_glow)
	stack.add_child(_spores())

	var tube := Control.new()
	tube.name = "Glass"
	tube.position = glass.position
	tube.size = glass.size
	tube.clip_contents = true
	tube.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(tube)

	_lines_box = UIKit.vbox(0)
	_lines_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines_box.position = Vector2(GLASS_PAD, GLASS_PAD)
	_lines_box.size.x = glass.size.x - GLASS_PAD * 2.0
	tube.add_child(_lines_box)

	# The surface of the glass, over what is printed on it.
	var skin := Control.new()
	skin.set_anchors_preset(Control.PRESET_FULL_RECT)
	skin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skin.draw.connect(func(): _draw_glass(skin))
	tube.add_child(skin)
	_skin = skin

	# Which page this is, in the corner of the glass, the way a Minitel printed it.
	_page_mark = UIKit.label("", 12, PHOSPHOR_DIM)
	_page_mark.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_page_mark.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_page_mark.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_page_mark.offset_right = -GLASS_PAD - 6.0
	_page_mark.offset_bottom = -12.0
	tube.add_child(_page_mark)
	_fill_tube()
	return stack


## What shines on the machine, added over it. Null when there is none to add — or
## when somebody has painted the machine and not its light: one drawing's glow on
## another drawing's bark would be lines of light in the wrong places.
func _sap() -> TextureRect:
	var tex := Art.room_texture("minitel_glow")
	if tex == null or not one_hand(Art.path_of("room/minitel_front"), Art.path_of("room/minitel_glow")):
		return null
	var g := TextureRect.new()
	g.name = "Sap"
	g.texture = tex
	g.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.stretch_mode = TextureRect.STRETCH_SCALE
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sap := ShaderMaterial.new()
	sap.shader = load("res://assets/shaders/sap.gdshader")
	sap.set_shader_parameter("rest", GLOW_FULL if UIKit.motion_off() else GLOW_REST)
	sap.set_shader_parameter("full", GLOW_FULL)
	g.material = sap
	return g


## Everything on the machine that lives by itself, on the world's own drawings.
func _process(_delta: float) -> void:
	if Feel.drawing == _drawn or UIKit.motion_off():
		return
	_drawn = Feel.drawing
	if is_instance_valid(_glow):
		(_glow.material as ShaderMaterial).set_shader_parameter("clock", fposmod(Feel.held(Feel.world), 3600.0))
	if is_instance_valid(_motes):
		_motes.queue_redraw()


## Whether two pictures come from the same place: both drawn, or both rendered.
static func one_hand(a: String, b: String) -> bool:
	return a.get_extension() == b.get_extension()


## What the caps let go of: a few cut stars, rising off the top and turning over.
func _spores() -> Control:
	var c := Control.new()
	c.name = "Spores"
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if UIKit.motion_off():
		return c
	_motes = c
	c.draw.connect(func():
		var now := Feel.held(Feel.world)
		for i in SPORES:
			var life := fposmod(now / (7.0 + i % 3) + i * 0.37, 1.0)
			# From under the caps, on the left of the case and on the right.
			var from := Vector2(0.20 + 0.026 * (i % 6), 0.10) if i < 6 else Vector2(0.67 + 0.035 * (i % 4), 0.11)
			var at := (from + Vector2(0.02 * sin(now * 0.7 + i * 2.1), -0.17 * life)) * c.size
			# They swell and shrink, and never fade: they are cut out.
			var r := (3.4 + (i % 3) * 1.4) * sin(PI * life)
			if r < 0.6:
				continue
			var star := PackedVector2Array()
			for k in 8:
				star.append(at + Vector2.from_angle(PI * 0.25 * k + now * 0.6 + i) * r * (1.0 if k % 2 == 0 else 0.36))
			c.draw_colored_polygon(star, PHOSPHOR))
	return c


## The pond, touched: a ring spreads over the glass, and the sap runs bright and
## settles. Played when a page comes in.
func _stir() -> void:
	if UIKit.motion_off():
		return
	_ring = 0.0
	var t := UIKit.bound_tween(_skin)
	t.tween_method(func(v: float):
		_ring = v
		_skin.queue_redraw(), 0.0, 1.0, UIKit.dur(1.3)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _glow != null:
		_glow.modulate.a = GLOW_BUSY
		UIKit.bound_tween(_glow).tween_property(_glow, "modulate:a", 1.0, UIKit.dur(1.6))
		(_glow.material as ShaderMaterial).set_shader_parameter("since", fposmod(Feel.held(Feel.world), 3600.0))


## Prints the current page on the tube — and nothing else on the screen, so a
## key pressed to turn the page keeps its focus (see CLAUDE.md on rebuilding a
## panel from a control's own signal).
func _fill_tube() -> void:
	if _lines_box == null or not is_instance_valid(_lines_box):
		return
	if _print_tween != null and _print_tween.is_valid():
		_print_tween.kill()
	for c in _lines_box.get_children():
		c.queue_free()
	var printed: Array[Label] = []
	var shown := _picture()
	if shown != null:
		_lines_box.add_child(shown)
	for line in _screen_lines():
		# An empty line in a service's text is a deliberate blank row, and a
		# Label with no text collapses to nothing — so it becomes a spacer of
		# one line's height instead, keeping the author's layout.
		if str(line[0]) == "":
			var sp := Control.new()
			sp.custom_minimum_size.y = 14
			_lines_box.add_child(sp)
		else:
			var l := UIKit.block(str(line[0]), 15, line[1])
			l.add_theme_font_override("font", UIKit.font("tube"))
			l.add_theme_font_size_override("font_size", int(23 * UIKit.text_scale))
			_lines_box.add_child(l)
			printed.append(l)
	_lines_box.add_child(_cursor())
	_update_keys()
	if _arriving:
		_arriving = false
		_stir()
		_print(printed)


## THE LINE'S SPEED. Every character arrives in order, at Minitel.chars_per_second(),
## the whole page one stream of text rather than a line at a time. A key press
## finishes it (see _unhandled_input()); with motion off it is simply there.
func _print(labels: Array[Label]) -> void:
	var total := 0
	for l in labels:
		total += l.get_total_character_count()
	if total == 0 or UIKit.motion_off():
		return
	for l in labels:
		l.visible_characters = 0
	_print_tween = create_tween()
	_print_tween.tween_method(_show_up_to.bind(labels), 0.0, float(total),
		UIKit.dur(float(total) / Minitel.chars_per_second()))


func _show_up_to(shown: float, labels: Array[Label]) -> void:
	var left := int(shown)
	for l in labels:
		if not is_instance_valid(l):
			continue
		var n := l.get_total_character_count()
		l.visible_characters = clampi(left, 0, n) if left < n else -1
		left -= n


## Whether the tube is still printing. For the tests, and for the key that
## finishes it.
func printing() -> bool:
	return _print_tween != null and _print_tween.is_valid() and _print_tween.is_running()


## Everything there is to print, at once.
func finish_printing() -> void:
	if printing():
		_print_tween.custom_step(1e6)


## The block cursor sitting under the last line, blinking. A cathode terminal
## with nothing blinking on it looks switched off.
func _cursor() -> Control:
	var caret := ColorRect.new()
	caret.color = PHOSPHOR
	caret.custom_minimum_size = Vector2(10, 15)
	caret.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	caret.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not UIKit.motion_off():
		var t := UIKit.bound_tween(caret)
		t.set_loops()
		t.tween_property(caret, "modulate:a", 0.0, UIKit.dur(0.01)).set_delay(UIKit.dur(0.5))
		t.tween_property(caret, "modulate:a", 1.0, UIKit.dur(0.01)).set_delay(UIKit.dur(0.5))
	return caret


## A breath of light in the middle of the glass, its scan lines, and the rings a
## new page sends across it.
func _draw_glass(c: Control) -> void:
	for i in range(6, 0, -1):
		c.draw_circle(c.size * Vector2(0.5, 0.45), c.size.x * 0.5 * float(i) / 6.0, Color(PHOSPHOR, 0.012))
	var y := 1.0
	while y < c.size.y:
		var into := maxf(maxf(GLASS_ROUND - y, y - (c.size.y - GLASS_ROUND)), 0.0)
		var edge := 3.0 + GLASS_ROUND - sqrt(maxf(GLASS_ROUND * GLASS_ROUND - into * into, 0.0))
		c.draw_line(Vector2(edge, y), Vector2(c.size.x - edge, y), Color(0, 0, 0, 0.16), 1.0)
		y += 3.0
	for i in 3:
		var out := _ring * 1.25 - i * 0.12
		if _ring < 1.0 and out > 0.0:
			c.draw_arc(c.size * Vector2(0.5, 0.45), c.size.x * 0.62 * out, 0.0, TAU, 72, Color(PHOSPHOR, 0.22 * (1.0 - _ring) / (i + 1)), 2.0, true)


## [text, colour] rows for the tube: the page on show.
func _screen_lines() -> Array:
	if _last.is_empty():
		var all := Minitel.directory()
		if all.is_empty():
			return [[Minitel.SAY_IDLE, PHOSPHOR], ["", PHOSPHOR], [Minitel.SAY_FORMAT, PHOSPHOR_DIM]]
		# What has not been tried yet is lit; the rest is there to go back to.
		var dialled := Minitel.entered()
		var here := all.slice(_page * Minitel.DIRECTORY_PAGE, (_page + 1) * Minitel.DIRECTORY_PAGE)
		var out := [[Minitel.SAY_DIRECTORY, PHOSPHOR], ["", PHOSPHOR]]
		for part in [here.filter(func(c): return not dialled.has(c)), here.filter(func(c): return dialled.has(c))]:
			if not part.is_empty():
				out.append([", ".join(part) + ".", PHOSPHOR if not dialled.has(part[0]) else PHOSPHOR_DIM])
		return out
	var colour: Color = PHOSPHOR
	if _last["kind"] == Minitel.UNKNOWN or _last["kind"] == Minitel.BAD_FORMAT:
		colour = PHOSPHOR_WARN
	var all: Array = _last.get("pages", [_last["lines"]])
	var out: Array = []
	for line in all[clampi(_page, 0, all.size() - 1)]:
		out.append([str(line), colour])
	return out


func _page_count() -> int:
	if _last.is_empty():
		return maxi(1, ceili(Minitel.directory().size() / float(Minitel.DIRECTORY_PAGE)))
	return maxi(1, _last.get("pages", [[]]).size())


## The picture on this page, as the tube draws one: in cells, in its own light,
## from the top down as it comes in. Null when the page has none, or when the id
## leads to nothing.
func _picture() -> Control:
	if not _last.get("kind", "") in [Minitel.OK, Minitel.ALREADY]:
		return null
	var ids := Minitel.pictures(str(_last.get("code", "")))
	if _page >= ids.size() or ids[_page] == "":
		return null
	var tex := Art.load_texture(Art.path_of(ids[_page]))
	if tex == null:
		return null
	var r := TextureRect.new()
	r.name = "Picture"
	r.texture = tex
	r.custom_minimum_size.y = PICTURE_HEIGHT
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/videotex.gdshader")
	mat.set_shader_parameter("light", PHOSPHOR)
	mat.set_shader_parameter("cell_size", PICTURE_CELL)
	mat.set_shader_parameter("height", PICTURE_HEIGHT)
	r.material = mat
	if _arriving and not UIKit.motion_off():
		mat.set_shader_parameter("shown", 0.0)
		UIKit.bound_tween(r).tween_property(mat, "shader_parameter/shown", 1.0, UIKit.dur(1.4))
	return r


# ── the function keys ───────────────────────────────────────────────────

## SOMMAIRE, RETOUR and SUITE, the keys that were printed on every Minitel's
## keyboard: the start again, the page before, the page after. ENVOI is with the
## code, where it is pressed.
func _function_keys() -> Control:
	var row := UIKit.hbox(8)
	_keys = {
		"sommaire": UIKit.button(I18n.t("SOMMAIRE"), _home),
		"retour": UIKit.button(I18n.t("RETOUR"), _turn.bind(-1)),
		"suite": UIKit.button(I18n.t("SUITE"), _turn.bind(1)),
	}
	for k in ["sommaire", "retour", "suite"]:
		row.add_child(_keys[k])
	_update_keys()
	return row


## The page number on the glass, and which keys have somewhere to go. Separate
## from _fill_tube(): the keys are built after the tube, and refilling it to
## label them would cut off the page it had just started to print.
func _update_keys() -> void:
	var n := _page_count()
	if _page_mark != null and is_instance_valid(_page_mark):
		_page_mark.text = "%d/%d" % [_page + 1, n] if n > 1 else ""
	if _keys.has("suite") and is_instance_valid(_keys["suite"]):
		_keys["suite"].disabled = _page >= n - 1
		_keys["retour"].disabled = _page <= 0
		_keys["sommaire"].disabled = _last.is_empty()


## The page before or after, if there is one.
func _turn(by: int) -> void:
	var to := clampi(_page + by, 0, _page_count() - 1)
	if to == _page:
		return
	_page = to
	_arriving = true
	Audio.play("ui_move")
	_fill_tube()


## Back to the directory's own page.
func _home() -> void:
	if _last.is_empty():
		return
	_last = {}
	_page = 0
	_arriving = true
	_fill_tube()


# ── the keyboard ────────────────────────────────────────────────────────

func _composer() -> Control:
	var row := UIKit.hbox(10)

	_prefix_field = _field(4, Minitel.PREFIX)
	_prefix_field.text = Minitel.PREFIX
	# Digits only, and no accidental letters in the tariff prefix: it is a
	# number you dialled, not a word.
	_prefix_field.text_changed.connect(func(t: String): _clean(_prefix_field, t, false))
	# Enter on the prefix moves to the code rather than doing nothing, so the
	# whole gesture is one uninterrupted piece of typing.
	_prefix_field.text_submitted.connect(func(_t: String):
		if _code_field != null:
			_code_field.grab_focus()
	)
	row.add_child(_prefix_field)

	_code_field = _field(Minitel.CODE_LONGEST, "CODE")
	_code_field.custom_minimum_size.x = 110 if Shape.low() else 170
	_code_field.text_changed.connect(func(t: String): _clean(_code_field, t, true))
	# Enter sends, because on a Minitel the ENVOI key was the whole interface.
	_code_field.text_submitted.connect(func(_t: String): _send())
	row.add_child(_code_field)

	row.add_child(UIKit.button(I18n.t("ENVOI"), _send))
	return row


func _field(length: int, placeholder: String) -> LineEdit:
	var e := LineEdit.new()
	UIKit.style_field(e)
	e.max_length = length
	e.placeholder_text = placeholder
	e.alignment = HORIZONTAL_ALIGNMENT_CENTER
	e.custom_minimum_size = Vector2(90, 36)
	e.add_theme_color_override("font_color", PHOSPHOR)
	e.add_theme_font_override("font", UIKit.font("tube"))
	e.add_theme_font_size_override("font_size", 24)
	return e


## Uppercases and drops anything of the wrong kind as it is typed, keeping the
## caret where the player left it. Minitel.normalise() would reject the bad
## characters anyway — this simply means the field can never show something the
## terminal is about to refuse.
func _clean(field: LineEdit, text: String, letters: bool) -> void:
	var kept := ""
	for ch in text.to_upper():
		if letters and ch >= "A" and ch <= "Z":
			kept += ch
		elif not letters and ch >= "0" and ch <= "9":
			kept += ch
	if kept == text:
		return
	var caret := field.caret_column - (text.length() - kept.length())
	field.text = kept
	field.caret_column = maxi(caret, 0)


func _send() -> void:
	var prefix := _prefix_field.text
	var code := _code_field.text
	_last = Minitel.submit(prefix, code)
	_page = 0
	_arriving = true
	Audio.play("ui_press" if _last["kind"] == Minitel.OK else "ui_move")
	# A code that took clears the field; a refused one is left in place, so the
	# player can see the typo rather than retyping from memory.
	var cleared: bool = _last["kind"] == Minitel.OK
	_build()
	if cleared:
		_code_field.text = ""
	else:
		_code_field.text = code
		_code_field.caret_column = code.length()
	_prefix_field.text = prefix
	# The number is dialled; what the next call needs is its code.
	if prefix == Minitel.PREFIX:
		_code_field.call_deferred("grab_focus")


# ── what has been found ─────────────────────────────────────────────────

## The codes found and not yet tried, each a key that dials it: a pad has no
## letters. No counter of the ones still out there: "3 of 8 found" turns a secret
## into a chore, and there is no honest total once a mod can add its own.
func _found() -> Control:
	var dialled := Minitel.entered()
	var untried := Minitel.directory().filter(func(c): return not dialled.has(c))
	if untried.is_empty():
		return null
	var v := UIKit.vbox(6)
	v.add_child(UIKit.block(I18n.t("FOUND, NOT TRIED YET"), 12, UIKit.GOLD))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	v.add_child(row)
	untried.reverse()
	for code in untried.slice(0, UNTRIED_SHOWN):
		var b := UIKit.button(code, func():
			_prefix_field.text = Minitel.PREFIX
			_code_field.text = code
			_send())
		b.tooltip_text = Minitel.note(code)
		row.add_child(b)
	return v


func _back() -> void:
	Nav.minitel_return_scene = ""
	get_tree().change_scene_to_file(_return_scene)


func _unhandled_input(event: InputEvent) -> void:
	# Anything pressed while the tube prints finishes the page first, as
	# impatience did on the real thing.
	if printing() and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) \
			and event.is_pressed():
		finish_printing()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		# First: going back takes this screen out of the tree, and it has no viewport after.
		get_viewport().set_input_as_handled()
		_back()
	elif event.is_action_pressed("ui_page_down"):
		_turn(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_page_up"):
		_turn(-1)
		get_viewport().set_input_as_handled()
