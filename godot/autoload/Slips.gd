## Autoload. The scrap of paper a Minitel code is found on.
##
## Slides in at the foot of the screen when Minitel.gd says a code was found, stays
## long enough to be read, and goes. It takes no input and stops nothing: whoever
## misses it has it in the directory, which is what it is telling them.
extends CanvasLayer

const SHOWN_FOR := 6.5
const WIDTH := 330.0
const FOOT := Vector2(26, 22)
## On a phone it was over the third reward and the way on, for all of that time.
const SHOWN_LOW := 3.0
const UNDER_THE_HEADER := 52.0

var _waiting: Array[String] = []
var _slip: Control = null


func _ready() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	Minitel.heard.connect(func(code: String):
		_waiting.append(code)
		_next.call_deferred())


## The slip on screen, or null.
func showing() -> Control:
	return _slip if is_instance_valid(_slip) and not _slip.is_queued_for_deletion() else null


## Takes the slip away, and any waiting behind it.
func clear() -> void:
	_waiting.clear()
	if showing() != null:
		_slip.queue_free()
	_slip = null


func _next() -> void:
	if showing() != null or _waiting.is_empty():
		return
	var kit = load("res://scenes/UIKit.gd")
	_slip = _write(kit, _waiting.pop_front())
	add_child(_slip)
	Audio.play("card_draw")
	await get_tree().process_frame
	if showing() == null:
		return
	var slip := _slip
	slip.reset_size()
	# The bottom right: every screen's own buttons are down the left or in the middle.
	var rest: Vector2 = get_viewport().get_visible_rect().size - FOOT - slip.size
	var stay := SHOWN_FOR
	var away := Vector2(0, slip.size.y + 60)
	if Shape.low():
		# Under the header at the right, over the Minitel it is about. In the middle of
		# the top it covered the header, and whoever was getting up to leave.
		rest = Vector2(get_viewport().get_visible_rect().size.x - slip.size.x - 10.0, UNDER_THE_HEADER)
		stay = SHOWN_LOW
		away = Vector2(slip.size.x + 60, 0)
	slip.pivot_offset = slip.size * 0.5
	slip.position = rest
	slip.rotation = -0.022
	slip.modulate.a = 1.0
	var t: Tween = kit.bound_tween(slip)
	if not kit.motion_off():
		slip.position = rest + away + Vector2(40, 0)
		slip.rotation = 0.14
		t.set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(slip, "position", rest, kit.dur(0.55))
		t.tween_property(slip, "rotation", -0.022, kit.dur(0.55))
		t.chain().tween_interval(stay)
		t.chain().tween_property(slip, "position", rest + away, kit.dur(0.4)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	else:
		t.tween_interval(stay)
	t.chain().tween_callback(func():
		slip.queue_free()
		_slip = null
		_next.call_deferred())


func _write(kit, code: String) -> Control:
	var box := PanelContainer.new()
	box.name = "Slip"
	box.custom_minimum_size.x = (WIDTH if not Shape.low() else WIDTH * 0.72) * kit.text_scale
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.modulate.a = 0.0
	var sheet := StyleBoxTexture.new()
	sheet.texture = Art.load_texture(Art.path_of("ui/paper"))
	sheet.modulate_color = kit.PAPER
	sheet.set_content_margin_all(14)
	sheet.content_margin_left = 18
	box.add_theme_stylebox_override("panel", sheet)
	var col: VBoxContainer = kit.vbox(2)
	box.add_child(col)
	var where: Label = kit.on_paper(kit.block(Minitel.note(code), 14, kit.PAPER_INK))
	where.add_theme_font_override("font", kit.font("italic"))
	col.add_child(where)
	var number: Label = kit.on_paper(kit.block("%s %s" % [Minitel.PREFIX, code], 15, kit.PAPER_INK))
	number.add_theme_font_override("font", kit.font("tube"))
	number.add_theme_font_size_override("font_size", int(30 * kit.text_scale))
	col.add_child(number)
	if not Shape.low():
		col.add_child(kit.on_paper(kit.block(I18n.t("Kept in the Minitel's directory."), 12, kit.PAPER_DIM), kit.PAPER_DIM))
	for c in [col, where, number]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box
