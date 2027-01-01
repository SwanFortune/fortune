## THE NOTEBOOK AS A THING: an open book, its two pages, the flags that stick out of it, and
## what is written on them. Records.gd says what; this says how it looks. Paper and ink
## from UIKit, so the high-contrast setting carries over.
extends RefCounted

const UIKit := preload("res://scenes/UIKit.gd")

const COVER := Color("5e1f33")
## The edge of a page, and a flag that is not the one open.
const EDGE := Color("cdb588")
## What is written by hand is in another ink than what is printed.
const HAND := Color("2b2358")
## How far from the spine a page starts to fall into it, and how deep it falls.
const FALL := 80.0
const DEEP := 11.0


static func inset() -> float:
	return 7.0 if Shape.low() else 10.0


## The two pages side by side. Each is given half, less what the spine and the edges take.
static func spread(left: Control, right: Control) -> MarginContainer:
	var book := MarginContainer.new()
	book.name = "Book"
	book.size_flags_vertical = Control.SIZE_EXPAND_FILL
	book.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	book.draw.connect(_draw_book.bind(book))
	book.resized.connect(book.queue_redraw)
	var both := UIKit.hbox(0)
	book.add_child(both)
	for page: Control in [left, right]:
		var m := MarginContainer.new()
		m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m.size_flags_stretch_ratio = 1.0
		# Both the same width whatever is on them.
		m.custom_minimum_size.x = 1.0
		for side in ["left", "right"]:
			m.add_theme_constant_override("margin_" + side, side_margin((side == "right") == (page == left)))
		m.add_theme_constant_override("margin_top", 20 if Shape.low() else 30)
		m.add_theme_constant_override("margin_bottom", 22 if Shape.low() else 32)
		m.add_child(page)
		both.add_child(m)
	return book


static func side_margin(at_the_spine: bool) -> int:
	return (38 if Shape.low() else 44) if at_the_spine else (22 if Shape.low() else 32)


## How wide what is written on one page is, in a book `wide` across.
static func line(wide: float) -> float:
	return wide * 0.5 - side_margin(true) - side_margin(false)


static func _draw_book(c: Control) -> void:
	var i := inset()
	var all := Rect2(Vector2.ZERO, c.size)
	c.draw_rect(all, UIKit.CUT)
	c.draw_rect(all.grow(-3.0), COVER)
	var mid := c.size.x * 0.5
	var top := i
	var foot := c.size.y - i - 7.0
	# The pages under these two, seen from the side.
	for k in 3:
		var y := foot + 2.0 + k * 3.0
		c.draw_rect(Rect2(i, y, c.size.x - 2.0 * i, 3.0), UIKit.CUT)
		c.draw_rect(Rect2(i + 1.5, y, c.size.x - 2.0 * i - 3.0, 1.6), EDGE * UIKit.PAPER)
	var tex: Texture2D = Art.ui_texture("paper")
	for side: float in [-1.0, 1.0]:
		var out: float = mid + side * (mid - i)
		var pts := PackedVector2Array([Vector2(out, top)])
		for k in 9:
			pts.append(_falls(mid, side, k / 8.0, top))
		for k in range(8, -1, -1):
			pts.append(_falls(mid, side, k / 8.0, foot))
		pts.append(Vector2(out, foot))
		var uv := PackedVector2Array()
		for p in pts:
			# The grain and not the line of ink round it, which the book has of its own.
			uv.append(Vector2(0.08 + 0.84 * absf(p.x - mid) / mid, 0.06 + 0.86 * p.y / c.size.y))
		if tex != null:
			c.draw_polygon(pts, PackedColorArray([UIKit.PAPER]), uv, tex)
		else:
			c.draw_colored_polygon(pts, Color("efe0bd") * UIKit.PAPER)
		pts.append(pts[0])
		c.draw_polyline(pts, UIKit.CUT, 3.4, true)
		# Half-shadow is hatching: thick in the fold, running out to nothing along the page's
		# own curve. The lamp is on the left, so the right page has more of it.
		var y := top + 26.0
		var n := 0
		while y < foot + 2.0:
			var long := (15.0 if side < 0.0 else 27.0) * (0.8 if Shape.low() else 1.0) * (1.0 + 0.2 * sin(n * 1.9) + 0.14 * sin(n * 0.37))
			# Two strokes, the short one thick: a taper drawn as one came out in dots.
			for pass_: Array in [[1.0, 1.0], [0.55, 2.3]]:
				var stroke := PackedVector2Array()
				for k in 5:
					stroke.append(_falls(mid, side, 1.0 - k / 4.0 * long * pass_[0] / FALL, y))
				c.draw_polyline(stroke, Color(UIKit.CUT, 0.62), pass_[1], true)
			y += 5.4
			n += 1
	c.draw_line(Vector2(mid, top + DEEP), Vector2(mid, foot + DEEP), UIKit.CUT, 4.0)


