## THE READER'S NOTEBOOK: what carries over from one evening to the next, in the two kinds
## docs/PROGRESSION.md keeps apart. The first flag is what has been DONE, which is counted,
## and says how far off the next door is. All the others are what is KNOWN, which is not:
## only what has been met is here, a flag with nothing under it is not there, and nowhere
## is it said how much there is left.
##
## Small pictures on the left page, and the one you are on, whole, on the right one.
extends Control

## Loaded by path, not by `class_name` — see autoload/Content.gd's header.
const UIKit := preload("res://scenes/UIKit.gd")
const Table := preload("res://scenes/Table.gd")
const Book := preload("res://scenes/Book.gd")

const SCROLL_STEP := 60
## As wide as the book is ever held.
const WIDE := 1216.0
## The red of a caption, dark enough to be read on paper.
const RED := Color("9a2b20")

var _return_scene := "res://scenes/MainMenu.tscn"
var _flags: HBoxContainer
var _left: VBoxContainer
var _right: VBoxContainer
var _sections: Array[Dictionary] = []
var _open := 0
var _at := 0


func _ready() -> void:
	if Nav.notebook_return_scene != "":
		_return_scene = Nav.notebook_return_scene
	var low := Shape.low()
	var root := UIKit.root_control(Table.VIEW_WALL)
	add_child(root)
	var m := UIKit.margin(28)
	root.add_child(m)
	var outer := UIKit.vbox(0)
	m.add_child(outer)
	UIKit.page_column(outer, WIDE / UIKit.text_scale)

	_sections = _what_there_is()
	_flags = UIKit.hbox(2 if low else 4)
	_flags.name = "Flags"
	_flags.size_flags_vertical = Control.SIZE_SHRINK_END
	for i in _sections.size():
		_flags.add_child(_flag(i))
	# What has been done, and then what is known.
	var apart := Control.new()
	apart.custom_minimum_size.x = 6 if low else 18
	_flags.add_child(apart)
	_flags.move_child(apart, 1)
	var head := UIKit.page_head("" if low else I18n.t("THE NOTEBOOK"), _back)
	outer.add_child(head)
	if low:
		# A phone has no line for a title: the flags are beside the way out.
		head.get_child(0).free()
		head.add_child(_flags)
		head.move_child(_flags, 0)
		_flags.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		var gap := Control.new()
		gap.custom_minimum_size.y = 6
		outer.add_child(gap)
		var under := MarginContainer.new()
		under.add_theme_constant_override("margin_left", 26)
		under.add_child(_flags)
		outer.add_child(under)
	_left = UIKit.vbox(10)
	_right = UIKit.vbox(10)
	outer.add_child(Book.spread(_left, _right))

	# A PAGE NOBODY HAS LOOKED AT is what it opens on.
	var news := _sections.find_custom(func(s): return s["id"] == "secrets") if not Secrets.unread().is_empty() else -1
	_turn_to(maxi(news, 0))
	UIKit.focus_first(_flag_of(_open), self)


func _line() -> float:
	return Book.line(minf(get_viewport_rect().size.x - (28.0 if Shape.low() else 56.0), WIDE))


# ── the flags ───────────────────────────────────────────────────────────

func _flag(i: int) -> Button:
	var b := Book.flag_button(_sections[i]["flag"], func(): _turn_to(i))
	b.name = "Flag_" + _sections[i]["id"]
	if _sections[i]["id"] == "secrets":
		b.draw.connect(func():
			if not Secrets.unread().is_empty():
				UIKit.drop(b, Vector2(b.size.x - 8.0, 7.0)))
	return b


func _flag_of(i: int) -> Button:
	return _flags.find_child("Flag_" + _sections[i]["id"], false, false)


