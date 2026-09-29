## The parlour itself, drawn procedurally: a table, a cloth, and the reader's own
## hands holding the fan, with every mark they have picked up drawn onto them.
##
## PLACEHOLDER, on the same terms as UIKit.sitter_portrait() and the app icon —
## geometry, not illustration, meant to be replaced by an artist's work. See
## docs/ART_GUIDE.md.
##
## THE HANDS ARE NOT DECORATION: they are where the marks live. A mark won in a
## run is a ring, a tattoo, a scar or a boon, and it goes on a finger and stays
## there. Each of the four kinds knows where it belongs:
##   RING    a band around a finger, the metal tinted by what it does
##   TATTOO  ink on the back of the hand
##   SCAR    a pale line across the knuckles
##   BOON    a small warm glow above the hand — the one that is not a mark on
##           the skin, so it is not drawn as one
extends RefCounted

## Loaded by path, not by `class_name` — see autoload/Content.gd's header.
const UIKit := preload("res://scenes/UIKit.gd")

# ── the room ────────────────────────────────────────────────────────────

## The table is warm and clearly wood; the cloth is a deep green that reads as
## cloth against it. An earlier pass had both so close in value that the cloth
## was invisible — which is the whole reason to draw a table at all.
const WOOD_DARK := Color(0.128, 0.087, 0.058)
const WOOD_LIGHT := Color(0.205, 0.141, 0.093)
const CLOTH := Color(0.075, 0.135, 0.110)
const CLOTH_EDGE := Color(0.22, 0.30, 0.24)
const CLOTH_WORN := Color(0.115, 0.185, 0.150)

## The room behind the table. Everything here is DARKER than the table, and
## deliberately so: the screen's text sits on top of it, and a back wall that
## competes with the words costs more than it gives. It should be recognised
## rather than looked at.
const WALL := Color(0.068, 0.052, 0.046)
const WALL_STRIPE := Color(0.092, 0.070, 0.059)
const RAIL := Color(0.115, 0.084, 0.061)
const DOOR := Color(0.098, 0.070, 0.050)
const DOOR_PANEL := Color(0.074, 0.052, 0.037)
const DOOR_EDGE := Color(0.140, 0.102, 0.072)
const BRASS := Color(0.40, 0.31, 0.15)
const COAT := Color(0.082, 0.078, 0.096)
const FLOOR := Color(0.052, 0.041, 0.036)
const FLOOR_SEAM := Color(0.028, 0.022, 0.019)

## The Minitel, which the game already has a whole screen for (3615 codes, see
## autoload/Minitel.gd) and which had never once been drawn. Beige plastic, a
## small green phosphor screen, a keyboard folded down in front.
const MINITEL_BODY := Color(0.200, 0.180, 0.148)
const MINITEL_SHADE := Color(0.130, 0.116, 0.095)
const MINITEL_DARK := Color(0.085, 0.075, 0.062)
const MINITEL_SCREEN := Color(0.045, 0.075, 0.052)
const MINITEL_GLOW := Color(0.36, 0.70, 0.41)

## The cup, and the lamplight it sits in. Both come straight out of the card
## list — WARM THE CUP, LIGHT THE LAMP — so they are the room the writing
## already described.
const CHINA := Color(0.52, 0.50, 0.46)
const CHINA_SHADE := Color(0.33, 0.32, 0.29)
const TEA := Color(0.32, 0.19, 0.10)
const LAMPLIGHT := Color(1.0, 0.82, 0.52)

## Skin, and the line around it. Warm and desaturated — a lamp-lit room, not
## daylight.
const SKIN := Color(0.72, 0.58, 0.47)
const SKIN_SHADE := Color(0.58, 0.45, 0.36)
const SKIN_LINE := Color(0.30, 0.22, 0.17)

## Every part of a hand is drawn three times: a dark silhouette a little wider
## than the part, the shaded skin at true size, and the lit skin inset toward
## the light. That is what gives an edge without stroking an outline, and the
## dark pass of one finger is what separates it from the one behind it.
const SKIN_PASSES := [SKIN_LINE, SKIN_SHADE, SKIN]
const PASS_GROW := [1.16, 1.0, 0.80]


## The three views of the room, which is the whole set: one game, one parlour,
## three places to be standing in it.
##
##   TABLE   you are at the table, looking down at the cloth. The reading, the
##           rewards, the shop, the reference screens.
##   DOOR    you are looking across the room at the door somebody is about to
##           knock on. The menu, "who knocks tonight?", and the end of a run,
##           which is the night the knocking stops.
##   WALL    just the papered wall and the floor, no props. For the reference
##           screens — settings, library, mods, the rules, the credits, which
##           are dense with words and have nothing happening in them.
const VIEW_TABLE := "table"
const VIEW_DOOR := "door"
const VIEW_WALL := "wall"


## The room, as a full-rect backdrop to put behind a screen. Draws nothing that
## moves and takes no input, so it can sit under anything.
static func background(view: String = VIEW_TABLE) -> Control:
	var c := Control.new()
	c.name = "Room"
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# NO z_index. This is added straight after UIKit.root_control()'s background
	# ColorRect and paints over it; everything the screen adds afterwards is a
	# later sibling and draws on top anyway. A negative z_index puts the room
	# UNDER that opaque ColorRect, where it cannot be seen at all.
	match view:
		VIEW_DOOR:
			c.draw.connect(func(): _draw_doorway(c))
		VIEW_WALL:
			c.draw.connect(func(): _draw_bare_wall(c))
		_:
			c.draw.connect(func(): _draw_room(c))
	# Godot only redraws a Control when something asks it to, and this one has
	# no state of its own to change — but its SIZE changes with the window, and
	# every measurement below is taken from it.
	c.resized.connect(func(): c.queue_redraw())
	return c


## Where the far edge of the table meets the room, as a fraction of the height.
## Everything above this line is the room; everything below is the table you are
## sitting at.
const HORIZON := 0.30


## The whole room, back to front. Order is the whole trick: the wall, then the
## things against it, then the table over the bottom of them, then the cloth,
## then what is standing on the cloth, and last the light and the shadows that
## tie the three together.
static func _draw_room(c: Control) -> void:
	var s := c.size
	if s.x < 4.0 or s.y < 4.0:
		return
	var wall_h := s.y * HORIZON
	_draw_wall(c, s, wall_h)
	_draw_floor(c, s, wall_h)
	# A knock moves the leaf, as in the doorway view — here it is what you hear
	# when you listen at it and somebody is still out there.
	var hit: float = float(c.get_meta("knock", 0.0))
	var leaf := door_leaf(s)
	if hit > 0.001:
		leaf.position += Vector2(s.y * 0.004 * hit, -s.y * 0.0025 * hit)
	_draw_door(c, s, leaf, false, hit)
	_draw_coat(c, s, Vector2(s.x * 0.855, wall_h * 0.24), wall_h * 0.74)
	var cloth := _draw_table(c, s)
	_draw_minitel(c, s)
	_draw_teacup(c, s)
	_draw_light(c, s, cloth)
	_draw_vignette(c, s)


