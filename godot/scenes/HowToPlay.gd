## The rules, in one place a player can actually reach.
##
## MOST OF THIS IS NOT NEW PROSE. The glossary is `UIKit.KEYS`, which the
## author wrote and the locale already translates; the elements come from
## elements.json; the controls are read live off the InputMap, so a rebind
## shows here immediately. Only the four sections describing the loop are
## written for this screen, and they are a paraphrase of the prototype's own
## rules reference (`handoffRules()` in Parlour v23.dc.html, "The loop" and
## "Resolving one reading") aimed at a player rather than at a porter.
##
## Building it from live data is the point: a screen that explains the game by
## restating it in its own words would be wrong the first time a number
## changed, and nothing would notice. tests/test_scenes.gd checks that the
## element wheel this screen draws matches the one Rules actually uses.
extends Control

## Loaded by path, not by `class_name` — see autoload/Content.gd's header.
const UIKit := preload("res://scenes/UIKit.gd")
const Table := preload("res://scenes/Table.gd")

## How far one press of up/down moves the page. See _unhandled_input.
const SCROLL_STEP := 60

var _return_scene: String = "res://scenes/MainMenu.tscn"
var _scroll: ScrollContainer


func _ready() -> void:
	if Nav.help_return_scene != "":
		_return_scene = Nav.help_return_scene
	var root := UIKit.root_control(Table.VIEW_WALL)
	add_child(root)
	var m := UIKit.margin(32)
	root.add_child(m)
	var outer := UIKit.vbox(12)
	m.add_child(outer)
	UIKit.page_column(outer)

	outer.add_child(UIKit.page_head(I18n.t("HOW TO PLAY"), _back, [UIKit.button(I18n.t("CREDITS"), func():
		get_tree().change_scene_to_file("res://scenes/Credits.tscn"))]))

	_scroll = UIKit.scroll()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(_scroll)
	var v := UIKit.vbox(6)
	# Without this the scroll leaves the column at its own minimum width, which
	# for wrapping labels is about one character. See UIKit.page_column.
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(v)
	build_into(v)

	UIKit.focus_first(v, self)


## Fills `v` with the whole explanation. Shared with the in-run overlay
## (RunHeader), so the rules a player reads mid-reading cannot drift from the
## ones on the menu — they are the same function.
static func build_into(v: VBoxContainer) -> void:
	# FIVE SENTENCES, and the rest folded under its headings, one open at a time. It was
	# eleven hundred words in one roll, which is what nobody reads before playing.
	for line in _in_short():
		v.add_child(UIKit.block(line, 17, UIKit.INK))
	var gap := Control.new()
	gap.custom_minimum_size.y = 14
	v.add_child(gap)
	var bodies: Array[Control] = []
	for section in sections():
		var body := UIKit.vbox(6)
		body.visible = false
		render_sections(body, [["", section[1]]])
		var heading := UIKit.button(str(section[0]), func():
			for other in bodies:
				other.visible = other == body and not body.visible)
		UIKit.quiet(heading, 18)
		v.add_child(heading)
		v.add_child(body)
		bodies.append(body)


static func _in_short() -> Array[String]:
	return [
		I18n.t("Somebody sits down: fill their composure before your readings with them run out."),
		I18n.t("Lay cards from left to right, spending energy, then READ IT."),
		I18n.t("The order counts: most cards look at what was said before them."),
		I18n.t("Their sign and their work each change one rule: read those two first."),
		I18n.t("One who leaves as they came is the end of the run."),
	]


## Renders [heading, [lines]] pairs. Shared with the credits screen, which is
## the same shape of document.
static func render_sections(v: VBoxContainer, list: Array) -> void:
	for section in list:
		var sp := Control.new()
		sp.custom_minimum_size.y = 10
		if str(section[0]) != "":
			v.add_child(sp)
			v.add_child(UIKit.block(str(section[0]), 13, UIKit.GOLD))
		else:
			sp.free()
		for line in section[1]:
			v.add_child(UIKit.block(str(line), 13, UIKit.INK if str(line).begins_with("·") else UIKit.DIM))


## [heading, [lines]] pairs. Assembled from live content wherever the game
## already has the words.
static func sections() -> Array:
	return [
		[I18n.t("THE NIGHT"), [
			I18n.t("Someone knocks. They have a job, a sign, and something they will not say. Their composure starts at nothing, and you have to fill it before your readings with them run out — then they go home whole. One who leaves as they came is the end of the run."),
			I18n.t("Eight knocks a night, three nights. The last one on the third night is the mayor, and he is not like the others."),
			I18n.t("Between knocks you take a road: another sitter, the apothecary, or whatever the evening puts in front of you."),
			I18n.t("Taking the hour off is allowed, and it is not free: whoever you leave outside talks, and everyone after them has a little more to be moved, until the end of the run. The apothecary puts his prices up a little each time you buy."),
			I18n.t("The evening runs on a clock, and the whole of it is on the left of the map: half-hourly from eight until half past eleven, with who has already been, who is at the door now, and the shape of what is still to come. Plan against it — the mayor is always the last half-hour of the third night."),
		]],
		[I18n.t("ONE READING"), [
			I18n.t("You draw a hand. You lay cards left to right, spending energy, and then you READ IT — they are spoken as one sentence, in the order you laid them."),
			I18n.t("THE ORDER IS THE WHOLE GAME. Most cards pay attention to what came before them, and a card laid in the wrong place is worth a fraction of the same card laid in the right one."),
			I18n.t("A card with a ? has never been said. Say it once and you know what it does, in every run after."),
			I18n.t("Energy comes back in full every reading. Your hand does not: whatever is left is discarded and you draw fresh."),
			I18n.t("Nothing is committed until you read it. The composure bar shows what the cards on the table would do before you do it — gold for what reaches them, violet for what their denial eats first — and TAKE IT BACK returns the last card you laid, with its energy. What you cannot undo is the reading."),
			I18n.t("Reading it out shows you the working: every card, the link it made, and what it paid. Any key skips it."),
		]],
		[I18n.t("THE WHEEL"), _wheel_lines()],
		[I18n.t("WHAT THEY WILL NOT SAY"), [
			I18n.t("Every sitter carries their sign's denial — one named thing it does to every reading you give them. Some of them hold off the first points of anything you say, like a wall; some cut a card in half; some refuse to hear the same element twice."),
			I18n.t("It is written under their name before you start. Read it first: it is usually the difference between a good deck and a good night."),
			I18n.t("A card that PIERCES goes straight through a wall. Every other denial still works on it."),
		]],
		[I18n.t("THE WORDS ON A CARD"), _glossary_lines()],
		[I18n.t("THE FOUR ELEMENTS"), _element_lines()],
		[I18n.t("BEFORE A RUN"), _ladder_lines()],
		[I18n.t("CONTROLS"), _control_lines()],
	]