func _turn_to(i: int) -> void:
	_open = i
	for k in _sections.size():
		Book.flag(_flag_of(k), k == i)
	for page in [_left, _right]:
		_clear(page)
	if _sections[i]["id"] == "done":
		_what_is_done()
		return
	var entries: Array = _sections[i]["entries"]
	_left.add_child(Book.heading(_sections[i]["title"], 20 if Shape.low() else 24))
	var wide: bool = _sections[i]["wide"]
	var many := 1 if wide else (5 if _sections[i]["id"] == "cards" else 6)
	var all := GridContainer.new()
	all.name = "All"
	all.columns = many
	all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	all.add_theme_constant_override("h_separation", 2)
	all.add_theme_constant_override("v_separation", 2)
	# Less the bar at the side, and the edge a picture is ringed on.
	var each := (_line() - 14.0) / many - 12.0
	for k in entries.size():
		var e: Dictionary = entries[k]
		var t := Book.tile(e["small"].call(each), _look.bind(k), func(): return _at == k,
			(func(): return Secrets.unread().has(e["secret"])) if e.has("secret") else Callable())
		t.name = "Entry%d" % k
		t.set_meta("id", e["id"])
		all.add_child(t)
	_left.add_child(_roll(all))
	_at = -1
	var first := 0
	if not Secrets.unread().is_empty():
		first = maxi(entries.find_custom(func(e): return Secrets.unread().has(e.get("secret", ""))), 0)
	_look(first)


## Entry `k`, whole, on the right page.
func _look(k: int) -> void:
	if k == _at:
		return
	_at = k
	for t in _left.find_children("Entry*", "PanelContainer", true, false):
		t.queue_redraw()
	_clear(_right)
	var e: Dictionary = _sections[_open]["entries"][k]
	var v := UIKit.vbox(7 if Shape.low() else 11)
	v.name = "Whole"
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right.add_child(_roll(v))
	e["whole"].call(v)
	if e.has("secret"):
		Secrets.read_page(e["secret"])
		_flag_of(_open).queue_redraw()


func _clear(page: Node) -> void:
	for c in page.get_children():
		page.remove_child(c)
		c.queue_free()


## `inside`, rolled when it is longer than the page. When it is, the keys can go to it and
## turn it: there is nothing on the right page for them to be on.
func _roll(inside: Control) -> ScrollContainer:
	var s := UIKit.scroll()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var clear := MarginContainer.new()
	clear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear.size_flags_vertical = Control.SIZE_EXPAND_FILL
	clear.add_theme_constant_override("margin_right", 12)
	clear.add_child(inside)
	s.add_child(clear)
	if not inside is GridContainer:
		var bar := s.get_v_scroll_bar()
		bar.changed.connect(func(): s.focus_mode = Control.FOCUS_ALL if bar.max_value > bar.page + 1.0 else Control.FOCUS_NONE)
		s.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		s.draw.connect(func():
			if s.has_focus():
				s.draw_rect(Rect2(Vector2.ZERO, s.size), UIKit.WAX, false, 3.0))
		for sig: String in ["focus_entered", "focus_exited"]:
			s.connect(sig, s.queue_redraw)
		s.gui_input.connect(func(event: InputEvent):
			var by := SCROLL_STEP * (int(event.is_action_pressed("ui_down", true)) - int(event.is_action_pressed("ui_up", true)))
			var was := s.scroll_vertical
			s.scroll_vertical += by
			# At the end of it the key goes on to whatever is there.
			if s.scroll_vertical != was:
				s.accept_event())
	return s


# ── what has been done ──────────────────────────────────────────────────

## Nothing recorded at all — not merely no run FINISHED: somebody halfway through their
## first evening has sat down with three people.
func _nothing_yet() -> bool:
	return int(Profile.get_stat("runs_finished")) == 0 \
		and int(Profile.get_stat("total_mended")) == 0 \
		and int(Profile.get_stat("total_left")) == 0


