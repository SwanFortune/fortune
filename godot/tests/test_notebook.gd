## What the two progressions look like: the notebook, the wall of signs, the last page and
## the leaf that comes out when something is noted.
##   godot --headless --path godot -s tests/test_notebook.gd
##
## docs/PROGRESSION.md, "On the screen". What is counted says how far along it is; what is
## known is never said to be missing, by a name, a number or an empty frame.
extends "res://tests/harness.gd"

const DESK := Vector2i(1280, 720)
const PHONE := Vector2i(844, 390)

var content: Node
var run: Node
var profile: Node
var secrets: Node
var slips: Node
var settings: Node
var i18n: Node
var art: Node
var shape: Node
var mode: Node
var work := false


func setup() -> void:
	content = root.get_node("Content")
	run = root.get_node("Run")
	profile = root.get_node("Profile")
	secrets = root.get_node("Secrets")
	slips = root.get_node("Slips")
	settings = root.get_node("Settings")
	i18n = root.get_node("I18n")
	art = root.get_node("Art")
	shape = root.get_node("Shape")
	# The work view knows everything, and this file is about who does not.
	mode = root.get_node("Mode")
	work = mode.work
	mode.work = false
	settings._values["load_example_mods"] = false
	content.reload()


func before_each(_name: String) -> void:
	profile.reset()
	profile.just_opened = {"readers": [], "level": 0}
	slips.clear()
	run.state = run.fresh("notebook")
	_window(DESK)


func teardown() -> void:
	slips.clear()
	profile.reset()
	mode.work = work
	settings._values.erase("load_example_mods")
	# set_value() writes all of them down, and the next file would find this one.
	settings.save_to_disk()
	content.reload()


func _window(px: Vector2i) -> void:
	root.size = px
	shape.fit(Vector2(px))


func _open(scene: String) -> Control:
	var page: Control = load("res://scenes/%s.tscn" % scene).instantiate()
	root.add_child(page)
	for k in 5:
		await process_frame
	return page


func _shut(page: Node) -> void:
	page.queue_free()
	await process_frame


## Every word on it, tooltips too.
func _words(at: Node) -> String:
	if at.is_queued_for_deletion():
		return ""
	var out := ""
	if at is Control and at.tooltip_text != "":
		out += at.tooltip_text + "\n"
	if at is Label or at is Button or at is RichTextLabel:
		out += str(at.text) + "\n"
	for c in at.get_children():
		out += _words(c)
	return out


func _flags(page: Node) -> Array:
	return page.find_children("Flag_*", "Button", true, false).map(func(b): return str(b.name).trim_prefix("Flag_"))


# ── the notebook ────────────────────────────────────────────────────────

## Somebody new has what they have done and the cards they start with, and nothing says
## that there will be other pages.
func _test_a_new_notebook_says_nothing_of_the_rest() -> void:
	var page := await _open("Records")
	check(_flags(page) == ["done", "cards"], "the flags of a new notebook: %s" % [_flags(page)])
	var said := _words(page).to_lower()
	for word in ["secret", "minitel", "serpent", "???"]:
		check(not said.contains(word), "a new notebook says '%s'" % word)
	check(page.find_children("Door_*", "", true, false).size() == profile.ahead().size(), "a door in sight is not on the page")
	await _shut(page)
	done()


## What is known is there, and nothing of what is not.
func _test_it_holds_what_is_known_and_nothing_else() -> void:
	var card: Dictionary = content.all_cards()[20]
	var who: Dictionary = content.sitters[2]
	profile._values["known"] = [art.card_id(card), art.sitter_id(who), "clue/manners", "sign/a-pack-that-is-gone"]
	var page := await _open("Records")
	check(_flags(page) == ["done", "cards", "people", "secrets"], "flags: %s" % [_flags(page)])
	var there: Array = []
	for i in page._sections.size():
		page._turn_to(i)
		await process_frame
		var tiles: Array = page.find_children("Entry*", "", true, false).filter(func(t): return not t.is_queued_for_deletion())
		there.append_array(tiles.map(func(t): return t.get_meta("id")))
		if i > 0:
			var basics: int = content.all_cards().filter(func(c): return c.get("r", "") == "basic").size()
			check(tiles.size() == (1 if page._sections[i]["id"] != "cards" else 1 + basics), "%s has %d entries for one thing known" % [page._sections[i]["id"], tiles.size()])
			var said := _words(page)
			var counted := RegEx.create_from_string("\\d+\\s*(of|/|sur)\\s*\\d+").search(said)
			check(counted == null, "%s counts: %s" % [page._sections[i]["id"], counted.get_string() if counted != null else ""])
			for id: String in content.secrets:
				if id != "manners":
					check(not said.contains(secrets.words(id, "clue")) and not said.contains(secrets.words(id, "told")), "%s tells of %s" % [page._sections[i]["id"], id])
			check(not said.contains(secrets.words("manners", "told")), "a clue met says what it would tell")
	check(there.has(art.card_id(card)) and there.has(art.sitter_id(who)), "not all of it is there: %s" % [there])
	await _shut(page)
	done()