## The quietest view: the wall behind you and the boards under your feet, and
## nothing else in it at all. Same paper, same floor, so a screen using it is
## still in the same house.
static func _draw_bare_wall(c: Control) -> void:
	var s := c.size
	if s.x < 4.0 or s.y < 4.0:
		return
	var wall_h := s.y * 0.86
	_draw_wall(c, s, wall_h)
	_draw_floor(c, s, wall_h)
	_draw_vignette(c, s)


## Somebody is at the door. `amount` is 1 at the instant a fist lands and 0 at
## rest; the caller tweens it down.
##
## State ON the backdrop rather than an argument, because the room is drawn from
## a `draw` signal that takes no parameters — the alternative is rebuilding the
## node three times a knock. A view with no door ignores it.
static func set_knock(room: Control, amount: float) -> void:
	if room == null or not is_instance_valid(room):
		return
	room.set_meta("knock", amount)
	room.queue_redraw()


## The other end of the same room: the chair turned round, looking at the door.
##
## Same wall, door, coat and floor as the table view, seen from further up the
## wall. What it adds is the cold line of outside under the door and the warm
## pool of the lamp behind you — the light in here is yours, the light out there
## is not.
static func _draw_doorway(c: Control) -> void:
	var s := c.size
	if s.x < 4.0 or s.y < 4.0:
		return
	var wall_h := s.y * 0.80
	_draw_wall(c, s, wall_h)
	_draw_floor(c, s, wall_h)

	# The door, near enough to reach. Well off centre and to the RIGHT: a door
	# dead centre reads as a diagram of a door, and the screens that use this
	# view put their words down the left.
	var dw := minf(s.x * 0.185, s.y * 0.37)
	var leaf := Rect2(s.x * 0.655 - dw * 0.5, wall_h * 0.13, dw, wall_h * 0.87)
	# A knock moves the LEAF and not the frame, because that is what a door in a
	# frame does — it is the gap between them that rattles.
	var hit: float = float(c.get_meta("knock", 0.0))
	if hit > 0.001:
		leaf.position += Vector2(s.y * 0.006 * hit, -s.y * 0.0035 * hit)
	_draw_door(c, s, leaf, true, hit)
	_draw_coat(c, s, Vector2(s.x * 0.885, wall_h * 0.19), wall_h * 0.50)

	# The lamp behind you, thrown forward across the boards. It stops short of
	# the door, which is the whole point of it.
	for i in range(9, 0, -1):
		var f := float(i) / 9.0
		c.draw_circle(Vector2(s.x * 0.5, s.y * 1.02), s.x * 0.44 * f, Color(LAMPLIGHT, 0.013))
	_draw_vignette(c, s)


## The back wall: striped paper, a picture rail near the top, and a skirting
## board where it meets the floor. The stripes are what make it read as a room
## in a house rather than as a dark rectangle.
static func _draw_wall(c: Control, s: Vector2, wall_h: float) -> void:
	c.draw_rect(Rect2(0, 0, s.x, wall_h), WALL)
	var pitch := s.x * 0.032
	var x := pitch * 0.5
	var i := 0
	while x < s.x:
		# Two weights alternating, the way a printed paper has a wide band and a
		# hairline between them.
		var wide := i % 2 == 0
		c.draw_line(Vector2(x, 0), Vector2(x, wall_h),
			Color(WALL_STRIPE, 0.9 if wide else 0.45), pitch * (0.34 if wide else 0.10), true)
		x += pitch
		i += 1
	# The picture rail, and the skirting under it.
	var rail_y := wall_h * 0.16
	c.draw_line(Vector2(0, rail_y), Vector2(s.x, rail_y), Color(RAIL, 0.75), maxf(1.0, s.y * 0.005), true)
	c.draw_rect(Rect2(0, wall_h - s.y * 0.022, s.x, s.y * 0.022), Color(RAIL, 0.5))


## The floor, seen only in two narrow wedges either side of the table. Without
## it those wedges are flat background and the table reads as a shape cut out of
## a void rather than furniture standing on something. Boards crowding together
## toward the wall is the whole of the perspective.
static func _draw_floor(c: Control, s: Vector2, y: float) -> void:
	c.draw_rect(Rect2(0, y, s.x, s.y - y), FLOOR)
	for i in 6:
		var t := (float(i) + 1.0) / 7.0
		var by := y + (s.y - y) * pow(t, 1.8)
		c.draw_line(Vector2(0, by), Vector2(s.x, by), Color(FLOOR_SEAM, 0.55),
			maxf(1.0, s.y * 0.003), true)


## The door. It is the one prop in this room with a job: someone knocks on it,
## and a run ends when the knocking stops. Closed, panelled, brass knob, hinged
## on the far side so the knob faces the room.
static func _draw_door(c: Control, s: Vector2, leaf: Rect2, under_light: bool = false, hit: float = 0.0) -> void:
	var w := leaf.size.x
	# The architrave is a BORDER, not a filled rectangle behind the leaf. Filled,
	# it was a pale slab the size of a door sitting directly under the header
	# text, which is the loudest thing this room could possibly have done.
	var frame := leaf.grow_individual(w * 0.055, leaf.size.y * 0.035, w * 0.055, 0.0)
	c.draw_rect(frame, Color(DOOR_EDGE, 0.55), false, maxf(1.0, s.y * 0.005))
	c.draw_rect(leaf, DOOR)

	# Two recessed panels, each with a lit top edge so the recess reads.
	for k in 2:
		var ph := leaf.size.y * (0.40 if k == 0 else 0.30)
		var py := leaf.position.y + leaf.size.y * (0.09 if k == 0 else 0.60)
		var panel := Rect2(leaf.position.x + w * 0.16, py, w * 0.68, ph)
		c.draw_rect(panel, DOOR_PANEL)
		c.draw_line(panel.position, panel.position + Vector2(panel.size.x, 0),
			Color(DOOR_EDGE, 0.45), 1.0, true)
		c.draw_line(panel.position + Vector2(0, panel.size.y),
			panel.end, Color(0, 0, 0, 0.35), 1.0, true)

	# The knob, on the room side.
	var knob := Vector2(leaf.position.x + w * 0.10, leaf.position.y + leaf.size.y * 0.52)
	var knob_r := maxf(2.0, minf(s.y * 0.011, w * 0.07))
	c.draw_circle(knob, knob_r, Color(BRASS, 0.85))
	c.draw_circle(knob - Vector2(knob_r * 0.3, knob_r * 0.3), knob_r * 0.36, Color(1, 0.92, 0.75, 0.5))

	# A cold sliver of outside under the door. Only in the view that faces it —
	# on the reading screen the door is a detail at the back of the room, and a
	# glowing line under it would be the brightest thing on the table.
	if under_light:
		var cold := Color(0.56, 0.64, 0.78)
		# The spill first, ON THE FLOOR in front of the threshold and fading as
		# it goes — light under a door lands somewhere. Then the gap itself, a
		# hairline. A first pass drew the gap alone, thick and bright, and it
		# read as a strip light rather than as night on the other side.
		for i in 7:
			var f := float(i) / 7.0
			c.draw_rect(Rect2(leaf.position.x - w * 0.06 * f, leaf.end.y,
				w * (1.0 + 0.12 * f), s.y * 0.055 * f), Color(cold, 0.012))
		c.draw_rect(Rect2(leaf.position.x, leaf.end.y - s.y * 0.0015, w, s.y * 0.003),
			Color(cold, 0.20 + 0.55 * hit))
		# Whoever is out there is standing in the light, so a knock puts more of
		# them across the threshold, not less.
		if hit > 0.001:
			for i in 4:
				var g := float(i) / 4.0
				c.draw_rect(Rect2(leaf.position.x - w * 0.10 * g, leaf.end.y,
					w * (1.0 + 0.20 * g), s.y * 0.085 * g), Color(cold, 0.030 * hit))


