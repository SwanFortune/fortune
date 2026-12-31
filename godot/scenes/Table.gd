## Where things are in the parlour, and the reader's own hands holding the fan with
## every mark they have picked up on them. The room itself is rendered (Room.gd,
## art/ink/); the hands are engraved (assets/shaders/hand.gdshader).
##
## THE HANDS ARE NOT DECORATION: they are where the marks live. A mark won in a
## run is a ring, a tattoo, a scar or a boon, and it goes on a finger and stays
## there. Each of the four kinds knows where it belongs:
##   RING    a band around a finger, each with its own metal and its own setting (RINGS)
##   TATTOO  ink on the back of the hand
##   SCAR    a pale line across the knuckles
##   BOON    a small warm glow above the hand — the one that is not a mark on
##           the skin, so it is not drawn as one
extends RefCounted

## Loaded by path, not by `class_name` — see autoload/Content.gd's header.
const UIKit := preload("res://scenes/UIKit.gd")

# ── the room ────────────────────────────────────────────────────────────

## What scenes/RoomTraces.gd draws a thing in when a pack adds one with no
## picture of its own.
const BRASS := Color(0.40, 0.31, 0.15)
const COAT := Color(0.082, 0.078, 0.096)
const CHINA := Color(0.52, 0.50, 0.46)
const CHINA_SHADE := Color(0.33, 0.32, 0.29)
const TEA := Color(0.32, 0.19, 0.10)
const LAMPLIGHT := Color(1.0, 0.82, 0.52)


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
## `pan` slides the picture sideways, in widths of the frame, as far as it goes:
## a screen with its words down the middle moves the door out from under them.
static func background(view: String = VIEW_TABLE, pan: float = 0.0) -> Control:
	var c: Control = (load("res://scenes/Room.gd") as GDScript).new()
	c.name = "Room"
	c.view = view
	c.pan = pan
	return c


## A knock: `amount` is 1 at the instant a fist lands and 0 at rest; the caller
## tweens it down. A view with no door ignores it.
static func set_knock(room: Control, amount: float) -> void:
	if room == null or not is_instance_valid(room):
		return
	room.set_meta("knock", amount)
	room.queue_redraw()


# ── where things are ────────────────────────────────────────────────────

const LAYOUT_PATH := "res://assets/art/room/layout.json"
static var _layout: Dictionary = {}


## Where everything in the room ended up, written by the camera that rendered it
## (art/ink/room.py) — so the hand goes to the door that is on the screen,
## and moving the door in the picture moves it here. All in the 16:9 frame,
## 0..1 across and down; see frame().
static func layout() -> Dictionary:
	if _layout.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))
		_layout = parsed if parsed is Dictionary else {}
	return _layout


## How much bigger the picture is than the frame the game is designed for.
## OVER_W and OVER_H in art/ink/room.py.
const OVER := Vector2(1.35, 1.3334)


## The 16:9 frame on a screen of size `s`: as big as fits, in the middle, on the
## bottom edge — where the hand and the cards are. A wider screen shows more of
## the room at its sides and a taller one more of the wall above, until the
## picture runs out, and only then does it grow.
static func frame(s: Vector2) -> Rect2:
	var h := minf(s.y, s.x * 9.0 / 16.0)
	var f := Vector2(h * 16.0 / 9.0, h)
	f *= maxf(1.0, maxf(s.x / (f.x * OVER.x), s.y / (f.y * OVER.y)))
	return Rect2(Vector2((s.x - f.x) * 0.5, s.y - f.y), f)


## A point of the frame, on a screen of size `s`.
static func at(p: Array, s: Vector2) -> Vector2:
	var f := frame(s)
	return f.position + Vector2(float(p[0]), float(p[1])) * f.size


static func rect(id: String, s: Vector2) -> Rect2:
	var r: Array = layout().get(id, [0, 0, 0, 0])
	var f := frame(s)
	return Rect2(f.position + Vector2(float(r[0]), float(r[1])) * f.size, Vector2(float(r[2]), float(r[3])) * f.size)


