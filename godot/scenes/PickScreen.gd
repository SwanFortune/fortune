## Generic "choose one of several options" screen — covers the gift (start of
## run), reward (after winning a reading), shop (apothecary), and event (back
## room) states, matching how the source unifies all four under one `pick`
## state shape (see Component.buildGift/buildReward/buildShop/buildEvent).
extends Control

## Loaded by path, not by `class_name` — a bare name does not resolve on a fresh
## clone. See autoload/Content.gd's header for why, and never change these back.
const RunHeader := preload("res://scenes/RunHeader.gd")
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
	var said := UIKit.vbox(2)
	said.custom_minimum_size.x = UIKit.fit(SAID_WIDTH * UIKit.text_scale, 58)
	if pick.get("head", "") != "":
		said.add_child(UIKit.block(_said(pick, "head"), 13, UIKit.GOLD))
	said.add_child(UIKit.block(_said(pick, "title"), 26, UIKit.INK))
	said.add_child(UIKit.block(_said(pick, "body"), 14, UIKit.INK))
	var plate := UIKit.on_plate(said, 14, 0.74)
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
		one.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		list.add_child(one)
		UIKit.animate_in(one, 0.07 * i)

	if pick.get("skippable", false):
		var skip := UIKit.button(UIKit.tr_line(pick.get("skipLabel", "SKIP")), _skip)
		skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		skip.custom_minimum_size.x = 300 * UIKit.text_scale
		v.add_child(skip)
	# The offers, not the run header above them. See Map.gd.
	UIKit.focus_first(list)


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
		top = UIKit.big_card(c, CARD_ZOOM if not Shape.low() else 1.0, afford)
		if c.get("fl", "") != "" and not Shape.low():
			lines.append([I18n.card_flavor(c), 11, UIKit.DIM])
		tooltip = UIKit.card_keyword_tooltip(c)
	elif o.has("mark"):
		var mk: Dictionary = o["mark"]
		lines.append([_opt_said(o, i, "kind"), 11, UIKit.GOLD])
		lines.append([I18n.content("mark/" + Art.slug(str(mk.get("n",""))), "n", str(mk.get("n",""))), 16, UIKit.INK])
		lines.append([I18n.content("mark/" + Art.slug(str(mk.get("n",""))), "text", str(mk.get("text",""))), 12, UIKit.DIM])
	else:
		lines.append([_opt_said(o, i, "kind"), 11, UIKit.GOLD])
		lines.append([_opt_said(o, i, "name"), 20, UIKit.INK])
		lines.append([_opt_said(o, i, "text"), 14, UIKit.INK])

	# An option handing over a card or a mark may still have SOMETHING TO SAY
	# about it, and the events lean on that line. The branches above print the
	# card or the mark, not the option, so without this those words are lost.
	if (o.has("card") or o.has("mark")) and str(o.get("text", "")) != "":
		lines.append([_opt_said(o, i, "text"), 11, UIKit.DIM])

	if cost > 0:
		lines.append([I18n.t("Cost: %s centimes") % cost, 12, UIKit.GOLD if afford else UIKit.RED])
	var reward: Dictionary = o.get("reward", {})
	if reward.has("faith"):
		lines.append([I18n.t("+%s faith") % reward["faith"], 12, UIKit.GREEN])
	if reward.has("coin"):
		lines.append([I18n.t("+%s centimes") % reward["coin"], 12, UIKit.GREEN])

	return UIKit.offer(lines, _take.bind(i), afford, tooltip, top)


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
