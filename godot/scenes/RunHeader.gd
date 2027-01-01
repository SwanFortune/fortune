## The persistent run status bar, on every in-run screen: map, reading, pick,
## result. One place where the run's own state is rendered, so it cannot drift
## between screens, and where the deck and the marks are inspectable rather than
## being a number you cannot open.
##
## A static factory rather than a scene, so a screen that builds its UI in
## _ready() adds one line and gets it, with no .tscn wiring.
class_name RunHeader
extends RefCounted

## Loaded by path, not by `class_name` — a bare name does not resolve on a fresh
## clone. See autoload/Content.gd's header for why, and never change these back.
const UIKit := preload("res://scenes/UIKit.gd")


## `host` is the scene adding the header — the parent for the modal overlays,
## and the scene Settings comes back to.
##
## Returns the bar, OR a column of the bar under a warning line when the run
## cannot be written to disk. Callers add whatever comes back without caring
## which, so every screen with a header inherits the warning.
static func build(host: Node) -> Control:
	var bar := UIKit.plate(5, 0.70)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(_bar(host))
	if not Save.write_failed:
		return bar
	# Loud, permanent, and NOT a modal: a player mid-reading should not have
	# their turn interrupted, but they must not reach the end of the night
	# still believing the game is keeping their progress.
	var col := UIKit.vbox(4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(UIKit.block(
		"%s %s" % [I18n.t("THIS RUN IS NOT BEING SAVED — anything from here is lost if you close the game."), Save.last_error],
		12, UIKit.RED))
	col.add_child(bar)
	return col


static func _bar(host: Node) -> Control:
	var st: Dictionary = Run.state
	var bar := UIKit.hbox(9)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var reader: Dictionary = st.get("reader", {})
	var el := str(reader.get("el", ""))
	var icon := UIKit.kind_icon(el, int(17 * UIKit.text_scale), UIKit.el_color(el))
	if icon != null:
		bar.add_child(icon)
	var who := UIKit.label(I18n.reader_field(reader, "name"), 13, UIKit.INK)
	# Which evening it is, on the hover, and written out on the page a run ends with:
	# a number nobody reads during it took the width MENU needed.
	who.tooltip_text = "%s %s. %s" % [I18n.t("Evening no."), st.get("seed", ""),
		I18n.t("Every roll this run makes comes from this. Type it on the sign screen to play it again.")]
	who.mouse_filter = Control.MOUSE_FILTER_PASS
	bar.add_child(who)

	bar.add_child(_stat(I18n.t("Faith"), str(st.get("faith", 0)), UIKit.GOLD, I18n.t(UIKit.KEYS["faith"])))
	bar.add_child(_stat(I18n.t("Centimes"), str(st.get("coin", 0)), UIKit.GOLD, I18n.t(UIKit.KEYS["centimes"])))
	bar.add_child(_stat(I18n.t("Mended"), str(st.get("mended", 0)), UIKit.GREEN, ""))
	# WHICH RUN THIS IS. Without it a player halfway up the ladder cannot tell a hard
	# run from an ordinary one.
	var level := int(st.get("level", 0))
	if level > 0:
		var rung: Dictionary = {}
		for r in Content.difficulty:
			if int(r.get("n", 0)) == level:
				rung = r
		bar.add_child(_stat(I18n.t("Level"), str(level), UIKit.RED,
			I18n.t(str(rung.get("text", "")))))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)

	var deck: Array = st.get("deck", [])
	bar.add_child(_chip("%s (%d)" % [I18n.t("DECK"), deck.size()], func(): _show_deck(host)))

	var marks: Array = st.get("marks", [])
	# Reads "MARKS (0)" rather than hiding when empty, so it is discoverable as
	# a thing that fills up rather than appearing from nowhere.
	bar.add_child(_chip("%s (%d)" % [I18n.t("MARKS"), marks.size()], func(): _show_marks(host)))
	# Three doors behind one: the rules, the settings and the way out were as big as the
	# deck, at the top of every screen, all evening.
	var more := _chip(I18n.t("MENU"), func(): _show_menu(host))
	more.add_to_group(UIKit.WAY_OUT)
	bar.add_child(more)
	return bar


