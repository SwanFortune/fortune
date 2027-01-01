## Whoever has come tonight, sitting across the table and facing you.
##
## Made of pieces (art/ink/folk.py): a body, and at each of three moods a head
## and the same head with its eyes shut. They are paper on pins, and this is the hand
## that moves them, twelve drawings a second like the rest of the world (Feel.drawing).
## At rest they breathe, sway, blink and lean toward the card you are pointing at.
##
## AND FOUR THINGS HAPPEN TO THEM, each worked out from how long ago it began and never
## from a tween, because the screen they sit on is rebuilt at every action:
##
##   arriving   the door opens, a paper person unfolds in it and walks to the chair
##   reached    a reading landed: they shut their eyes on it, light runs down the crack,
##              and the face that opens them again is the one it made
##   home       mended: they look at you, bow, and go out by the door, lit
##   away       not mended: they get up with their eyes down, look back once, and go
##
## Nothing waits for any of it. A drawing replaces any piece by being there:
## assets/art/sitter/<slug>/head.png. Somebody with no pieces (a mod's sitter, or one
## drawn as a single portrait) sits there as their framed portrait.
##
## Hung on the Room, under the cup and everything laid on the table: the cloth's far
## edge cuts them off, which is what puts them behind it. See Reading.gd.
extends Control

const UIKit := preload("res://scenes/UIKit.gd")
const Table := preload("res://scenes/Table.gd")

## In heights of the 16:9 frame: how tall the picture of them is, and how much of it
## the table hides. The pieces are square and share one frame.
const TALL := 0.58
const HIDDEN := 0.285
## Where the neck is in the pieces, which is what a head turns about.
const NECK := Vector2(0.5, 0.60)

## How far away the door is: how big they are when they stand in it.
const AT_THE_DOOR := 0.74

## The four things, in seconds from when each begins. Eyes shut from SHUT to OPEN after a
## reading lands, and the light on its way down the crack from RUN to OPEN.
const SHUT := 0.10
const RUN := 0.28
const OPEN := 0.95
const REACHED := 1.7
const ARRIVE := 1.15
## [when they get up, how long the walk takes, when they turn edge-on in the door]
const HOME := [1.75, 1.25]
const AWAY := [0.75, 1.75]
const TURN := 0.22

## Where the break runs in each face, 0..1 of the piece: art/ink/alive.py.
const CRACKS := "res://data/base/cracks.json"
static var _cracks: Dictionary = {}

var sitter: Dictionary = {}
var ratio := 0.0
var was := 0.0
## "home" or "away" once the visit is over: Room.gd puts them there for it.
var going := ""

## Where the player's attention is, -1 left to 1 right. Reading.gd sets it.
var look := 0.0
var _look := 0.0
var _phase := 0.0
var _blink := 2.5
var _shut := 0.0
var _drawn := -1
var _held_for := 0.0
## When each thing began, on Feel.clock.
var _came := -INF
var _landed := -INF
var _left := -INF

var _puppet: Control
var _body: TextureRect
var _head: TextureRect
var _lids: TextureRect
var _light: Control
var _line: PackedVector2Array = []


func _ready() -> void:
	name = "Sitter"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_phase = float(hash(str(sitter.get("name", ""))) % 628) / 100.0
	var body := Art.sitter_piece(sitter, "body")
	if body == null:
		var framed := UIKit.sitter_portrait(sitter, ratio, Art.sitter_mood(sitter, ratio), Art.sitter_mood(sitter, was))
		framed.name = "Framed"
		add_child(framed)
	else:
		_puppet = Control.new()
		_puppet.name = "Puppet"
		_puppet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_puppet)
		_body = _piece(body)
		_head = _piece(Art.sitter_piece(sitter, "head", ratio))
		_lids = _piece(Art.sitter_piece(sitter, "lids", ratio))
		_lids.visible = false
		_line = _crack_of(sitter)
		_light = Control.new()
		_light.name = "Light"
		_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_light.draw.connect(_draw_light)
		_puppet.add_child(_light)
		_begin()
	# The Room's size, not this one's: this one's is what _place() sets.
	(get_parent() as Control).resized.connect(_place)
	_place()


