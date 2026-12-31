## The parlour behind every screen, in the light it is in.
##
## The pictures are drawn in passes (art/ink/room.py) and room.gdshader, beside them,
## puts them back together over the night and the great glow it cuts itself, so the
## glow can burn, the stars flicker, the Minitel breathe and a knock make the door
## jump. This hands the shader what it needs: which part of the picture this window
## shows, where things are in it, who is sitting there, and the state the screen keeps
## as metas —
##
##   knock  0..1, a fist on the door (Table.set_knock())
##   tea    how much is left in the reader's cup, 1 to 0
##   sip    0..1, the cup on its way to the lips
##   lit    the light turned up by LIGHT THE LAMP, 0 to 1
##
## IT IS PRINTED TWELVE TIMES A SECOND, onto a sheet of its own (`Printing`), and what is put
## on the screen between two printings is the sheet. A woodcut does not glide; and the
## glow is by far the dearest thing in the game to work out, at every pixel there is, so
## a phone does it a fifth as often. While a fist is on the door it is every frame: a
## knock is shorter than a drawing.
##
## Whoever sits there says how far along they are (Sitter.gd: presence(), mended(),
## door(), answered()), and the glow, the door, the draught and the flame go with them.
## When the visit is over the Room seats them once more, to see them out.
##
## A painting replaces a view by being there: assets/art/room/<view>.png, with
## nothing else to change (docs/ART_GUIDE.md).
extends Control

const Table := preload("res://scenes/Table.gd")
const LIGHTS := ["lamp", "cold", "glow"]

## How bright each pass is, by view. The reference screens are read, not looked at, so
## their wall is kept low.
const LEVELS := {
	"table": {"lamp": 1.0, "cold": 1.0, "glow": 1.0},
	"door": {"lamp": 1.0, "cold": 0.85, "glow": 0.0},
	"wall": {"lamp": 1.0, "cold": 1.0, "glow": 0.0},
}

## What the frame is drawn in, and where its corner is in the picture (room.py).
const UNITS := Vector2(1280, 720)

## How wide the light of the candle is, in heights of the frame.
const FLAME := 0.50

## Where a face is in the pieces of a sitter, and how much of the disc behind it a
## sitter of the usual size needs. The glow is theirs: it is centred on them wherever
## Sitter.gd puts them, and smaller with nobody there.
const FACE := 0.40
const HALO_FOR := 0.545

## The cat on the bench, by the great door: where its eyes are, in UNITS (room.py, cat()).
const CAT := Vector4(541, 527, 562, 528)
## And the brass hand on it: its pin, half its width and its length (room.py, great_door()).
const KNOCKER := Vector4(839, 332, 46, 128)
## No sheet is printed finer than this, across. A sharper screen gets it enlarged.
const FINEST := 1920.0

var view := "table"
var pan := 0.0
var _ink: ShaderMaterial
var _sheet: SubViewport
var _paper: ColorRect
var _drawn := -1
var _stale := true
static var _pictures := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/room.gdshader")
	_ink = mat
	_sheet = SubViewport.new()
	_sheet.name = "Printing"
	_sheet.disable_3d = true
	_sheet.gui_disable_input = true
	_sheet.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_paper = ColorRect.new()
	_paper.material = mat
	_sheet.add_child(_paper)
	add_child(_sheet)
	var painted := _picture(view)
	for light: String in LIGHTS:
		var tex := (painted if light == "lamp" else null) if painted != null else _picture("%s_%s" % [view, light])
		mat.set_shader_parameter(light, tex)
		mat.set_shader_parameter(light + "_on", float(LEVELS.get(view, LEVELS["table"])[light]))
	resized.connect(_place)
	child_entered_tree.connect(func(_c: Node): _seat.call_deferred())
	_place()
	if view == Table.VIEW_TABLE and painted == null:
		var cup := TextureRect.new()
		cup.name = "Cup"
		cup.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cup.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cup.use_parent_material = false
		add_child(cup)
		_place_cup()
		# THE CANDLE IS LIT, and drawn rather than painted, so that it moves.
		var flame := ColorRect.new()
		flame.name = "Flame"
		flame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fire := ShaderMaterial.new()
		fire.shader = load("res://assets/shaders/flame.gdshader")
		flame.material = fire
		add_child(flame)
		_place_flame()
	if view == Table.VIEW_TABLE:
		_see_them_out()
	_print()


## Loaded once and kept: every action in a reading rebuilds the screen, and
## these are the biggest pictures in the game.
static func _picture(id: String) -> Texture2D:
	if not _pictures.has(id):
		_pictures[id] = Art.room_texture(id)
	return _pictures[id]


static func forget() -> void:
	_pictures.clear()