## The header's chips as keyboard/gamepad shortcuts. Called by each in-run
## screen from its own _unhandled_input rather than handled here, because
## RunHeader is a static factory returning a plain Control — there is no node
## of its own to receive input on, and inventing one just to hold a script
## would be more machinery than three delegating lines.
##
## Returns true if it consumed the event, so the caller can mark it handled.
##
## WHILE AN OVERLAY IS OPEN THIS SWALLOWS EVERYTHING, and must: the overlay is
## a panel drawn over a screen that is still live underneath. Let a key through
## and D opens a second deck on top of the first, Escape closes nothing, and
## READ IT fires at a board the player cannot see.
static func handle_shortcut(event: InputEvent, host: Node) -> bool:
	var open := open_overlay(host)
	if open != null:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("parlour_deck") \
				or event.is_action_pressed("parlour_marks"):
			_close(open)
		_scroll_by_key(open, event)
		# Swallowed either way: an in-run shortcut must not reach the screen
		# behind a modal. Focus navigation (ui_left, Tab, ...) is routed by the
		# viewport before _unhandled_input and is unaffected.
		return true
	if event.is_action_pressed("parlour_deck"):
		_show_deck(host)
		return true
	if event.is_action_pressed("parlour_marks"):
		_show_marks(host)
		return true
	return false


## The rules are a page with nothing on it to focus, so the arrows turn it. Focus
## movement takes them first wherever there is something to move to.
static func _scroll_by_key(layer: Node, event: InputEvent) -> void:
	var pages := layer.find_children("*", "ScrollContainer", true, false)
	if pages.is_empty():
		return
	var page: ScrollContainer = pages[0]
	if event.is_action_pressed("ui_down", true):
		page.scroll_vertical += 60
	elif event.is_action_pressed("ui_up", true):
		page.scroll_vertical -= 60
	elif event.is_action_pressed("ui_page_down", true):
		page.scroll_vertical += int(page.size.y * 0.9)
	elif event.is_action_pressed("ui_page_up", true):
		page.scroll_vertical -= int(page.size.y * 0.9)


## Nodes in this group are the modal layers built by _overlay(). A group rather
## than a static variable, because RunHeader is a stateless factory and a static
## would outlive the scene it referred to.
const OVERLAY_GROUP := "run_overlay"


## The overlay currently open over `host`, or null.
static func open_overlay(host: Node) -> Node:
	for child in host.get_children():
		if child.is_in_group(OVERLAY_GROUP) and not child.is_queued_for_deletion():
			return child
	return null


static func _stat(caption: String, value: String, color: Color, tip: String) -> Control:
	var row := UIKit.hbox(5)
	row.tooltip_text = tip
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(UIKit.label(caption, 11, UIKit.DIM))
	row.add_child(UIKit.label(value, 13, color))
	return row


## A chip a finger can find. They are eighteen of a phone's units high, and a finger is
## twice that: what is pressed is larger than what is drawn, over the bar and under it.
class Chip extends Button:
	func _has_point(at: Vector2) -> bool:
		return Rect2(Vector2.ZERO, size).grow_individual(4, 12, 4, 14).has_point(at) if Shape.low() else Rect2(Vector2.ZERO, size).has_point(at)


static func _chip(text: String, on_pressed: Callable) -> Control:
	var b := Chip.new()
	b.text = text
	b.pressed.connect(on_pressed)
	b.add_theme_font_size_override("font_size", int(round((14 if Shape.low() else 13) * UIKit.text_scale)))
	# The same surface as every other button at three fifths of the treatment:
	# these sit above the game and should not shout.
	UIKit.style_button(b, 0.6)
	return b


# ── overlays ────────────────────────────────────────────────────────────

## A modal panel over the current screen. Used instead of a scene change so
## opening the deck mid-reading can't disturb the reading's own state — the
## screen underneath is untouched and simply revealed again on close.
## `small` is a panel the size of what is in it, in the middle, for a few buttons.
static func _overlay(host: Node, title: String, build_body: Callable, small := false) -> void:
	var layer := Control.new()
	layer.add_to_group(OVERLAY_GROUP)
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	# Remembered so closing puts the highlight back where the player left it.
	# Without this, coming out of the deck left focus on whatever the overlay
	# had taken it from — in practice nowhere, since the overlay is freed.
	var came_from: Control = host.get_viewport().gui_get_focus_owner()
	if came_from != null:
		layer.set_meta("came_from", came_from)

	# Clicking outside the panel closes it, the way every modal a player has
	# ever met does. The scrim was inert, so the only way out with a mouse was
	# to find the CLOSE button.
	var scrim := ColorRect.new()
	scrim.color = Color(UIKit.CUT, 0.74)
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	scrim.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_close(layer)
	)
	layer.add_child(scrim)

	var m := UIKit.margin(48)
	layer.add_child(m)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIKit.surface(UIKit.BG, Color(UIKit.GOLD, 0.9), 2, 18, 1.0))
	UIKit.ruled(panel)
	if small:
		panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		panel.custom_minimum_size.x = 340 * UIKit.text_scale
		# Beside the panel is outside it: the margin takes no press.
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(panel)

	var v := UIKit.vbox(10)
	panel.add_child(v)

	var head := UIKit.hbox(12)
	var t := UIKit.block(title, 20, UIKit.GOLD)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(UIKit.button(I18n.t("CLOSE"), func(): _close(layer)))
	v.add_child(head)

	build_body.call(v)
	host.add_child(layer)
	UIKit.animate_in(panel)
	# Focus moves INTO the overlay. It did not, and the consequence was worse
	# than a dead highlight: focus stayed on the card behind the scrim, so a
	# keyboard or gamepad player who opened their deck and pressed Confirm
	# played a card they could not see.
	UIKit.focus_first(layer)


