## Whoever has come tonight, sitting across the table and facing you.
##
## Made of pieces (art/blender/folk.py): a body, and at each of three moods a head
## and the same head with its eyes shut. Moving those against each other is what
## makes somebody of them: they breathe, sway, blink, lean toward the card you are
## pointing at, and when a reading reaches them they shut their eyes and open them
## with another face.
##
## A drawing replaces any piece by being there: assets/art/sitter/<slug>/head.png.
## Somebody with no pieces (a mod's sitter, or one drawn as a single portrait) sits
## there as their framed portrait.
##
## Hung on the Room, under the cup and everything laid on the table: the cloth's far
## edge cuts them off, which is what puts them behind it. See Reading.gd.
extends Control

const UIKit := preload("res://scenes/UIKit.gd")
const Table := preload("res://scenes/Table.gd")

## In heights of the 16:9 frame: how tall the picture of them is, and how much of it
## the table hides. The pieces are square and share one frame.
const TALL := 0.545
const HIDDEN := 0.315
## Where the neck is in the pieces, which is what a head turns about.
const NECK := Vector2(0.5, 0.60)

var sitter: Dictionary = {}
var ratio := 0.0
var was := 0.0

## Where the player's attention is, -1 left to 1 right. Reading.gd sets it.
var look := 0.0
var _look := 0.0
var _phase := 0.0
var _blink := 2.5
var _shut := 0.0
var _nod := 0.0
var _body: TextureRect
var _head: TextureRect
var _lids: TextureRect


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
		_body = _piece(body)
		_head = _piece(Art.sitter_piece(sitter, "head", was))
		_lids = _piece(Art.sitter_piece(sitter, "lids", was))
		_lids.visible = false
	# The Room's size, not this one's: this one's is what _place() sets.
	(get_parent() as Control).resized.connect(_place)
	_place()
	if body != null and not is_equal_approx(was, ratio):
		_reached()


func _piece(tex: Texture2D) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(t)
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
	for t: TextureRect in [_body, _head, _lids]:
		if t != null:
			t.position = at
			t.size = Vector2(side, side)
			t.pivot_offset = Vector2(side, side) * (NECK if t != _body else Vector2(0.5, 1.0))
	var framed: Control = get_node_or_null("Framed")
	if framed != null:
		var tall := (edge - f.position.y) * 0.80
		framed.size = Vector2(tall * 0.75, tall)
		framed.position = Vector2(f.get_center().x - tall * 0.375, edge - tall)


## Something got through: they close their eyes on it, and the face that opens them
## again is the one it made.
func _reached() -> void:
	var head := Art.sitter_piece(sitter, "head", ratio)
	var lids := Art.sitter_piece(sitter, "lids", ratio)
	if UIKit.motion_off():
		_head.texture = head
		_lids.texture = lids
		return
	var t := UIKit.bound_tween(self)
	t.tween_interval(UIKit.dur(0.30))
	t.tween_callback(func(): _shut = 9.0)
	t.tween_property(self, "_nod", 1.0 if ratio > was else -0.6, UIKit.dur(0.45)).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func():
		_head.texture = head
		_lids.texture = lids)
	t.tween_interval(UIKit.dur(0.35))
	t.tween_callback(func(): _shut = 0.0)
	t.tween_property(self, "_nod", 0.0, UIKit.dur(0.9)).set_trans(Tween.TRANS_SINE)


func _process(delta: float) -> void:
	if _head == null or UIKit.motion_off():
		return
	var t := Time.get_ticks_msec() / 1000.0 + _phase
	# In faster than out, as people do.
	var breath := 0.5 + 0.5 * sin(t * 1.35 + 0.45 * sin(t * 1.35))
	_body.scale = Vector2(1.0 + 0.006 * breath, 1.0 + 0.012 * breath)
	_look = lerpf(_look, clampf(look, -1.0, 1.0), 1.0 - exp(-delta * 4.0))
	var side := _body.size.x
	for h: TextureRect in [_head, _lids]:
		h.position = _body.position + Vector2(_look * 0.012 + 0.003 * sin(t * 0.47), -0.0075 * breath + 0.022 * _nod) * side
		h.rotation = 0.055 * _look + 0.016 * sin(t * 0.61) + 0.009 * sin(t * 1.07 + 1.0)
	_blink -= delta
	if _blink <= 0.0:
		_shut = maxf(_shut, 0.13)
		# Now and then twice, quickly.
		_blink = 0.30 if randf() < 0.2 else randf_range(2.2, 6.0)
	_shut = maxf(0.0, _shut - delta)
	_lids.visible = _shut > 0.0
	_head.visible = not _lids.visible