## Which part of the picture this window shows, and where things are in it.
func _place() -> void:
	if size.x < 4.0 or size.y < 4.0:
		return
	var f := Table.frame(size)
	var picture := Vector2(f.size.x * Table.OVER.x, f.size.y * Table.OVER.y)
	var corner := Vector2(f.position.x - (picture.x - f.size.x) * 0.5, f.end.y - picture.y)
	corner.x = clampf(corner.x + pan * f.size.x, size.x - picture.x, 0.0)
	_param("uv_from", -corner / picture)
	_param("uv_size", size / picture)
	var lay := Table.layout()
	for pair in [["door", "door"], ["window_", "window"], ["tube", "minitel_screen"]] if view == Table.VIEW_TABLE \
			else [["door", "door_leaf"], ["window_", "door_light"]] if view == Table.VIEW_DOOR else []:
		var r: Array = lay.get(pair[1], [0, 0, 0, 0])
		_param(pair[0], Vector4(r[0] * UNITS.x, r[1] * UNITS.y, r[2] * UNITS.x, r[3] * UNITS.y))
	if view == Table.VIEW_TABLE:
		# All of the door under its window; and what the herbs hang behind: the candle,
		# the door in its arch, the Minitel and its caps.
		var w: Array = lay.get("window", [0, 0, 0, 0])
		var d: Array = lay.get("door", [0, 0, 0, 0])
		var foot: float = float(d[1]) + float(d[3])
		_param("leaf", Vector4(d[0] * UNITS.x, (w[1] + w[3]) * UNITS.y, d[2] * UNITS.x, (foot - w[1] - w[3]) * UNITS.y))
		var m: Array = lay.get("minitel", [0, 0, 0, 0])
		var k: Array = lay.get("wick", [0, 0])
		_param("still", [Vector4(d[0] * UNITS.x - 26, d[1] * UNITS.y - 24, d[2] * UNITS.x + 84, d[3] * UNITS.y + 30),
			Vector4(m[0] * UNITS.x - 20, m[1] * UNITS.y - 60, m[2] * UNITS.x + 40, m[3] * UNITS.y + 60),
			Vector4(k[0] * UNITS.x - 26, k[1] * UNITS.y - 20, 52, 200)])
	elif view == Table.VIEW_DOOR:
		_param("eyes", CAT)
		_param("knocker", KNOCKER)
	_seat()
	_place_cup()
	_place_flame()
	_stale = true
	queue_redraw()


## The great glow, where it is: behind the head of whoever is sitting there, or
## behind the door, for whoever is about to be.
func _seat() -> void:
	var lay := Table.layout()
	if view == Table.VIEW_DOOR:
		var r: Array = lay.get("door_light", [0.6, 0.1, 0.1, 0.1])
		_param("heart", Vector2(r[0] + r[2] * 0.5, r[1] + r[3]) * UNITS)
		_param("wide", 0.62)
		return
	var people: Script = load("res://scenes/Sitter.gd")
	var tall := float(people.get_script_constant_map().get("TALL", HALO_FOR))
	var hidden := float(people.get_script_constant_map().get("HIDDEN", 0.315))
	_param("heart", Vector2(0.5, float(lay.get("table_far", 0.44)) - tall * (1.0 - hidden - FACE)) * UNITS)
	_param("wide", 0.9 * tall / HALO_FOR)
	_go_with_them()
	_stale = true


func _who() -> Control:
	var who: Control = get_node_or_null("Sitter")
	return who if who != null and not who.is_queued_for_deletion() else null


## The glow, the door and the draught, as whoever is there has them now.
func _go_with_them() -> void:
	if view != Table.VIEW_TABLE:
		return
	var who := _who()
	var there := who != null and who.has_method("presence")
	_param("awake", float(who.call("presence")) if there else (1.0 if who != null else 0.0))
	_param("mended", float(who.call("mended")) if there else 0.0)
	var open := float(who.call("door")) if there else 0.0
	_param("open", open)
	var still := Settings.animation_scale() <= 0.01
	var blown := 0.0 if still else 1.0 + 1.6 * open
	_param("draught", blown)
	var ago := minf(float(who.call("answered")) if there else INF, 1000.0)
	_param("answer", ago)
	# A little reaches them, and it is a ripple; a lot, and the whole wall leaps.
	_param("loud", clampf(0.35 + 1.6 * (float(who.get("ratio")) - float(who.get("was"))), 0.35, 1.0) if ago < 2.0 else 0.0)
	var refused := Feel.since("wall_absorb")
	_param("shy", smoothstep(0.0, 0.08, refused) * (1.0 - smoothstep(0.2, 0.7, refused)) if refused < 0.7 else 0.0)
	var flame: Control = get_node_or_null("Flame")
	if flame != null:
		(flame.material as ShaderMaterial).set_shader_parameter("draught", blown)


