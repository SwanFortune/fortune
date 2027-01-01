extends Control

## Loaded by path, not by `class_name` — a bare name does not resolve on a fresh
## clone. See autoload/Content.gd's header for why, and never change these back.
const RunHeader := preload("res://scenes/RunHeader.gd")
const UIKit := preload("res://scenes/UIKit.gd")
const Table := preload("res://scenes/Table.gd")


func _ready() -> void:
	# The door slides to the right of the words: somebody is knocking on it, and
	# it has to be seen being knocked on.
	var root := UIKit.root_control(Table.VIEW_DOOR, 0.17)
	add_child(root)
	var m := UIKit.margin(24)
	m.add_theme_constant_override("margin_top", 14)
	root.add_child(m)
	var v := UIKit.vbox(14)
	m.add_child(v)

	var st: Dictionary = Run.state
	v.add_child(RunHeader.build(self))
	v.add_child(UIKit.block("%s %d · %s" % [
		I18n.t("NIGHT"), int(st["night"]) + 1, I18n.t("Who knocks tonight?")
	], 20 if Shape.low() else 26, UIKit.INK))

	# THE AGENDA down the left, the hour's callers on the right. The night is
	# planned before it starts (Run.make_plan) so it can be READ before it
	# starts: what is already written in, what is happening now, and the shape
	# of what is still to come. See _agenda().
	var page := UIKit.hbox(20)
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(page)
	var book := UIKit.on_plate(_agenda(st), 14, 0.78)
	book.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	page.add_child(book)

	# WHO IS THERE, standing at the door, and under them the one you are looking at.
	# Every rule, job and quotation of all of them was on the screen at once: two hundred
	# words to read before letting anybody in.
	var middle := UIKit.vbox(6 if Shape.low() else 12)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_child(middle)
	# And stops short of the door.
	var doorway := Control.new()
	doorway.custom_minimum_size.x = DOORWAY
	doorway.visible = not Shape.low()
	doorway.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(doorway)
	var people := UIKit.hbox(8 if Shape.low() else 14)
	people.name = "People"
	middle.add_child(people)
	var opts: Array = st["options"]
	for i in opts.size():
		var tile := _at_the_door(opts[i], i)
		people.add_child(tile)
		# Each option arrives on a knock. The staggering is small on purpose:
		# this is a beat, not a cutscene, and it is over before someone who has
		# seen it forty times can be annoyed by it.
		UIKit.animate_in(tile, KNOCKS[mini(i, KNOCKS.size() - 1)] + 0.05)
	_plate = UIKit.plate(8 if Shape.low() else 14, 0.86)
	_plate.name = "About"
	middle.add_child(_plate)
	var told := UIKit.hbox(14)
	_plate.add_child(told)
	var go := UIKit.button("", func(): _choose(_at))
	go.name = "Go"
	go.size_flags_vertical = Control.SIZE_SHRINK_END
	go.custom_minimum_size.y = 40 if Shape.low() else 48
	UIKit.style_primary(go)
	told.add_child(go)
	if not opts.is_empty():
		_look_at(0)
	resized.connect(_room_again)
	# The night's options, not the run header above them — the header is chrome,
	# and landing on its DECK chip would make the first key press do nothing useful.
	UIKit.focus_first(people)
	_knock(root)


## Three raps on the door behind the screen: the sound, the leaf jumping in its
## frame, and more light under it each time. The rhythm accelerates slightly,
## the way a person's knuckles do.
##
## NOTHING WAITS FOR IT. The options are already there and already focused, so a
## player can choose during the first knock. An atmosphere beat that takes the
## game away from you is one you resent by the tenth night.
const KNOCKS := [0.00, 0.34, 0.60]