## Where a hand can go on the door: from under the header's buttons to the far
## edge of the table, which hides the rest of it.
static func door_rect(s: Vector2) -> Rect2:
	var leaf := rect("door", s)
	var f := frame(s)
	var top := maxf(leaf.position.y, f.position.y + f.size.y * 0.175)
	return Rect2(leaf.position.x, top, leaf.size.x, f.position.y + f.size.y * float(layout().get("table_far", 0.4)) - top)


static func minitel_rect(s: Vector2) -> Rect2:
	return rect("minitel", s)


## The cup and its saucer.
static func cup_rect(s: Vector2) -> Rect2:
	return sprite_rect("cup_4", layout().get("cup_base", [0.5, 0.5]), s)


## Where the picture of `id` goes when the thing stands at `spot`: rendered in
## place, so it carries its own size and shadow.
static func sprite_rect(id: String, spot: Array, s: Vector2) -> Rect2:
	var r: Array = layout().get("sprites", {}).get(id, [])
	if r.size() < 4:
		return Rect2()
	return Rect2(at([float(spot[0]) + float(r[0]), float(spot[1]) + float(r[1])], s), Vector2(float(r[2]), float(r[3])) * frame(s).size)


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
	# How far a hand reaches toward the cards: the end of its thumb. Everything below
	# is spaced in these, so a hand is never asked to stand somewhere it does not fit.
	var thumb := s.y * THUMB_REACH

	var centre := s.x * 0.5
	var half := s.x * 0.37
	if span.is_valid():
		var measured: Vector2 = span.call()
		if measured.y > measured.x:
			centre = (measured.x + measured.y) * 0.5
			# BESIDE what is held: the thumb closes on the edge of the outer card, and
			# comes no further in than the edge, or it is over the first word of its name.
			half = (measured.y - measured.x) * 0.5 + thumb - s.y * 0.055
	# A floor on how close the two hands may come. A single card is barely wider
	# than one hand, so following its edges puts the palms together over the only
	# card in play. An OPEN hand needs more room than a closed one — its fingers
	# curl inward across the palm — so the floor rises as the reach drops.
	half = maxf(half, thumb * (1.15 + (1.0 - reach) * 0.62))
	# And never off the screen, however wide the fan gets.
	var edge := s.y * 0.30
	return [Vector2(clampf(centre - half, edge, s.x * 0.5), s.y),
		Vector2(clampf(centre + half, s.x * 0.5, s.x - edge), s.y)]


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
	var r := reach * float(pose.get("reach", 1.0))
	var spread := float(pose.get("spread", 1.0))
	var xf := pose_transform(base, h, flip, pose)
	var skin: Control = c.get_node_or_null("Left" if flip > 0.0 else "Right")
	if skin != null:
		_shape_hand(skin, xf, h, flip, r, spread)
	var parts := hand_parts(Vector2.ZERO, h, flip, r, spread)
	c.draw_set_transform_matrix(xf)
	_draw_marks(c, marks, parts["palm"], parts["fingers"], h, flip, parts["thumb"], xf)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func pose_transform(base: Vector2, h: float, flip: float, pose: Dictionary) -> Transform2D:
	return Transform2D(deg_to_rad(float(pose.get("turn", 0.0))) * flip,
		base + Vector2(0, -float(pose.get("lift", 0.0)) * h))


