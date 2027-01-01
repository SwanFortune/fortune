## Generic "choose one of several options" screen — covers the gift (start of
## run), reward (after winning a reading), shop (apothecary), and event (back
## room) states, matching how the source unifies all four under one `pick`
## state shape (see Component.buildGift/buildReward/buildShop/buildEvent).
extends Control

## Loaded by path, not by `class_name` — a bare name does not resolve on a fresh
## clone. See autoload/Content.gd's header for why, and never change these back.
const RunHeader := preload("res://scenes/RunHeader.gd")
const Table := preload("res://scenes/Table.gd")
const UIKit := preload("res://scenes/UIKit.gd")


## How wide one offer stands, and the line that introduces them.
const OFFER_WIDTH := 250.0
const TOLD_WIDTH := 860.0
const SAID_WIDTH := 660.0
const CARD_ZOOM := 1.5


func _ready() -> void:
	var pick: Dictionary = Run.state["pick"]

	var root := UIKit.root_control()
	add_child(root)
	var m := UIKit.margin(24)
	m.add_theme_constant_override("margin_top", 14)
	root.add_child(m)
	var v := UIKit.vbox(10)
	m.add_child(v)

	v.add_child(RunHeader.build(self))
	var low := Shape.low()
	var said := UIKit.vbox(2)
	said.custom_minimum_size.x = UIKit.fit(SAID_WIDTH * UIKit.text_scale, 58)
	# A phone keeps the line that says where you are, and the room for the choice.
	if pick.get("head", "") != "" and not low:
		said.add_child(UIKit.block(_said(pick, "head"), 13, UIKit.GOLD))
	said.add_child(UIKit.block(_said(pick, "title"), 18 if low else 26, UIKit.INK))
	if str(pick.get("body", "")) != "" and pick.get("kind", "") != "after" and (not low or str(pick.get("id", "")).begins_with("event/")):
		said.add_child(UIKit.block(_said(pick, "body"), 14, UIKit.INK))
	var plate := UIKit.on_plate(said, 8 if low else 14, 0.74)
	plate.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_air(plate)
	v.add_child(plate)

	match str(pick.get("kind", "")):
		"burn":
			_which_burns(pick, v)
			return
		"after":
			_what_came_of_it(pick, v)
			return

	# SIDE BY SIDE, each a picture, a name and a price, and the words of the one you are
	# on under all of them, with the button that takes it: the same as at the door. Each
	# used to carry its own, and on a phone the third of them was cut.
	var opts: Array = pick.get("opts", [])
	var scroll := UIKit.scroll()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	# In the middle of the table: two answers with nothing drawn on them hung from the
	# question, over an empty cloth.
	var middle := UIKit.vbox(0)
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(middle)
	var list := UIKit.hbox(12 if low else 18)
	list.name = "Offers"
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_child(UIKit.for_mounts(list))
	# Never wider between them than the screen, whatever the interface size.
	var asked: bool = pick.get("kind", "") == "rest"
	var room := (get_viewport_rect().size.x - 64.0) / maxf(1.0, opts.size()) - 18.0
	var wide := minf((316.0 if asked else (212.0 if low else OFFER_WIDTH)) * UIKit.text_scale, room)
	# WHAT EACH OF THEM SAYS, one over the other in one place, which is as tall as the
	# longest: the offers would have moved under the pointer that was reading them.
	_told = MarginContainer.new()
	_told.name = "Told"
	_told.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_told.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in opts.size():
		var words := UIKit.vbox(2)
		_told.add_child(words)
		var one := _opt_button(opts[i], i, words)
		one.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		one.custom_minimum_size.x = wide
		# All as tall as the tallest: they are the same kind of thing.
		one.size_flags_vertical = Control.SIZE_FILL
		list.add_child(one)
		_tiles.append(one)
		_able.append(_can(opts[i]))
		UIKit.animate_in(one, 0.07 * i)

	# LOOKING, THEN A BUTTON, whatever is in the hand: one click on the way to reading what
	# a thing does bought it. Whoever knows what they want clicks twice, or presses Enter.
	_go = UIKit.button(I18n.t("CHOOSE"), func(): _take(_on))
	_go.name = "Go"
	var acts := _the_buttons(UIKit.tr_line(pick.get("skipLabel", "SKIP")) if pick.get("skippable", false) else "")
	if asked:
		# An answer has nothing under it: what it leads to is told once it is given.
		v.add_child(_told)
		_told.visible = false
		v.add_child(acts)
	else:
		v.add_child(_under(_told, acts))
	_make_room(scroll, middle)
	# What is outlined is what it takes: the first one that can be, to begin with.
	_look_at(maxi(0, opts.find_custom(func(o): return _can(o))))
	# The offers, not the run header above them. See Map.gd.
	if not _tiles.is_empty():
		UIKit.focus_first(_tiles[_on])
	else:
		UIKit.focus_first(self)