func _knock(root: Control) -> void:
	var room := root.find_child("Room", false, false)
	if room == null:
		return
	# Felt, not seen: the pattern is its own two knocks, and it plays whatever
	# the motion setting — see Feel.gd on why haptics do not follow it.
	Feel.play("knock")
	if UIKit.motion_off():
		# One knock, no rattle: the sound is not the animation, and turning
		# motion off should not make the door go quiet.
		Audio.play("knock")
		return
	# THE ROOM BY ITS ID, never by reference, all the way down.
	#
	# A lambda whose OWN OBJECT is freed is dropped silently and never runs. A
	# lambda that CAPTURES a freed Node is not: Godot nulls the capture, logs
	# "Lambda capture at index 0 was freed", and calls the body ANYWAY — so a
	# guard inside the body is too late. These knocks stay pending for six
	# tenths of a second after the map is torn down, which is long enough to
	# hit it on every single encounter.
	var id := room.get_instance_id()
	var rattle := func(v: float) -> void:
		if is_instance_id_valid(id):
			Table.set_knock(instance_from_id(id), v)
	for i in KNOCKS.size():
		UIKit.after(KNOCKS[i], func():
			if not is_instance_id_valid(id):
				return
			Audio.play("knock")
			var t := UIKit.bound_tween(instance_from_id(id))
			# Sharp in, slower out — a hit, then the door settling back.
			t.tween_method(rattle, 0.0, 1.0, UIKit.dur(0.03))
			t.tween_method(rattle, 1.0, 0.0, UIKit.dur(0.22)) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		)


## The night as a page in an appointment book: eight half-hours down the left,
## each either written in, happening now, or still to come.
##
## PAST hours name who came and how it went; FUTURE hours give the shape only —
## a name would give the night away. Built from Run.state's plan, which is
## decided at the start of the night for exactly this reason.
##
## An hour to come is what it holds, drawn: a person, a difficult one, a flask, a moon.
## It was a sentence for each, eight of them, and the page was the longest text on the
## screen. The words are on the hover, and the same marks stand by the names at the door.
const AGENDA_WIDTH := 168.0
## On a phone an hour is one line, so it is as wide as the longest of them.
const AGENDA_LOW := 172.0

## The room left on the right for the door to be a door in.
const DOORWAY := 236.0

## What a future hour promises, by what the plan says is on offer. Only the
## SHAPE — a name would give the night away, and the shape is what a plan is.
const PROMISE := {
	"boss": "THE MAYOR",
	"elite": "someone difficult",
	"shop": "the apothecary",
	"event": "an evening off",
	"secret": "an evening off",
	"sitter": "a caller",
}

## WHAT AN HOUR HOLDS, all of it. This named the single heaviest thing on offer
## — and every hour but the last also has somebody at the door, so an hour
## offering a caller AND the apothecary read as "the apothecary" and nothing
## else. Three of those in a row, which is an ordinary night, made the agenda
## look like a shopping list and hid the only thing the hour is really asking:
## whether to answer the door or spend the half hour on yourself.
##
## The Mayor is the exception and takes the hour alone — the last half hour of
## the third night offers nothing but him.
func _promise(offers: Array) -> String:
	if offers.has("boss"):
		return I18n.t(str(PROMISE["boss"]))
	var parts: Array[String] = []
	var callers := 0
	for o in offers:
		if str(o) == "sitter":
			callers += 1
	if callers == 1:
		parts.append(I18n.t(str(PROMISE["sitter"])))
	elif callers > 1:
		parts.append(I18n.t("%d callers") % callers)
	for key: String in ["elite", "shop", "secret", "event"]:
		if offers.has(key):
			var one := I18n.t(str(PROMISE[key]))
			if not parts.has(one):
				parts.append(one)
	return I18n.t(" · ").join(parts) if not parts.is_empty() else ""


## One line saying how the deck you are carrying answers to this caller's sign.
##
## Counted straight off the deck rather than through Rules: this is a plain "how
## many of these do I own". The chromatics, whose element is not fixed until
## they are played, are reported as UNFIXED rather than guessed — a screen that
## guesses is worse than one that says it does not know.
func _deck_against(q: Dictionary) -> String:
	var el := str(q.get("el", ""))
	if el == "":
		return ""
	var deck: Array = Run.state.get("deck", [])
	var match_count := 0
	var shifting := 0
	for c in deck:
		# A chromatic card has `el: null` AND `chroma: true`; a basic has
		# `el: null` and `neutral: true`. Both read as "no element" if you only
		# look at `el`, and they are opposites — one answers to every sign and
		# the other to none — so the flag is what is asked, not the field.
		if c.get("chroma", false):
			shifting += 1
		elif str(c.get("el", "")) == el:
			match_count += 1
	var word := I18n.element_field(el, "label")
	var line := I18n.t("your deck: %d of %d answer to %s") % [match_count, deck.size(), word]
	if shifting > 0:
		line += I18n.t(" (+%d that shift)") % shifting
	# The signs that turn their own element against you. Worth saying here,
	# because it inverts the number immediately to its left.
	match str(q.get("fx", "")) if Profile.knows(Run.sign_id(q)) else "":
		"halfown":
			line += I18n.t(" — and this sign halves them")
		"deadel":
			line += I18n.t(" — and this sign kills %s outright") % I18n.element_field(str(q.get("dead", "")), "label")
	return line