## A coat on a hook by the door — TAKE THEIR COAT is the first thing a lot of
## readings open with, and this is where it goes.
static func _draw_coat(c: Control, s: Vector2, at: Vector2, length: float) -> void:
	c.draw_line(at, at + Vector2(0, s.y * 0.012), Color(BRASS, 0.6), maxf(1.0, s.y * 0.004), true)
	# Shoulders, then a body that widens and settles — a hung coat, not a person.
	var body := PackedVector2Array([
		at + Vector2(0, s.y * 0.014),
		at + Vector2(s.x * 0.028, s.y * 0.040),
		at + Vector2(s.x * 0.032, length),
		at + Vector2(-s.x * 0.032, length),
		at + Vector2(-s.x * 0.028, s.y * 0.040),
	])
	c.draw_colored_polygon(_soften(body, s.y * 0.016), COAT)
	c.draw_line(at + Vector2(0, s.y * 0.022), at + Vector2(0, length * 0.95),
		Color(0, 0, 0, 0.30), maxf(1.0, s.y * 0.004), true)


## The table, in perspective: narrow at the far edge, running off both sides at
## the front. Returns the cloth's outline, which the light and the shadows are
## measured against.
static func _draw_table(c: Control, s: Vector2) -> Array:
	var y := s.y * HORIZON + s.y * 0.02
	var top := PackedVector2Array([
		Vector2(s.x * 0.115, y), Vector2(s.x * 0.885, y),
		Vector2(s.x * 1.06, s.y * 1.02), Vector2(-s.x * 0.06, s.y * 1.02),
	])
	c.draw_colored_polygon(top, WOOD_DARK)
	# The lit far lip, which is what makes it a surface with a thickness rather
	# than a shape cut out of the wall.
	c.draw_line(Vector2(s.x * 0.115, y), Vector2(s.x * 0.885, y),
		Color(WOOD_LIGHT, 0.55), maxf(1.5, s.y * 0.006), true)

	# Grain, running away from the viewer along the perspective.
	for i in 13:
		var t := (float(i) + 0.5) / 13.0
		var a := Vector2(s.x * 0.115, y).lerp(Vector2(s.x * 0.885, y), t)
		var b := Vector2(-s.x * 0.06, s.y * 1.02).lerp(Vector2(s.x * 1.06, s.y * 1.02), t)
		c.draw_line(a, b, Color(WOOD_LIGHT, 0.05 + 0.045 * sin(t * 23.0)), 1.0, true)

	# The cloth, following the same perspective and hanging over the front edge.
	var cloth := PackedVector2Array([
		Vector2(s.x * 0.165, y + s.y * 0.045), Vector2(s.x * 0.835, y + s.y * 0.045),
		Vector2(s.x * 1.01, s.y * 0.99), Vector2(-s.x * 0.01, s.y * 0.99),
	])
	var soft := _soften(cloth, s.y * 0.07)
	c.draw_colored_polygon(soft, CLOTH)

	# A worn lighter patch in the middle, where a lifetime of hands has rubbed
	# the pile flat. Very soft — it should be felt, not noticed.
	var mid := Vector2(s.x * 0.5, s.y * 0.66)
	for i in range(6, 0, -1):
		var f := float(i) / 6.0
		c.draw_circle(mid, s.x * 0.30 * f, Color(CLOTH_WORN, 0.05))

	var edge := soft.duplicate()
	edge.append(edge[0])
	c.draw_polyline(edge, CLOTH_EDGE, 2.0, true)
	return [soft, mid]


## The Minitel, on the table at the reader's right: body, screen, keyboard. It
## is the same machine the 3615 screen dials, and the room is where it lives.
static func _draw_minitel(c: Control, s: Vector2) -> void:
	var u := s.y * 0.30            # the whole thing is about this tall
	var at := s * MINITEL_AT       # the front-bottom of it
	# What it stands in. Without a shadow it floats, and a Minitel floating a
	# centimetre above a tablecloth is the one thing nobody has seen.
	_blob(c, at + Vector2(0, u * 0.02), u * 0.52, u * 0.10, Color(0, 0, 0, 0.32))

	# The keyboard slab, nearest the viewer.
	var kb := PackedVector2Array([
		at + Vector2(-u * 0.42, -u * 0.10), at + Vector2(u * 0.42, -u * 0.10),
		at + Vector2(u * 0.46, 0.0), at + Vector2(-u * 0.46, 0.0),
	])
	c.draw_colored_polygon(kb, MINITEL_SHADE)
	c.draw_colored_polygon(_shift(kb, Vector2(0, -u * 0.035)), MINITEL_BODY)
	# Keys, as a grid of small dark marks. Four rows is enough to read.
	for row in 4:
		for col in 9:
			var k := at + Vector2((float(col) - 4.0) * u * 0.088,
				-u * 0.055 - float(row) * u * 0.028)
			c.draw_rect(Rect2(k - Vector2(u * 0.026, u * 0.010),
				Vector2(u * 0.052, u * 0.019)), Color(MINITEL_DARK, 0.75))

	# The body, standing up behind the keyboard.
	var body_bottom := at.y - u * 0.17
	var body := PackedVector2Array([
		Vector2(at.x - u * 0.36, body_bottom - u * 0.62),
		Vector2(at.x + u * 0.36, body_bottom - u * 0.62),
		Vector2(at.x + u * 0.40, body_bottom),
		Vector2(at.x - u * 0.40, body_bottom),
	])
	c.draw_colored_polygon(_soften(body, u * 0.05), MINITEL_SHADE)
	c.draw_colored_polygon(_soften(_shift(body, Vector2(-u * 0.012, -u * 0.014)), u * 0.05), MINITEL_BODY)

	# The screen: recessed, dark, with the phosphor still warm in it.
	var screen := Rect2(at.x - u * 0.28, body_bottom - u * 0.55, u * 0.56, u * 0.40)
	c.draw_rect(screen.grow(u * 0.018), MINITEL_DARK)
	c.draw_rect(screen, MINITEL_SCREEN)
	for i in range(4, 0, -1):
		var f := float(i) / 4.0
		c.draw_rect(screen.grow(-u * 0.02 + u * 0.05 * (1.0 - f)), Color(MINITEL_GLOW, 0.030))
	# A few lines of text on it. Not words — at this size words would be noise;
	# what reads is that something is written there.
	const SCREEN_LINES := [0.72, 0.50, 0.84, 0.34]
	for line in SCREEN_LINES.size():
		var ly := screen.position.y + u * 0.062 + float(line) * u * 0.075
		var lw: float = screen.size.x * SCREEN_LINES[line]
		c.draw_line(Vector2(screen.position.x + u * 0.045, ly),
			Vector2(screen.position.x + u * 0.045 + lw, ly), Color(MINITEL_GLOW, 0.40),
			maxf(1.0, u * 0.016), true)


