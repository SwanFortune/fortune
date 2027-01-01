extends Control

## Loaded by path, not by `class_name` — a bare name does not resolve on a fresh
## clone. See autoload/Content.gd's header for why, and never change these back.
const UIKit := preload("res://scenes/UIKit.gd")
const Table := preload("res://scenes/Table.gd")

## The width of the column this screen reads down. Same idea as MainMenu's.
const COLUMN := 460.0


func _ready() -> void:
	var over: Dictionary = Run.state["over"]

	var root := UIKit.root_control(Table.VIEW_DOOR, 0.17)
	add_child(root)
	# A column down the left, like the menu — this screen is the same closed
	# door, and stretching four stat lines from one side of the window to the
	# other put "Faith" and "44" a thousand pixels apart with the picture of the
	# thing that just happened hidden behind them.
	root.add_child(UIKit.side_scrim(COLUMN * UIKit.text_scale * 1.6))
	var m := UIKit.margin(28)
	root.add_child(m)
	var foot: Container = null
	var row_wrap := UIKit.hbox(16 if Shape.low() else 28)
	if Shape.low():
		# The way on is under the page, not at the end of it: it was below the fold.
		var whole := UIKit.vbox(8)
		m.add_child(whole)
		row_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		whole.add_child(row_wrap)
		foot = UIKit.hbox(12)
		whole.add_child(foot)
	else:
		m.add_child(row_wrap)
	var v := UIKit.vbox(12)
	v.custom_minimum_size.x = UIKit.fit(COLUMN * UIKit.text_scale, 66)
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	if Shape.low():
		# EACH TURNS ON ITS OWN, inside its own frame: in one roll the frames themselves
		# went under the buttons, and the list went up with the page beside it.
		var page := UIKit.scroll()
		page.size_flags_vertical = Control.SIZE_EXPAND_FILL
		page.custom_minimum_size.x = v.custom_minimum_size.x + 12.0
		var clear := MarginContainer.new()
		clear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clear.add_theme_constant_override("margin_right", 12)
		v.custom_minimum_size.x = 0.0
		v.alignment = BoxContainer.ALIGNMENT_BEGIN
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 7)
		clear.add_child(v)
		page.add_child(clear)
		var plate := UIKit.on_plate(page, 14)
		plate.size_flags_vertical = Control.SIZE_FILL
		row_wrap.add_child(plate)
	else:
		row_wrap.add_child(UIKit.on_plate(v))

	v.add_child(UIKit.block(UIKit.tr_line(over.get("head")), 15, UIKit.GOLD))
	v.add_child(UIKit.block(UIKit.unbroken(UIKit.tr_line(over.get("title"))), 21 if Shape.low() else 25, UIKit.INK))
	v.add_child(UIKit.block(UIKit.tr_line(over.get("body")), 13, UIKit.DIM))

	# WHAT BECAME OF THE VILLAGE, AND OF YOU. The run is nine people and which
	# of them went home whole; the screen that ended it was a tier line and four
	# numbers, which made it the one place in the game that did not know what
	# the game was about. Both paragraphs come from data/base/endings.json and
	# are chosen by how many of them left as they came.
	var village := str(over.get("village", ""))
	if village != "":
		var after := str(over.get("after", ""))
		if after != "":
			v.add_child(UIKit.block(I18n.t(after), 11, UIKit.GOLD))
		v.add_child(UIKit.block(I18n.t(village), 12, UIKit.DIM))
	var reader := str(over.get("reader", ""))
	if reader != "":
		var mine := UIKit.block(I18n.t(reader), 13, UIKit.INK)
		v.add_child(mine)

	# Two to a line: five lines of one word and one number pushed THE MENU off the
	# bottom of a 720p window. How many went home whole is in the paragraph above
	# and in the list beside.
	var figures := GridContainer.new()
	figures.columns = 2
	figures.add_theme_constant_override("h_separation", 24)
	v.add_child(figures)
	for line in over.get("lines", []):
		if str(line["left"]) == "Restored" and not over.get("ledger", []).is_empty():
			continue
		var row := UIKit.hbox(8)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(UIKit.label(UIKit.tr_line(line["left"]), 13, UIKit.DIM))
		var right := UIKit.label(_right_text(line), 13, UIKit.GOLD)
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(right)
		figures.add_child(row)

	var again := UIKit.button(I18n.t("BEGIN AGAIN"), _restart)
	UIKit.style_primary(again)
	(foot if foot != null else v).add_child(again)
	# And a way out that is not another run. This screen offered exactly one
	# move, straight back into a fresh evening, which made the ending the last
	# thing a player could do deliberately: no Library, no Minitel, no QUIT.
	var way_out := UIKit.button(I18n.t("THE MENU"), func():
		# The run is finished, so the save is stale by definition. Cleared here
		# rather than left for CONTINUE on the menu to offer to resume an evening
		# that has already been read out.
		Save.clear()
		Nav.goto_main_menu()
	)
	way_out.add_to_group(UIKit.WAY_OUT)
	(foot if foot != null else v).add_child(way_out)
	for b: Button in [again, way_out]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_wrap.add_child(_the_ledger(over.get("ledger", [])))
	UIKit.focus_first(self)