## An hour that is over, by the name it goes by in the player's language. The
## log keeps the English one, which is the key.
func _who_it_was(done: Dictionary) -> String:
	var name := str(done.get("name", ""))
	if name == "":
		return I18n.t("nobody")
	if str(done.get("kind", "")) != "break":
		return I18n.content("sitter/" + Art.slug(name), "name", name)
	if bool(done.get("shop", false)):
		return I18n.t("THE APOTHECARY")
	return I18n.content("event/" + Art.slug(str(done.get("title", ""))), "head", name)


func _agenda(st: Dictionary) -> Control:
	var plan: Array = st.get("plan", [])
	var log: Array = st.get("log", [])
	var now: int = int(st.get("step", 0))

	# Spaced, not flush: a promise long enough to wrap needs a gap under it or
	# the next hour reads as part of the same sentence.
	# The gap is in the row: a finger between two hours touched neither.
	var col := UIKit.vbox(0)
	col.custom_minimum_size.x = (AGENDA_LOW if Shape.low() else AGENDA_WIDTH) * UIKit.text_scale
	col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(UIKit.block(I18n.t("THE EVENING"), 11, UIKit.GOLD))

	for step in plan.size():
		var slot: Dictionary = plan[step]
		var row := UIKit.hbox(8)
		row.custom_minimum_size.y = (26 if Shape.low() else 34) * UIKit.text_scale + 6.0
		var past: bool = step < now
		var here: bool = step == now
		var hour := UIKit.label(str(slot.get("at", "")), 12,
			UIKit.GOLD if here else (UIKit.DIM if past else Color(UIKit.INK, 0.62)))
		hour.custom_minimum_size.x = 44 * UIKit.text_scale
		row.add_child(hour)

		if past:
			var done: Dictionary = log[step] if step < log.size() and typeof(log[step]) == TYPE_DICTIONARY else {}
			# An hour that has happened is not a plan any more, it is a
			# result — and the whole run is about which of them went home
			# whole, so that is what the page records.
			var tint: Color = {"mended": UIKit.GREEN, "left": UIKit.RED}.get(str(done.get("outcome", "")), UIKit.DIM)
			if Shape.low() and str(done.get("kind", "")) == "break":
				# The column is narrower than the word: APOTHICAIR, and an E under it.
				_says(row, _who_it_was(done))
				row.add_child(_mark_of("shop" if bool(done.get("shop", false)) else "event", 20, tint))
			else:
				var line := UIKit.block(_who_it_was(done), 12, tint)
				line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				if Shape.low():
					# One hour, one line: eight of two came down past the edge.
					line.autowrap_mode = TextServer.AUTOWRAP_OFF
					line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
					# Written out already, unless it was cut.
					if line.get_theme_font("font").get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, line.get_theme_font_size("font_size")).x > (AGENDA_LOW - 52.0) * UIKit.text_scale:
						_says(row, line.text)
				row.add_child(line)
		else:
			var offers: Array = slot.get("offers", [])
			_says(row, _promise(offers))
			if offers.has("boss"):
				# He takes the hour alone, and is worth his name.
				row.add_child(UIKit.label(_promise(offers), 12, UIKit.RED))
			else:
				for o in offers:
					row.add_child(_mark_of(str(o), 20, UIKit.GOLD if here else Color(UIKit.INK, 0.62)))
		col.add_child(row)
	return col


## What an hour's drawings are called, for a pointer that rests on them and for a finger,
## which cannot: its tap is answered as it leaves, every time and not only the first.
func _says(row: Control, words: String) -> void:
	row.tooltip_text = words
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.gui_input.connect(func(event: InputEvent):
		if Shape.by_touch and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			Tips.show_for(row))


