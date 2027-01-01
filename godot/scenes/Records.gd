## WHAT THE PROFILE HAS BEEN KEEPING, shown to the person it is about.
##
## Profile.gd has recorded runs finished, faith, people mended, readers taken to
## the end and codes dialled since it was written, and nothing has ever shown
## any of it. The only place a stat surfaced was as an unlock condition on a
## locked reader — so a player could learn a number existed only by failing to
## meet it.
##
## THE STREAKS ARE THE POINT. A total says what you have done; a streak says
## what you are in the middle of, and it is the one number that makes stopping
## cost something. Three of them run at once — people, runs, days — and each
## shows what it is on and the best it has ever been, because a streak with no
## record behind it is only a counter.
extends Control

## Loaded by path, not by `class_name` — see autoload/Content.gd's header.
const UIKit := preload("res://scenes/UIKit.gd")
const Table := preload("res://scenes/Table.gd")

const SCROLL_STEP := 60
## How wide the page is held: seven likenesses and what is between them.
const PAGE := 1000.0

var _return_scene: String = "res://scenes/MainMenu.tscn"
var _scroll: ScrollContainer


func _ready() -> void:
	var root := UIKit.root_control(Table.VIEW_WALL)
	add_child(root)
	var m := UIKit.margin(32)
	root.add_child(m)
	var outer := UIKit.vbox(12)
	m.add_child(outer)

	UIKit.page_column(outer, PAGE)
	var top := UIKit.page_head(I18n.t("WHAT YOU HAVE DONE"), _back)
	outer.add_child(top)

	_scroll = UIKit.scroll()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(_scroll)
	var v := UIKit.vbox(10)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Clear of the bar at the side.
	var clear := MarginContainer.new()
	clear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear.add_theme_constant_override("margin_right", 14)
	clear.add_child(v)
	_scroll.add_child(clear)

	# SAID ONCE, AT THE TOP, when there is genuinely nothing to report. A page of
	# a dozen zeros is not wrong, but it reads as a scoreboard rather than as an
	# empty one, and "Hardest week finished — 0 · AN ORDINARY WEEK" on a profile
	# that has finished nothing reads as an achievement. The table stays: it says
	# what the game is going to keep track of, which is worth knowing before you
	# have any of it.
	if _nothing_yet():
		v.add_child(UIKit.block(
			I18n.t("Nothing here yet. The first evening you see through writes this page."),
			13, UIKit.DIM))

	v.add_child(_streaks())
	v.add_child(_tallies())
	v.add_child(_the_readers())

	# The way out, not the list: nothing in the list can be pressed.
	UIKit.focus_first(top, self)


## The three things that can be running, side by side. Each one says what it is
## on now, and under it the best it has ever been — so a streak that has just
## broken still has something to show for itself.
func _streaks() -> Control:
	var box := UIKit.vbox(8)
	box.add_child(UIKit.block(I18n.t("ON A RUN"), 13, UIKit.GOLD))
	var row := UIKit.hbox(10)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for one in [
		["readings", I18n.t("PEOPLE IN A ROW"), I18n.t("mended, one after another. Somebody going home as they came ends it — finishing a run does not."), UIKit.GREEN],
		["runs", I18n.t("RUNS IN A ROW"), I18n.t("three whole nights, one after another."), UIKit.GOLD],
		["days", I18n.t("DAYS IN A ROW"), I18n.t("days you finished a run on. Miss one and it starts again."), UIKit.VIOLET],
	]:
		row.add_child(_streak_card(str(one[0]), str(one[1]), str(one[2]), one[3]))
	box.add_child(row)
	return box


func _streak_card(key: String, caption: String, under: String, tint: Color) -> Control:
	var now := int(Profile.get_stat("streak_" + key))
	var best := int(Profile.get_stat("best_streak_" + key))
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.tooltip_text = under
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	# Lit while it is running, and the house surface once it is not: a streak of
	# nothing should not look like an achievement.
	panel.add_theme_stylebox_override("panel", UIKit.surface(
		Color(UIKit.PANEL, 0.96), Color(tint, 0.95) if now > 0 else Color(UIKit.GOLD, 0.35), 2, 12, 1.0))
	UIKit.ruled(panel)
	var col := UIKit.vbox(2)
	panel.add_child(col)
	col.add_child(UIKit.block(caption, 11, UIKit.DIM))
	col.add_child(UIKit.block(str(now), 30, tint if now > 0 else UIKit.DIM))
	col.add_child(UIKit.block(I18n.t("best %d") % best, 11, UIKit.DIM))
	return panel