func _what_is_done() -> void:
	var low := Shape.low()
	_left.add_child(Book.heading(I18n.t("What you have done"), 20 if low else 24))
	var v := UIKit.vbox(10 if low else 20)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left.add_child(_roll(v))
	# A page of noughts reads as a scoreboard rather than as an empty one.
	if _nothing_yet():
		v.add_child(Book.by_hand(I18n.t("Nothing here yet. The first evening you see through writes this page."), 15))
	else:
		v.add_child(_streaks())
	v.add_child(_tallies())

	var side := UIKit.vbox(6 if low else 10)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var done: Array = Content.readers.filter(func(r): return Profile.get_stat("readers_finished").has(r.get("k", "")))
	if not done.is_empty():
		side.add_child(Book.heading(I18n.t("Taken to the end"), 16 if low else 20))
		var flow := HFlowContainer.new()
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for r in done:
			var who := _likeness(r, Vector2(46, 60) if low else Vector2(60, 79))
			who.name = "Reader_" + str(r["k"])
			who.tooltip_text = I18n.reader_field(r, "name")
			who.mouse_filter = Control.MOUSE_FILTER_PASS
			flow.add_child(who)
		side.add_child(flow)
	var ahead: Array = Profile.ahead()
	if not ahead.is_empty():
		side.add_child(Book.heading(I18n.t("Still shut"), 16 if low else 20))
		for a in ahead:
			side.add_child(_door(a))
	_right.add_child(_roll(side))


## The three things that can be running: what each is on now, and the best it has been.
func _streaks() -> Control:
	var row := UIKit.hbox(10)
	row.name = "Streaks"
	for one in [
		["readings", I18n.t("PEOPLE IN A ROW"), I18n.t("mended, one after another. Somebody going home as they came ends it — finishing a run does not.")],
		["runs", I18n.t("RUNS IN A ROW"), I18n.t("three whole nights, one after another.")],
		["days", I18n.t("DAYS IN A ROW"), I18n.t("days you finished a run on. Miss one and it starts again.")],
	]:
		var now := int(Profile.get_stat("streak_" + one[0]))
		var col := UIKit.vbox(-4)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.tooltip_text = one[2]
		col.mouse_filter = Control.MOUSE_FILTER_PASS
		col.add_child(Book.ink(str(now), 34 if Shape.low() else 48, RED if now > 0 else UIKit.PAPER_DIM, true))
		col.add_child(Book.ink(one[1], 11, UIKit.PAPER_INK, true))
		col.add_child(Book.ink(I18n.t("best %d") % int(Profile.get_stat("best_streak_" + one[0])), 12, UIKit.PAPER_DIM, true))
		row.add_child(col)
	return row


## The totals. Of what has been done, only: how many cards are known is not a score.
func _tallies() -> Control:
	var finished := int(Profile.get_stat("runs_finished"))
	var rungs: Array = Content.difficulty
	var level := clampi(int(Profile.get_stat("best_level")), 0, maxi(0, rungs.size() - 1))
	var box := UIKit.vbox(2 if Shape.low() else 5)
	for line in [
		[I18n.t("Evenings finished"), str(finished)],
		[I18n.t("Three nights, whole"), str(int(Profile.get_stat("runs_won")))],
		[I18n.t("Went home whole"), str(int(Profile.get_stat("total_mended")))],
		[I18n.t("Went home as they came"), str(int(Profile.get_stat("total_left")))],
		[I18n.t("Most faith in one evening"), str(int(Profile.get_stat("best_faith")))],
		# A dash until one has been finished: the name of the rung nobody has cleared yet
		# reads as a result.
		[I18n.t("Hardest week finished"), I18n.t(str(rungs[level].get("name", ""))) if finished > 0 and level < rungs.size() else "—"],
	]:
		box.add_child(_tally(line[0], line[1]))
	return box


## A label and its figure, with a line of dots from one to the other.
func _tally(label: String, value: String) -> Control:
	var row := UIKit.hbox(6)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var l := UIKit.on_paper(UIKit.label(label, 14), UIKit.PAPER_INK)
	row.add_child(l)
	var dots := Control.new()
	dots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dots.draw.connect(func():
		var x := 3.0
		while x < dots.size.x - 2.0:
			dots.draw_circle(Vector2(x, dots.size.y * 0.70), 1.1, UIKit.PAPER_DIM, true, -1.0, true)
			x += 8.0)
	row.add_child(dots)
	var v := UIKit.on_paper(UIKit.label(value, 15), UIKit.PAPER_INK)
	row.add_child(v)
	# On one line at any size: the hardest week's name at the largest text pushed the page
	# over the spine.
	var wide := func(c: Label) -> float:
		return c.get_theme_font("font").get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x
	while wide.call(l) + wide.call(v) > _line() - 48.0 and l.get_theme_font_size("font_size") > 8:
		for c: Label in [l, v]:
			c.add_theme_font_size_override("font_size", c.get_theme_font_size("font_size") - 1)
	return row