## Hands `skin` — a quad with hand.gdshader on it — the bones of one hand: the
## forearm and the back first, then three joints for each finger and for the thumb.
static func _shape_hand(skin: Control, xf: Transform2D, h: float, flip: float, reach: float, spread: float) -> void:
	var quad := Rect2(xf.origin + Vector2(-0.80 * h, -1.25 * h), Vector2(1.60 * h, 1.75 * h))
	skin.position = quad.position
	skin.size = quad.size
	var parts := hand_parts(Vector2.ZERO, h, flip, reach, spread)
	var palm: Vector2 = parts["palm"]
	var put := func(p: Vector2) -> Vector2: return xf * p - quad.position
	var bones: Array[Vector4] = []
	var bodies: Array[Vector2] = []
	var nails: Array[Vector4] = []
	var nail_r := PackedFloat32Array()
	var add := func(a: Vector2, b: Vector2, r0: float, r1: float) -> void:
		var p: Vector2 = put.call(a)
		var q: Vector2 = put.call(b)
		bones.append(Vector4(p.x, p.y, q.x, q.y))
		bodies.append(Vector2(r0, r1) * h)
	var wrist := palm + Vector2(-0.015 * flip, 0.27) * h
	var elbow := palm + Vector2(-0.16 * flip, 1.10) * h
	add.call(wrist - Vector2(0, 0.06) * h, elbow, 0.128, 0.185)
	for f: Array in parts["fingers"]:
		add.call(wrist.lerp(f[0], 0.10), f[0], 0.112, float(f[2]) / h * 1.36)
	var t: Array = parts["thumb"]
	add.call(wrist, (t[0] as Vector2).lerp(t[1], 0.12), 0.115, float(t[2]) / h * 1.34)
	for f: Array in parts["fingers"] + [t]:
		var root: Vector2 = f[0]
		var knuckle: Vector2 = f[1]
		var tip: Vector2 = f[3]
		var w: float = float(f[2]) / h
		var last := _last_joint(f)
		var along := (tip - last).normalized()
		add.call(root, knuckle, w * 1.16, w * 1.02)
		add.call(knuckle, last, w * 1.02, w * 0.92)
		add.call(last, tip - along * w * h * 0.55, w * 0.92, w * 0.74)
		var way: Vector2 = xf.basis_xform(along)
		var at: Vector2 = put.call(tip - along * w * h * 0.55)
		nails.append(Vector4(at.x, at.y, way.x, way.y))
		nail_r.append(w * h * 0.62)
	var cuff: Vector2 = put.call(wrist.lerp(elbow, 0.12))
	var arm := xf.basis_xform(elbow - wrist).normalized()
	var mid: Vector2 = put.call(palm)
	var up: Vector2 = xf.basis_xform(Vector2(0, -1))
	var mat := skin.material as ShaderMaterial
	mat.set_shader_parameter("bone", bones)
	mat.set_shader_parameter("body", bodies)
	mat.set_shader_parameter("nail", nails)
	mat.set_shader_parameter("nail_r", nail_r)
	mat.set_shader_parameter("axis", Vector4(mid.x, mid.y, up.x, up.y))
	mat.set_shader_parameter("sleeve", Vector4(cuff.x, cuff.y, arm.x, arm.y))
	mat.set_shader_parameter("sleeve_r", 0.205 * h)
	mat.set_shader_parameter("quad", quad.size)
	mat.set_shader_parameter("unit", h)
	# The lamp hangs over the middle of the table: each hand is dark on its outside.
	mat.set_shader_parameter("dark_side", -flip)
	skin.queue_redraw()


## Where a finger ([root, knuckle, width, tip]) bends for the second time. It goes on
## bending past its knuckle: a finger is never two straight sticks.
static func _last_joint(f: Array) -> Vector2:
	var knuckle: Vector2 = f[1]
	var tip: Vector2 = f[3]
	return knuckle.lerp(tip, 0.52) + (knuckle - (f[0] as Vector2)).normalized() * knuckle.distance_to(tip) * 0.05


