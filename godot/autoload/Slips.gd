## Autoload. What has just been found out: a Minitel code, or a page of the notebook.
##
## THE MINITEL SAYS IT. The number comes up on its tube, which lights, and the scrap of
## paper it was written on is stuck under the glass. It was a sheet laid over the right of
## whatever screen came next: over the door, the last page, a card being chosen.
##
## One at a time and one an hour, and only on a screen with the Minitel on it where there is
## nothing to choose or to count: the screens say so themselves, with quiet(). Until then
## it waits. It takes no input and stops nothing: whoever misses it has it in the directory.
##
## A PAGE OF THE NOTEBOOK (Secrets.gd) keeps the same rules and comes out from under MENU,
## which is where the notebook is. A secret done says what it told, at the first quiet
## moment whatever the hour. One that has been read there meanwhile is not shown.
extends CanvasLayer

const SHOWN_FOR := 6.5
## Gone sooner than this, it was not read, and comes back on the next quiet screen.
const READ_IN := 2.0
## The glass and the letters on it.
const GLASS := Color("04221f")
const LIT := Color("a6ffd9")
## What the cards are printed on.
const PAPER := Color("efe0ba")

## {code} or {page: a secret, done: whether it is what it told}, in the order they came.
var _waiting: Array[Dictionary] = []
var _slip: Control = null
var _what := {}
var _since := 0.0
## The hour the last one was shown in.
var _hour := ""


func _ready() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	Minitel.heard.connect(func(code: String): _wait({"code": code}))
	Secrets.noted.connect(func(id: String): _wait({"page": id, "done": false}))
	Secrets.solved_one.connect(func(id: String):
		# Its clue, if it is still waiting, has been overtaken.
		_waiting = _waiting.filter(func(w): return w.get("page", "") != id)
		_wait({"page": id, "done": true}))


func _wait(what: Dictionary) -> void:
	_waiting.append(what)
	set_process(true)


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
		if _since > SHOWN_FOR + (2.0 if _what.get("done", false) else 0.0):
			_away()
		elif not _room_for(_what):
			if _since < READ_IN:
				_waiting.push_front(_what)
				_hour = ""
			_away()
		else:
			_place()
		return
	_waiting = _waiting.filter(func(w): return w.has("code") or Secrets.unread().has(w["page"]))
	if _waiting.is_empty():
		set_process(false)
	else:
		var next := 0 if _now() != _hour else _waiting.find_custom(func(w): return w.get("done", false))
		if next >= 0 and _room_for(_waiting[next]):
			_show(_waiting.pop_at(next))


static func _now() -> String:
	return "%s/%s/%s" % [Run.state.get("seed", ""), Run.state.get("night", 0), Run.state.get("step", 0)]


## Whether what is on the screen leaves room for it.
func _quiet() -> bool:
	for at in get_tree().root.get_children():
		if at.has_method("quiet") and not at.is_queued_for_deletion():
			return at.quiet()
	return false


## A leaf comes out where a first evening is told its rules and where a card is seen to
## slip away, and under MENU: it lets them finish.
func _room_for(what: Dictionary) -> bool:
	if not _quiet():
		return false
	if what.has("code"):
		return true
	if get_tree().get_first_node_in_group("run_overlay") != null:
		return false
	for at in get_tree().root.get_children():
		if at.has_method("quiet") and not at.is_queued_for_deletion():
			for news in ["Lesson", "Slipped"]:
				if at.find_child(news, true, false) != null:
					return false
	return true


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


func _show(what: Dictionary) -> void:
	_what = what
	_hour = _now()
	_since = 0.0
	var kit = load("res://scenes/UIKit.gd")
	_slip = _write(kit, what["code"]) if what.has("code") else _leaf(kit, what)
	add_child(_slip)
	_place()
	if what.has("page"):
		_come_out(kit, what["done"])
		return
	Audio.play("card_draw")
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
	var leaf: Control = _slip.get_node_or_null("Leaf")
	if leaf != null:
		leaf.reset_size()
		leaf.position = Vector2(s.x - leaf.size.x - (18.0 if Shape.low() else 26.0), _under_the_menu())
		return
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


# ── a page of the notebook ──────────────────────────────────────────────

