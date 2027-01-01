## Autoload. Tiny scene router: maps Run.state's "screen" (and the nested
## "res" win/lose popup) to the scene file that should be showing. Called
## explicitly by a UI scene right after it invokes a Run.* method that
## changes state — kept manual (not signal-driven) so a scene never reacts to
## a state change caused by a *different*, already-torn-down scene.
##
## Autoload singletons are reached here via get_node() rather than by their
## global name (`Run.state`). Those globals are registered from project.godot
## during startup, but a script launched with `godot -s` is compiled BEFORE
## that registration — and compiling it pulls in whatever it references, so
## this file used to fail to compile in that context ("Identifier not found:
## Run"), which silently left the Nav autoload as a plain scriptless Node.
## In-game everything worked, so it looked like harmless console noise; it
## actually meant any headless tool touching Nav's members hit a missing
## property. Resolving at call time instead makes this file compile
## standalone and behave identically either way.
extends Node

const SCENES := {
	"sign": "res://scenes/SignSelect.tscn",
	"pick": "res://scenes/PickScreen.tscn",
	"map": "res://scenes/Map.tscn",
	"read": "res://scenes/Reading.tscn",
	"over": "res://scenes/RunOver.tscn",
}

## Where SettingsMenu's BACK should return to. Set by whoever opens settings;
## empty means "the main menu". Lives here rather than being passed into the
## scene because change_scene_to_file() gives no way to hand the incoming
## scene an argument.
var settings_return_scene: String = ""

## Same idea for the rules screen, which is reachable from the main menu and
## (as an overlay) from inside a run.
var help_return_scene: String = ""

## And for the Minitel, which is reachable from the main menu and from the
## machine itself, on the table in the middle of a reading.
var minitel_return_scene: String = ""


## And for the notebook, which is on the main menu and behind MENU during an evening.
var notebook_return_scene: String = ""


func _run() -> Node:
	return get_node_or_null("/root/Run")


## Goes to whichever scene Run.state currently calls for. If we're mid-reading
## and a result (win/lose) just landed, that takes priority over the "read" screen.
func goto_for_state() -> void:
	var run := _run()
	if run == null:
		return
	var st: Dictionary = run.state
	if st.get("screen", "") == "read" and not st.get("res", {}).is_empty():
		_goto("res://scenes/ResultScreen.tscn")
		return
	_goto(SCENES.get(st.get("screen", ""), "res://scenes/MainMenu.tscn"))


func goto_settings(return_scene: String = "") -> void:
	settings_return_scene = return_scene
	_goto("res://scenes/SettingsMenu.tscn")


## Opened during an evening, as the Minitel is: the room's music carries on.
func goto_records(return_scene: String = "") -> void:
	notebook_return_scene = return_scene
	if return_scene == "":
		_goto("res://scenes/Records.tscn")
	else:
		(Engine.get_main_loop() as SceneTree).change_scene_to_file("res://scenes/Records.tscn")


func goto_library() -> void:
	_goto("res://scenes/Library.tscn")


func goto_mods() -> void:
	_goto("res://scenes/ModsScreen.tscn")


## `return_scene` is where BACK goes; empty is the main menu. Dialled from the
## table, the room's music carries on — you have only turned to the machine on
## the sideboard, you have not left the reading.
func goto_minitel(return_scene: String = "") -> void:
	minitel_return_scene = return_scene
	if return_scene == "":
		_goto("res://scenes/MinitelScreen.tscn")
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.change_scene_to_file("res://scenes/MinitelScreen.tscn")


func goto_how_to_play(return_scene: String = "") -> void:
	help_return_scene = return_scene
	_goto("res://scenes/HowToPlay.tscn")


func goto_main_menu() -> void:
	_goto("res://scenes/MainMenu.tscn")


## The studio, for whoever draws and animates for the game. See scenes/Studio.gd.
func goto_studio() -> void:
	_goto("res://scenes/Studio.tscn")


## WHAT PLAYS ON EACH SCREEN. One place, because every screen change goes
## through _goto() below — the alternative is a line in fourteen _ready()s, and
## the fourteenth is the one somebody forgets.
##
## A screen absent from here KEEPS WHAT IS PLAYING rather than dropping to
## silence: the deck overlay, the settings menu and the rules are things you
## open on top of the evening, not places you go.
const MUSIC_FOR := {
	"res://scenes/MainMenu.tscn": "parlour",
	"res://scenes/SignSelect.tscn": "parlour",
	"res://scenes/Records.tscn": "parlour",
	"res://scenes/Library.tscn": "parlour",
	"res://scenes/HowToPlay.tscn": "parlour",
	"res://scenes/Credits.tscn": "parlour",
	"res://scenes/MinitelScreen.tscn": "parlour",
	"res://scenes/ModsScreen.tscn": "parlour",
	"res://scenes/Map.tscn": "the_evening",
	"res://scenes/PickScreen.tscn": "the_evening",
	"res://scenes/Reading.tscn": "the_table",
	"res://scenes/ResultScreen.tscn": "the_table",
	"res://scenes/RunOver.tscn": "after",
	# The table's music, so what is tuned in the studio is judged in the room
	# it will be seen in.
	"res://scenes/Studio.tscn": "the_table",
}

## The room tone, which is the same room all night. One entry, kept as a map
## anyway so a screen that wants a different one (a back room, a street) can
## have it without this becoming a special case.
const AMBIENCE_FOR := {}
const AMBIENCE_DEFAULT := "rain"


func _goto(path: String) -> void:
	_cue(path)
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.change_scene_to_file(path)


## THE MAYOR HAS HIS OWN TRACK, and it is not a screen — it is who is at the
## door. The reading screen asks for `the_table` unless the caller is the last
## half hour of the third night, which is the one encounter the game has been
## counting down to.
func _cue(path: String) -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio == null:
		return
	var want: String = MUSIC_FOR.get(path, "")
	if want == "the_table":
		var run := _run()
		if run != null and bool(run.state.get("f", {}).get("boss", false)):
			want = "the_mayor"
	if want != "":
		audio.music(want)
	audio.ambience(AMBIENCE_FOR.get(path, AMBIENCE_DEFAULT))
