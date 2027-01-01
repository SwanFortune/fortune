## Autoload. A Minitel code, found.
##
## THE MINITEL SAYS IT. The number comes up on its tube, which lights, and the scrap of
## paper it was written on is stuck under the glass. It was a sheet laid over the right of
## whatever screen came next: over the door, the last page, a card being chosen.
##
## One at a time and one an hour, and only on a screen with the Minitel on it where there is
## nothing to choose or to count: the screens say so themselves, with quiet(). Until then
## it waits. It takes no input and stops nothing: whoever misses it has it in the directory.
extends CanvasLayer

const SHOWN_FOR := 6.5
## Gone sooner than this, it was not read, and comes back on the next quiet screen.
const READ_IN := 2.0
## The glass and the letters on it.
const GLASS := Color("04221f")
const LIT := Color("a6ffd9")
## What the cards are printed on.
const PAPER := Color("efe0ba")

var _waiting: Array[String] = []
var _slip: Control = null
var _code := ""
var _since := 0.0
## The hour the last one was shown in.
var _hour := ""


func _ready() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	Minitel.heard.connect(func(code: String):
		_waiting.append(code)
		set_process(true))


## The slip on screen, or null.
func showing() -> Control:
	return _slip if is_instance_valid(_slip) and not _slip.is_queued_for_deletion() else null


## Takes the slip away, and any waiting behind it.
func clear() -> void:
	_waiting.clear()
	_hour = ""
	_away()


func _process(delta: float) -> void:
	if showing() != null:
		_since += delta
		if _since > SHOWN_FOR:
			_away()
		elif not _quiet():
			if _since < READ_IN:
				_waiting.push_front(_code)
				_hour = ""
			_away()
		else:
			_place()
		return
	if _waiting.is_empty():
		set_process(false)
	elif _quiet() and _now() != _hour:
		_show(_waiting.pop_front())


static func _now() -> String:
	return "%s/%s/%s" % [Run.state.get("seed", ""), Run.state.get("night", 0), Run.state.get("step", 0)]


## Whether what is on the screen leaves room for it.
func _quiet() -> bool:
	for at in get_tree().root.get_children():
		if at.has_method("quiet") and not at.is_queued_for_deletion():
			return at.quiet()
	return false


func _away() -> void:
	if showing() != null:
		var old := _slip
		var kit = load("res://scenes/UIKit.gd")
		if kit.motion_off():
			old.queue_free()
		else:
			var t: Tween = kit.bound_tween(old)
			t.tween_property(old, "modulate:a", 0.0, kit.dur(0.25))
			t.tween_callback(old.queue_free)
	_slip = null


func _show(code: String) -> void:
	_code = code
	_hour = _now()
	_since = 0.0
	_slip = _write(load("res://scenes/UIKit.gd"), code)
	add_child(_slip)
	_place()
	Audio.play("card_draw")
	var kit = load("res://scenes/UIKit.gd")
	if kit.motion_off():
		return
	# A tube coming on: twice, and then it holds.
	_slip.modulate.a = 0.0
	var t: Tween = kit.bound_tween(_slip)
	for a: float in [0.9, 0.2, 1.0]:
		t.tween_property(_slip, "modulate:a", a, kit.dur(0.09))


## On the glass, wherever this window has it, and the paper along its foot.
func _place() -> void:
	var s := get_viewport().get_visible_rect().size
	var glass: Control = _slip.get_node("Glass")
	var tube := _tube(s)
	glass.position = tube.position
	glass.size = tube.size
	var paper: Control = _slip.get_node_or_null("Paper")
	if paper != null:
		paper.reset_size()
		paper.position = Vector2(minf(tube.get_center().x - paper.size.x * 0.5, s.x - paper.size.x - 6.0), tube.end.y + 2.0)


## The glass, where the room has it. By path and at run time: an autoload may not preload
## a scene script.
static func _tube(s: Vector2) -> Rect2:
	return load("res://scenes/Table.gd").rect("minitel_screen", s)


func _write(kit, code: String) -> Control:
	var all := Control.new()
	all.name = "Slip"
	all.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glass := PanelContainer.new()
	glass.name = "Glass"
	var lit := StyleBoxFlat.new()
	lit.bg_color = GLASS
	lit.set_corner_radius_all(9)
	lit.set_border_width_all(2)
	lit.border_color = Color(LIT, 0.8)
	lit.shadow_color = Color(LIT, 0.35)
	lit.shadow_size = 12
	glass.add_theme_stylebox_override("panel", lit)
	all.add_child(glass)
	var s := get_viewport().get_visible_rect().size
	var wide := _tube(s).size.x - 12.0
	var col: VBoxContainer = kit.vbox(-8)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	glass.add_child(col)
	var tube: Font = kit.font("tube")
	# As large as the glass takes: HOROSCOPE and ULLA are the same size on a tube.
	var px := 34
	while px > 14 and tube.get_string_size("HOROSCOPE" if code.length() < 9 else code, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide:
		px -= 1
	for line: String in [Minitel.PREFIX, code]:
		var l: Label = kit.label(line, px, LIT)
		l.add_theme_font_override("font", tube)
		l.add_theme_font_size_override("font_size", px)
		l.add_theme_constant_override("line_spacing", -4)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
	if not Shape.low():
		all.add_child(_paper(kit, Minitel.note(code)))
	for c in all.find_children("*", "Control", true, false):
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return all


## Where it was found, on a strip no wider than the machine. A phone has no room for it
## over the cards, and has the number.
func _paper(kit, text: String) -> Control:
	var box := PanelContainer.new()
	box.name = "Paper"
	box.rotation = -0.03
	var sheet := StyleBoxFlat.new()
	sheet.bg_color = PAPER
	sheet.set_content_margin_all(4)
	sheet.content_margin_left = 8
	sheet.content_margin_right = 8
	box.add_theme_stylebox_override("panel", sheet)
	var where: Label = kit.on_paper(kit.block(text, 12, kit.PAPER_INK))
	where.add_theme_font_override("font", kit.font("italic"))
	where.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	where.add_theme_constant_override("line_spacing", -3)
	where.custom_minimum_size.x = minf(168.0 * kit.text_scale, kit.font("italic").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, where.get_theme_font_size("font_size")).x + 4.0)
	box.add_child(where)
	return box