## Where the props stand. They sit BEHIND the screen's words, so this is not a
## taste question but a question of which parts of the table the reading screen
## leaves empty: the left third, from the bars down to the hand label, is solid
## text. These two spots are clear in every layout the screen produces.
const MINITEL_AT := Vector2(0.875, 0.535)


## The door's leaf in the table view, on a room of size `s`.
static func door_leaf(s: Vector2) -> Rect2:
	var wall_h := s.y * HORIZON
	return Rect2(s.x * 0.615, wall_h * 0.10, s.x * 0.155, wall_h * 0.90)


## Where a hand can go on the door: its lower half, from the knob down. The top
## of it stands behind the header's buttons and the sign's rule.
static func door_rect(s: Vector2) -> Rect2:
	var leaf := door_leaf(s)
	return Rect2(leaf.position.x, leaf.position.y + leaf.size.y * 0.52, leaf.size.x, leaf.size.y * 0.48)


## The cup and its saucer, on a room of size `s`.
static func cup_rect(s: Vector2) -> Rect2:
	var u := s.y * 0.085
	var at := s * TEACUP_AT
	return Rect2(at.x - u * 0.66, at.y - u * 0.66, u * 1.40, u * 0.96)


## Where the Minitel's body and screen are on a room of size `s` — not the
## keyboard, which sits low enough to run under whatever the screen puts at the
## bottom of the table. The same measurements _draw_minitel() draws with, for
## the reading screen to put a hand on it.
static func minitel_rect(s: Vector2) -> Rect2:
	var u := s.y * 0.30
	var at := s * MINITEL_AT
	var body_bottom := at.y - u * 0.17
	return Rect2(at.x - u * 0.40, body_bottom - u * 0.62, u * 0.80, u * 0.62)
const TEACUP_AT := Vector2(0.635, 0.435)


## A cup of tea, going cold on the far side of the table where the sitter left
## it. POUR THE TEA and WARM THE CUP are both cards; this is the cup they mean.
## The room's meta "tea" is how much is left in the cup, 1 full to 0 empty; "sip"
## is how far through being lifted to the lips it is, 0 to 1 and back.
static func _draw_teacup(c: Control, s: Vector2) -> void:
	var u := s.y * 0.085
	var at := s * TEACUP_AT
	var tea := clampf(float(c.get_meta("tea", 1.0)), 0.0, 1.0)
	var sip := clampf(float(c.get_meta("sip", 0.0)), 0.0, 1.0)

	# Saucer, then the shadow it sits in.
	c.draw_circle(at + Vector2(u * 0.06, u * 0.05), u * 0.62, Color(0, 0, 0, 0.28 * (1.0 - sip * 0.5)))
	_blob(c, at, u * 0.60, u * 0.24, CHINA_SHADE)
	_blob(c, at - Vector2(0, u * 0.03), u * 0.54, u * 0.20, CHINA)

	# A sip lifts the cup off the saucer and tips it toward you: everything from
	# here is drawn raised and turned.
	if sip > 0.001:
		c.draw_set_transform(at + Vector2(0, -u * 0.55 * sip), -0.35 * sip, Vector2.ONE)
		at = Vector2.ZERO

	# The cup: a body tapering down onto the saucer, an ellipse of tea on top.
	var rim := at - Vector2(0, u * 0.44)
	var body := PackedVector2Array([
		rim + Vector2(-u * 0.34, 0), rim + Vector2(u * 0.34, 0),
		at + Vector2(u * 0.24, -u * 0.06), at + Vector2(-u * 0.24, -u * 0.06),
	])
	c.draw_colored_polygon(_soften(body, u * 0.07), CHINA_SHADE)
	c.draw_colored_polygon(_soften(_shift(body, Vector2(-u * 0.03, 0)), u * 0.07), CHINA)
	# The handle, on the outside.
	c.draw_arc(rim + Vector2(u * 0.40, u * 0.18), u * 0.17, -PI * 0.55, PI * 0.55,
		12, CHINA_SHADE, maxf(1.5, u * 0.07), true)
	_blob(c, rim, u * 0.34, u * 0.12, CHINA_SHADE)
	# The tea, lower and narrower as it goes down the tapering cup. An empty
	# cup shows its own inside, and the ring the tea left.
	if tea > 0.01:
		var w := lerpf(0.62, 1.0, tea)
		_blob(c, rim + Vector2(0, u * 0.05 * (1.0 - tea)), u * 0.28 * w, u * 0.09 * w, TEA.darkened(0.25 * (1.0 - tea)))
	else:
		_blob(c, rim, u * 0.28, u * 0.09, CHINA.darkened(0.35))
		c.draw_arc(rim + Vector2(0, u * 0.02), u * 0.18, 0.0, TAU, 18, Color(TEA, 0.35), maxf(1.0, u * 0.02), true)
	if sip > 0.001:
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The lamp overhead, as the light it throws rather than as a lamp: a warm pool
## on the cloth falling off toward the edges of the room. Nothing in the game's
## framing lets you see the ceiling, and a light you can feel is worth more than
## a lamp you can point at.
static func _draw_light(c: Control, s: Vector2, cloth: Array) -> void:
	var mid: Vector2 = cloth[1]
	for i in range(9, 0, -1):
		var f := float(i) / 9.0
		c.draw_circle(mid - Vector2(0, s.y * 0.06), s.x * 0.42 * f, Color(LAMPLIGHT, 0.012))


## Vignette: soft bands darkening the outside, which puts the eye in the middle
## of the table where the cards are — and, just as usefully, keeps the room from
## competing with the words printed over it.
static func _draw_vignette(c: Control, s: Vector2) -> void:
	var depth := 22
	for i in depth:
		var f := float(i) / float(depth)
		var a := 0.05 * (1.0 - f)
		var band := s.y * 0.16 * f
		c.draw_rect(Rect2(0, 0, s.x, band), Color(0, 0, 0, a))
		c.draw_rect(Rect2(0, s.y - band, s.x, band), Color(0, 0, 0, a))
		var side := s.x * 0.10 * f
		c.draw_rect(Rect2(0, 0, side, s.y), Color(0, 0, 0, a))
		c.draw_rect(Rect2(s.x - side, 0, side, s.y), Color(0, 0, 0, a))


# ── the hands ───────────────────────────────────────────────────────────