## A new page is what it opens on, and looking at it is reading it; a secret done since is
## new again.
func _test_it_opens_on_what_is_new() -> void:
	profile.learn(["clue/thirteenth", "clue/manners"])
	secrets.read_page("thirteenth")
	check(secrets.unread() == ["manners"], "unread: %s" % [secrets.unread()])
	var page := await _open("Records")
	check(page._sections[page._open]["id"] == "secrets", "it opens on %s" % page._sections[page._open]["id"])
	check(_words(page.find_child("Whole", true, false)).contains(secrets.words("manners", "clue")), "and not at the new page")
	check(secrets.unread().is_empty(), "looked at, and still unread")
	await _shut(page)
	page = await _open("Records")
	check(page._sections[page._open]["id"] == "done", "with nothing new it opens on %s" % page._sections[page._open]["id"])
	await _shut(page)
	secrets._solve("manners")
	check(secrets.unread() == ["manners"], "done since, and not new")
	var menu := await _open("MainMenu")
	var ways: Array = menu.find_children("*", "Button", true, false).filter(func(b): return b.has_meta("unread"))
	check(ways.size() == 1, "%d ways on the menu say there is a new page" % ways.size())
	await _shut(menu)
	done()


## Every page of it with everything known: nothing off the window, nothing wider than its
## page, both windows, French, the largest text.
func _test_every_page_fits() -> void:
	var tongue: Variant = settings.get_value("locale")
	var was: Variant = settings.get_value("text_scale")
	settings.set_value("locale", "fr")
	_know_everything()
	for px: Vector2i in [DESK, PHONE]:
		for scale in [1.0, float(settings.DEFS["text_scale"][2])]:
			settings.set_value("text_scale", scale)
			_window(px)
			var page := await _open("Records")
			var window := root.get_visible_rect()
			check(page._sections.size() == 8, "%d pages with everything known" % page._sections.size())
			for b: Control in page.find_children("*", "Button", true, false):
				check(window.encloses(b.get_global_rect()), "%s at %.1f: %s is at %s" % [px, scale, b.text, b.get_global_rect()])
			for i in page._sections.size():
				page._turn_to(i)
				for k in 3:
					await process_frame
				var spine: float = window.get_center().x
				for c: Control in page._left.find_children("*", "Control", true, false):
					if c.is_visible_in_tree() and not c is ScrollBar:
						check(c.get_global_rect().end.x <= spine, "%s at %.1f, %s: %s goes over the spine, to %.0f" % [px, scale, page._sections[i]["id"], c.name, c.get_global_rect().end.x])
				for c: Control in page._right.find_children("*", "Control", true, false):
					if c.is_visible_in_tree():
						check(c.get_global_rect().end.x <= window.end.x, "%s at %.1f, %s: %s goes off the page, to %.0f" % [px, scale, page._sections[i]["id"], c.name, c.get_global_rect().end.x])
			await _shut(page)
	settings.set_value("text_scale", was)
	settings.set_value("locale", tongue)
	done()


func _know_everything() -> void:
	var known: Array = content.all_cards().map(art.card_id)
	known.append_array((content.marks + content.relics).map(func(m): return "mark/" + art.slug(m["n"])))
	known.append_array(content.signs.map(func(s): return "sign/" + str(s["k"])))
	known.append_array(content.sitters.map(art.sitter_id))
	for e in content.events:
		for i in e["opts"].size():
			known.append("event/%s/%d" % [art.slug(e["title"]), i])
	for id: String in content.secrets:
		known.append_array(["clue/" + id, "secret/" + id])
	profile._values["known"] = known
	profile._values["codes_heard"] = content.minitel_codes.keys()
	profile._values["codes_entered"] = content.minitel_codes.keys()
	profile._values["runs_finished"] = 7
	var rungs: Array = range(content.difficulty.size())
	rungs.sort_custom(func(a, b): return i18n.t(content.difficulty[a]["name"]).length() > i18n.t(content.difficulty[b]["name"]).length())
	profile._values["best_level"] = rungs[0]


