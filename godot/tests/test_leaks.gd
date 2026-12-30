## NO ENGLISH ON A FRENCH SCREEN.
##   godot --headless --path godot -s tests/test_leaks.gd
##
## The locale said 99% translated and a French player read "Take one card out of
## the evening", "a caller · someone difficult", "composure 38 · denial 7". Both
## were true: the coverage counts the strings the template KNOWS, and these were
## either never put through I18n at all or asked for under a key the template had
## never heard of. So this does not count anything. It plays runs in French with
## every looked-up letter masked, builds each screen they reach, and reads the
## words a player would:
##
##   - a word that can still be read was written on the screen in English by hand;
##   - a key that was asked for and is not in the table fell back to English.
extends "res://tests/harness.gd"

var run: Node
var i18n: Node
var content: Node
var settings: Node
var _locale_before = "en"
var _raw := {}

## Words that are the same in both languages, or belong to neither: what a
## player types, the machine's own French, names, and numbers with a unit.
const NEITHER := ["PARLOUR", "Parlour", "MINITEL", "Minitel", "Godot", "ENVOI", "CODE", "Alegreya", "Fell", "SIL", "Font",
	"License", "VT323", "Engine", "godotengine", "FPS", "Français", "English", "VIII", "XVII", "XVIII", "Back", "Start",
	"leaks", "ANNUAIRE", "ELECTRONIQUE", "COMPOSEZ", "PUIS", "QUATRE", "LETTRES"]


func setup() -> void:
	run = root.get_node("Run")
	i18n = root.get_node("I18n")
	content = root.get_node("Content")
	settings = root.get_node("Settings")
	_locale_before = settings.get_value("locale")
	settings.set_value("locale", "fr")
	i18n.reload()
	i18n.marking = true
	i18n.missed.clear()
	root.get_node("Mode").unlocked = false
	root.get_node("Mode").work = false
	root.size = Vector2i(1280, 720)
	# Nobody's evening but this one: a run left by another file put its seed on the
	# menu. With something found, so that the directory is read too.
	root.get_node("Save").clear()
	root.get_node("Profile").reset()
	root.get_node("Minitel").hear("METEO")
	root.get_node("Minitel").hear("FANTOMES")


func teardown() -> void:
	i18n.marking = false
	settings.set_value("locale", _locale_before)
	i18n.reload()


func _test_no_screen_speaks_english() -> void:
	for path in ["MainMenu", "SignSelect", "HowToPlay", "Records", "MinitelScreen", "Credits"]:
		if path == "SignSelect":
			run.state = run.fresh("leaks")
		await _read("res://scenes/%s.tscn" % path, path)
	for i in settings.sections_for(false).size():
		await _read("res://scenes/SettingsMenu.tscn", "settings %d" % i, func(s): s.set("_section", i))
	done()


## Whole runs, choosing differently each time, with every screen on the way.
func _test_no_run_speaks_english() -> void:
	for spin in 6:
		run.state = run.fresh("leaks-%d" % spin)
		run.pick_reader(spin * 2 % content.readers.size())
		var steps := 0
		while str(run.state["screen"]) != "over" and steps < 90:
			steps += 1
			var screen := str(run.state["screen"])
			match screen:
				"pick":
					await _read("res://scenes/PickScreen.tscn", "pick: %s" % run.state["pick"].get("head", ""))
					var opts: Array = run.state["pick"]["opts"]
					var can := []
					for i in opts.size():
						if int(opts[i].get("cost", 0)) <= int(run.state["coin"]):
							can.append(i)
					if can.is_empty():
						run.skip_pick()
					else:
						run.take_pick(can[steps % can.size()])
				"map":
					await _read("res://scenes/Map.tscn", "map")
					# Every kind of hour gets its turn, the breaks as well.
					run.choose((steps + spin) % run.state["options"].size())
				"read":
					if run.state["res"].is_empty():
						await _read("res://scenes/Reading.tscn", "reading")
						var f: Dictionary = run.state["f"]
						for c in f["hand"].duplicate():
							if int(c.get("cost", 0)) <= int(f["energy"]):
								run.lay_card(c["uid"])
						await _read("res://scenes/Reading.tscn", "reading, laid")
						if steps % 23 == 0:
							f["turn"] = f["turns"]
							run.lose(f, "left")
						else:
							f["hp"] = f["max"]
							run.win(f)
					else:
						await _read("res://scenes/ResultScreen.tscn", "result")
						run.after_res()
				_:
					break
		await _read("res://scenes/RunOver.tscn", "over")
	# The events a run did not happen to meet, and the shop, one by one.
	for e in content.events:
		run.state["pick"] = run.build_event(e)
		await _read("res://scenes/PickScreen.tscn", "event: %s" % e.get("title", ""))
	run.state["pick"] = run.build_shop()
	await _read("res://scenes/PickScreen.tscn", "shop")
	# The panels the bar at the top opens, over the reading, with every mark and
	# every card there is. Nothing opened them, and RING was in one.
	run.state["marks"] = content.marks.duplicate(true) + content.relics.duplicate(true)
	run.state["deck"] = content.cards_minor.duplicate(true)
	var header: GDScript = load("res://scenes/RunHeader.gd")
	for show in ["_show_deck", "_show_rules", "_show_marks"]:
		await _read("res://scenes/Map.tscn", show, func(s): s.ready.connect(func(): header.call(show, s)))
	for where in _raw:
		check(false, "written in English on the screen (%s): %s" % [_raw[where], where])
	for key in i18n.missed:
		check(false, "asked for and not in French — %s" % key)
	print("--- %d screens read ---" % _read_count)
	done()


var _read_count := 0

func _read(path: String, name: String, before: Callable = Callable()) -> void:
	var s: Node = load(path).instantiate()
	if before.is_valid():
		before.call(s)
	root.add_child(s)
	await process_frame
	_read_count += 1
	for n in s.find_children("*", "", true, false):
		if not (n is Label or n is Button or n is RichTextLabel) or n.is_queued_for_deletion():
			continue
		for t in [str(n.text), str(n.tooltip_text)]:
			for part in t.split("\n"):
				_judge(part, name)
	s.queue_free()
	await process_frame


## Every translated letter is masked (I18n._masked()), so letters are English.
func _judge(line: String, name: String) -> void:
	# Where the log is kept on this machine, which the credits give in full.
	if line.contains("/logs"):
		return
	# The Minitel's own words, French in every language (see Minitel.gd).
	var machine: Node = root.get_node("Minitel")
	if line in [machine.SAY_IDLE, machine.SAY_DIRECTORY, machine.SAY_FORMAT]:
		return
	# And its codes, which are what is dialled, in any language.
	if Array(line.trim_suffix(".").split(", ")).all(func(w): return content.minitel_codes.has(w)):
		return
	# AN ELEMENT IS SAID BY ITS NAME. The specification's shapes went on being
	# printed beside the drawn icons, so one element had two signs. A pad's own
	# buttons are the exception: they come as "Y / △".
	for shape in ["△", "▽", "◇", "□"]:
		if line.contains(shape) and not line.contains(" / " + shape):
			_raw["a shape for an element: " + line.left(80)] = name
			return
	var re := RegEx.create_from_string("[A-Za-zÀ-ÿ']{4,}")
	for m in re.search_all(line):
		var w := m.get_string()
		if not NEITHER.has(w):
			_raw[line.left(90)] = name
			return