## What an hour holds, as a mark: one of the "hour" icons.
func _mark_of(kind: String, px: int, tint: Color) -> Control:
	var out := TextureRect.new()
	out.texture = Icons.texture("hour", "event" if kind == "secret" else kind, px * 2, UIKit.RED.lightened(0.15) if kind in ["elite", "boss"] else tint)
	out.custom_minimum_size = Vector2(px, px) * UIKit.text_scale
	out.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	out.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return out


func _kind_of(o: Dictionary) -> String:
	if o["kind"] != "break":
		return str(o["kind"])
	return "shop" if str(o["rest"].get("kind", "")) == "SHOP" else "event"


var _plate: PanelContainer
var _at := -1
## Which asking for room this is: a later one stops those before it.
var _asked := 0

## One of them at the door: a face, a name, and how much there is to move.
##
## BEING ON ONE READS THEM, by the arrows or by the pointer, and pressing lets them in.
## A finger has neither, so its press reads and the button under them lets them in.
func _at_the_door(o: Dictionary, i: int) -> Control:
	var low := Shape.low()
	# Smaller when the words are larger: the two share one height.
	var crowd := minf(1.0, 3.6 / Run.state["options"].size())
	var size := UIKit.PORTRAIT_SLOT * crowd * (0.74 if low else 1.32) / maxf(1.0, UIKit.text_scale)
	var col := UIKit.vbox(2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := ""
	var under := ""
	if o["kind"] == "break":
		var stand := CenterContainer.new()
		stand.name = "Face"
		stand.custom_minimum_size = size
		stand.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stand.add_child(_mark_of(_kind_of(o), 44 if low else 80, UIKit.GOLD))
		col.add_child(stand)
		var rest: Dictionary = o["rest"]
		title = I18n.t("THE APOTHECARY") if _kind_of(o) == "shop" else I18n.content("event/" + Art.slug(str(rest.get("title", ""))), "head", str(rest.get("head", "EVENT")))
	else:
		var s: Dictionary = o["sitter"]
		var face := UIKit.sitter_portrait(s, 0.0, Art.sitter_texture(s))
		face.name = "Face"
		face.custom_minimum_size = size
		col.add_child(face)
		title = I18n.sitter_field(s, "name")
		under = I18n.t("composure %s") % s["max"]
	# As much wider as its words are larger, or a heading is four lines at the largest text.
	var wide := maxf(size.x + 24.0, 124.0 * (1.0 if low else maxf(1.0, UIKit.text_scale)))
	var name_ := UIKit.block(title, 13 if low else 16, UIKit.RED.lightened(0.2) if o["kind"] in ["elite", "boss"] else UIKit.INK)
	name_.name = "Who"
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# No word cut in two: L'ARRIÈRE-SALLE is wider than a phone's tile.
	while _longest_word(name_) > wide - 26.0 and name_.get_theme_font_size("font_size") > 8:
		name_.add_theme_font_size_override("font_size", name_.get_theme_font_size("font_size") - 1)
	col.add_child(name_)
	# On a phone it is said once, below.
	if under != "" and not low:
		var much := UIKit.label(under, 12, UIKit.DIM)
		much.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(much)
	var tile := UIKit.panel_button([col], func():
		if Shape.by_touch:
			_look_at(i)
		else:
			_choose(i))
	tile.size_flags_horizontal = Control.SIZE_FILL
	tile.custom_minimum_size.x = wide
	tile.focus_entered.connect(_look_at.bind(i))
	tile.mouse_entered.connect(_look_at.bind(i))
	return tile


static func _longest_word(l: Label) -> float:
	var longest := 0.0
	for word in l.text.split(" "):
		longest = maxf(longest, l.get_theme_font("font").get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x)
	return longest


func _look_at(i: int) -> void:
	if i == _at or _plate == null:
		return
	_at = i
	var o: Dictionary = Run.state["options"][i]
	# The words are changed and the button is not: it may be what the player is on.
	var row: HBoxContainer = _plate.get_child(0)
	if row.get_child_count() > 1:
		var old := row.get_child(0)
		row.remove_child(old)
		old.queue_free()
	var words := _about(o)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	row.move_child(words, 0)
	(row.get_child(1) as Button).text = I18n.t("TAKE THE HOUR") if o["kind"] == "break" else I18n.t("LET THEM IN")
	_make_room()


## What is not a rule makes room when the button under it would be pushed off the
## screen (an elite has three rules): the quotation, then the line on your deck, then
## some of the faces.
func _make_room() -> void:
	_asked += 1
	var this := _asked
	for spare in ["Brings", "Against", "Face"]:
		# A wrapped line only knows its height once it has been given a width.
		await get_tree().process_frame
		if not is_inside_tree() or this != _asked:
			return
		var over := _plate.get_global_rect().end.y - (get_viewport_rect().size.y - 10.0)
		if over <= 0.0:
			return
		if spare == "Face":
			for f: Control in find_children("Face", "Control", true, false):
				if not f.has_meta("whole"):
					f.set_meta("whole", f.custom_minimum_size)
				f.custom_minimum_size *= maxf(0.5, 1.0 - over / f.custom_minimum_size.y)
				# The moon of an hour off is a picture of a size of its own, inside.
				var moon := f.get_child(0) as Control if f is CenterContainer else null
				if moon != null:
					if not moon.has_meta("whole"):
						moon.set_meta("whole", moon.custom_minimum_size)
					moon.custom_minimum_size = moon.get_meta("whole") * minf(1.0, f.custom_minimum_size.y / (moon.get_meta("whole") as Vector2).y)
			return
		var l: Control = _plate.find_child(spare, true, false)
		if l != null:
			l.visible = false


## Another window is another height: what had gone comes back, and room is made again.
func _room_again() -> void:
	if _plate == null or _at < 0:
		return
	for spare in ["Brings", "Against"]:
		var l: Control = _plate.find_child(spare, true, false)
		if l != null:
			l.visible = true
	for f: Control in find_children("Face", "Control", true, false):
		if f.has_meta("whole"):
			f.custom_minimum_size = f.get_meta("whole")
			if f is CenterContainer and f.get_child(0).has_meta("whole"):
				(f.get_child(0) as Control).custom_minimum_size = f.get_child(0).get_meta("whole")
	_make_room()


## What there is to know about one of them before opening.
func _about(o: Dictionary) -> VBoxContainer:
	var low := Shape.low()
	var v := UIKit.vbox(4 if low else 8)
	# Takes a second line rather than pushing the page off the side.
	var head := HFlowContainer.new()
	head.add_theme_constant_override("h_separation", 8)
	head.add_child(_mark_of(_kind_of(o), 20, UIKit.GOLD))
	v.add_child(head)
	if o["kind"] == "break":
		# THE EVENT'S OWN WORDS, in the player's language, and the right ones: its
		# `body`, which is the situation (v23 ~2721), and not the `line` the choice
		# screen says once you are in the room.
		var rest: Dictionary = o["rest"]
		var rid := "event/" + Art.slug(str(rest.get("title", "")))
		if _kind_of(o) == "shop":
			head.add_child(UIKit.label(I18n.t("THE APOTHECARY"), 17, UIKit.GOLD))
			v.add_child(UIKit.block(I18n.content("shop", "title", str(rest.get("title", ""))), 14, UIKit.INK))
		else:
			head.add_child(UIKit.label(I18n.content(rid, "title", str(rest.get("title", ""))), 17, UIKit.INK))
			v.add_child(UIKit.block(I18n.content(rid, "body", str(rest.get("body", ""))), 13, UIKit.DIM))
		# WHAT IT COSTS, where it is chosen (Run.talk()).
		var cost := int(round(Run.talk_per_break() * 100.0))
		if cost > 0 and not bool(rest.get("secret", false)):
			v.add_child(UIKit.block(I18n.t("Whoever you leave outside will talk: +%s%% composure to move for everyone after.") % cost, 13, UIKit.RED.lightened(0.15)))
		return v

	var s: Dictionary = o["sitter"]
	var q: Dictionary = o["quirk"]
	var hard: bool = o["kind"] != "sitter"
	# Through I18n: these went to the screen as raw English, on a map
	# whose every other word was French.
	var tag := I18n.t("ELITE") + " — " if o["kind"] == "elite" else (I18n.t("THE MAYOR") + " — " if o["kind"] == "boss" else "")
	head.add_child(UIKit.label("%s%s" % [tag, I18n.sitter_field(s, "name")], 17 if low else 20, UIKit.RED.lightened(0.2) if hard else UIKit.INK))
	var met := Profile.knows(Run.sign_id(q))
	var job := UIKit.job_note(s, true)
	var facts := I18n.t("composure %s · %s readings") % [s["max"], Run.readings_for(s)]
	# Two signs in twelve put up a wall. "Denial 5" beside the other ten was a
	# number that did nothing. One is up from the start, the other comes in.
	match str(q.get("fx", "")) if met else "":
		"shield": facts += " " + I18n.t("· wall %s") % s["denial"]
		"tide": facts += " · " + I18n.t("wall up to %s") % s["denial"]
	var facts_l := UIKit.label(facts if job != null else "%s · %s" % [I18n.sitter_field(s, "role"), facts], 12, UIKit.DIM)
	facts_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(facts_l)
	# WHAT THEY BRING TO THE TABLE, set the way the reading sets it: the
	# sign, the job, and an elite's twist. The mechanic is on the row and
	# the writing is on the hover, out of the content's own two fields.
	# An elite's twist changes composure, denial, readings or hand size,
	# and was once applied with nothing said.
	var notes := UIKit.hbox(18)
	# A sign nobody has sat down with is only its name: what it does is found out at the
	# table, where it is written in full.
	notes.add_child(UIKit.sign_note(q, s, true) if met else UIKit.rule_note(I18n.sign_field(q, "n"),
		I18n.t("%s. You have never read for one.") % I18n.sign_field(q, "n"), "", UIKit.el_color(str(q.get("el", ""))), str(q.get("el", "")), true))
	# The sign says more than the job, and at the largest text it needs the lines.
	(notes.get_child(0) as Control).size_flags_stretch_ratio = 1.4 if UIKit.text_scale <= 1.0 else 2.2
	if job != null:
		notes.add_child(job)
	v.add_child(notes)
	var says := str(s.get("p", "they"))
	var tw: Dictionary = s.get("twist", {})
	var hard_of := UIKit.hbox(18)
	if tw.get("t", "") != "":
		hard_of.add_child(UIKit.rule_note(I18n.t("ELITE"), I18n.fill(I18n.twist_text(tw), says), "", UIKit.RED, "", true))
		(hard_of.get_child(0) as Control).size_flags_stretch_ratio = 1.4
	# WHY ANYBODY WOULD LET THEM IN, beside what they cost: it was only said once it was won.
	if o["kind"] == "elite" and _leaves_a_mark():
		var left := UIKit.rule_note(I18n.t("MARKS"), I18n.fill(I18n.t("{S} leave{es} you a mark, if you mend {o}."), says), I18n.t("it stays on your hands"), UIKit.GOLD, "", true)
		left.name = "Leaves"
		hard_of.add_child(left)
	if hard_of.get_child_count() > 0:
		v.add_child(hard_of)
	else:
		hard_of.free()
	# HOW YOUR DECK LINES UP, which is the actual question being asked and which the
	# screen made you answer from memory: a card of the sign's element is worth +2 on
	# every single play of it (Rules.simulate).
	# Neither line below is a rule: they go when there is no room for them.
	var room := not low and UIKit.text_scale <= 1.0
	if room:
		var against := UIKit.block(_deck_against(q), 12, UIKit.DIM)
		against.name = "Against"
		v.add_child(against)
	if room:
		var brings := UIKit.block(I18n.sitter_field(s, "brings"), 13, UIKit.DIM)
		brings.add_theme_font_override("font", UIKit.font("italic"))
		brings.name = "Brings"
		v.add_child(brings)
	return v


## Whether a difficult one leaves anything behind, by the same two things that decide it
## when they go home (Run.win()): not on the hardest weeks, and not with every one worn.
static func _leaves_a_mark() -> bool:
	return int(Run.level_fx().get("elite_bare", 0)) == 0 and Content.relics.any(func(r): return not Run._wears(r))


func _choose(i: int) -> void:
	Run.choose(i)
	Nav.goto_for_state()


func _unhandled_input(event: InputEvent) -> void:
	if RunHeader.handle_shortcut(event, self):
		get_viewport().set_input_as_handled()