## Taking it, and beside it leaving it, when it can be left.
func _the_buttons(skip: String) -> Control:
	var low := Shape.low()
	var acts := UIKit.hbox(12)
	acts.alignment = BoxContainer.ALIGNMENT_CENTER
	UIKit.style_primary(_go)
	acts.add_child(_go)
	if skip != "":
		acts.add_child(UIKit.button(skip, _skip))
	for b: Control in acts.get_children():
		b.custom_minimum_size = Vector2(180 if low else 220, 40 if low else 46) * UIKit.text_scale
	return acts


## The plate under a choice: what the one you are on says, and what can be done about it.
## Beside each other on a phone, where under each other they took a row from the offers.
func _under(says: Control, acts: Control) -> Control:
	var low := Shape.low()
	var foot := BoxContainer.new()
	foot.vertical = not low
	foot.add_theme_constant_override("separation", 14 if low else 10)
	foot.custom_minimum_size.x = 0.0 if low else TOLD_WIDTH * UIKit.text_scale
	foot.add_child(says)
	foot.add_child(acts)
	says.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	acts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var plate := UIKit.on_plate(foot, 8 if low else 14, 0.86)
	plate.name = "About"
	_air(plate)
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL if low else Control.SIZE_SHRINK_CENTER
	return plate


## THE PICTURES GIVE WAY when a line more of words, or larger ones, would put a price under
## the edge: nothing on this screen is worth scrolling for.
func _make_room(scroll: Control, middle: Control) -> void:
	# A wrapped line only knows its height once it has been given a width.
	for i in 2:
		await get_tree().process_frame
		if not is_inside_tree():
			return
	var over := middle.get_combined_minimum_size().y - scroll.size.y
	var stands: Array = find_children("Stand", "Control", true, false)
	if over <= 0.0 or stands.is_empty():
		return
	for s: Control in stands:
		var k := maxf(0.5, 1.0 - (over + 1.0) / s.custom_minimum_size.y)
		(s.get_child(0) as Control).scale = Vector2(k, k)
		s.custom_minimum_size *= k


## `top` in a box of its own that can be made smaller with it.
static func _stand(top: Control) -> Control:
	var s := Control.new()
	s.name = "Stand"
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.custom_minimum_size = top.custom_minimum_size
	s.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	s.add_child(top)
	top.size = top.custom_minimum_size
	return s


## Off the second rule at the sides, where a plate is low and its words begin at the edge.
static func _air(plate: Control) -> void:
	var box: StyleBoxFlat = plate.get_theme_stylebox("panel")
	box.content_margin_left = maxf(box.content_margin_left, 15.0)
	box.content_margin_right = maxf(box.content_margin_right, 15.0)


## What is offered, and what each of them says, in the same order.
var _tiles: Array[Control] = []
## Which of them can be paid for. Kept: the highlight leaves a thing after it has been taken.
var _able: Array[bool] = []
var _told: MarginContainer


static func _can(o: Dictionary) -> bool:
	return int(o.get("cost", 0)) <= int(Run.state["coin"])


## The offer at `i` is the one the button takes, and stays outlined when the highlight
## goes to the button.
func _look_at(i: int) -> void:
	_on = i
	_tell(i)
	_go.disabled = i < 0 or i >= _able.size() or not _able[i]
	for k in _tiles.size():
		var edge: StyleBoxFlat = _tiles[k].get_theme_stylebox("panel")
		edge.border_color = UIKit.FOCUS if k == i else Color(UIKit.GOLD, 0.45)
		edge.set_border_width_all(4 if k == i else 2)
		_tiles[k].modulate = Color.WHITE if k == i else Color(0.80, 0.77, 0.80)
		_tiles[k].queue_redraw()