## A door in sight: whose, what opens it, and how far along that is.
func _door(a: Dictionary) -> Control:
	var low := Shape.low()
	var row := UIKit.hbox(12)
	row.name = "Door_" + str(a["reader"].get("k", ""))
	var who := _likeness(a["reader"], Vector2(32, 42) if low else Vector2(38, 50))
	who.modulate = UIKit.IN_THE_DARK
	row.add_child(who)
	var col := UIKit.vbox(0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_child(Book.ink(str(a["text"]), 13))
	var how := UIKit.hbox(10)
	how.add_child(UIKit.measure(int(a["now"]), int(a["of"]), 150.0 if low else 210.0))
	how.add_child(UIKit.on_paper(UIKit.label(I18n.t("%d of %d") % [a["now"], a["of"]], 12), UIKit.PAPER_DIM))
	col.add_child(how)
	row.add_child(col)
	return row


## A reader's picture, or the initial of one a pack brought without any.
func _likeness(r: Dictionary, size: Vector2) -> Control:
	var face := Art.reader_texture(r)
	var c := Book.picture(face, size, UIKit.AMBER, 1.0)
	if face == null:
		var l := Book.ink(I18n.reader_field(r, "name").left(1), 22, Color("fff0cc"), true)
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		c.add_child(l)
	return c


# ── what is known ───────────────────────────────────────────────────────

## Every flag there is something under. An entry is its `id`, how it looks `small` in the
## width it is given, and how it is written `whole` into the other page.
func _what_there_is() -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"id": "done", "flag": I18n.t("EVENINGS")}]
	for s in [
		["cards", I18n.t("CARDS"), I18n.t("The cards you know"), false, _cards()],
		["signs", I18n.t("SIGNS"), I18n.t("The signs you have faced"), false, _signs()],
		["marks", I18n.t("MARKS"), I18n.t("The marks you have worn"), false, _marks()],
		["people", I18n.t("PEOPLE"), I18n.t("Who has sat down"), false, _people()],
		["answers", I18n.t("ANSWERS"), I18n.t("What you have answered"), true, _answers()],
		["minitel", I18n.t("MINITEL"), I18n.t("The numbers you have found"), true, _codes()],
		["secrets", I18n.t("SECRETS"), I18n.t("What you have been told"), true, _told()],
	]:
		if not s[4].is_empty():
			out.append({"id": s[0], "flag": s[1], "title": s[2], "wide": s[3], "entries": s[4]})
	return out


## By element, so that the page is in bands of colour.
func _cards() -> Array:
	var order := ["fire", "earth", "air", "water"]
	var known: Array = Content.all_cards().filter(func(c): return Profile.knows_card(c))
	var bands := {}
	for c in known:
		var kind := UIKit.card_kind(c)
		if not bands.has(kind):
			bands[kind] = []
		bands[kind].append(c)
	var out: Array = []
	for kind in order + bands.keys().filter(func(k): return not order.has(k)):
		for c: Dictionary in bands.get(kind, []):
			out.append({"id": Art.card_id(c),
				"small": func(wide): return _small_card(c, kind, wide),
				"whole": func(v): _whole_card(v, c)})
	return out


func _small_card(c: Dictionary, kind: String, wide: float) -> Control:
	var art := Art.card_texture(c)
	var p := Book.picture(art, Vector2(wide, wide * 0.75), UIKit.sign_flat(kind))
	if art == null:
		var l := Book.ink(I18n.card_name(c), 11, Color("fff0cc"), true)
		l.add_theme_font_size_override("font_size", 11)
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 7)
		l.clip_text = true
		p.add_child(l)
	return p