## The hand's proportions, as fractions of the band height. Four fingers,
## longest in the middle, each two segments with a bend at the knuckle.
## The palm is ABOVE the band's bottom, with the forearm running on below it.
## It sat just below once, with fingers a fifth longer reaching the same place:
## the back of the hand — where every tattoo, scar and bracelet goes — was under
## the bottom edge, and the fingertips were all a player saw of their marks.
const PALM_DROP := -0.27         # how far the palm sits below the band's bottom
## Index first, and the index is on the side of the cards with the thumb: these are the
## backs of a player's own hands. They were the other way round once, thumbs outward,
## which is a pair of hands crossed at the wrist.
const KNUCKLES := [Vector2(0.172, -0.175), Vector2(0.060, -0.215), Vector2(-0.055, -0.200), Vector2(-0.158, -0.145)]
const FINGER_LENGTHS := [0.50, 0.58, 0.54, 0.42]
const FINGER_WIDTHS := [0.0530, 0.0545, 0.0520, 0.0455]
const FINGER_ANGLES := [9.0, 2.0, -6.0, -17.0]    # degrees toward the cards, before they curl
const THUMB := [Vector2(0.17, 0.075), Vector2(0.325, -0.045), Vector2(0.455, -0.205)]
const THUMB_WIDTH := 0.056
const THUMB_REACH := 0.50        # from the middle of the hand to the end of the thumb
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
	var fingers: Array = []
	for i in FINGER_LENGTHS.size():
		var k: Vector2 = KNUCKLES[i]
		var root := palm + Vector2(k.x * flip * lerpf(1.0, spread, 0.35), k.y) * h
		# The less a hand reaches, the more it curls. Simply shortening the fingers
		# gives a hand with stubs on it; shortening AND bending them gives an open
		# hand, which is what a hand that has just let go of something looks like. Half
		# of the reach is length: all of it was, and an open hand was a claw.
		var length: float = float(FINGER_LENGTHS[i]) * h * lerpf(1.0, r, 0.55)
		var lean := deg_to_rad(float(FINGER_ANGLES[i]) * spread)
		var bend := lean + deg_to_rad(15.0 + (1.0 - r) * 26.0)
		var knuckle := root + Vector2(sin(lean) * flip, -cos(lean)) * (length * 0.46)
		fingers.append([root, knuckle, knuckle + Vector2(sin(bend) * flip, -cos(bend)) * (length * 0.54),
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
	# Low on the side of the cards, its tip against the edge of the outer one.
	var t: Array = []
	for p: Vector2 in THUMB:
		t.append(palm + Vector2(p.x * flip, p.y) * h)
	var open := (spread - 1.0) * 0.5
	t[2] = (t[1] as Vector2) + ((t[2] as Vector2) - (t[1] as Vector2)).rotated(open * flip) * lerpf(1.0, clampf(reach, 0.35, MAX_REACH), 0.35)
	return {"palm": palm, "fingers": fingers, "thumb": [t[0], t[1], THUMB_WIDTH * h, t[2]]}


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
		# On the back of the hand everything shares one row, whatever it is: a scar
		# and a tattoo each had the first place, and lay on top of each other.
		var shared := where if where == "back" else where + kind
		var slot: int = used.get(shared, 0)
		used[shared] = slot + 1
		var place := {"kind": kind, "place": where, "tint": _mark_color(m), "el": str(m.get("el", "")), "n": str(m.get("n", "")), "turn": 0.0}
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
			# Ink goes past the knuckle, where no ring is worn: the bird was behind one.
			var bare: Array = [thumb[1], thumb[3]] if kind != "RING" and thumb.size() > 3 else thumb
			place["at"] = _ring_point(thumb, tier) if kind == "RING" else _along(bare, 0.30 + 0.16 * slot if bare != thumb else 0.45)
			place["turn"] = _angle_of(bare)
		else:
			match where:
				"nails":
					var tips: Array = []
					for f in fingers:
						tips.append(f[3] if f.size() > 3 else f[1])
					place["tips"] = tips
					place["at"] = tips[0] if not tips.is_empty() else palm
				"back":
					# Two to a row on the side the lamp is on, clear of the knuckles
					# above and the wrist below: ink on the dark side is not seen.
					place["at"] = palm + Vector2((0.025 + float(slot % 2) * 0.120) * flip,
						-0.095 + float(slot / 2) * 0.115 + float(slot % 2) * 0.030) * h
				"wrist":
					# The very bottom of the screen, where the hand becomes an arm.
					# A bracelet is a band across it; ink sits above that.
					place["at"] = palm + Vector2((0.0 if kind == "RING" else 0.05 * flip + float(slot % 2) * -0.12 * flip) * h,
						((0.185 - float(slot) * 0.036) if kind == "RING" else 0.115 + float(slot / 2) * 0.085) * h)
				"knuckles":
					place["at"] = palm + Vector2(0, -0.200 * h - float(slot) * 0.055 * h)
				"above":
					# OUTSIDE the fingers, on the side away from the fan — over them
					# it read as a bead stuck to a knuckle, and over the cards it
					# would cover the text.
					place["at"] = palm + Vector2(-0.40 * h * flip, -0.46 * h - float(slot) * 0.15 * h)
		places.append(place)
	return places


## The size a mark's own drawing is shown at, in band heights, by where it is.
## An artist draws on a 256px square (docs/ART_GUIDE.md); this is how big that
## square is on the hand.
const MARK_ART_SIZE := {"finger": 0.11, "thumb": 0.12, "back": 0.16, "wrist": 0.20, "knuckles": 0.22,
	"nails": 0.06, "above": 0.16}


static func _draw_marks(c: Control, marks: Array, palm: Vector2, fingers: Array, h: float, flip: float,
		thumb: Array = [], xf: Transform2D = Transform2D.IDENTITY) -> void:
	var places := mark_places(marks, palm, fingers, h, flip, thumb)
	# TWO PICTURES ON THE BACK OF A HAND ARE READ, and five lying over each other are a
	# stain: past two they are drawn smaller, down to what still reads.
	var crowd := {}
	for where in ["back", "wrist"]:
		var many := places.filter(func(p): return str(p["place"]) == where and str(p["kind"]) != "RING").size()
		crowd[where] = clampf((2.3 if where == "back" else 1.4) / maxf(1.0, many), 0.66, 1.0)
	for place in places:
		var at: Vector2 = place["at"]
		var tint: Color = place["tint"]
		var where := str(place["place"])
		# A mark somebody has drawn is shown as drawn, turned to lie along the
		# finger it is on. Until then, the procedural stand-in for its kind.
		var art: Texture2D = Art.mark_texture(str(place["n"])) if str(place["n"]) != "" else null
		if art != null:
			var key := "finger" if FINGERS.has(where) else where
			var side := float(MARK_ART_SIZE.get(key, 0.14)) * h * float(crowd.get(where, 1.0))
			for point in place.get("tips", [at]):
				c.draw_set_transform_matrix(xf * Transform2D(float(place["turn"]), point))
				c.draw_texture_rect(art, Rect2(Vector2(-side, -side) * 0.5, Vector2(side, side)), false)
			c.draw_set_transform_matrix(xf)
			continue
		match str(place["kind"]):
			"RING":
				if where == "wrist":
					_draw_bracelet(c, at, ring_look(place), h)
				else:
					_draw_ring(c, place["finger"], at, ring_look(place), h)
			"TATTOO":
				if where == "nails":
					for f: Array in fingers:
						_draw_nail(c, f, tint)
				else:
					_draw_tattoo(c, at, str(place["el"]), h * (0.62 if place.has("finger") else 1.0))
			"SCAR":
				_draw_scar(c, at, h, flip)
			"BOON":
				_draw_boon(c, at, 0.055 * h, tint)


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


## A bracelet: a band across the wrist.
static func _draw_bracelet(c: Control, at: Vector2, look: Dictionary, h: float) -> void:
	_draw_band(c, at, Vector2(0.158 * h, 0.0), Vector2(0, 0.040 * h), look, 0.034 * h)


## EVERY RING IS A DIFFERENT RING. Six of them were one gold band, and a player with three
## could not have said which was which. What it is made of, what is set in it, and how
## heavy it is, for the ones the game hands out; a pack's takes one of these by its name.
const RINGS := {
	"A Silver Ring": {"metal": Color("cdd6e0"), "set": "moon", "with": Color("f4f7ff"), "heavy": 0.85},
	"A Borrowed Ring": {"metal": Color("c8703c"), "set": "stone", "with": Color("2f7fb4"), "heavy": 0.80},
	"A Thumb Ring": {"metal": Color("a9773c"), "set": "notches", "with": Color("ffd48a"), "heavy": 1.45},
	"The Widow's Wedding Band": {"metal": Color("f2c274"), "set": "enamel", "with": Color("2a1530"), "heavy": 1.20},
	"A Dead Man's Signet": {"metal": Color("e0a23a"), "set": "seal", "with": Color("c23a2b"), "heavy": 1.00},
	"The Sergeant's Thumb Ring": {"metal": Color("7f90a6"), "set": "chevron", "with": Color("c23a2b"), "heavy": 1.35},
	"A Debt Collector's Band": {"metal": Color("d99a3a"), "set": "coins", "with": Color("ffd48a"), "heavy": 1.00},
}


static func ring_look(m: Dictionary) -> Dictionary:
	var n := str(m.get("n", ""))
	if RINGS.has(n):
		return RINGS[n]
	var look: Dictionary = RINGS.values()[absi(n.hash()) % RINGS.size()].duplicate()
	if str(m.get("el", "")) != "":
		look["with"] = _mark_color(m)
	return look


## A mark by itself, to be looked at off the hand: its picture, or the ring whole.
static func token(m: Dictionary, side: float) -> Control:
	var c := Control.new()
	c.name = "Token"
	c.custom_minimum_size = Vector2(side, side)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art: Texture2D = Art.mark_texture(str(m.get("n", "")))
	c.draw.connect(func():
		var box := Rect2((c.size - Vector2(side, side)) * 0.5, Vector2(side, side))
		var mid := box.get_center()
		if art != null:
			# Ink is black, and was drawn for a hand: here it has skin under it.
			c.draw_circle(mid, side * 0.5, CUT, true, -1.0, true)
			c.draw_circle(mid, side * 0.47, UNDER_INK, true, -1.0, true)
			c.draw_texture_rect(art, box.grow(-side * 0.13), false)
		elif str(m.get("kind", "")) == "RING":
			_draw_band(c, mid + Vector2(0, side * -0.11), Vector2(side * 0.34, 0), Vector2(0, side * -0.34), ring_look(m), side * 0.115, true)
		elif str(m.get("on", "")) == "nails":
			for step in [[side * 0.30, CUT], [side * 0.26, UNDER_INK]]:
				c.draw_circle(mid - Vector2(0, side * 0.12), step[0], step[1], true, -1.0, true)
				c.draw_rect(Rect2(mid.x - step[0], mid.y - side * 0.12, step[0] * 2.0, side * 0.56), step[1])
			_draw_nail(c, [mid + Vector2(0, side * 0.6), mid + Vector2(0, side * 0.5), side * 0.36, mid - Vector2(0, side * 0.36)], _mark_color(m))
		else:
			_draw_boon(c, mid, side * 0.2, _mark_color(m)))
	return c


## Where a ring sits on `finger` ([root, knuckle, width]) — `tier` 0 just below
## the knuckle, each one after that a little further down the finger.
static func _ring_point(finger: Array, tier: int) -> Vector2:
	if finger.size() < 2:
		return Vector2.ZERO
	var root: Vector2 = finger[0]
	var knuckle: Vector2 = finger[1]
	return root.lerp(knuckle, maxf(0.14, 0.64 - 0.26 * float(tier)))


## A band around a finger, below the knuckle so it reads as worn rather than
## balanced on the end. `finger` is [root, knuckle, width].
static func _draw_ring(c: Control, finger: Array, at: Vector2, look: Dictionary, h: float) -> void:
	if finger.size() < 3:
		return
	var along := ((finger[1] as Vector2) - (finger[0] as Vector2)).normalized()
	var across: Vector2 = Vector2(-along.y, along.x) * (float(finger[2]) * 1.20)
	_draw_band(c, at, across, -along * float(finger[2]) * 0.36, look, 0.030 * h)


## The colours the hands are cut in (art/ink/ink.py), for what is worn on them.
const CUT := Color("120b14")
const RED_INK := Color("c23a2b")
const UNDER_INK := Color("f0c993")


## A band of metal round something round: the near half of a circle seen from a
## little above. Flat, with an ink edge, the outer third in shadow and one cut of light.
## Then what is set in it. `whole` draws the far half too, for a ring off its finger.
static func _draw_band(c: Control, at: Vector2, across: Vector2, bow: Vector2, look: Dictionary, thick: float, whole := false) -> void:
	var tint: Color = look["metal"]
	var with: Color = look["with"]
	var kind := str(look["set"])
	var unit := thick
	thick *= float(look["heavy"])
	var on := func(t: float, side := 1.0) -> Vector2:
		var a := PI * t
		return at - across * cos(a) + bow * sin(a) * side - bow * 0.5
	var part := func(from: float, to: float, side := 1.0) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in 17:
			pts.append(on.call(lerpf(from, to, i / 16.0), side))
		return pts
	var ink := maxf(1.2, unit * 0.30)
	if whole:
		c.draw_polyline(part.call(-0.02, 1.02, -1.0), CUT, thick + ink * 2.0, true)
	c.draw_polyline(part.call(0.0, 1.0), CUT, thick + ink * 2.0, true)
	if whole:
		c.draw_polyline(part.call(-0.02, 1.02, -1.0), tint.darkened(0.30), thick, true)
	else:
		for end: float in [0.0, 1.0]:
			c.draw_circle(on.call(end), (thick + ink * 2.0) * 0.5, CUT, true, -1.0, true)
	c.draw_polyline(part.call(0.0 if whole else 0.02, 1.0 if whole else 0.98), tint, thick, true)
	var outside := across.x * at.direction_to(at + across).x > 0.0 and not whole
	c.draw_polyline(part.call(0.02, 0.30) if outside else part.call(0.70, 0.98), tint.darkened(0.45), thick, true)
	c.draw_polyline(part.call(0.42, 0.66), tint.lightened(0.55), thick * 0.30, true)

	# The setting stands on the middle of the band, toward the fingertip.
	var up := (bow if whole else -bow).normalized() if bow.length() > 0.01 else Vector2.UP
	var side_ := across.normalized()
	var seat: Vector2 = on.call(0.5)
	var put := func(points: Array, by: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for p: Vector2 in points:
			pts.append(seat + (side_ * p.x + up * p.y) * by)
		return pts
	match kind:
		"stone":
			var r := unit * 1.10
			for step in [[r + ink, CUT], [r, tint.lightened(0.25)], [r * 0.76, CUT], [r * 0.66, with]]:
				c.draw_circle(seat + up * unit * 0.45, step[0], step[1], true, -1.0, true)
			c.draw_circle(seat + up * unit * 0.70 - side_ * r * 0.22, r * 0.2, with.lightened(0.7), true, -1.0, true)
		"moon":
			var moon: Array = []
			for i in 13:
				moon.append(Vector2.from_angle(lerpf(PI * 0.98, PI * 2.02, i / 12.0)) * 1.35 + Vector2(0, 0.95))
			for i in 13:
				moon.append(Vector2.from_angle(lerpf(PI * 2.02, PI * 0.98, i / 12.0)) * Vector2(1.05, 0.62) + Vector2(0, 1.05))
			var pts: PackedVector2Array = put.call(moon, unit * 0.95)
			var edge := pts.duplicate()
			edge.append(pts[0])
			c.draw_polyline(edge, CUT, ink * 2.2, true)
			c.draw_colored_polygon(pts, with)
		"notches":
			for t: float in [0.18, 0.34, 0.5, 0.66, 0.82]:
				var p: Vector2 = on.call(t)
				c.draw_line(p - up * thick * 0.42, p + up * thick * 0.42, CUT, maxf(1.0, unit * 0.24), true)
		"enamel":
			c.draw_polyline(part.call(0.0, 1.0), with, thick * 0.46, true)
			c.draw_polyline(part.call(0.44, 0.58), with.lightened(0.35), thick * 0.16, true)
		"seal":
			var face := [Vector2(-1.15, -0.55), Vector2(-0.75, 1.35), Vector2(0.75, 1.35), Vector2(1.15, -0.55)]
			var pts: PackedVector2Array = put.call(face, unit * 1.10)
			var edge := pts.duplicate()
			edge.append(pts[0])
			c.draw_polyline(edge, CUT, ink * 2.4, true)
			c.draw_colored_polygon(pts, tint)
			var m := seat + up * unit * 0.42
			c.draw_circle(m, unit * 0.72, CUT, true, -1.0, true)
			c.draw_circle(m, unit * 0.58, with, true, -1.0, true)
		"chevron":
			for lift: float in [-0.15, 0.55]:
				c.draw_polyline(put.call([Vector2(-1.1, lift - 0.55), Vector2(0, lift + 0.25), Vector2(1.1, lift - 0.55)], unit), CUT, maxf(1.4, unit * 0.62), true)
				c.draw_polyline(put.call([Vector2(-1.0, lift - 0.50), Vector2(0, lift + 0.25), Vector2(1.0, lift - 0.50)], unit), with, maxf(1.0, unit * 0.34), true)
		"coins":
			for t: float in [0.24, 0.5, 0.76]:
				var p: Vector2 = on.call(t) - up * thick * (1.05 if not whole else -0.8)
				c.draw_circle(p, unit * 0.62 + ink * 0.8, CUT, true, -1.0, true)
				c.draw_circle(p, unit * 0.62, with, true, -1.0, true)
				c.draw_circle(p, unit * 0.22, tint.darkened(0.35), true, -1.0, true)


## What is rubbed under a nail, or painted on it: the nail itself, in the mark's colour.
static func _draw_nail(c: Control, f: Array, tint: Color) -> void:
	if f.size() < 4:
		return
	var along := ((f[3] as Vector2) - _last_joint(f)).normalized()
	var across := Vector2(-along.y, along.x)
	var w := float(f[2])
	var mid: Vector2 = (f[3] as Vector2) - along * w * 0.55
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(mid + across * cos(a) * w * 0.40 + along * sin(a) * w * 0.66)
	c.draw_colored_polygon(pts, tint.darkened(0.25))
	pts.append(pts[0])
	c.draw_polyline(pts, CUT, maxf(1.0, w * 0.14), true)


## Ink under the skin: the element's own sign, or a star of twelve points round a red
## dot for a mark with no element.
static func _draw_tattoo(c: Control, at: Vector2, el: String, h: float) -> void:
	var sign: Texture2D = Icons.texture("element", el, 64, Color.WHITE) if el != "" else null
	if sign != null:
		var d := 0.150 * h
		# Twice, a hair apart: a needle goes over its line, and once is too thin to read.
		for by: float in [-0.004, 0.004]:
			c.draw_texture_rect(sign, Rect2(at - Vector2(d, d) * 0.5 + Vector2(by, by) * h, Vector2(d, d)), false, CUT)
		return
	var pts := PackedVector2Array()
	for i in 24:
		pts.append(at + Vector2.from_angle(TAU * i / 24.0 - PI * 0.5) * h * (0.072 if i % 2 == 0 else 0.040))
	pts.append(pts[0])
	c.draw_polyline(pts, CUT, maxf(1.0, 0.011 * h), true)
	c.draw_circle(at, 0.019 * h, CUT, true, -1.0, true)
	c.draw_circle(at, 0.012 * h, RED_INK, true, -1.0, true)


## A scar: a long healed cut, pale between two lines of ink, and where it was sewn.
static func _draw_scar(c: Control, at: Vector2, h: float, flip: float) -> void:
	var a := at + Vector2(-0.105 * flip, 0.020) * h
	var b := at + Vector2(0.105 * flip, -0.020) * h
	var n := (b - a).normalized().orthogonal()
	for side: float in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		for i in 9:
			var t := i / 8.0
			pts.append(a.lerp(b, t) + n * side * sin(PI * t) * 0.011 * h)
		c.draw_polyline(pts, CUT, maxf(0.8, 0.007 * h), true)
	for t: float in [0.24, 0.5, 0.76]:
		var m := a.lerp(b, t)
		c.draw_line(m - n * 0.026 * h, m + n * 0.026 * h, CUT, maxf(0.8, 0.007 * h), true)


## A boon is not on the skin: a small star held over the hand, and a little of its light.
static func _draw_boon(c: Control, at: Vector2, r: float, tint: Color) -> void:
	for i in range(5, 0, -1):
		c.draw_circle(at, r * 2.0 * float(i) / 5.0, Color(tint, 0.055))
	var star := func(k: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in 8:
			pts.append(at + Vector2.from_angle(TAU * i / 8.0) * r * k * (1.35 if i % 2 == 0 else 0.42))
		return pts
	c.draw_colored_polygon(star.call(1.35), CUT)
	c.draw_colored_polygon(star.call(1.0), tint.lightened(0.25))


## A mark's colour: its element if it has one, gold otherwise. Rings that do
## something to money, energy or cards are all gold — the element is the only
## thing the data gives that is genuinely a colour.
static func _mark_color(m: Dictionary) -> Color:
	var el := str(m.get("el", ""))
	if el != "" and Content.elements.has(el):
		return UIKit.el_color(el)
	return UIKit.GOLD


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