static func _close(layer: Node) -> void:
	var came_from = layer.get_meta("came_from", null)
	layer.queue_free()
	if came_from is Control and is_instance_valid(came_from) and not UIKit.going_away(came_from):
		came_from.grab_focus()


## What is not about this evening: the rules, the notebook, the settings, and the way out.
static func _show_menu(host: Node) -> void:
	_overlay(host, I18n.t("MENU"), func(v: VBoxContainer):
		# An overlay rather than a scene change: looking a rule up mid-reading should not
		# mean leaving the reading.
		v.add_child(UIKit.button(I18n.t("RULES"), func():
			_close(open_overlay(host))
			_show_rules(host)))
		# What is known is what an evening is played with. A new page is marked on the way in.
		var notebook := UIKit.button(I18n.t("THE NOTEBOOK"), func(): Nav.goto_records(host.scene_file_path))
		UIKit.unread_dot(notebook)
		v.add_child(notebook)
		v.add_child(UIKit.button(I18n.t("SETTINGS"), func(): Nav.goto_settings(host.scene_file_path)))
		# THE WAY OUT of a run, and the only route back to the Minitel and QUIT once one
		# has started. No confirmation, because there is nothing to confirm: the run is
		# flushed to disk and CONTINUE picks it up mid-reading, cards in hand.
		v.add_child(UIKit.button(I18n.t("LEAVE THE TABLE"), func():
			Save.flush()
			Nav.goto_main_menu()))
		v.add_child(UIKit.block(I18n.t("The evening is kept as it is."), 12, UIKit.DIM)), true)


## The deck, grouped by card so a deck with four copies of one card reads as
## "x4" rather than four identical rows you have to count by eye.
static func _show_deck(host: Node) -> void:
	_overlay(host, I18n.t("YOUR DECK"), func(v: VBoxContainer):
		var deck: Array = Run.state.get("deck", [])
		# What you do yourself, and how far this deck has brought it (Rules.grown()).
		v.add_child(UIKit.block(I18n.reader_field(Run.state["reader"], "rule"), 14, UIKit.INK))
		var grown := int(Run.run_ctx()["grown"])
		if grown > 0:
			var more := UIKit.block(I18n.t("Your gift has grown by %d.") % grown, 14, UIKit.GOLD)
			more.name = "Grown"
			v.add_child(more)
		var scroll := UIKit.scroll()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(scroll)
		var all := UIKit.vbox(10)
		all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(all)
		var rule := UIKit.block(I18n.t("Touch a card to read what it does.") if Shape.by_touch else I18n.t("Point at a card to read what it does."), 14, UIKit.INK)
		rule.name = "Rule"
		rule.custom_minimum_size.y = 24 * UIKit.text_scale
		# WHERE EACH OF THEM IS, during a reading: what may still come is what a line is
		# planned on, and it was a number. By name, so that it does not say what is next.
		var f: Dictionary = Run.state.get("f", {})
		if str(Run.state.get("screen", "")) == "read" and not f.is_empty():
			for part in [[I18n.t("Left to draw"), f["draw"]], [I18n.t("In your hand"), f["hand"] + f["cross"]], [I18n.t("Set aside"), f["disc"]]]:
				if not part[1].is_empty():
					all.add_child(UIKit.block("%s · %d" % [part[0], part[1].size()], 13, UIKit.GOLD))
					all.add_child(UIKit.for_mounts(_fan_of(part[1], rule)))
		else:
			all.add_child(UIKit.block("%d %s" % [deck.size(), I18n.t("cards")], 12, UIKit.DIM))
			all.add_child(UIKit.for_mounts(_fan_of(deck, rule)))
		v.add_child(rule)
	)


