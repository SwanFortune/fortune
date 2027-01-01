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
	# The largest text has the words and not the air between them.
	var v := UIKit.vbox(12 if UIKit.text_scale < 1.2 else 7)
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

	if foot == null:
		# Beside each other: one over the other, the second was off a 720p window at the
		# largest text.
		foot = UIKit.hbox(12)
		v.add_child(foot)
	var again := UIKit.button(I18n.t("BEGIN AGAIN"), _restart)
	UIKit.style_primary(again)
	foot.add_child(again)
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
	foot.add_child(way_out)
	for b: Button in [again, way_out]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# WHAT CARRIES OVER, over who sat down: this evening's page ends with the next one.
	var right := UIKit.vbox(8 if Shape.low() else 12)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	if Shape.low():
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_wrap.add_child(right)
	var kept := _what_carries_over()
	if kept != null:
		right.add_child(kept)
	var who_sat := _the_ledger(over.get("ledger", []), kept)
	if Shape.low():
		who_sat.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(who_sat)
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

## Whom this evening opened, what it taught, and the nearest door with how far along it is
## (docs/PROGRESSION.md). Null when there is nothing of any of them.
func _what_carries_over() -> Control:
	var low := Shape.low()
	var v := UIKit.vbox(5 if low else 9)
	var opened: Array = Profile.just_opened["readers"].map(Content.get_reader).filter(func(r): return not r.is_empty())
	var week := int(Profile.just_opened["level"])
	if not opened.is_empty():
		v.add_child(_opened(opened))
	if week > 0:
		for rung in Content.difficulty:
			if int(rung.get("n", 0)) == week:
				v.add_child(UIKit.block("%s %s" % [I18n.t("A harder week can be chosen:"), I18n.t(str(rung.get("name", "")))], 12, UIKit.INK))
	var learned := _learned(Run.state.get("learned", []))
	if learned != "":
		v.add_child(UIKit.block(learned, 13, UIKit.INK))
	var ahead: Array = Profile.ahead()
	if not ahead.is_empty():
		v.add_child(_nearest(ahead[0]))
	if v.get_child_count() == 0:
		v.free()
		return null
	v.custom_minimum_size.x = _column()
	var plate := UIKit.on_plate(v, 12 if low else 18)
	plate.name = "CarriesOver"
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return plate


## They come in one after another, a beat after the page: a picture, a burst, a note. Once
## an evening, whatever the page is rebuilt for.
func _opened(readers: Array) -> Control:
	var low := Shape.low()
	# Two stand beside their names. More each have theirs under them, in a row of their own.
	var many := readers.size() > 2
	var row := UIKit.hbox(12 if not many else 4)
	var wide := (56.0 if low else 84.0) if not many else minf(44.0 if low else 60.0, _column() / readers.size() - 8.0)
	var now := Feel.first_time("opened", Run.visit())
	for i in readers.size():
		var pic := TextureRect.new()
		pic.name = "Opened_" + str(readers[i].get("k", ""))
		pic.texture = Art.reader_texture(readers[i])
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(wide, wide * 4.0 / 3.0)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.resized.connect(func(): pic.pivot_offset = pic.size * 0.5)
		if many:
			var one := UIKit.vbox(2)
			one.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			one.add_child(pic)
			var called := UIKit.block(I18n.reader_field(readers[i], "name"), 10, UIKit.INK)
			called.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			one.add_child(called)
			row.add_child(one)
		else:
			row.add_child(pic)
		if now and not UIKit.motion_off():
			UIKit.animate_in(pic, 0.7 + i * 0.35, 0.45)
			UIKit.after(0.7 + i * 0.35, _welcome.bind(pic.get_instance_id()))
	var words := UIKit.vbox(0 if not many else 4)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(UIKit.block(I18n.t("A NEW SIGN ON THE WALL") if readers.size() == 1 else I18n.t("NEW SIGNS ON THE WALL"), 11, UIKit.GOLD))
	if many:
		words.add_child(row)
		return words
	words.add_child(UIKit.block(", ".join(readers.map(func(r): return I18n.reader_field(r, "name"))), 18 if low else 22, UIKit.INK))
	row.add_child(words)
	return row