## Read during an evening, it goes back to the evening.
func _test_it_is_behind_menu_during_an_evening() -> void:
	run.pick_reader(0)
	run.take_pick(0)
	run.choose(run.state["options"].find_custom(func(o): return o.has("sitter")))
	var nav: Node = root.get_node("Nav")
	change_scene_to_file("res://scenes/Reading.tscn")
	for k in 6:
		await process_frame
	var hand: Array = run.state["f"]["hand"].map(func(c): return c["uid"])
	load("res://scenes/RunHeader.gd")._show_menu(current_scene)
	await process_frame
	var ways: Array = current_scene.find_children("*", "Button", true, false).filter(func(b): return b.text == i18n.t("THE NOTEBOOK"))
	check(ways.size() == 1, "%d ways to the notebook behind MENU" % ways.size())
	if ways.size() == 1:
		ways[0].pressed.emit()
		for k in 6:
			await process_frame
		check(current_scene.scene_file_path.ends_with("Records.tscn"), "it goes to %s" % current_scene.scene_file_path)
		current_scene._back()
		for k in 6:
			await process_frame
		check(current_scene.scene_file_path.ends_with("Reading.tscn"), "and back to %s" % current_scene.scene_file_path)
		check(run.state["f"]["hand"].map(func(c): return c["uid"]) == hand, "with another hand")
	check(nav.notebook_return_scene == "", "and the menu's would go back there too")
	current_scene.queue_free()
	await process_frame
	done()


# ── the wall of signs ───────────────────────────────────────────────────

## The empty niche gives nothing away, and the keys go over it like the others.
func _test_the_empty_niche_says_nothing() -> void:
	var at: int = content.readers.find_custom(func(r): return r["k"] == "serpentarius")
	var who: Dictionary = content.readers[at]
	check(profile.reader_hidden(who), "nobody is hidden")
	var page := await _open("SignSelect")
	var tile: Control = page._tiles[at]
	tile.grab_focus()
	await process_frame
	check(root.gui_get_focus_owner() == tile, "the keys cannot stand on it")
	var said := _words(page)
	for field in ["name", "rule", "line"]:
		check(not said.contains(i18n.reader_field(who, field)), "it says their %s" % field)
	check(not said.contains(profile.unlock_text(who["unlock"])), "it says what opens it")
	check(_words(tile).strip_edges() == "", "the niche itself says '%s'" % _words(tile).strip_edges())
	check(tile.find_child("Measure", true, false) == null, "it is measured")
	check(page._begin.disabled, "an evening can begin with nobody")
	# A pack may hide somebody behind a count: that is not measured either.
	var unlock: Dictionary = who["unlock"]
	who["unlock"] = {"stat": "runs_finished", "at_least": 9, "hidden": true}
	var packs := await _open("SignSelect")
	check(packs._tiles[at].find_child("Measure", true, false) == null, "a count behind an empty niche is measured")
	packs._show(at)
	check(not _words(packs).contains(profile.unlock_text(who["unlock"])), "and said")
	await _shut(packs)
	who["unlock"] = unlock
	for key in ["ui_left", "ui_up"]:
		tile.grab_focus()
		var press := InputEventAction.new()
		press.action = key
		press.pressed = true
		Input.parse_input_event(press)
		for k in 3:
			await process_frame
		var let_go := press.duplicate()
		let_go.pressed = false
		Input.parse_input_event(let_go)
		await process_frame
		check(root.gui_get_focus_owner() != tile, "%s does not leave it" % key)
	await _shut(page)
	# And once the secret is done, somebody stands there.
	secrets._solve("thirteenth")
	page = await _open("SignSelect")
	page._show(at)
	check(_words(page).contains(i18n.reader_field(who, "name")) and not page._begin.disabled, "the secret done, the niche is still empty")
	await _shut(page)
	done()