## The words of the offer at `i`. A pointer passing over one reads it and does not choose it.
func _tell(i: int) -> void:
	for k in _told.get_child_count():
		(_told.get_child(k) as Control).self_modulate.a = 1.0
		(_told.get_child(k) as Control).modulate.a = 1.0 if k == i else 0.0


## THE WHOLE DECK ON THE TABLE, to choose what goes in the fire. Being on a card says what
## it does; pressing it holds it out, and the button burns it: there is no taking it back.
func _which_burns(pick: Dictionary, v: VBoxContainer) -> void:
	var opts: Array = pick["opts"]
	var low := Shape.low()
	var rule := UIKit.block("", 16, UIKit.INK)
	rule.name = "Rule"
	rule.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if low else HORIZONTAL_ALIGNMENT_CENTER
	rule.custom_minimum_size.y = 24 * UIKit.text_scale
	if pick.has("what") and not low:
		var plate: Control = v.get_child(1).get_child(0)
		for said in [["name", UIKit.GOLD], ["text", UIKit.INK]]:
			plate.add_child(UIKit.block(I18n.content("%s/opt%d" % [pick["of"], int(pick["took"])], said[0], str(pick["what"].get(said[0], ""))), 14, said[1]))
	var scroll := UIKit.scroll()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	var fan := HFlowContainer.new()
	fan.name = "Deck"
	fan.alignment = FlowContainer.ALIGNMENT_CENTER
	fan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fan.add_theme_constant_override("h_separation", 10)
	fan.add_theme_constant_override("v_separation", 10)
	scroll.add_child(UIKit.for_mounts(fan))
	_go = UIKit.button(I18n.t("BURN IT"), func(): _burn(fan))
	_go.name = "Go"
	_go.disabled = true
	for i in opts.size():
		var face := UIKit.small_card(opts[i]["card"], _hold_out.bind(i, fan), 1.0 if not low else 0.76 if opts.size() <= 12 else 0.66)
		face.set_meta("tip_off", true)
		var says := str(face.get_meta("line", "")).replace("\n", " ")
		for on: String in ["mouse_entered", "focus_entered"]:
			face.connect(on, func(): rule.text = says)
		face.focus_entered.connect(_over_the_rest.bind(face, fan))
		face.mouse_entered.connect(_over_the_rest.bind(face, fan))
		fan.add_child(face)
	var fit := _fit_the_deck.bind(fan, scroll)
	scroll.resized.connect(fit)
	fit.call_deferred()
	# The same plate as under every other choice: what it does, and the button.
	v.add_child(_under(rule, _the_buttons(UIKit.tr_line(pick["skipLabel"]))))
	UIKit.focus_first(fan)


## THE WHOLE DECK IN SIGHT. In as many rows as there is height for, the cards of a row
## closing over each other when they must: on a phone the second row was under the edge.
func _fit_the_deck(fan: Control, scroll: Control) -> void:
	if not is_instance_valid(fan) or fan.get_child_count() < 2:
		return
	var one: Vector2 = (fan.get_child(0) as Control).get_combined_minimum_size()
	for face: Control in fan.get_children():
		one = one.max(face.get_combined_minimum_size())
	var n := fan.get_child_count()
	# Less the bar, which would take its width the moment a row did not fit.
	var inside := scroll.size - Vector2.ONE * (UIKit.MOUNT + 1.0) * 2.0 - Vector2(12, 0)
	var rows := clampi(int((inside.y + 10.0) / (one.y + 10.0)), 1, n)
	var each := ceili(float(n) / rows)
	var gap := 10.0
	if each > 1 and each * (one.x + gap) - gap > inside.x:
		# A third of each at the least: past that it is a deck nobody can look through,
		# and it goes on below.
		gap = maxf(floorf((inside.x - 1.0 - each * one.x) / (each - 1)), -one.x * 0.66)
	fan.add_theme_constant_override("h_separation", int(gap))
	for face in fan.get_children():
		UIKit.pack_figures(face, gap < 0.0)


## The card being looked at, whole.
func _over_the_rest(face: Control, fan: Control) -> void:
	for other: Control in fan.get_children():
		other.z_index = 1 if other == face else 0


func _hold_out(i: int, fan: Control) -> void:
	if _burning:
		return
	_on = i
	_go.disabled = false
	for k in fan.get_child_count():
		(fan.get_child(k) as Control).modulate = Color.WHITE if k == i else Color(0.5, 0.47, 0.45)
	_go.grab_focus()