static func _falls(mid: float, side: float, t: float, y: float) -> Vector2:
	return Vector2(mid + side * FALL * (1.0 - t), y + DEEP * t * t * t)


# ── what is written ─────────────────────────────────────────────────────

static func ink(text: String, size: int = 15, color: Color = UIKit.PAPER_INK, in_the_middle := false) -> Label:
	var l := UIKit.on_paper(UIKit.block(text, size, color), color)
	if in_the_middle:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## What a page or a part of it is about, over a rule with a lozenge in it.
static func heading(text: String, size: int = 22) -> Control:
	var v := UIKit.vbox(3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(ink(text, size))
	var rule := Control.new()
	rule.custom_minimum_size.y = 9
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.draw.connect(func():
		var y := 4.5
		rule.draw_line(Vector2(0, y), Vector2(rule.size.x, y), UIKit.CUT, 1.6)
		rule.draw_colored_polygon(PackedVector2Array([Vector2(13, y - 4.5), Vector2(17.5, y), Vector2(13, y + 4.5), Vector2(8.5, y)]), UIKit.WAX))
	v.add_child(rule)
	return v


## WRITTEN BY HAND, on the lines of the page and not quite along them.
static func by_hand(text: String, size: int = 17, tilt: float = -0.008) -> Control:
	var hold := Control.new()
	hold.name = "ByHand"
	hold.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := ink(text, size, HAND)
	l.add_theme_font_override("font", UIKit.font("italic"))
	l.rotation = tilt
	hold.add_child(l)
	# A Container would put it straight again, so it is laid out here.
	var fit := func():
		l.size = Vector2(hold.size.x, 0)
		l.position.y = maxf(0.0, -tilt * hold.size.x)
		var want := l.get_combined_minimum_size().y + absf(tilt) * hold.size.x + 4.0
		if absf(want - hold.custom_minimum_size.y) > 0.5:
			hold.custom_minimum_size.y = want
		hold.queue_redraw()
	hold.resized.connect(fit)
	l.minimum_size_changed.connect(fit)
	hold.draw.connect(func():
		var high := l.get_line_height() + l.get_theme_constant("line_spacing")
		for i in l.get_line_count():
			var y := (i + 0.84) * high + absf(tilt) * hold.size.x * 0.5
			hold.draw_line(Vector2(0, y), Vector2(hold.size.x, y), Color(0.25, 0.35, 0.6, 0.28), 1.0))
	return hold


## A picture in a mat: ink, a flat, ink, as on a card.
static func picture(tex: Texture2D, size: Vector2, mat: Color, mat_wide: float = 2.6) -> Control:
	var c := Control.new()
	c.custom_minimum_size = size
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var r := Rect2(Vector2.ZERO, c.size)
		c.draw_rect(r, UIKit.CUT)
		c.draw_rect(r.grow(-1.8), mat)
		c.draw_rect(r.grow(-1.8 - mat_wide), UIKit.CUT)
		if tex != null:
			var well := r.grow(-3.4 - mat_wide)
			var full := tex.get_size()
			var k := maxf(well.size.x / full.x, well.size.y / full.y)
			var cut := well.size / k
			c.draw_texture_rect_region(tex, well, Rect2((full - cut) * 0.5, cut)))
	return c


## A sign of the sky on a seal of its element.
static func seal(k: String, flat: Color, side: float) -> Control:
	var tex: Texture2D = Icons.texture("sign", k, int(side), Color("fff0cc"))
	var c := Control.new()
	c.custom_minimum_size = Vector2(side, side)
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var mid := c.size * 0.5
		for step: Array in [[0.5, UIKit.CUT], [0.465, flat], [0.40, UIKit.CUT], [0.375, flat]]:
			c.draw_circle(mid, side * step[0], step[1], true, -1.0, true)
		if tex != null:
			c.draw_texture_rect(tex, Rect2(mid - Vector2(side, side) * 0.27, Vector2(side, side) * 0.54), false))
	return c