## A shut sign says what opens it and how far along that is, and cannot be begun with.
func _test_a_shut_sign_says_how_far() -> void:
	var a: Dictionary = profile.ahead().filter(func(d): return d["reader"]["unlock"]["stat"] == "total_mended")[0]
	var at: int = content.readers.find(a["reader"])
	profile._values[a["reader"]["unlock"]["stat"]] = 1
	a = profile.ahead().filter(func(d): return d["reader"] == a["reader"])[0]
	var page := await _open("SignSelect")
	check(page._tiles[at].find_child("Measure", true, false) != null, "no measure on the tray")
	check(page._tiles[0].find_child("Measure", true, false) == null, "an open one is measured")
	page._show(at)
	await process_frame
	var said := _words(page.find_child("Door", true, false))
	check(said.contains(a["text"]), "it does not say what opens it: %s" % said)
	check(said.contains(i18n.t("%d of %d") % [a["now"], a["of"]]), "nor how far: %s" % said)
	check(_words(page).contains(i18n.reader_field(a["reader"], "rule")), "nor what they do")
	check(page._begin.disabled, "a shut sign can be begun with")
	page._show(0)
	check(not page._begin.disabled, "and then an open one cannot")
	await _shut(page)
	done()


# ── the last page ───────────────────────────────────────────────────────

func _end(why: String, opened: Array, learned: Array) -> void:
	run.state = run.fresh("the end")
	run.pick_reader(0)
	var sat: Array = content.sitters.slice(0, 8) + [content.boss]
	run.state["ledger"] = sat.map(func(w): return {"name": w["name"], "role": w["role"], "outcome": "mended", "night": 2, "at": "23:30", "said": w["win"]})
	# The village with the most to say, and the title with the longest name.
	var said := func(n: int) -> int:
		run.state["mended"] = n
		run.end_run(why)
		return (run.state["over"]["village"] + run.state["over"]["reader"]).length()
	var most: Array = range(10).map(said)
	run.state["faith"] = 700
	said.call(most.find(most.max()))
	run.state["learned"] = learned
	profile.just_opened = {"readers": opened, "level": 1 if not opened.is_empty() else 0}


## Whom it opened, what it taught, and the nearest door.
func _test_the_last_page_says_what_carries_over() -> void:
	profile._values["total_mended"] = 9
	_end("failed", ["leo"], [art.card_id(content.all_cards().filter(func(c): return c.get("r", "") == "basic")[0]), "sitter/a", "sitter/b", "clue/manners"])
	var page := await _open("RunOver")
	check(page.find_child("Opened_leo", true, false) != null, "whom it opened is not there")
	var said := _words(page.find_child("CarriesOver", true, false))
	check(said.contains(i18n.reader_field(content.get_reader("leo"), "name")), "nor named")
	check(said.contains("2 people, 1 confidence") and not said.contains("card"), "what was learned: %s" % said)
	var near: Dictionary = profile.ahead()[0]
	check(said.contains(near["text"]) and said.contains(i18n.t("%d of %d") % [near["now"], near["of"]]), "nor the nearest door: %s" % said)
	await _shut(page)
	# An evening saved before any of this has none of it.
	_end("done", [], [])
	run.state.erase("learned")
	page = await _open("RunOver")
	check(page.find_child("Opened_*", true, false) == null, "somebody was opened by nothing")
	check(not _words(page).contains(i18n.t("New to you: %s.").split("%")[0]), "something was learned from nothing")
	await _shut(page)
	done()