## `cards` side by side by name, each once with how many there are. Pointed at or
## reached, one says what it does in `rule`.
static func _fan_of(cards: Array, rule: Label) -> Control:
	var counts := {}
	var first := {}
	for c in cards:
		var n: String = c.get("n", "?")
		counts[n] = int(counts.get(n, 0)) + 1
		if not first.has(n):
			first[n] = c
	var fan := HFlowContainer.new()
	fan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fan.add_theme_constant_override("h_separation", 8)
	fan.add_theme_constant_override("v_separation", 8)
	var names: Array = counts.keys()
	names.sort()
	for n in names:
		var box := UIKit.vbox(2)
		var face := UIKit.card_face(first[n], func(): pass, true)
		_says_in(face, str(face.get_meta("line", "")).replace("\n", " "), rule)
		box.add_child(face)
		# Only when there is more than one: ten of "×1" is ten things to read
		# that say nothing.
		if counts[n] > 1:
			var count_l := UIKit.label("×%d" % counts[n], 13, UIKit.GOLD)
			count_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			box.add_child(count_l)
		fan.add_child(box)
	return fan


static func _says_in(thing: Control, text: String, rule: Label) -> void:
	for said: String in ["mouse_entered", "focus_entered"]:
		thing.connect(said, func():
			if is_instance_valid(rule):
				rule.text = text)


## The same rules the HOW TO PLAY screen shows, from the same function — so
## what a player reads mid-run cannot drift from what the menu told them.
static func _show_rules(host: Node) -> void:
	# load() at call time, not preload(). A local `const preload` still resolves
	# while THIS file is compiled, and RunHeader is reached by `godot -s` tools
	# before the autoloads exist — HowToPlay refers to four of them. See
	# tests/test_dead_content.gd, which now refuses this pattern outright.
	var HowToPlay = load("res://scenes/HowToPlay.gd")
	_overlay(host, I18n.t("HOW TO PLAY"), func(v: VBoxContainer):
		var scroll := UIKit.scroll()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(scroll)
		var inner := UIKit.vbox(6)
		inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(inner)
		HowToPlay.build_into(inner)
	)


## Marks and relics — the permanent passives. Both pools land in the same
## runtime list (see CardEdits/Run.roll_relic); they're shown together here
## because to the player they are one thing: what's on your hands.
static func _show_marks(host: Node) -> void:
	_overlay(host, I18n.t("YOUR HANDS"), func(v: VBoxContainer):
		var marks: Array = Run.state.get("marks", [])
		if marks.is_empty():
			v.add_child(UIKit.block(I18n.t("Nothing on your hands yet. Rings and marks come from elites, events and the apothecary."), 13, UIKit.DIM))
			return
		# EACH AS IT IS DRAWN, and the words of the one you are on: a box a name each was
		# a table of twenty-one lines, and nothing on it looked like what is on the hand.
		var scroll := UIKit.scroll()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(scroll)
		var all := HFlowContainer.new()
		all.name = "Worn"
		all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		all.add_theme_constant_override("h_separation", 10)
		all.add_theme_constant_override("v_separation", 10)
		scroll.add_child(UIKit.for_mounts(all))
		var rule := UIKit.vbox(2)
		rule.name = "Rule"
		rule.custom_minimum_size.y = 58 * UIKit.text_scale
		var called := UIKit.block("", 20, UIKit.GOLD)
		var does := UIKit.block("", 16, UIKit.INK)
		rule.add_child(called)
		rule.add_child(does)
		var Table = load("res://scenes/Table.gd")
		var side := (54.0 if Shape.low() else 74.0) * UIKit.text_scale
		for mk in marks:
			var id := "mark/" + Art.slug(str(mk.get("n", "")))
			var name_ := I18n.content(id, "n", str(mk.get("n", "")))
			var text := I18n.content(id, "text", str(mk.get("text", "")))
			var tile := UIKit.panel_button([Table.token(mk, side)], func(): pass, true)
			tile.size_flags_horizontal = Control.SIZE_FILL
			_says_in(tile, name_, called)
			_says_in(tile, text, does)
			if called.text == "":
				called.text = name_
				does.text = text
			all.add_child(tile)
		v.add_child(rule)
	)