## The visit is over: they get up, and go out by the door. Once, and only where there
## is somebody to see it move; with motion off the chair is simply empty.
func _see_them_out() -> void:
	var res: Dictionary = Run.state.get("res", {})
	var gone: Dictionary = res.get("sitter", {})
	if gone.is_empty() or Settings.animation_scale() <= 0.01 or Art.sitter_piece(gone, "body") == null:
		return
	if not Feel.first_time("left", "%s@%s.%s" % [gone.get("name", ""), Run.state.get("night", 0), Run.state.get("step", 0)]):
		return
	var f: Dictionary = Run.state.get("f", {})
	var whole := str(res.get("kind", "")) == "win"
	var who: Control = (load("res://scenes/Sitter.gd") as GDScript).new()
	who.sitter = gone
	who.going = "home" if whole else "away"
	who.was = clampf(float(f.get("_prevHp", 0)) / maxf(1.0, float(f.get("max", 1))), 0.0, 1.0)
	who.ratio = 1.0 if whole else who.was
	add_child(who)
	move_child(who, 0)
	if whole:
		_petals.call_deferred()


## Somebody is mended, and the light behind them comes down in petals.
func _petals() -> void:
	var p: CPUParticles2D = Feel.emitter_for("petals", Color.WHITE)
	if p == null:
		return
	# In the room and not on Feel's layer: they fall behind what there is to read.
	var f := Table.frame(size)
	p.one_shot = true
	p.position = f.position + f.size * Vector2(0.52, 0.06)
	p.emission_rect_extents = f.size * Vector2(0.24, 0.05)
	p.finished.connect(p.queue_free)
	add_child(p)
	p.emitting = true


func _place_flame() -> void:
	var flame: Control = get_node_or_null("Flame")
	if flame == null:
		return
	var wick := Table.at(Table.layout().get("wick", [0.386, 0.306]), size)
	flame.size = Vector2.ONE * Table.frame(size).size.y * FLAME
	flame.position = wick - flame.size * 0.5


func _param(name_: String, value: Variant) -> void:
	_ink.set_shader_parameter(name_, value)


## With motion off the glow stands as it was cut and the rain hangs on the glass.
func _process(_delta: float) -> void:
	var fist := float(get_meta("knock", 0.0)) > 0.001
	if Feel.drawing != _drawn and Settings.animation_scale() > 0.01:
		_drawn = Feel.drawing
		var now := fposmod(Feel.held(Feel.world), 3600.0)
		_param("clock", now)
		_go_with_them()
		if view == Table.VIEW_DOOR:
			# A slow blink now and then, and always at a knock.
			_param("wink", 1.0 if fposmod(now, 5.3) < 0.26 or fposmod(now + 1.0, 13.0) < 0.26 or fist else 0.0)
		var flame: Control = get_node_or_null("Flame")
		if flame != null:
			(flame.material as ShaderMaterial).set_shader_parameter("clock", now)
		_stale = true
	if _stale or fist or _sheet.size != _size_of_sheet():
		_print()


## As many pixels as the screen has under it: the canvas is stretched to the window, and
## a sheet the size of the canvas would be blurred on a big one.
func _size_of_sheet() -> Vector2i:
	var k := get_viewport_transform().get_scale().x if is_inside_tree() else 1.0
	k = minf(k, FINEST / maxf(1.0, size.x))
	return Vector2i(maxi(2, ceili(size.x * k)), maxi(2, ceili(size.y * k)))


## One printing, before the next frame is shown.
func _print() -> void:
	if size.x < 4.0 or size.y < 4.0:
		return
	_stale = false
	var px := _size_of_sheet()
	if _sheet.size != px:
		_sheet.size = px
		_paper.size = Vector2(px)
		queue_redraw()
	_sheet.render_target_update_mode = SubViewport.UPDATE_ONCE


func _draw() -> void:
	_param("knock", float(get_meta("knock", 0.0)))
	var lit := float(get_meta("lit", 0.0))
	_param("lamp_on", float(LEVELS.get(view, LEVELS["table"])["lamp"]) * (1.0 + 0.10 * lit))
	var flame: Control = get_node_or_null("Flame")
	if flame != null:
		(flame.material as ShaderMaterial).set_shader_parameter("lit", lit)
	draw_texture_rect(_sheet.get_texture(), Rect2(Vector2.ZERO, size), false)
	_place_cup()
	_stale = true


## The reader's cup, by how much is left, lifted and tipped as it is sipped.
func _place_cup() -> void:
	var cup: TextureRect = get_node_or_null("Cup")
	if cup == null:
		return
	var tea := clampf(float(get_meta("tea", 1.0)), 0.0, 1.0)
	var sip := clampf(float(get_meta("sip", 0.0)), 0.0, 1.0)
	var id := "cup_%d" % ceili(tea * 4.0)
	cup.texture = _picture(id)
	var r := Table.sprite_rect(id, Table.layout().get("cup_base", [0.5, 0.5]), size)
	cup.size = r.size
	cup.pivot_offset = r.size * Vector2(0.5, 0.8)
	cup.position = r.position - Vector2(0, r.size.y * 0.75 * sip)
	cup.rotation = -0.38 * sip
	cup.scale = Vector2.ONE * (1.0 + 0.14 * sip)