## ON ONE PAGE: everybody who can be opened at once, nine who sat down, lost or won, French,
## both windows, the largest text.
func _test_the_last_page_is_one_page() -> void:
	var tongue: Variant = settings.get_value("locale")
	var was: Variant = settings.get_value("text_scale")
	settings.set_value("locale", "fr")
	var much: Array = content.all_cards().map(art.card_id) + ["mark/a", "mark/b", "sign/a", "sign/b", "sitter/a", "sitter/b", "clue/a", "clue/b", "secret/a", "secret/b"]
	for px: Vector2i in [DESK, PHONE]:
		for scale in [1.0, float(settings.DEFS["text_scale"][2])]:
			settings.set_value("text_scale", scale)
			_window(px)
			for why in ["done", "failed"]:
				for opened in [["leo"], ["leo", "virgo"], ["leo", "virgo", "libra", "sagittarius", "pisces"]]:
					_end(why, opened, much)
					var page := await _open("RunOver")
					for k in 4:
						await process_frame
					# Inside the margin of a page, not against the edge of the glass.
					var window := root.get_visible_rect().grow(-10.0)
					var all: Array = page.find_children("*", "Button", true, false) + page.find_children("*", "PanelContainer", true, false) + page.find_child("CarriesOver", true, false).find_children("*", "Control", true, false)
					for c: Control in all:
						check(window.encloses(c.get_global_rect()), "%s at %.1f, %s, %d opened: %s is at %s" % [px, scale, why, opened.size(), c.name, c.get_global_rect()])
					var list: Control = page.find_children("*", "ScrollContainer", true, false)[-1]
					check(list.size.y >= 40.0, "%s at %.1f, %d opened: who sat down has %.0f left" % [px, scale, opened.size(), list.size.y])
					check(list.get_global_rect().end.y <= window.end.y, "%s at %.1f, %d opened: the list ends at %.0f" % [px, scale, opened.size(), list.get_global_rect().end.y])
					await _shut(page)
	settings.set_value("text_scale", was)
	settings.set_value("locale", tongue)
	done()


# ── a leaf ──────────────────────────────────────────────────────────────

## A screen that says whether it is quiet.
class Hush extends Control:
	var calm := true
	func quiet() -> bool:
		return calm


func _leaf() -> Control:
	return slips.showing().get_node_or_null("Leaf") if slips.showing() != null else null


## Noted during play, it waits for quiet, comes out once an hour, and a secret done does not
## wait for the hour.
func _test_a_leaf_waits_for_quiet() -> void:
	var screen := Hush.new()
	screen.calm = false
	root.add_child(screen)
	profile.learn(["clue/manners", "clue/thirteenth"])
	secrets.noted.emit("manners")
	secrets.noted.emit("thirteenth")
	for k in 3:
		await process_frame
	check(slips.showing() == null, "it came out over a choice")
	screen.calm = true
	for k in 3:
		await process_frame
	check(_leaf() != null and _words(_leaf()).contains(i18n.t("A new page in the notebook.")), "nothing came out when it was quiet")
	check(not _words(slips.showing()).contains(secrets.words("manners", "clue")), "the leaf reads the clue out")
	for c: Control in slips.showing().find_children("*", "Control", true, false) + [slips.showing()]:
		check(c.mouse_filter == Control.MOUSE_FILTER_IGNORE, "%s takes the pointer" % c.name)
	slips._since = 100.0
	for k in 3:
		await process_frame
	check(slips.showing() == null, "a second in the same hour")
	secrets._solve("knocking_back")
	for k in 3:
		await process_frame
	check(_leaf() != null and _words(_leaf()).contains(secrets.words("knocking_back", "told")), "a secret done waits for the hour")
	# Interrupted before it was read, it comes back.
	screen.calm = false
	for k in 3:
		await process_frame
	check(slips.showing() == null, "it stayed over a choice")
	screen.calm = true
	for k in 3:
		await process_frame
	check(_leaf() != null and _words(_leaf()).contains(secrets.words("knocking_back", "told")), "cut short, it was lost")
	slips.clear()
	await _shut(screen)
	done()


## What was read in the notebook meanwhile is not news; and it does not come out over the
## menu, nor over what a first evening is being told.
func _test_a_leaf_is_not_in_the_way() -> void:
	var screen := Hush.new()
	root.add_child(screen)
	profile.learn(["clue/manners"])
	secrets.read_page("manners")
	secrets.noted.emit("manners")
	for k in 3:
		await process_frame
	check(slips.showing() == null, "a page already read is announced")
	profile.learn(["clue/thirteenth"])
	for what in ["overlay", "Lesson", "Slipped"]:
		var over := Control.new()
		over.name = what
		if what == "overlay":
			over.add_to_group(load("res://scenes/RunHeader.gd").OVERLAY_GROUP)
		screen.add_child(over)
		if what == "overlay":
			secrets.noted.emit("thirteenth")
		for k in 3:
			await process_frame
		check(slips.showing() == null, "it came out over the %s" % what)
		# The next is in the way before the leaf has a frame to come out in.
		over.free()
	for k in 3:
		await process_frame
	check(_leaf() != null, "and then never")
	check(root.get_visible_rect().encloses(_leaf().get_global_rect()), "it is at %s" % _leaf().get_global_rect())
	slips.clear()
	await _shut(screen)
	done()