## Where MENU ends on the screen that is there.
func _under_the_menu() -> float:
	for b: Control in get_tree().get_nodes_in_group("way_out"):
		if b.is_visible_in_tree() and not b.is_queued_for_deletion():
			return b.get_global_rect().end.y + 14.0
	return 62.0


## A leaf with the book on it: that there is a new page, or what a secret told.
func _leaf(kit, what: Dictionary) -> Control:
	var all := Control.new()
	all.name = "Slip"
	var box := PanelContainer.new()
	box.name = "Leaf"
	var sheet := StyleBoxFlat.new()
	sheet.bg_color = PAPER
	sheet.border_color = kit.CUT
	sheet.set_border_width_all(3)
	sheet.set_content_margin_all(9)
	sheet.content_margin_left = 12
	sheet.content_margin_right = 14
	box.add_theme_stylebox_override("panel", sheet)
	all.add_child(box)
	var row: HBoxContainer = kit.hbox(12)
	box.add_child(row)
	var done: bool = what["done"]
	var size := Vector2(46, 34) if done else Vector2(34, 25)
	var book := Control.new()
	book.name = "Mark"
	book.custom_minimum_size = size
	book.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	book.draw.connect(func(): _draw_a_book(kit, book, size, done))
	row.add_child(book)
	var text: String = Secrets.words(what["page"], "told") if done else I18n.t("A new page in the notebook.")
	var said: Label = kit.on_paper(kit.block(text, 15 if done else 13, kit.PAPER_INK), Color("2b2358"))
	said.add_theme_font_override("font", kit.font("italic"))
	said.add_theme_constant_override("line_spacing", -2)
	said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var most: float = (250.0 if Shape.low() else 280.0) * kit.text_scale
	said.custom_minimum_size.x = minf(most, kit.font("italic").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, said.get_theme_font_size("font_size")).x + 4.0)
	row.add_child(said)
	for c in all.find_children("*", "Control", true, false) + [all]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return all


## Out from under the edge of the bar; a secret done with a burst of light and its own note.
func _come_out(kit, done: bool) -> void:
	Audio.play("petals" if done else "note_found")
	if kit.motion_off():
		return
	_slip.modulate.a = 0.0
	_slip.position.y = -16.0
	var t: Tween = kit.bound_tween(_slip)
	t.set_parallel(true)
	t.tween_property(_slip, "modulate:a", 1.0, kit.dur(0.25))
	t.tween_property(_slip, "position:y", 0.0, kit.dur(0.35)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if done:
		var leaf: Control = _slip.get_node("Leaf")
		Feel.burst("bloom", leaf.position + leaf.size * 0.5, kit.RIM, leaf.size * 0.5)
		Feel.rumble("swell")


## The notebook, small: open, with a line being written in it, or with a sun on it.
func _draw_a_book(kit, c: Control, s: Vector2, done: bool) -> void:
	var mid := s.x * 0.5
	c.draw_rect(Rect2(0, s.y * 0.12, s.x, s.y * 0.88), kit.CUT)
	c.draw_rect(Rect2(1.5, s.y * 0.12 + 1.5, s.x - 3.0, s.y * 0.88 - 3.0), Color("5e1f33"))
	for side: float in [-1.0, 1.0]:
		var page := PackedVector2Array([Vector2(mid, s.y * 0.14), Vector2(mid + side * mid * 0.5, 1.0), Vector2(mid + side * (mid - 3.5), s.y * 0.06),
			Vector2(mid + side * (mid - 3.5), s.y * 0.84), Vector2(mid + side * mid * 0.5, s.y * 0.80), Vector2(mid, s.y * 0.94)])
		c.draw_colored_polygon(page, Color("fff3d2"))
		page.append(page[0])
		c.draw_polyline(page, kit.CUT, 1.6, true)
		if not done:
			for i in 3:
				var y := s.y * (0.28 + 0.17 * i)
				c.draw_line(Vector2(mid + side * 4.0, y + 1.0), Vector2(mid + side * (mid - 7.0), y - 0.5), Color("2b2358"), 1.3, true)
	if done:
		c.draw_texture_rect(Art.ui_texture("sign-every"), Rect2(Vector2(mid - s.y * 0.36, s.y * 0.12), Vector2(s.y, s.y) * 0.72), false)