## A pair of hands rising from the bottom edge, fingers curling up over
## whatever is drawn in front of them. `marks` is Run.state's marks array; each
## one is placed on a hand according to its `kind`.
##
## Sized by its parent — pass it a Control that spans the width under the fan.
## The hands sit at the two ends, so the cards appear to be held between them.
## Add it AFTER the cards: the fingertips have to draw over their lower edge,
## which is the whole difference between hands holding a fan and hands drawn
## near one.
##
## `span` is an optional Callable returning the horizontal extent of the thing
## being held, as a Vector2 of local x coordinates. Called at DRAW time — after
## layout — so it can measure the fan itself, which it must: a hand of two cards
## and a hand of nine are not the same width, and hands nailed to fixed
## fractions hold the first at arm's length and the second by the middle.
## Return a degenerate span, or pass nothing, to fall back to those fractions.
##
## `reach` is how far the fingers extend. 1.0 is a hand holding something: the
## fingers stretch to the top of the band and close over whatever is drawn
## there. Below 1.0 they shorten and curl, and the hand OPENS — which is what a
## pair of hands that has just let go of something looks like, and what the
## reading screen asks for when a single card is left floating above them.
static func hands(marks: Array, span: Callable = Callable(), reach: float = 1.0) -> Control:
	# A script of its own, loaded by path (see CLAUDE.md): the hands MOVE now —
	# they rest, lay a card, flinch — and something has to ask Feel for the pose
	# every frame. The drawing stays here, static, where the tests can read it.
	var c: Control = load("res://scenes/Hands.gd").new()
	# Named so a test can find it. The hands are a layer with no text on them
	# and no widget in them, so there is nothing else to identify them by.
	c.name = "Hands"
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A floor, not a size: whoever places the hands decides their band. At 110
	# this floor was taller than the band the reading asks for, and quietly
	# stretched it 24px down past the bottom of the screen, wrists and all.
	c.custom_minimum_size.y = 60
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.marks = marks.duplicate()
	c.span = span
	c.reach = clampf(reach, 0.35, 1.0)
	c.resized.connect(func(): c.queue_redraw())
	return c


## `poses` is {left, right}, each a pose from Feel.hand_pose(): how far the hand
## is lifted, turned, reaching and spread. Missing, a hand is drawn as it rests.
static func _draw_hands(c: Control, marks: Array, span: Callable, reach: float, poses: Dictionary = {}) -> void:
	var s := c.size
	if s.x < 80.0 or s.y < 20.0:
		return
	var hands_of := split_marks(marks)
	var bases := hand_bases(s, span, reach)
	_draw_posed(c, bases[0], 1.0, hands_of[0], reach, poses.get("left", {}))
	_draw_posed(c, bases[1], -1.0, hands_of[1], reach, poses.get("right", {}))


## Marks alternate between the two hands in the order they were won, so a
## player can find a particular one again: the third ring you took is always on
## the same finger. [left, right].
static func split_marks(marks: Array) -> Array:
	var left: Array = []
	var right: Array = []
	for i in marks.size():
		if i % 2 == 0:
			left.append(marks[i])
		else:
			right.append(marks[i])
	return [left, right]


## Where the two hands stand, [left, right], each a point on the bottom edge of
## a band of size `s`. `span` and `reach` as for hands().
static func hand_bases(s: Vector2, span: Callable, reach: float) -> Array:
	# How much room one hand takes, thumb to little finger. Everything below is
	# spaced in these, so a hand is never asked to stand somewhere it does not
	# fit.
	var hand_w := s.y * 0.72

	var centre := s.x * 0.5
	var half := s.x * 0.37
	if span.is_valid():
		var measured: Vector2 = span.call()
		if measured.y > measured.x:
			centre = (measured.x + measured.y) * 0.5
			# Just INSIDE the edges of what is held, so the fingers land on the
			# cards rather than beside them.
			half = (measured.y - measured.x) * 0.5 - hand_w * 0.28
	# A floor on how close the two hands may come. A single card is barely wider
	# than one hand, so following its edges puts the palms together over the only
	# card in play. An OPEN hand needs more room than a closed one — its fingers
	# curl inward across the palm — so the floor rises as the reach drops.
	half = maxf(half, hand_w * (0.95 + (1.0 - reach) * 0.35))
	# And never off the screen, however wide the fan gets.
	return [Vector2(clampf(centre - half, hand_w * 0.45, s.x * 0.5), s.y),
		Vector2(clampf(centre + half, s.x * 0.5, s.x - hand_w * 0.45), s.y)]


## EVERY MARK ON BOTH HANDS, where it is drawn with the hands at rest, in the
## band's own coordinates: mark_places() for each hand, with a `hand` of "left"
## or "right". What a test asks when it wants to know whether a player can see
## what they won — the same placement the drawing uses, not a copy of it.
static func worn(s: Vector2, marks: Array, span: Callable = Callable(), reach: float = 1.0) -> Array:
	var out: Array = []
	if s.x < 80.0 or s.y < 20.0:
		return out
	var hands_of := split_marks(marks)
	var bases := hand_bases(s, span, reach)
	for i in 2:
		var flip := 1.0 if i == 0 else -1.0
		var parts := hand_parts(bases[i], s.y, flip, reach)
		for place in mark_places(hands_of[i], parts["palm"], parts["fingers"], s.y, flip, parts["thumb"]):
			place["hand"] = "left" if i == 0 else "right"
			out.append(place)
	return out


## One hand in a pose. The whole hand turns about the middle of its wrist, where
## it leaves the bottom of the screen, so a hand that turns stays attached to an
## arm; `lift` is in band heights, up.
static func _draw_posed(c: Control, base: Vector2, flip: float, marks: Array, reach: float, pose: Dictionary) -> void:
	var h := c.size.y
	var lift := float(pose.get("lift", 0.0)) * h
	var turn := deg_to_rad(float(pose.get("turn", 0.0))) * flip
	var r := reach * float(pose.get("reach", 1.0))
	var spread := float(pose.get("spread", 1.0))
	if is_zero_approx(lift) and is_zero_approx(turn):
		_draw_hand(c, base, flip, marks, r, spread)
		return
	var xf := Transform2D(turn, base + Vector2(0, -lift))
	c.draw_set_transform_matrix(xf)
	_draw_hand(c, Vector2.ZERO, flip, marks, r, spread, xf)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


## The hand's proportions, as fractions of the band height. Four fingers,
## longest in the middle, each two segments with a bend at the knuckle.
## The palm is ABOVE the band's bottom, with the forearm running on below it.
## It sat just below once, with fingers a fifth longer reaching the same place:
## the back of the hand — where every tattoo, scar and bracelet goes — was under
## the bottom edge, and the fingertips were all a player saw of their marks.
const PALM_DROP := -0.20         # how far the palm sits below the band's bottom
const KNUCKLE_Y := -0.19         # where the fingers leave the hand
const FINGER_LENGTHS := [0.58, 0.69, 0.64, 0.48]
const FINGER_WIDTHS := [0.048, 0.052, 0.050, 0.043]
const FINGER_SPREAD := 0.135
const MAX_REACH := 1.1