## Everyone who sat down, in order, with what became of them — their own line
## out of sitters.json, which the source wrote and nothing had ever shown after
## the encounter it belonged to.
##
## In its own column beside the summary rather than under it: this is the list
## the ending is about, and putting it below four stat rows would make it the
## footnote to a scoreboard, which is the wrong way round.
const LEDGER_WIDTH := 400.0
const LEDGER_LOW := 380.0

func _the_ledger(ledger: Array) -> Control:
	var col := UIKit.vbox(10)
	var low := Shape.low()
	# A phone at the largest text has not the width for both at their own: the list gives.
	col.custom_minimum_size.x = LEDGER_WIDTH * UIKit.text_scale if not low else minf(LEDGER_LOW * UIKit.text_scale, get_viewport_rect().size.x - COLUMN * UIKit.text_scale - 120.0)
	col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if not low else Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	if ledger.is_empty():
		return col
	var sheet := UIKit.on_plate(col, 14 if low else 18)
	col.add_child(UIKit.block(I18n.t("WHO SAT DOWN"), 11, UIKit.GOLD))
	var scroll := UIKit.scroll()
	col.add_child(scroll)
	var list := UIKit.vbox(10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Clear of the bar, which was against the last figure of every hour.
	var clear := MarginContainer.new()
	clear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear.add_theme_constant_override("margin_right", 10)
	clear.add_child(list)
	scroll.add_child(clear)
	for entry in ledger:
		var mended: bool = str(entry.get("outcome", "")) == "mended"
		var who := UIKit.hbox(8)
		who.add_child(UIKit.label(I18n.content("sitter/" + Art.slug(str(entry.get("name", ""))), "name", str(entry.get("name", ""))), 14, UIKit.INK if mended else UIKit.DIM))
		# TRANSLATED HERE, not read back as stored. The ledger keeps a copy of
		# the words so an entry survives a pack being switched off mid-run (see
		# Run._close_the_hour) — but a copy taken in English stays English, and
		# these two lines were the only French screen still printing it. Looked
		# up by the sitter's own id; the stored copy is the fallback, which is
		# exactly what it was kept for.
		var sid := "sitter/" + Art.slug(str(entry.get("name", "")))
		# On as many lines as it takes: the Mayor's is a sentence, and on one line it made
		# the sheet wider than a phone.
		var role := UIKit.label(I18n.content(sid, "role", str(entry.get("role", ""))), 10, UIKit.DIM)
		role.autowrap_mode = TextServer.AUTOWRAP_WORD
		role.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		who.add_child(role)
		var when := UIKit.label("%s %d · %s" % [
			I18n.t("night"), int(entry.get("night", 0)) + 1, str(entry.get("at", ""))], 10, UIKit.DIM)
		who.add_child(when)
		list.add_child(who)
		list.add_child(UIKit.block(
			I18n.content("sitter/" + Art.slug(str(entry.get("name", ""))),
				"win" if mended else "fail", str(entry.get("said", ""))),
			11, UIKit.GREEN if mended else UIKit.RED))
	# As tall as what is in it, up to a window's worth: three people on a sheet
	# made for nine was mostly sheet.
	var fit := func() -> void:
		var want := minf(list.get_combined_minimum_size().y, 430.0)
		if absf(scroll.custom_minimum_size.y - want) > 0.5:
			scroll.custom_minimum_size.y = want
	if low:
		# The other sheet's height: the two are one open book.
		sheet.size_flags_vertical = Control.SIZE_FILL
		sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		return sheet
	list.minimum_size_changed.connect(fit)
	fit.call()
	return sheet


func _restart() -> void:
	Run.restart()
	Nav.goto_for_state()


## A line's right side is usually a bare value (a number or a name, which
## must NOT be translated), but may also use the [format_key, args]
## convention when the value needs a word attached to it ("%s cards"), and
## may carry a separate translated `note` clause appended after an em-dash.
func _right_text(line: Dictionary) -> String:
	var raw = line.get("right", "")
	var value: String = UIKit.tr_line(raw) if raw is Array else str(raw)
	var note: String = UIKit.tr_line(line.get("note"))
	if note == "":
		return value
	return note if value == "" else "%s — %s" % [value, note]