func _burn(fan: Control) -> void:
	if _on < 0 or _burning:
		return
	_burning = true
	_go.disabled = true
	var face: Control = fan.get_child(_on)
	var fire := {"how": "burn", "becomes": "ash", "haptic": "thud"}
	Feel.become(face, fire, face.get_global_rect().get_center() - Vector2(0, 60))
	face.modulate.a = 0.0
	# On a clock of this screen's own, which dies with it.
	var t := create_tween()
	t.tween_interval(Feel.arrival_of(fire) + 0.01)
	t.tween_callback(_take.bind(_on))


## THE ANSWER HAS BEEN GIVEN, and this is what came of it.
func _what_came_of_it(pick: Dictionary, v: VBoxContainer) -> void:
	var o: Dictionary = Run.resolve_named(pick["what"])
	var i := int(pick["took"])
	var low := Shape.low()
	var middle := CenterContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(middle)
	var page := UIKit.vbox(8 if low else 12)
	page.name = "After"
	page.custom_minimum_size.x = UIKit.fit(560.0 * UIKit.text_scale, 58)
	if o.has("card"):
		page.add_child(UIKit.big_card(o["card"], 0.8 if low else CARD_ZOOM))
		# Given a second one of a card you have said, you know what you were given.
		if Profile.knows_card(o["card"]):
			page.add_child(UIKit.block(UIKit.card_text(o["card"]), 14, UIKit.DIM))
	elif o.has("mark"):
		var worn := _picture(Art.mark_texture(str(o["mark"].get("n", ""))))
		page.add_child(worn if worn != null else _on_a_hand(o["mark"]))
	page.add_child(UIKit.block(_opt_said(o, i, "name"), 20 if low else 24, UIKit.GOLD))
	page.add_child(UIKit.block(_opt_said(o, i, "text"), 15 if low else 17, UIKit.INK))
	if o.has("mark"):
		var id := "mark/" + Art.slug(str(o["mark"].get("n", "")))
		page.add_child(UIKit.block("%s — %s" % [I18n.content(id, "n", str(o["mark"]["n"])), I18n.content(id, "text", str(o["mark"].get("text", "")))], 15, UIKit.INK))
	for sum in _sums(o):
		page.add_child(UIKit.block(sum[0], 20, sum[2]))
	for l in page.get_children():
		if l is Label:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(UIKit.on_plate(page, 14 if low else 22, 0.8))
	UIKit.animate_in(page, 0.0)
	var foot := UIKit.hbox(14)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(foot)
	var on := UIKit.button(UIKit.tr_line(pick["skipLabel"]), _skip)
	on.custom_minimum_size.x = 260 * UIKit.text_scale
	UIKit.style_primary(on)
	foot.add_child(on)
	UIKit.focus_first(foot)


## What an option gives, as lines.
func _sums(o: Dictionary) -> Array:
	var out: Array = []
	var reward: Dictionary = o.get("reward", {})
	if reward.has("faith"):
		out.append([I18n.t("+%s faith") % reward["faith"], 16, UIKit.GREEN.lightened(0.2)])
	if reward.has("coin"):
		out.append([I18n.t("+%s centimes") % reward["coin"], 16, UIKit.GREEN.lightened(0.2)])
	return out


var _burning := false
var _go: Button = null
var _on := -1


## A thing that is not a card, standing where the cards' faces stand.
func _picture(tex: Texture2D) -> Control:
	if tex == null:
		return null
	var pic := TextureRect.new()
	pic.texture = tex
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(150, 170) * (0.66 if Shape.low() else 1.0)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pic


## A mark nobody has painted, where it will be worn: your hand with that and nothing else
## on it. The tile was a paragraph on a plank.
func _on_a_hand(mk: Dictionary) -> Control:
	var tall := 170.0 * (0.66 if Shape.low() else 1.0)
	var box := Control.new()
	box.name = "OnAHand"
	box.clip_contents = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.custom_minimum_size = Vector2(tall * 1.05, tall)
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var hands: Control = Table.hands([mk])
	# Wide enough for the other one to stand outside the box.
	hands.size = Vector2(tall * 3.2, tall)
	# A hand reaches further on its thumb's side than on the other.
	hands.position.x = box.custom_minimum_size.x * 0.5 - tall * 0.10 - Table.hand_bases(hands.size, Callable(), 1.0)[0].x
	box.add_child(hands)
	return box