## The difficulty ladder and the seed, read off the live content so a pack that
## retunes a rung retunes what this screen says about it — the same rule as the
## element wheel below.
static func _ladder_lines() -> Array:
	var lines: Array = [
		I18n.t("The sign screen decides two things about the run before it starts."),
		I18n.t("HOW HARD. Each rung is everything below it and one more thing on top, and a rung opens once you have finished enough runs — won or lost, since losing one teaches you as much."),
	]
	for rung in Content.difficulty:
		if int(rung.get("n", 0)) == 0:
			continue
		lines.append("%d · %s — %s" % [
			int(rung.get("n", 0)), I18n.t(str(rung.get("name", ""))), I18n.t(str(rung.get("text", "")))])
	lines.append(I18n.t("WHICH EVENING. Every roll a run makes comes out of the seed in that box, so typing the same one twice deals the same three nights: the same callers, the same signs, the same shuffles. Leave it empty for a new one. It is printed in the run header and on the last screen."))
	return lines


## The element wheel, drawn from the ring the engine actually uses rather than
## from a sentence somebody typed once. Content.ring is the same array
## Rules.link_of() walks.
static func _wheel_lines() -> Array:
	var ring: Array = Content.ring
	if ring.is_empty():
		return [I18n.t("The elements run in a ring.")]
	var names: Array = []
	for el in ring:
		names.append(UIKit.el_tag(str(el)))
	var loop: String = " → ".join(names) + " → " + str(names[0])
	return [
		I18n.t("The elements run in a ring, and each card's place on it is measured against the card before:"),
		"· " + loop,
		I18n.t("Following the ring forward is a TURN. Saying the same element again is SAME. Going backwards is BACK, and jumping across is a BREAK."),
		I18n.t("A card that reads \"+4 more if it follows FIRE\" wants the card before it to have carried that element. That is what you are arranging when you decide the order."),
		I18n.t("A card of the same element as the sitter's sign is always worth 2 more."),
	]


## The glossary the game already had, shown in full instead of only on hover.
## KEYS is authored text and is already in the locale file.
static func _glossary_lines() -> Array:
	var out: Array = []
	for key in UIKit.KEYS:
		out.append("· " + I18n.t(str(UIKit.KEYS[key])))
	return out


static func _element_lines() -> Array:
	var out: Array = []
	for el in Content.ring:
		var rec: Dictionary = Content.elements.get(el, {})
		out.append("· %s — %s" % [UIKit.el_tag(str(el)), I18n.element_field(str(el), "gives")])
		var body := I18n.element_field(str(el), "body")
		if body != "":
			out.append("    " + body)
	return out


## Read off the live InputMap, so a rebind is reflected here at once and this
## cannot become a list of keys the game no longer uses.
static func _control_lines() -> Array:
	var out: Array = [
		I18n.t("Playable entirely from the keyboard or a gamepad: the arrow keys, Tab or the stick move the highlight, and Confirm activates whatever is lit."),
	]
	for entry in Settings.ACTIONS:
		var pad := Settings.pad_label(str(entry[0]))
		var keys := Settings.key_label(str(entry[0]))
		out.append("· %s — %s%s" % [I18n.t(str(entry[1])), keys, ("  /  " + pad) if pad != "" else ""])
	out.append(I18n.t("Any of these can be changed in SETTINGS → CONTROLS."))
	return out


func _back() -> void:
	Nav.help_return_scene = ""
	get_tree().change_scene_to_file(_return_scene)


## The page has to scroll from a gamepad, and a ScrollContainer does not do
## that for you: it scrolls on the mouse wheel and on a drag, and moves itself
## only to keep a FOCUSED child visible. This screen has no focusable children
## at all — it is paragraphs — so on a controller it showed the first screenful
## and nothing else, which for a rules screen is most of the rules missing.
##
## Handled here rather than by making the container focusable, because that
## would put a focus ring on a block of text and still not scroll it.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		# First: going back takes this screen out of the tree, and it has no viewport after.
		get_viewport().set_input_as_handled()
		_back()
		return
	if _scroll == null:
		return
	var step := 0
	if event.is_action_pressed("ui_down", true):
		step = SCROLL_STEP
	elif event.is_action_pressed("ui_up", true):
		step = -SCROLL_STEP
	elif event.is_action_pressed("ui_page_down", true):
		step = int(_scroll.size.y * 0.9)
	elif event.is_action_pressed("ui_page_up", true):
		step = -int(_scroll.size.y * 0.9)
	if step != 0:
		_scroll.scroll_vertical += step
		get_viewport().set_input_as_handled()