## Where one hand's four fingers are: [root, knuckle, tip, width] each, in the
## band's own coordinates, with `base` on its bottom edge and `flip` +1 for the
## left hand and -1 for the right.
##
## Public, and separate from the drawing, for the same reason mark_places() is:
## a test asking whether the fingertips clear a floating card must read the SAME
## geometry the drawing does. Re-deriving it would only assert that two copies
## of a formula agree.
static func finger_geometry(base: Vector2, h: float, flip: float, reach: float, spread: float = 1.0) -> Array:
	# A gesture may stretch a little past a holding hand (a card being pressed
	# down); never past that, or the fingers leave the knuckles behind.
	var r := clampf(reach, 0.35, MAX_REACH)
	var palm := base + Vector2(0, PALM_DROP * h)
	var out := Vector2(0.12 * flip * spread, -1.0).normalized()
	# The less a hand reaches, the more it curls. Simply shortening the fingers
	# gives a hand with stubs on it; shortening AND bending them gives an open
	# hand, which is what a hand that has just let go of something looks like.
	var curl := Vector2((0.46 + (1.0 - r) * 1.30) * flip, -1.0).normalized()
	var fingers: Array = []
	for i in FINGER_LENGTHS.size():
		var root := palm + Vector2((float(i) - 1.5) * FINGER_SPREAD * h * flip * lerpf(1.0, spread, 0.35), KNUCKLE_Y * h)
		var length: float = float(FINGER_LENGTHS[i]) * h * r
		var knuckle := root + out * (length * 0.58)
		fingers.append([root, knuckle, knuckle + curl * (length * 0.42),
			float(FINGER_WIDTHS[i]) * h])
	return fingers


## The parts of one hand that things are worn on: the `palm` centre; `fingers`,
## each finger's lower segment as [root, knuckle, width, tip]; and the `thumb`
## the same way. What mark_places() is given, by the drawing and by worn().
static func hand_parts(base: Vector2, h: float, flip: float, reach: float, spread: float = 1.0) -> Dictionary:
	var palm := base + Vector2(0, PALM_DROP * h)
	var fingers: Array = []
	for f in finger_geometry(base, h, flip, reach, spread):
		fingers.append([f[0], f[1], f[3], f[2]])
	# Across the outside and lower than the fingers, resting against the near
	# edge of the fan.
	var t_root := palm + Vector2(-0.29 * h * flip, 0.03 * h)
	var t_knuckle := t_root + Vector2(-0.11 * h * flip, -0.21 * h)
	var t_tip := t_knuckle + Vector2(0.07 * h * flip, -0.17 * h)
	return {"palm": palm, "fingers": fingers, "thumb": [t_root, t_knuckle, 0.062 * h, t_tip]}


## One hand, rooted at `base` (on the bottom edge) and angled inward.
## `flip` is +1 for the left hand and -1 for the right.
##
## EVERY MEASUREMENT IS A FRACTION OF THE BAND HEIGHT, so the hand keeps its
## proportions whatever height the screen gives it and — the part that matters —
## the fingertips always land at the same place: a fixed fraction from the top.
## The caller positions the band; that alone decides how far up the cards the
## fingers reach.
## `xf` is the transform the hand is being drawn under (its pose), so a mark's
## drawing, which has to be turned along its finger, can be turned inside it.
static func _draw_hand(c: Control, base: Vector2, flip: float, marks: Array, reach: float = 1.0,
		spread: float = 1.0, xf: Transform2D = Transform2D.IDENTITY) -> void:
	var h := c.size.y

	# The back of the hand sits above the bottom of the band, so all of it is on
	# screen: fingers growing out of nothing read as a mitten, and the tattoos,
	# scars and bracelets that go here need somewhere to be seen. What falls
	# below the band is the forearm, running off the bottom of the screen.
	var palm := base + Vector2(0, PALM_DROP * h)
	# The forearm, off the bottom of the screen, so a hand that lifts in a
	# gesture stays attached to someone.
	var elbow := palm + Vector2(-0.10 * h * flip, 0.95 * h)
	for pass_i in 3:
		_taper(c, palm, elbow, 0.25 * h * PASS_GROW[pass_i] / PASS_GROW[1], 0.27 * h * PASS_GROW[pass_i] / PASS_GROW[1],
			SKIN_PASSES[pass_i])
	# A cuff, where the sleeve starts.
	_taper(c, elbow.lerp(palm, 0.35), elbow, 0.30 * h, 0.31 * h, COAT)
	_blob(c, palm, 0.345 * h, 0.315 * h, SKIN_LINE)
	_blob(c, palm, 0.330 * h, 0.300 * h, SKIN_SHADE)
	_blob(c, palm + Vector2(0.01 * h * flip, 0.02 * h), 0.295 * h, 0.260 * h, SKIN)

	var fingers := finger_geometry(base, h, flip, reach, spread)
	for finger in fingers:
		var root: Vector2 = finger[0]
		var knuckle: Vector2 = finger[1]
		var tip: Vector2 = finger[2]
		var w: float = finger[3]

		# Dark first, then the shaded skin, then the lit skin inset toward the
		# light: three passes give an edge without drawing an outline over the
		# fill, and the dark pass of the next finger separates it from this one.
		for pass_i in 3:
			var col: Color = SKIN_PASSES[pass_i]
			var grow: float = PASS_GROW[pass_i]
			var shift := Vector2.ZERO if pass_i < 2 else Vector2(w * 0.14 * flip, w * 0.10)
			_taper(c, root + shift, knuckle + shift, w * grow, w * 0.94 * grow, col)
			_taper(c, knuckle + shift, tip + shift, w * 0.94 * grow, w * 0.80 * grow, col)

		# The nail, following the last segment: a paler oval at the very end.
		var nail_dir := (tip - knuckle).normalized()
		_taper(c, tip - nail_dir * (w * 1.05), tip - nail_dir * (w * 0.25),
			w * 0.50, w * 0.58, Color(0.85, 0.73, 0.66, 0.75))

		# A crease at the bend, so a finger reads as jointed and not as a peg.
		var along := (knuckle - root).normalized()
		var across := Vector2(-along.y, along.x) * (w * 0.70)
		c.draw_line(knuckle - across, knuckle + across, Color(SKIN_LINE, 0.40), maxf(1.0, w * 0.16), true)

		# The tendon running from the knuckle down the back of the hand. Four
		# faint lines are the difference between the back of a hand and a mitt.
		c.draw_line(root, root.lerp(palm, 0.62), Color(SKIN_LINE, 0.16), maxf(1.0, w * 0.24), true)

	# The thumb, across the outside and lower than the fingers, resting against
	# the near edge of the fan.
	var parts := hand_parts(base, h, flip, reach, spread)
	var thumb: Array = parts["thumb"]
	var t_root: Vector2 = thumb[0]
	var t_knuckle: Vector2 = thumb[1]
	var tw: float = thumb[2]
	var t_tip: Vector2 = thumb[3]
	for pass_i in 3:
		var col: Color = SKIN_PASSES[pass_i]
		var grow: float = PASS_GROW[pass_i]
		_taper(c, t_root, t_knuckle, tw * grow, tw * 0.92 * grow, col)
		_taper(c, t_knuckle, t_tip, tw * 0.92 * grow, tw * 0.78 * grow, col)

	_draw_marks(c, marks, palm, parts["fingers"], h, flip, thumb, xf)