## What is happening to them, as this screen opens.
func _begin() -> void:
	if UIKit.motion_off():
		return
	var visit := "%s@%s" % [sitter.get("name", ""), Run.visit()]
	if Feel.first_time("sat", visit) and going == "":
		_came = Feel.clock
	elif going != "":
		_left = Feel.clock
		_blink = INF    # their eyes have something to say on the way out
	# Once: `was` stays said until the next card, and somebody back from the Minitel
	# would see them shut their eyes on the same reading again.
	var news := not is_equal_approx(was, ratio) \
		and Feel.first_time("landed", "%s:%s:%.3f:%.3f" % [visit, Run.state.get("f", {}).get("turn", 0), was, ratio])
	# A reading that landed on the screen before this one is still landing.
	var ago := Feel.since("reading_resolve")
	if ago < REACHED:
		_landed = Feel.clock - ago
	elif news:
		_landed = Feel.clock


## Their break, for the light to run along. Nothing when nobody has traced it: a
## painted head has its own.
static func _crack_of(who: Dictionary) -> PackedVector2Array:
	if _cracks.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(CRACKS)) if FileAccess.file_exists(CRACKS) else null
		_cracks = parsed if parsed is Dictionary else {"": []}
	var out := PackedVector2Array()
	var id := Art.sitter_id(who)
	if not Art.path_of(id + "/head").ends_with(".png"):
		for p: Array in _cracks.get(id.trim_prefix("sitter/"), []):
			out.append(Vector2(p[0], p[1]))
	return out


func _piece(tex: Texture2D) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_puppet.add_child(t)
	return t


## The far edge of the cloth is where they stop.
func _place() -> void:
	var screen := (get_parent() as Control).size
	if screen.x < 4.0 or screen.y < 4.0:
		return
	var f := Table.frame(screen)
	var edge := f.position.y + f.size.y * float(Table.layout().get("table_far", 0.4))
	offset_bottom = edge - screen.y
	var side := f.size.y * TALL
	var at := Vector2(f.get_center().x - side * 0.5, edge - side * (1.0 - HIDDEN))
	if _puppet != null:
		# Everything they do as a whole, they do about where the cloth cuts them.
		_puppet.pivot_offset = Vector2(f.get_center().x, edge)
		for t: Control in [_body, _head, _lids, _light]:
			t.position = at
			t.size = Vector2(side, side)
			t.pivot_offset = Vector2(side, side) * (NECK if t != _body else Vector2(0.5, 1.0))
		_pose()
	var framed: Control = get_node_or_null("Framed")
	if framed != null:
		var tall := (edge - f.position.y) * 0.80
		framed.size = Vector2(tall * 0.75, tall)
		framed.position = Vector2(f.get_center().x - tall * 0.375, edge - tall)


# ── how far along each thing is ──────────────────────────────────────────

func _ago(when: float) -> float:
	return Feel.held(Feel.clock - when) if when > -INF and not UIKit.motion_off() else INF


static func _ramp(t: float, from: float, to: float) -> float:
	return smoothstep(from, to, t)


## Where they stand, 0 in the chair and 1 in the doorway, and how far round they have
## turned there, 0 facing you and 1 edge-on, which is gone.
func _walk() -> Vector2:
	var t := _ago(_came)
	if t < ARRIVE:
		return Vector2(1.0 - _ramp(t, 0.20, 0.88), 1.0 - _ramp(t, 0.05, 0.05 + TURN))
	if going == "":
		return Vector2.ZERO
	var plan: Array = HOME if going == "home" else AWAY
	t = _ago(_left) - float(plan[0])
	return Vector2(_ramp(t, 0.0, plan[1]), _ramp(t, float(plan[1]) + 0.08, float(plan[1]) + 0.08 + TURN)) if t != INF else Vector2.ONE


## Whether they are the one thing on the screen that is moving, still.
func busy() -> bool:
	return _ago(_came) < ARRIVE or _ago(_landed) < REACHED \
			or going != "" and _walk().y < 1.0


# What the Room asks, so that the glow, the door and the draught it lets in go with them.

