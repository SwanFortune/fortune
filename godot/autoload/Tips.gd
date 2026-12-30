## Autoload. The tooltip, one for the whole game.
##
## Godot's own is a single unwrapped line of the engine's font in a grey box
## beside the pointer: a card's four paragraphs came out as wide as the window,
## over the card they were about. This reads the same `tooltip_text` every
## screen already sets, so there is nothing to opt in to, and sets it as a page:
## one measure, the terms picked out, clear of the thing it describes. The
## engine's is switched off by gui/timers/tooltip_delay_sec in project.godot.
##
## A control may say more with a `tip` meta: {title, el (a card's kind),
## parts: [[style, text]...]} where style is "rule", "note" or "flavour".
## `tip_delay`, in seconds, holds it back where a glance should not raise it.
##
## FOCUS TOO. A keyboard or a pad cannot hover, so while one is in use the tip is
## the focused control's.
extends CanvasLayer

const DELAY := 0.35
## Going from one thing to its neighbour does not wait again.
const NEXT_DELAY := 0.08
const MEASURE := 320.0
const EDGE := 10.0
const GAP := 10.0
## A control larger than this both ways is a region, not a thing: its tip goes by
## the pointer rather than off its far edge.
const REGION := Vector2(420, 90)

var _on: Control = null
var _held := 0.0
var _panel: Control = null
var _by_keys := false
var _dismissed := false


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if (event as InputEventMouseMotion).relative != Vector2.ZERO:
			_by_keys = false
	elif event is InputEventMouseButton:
		if event.pressed:
			_by_keys = false
			_dismissed = true
			_clear()
	elif event is InputEventKey or event is InputEventJoypadButton:
		if event.is_pressed():
			_by_keys = true


func _process(delta: float) -> void:
	var now := speaker(get_viewport().gui_get_focus_owner() if _by_keys else get_viewport().gui_get_hovered_control())
	var was = _on if is_instance_valid(_on) else null
	if now != was or (now == null and _panel != null):
		var moving_on := _panel != null
		_clear()
		_on = now
		_dismissed = false
		_held = DELAY - NEXT_DELAY if moving_on else 0.0
		if now != null:
			_held -= float(now.get_meta("tip_delay", DELAY)) - DELAY
	if now == null or _dismissed or _panel != null:
		return
	_held += delta
	if _held >= DELAY:
		show_for(now)


## Whose tip a control shows: its own, or the nearest ancestor's that has one.
static func speaker(c: Control) -> Control:
	var at: Node = c
	while at is Control:
		if at.has_meta("tip") or (at as Control).tooltip_text.strip_edges() != "":
			return at
		at = at.get_parent()
	return null


## The tip on screen, or null.
func showing() -> Control:
	return _panel if is_instance_valid(_panel) else null


func _clear() -> void:
	if is_instance_valid(_panel):
		_panel.queue_free()
	_panel = null


## Builds and places the tip for `c`, at once.
func show_for(c: Control) -> void:
	_clear()
	var made := _build(c)
	_panel = made
	add_child(made)
	made.modulate.a = 0.0
	# A wrapping Label knows its height once it has been given its width, which is
	# a layout pass away.
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(made) or made != _panel:
		return
	if not is_instance_valid(c) or not c.is_inside_tree():
		_clear()
		return
	made.reset_size()
	made.position = _place(c, made.size)
	made.modulate.a = 1.0


func _place(c: Control, size: Vector2) -> Vector2:
	var view := get_viewport().get_visible_rect().size
	var about := c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)
	if about.size.x > REGION.x and about.size.y > REGION.y and not _by_keys:
		about = Rect2(get_viewport().get_mouse_position() - Vector2(12, 12), Vector2(24, 30))
	var at := Vector2(about.get_center().x - size.x * 0.5, about.position.y - size.y - GAP)
	# A line of a panel, a bar with its name: beside it, or the tip covers the
	# line above, which is what it is being compared with.
	if about.size.x > 240.0 and about.size.y <= REGION.y and about.end.x + GAP + size.x < view.x - EDGE:
		at = Vector2(about.end.x + GAP * 2.0, about.get_center().y - size.y * 0.5)
	if at.y < EDGE:
		at.y = about.end.y + GAP
	if at.y + size.y > view.y - EDGE:
		# Neither over nor under: beside it.
		at.y = view.y - EDGE - size.y
		at.x = about.end.x + GAP if about.end.x + GAP + size.x < view.x - EDGE else about.position.x - GAP - size.x
	return Vector2(clampf(at.x, EDGE, maxf(EDGE, view.x - EDGE - size.x)),
		clampf(at.y, EDGE, maxf(EDGE, view.y - EDGE - size.y))).round()