## On a phone the card stands beside its words, which have no room under it.
func _whole_card(v: VBoxContainer, c: Dictionary) -> void:
	var low := Shape.low()
	var face := UIKit.big_card(c, (1.15 if low else 1.5) / UIKit.text_scale)
	var words := v
	if low:
		var row := UIKit.hbox(18)
		var held := UIKit.for_mounts(row)
		held.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
		v.add_child(held)
		row.add_child(face)
		words = UIKit.vbox(8)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(words)
	else:
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(face)
		v.add_child(_gap(4))
	var rule := UIKit.card_text(c)
	if rule != "":
		words.add_child(Book.ink(rule, 15 if low else 18, UIKit.PAPER_INK, not low))
	_say(words, I18n.card_flavor(c), not low)
	for p in UIKit.card_keyword_tooltip(c).split("\n\n", false):
		words.add_child(Book.ink(p, 12, UIKit.PAPER_DIM, not low))


func _signs() -> Array:
	var out: Array = []
	for q: Dictionary in Content.signs:
		if Profile.knows(Run.sign_id(q)):
			var flat := UIKit.sign_flat(str(q.get("el", "")))
			out.append({"id": Run.sign_id(q),
				"small": func(wide): return Book.seal(str(q["k"]), flat, minf(wide, 76.0)),
				"whole": func(v):
					v.alignment = BoxContainer.ALIGNMENT_CENTER
					v.add_child(Book.seal(str(q["k"]), flat, 96.0 if Shape.low() else 150.0))
					v.add_child(_gap(2))
					_name(v, I18n.sign_field(q, "n"), I18n.sign_field(q, "dn"))
					v.add_child(Book.ink(I18n.sign_rule(q, {}), 15 if Shape.low() else 18, UIKit.PAPER_INK, true))
					_say(v, I18n.sign_flavour(q, {}))})
	return out


func _marks() -> Array:
	var out: Array = []
	for mk: Dictionary in Content.marks + Content.relics:
		var id: String = Run.mark_id(mk)
		if Profile.knows(id) and out.find_custom(func(e): return e["id"] == id) < 0:
			out.append({"id": id,
				"small": func(wide): return _worn(mk, minf(wide, 76.0)),
				"whole": func(v):
					v.alignment = BoxContainer.ALIGNMENT_CENTER
					v.add_child(_worn(mk, 120.0 if Shape.low() else 190.0))
					v.add_child(_gap(2))
					_name(v, I18n.content(id, "n", str(mk.get("n", ""))), "")
					v.add_child(Book.ink(I18n.content(id, "text", str(mk.get("text", ""))), 15 if Shape.low() else 18, UIKit.PAPER_INK, true))})
	return out


func _worn(mk: Dictionary, side: float) -> Control:
	var t := Table.token(mk, side)
	t.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return t


## Whoever has sat down, which the settings that tell everything do not know.
func _people() -> Array:
	var out: Array = []
	for who: Dictionary in Content.sitters + [Content.boss]:
		if not Profile.has_done(Art.sitter_id(who)):
			continue
		var face := Art.sitter_texture(who)
		out.append({"id": Art.sitter_id(who),
			"small": func(wide): return _face(who, face, Vector2(minf(wide, 84.0), minf(wide, 84.0) * 1.3)),
			"whole": func(v):
				v.alignment = BoxContainer.ALIGNMENT_CENTER
				v.add_child(_face(who, face, Vector2(102, 132) if Shape.low() else Vector2(168, 218)))
				v.add_child(_gap(2))
				var work: Dictionary = Content.get_job(str(who.get("role", "")))
				_name(v, I18n.sitter_field(who, "name"), I18n.sitter_field(who, "role"))
				var rule := I18n.fill(I18n.job_text(str(who.get("role", "")), work), str(who.get("p", "they")))
				if rule != "":
					v.add_child(Book.ink(rule, 14 if Shape.low() else 16, UIKit.PAPER_INK, true))
				_say(v, I18n.sitter_field(who, "brings"))})
	return out