## The four kinds this knows how to draw. Public because a test asserts that
## every kind the content actually uses is one of them: a mark of an unknown
## kind is skipped, which is right for a pack inventing one and very wrong if
## the base game quietly gains a fifth.
const KINDS := ["RING", "TATTOO", "SCAR", "BOON"]


## Where on the hand a mark may say it is worn (its `on` field, in marks.json
## and relics.json), and what each place is. Public for the same reason KINDS
## is: tests/test_scenes.gd holds the content to it.
const PLACES := {
	"index": "a finger — a ring on it, or ink along it",
	"middle": "a finger",
	"ring": "a finger",
	"little": "a finger",
	"thumb": "the thumb",
	"nails": "the fingertips, all four",
	"back": "the back of the hand, in a row across it",
	"wrist": "where the hand leaves the screen — a bracelet, or ink",
	"knuckles": "across the knuckles",
	"above": "held above the hand, not worn: a small light",
}

## Which place a mark goes to when it does not say.
const DEFAULT_PLACE := {"RING": "", "TATTOO": "back", "SCAR": "knuckles", "BOON": "above"}

## The fingers, in the order finger_geometry() builds them: index nearest the
## thumb.
const FINGERS := ["index", "middle", "ring", "little"]


## WHERE every mark goes, as data. Separate from the drawing so it can be
## checked without a screen: the promise this file makes is that a mark you won
## is a mark you can see.
##
## One entry per mark of a KNOWN kind, in order, each carrying its `place`, the
## point it is drawn at, and its tint. An unknown kind gets no entry — a pack
## inventing one should show nothing rather than a ring it did not ask for. A
## known kind at a place nobody knows goes where its kind usually goes.
##
## `fingers` is each finger's LOWER segment, root to knuckle (where a ring is
## worn), then its width, then — when the drawing has it — the fingertip.
## `thumb` is the same for the thumb. `h` is the band height every measurement
## here is a fraction of, the same unit _draw_hand() uses.
static func mark_places(marks: Array, palm: Vector2, fingers: Array, h: float, flip: float, thumb: Array = []) -> Array:
	var used := {}
	var on_finger := {}
	var rings := 0
	var places: Array = []
	for m in marks:
		var kind := str(m.get("kind", ""))
		if not DEFAULT_PLACE.has(kind):
			continue
		var where := str(m.get("on", ""))
		if not PLACES.has(where):
			where = DEFAULT_PLACE[kind]
		# A ring that does not say goes on the next finger round, and WRAPS
		# rather than stopping at the fourth: a run can hand out more rings than
		# a hand has fingers, and one that is simply not drawn is a reward the
		# player was told they had and cannot find.
		if where == "" or (where == "thumb" and thumb.size() < 2):
			where = FINGERS[rings % FINGERS.size()] if kind == "RING" else "back"
		if kind == "RING" and str(m.get("on", "")) == "":
			rings += 1
		var slot: int = used.get(where + kind, 0)
		used[where + kind] = slot + 1
		var place := {"kind": kind, "place": where, "tint": _mark_color(m), "n": str(m.get("n", "")), "turn": 0.0}
		var fi := FINGERS.find(where)
		if fi >= 0 and not fingers.is_empty():
			var finger: Array = fingers[fi % fingers.size()]
			# Rings stack down a finger; a tattoo on one sits between them and
			# the knuckle.
			var tier: int = on_finger.get(fi, 0)
			on_finger[fi] = tier + 1
			place["finger"] = finger
			place["tier"] = tier
			place["at"] = _ring_point(finger, tier) if kind == "RING" else _along(finger, 0.30 + 0.12 * slot)
			place["turn"] = _angle_of(finger)
		elif where == "thumb":
			var tier: int = on_finger.get("thumb", 0)
			on_finger["thumb"] = tier + 1
			place["finger"] = thumb
			place["tier"] = tier
			place["at"] = _ring_point(thumb, tier) if kind == "RING" else _along(thumb, 0.45)
			place["turn"] = _angle_of(thumb)
		else:
			match where:
				"nails":
					var tips: Array = []
					for f in fingers:
						tips.append(f[3] if f.size() > 3 else f[1])
					place["tips"] = tips
					place["at"] = tips[0] if not tips.is_empty() else palm
				"back":
					# In a row across the back of the hand, clear of the knuckles
					# above and the wrist below.
					place["at"] = palm + Vector2(float(slot % 3 - 1) * 0.105 * h,
						-0.11 * h + float(slot / 3) * 0.075 * h)
				"wrist":
					# The very bottom of the screen, where the hand becomes an arm.
					# A bracelet is a band across it; ink sits to the outside.
					place["at"] = palm + Vector2((0.0 if kind == "RING" else -0.13 * flip) * h,
						0.12 * h - float(slot) * 0.035 * h)
				"knuckles":
					place["at"] = palm + Vector2(0, -0.215 * h - float(slot) * 0.055 * h)
				"above":
					# OUTSIDE the fingers, on the side away from the fan — over them
					# it read as a bead stuck to a knuckle, and over the cards it
					# would cover the text.
					place["at"] = palm + Vector2(-0.38 * h * flip, -0.58 * h - float(slot) * 0.15 * h)
		places.append(place)
	return places


## The size a mark's own drawing is shown at, in band heights, by where it is.
## An artist draws on a 256px square (docs/ART_GUIDE.md); this is how big that
## square is on the hand.
const MARK_ART_SIZE := {"finger": 0.11, "thumb": 0.12, "back": 0.16, "wrist": 0.20, "knuckles": 0.22,
	"nails": 0.06, "above": 0.16}


static func _draw_marks(c: Control, marks: Array, palm: Vector2, fingers: Array, h: float, flip: float,
		thumb: Array = [], xf: Transform2D = Transform2D.IDENTITY) -> void:
	for place in mark_places(marks, palm, fingers, h, flip, thumb):
		var at: Vector2 = place["at"]
		var tint: Color = place["tint"]
		var where := str(place["place"])
		# A mark somebody has drawn is shown as drawn, turned to lie along the
		# finger it is on. Until then, the procedural stand-in for its kind.
		var art: Texture2D = Art.mark_texture(str(place["n"])) if str(place["n"]) != "" else null
		if art != null:
			var key := "finger" if FINGERS.has(where) else where
			var side := float(MARK_ART_SIZE.get(key, 0.14)) * h
			for point in place.get("tips", [at]):
				c.draw_set_transform_matrix(xf * Transform2D(float(place["turn"]), point))
				c.draw_texture_rect(art, Rect2(Vector2(-side, -side) * 0.5, Vector2(side, side)), false)
			c.draw_set_transform_matrix(xf)
			continue
		match str(place["kind"]):
			"RING":
				if where == "wrist":
					_draw_bracelet(c, at, tint, h)
				else:
					_draw_ring(c, place["finger"], at, tint, h)
			"TATTOO":
				if where == "nails":
					for tip in place["tips"]:
						c.draw_circle(tip, 0.012 * h, Color(tint, 0.55))
				else:
					_draw_tattoo(c, at, tint, h * (0.6 if place.has("finger") else 1.0))
			"SCAR":
				_draw_scar(c, at, h, flip)
			"BOON":
				_glow(c, at, 0.055 * h, tint)