## The totals. Two columns of label-and-number, because a wall of them in one
## column is a receipt.
## Nothing recorded at all — not merely no run FINISHED. Somebody halfway
## through their first evening has sat down with three people, and telling them
## the page is empty while it is already filling in would be its own small lie.
func _nothing_yet() -> bool:
	return int(Profile.get_stat("runs_finished")) == 0 \
		and int(Profile.get_stat("total_mended")) == 0 \
		and int(Profile.get_stat("total_left")) == 0


func _tallies() -> Control:
	var finished := int(Profile.get_stat("runs_finished"))
	var won := int(Profile.get_stat("runs_won"))
	var mended := int(Profile.get_stat("total_mended"))
	var left := int(Profile.get_stat("total_left"))
	var sat := mended + left

	var rungs: Array = Content.difficulty
	var level := clampi(int(Profile.get_stat("best_level")), 0, maxi(0, rungs.size() - 1))
	var level_name := str(rungs[level].get("name", "")) if level < rungs.size() else ""

	var box := UIKit.vbox(8)
	box.add_child(UIKit.block(I18n.t("ALTOGETHER"), 13, UIKit.GOLD))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 48)
	grid.add_theme_constant_override("v_separation", 4)
	# As wide as the page, which is held (PAGE): given the whole window each number was
	# six hundred pixels from the words it belongs to.
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(UIKit.on_plate(grid, 14, 0.8))
	(box.get_child(-1) as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for line in [
		[I18n.t("Evenings finished"), str(finished)],
		[I18n.t("Three nights, whole"), "%d%s" % [won, ("  ·  %d%%" % int(round(100.0 * won / finished))) if finished > 0 else ""]],
		[I18n.t("Sat down with you"), str(sat)],
		[I18n.t("Went home whole"), str(mended)],
		[I18n.t("Went home as they came"), str(left)],
		[I18n.t("Most faith in one evening"), str(int(Profile.get_stat("best_faith")))],
		# A dash until one has actually been finished. "0 · AN ORDINARY WEEK" is
		# the name of the rung nobody has cleared yet, printed where the hardest
		# one cleared belongs, and it reads as a result rather than as a blank.
		[I18n.t("Hardest week finished"),
			"%d · %s" % [level, I18n.t(level_name)] if finished > 0 else "—"],
		[I18n.t("Cards you know"), str(Content.all_cards().filter(func(c): return Profile.knows_card(c)).size())],
		[I18n.t("Minitel codes dialled"), str((Profile.get_stat("codes_entered") as Array).size())],
	]:
		grid.add_child(_tally(str(line[0]), str(line[1])))
	return box


func _tally(label: String, value: String) -> Control:
	var row := UIKit.hbox(8)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var l := UIKit.block(label, 14, UIKit.DIM)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var r := UIKit.label(value, 15, UIKit.INK)
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(r)
	return row


## Which of them you have taken all the way. Named, not counted: "6 of 13" tells
## you a number, and the list tells you which one to try next.
func _the_readers() -> Control:
	var done: Array = Profile.get_stat("readers_finished")
	var box := UIKit.vbox(6)
	box.add_child(UIKit.block(I18n.t("TAKEN TO THE END"), 13, UIKit.GOLD))
	box.add_child(UIKit.block(
		(I18n.t("%d of %d reader") if done.size() == 1 else I18n.t("%d of %d readers")) % [done.size(), Content.readers.size()], 12, UIKit.INK))
	# Their medallions, as on the screen where one is chosen: lit once taken to the end.
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(flow)
	for r in Content.readers:
		var did: bool = done.has(str(r.get("k", "")))
		var col := UIKit.vbox(2)
		col.name = "Reader_" + str(r.get("k", ""))
		col.set_meta("done", did)
		col.custom_minimum_size.x = (PAGE - 14.0) / 7.0 - 9.0
		var face := Art.reader_texture(r)
		var likeness: Control
		if face != null:
			var pic := TextureRect.new()
			pic.texture = face
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			likeness = pic
		else:
			likeness = UIKit.icon_badge("sign", str(r.get("k", "")), 48, UIKit.el_color(str(r.get("el", ""))))
			# A pack's reader whose sign nobody has drawn: their initial.
			if likeness == null:
				var initial := UIKit.label(str(r.get("name", "?")).trim_prefix("The ").left(1), 34, UIKit.GOLD)
				initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				likeness = initial
			likeness.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		likeness.custom_minimum_size.y = 112
		likeness.modulate = Color.WHITE if did else Color(0.52, 0.46, 0.55, 0.85)
		col.add_child(likeness)
		var name_ := UIKit.label(I18n.reader_field(r, "sign"), 10, UIKit.INK if did else UIKit.DIM)
		name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(name_)
		flow.add_child(col)
	return box


func _back() -> void:
	get_tree().change_scene_to_file(_return_scene)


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
	if step != 0:
		_scroll.scroll_vertical += step
		get_viewport().set_input_as_handled()