func _build(c: Control) -> Control:
	# By path and at run time: an autoload may not preload a scene script.
	var kit = load("res://scenes/UIKit.gd")
	var tip: Dictionary = c.get_meta("tip", {})
	var edge: Color = kit.GOLD
	var box := PanelContainer.new()
	box.name = "Tip"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col: VBoxContainer = kit.vbox(5)
	box.add_child(col)
	if tip.has("title"):
		# On one line, the name and what it is: they are one fact.
		var head: HBoxContainer = kit.hbox(12)
		var chip: Control = null
		if tip.has("kind"):
			edge = kit.kind_color(str(tip["kind"]))
			chip = kit.kind_row(str(tip["kind"]), 15, edge)
			chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var title: Label = _line(kit, str(tip["title"]), 16, kit.INK, "bold",
			12.0 + chip.get_combined_minimum_size().x if chip != null else 0.0)
		head.add_child(title)
		if chip != null:
			head.add_child(chip)
		col.add_child(head)
	var parts: Array = tip.get("parts", [])
	if parts.is_empty():
		for p in c.tooltip_text.split("\n\n", false):
			parts.append(["note", p])
	for part in parts:
		var text := str(part[1]).strip_edges()
		if text == "":
			continue
		match str(part[0]):
			"rule":
				col.add_child(_line(kit, text, 15, kit.INK, "body"))
			"flavour":
				col.add_child(_line(kit, text, 13, kit.DIM, "italic"))
			_:
				col.add_child(_note(kit, text))
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.075, 0.06, 0.06, 0.98)
	style.border_color = Color(edge, 0.75)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(12)
	style.content_margin_top = 8
	style.content_margin_bottom = 9
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 10
	box.add_theme_stylebox_override("panel", style)
	_ignore(box)
	return box


## "ENERGY — what a single reading can pay for" is a term and what it means. The
## term is picked out where it stands, at the head of its own sentence: on a line
## of its own it cost every tip a line for each word it explained.
func _note(kit, text: String) -> Control:
	var cut := text.find(" — ")
	var term := text.substr(0, cut) if cut > 0 else ""
	if term == "" or term != term.to_upper() or term.length() > 28:
		return _line(kit, text, 13, kit.INK, "body")
	var said := text.substr(cut + 3)
	said = said.substr(0, 1).to_upper() + said.substr(1)
	var size: int = kit.type_size(13)
	var small: int = kit.type_size(11)
	var l := RichTextLabel.new()
	l.fit_content = true
	l.scroll_active = false
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("normal_font", kit.font("body"))
	l.add_theme_font_size_override("normal_font_size", size)
	l.add_theme_color_override("default_color", kit.INK)
	l.push_font(kit.font("bold"), small)
	l.push_color(kit.GOLD)
	l.add_text(term + "  ")
	l.pop()
	l.pop()
	l.add_text(said)
	var wide: float = kit.font("bold").get_string_size(term + "  ", HORIZONTAL_ALIGNMENT_LEFT, -1, small).x \
		+ kit.font("body").get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	l.custom_minimum_size.x = minf(ceilf(wide) + 4.0, MEASURE * kit.text_scale)
	return l


## One paragraph, as wide as it needs to be and no wider than the measure.
func _line(kit, text: String, size: int, color: Color, face: String, beside: float = 0.0) -> Label:
	var l: Label = kit.block(text, size, color)
	var f: Font = kit.font(face)
	l.add_theme_font_override("font", f)
	l.add_theme_constant_override("shadow_outline_size", 0)
	var wide := f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, kit.type_size(size)).x
	l.custom_minimum_size.x = minf(ceilf(wide) + 2.0, MEASURE * kit.text_scale - beside)
	return l


func _ignore(n: Node) -> void:
	if n is Control:
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in n.get_children():
		_ignore(child)