func _press(i: int) -> void:
	_look_at(i)
	if not Shape.by_touch and not _go.disabled:
		_take(i)


## One of the pick's three lines, in the player's language.
##
## TWO SCHEMES, and using the wrong one is silent. Interface strings are keyed
## by their own English text (I18n.t → ui/…); CONTENT is keyed by slug
## (event/your-own-chair-for-once/line). The gift and the reward are chrome this
## file writes, so they are the first kind. The events and the apothecary are
## somebody's writing in a data file, so they are the second — and they were
## being looked up as the first. Every word of all twelve events had been
## translated into French and was shown to nobody, because ui/"Your own chair,
## for once" exists for no locale and the fallback is the English.
##
## Which content field feeds which line is carried by the pick itself (`i18n`),
## because it is not one-to-one: the heading of the apothecary is the shop's
## `line`, and the sentence under an event's title is the event's `line` while
## its `body` belongs to the map row.
func _said(pick: Dictionary, slot: String) -> String:
	var english := str(pick.get(slot, ""))
	var id := str(pick.get("id", ""))
	if id == "":
		return I18n.t(english)
	var field := str(pick.get("i18n", {}).get(slot, slot))
	return I18n.content(id, field, english)


## The same, for one option's line. Options are addressed by their position in
## the event — opt0/kind, opt0/name, opt0/text — which is the scheme the locale
## template writes them under.
func _opt_said(o: Dictionary, i: int, field: String) -> String:
	# Run.gd's own words (see its header): a key, or [key, what goes in it].
	if o.get(field) is Array:
		return UIKit.tr_line(o[field])
	var english := str(o.get(field, ""))
	if english == "":
		return ""
	var id := str(Run.state["pick"].get("id", ""))
	# THE APOTHECARY'S SHELF is not an event's list of options: what is on it is
	# rolled, and only the grate at the end of it is written in shop.json.
	if id == "shop":
		return I18n.content("shop", "burn_" + field, english) if field != "kind" else I18n.t(english)
	if id == "":
		return I18n.t(english)
	return I18n.content("%s/opt%d" % [id, i], field, english)