## The Minitel's glass, with a number on it or what it printed.
static func glass(lines: Array, px: int, pad: int = 8) -> PanelContainer:
	var g := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("04221f")
	box.set_corner_radius_all(8)
	box.set_border_width_all(3)
	box.border_color = UIKit.CUT
	box.set_content_margin_all(pad)
	g.add_theme_stylebox_override("panel", box)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := UIKit.vbox(-4)
	g.add_child(col)
	for line_: String in lines:
		var l := UIKit.block(line_, 14, Color("a6ffd9"))
		l.add_theme_font_override("font", UIKit.font("tube"))
		l.add_theme_font_size_override("font_size", int(px * UIKit.text_scale))
		l.add_theme_constant_override("shadow_outline_size", 0)
		col.add_child(l)
	return g


# ── what is pressed ─────────────────────────────────────────────────────

## A button with nothing of the dark screens' on it: no second rule inside its edge.
static func flag_button(text: String, on_pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = UIKit.FINGER
	b.pressed.connect(func():
		Audio.play("ui_press")
		on_pressed.call())
	b.focus_entered.connect(func(): Audio.play("ui_move"))
	return b


## A flag at the top of the book. `here` is the one it is open at.
static func flag(b: Button, here: bool) -> void:
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = (Color("efe0ba") if here else EDGE.darkened(0.12)) * UIKit.PAPER
		if state == "hover" and not here:
			box.bg_color = EDGE.lightened(0.25)
		box.border_color = UIKit.CUT
		box.set_border_width_all(3)
		box.border_width_bottom = 0
		box.corner_radius_top_left = 5
		box.corner_radius_top_right = 5
		box.content_margin_left = 11 if Shape.low() else 16
		box.content_margin_right = box.content_margin_left
		box.content_margin_top = 4
		box.content_margin_bottom = 4
		# Down to the page it belongs to, over the cover.
		box.expand_margin_bottom = inset() + 2.0 if here else 2.0
		if state == "focus":
			box.draw_center = false
			box.border_color = UIKit.WAX
			box.set_border_width_all(4)
			box.expand_margin_bottom = 0.0
		b.add_theme_stylebox_override(state, box)
	b.z_index = 1 if here else 0
	b.add_theme_font_override("font", UIKit.font("bold"))
	b.add_theme_font_size_override("font_size", int(round(14 * UIKit.text_scale)))
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(c, UIKit.PAPER_INK)


## Something on the page to be looked at: bare until it is pointed at, ringed in wax while
## the keys are on it, and in ink while it is what the other page shows.
static func tile(inside: Control, look: Callable, chosen: Callable, unread: Callable = Callable()) -> PanelContainer:
	var t := PanelContainer.new()
	var box := UIKit.surface(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 5)
	t.add_theme_stylebox_override("panel", box)
	UIKit.make_interactive(t, box, look, true)
	t.focus_entered.connect(func():
		# The ring of everything else in the game is cream, and this is paper.
		box.border_color = Color(0, 0, 0, 0)
		t.queue_redraw()
		look.call())
	for s: String in ["focus_exited", "mouse_entered", "mouse_exited"]:
		t.connect(s, func():
			box.border_color = Color(0, 0, 0, 0)
			t.queue_redraw())
	t.draw.connect(func():
		var r := Rect2(Vector2.ZERO, t.size).grow(-1.5)
		if chosen.call():
			t.draw_rect(r, Color(UIKit.AMBER, 0.45))
		if t.has_focus():
			t.draw_rect(r, UIKit.WAX, false, 3.5)
		elif chosen.call():
			t.draw_rect(r, UIKit.CUT, false, 2.4))
	t.add_child(inside)
	if unread.is_valid():
		var over := Control.new()
		over.mouse_filter = Control.MOUSE_FILTER_IGNORE
		over.name = "Unread"
		over.draw.connect(func():
			if unread.call():
				UIKit.drop(over, Vector2(over.size.x - 7.0, over.size.y * 0.5)))
		t.draw.connect(over.queue_redraw)
		t.add_child(over)
	return t
