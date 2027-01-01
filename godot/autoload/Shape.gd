## Autoload. Whether the game is on a phone, and how big a canvas that gets.
##
## The game is drawn for 1280x720. On a phone on its side that canvas is shrunk to a
## half and nothing on it can be read or hit, so a low screen gets a smaller canvas:
## the same text on fewer units. The screens ask low() and leave out what does not fit.
## Upright is not a way to play it: the page says to turn the phone (export_presets.cfg).
##
## Decided from the window's size in the units a finger works in (pixels over the
## device's own scale), never from the name of the platform: a phone, a browser window
## pulled flat and a test asking for that size are all the same thing.
extends Node

const WIDE := Vector2i(1280, 720)
const LOW := Vector2i(860, 480)

## Under this many units a window is a phone's.
const LOW_UNDER := 520.0
## Not a window anybody has: what a headless root is before a test sizes it.
const NOT_A_WINDOW := 200.0

var _low := false

## Whether the last thing that touched the screen was a finger. A finger cannot hover:
## what a pointer says by resting on a thing, a first tap has to (UIKit.make_interactive()).
var by_touch := false


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		by_touch = true
	elif event is InputEventMouse:
		# The mouse a finger is turned into comes BEFORE the finger itself: the first
		# tap of all played the card it should have read out.
		by_touch = event.device == InputEvent.DEVICE_ID_EMULATION


func _ready() -> void:
	get_tree().root.size_changed.connect(_look)
	_look()


func _look() -> void:
	var was := _low
	fit(Vector2(DisplayServer.window_get_size()) if DisplayServer.get_name() != "headless" else Vector2(get_tree().root.size), DisplayServer.screen_get_scale())
	if was != _low and get_tree().current_scene != null:
		# Built for the other one. What the player was doing is in Run, not in it.
		get_tree().reload_current_scene.call_deferred()


## Takes the canvas for a window of `pixels` on a screen where a unit is `per` of them.
func fit(pixels: Vector2, per: float = 1.0) -> void:
	_low = is_low(pixels / maxf(per, 0.1))
	var root := get_tree().root
	var canvas := LOW if _low else WIDE
	if root.content_scale_size != canvas:
		root.content_scale_size = canvas


static func is_low(units: Vector2) -> bool:
	return minf(units.x, units.y) > NOT_A_WINDOW and units.y < LOW_UNDER and units.x > units.y


func low() -> bool:
	return _low