## One offer: what it looks like, what it is called and what it costs. What there is to
## read about it goes into `told`.
func _opt_button(o: Dictionary, i: int, told: VBoxContainer) -> Control:
	# An option may name its card or mark rather than carry a copy — see
	# Run.resolve_named(). Resolved HERE as well as in take_pick() so the row a
	# player reads and the thing they get are the same object; a named card
	# rendered through the "neither a card nor a mark" branch below would show
	# its own name as flavour text and no rules at all.
	o = Run.resolve_named(o)
	var low := Shape.low()
	var on_it: Array = []
	var about: Array = []
	var cost := int(o.get("cost", 0))
	var afford := _can(o)
	# The card itself, big, where it is chosen: what you are deciding to hold
	# for the rest of the run.
	var top: Control = null

	# IN THE BACK ROOM YOU ANSWER FIRST. What an answer leads to is not written on it; one
	# you have given before, in any run, says what it gave you.
	var pick: Dictionary = Run.state["pick"]
	var asked: bool = pick.get("kind", "") == "rest"
	if asked:
		var before := Profile.knows(Run.answer_id(pick, i))
		on_it.append([_opt_said(o, i, "kind"), 20, UIKit.INK])
		if before and o.has("card"):
			on_it.append([I18n.card_name(o["card"]), 14, UIKit.GOLD])
		elif before and o.has("mark"):
			on_it.append([I18n.content("mark/" + Art.slug(str(o["mark"]["n"])), "n", str(o["mark"]["n"])), 14, UIKit.GOLD])
	elif o.has("card"):
		var c: Dictionary = o["card"]
		# Not its price: that is on the corners of the face standing above, at
		# half again the size it has in the hand.
		# One nobody has said has a "?" on its corner, and its own line to go by.
		var known := Profile.knows_card(c)
		about.append([_opt_said(o, i, "kind"), 11, UIKit.GOLD])
		if known:
			about.append([UIKit.card_text(c), 15 if low else 16, UIKit.INK])
		top = UIKit.big_card(c, _zoom(), afford)
		# The plate says what the card does: its own tip said it again, over the question.
		top.tooltip_text = ""
		top.remove_meta("tip")
		# A phone has room for one of the two, and a card with no rule had neither: an empty plate.
		if c.get("fl", "") != "" and (not known or not low or UIKit.card_text(c) == ""):
			about.append([I18n.card_flavor(c), 13 if known else (15 if low else 16), UIKit.DIM if known else UIKit.INK])
		# What its words mean, under what it does: as a tip it lay on the question.
		if not low:
			for p in UIKit.card_keyword_tooltip(c).split("\n\n", false):
				about.append([p, 13, UIKit.DIM])
	elif o.has("mark"):
		var mk: Dictionary = o["mark"]
		var id := "mark/" + Art.slug(str(mk.get("n", "")))
		on_it.append([I18n.content(id, "n", str(mk.get("n", ""))), 15 if low else 16, UIKit.INK])
		about.append([_opt_said(o, i, "kind"), 11, UIKit.GOLD])
		about.append([I18n.content(id, "text", str(mk.get("text", ""))) if Profile.knows(Run.mark_id(mk))
			else I18n.t("You have never worn it."), 15 if low else 16, UIKit.INK])
		top = _picture(Art.mark_texture(str(mk.get("n", ""))))
		if top == null:
			top = _on_a_hand(mk)
	else:
		on_it.append([_opt_said(o, i, "name"), 15 if low else 16, UIKit.INK])
		about.append([_opt_said(o, i, "kind"), 11, UIKit.GOLD])
		about.append([_opt_said(o, i, "text"), 15 if low else 16, UIKit.INK])
		if o.get("burn", false):
			top = _picture(Art.prop_texture("ash"))

	# An option handing over a card or a mark may still have SOMETHING TO SAY
	# about it, and the events lean on that line. The branches above print the
	# card or the mark, not the option, so without this those words are lost.
	if not asked and (o.has("card") or o.has("mark")) and str(o.get("text", "")) != "":
		about.append([_opt_said(o, i, "text"), 13, UIKit.DIM])

	# WHAT IT COSTS AND WHAT IT GIVES, on the thing itself: it is what they are compared by.
	if cost > 0:
		on_it.append([I18n.t("%s centimes") % cost, 17, UIKit.GOLD if afford else UIKit.RED.lightened(0.15)])
	if not asked or Profile.knows(Run.answer_id(pick, i)):
		on_it.append_array(_sums(o))

	for line in about:
		if str(line[0]).strip_edges() == "":
			continue
		var l := UIKit.block(line[0], line[1], line[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if low else HORIZONTAL_ALIGNMENT_CENTER
		told.add_child(l)

	# What is out of reach can be looked at too: a finger had no way to read it.
	var made := UIKit.offer(on_it, _press.bind(i), true, "", _stand(top) if top != null else null)
	made.set_meta("two_clicks", true)
	# A finger cannot point without pressing, and it pressed to read the plate.
	if Shape.by_touch:
		made.set_meta("tip_off", true)
	made.focus_entered.connect(_look_at.bind(i))
	made.focus_exited.connect(func(): _look_at(_on))
	made.mouse_entered.connect(_tell.bind(i))
	made.mouse_exited.connect(func(): _look_at(_on))
	return made


## How big the cards stand: as big as leaves room under them for the words.
func _zoom() -> float:
	return (0.90 if Shape.low() else CARD_ZOOM) / maxf(1.0, UIKit.text_scale)


func _take(i: int) -> void:
	# Only when it actually costs something — a free reward is not a purchase,
	# and playing the coin sound for one would be a small lie.
	if int(Run.state["pick"].get("opts", [])[i].get("cost", 0)) > 0:
		Audio.play("coin")
		var focused := get_viewport().gui_get_focus_owner()
		Feel.play("coin", focused if focused != null and is_ancestor_of(focused) else null)
	Run.take_pick(i)
	Nav.goto_for_state()


func _skip() -> void:
	Run.skip_pick()
	Nav.goto_for_state()


## Whether nothing is being chosen, and a code found may be shown (Slips.gd).
func quiet() -> bool:
	return str(Run.state.get("pick", {}).get("kind", "")) == "after"


func _unhandled_input(event: InputEvent) -> void:
	if RunHeader.handle_shortcut(event, self):
		get_viewport().set_input_as_handled()