func _face(who: Dictionary, face: Texture2D, size: Vector2) -> Control:
	if face != null:
		return Book.picture(face, size, UIKit.sign_flat(str(who.get("el", ""))))
	# Somebody a pack brought without a picture is drawn by the game.
	var c := Book.picture(null, size, UIKit.sign_flat(str(who.get("el", ""))))
	var bust := UIKit.sitter_portrait(who, 0.4)
	bust.scale = Vector2.ONE * (size.x - 12.0) / UIKit.PORTRAIT_SLOT.x
	bust.position = Vector2(6, 6)
	c.add_child(bust)
	return c


## By the hour it was asked in, with the answers given and what each of them led to. That
## there was another one is not said.
func _answers() -> Array:
	var out: Array = []
	for e: Dictionary in Content.events:
		var id := "event/" + Art.slug(str(e.get("title", "")))
		var given: Array = range(e.get("opts", []).size()).filter(func(i):
			var one := "%s/%d" % [id, i]
			# An hour only a secret opens is not told by a setting.
			return Profile.has_done(one) if e.get("secret", false) else Profile.knows(one))
		if given.is_empty():
			continue
		var title := I18n.content(id, "title", str(e.get("title", "")))
		out.append({"id": id,
			"small": func(wide): return _line_of(title, wide),
			"whole": func(v):
				v.add_child(Book.heading(title, 18 if Shape.low() else 22))
				for i: int in given:
					_answer(v, id, e["opts"][i], i)})
	return out


func _answer(v: VBoxContainer, id: String, o: Dictionary, i: int) -> void:
	var at := "%s/opt%d" % [id, i]
	v.add_child(Book.ink(I18n.content(at, "kind", str(o.get("kind", ""))), 13, RED))
	if str(o.get("text", "")) != "":
		v.add_child(Book.ink(I18n.content(at, "text", str(o["text"])), 14))
	o = Run.resolve_named(o)
	var got: Array = []
	if o.has("card"):
		got.append(I18n.card_name(o["card"]))
	if o.has("mark"):
		got.append(I18n.content(Run.mark_id(o["mark"]), "n", str(o["mark"].get("n", ""))))
	var reward: Dictionary = o.get("reward", {})
	if reward.has("faith"):
		got.append(I18n.t("+%s faith") % reward["faith"])
	if reward.has("coin"):
		got.append(I18n.t("+%s centimes") % reward["coin"])
	if not got.is_empty():
		v.add_child(Book.by_hand(" · ".join(got), 15))
	v.add_child(_gap(4))


func _codes() -> Array:
	var out: Array = []
	for code: String in Minitel.directory():
		out.append({"id": "minitel/" + code,
			"small": func(_wide): return _small_code(code),
			"whole": func(v): _whole_code(v, code)})
	return out


