## THE DECK ON THE TABLE, and the back of every card in it.
##
## The cards you draw come from somewhere now: a pile of backs on the table,
## at the `deck` spot in data/base/room.json, as thick as what is left to draw.
## A card drawn flies off the top of it face down and turns over in your hand —
## Feel.deal() is the flight; this is the pile and the back.
##
## THE BACK is a drawing like any other: assets/art/ui/card-back.png, through
## the art manifest (the `card_back` spec). Until one is delivered, a stand-in
## is drawn here in the room's colours — deep wine, a gold edge, a moon — on
## the same terms as the rest of the room (scenes/Table.gd).
extends Control

const Table := preload("res://scenes/Table.gd")
const UIKit := preload("res://scenes/UIKit.gd")

## The art slot for the back of every card, after `ui/`.
const BACK_ART := "card-back"

## Cards the pile shows at most, however many are left: past a dozen a pile is
## just "thick", and drawing forty backs to say so costs more than it says.
const PILE_MAX := 12

## How the pile lies on the table, in degrees. A little crooked, as a pile
## somebody has been drawing from is.
const PILE_TURN := 11.0

## The stand-in's colours.
const WINE := Color("6b2638")
const WINE_EDGE := Color("120b14")
const GOLD := Color("e0a23a")

## The edges of the cards, in the pile's own shadow.
const PAPER := Color("cdb48c")

## How many cards are left to draw.
var count := 0


## The pile, as a layer over the whole screen, drawing `n` cards at the `deck`
## spot. Named, so a test can find it.
static func pile(n: int) -> Control:
	var c: Control = (load("res://scenes/Deck.gd") as GDScript).new()
	c.name = "Deck"
	c.count = n
	return c


## One card back, `size` big, as a Control of its own: what flies from the pile
## to the hand.
static func back(size: Vector2) -> Control:
	var c := Control.new()
	c.name = "CardBack"
	c.size = size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func(): draw_back(c, Rect2(Vector2.ZERO, c.size)))
	return c


## Where the top card of a pile of `n` lies on a screen of `screen` size, as the
## upright rect round it: what a dealt card starts from.
static func top_rect(screen: Vector2, n: int) -> Rect2:
	var q := _corners(screen, _layers(n))
	var r := Rect2(q[0], Vector2.ZERO)
	for p in q:
		r = r.expand(p)
	return r


## The four corners of the card `up` cards above the cloth, on this screen. The
## pile lies in the room's own perspective: the camera measured where a card on
## the table would be (layout.json, `deck_quad`) and how far a centimetre of
## cards rises.
static func _corners(screen: Vector2, up: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var rise := float(Table.layout().get("deck_up", 0.0)) * Table.frame(screen).size.y * 0.24 * up
	var base: Array = Table.layout().get("spots", {}).get("deck", [0.7, 0.5])
	var spot: Array = Content.spots.get("deck", base)
	for p in Table.layout().get("deck_quad", [[0.66, 0.48], [0.71, 0.48], [0.74, 0.53], [0.69, 0.53]]):
		out.append(Table.at([p[0] + spot[0] - base[0], p[1] + spot[1] - base[1]], screen) - Vector2(0, rise))
	return out


## How many backs a pile of `n` draws: one for every two cards, at least one if
## there is any, never more than PILE_MAX.
static func _layers(n: int) -> int:
	if n <= 0:
		return 0
	return clampi((n + 1) / 2, 1, PILE_MAX)


func _ready() -> void:
	# Anchors AND offsets: see RoomTraces._ready().
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var layers := _layers(count)
	if layers == 0:
		return
	# A flat shadow with an edge to it, thrown away from the candle, as everything on the
	# table throws one.
	var ground := _corners(size, 0)
	var shade := PackedVector2Array()
	for p in ground:
		shade.append(p + Vector2(7, 4))
	draw_colored_polygon(shade, Color(UIKit.CUT, 0.45))
	# The side of the pile: paper, with a line of ink between one card and the next.
	var top := _corners(size, layers)
	# In primitives: a pile so low that its side is a line cannot be cut into triangles.
	for k: Array in [[3, 2], [2, 1]]:
		draw_primitive(PackedVector2Array([ground[k[0]], ground[k[1]], top[k[1]], top[k[0]]]), PackedColorArray([PAPER, PAPER, PAPER, PAPER]), PackedVector2Array())
	for i in range(1, layers, 2):
		var q := _corners(size, i)
		draw_polyline(PackedVector2Array([q[3], q[2], q[1]]), Color(UIKit.CUT, 0.7), 1.0, true)
	draw_polyline(PackedVector2Array([top[3], ground[3], ground[2], ground[1], top[1]]), UIKit.CUT, 2.4, true)
	var art: Texture2D = Art.ui_texture(BACK_ART)
	if art != null:
		draw_polygon(top, PackedColorArray([Color.WHITE]), PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), art)
	else:
		draw_colored_polygon(top, WINE)


## A card's back, into `rect`. The delivered drawing when there is one; the
## stand-in otherwise. `edge_only` draws just the edge of a card under the top
## one — its face is covered, and drawing it forty times is waste.
static func draw_back(c: CanvasItem, rect: Rect2, edge_only: bool = false) -> void:
	var art: Texture2D = Art.ui_texture(BACK_ART)
	if art != null:
		c.draw_texture_rect(art, rect, false)
		return
	var r := minf(rect.size.x, rect.size.y) * 0.07
	var outline := Table._soften(PackedVector2Array([rect.position, rect.position + Vector2(rect.size.x, 0),
		rect.end, rect.position + Vector2(0, rect.size.y)]), r)
	c.draw_colored_polygon(outline, WINE_EDGE)
	if edge_only:
		return
	var inset := rect.grow(-maxf(1.0, rect.size.x * 0.03))
	c.draw_colored_polygon(Table._soften(PackedVector2Array([inset.position, inset.position + Vector2(inset.size.x, 0),
		inset.end, inset.position + Vector2(0, inset.size.y)]), r * 0.8), WINE)
	# A gold rule inside the edge.
	var rule := rect.grow(-rect.size.x * 0.09)
	c.draw_rect(rule, Color(GOLD, 0.55), false, maxf(1.0, rect.size.x * 0.018))
	# A moon in a ring of eight points: a crescent, cut from a disc by a disc of
	# the ground colour.
	var mid := rect.get_center()
	var w := rect.size.x
	c.draw_circle(mid, w * 0.17, Color(GOLD, 0.9))
	c.draw_circle(mid + Vector2(w * 0.07, -w * 0.04), w * 0.15, WINE)
	for i in 8:
		var a := float(i) / 8.0 * TAU
		c.draw_circle(mid + Vector2(cos(a), sin(a)) * w * 0.30, maxf(0.8, w * 0.018), Color(GOLD, 0.7))