## A point `t` of the way along a segment [root, knuckle, …].
static func _along(finger: Array, t: float) -> Vector2:
	if finger.size() < 2:
		return Vector2.ZERO
	return (finger[0] as Vector2).lerp(finger[1], clampf(t, 0.0, 1.0))


## Which way a finger points, as an angle a drawing can be turned by so that its
## top runs along the finger toward the tip.
static func _angle_of(finger: Array) -> float:
	if finger.size() < 2:
		return 0.0
	return ((finger[1] as Vector2) - (finger[0] as Vector2)).angle() + PI * 0.5


## A bracelet: a band across the wrist, with the same one highlight a ring has.
static func _draw_bracelet(c: Control, at: Vector2, tint: Color, h: float) -> void:
	var half := Vector2(0.21 * h, 0.0)
	var sag := Vector2(0, 0.02 * h)
	var pts := PackedVector2Array([at - half, at - half * 0.5 + sag, at + sag * 1.2, at + half * 0.5 + sag, at + half])
	c.draw_polyline(pts, Color(0.04, 0.03, 0.03, 0.55), 0.042 * h, true)
	c.draw_polyline(pts, tint, 0.028 * h, true)
	c.draw_circle(at - half * 0.4 + sag * 0.6, 0.011 * h, Color(1, 1, 1, 0.6))


## Where a ring sits on `finger` ([root, knuckle, width]) — `tier` 0 just below
## the knuckle, each one after that a little further down the finger.
static func _ring_point(finger: Array, tier: int) -> Vector2:
	if finger.size() < 2:
		return Vector2.ZERO
	var root: Vector2 = finger[0]
	var knuckle: Vector2 = finger[1]
	return root.lerp(knuckle, maxf(0.18, 0.62 - 0.22 * float(tier)))


## A band around a finger, below the knuckle so it reads as worn rather than
## balanced on the end. `finger` is [root, knuckle, width].
static func _draw_ring(c: Control, finger: Array, at: Vector2, tint: Color, h: float) -> void:
	if finger.size() < 3:
		return
	var root: Vector2 = finger[0]
	var knuckle: Vector2 = finger[1]
	var along := (knuckle - root).normalized()
	var across: Vector2 = Vector2(-along.y, along.x) * (float(finger[2]) * 1.16)
	var thickness := 0.030 * h
	c.draw_line(at - across, at + across, Color(0.04, 0.03, 0.03, 0.55), thickness + 0.014 * h, true)
	c.draw_line(at - across, at + across, tint, thickness, true)
	# One highlight dot, which is what makes metal look like metal.
	c.draw_circle(at - across * 0.35 - along * (0.005 * h), 0.012 * h, Color(1, 1, 1, 0.6))


static func _draw_tattoo(c: Control, at: Vector2, tint: Color, h: float) -> void:
	# Three short strokes: enough to read as ink at this size, and nothing that
	# pretends to be a design an artist has not drawn yet.
	for i in 3:
		var a := float(i) * TAU / 3.0 + 0.4
		var v := Vector2(cos(a), sin(a)) * (0.046 * h)
		c.draw_line(at - v, at + v, Color(tint, 0.78), 0.017 * h, true)


static func _draw_scar(c: Control, at: Vector2, h: float, flip: float) -> void:
	var half := 0.115 * h
	var pale := Color(0.86, 0.76, 0.70, 0.66)
	c.draw_line(at + Vector2(-half * flip, 0.016 * h), at + Vector2(half * flip, -0.016 * h),
		pale, 0.015 * h, true)


static func _glow(c: Control, at: Vector2, r: float, tint: Color) -> void:
	for i in range(5, 0, -1):
		var f := float(i) / 5.0
		c.draw_circle(at, r * f * 1.9, Color(tint, 0.07))
	c.draw_circle(at, r * 0.42, Color(tint, 0.72))


## A mark's colour: its element if it has one, gold otherwise. Rings that do
## something to money, energy or cards are all gold — the element is the only
## thing the data gives that is genuinely a colour.
static func _mark_color(m: Dictionary) -> Color:
	var el := str(m.get("el", ""))
	if el != "" and Content.elements.has(el):
		return UIKit.el_color(el)
	return UIKit.GOLD


# ── drawing helpers ─────────────────────────────────────────────────────

## A filled ellipse. draw_circle only does circles, and a palm is not one.
static func _blob(c: Control, at: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var steps := 28
	for i in steps:
		var a := float(i) / float(steps) * TAU
		pts.append(at + Vector2(cos(a) * rx, sin(a) * ry))
	c.draw_colored_polygon(pts, col)


## A rounded bar from `from` to `to`, `r0` thick at one end and `r1` at the
## other — one segment of one finger. Drawn as a polygon rather than a line so
## the ends are properly round at any thickness, and tapered because a finger
## that is the same width along its whole length is a peg.
static func _taper(c: Control, from: Vector2, to: Vector2, r0: float, r1: float, col: Color) -> void:
	var along := (to - from)
	if along.length() < 0.01:
		return
	along = along.normalized()
	var perp := Vector2(-along.y, along.x)
	var pts := PackedVector2Array()
	var steps := 9
	for i in steps + 1:
		var a := float(i) / float(steps) * PI
		pts.append(to + (perp * r1).rotated(-a))
	for i in steps + 1:
		var a := float(i) / float(steps) * PI
		pts.append(from - (perp * r0).rotated(-a))
	c.draw_colored_polygon(pts, col)


## The same polygon with every corner rounded off, using the corner itself as
## the control point of a quadratic curve between the two edges meeting there.
##
## Takes any polygon, not a rectangle, because nothing in this room is one: the
## table and cloth are trapezoids drawn in perspective, and the Minitel's body
## and the cup are tapered.
static func _soften(points: PackedVector2Array, r: float, steps: int = 5) -> PackedVector2Array:
	var n := points.size()
	if n < 3 or r <= 0.0:
		return points
	var out := PackedVector2Array()
	for i in n:
		var prev := points[(i - 1 + n) % n]
		var cur := points[i]
		var next := points[(i + 1) % n]
		# Never eat more than the edge can spare, or two roundings on a short
		# edge cross each other and the polygon turns inside out.
		var a := cur + (prev - cur).normalized() * minf(r, (prev - cur).length() * 0.45)
		var b := cur + (next - cur).normalized() * minf(r, (next - cur).length() * 0.45)
		for j in steps + 1:
			var t := float(j) / float(steps)
			out.append(a.lerp(cur, t).lerp(cur.lerp(b, t), t))
	return out


## The same polygon, moved. Used to lay a lit copy of a shape over its shaded
## one, which is how everything in this room gets an edge without an outline.
static func _shift(points: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in points:
		out.append(p + by)
	return out