func _welcome(id: int) -> void:
	var pic := instance_from_id(id) as Control if is_instance_id_valid(id) else null
	if pic == null or not pic.is_inside_tree():
		return
	Audio.play("mark_on")
	Feel.burst("bloom", pic.get_global_rect().get_center(), UIKit.RIM, pic.size * 0.5)
	Feel.rumble("swell")


## What was met for the first time, by kinds and in one line. The seven cards everybody
## starts with were known already.
func _learned(ids: Array) -> String:
	var basics: Array = Content.all_cards().filter(func(c): return str(c.get("r", "")) == "basic").map(Art.card_id)
	var of := func(kind: String) -> int:
		return ids.filter(func(id): return str(id).begins_with(kind + "/") and not basics.has(id)).size()
	var out: Array = []
	for k: Array in [
		[of.call("card"), I18n.t("%d card"), I18n.t("%d cards")],
		[of.call("mark"), I18n.t("%d mark"), I18n.t("%d marks")],
		[of.call("sign"), I18n.t("%d sign"), I18n.t("%d signs")],
		[of.call("sitter"), I18n.t("%d person"), I18n.t("%d people")],
		[of.call("clue"), I18n.t("%d confidence"), I18n.t("%d confidences")],
		[of.call("secret"), I18n.t("%d secret"), I18n.t("%d secrets")],
	]:
		if k[0] > 0:
			out.append((k[1] if k[0] == 1 else k[2]) % k[0])
	return "" if out.is_empty() else I18n.t("New to you: %s.") % ", ".join(out)


## The nearest door still shut.
func _nearest(a: Dictionary) -> Control:
	var low := Shape.low()
	var row := UIKit.hbox(10)
	row.name = "Nearest"
	var face := Art.reader_texture(a["reader"])
	if face != null:
		var pic := TextureRect.new()
		pic.texture = face
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(27, 36) if low else Vector2(36, 48)
		pic.modulate = Color(1, 1, 1, 0.45)
		row.add_child(pic)
	var col := UIKit.vbox(1)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_child(UIKit.block(str(a["text"]), 13, UIKit.DIM))
	var how := UIKit.hbox(10)
	var bar := UIKit.measure(int(a["now"]), int(a["of"]), 0.0)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	how.add_child(bar)
	how.add_child(UIKit.label(I18n.t("%d of %d") % [a["now"], a["of"]], 12, UIKit.GOLD))
	col.add_child(how)
	row.add_child(col)
	return row


## How wide the right of the page is.
func _column() -> float:
	# A phone at the largest text has not the width for both at their own: the list gives.
	return LEDGER_WIDTH * UIKit.text_scale if not Shape.low() else minf(LEDGER_LOW * UIKit.text_scale, get_viewport_rect().size.x - COLUMN * UIKit.text_scale - 120.0)


func _the_ledger(ledger: Array, over_it: Control = null) -> Control:
	var col := UIKit.vbox(10)
	var low := Shape.low()
	col.custom_minimum_size.x = _column()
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
		# Less what stands over it, and what is round the list itself.
		var room := get_viewport_rect().size.y - 56.0 - 76.0 * UIKit.text_scale
		if over_it != null:
			room -= over_it.get_combined_minimum_size().y + 12.0
		var want := minf(list.get_combined_minimum_size().y, minf(430.0, maxf(room, 80.0)))
		if absf(scroll.custom_minimum_size.y - want) > 0.5:
			scroll.custom_minimum_size.y = want
	if low:
		# The other sheet's height: the two are one open book.
		sheet.size_flags_vertical = Control.SIZE_FILL
		sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		return sheet
	list.minimum_size_changed.connect(fit)
	if over_it != null:
		over_it.minimum_size_changed.connect(fit)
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