## 0..1, how much of the glow behind them is burning.
func presence() -> float:
	var t := _ago(_came)
	if t < ARRIVE:
		return _ramp(t, 0.35, ARRIVE)
	if going == "home":
		# It does not go out with them.
		return 1.0 - 0.30 * _walk().x
	if going == "away":
		return 1.0 - _ramp(_ago(_left), 0.1, 1.9) if not UIKit.motion_off() else 0.0
	return 1.0


## 0..1, how much of them is mended, on its way from what it was.
func mended() -> float:
	return clampf(lerpf(was, ratio, _ramp(_ago(_landed), 0.0, OPEN)), 0.0, 1.0)


## 0..1, how far the door stands open.
func door() -> float:
	var t := _ago(_came)
	if t < ARRIVE:
		return _ramp(t, 0.0, 0.18) * (1.0 - _ramp(t, 0.62, 1.0))
	if going == "" or UIKit.motion_off():
		return 0.0
	var plan: Array = HOME if going == "home" else AWAY
	var out: float = _ago(_left) - float(plan[0]) - float(plan[1])
	return _ramp(out, -0.40, -0.10) * (1.0 - _ramp(out, 0.40, 0.75))


## Seconds since a reading reached them, for the ring it sends through the glow.
func answered() -> float:
	return _ago(_landed)


# ── the hand that moves them ─────────────────────────────────────────────

func _process(delta: float) -> void:
	if _head == null or UIKit.motion_off():
		return
	var ago := Feel.since("reading_resolve")
	if ago < _ago(_landed):
		_landed = Feel.clock - ago
	_held_for += delta
	if Feel.drawing == _drawn:
		return
	_drawn = Feel.drawing
	_step(_held_for)
	_held_for = 0.0


## The next drawing of them, `delta` after the last.
func _step(delta: float) -> void:
	_look = lerpf(_look, clampf(look, -1.0, 1.0), 1.0 - exp(-delta * 7.0))
	_blink -= delta
	if _blink <= 0.0:
		_shut = maxf(_shut, 0.13)
		# Now and then twice, quickly.
		_blink = 0.30 if randf() < 0.2 else randf_range(2.2, 6.0)
	_pose()
	_shut = maxf(0.0, _shut - delta)