func _small_code(code: String) -> Control:
	var row := UIKit.hbox(12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := Book.glass(["%s %s" % [Minitel.PREFIX, code]], 22, 5)
	g.custom_minimum_size.x = 190 * UIKit.text_scale
	row.add_child(g)
	return row


## Where it was written, and what it said once it had been dialled.
func _whole_code(v: VBoxContainer, code: String) -> void:
	var note := Minitel.note(code)
	if note != "":
		v.add_child(Book.by_hand(note, 17))
	var lines: Array = []
	if Minitel.entered().has(code):
		for page in Minitel.pages(code, Content.minitel_codes[code]):
			lines.append_array(page + [" "])
		lines.pop_back()
	else:
		lines = ["%s %s" % [Minitel.PREFIX, code]]
	var g := Book.glass(lines, 19, 14)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(g)


func _told() -> Array:
	var out: Array = []
	var pages := Secrets.pages()
	# The last one written is the first one wanted.
	pages.reverse()
	for p: Dictionary in pages:
		out.append({"id": "secret/" + p["id"], "secret": p["id"],
			"small": func(wide): return _first_words(p["clue"] if p["clue"] != "" else p["told"], wide, p["told"] != ""),
			"whole": func(v): _whole_secret(v, p)})
	return out


## The start of a page, on one line of it, with a sun against it once it is done.
func _first_words(text: String, wide: float, done: bool) -> Control:
	var row := UIKit.hbox(8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.custom_minimum_size.y = UIKit.FINGER - 8.0
	var mark := Control.new()
	mark.custom_minimum_size = Vector2(20, 20)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.draw.connect(func():
		if done:
			mark.draw_texture_rect(Art.ui_texture("sign-every"), Rect2(Vector2.ZERO, Vector2(20, 20)), false)
		else:
			mark.draw_circle(Vector2(10, 10), 3.0, Book.HAND, true, -1.0, true))
	row.add_child(mark)
	var l := UIKit.on_paper(UIKit.label(text, 15), Book.HAND)
	l.add_theme_font_override("font", UIKit.font("italic"))
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	# Where the drop of wax goes, while nobody has read it.
	row.add_child(_gap(0, 10))
	row.custom_minimum_size.x = wide - 20.0
	return row


func _whole_secret(v: VBoxContainer, p: Dictionary) -> void:
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var low := Shape.low()
	if p["clue"] != "":
		# Who said it, which is known to whoever heard it.
		var who: Dictionary = Content.get_sitter(str(Content.secrets[p["id"]].get("found", {}).get("sitter", "")))
		if not who.is_empty():
			var row := UIKit.hbox(12)
			row.add_child(_face(who, Art.sitter_texture(who), Vector2(44, 57) if low else Vector2(66, 86)))
			var name_ := Book.ink(I18n.sitter_field(who, "name"), 18 if low else 22)
			name_.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(name_)
			v.add_child(row)
		v.add_child(Book.by_hand(p["clue"], 16 if low else 20))
	if p["told"] != "":
		if p["clue"] != "":
			v.add_child(_gap(4 if low else 14))
		var sun := Control.new()
		sun.custom_minimum_size = Vector2(30, 30) if low else Vector2(44, 44)
		sun.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		sun.draw.connect(func(): sun.draw_texture_rect(Art.ui_texture("sign-every"), Rect2(Vector2.ZERO, sun.size), false))
		v.add_child(sun)
		v.add_child(Book.by_hand(p["told"], 16 if low else 20, 0.006))


func _line_of(text: String, wide: float) -> Control:
	var l := UIKit.on_paper(UIKit.label(text, 15), UIKit.PAPER_INK)
	l.custom_minimum_size = Vector2(wide - 20.0, UIKit.FINGER - 8.0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## What it is called, and under that, smaller, what it is.
func _name(v: VBoxContainer, name_: String, under: String) -> void:
	v.add_child(Book.ink(name_, 20 if Shape.low() else 26, UIKit.PAPER_INK, true))
	if under != "":
		v.add_child(Book.ink(under, 12, RED, true))


func _say(v: VBoxContainer, text: String, in_the_middle := true) -> void:
	if text == "":
		return
	var l := Book.ink(text, 14 if Shape.low() else 16, UIKit.PAPER_DIM, in_the_middle)
	l.add_theme_font_override("font", UIKit.font("italic"))
	v.add_child(l)


func _gap(high: float, wide: float = 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(wide, high)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


# ── the way out ─────────────────────────────────────────────────────────

func _back() -> void:
	Nav.notebook_return_scene = ""
	get_tree().change_scene_to_file(_return_scene)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		# First: going back takes this screen out of the tree, and it has no viewport after.
		get_viewport().set_input_as_handled()
		_back()
		return
	# The page that is read, from wherever the keys are.
	var by := int(event.is_action_pressed("ui_page_down", true)) - int(event.is_action_pressed("ui_page_up", true))
	if by != 0 and _right.get_child_count() > 0:
		(_right.get_child(0) as ScrollContainer).scroll_vertical += by * int(_right.size.y * 0.8)
		get_viewport().set_input_as_handled()
