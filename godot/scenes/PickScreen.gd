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
const OFFER_WIDTH := 316.0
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
	if not low or str(pick.get("id", "")).begins_with("event/"):
		said.add_child(UIKit.block(_said(pick, "body"), 12 if low else 14, UIKit.INK))
	var plate := UIKit.on_plate(said, 8 if low else 14, 0.74)
	plate.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	v.add_child(plate)

	# SIDE BY SIDE, each standing under its own picture: a choice is a
	# comparison, and three rows down the page made the eye do it from memory.
	var opts: Array = pick.get("opts", [])
	var scroll := UIKit.scroll()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	var list := UIKit.hbox(16)
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	# Never wider between them than the screen, whatever the interface size.
	var room := (get_viewport_rect().size.x - 64.0) / maxf(1.0, opts.size()) - 16.0
	var wide := minf(OFFER_WIDTH * UIKit.text_scale, room)
	for i in opts.size():
		var one := _opt_button(opts[i], i)
		one.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		one.custom_minimum_size.x = wide
		# All as tall as the tallest: they are the same kind of thing.
		one.size_flags_vertical = Control.SIZE_FILL
		list.add_child(one)
		UIKit.animate_in(one, 0.07 * i)

	var foot := UIKit.hbox(14)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(foot)
	if low:
		# A FINGER'S FIRST PRESS LOOKS, and this takes it: one touch on the way to
		# reading what a thing does bought it.
		_go = UIKit.button(I18n.t("CHOOSE"), func(): _take(_on))
		_go.name = "Go"
		# What is outlined is what it takes: the first one that can be, to begin with.
		_on = opts.find_custom(func(o): return int(o.get("cost", 0)) <= int(Run.state["coin"]))
		_go.disabled = _on < 0
		_go.custom_minimum_size.x = 200 * UIKit.text_scale
		UIKit.style_primary(_go)
		foot.add_child(_go)
	if pick.get("skippable", false):
		var skip := UIKit.button(UIKit.tr_line(pick.get("skipLabel", "SKIP")), _skip)
		skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		skip.custom_minimum_size.x = (200 if low else 300) * UIKit.text_scale
		foot.add_child(skip)
	# The offers, not the run header above them. See Map.gd.
	UIKit.focus_first(list)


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
	pic.custom_minimum_size = Vector2(120, 170) * (0.55 if Shape.low() else 1.0)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pic


## A mark nobody has painted, where it will be worn: your hand with that and nothing else
## on it. The tile was a paragraph on a plank.
func _on_a_hand(mk: Dictionary) -> Control:
	var tall := 170.0 * (0.62 if Shape.low() else 1.0)
	var box := Control.new()
	box.name = "OnAHand"
	box.clip_contents = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.custom_minimum_size = Vector2(tall * 1.05, tall)
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var hands: Control = Table.hands([mk])
	# Wide enough for the other one to stand outside the box.
	hands.size = Vector2(tall * 3.2, tall)
	hands.position.x = box.custom_minimum_size.x * 0.5 - Table.hand_bases(hands.size, Callable(), 1.0)[0].x
	box.add_child(hands)
	return box


func _press(i: int) -> void:
	if _go == null or not Shape.by_touch:
		_take(i)
		return
	_on = i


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


func _opt_button(o: Dictionary, i: int) -> Control:
	# An option may name its card or mark rather than carry a copy — see
	# Run.resolve_named(). Resolved HERE as well as in take_pick() so the row a
	# player reads and the thing they get are the same object; a named card
	# rendered through the "neither a card nor a mark" branch below would show
	# its own name as flavour text and no rules at all.
	o = Run.resolve_named(o)
	var lines: Array = []
	var cost := int(o.get("cost", 0))
	var afford := cost <= int(Run.state["coin"])
	var tooltip := ""
	# The card itself, big, where it is chosen: what you are deciding to hold
	# for the rest of the run.
	var top: Control = null

	if o.has("card"):
		var c: Dictionary = o["card"]
		lines.append([_opt_said(o, i, "kind"), 11, UIKit.GOLD])
		# Not its price: that is on the corners of the face standing above, at
		# half again the size it has in the hand.
		lines.append([UIKit.card_text(c), 14, UIKit.INK])
		top = UIKit.big_card(c, CARD_ZOOM if not Shape.low() else 0.8, afford)
		if c.get("fl", "") != "" and not Shape.low():
			lines.append([I18n.card_flavor(c), 11, UIKit.DIM])
		tooltip = UIKit.card_keyword_tooltip(c)
	elif o.has("mark"):
		var mk: Dictionary = o["mark"]
		lines.append([_opt_said(o, i, "kind"), 11, UIKit.GOLD])
		lines.append([I18n.content("mark/" + Art.slug(str(mk.get("n",""))), "n", str(mk.get("n",""))), 16, UIKit.INK])
		lines.append([I18n.content("mark/" + Art.slug(str(mk.get("n",""))), "text", str(mk.get("text",""))), 14, UIKit.INK])
		top = _picture(Art.mark_texture(str(mk.get("n", ""))))
		if top == null:
			top = _on_a_hand(mk)
	else:
		lines.append([_opt_said(o, i, "kind"), 11, UIKit.GOLD])
		lines.append([_opt_said(o, i, "name"), 20, UIKit.INK])
		lines.append([_opt_said(o, i, "text"), 14, UIKit.INK])
		if o.get("burn", false):
			top = _picture(Art.prop_texture("ash"))

	# An option handing over a card or a mark may still have SOMETHING TO SAY
	# about it, and the events lean on that line. The branches above print the
	# card or the mark, not the option, so without this those words are lost.
	if (o.has("card") or o.has("mark")) and str(o.get("text", "")) != "":
		lines.append([_opt_said(o, i, "text"), 11, UIKit.DIM])

	# WHAT IT COSTS AND WHAT IT GIVES, right under what it is: it was the last line, in
	# the smallest letters, and on a phone it was below the edge.
	var sums: Array = []
	if cost > 0:
		sums.append([I18n.t("%s centimes") % cost, 16, UIKit.GOLD if afford else UIKit.RED.lightened(0.15)])
	var reward: Dictionary = o.get("reward", {})
	if reward.has("faith"):
		sums.append([I18n.t("+%s faith") % reward["faith"], 16, UIKit.GREEN.lightened(0.2)])
	if reward.has("coin"):
		sums.append([I18n.t("+%s centimes") % reward["coin"], 16, UIKit.GREEN.lightened(0.2)])
	for k in sums.size():
		lines.insert((1 if o.has("card") else 2) + k, sums[k])

	var made := UIKit.offer(lines, _press.bind(i), afford, tooltip, top)
	made.focus_entered.connect(func(): _on = i)
	return made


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


func _unhandled_input(event: InputEvent) -> void:
	if RunHeader.handle_shortcut(event, self):
		get_viewport().set_input_as_handled()