func _pose() -> void:
	var still := UIKit.motion_off()
	var t := Feel.held(Feel.world) + _phase
	# In faster than out, as people do.
	var breath := 0.0 if still else 0.5 + 0.5 * sin(t * 1.35 + 0.45 * sin(t * 1.35))
	var landed := _ago(_landed)
	var left := _ago(_left)
	var walk := _walk()
	var side := _body.size.x
	var f := Table.frame((get_parent() as Control).size)

	# The whole of them, on its stick: to the door and back, rocking at every step.
	var leaf: Array = Table.layout().get("door", [0.6766, 0.09, 0.08, 0.35])
	var way := (float(leaf[0]) + float(leaf[2]) * 0.5 - 0.5) * f.size.x
	var stride := sin(walk.x * PI * (4.0 if going == "away" else 3.0))
	var off := 1.0 if walk.x > 0.0 and walk.x < 1.0 else 0.0
	var heavy := 0.5 if going == "away" else 1.0
	_puppet.position = Vector2(way * walk.x, -absf(stride) * off * 0.022 * heavy * side)
	_puppet.rotation = 0.055 * stride * off * heavy
	_puppet.scale = Vector2.ONE * lerpf(1.0, AT_THE_DOOR, walk.x)
	_puppet.scale.x *= maxf(0.0, cos(walk.y * PI * 0.5))
	_puppet.visible = walk.y < 0.999
	# Into the chair, with a little weight.
	var came := _ago(_came)
	var sat := _ramp(came, 0.84, 0.92) * (1.0 - _ramp(came, 0.92, ARRIVE)) if came < ARRIVE else 0.0
	_body.scale = Vector2(1.0 + 0.006 * breath + 0.02 * sat, 1.0 + 0.012 * breath - 0.03 * sat)

	# The head, on the pin at the neck: it follows the body a little late, looks where
	# you point, lifts as something reaches them, and bows to say goodbye.
	var nod := 0.0
	if landed < REACHED:
		nod = (1.0 if ratio >= was else -0.6) * _ramp(landed, SHUT, 0.55) * (1.0 - _ramp(landed, OPEN, REACHED))
	# Their denial held, and they turn away from it for a moment.
	var refused := Feel.since("wall_absorb")
	var away := _ramp(refused, 0.0, 0.10) * (1.0 - _ramp(refused, 0.30, 0.75)) if refused < 0.75 else 0.0
	var turned := _look * (1.0 - walk.x) - 0.9 * away
	var bow := 0.0
	if going == "home" and left < INF:
		bow = _ramp(left, 1.18, 1.40) * (1.0 - _ramp(left, 1.50, 1.75))
	elif going == "away" and left < INF:
		# Head down all the way, but once, at the door, back at you.
		bow = 0.7 * _ramp(left, 0.15, 0.6)
		var back := _ramp(walk.x, 0.80, 0.90)
		bow *= 1.0 - back
		turned -= 0.8 * back
	var alive := 0.0 if still else 1.0
	for h: Control in [_head, _lids, _light]:
		h.position = _body.position + Vector2(turned * 0.012 + 0.003 * sin(t * 0.47) * alive,
			-0.0075 * breath - 0.016 * nod + 0.030 * bow + 0.018 * sat) * side
		h.rotation = 0.055 * turned + (0.016 * sin(t * 0.61) + 0.009 * sin(t * 1.07 + 1.0)) * alive - 0.6 * _puppet.rotation + 0.05 * bow
	var shut := _shut > 0.0 or landed >= SHUT and landed < OPEN or bow > 0.5
	_lids.visible = shut and not still
	_head.visible = not _lids.visible
	# Shut on the old face, opened on the new one.
	var mood := was if landed < 0.5 else ratio
	_head.texture = Art.sitter_piece(sitter, "head", mood)
	_lids.texture = Art.sitter_piece(sitter, "lids", mood)
	_light.visible = landed >= RUN and landed < REACHED or ratio >= 0.999 and going == "home" and not still
	if _light.visible:
		_light.queue_redraw()


## Light on its way down the break: a flat of amber, a flat of pale, and a cut star at
## its head. Behind it the crack stays lit a moment and thins.
func _draw_light() -> void:
	if _line.size() < 2:
		return
	var t := _ago(_landed)
	var way := _ramp(t, RUN, OPEN)
	var full := 1.0 - _ramp(t, OPEN, REACHED)
	if going == "home":
		# In somebody whole it does not go out: it beats.
		full = maxf(full, 0.45 + 0.25 * sin(Feel.held(Feel.world) * 4.0))
		way = maxf(way, 0.0 if t < OPEN else 1.0)
	if way <= 0.0 or full <= 0.0:
		return
	var side := _light.size.x
	var long := 0.0
	for i in _line.size() - 1:
		long += _line[i].distance_to(_line[i + 1])
	var left := long * way
	var run := PackedVector2Array([_line[0] * side])
	for i in _line.size() - 1:
		var step := _line[i].distance_to(_line[i + 1])
		run.append(_line[i].lerp(_line[i + 1], minf(1.0, left / maxf(step, 0.0001))) * side)
		left -= step
		if left <= 0.0:
			break
	for pass_: Array in [[0.030, Color(1.0, 0.69, 0.25, 0.28)], [0.017, Color("#dc8636")], [0.008, Color("#fff4d0")]]:
		_light.draw_polyline(run, Color(pass_[1], (pass_[1] as Color).a * minf(1.0, full * 1.6)), side * float(pass_[0]) * (0.45 + 0.55 * full), true)
	if way < 1.0:
		_star(run[run.size() - 1], side * 0.036 * (1.0 + 0.25 * (Feel.drawing % 2)))


func _star(at: Vector2, r: float) -> void:
	for pass_: Array in [[1.35, Color("#120b14")], [1.0, Color("#fff4d0")]]:
		var pts := PackedVector2Array()
		for i in 8:
			pts.append(at + Vector2.from_angle(PI * 0.25 * i + 0.2) * r * float(pass_[0]) * (1.0 if i % 2 == 0 else 0.30))
		_light.draw_colored_polygon(pts, pass_[1])
