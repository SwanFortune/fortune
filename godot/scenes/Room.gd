## The parlour behind every screen, in the light it is in.
##
## The pictures are rendered once per light (art/blender/room.py), and
## assets/shaders/room.gdshader adds them back together, so the lamp can
## breathe, the rain can run and a knock can let the cold in. This hands the
## shader what it needs: which part of the picture this window shows, where the
## door and the panes are in it, and the state the screen keeps as metas —
##
##   knock  0..1, a fist on the door (Table.set_knock())
##   tea    how much is left in the reader's cup, 1 to 0
##   sip    0..1, the cup on its way to the lips
##   lit    the lamp turned up by LIGHT THE LAMP, 0 to 1
##
## A painting replaces a view by being there: assets/art/room/<view>.png, with
## nothing else to change (docs/ART_GUIDE.md).
extends Control

const Table := preload("res://scenes/Table.gd")
const LIGHTS := ["lamp", "cold", "glow"]

## How bright each light is, by view. The reference screens are read, not
## looked at, so their wall is kept low.
const LEVELS := {
	"table": {"lamp": 1.0, "cold": 1.0, "glow": 1.0},
	"door": {"lamp": 0.62, "cold": 1.6, "glow": 0.0},
	"wall": {"lamp": 0.42, "cold": 0.55, "glow": 0.0},
}

## How wide the light of the candle is, in heights of the frame.
const FLAME := 0.50

var view := "table"
var pan := 0.0
static var _pictures := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/room.gdshader")
	material = mat
	var painted := _picture(view)
	for light: String in LIGHTS:
		var tex := (painted if light == "lamp" else null) if painted != null else _picture("%s_%s" % [view, light])
		mat.set_shader_parameter(light, tex)
		mat.set_shader_parameter(light + "_on", float(LEVELS.get(view, LEVELS["table"])[light]))
	resized.connect(_place)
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
	for pair in [["door", "door" if view == Table.VIEW_TABLE else "door_leaf"], ["window_", "window"], ["tube", "minitel_screen"]]:
		if view == Table.VIEW_TABLE or (view == Table.VIEW_DOOR and pair[0] == "door"):
			var r: Array = lay.get(pair[1], [0, 0, 0, 0])
			_param(pair[0], Vector4((r[0] - 0.5) / Table.OVER.x + 0.5, 1.0 - (1.0 - r[1]) / Table.OVER.y,
				r[2] / Table.OVER.x, r[3] / Table.OVER.y))
	_place_cup()
	_place_flame()
	queue_redraw()


func _place_flame() -> void:
	var flame: Control = get_node_or_null("Flame")
	if flame == null:
		return
	var wick := Table.at(Table.layout().get("wick", [0.386, 0.306]), size)
	flame.size = Vector2.ONE * Table.frame(size).size.y * FLAME
	flame.position = wick - flame.size * 0.5


func _param(name_: String, value: Variant) -> void:
	(material as ShaderMaterial).set_shader_parameter(name_, value)


## Moves only while motion is on: with it off the lamp is steady and the rain
## hangs on the glass.
func _process(_delta: float) -> void:
	if Settings.animation_scale() > 0.01:
		var now := fposmod(Time.get_ticks_msec() / 1000.0, 3600.0)
		_param("clock", now)
		var flame: Control = get_node_or_null("Flame")
		if flame != null:
			(flame.material as ShaderMaterial).set_shader_parameter("clock", now)


func _draw() -> void:
	_param("knock", float(get_meta("knock", 0.0)))
	_param("lamp_on", float(LEVELS.get(view, LEVELS["table"])["lamp"]) * (1.0 + 0.45 * float(get_meta("lit", 0.0))))
	# Any texture: what it gives is a quad with UVs for the shader to fill.
	draw_texture_rect(ThemeDB.fallback_icon, Rect2(Vector2.ZERO, size), false)
	_place_cup()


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
