## Headless test for the Minitel — the 3615 code channel.
##   godot --headless --path godot -s tests/test_minitel.gd
##
## The guarantees under test:
##   - what the player types is normalised the way a Minitel keyboard would
##     have forced it (uppercase, unaccented, a word), and
##     anything else is refused with a line rather than silence;
##   - every refusal is a distinct `kind`, so the screen can colour a typo
##     differently from a service that does not exist;
##   - dialling is recorded once, and a one-shot code says so on the second
##     attempt instead of quietly re-granting;
##   - the three levers do what they claim: `codes_entered` feeds
##     Profile.meets(), `grants` moves a numeric stat, `arms` makes a secret
##     event reachable;
##   - AND, the point of the `secret` flag: an unarmed secret event can never
##     turn up in the ordinary map pool. That is the one thing a bug here
##     would leak — a player seeing the payoff without ever finding the code.
##   - a service of several pages hands back every page, translated line by
##     line, and the screen turns them with SUITE and RETOUR; the tube prints
##     at the line's speed, a key finishes it, and motion off skips it;
##   - a code naming a stat or an event that does not exist is REPORTED. The
##     recurring failure this port keeps recording is content that silently
##     does nothing; a mod that misspells an event title should hear about it.
extends "res://tests/harness.gd"

var content: Node
var run: Node
var profile: Node
var minitel: Node
var i18n: Node


func setup() -> void:
	content = root.get_node("Content")
	run = root.get_node("Run")
	profile = root.get_node("Profile")
	minitel = root.get_node("Minitel")
	i18n = root.get_node("I18n")
	content.reload()


## Every test starts from a player who has typed nothing, and the last one puts
## the real profile back — this is the autoloaded Profile, not a copy.
func before_each(_test_name: String) -> void:
	profile.reset()


func teardown() -> void:
	profile.reset()


func _test_normalise() -> void:
	# Case, surrounding whitespace and the separators someone might type
	# between letters all wash out.
	for raw in ["oeil", "OEIL", "  oeil  ", "O-E-I-L", "o e i l", "ŒIL".replace("Œ", "OE")]:
		check(minitel.normalise(raw) == "OEIL", "'%s' should normalise to OEIL, got '%s'" % [raw, minitel.normalise(raw)])
	# Accents: a service code was four unaccented letters, and a French
	# keyboard makes typing É easy by accident.
	check(minitel.normalise("éûiî") == "EUII", "accents should reduce to their letters, got '%s'" % minitel.normalise("éûiî"))
	# As long as a word is, and no longer; and non-letters are not codes at all.
	for raw in ["OK", "METEO", "HOROSCOPE", "ABCDEFGHIJKL"]:
		check(minitel.normalise(raw) == raw, "'%s' is a code" % raw)
	for raw in ["", "O", "ABCDEFGHIJKLM", "3615", "OE1L", "OEI!"]:
		check(minitel.normalise(raw) == "", "'%s' is not a code" % raw)
	done()


## Every wrong thing gets its own answer, and none of them is an empty screen.
func _test_refusals() -> void:
	var wrong_prefix: Dictionary = minitel.submit("3614", "OEIL")
	check(wrong_prefix["kind"] == minitel.BAD_FORMAT, "a wrong prefix is a format refusal, got '%s'" % wrong_prefix["kind"])

	var short_code: Dictionary = minitel.submit("3615", "O")
	check(short_code["kind"] == minitel.BAD_FORMAT, "a one-letter code is a format refusal, got '%s'" % short_code["kind"])

	var no_such: Dictionary = minitel.submit("3615", "ZZZZ")
	check(no_such["kind"] == minitel.UNKNOWN, "a well-formed code nobody wrote is UNKNOWN, got '%s'" % no_such["kind"])
	check(minitel.entered().is_empty(), "a refused code must not be recorded as dialled")

	for res in [wrong_prefix, short_code, no_such]:
		check(not res["lines"].is_empty(), "every answer prints something — a blank tube reads as a broken machine")
	done()


func _test_a_code_is_recorded_once() -> void:
	var first: Dictionary = minitel.submit("3615", "oeil")
	check(first["kind"] == minitel.OK, "the first dial should connect, got '%s'" % first["kind"])
	check(minitel.entered() == ["OEIL"], "it should be recorded in canonical form, got %s" % [minitel.entered()])

	var second: Dictionary = minitel.submit("3615", "OEIL")
	check(second["kind"] == minitel.ALREADY, "the second dial should say so, got '%s'" % second["kind"])
	check(minitel.entered() == ["OEIL"], "and must not record it twice, got %s" % [minitel.entered()])
	# The service's own text still prints — you can re-read what it said.
	check(second["lines"].size() > 1, "an already-dialled service should still show its screen")
	done()


## `repeatable` exists so a code can be a thing you do rather than a thing you
## found. Nothing in the base game uses it; a mod will.
func _test_repeatable_codes() -> void:
	var codes: Dictionary = content.minitel_codes
	var restore = codes.get("SOUS", {}).duplicate(true)
	codes["SOUS"] = {"screen": ["TEST"], "repeatable": true, "grants": {"stat": "total_mended", "add": 1}}

	check(minitel.submit("3615", "SOUS")["kind"] == minitel.OK, "first dial")
	check(minitel.submit("3615", "SOUS")["kind"] == minitel.OK, "a repeatable code connects again rather than reporting ALREADY")
	check(int(profile.get_stat("total_mended")) == 2, "and applies again, got %s" % profile.get_stat("total_mended"))
	check(minitel.entered() == ["SOUS"], "still recorded once, got %s" % [minitel.entered()])

	codes["SOUS"] = restore
	done()


func _test_grants_lever() -> void:
	var codes: Dictionary = content.minitel_codes
	var restore = codes.get("SOUS", {}).duplicate(true)
	codes["SOUS"] = {"screen": ["TEST"], "grants": {"stat": "best_faith", "add": 7}}

	profile.set_stat("best_faith", 3)
	minitel.submit("3615", "SOUS")
	check(int(profile.get_stat("best_faith")) == 10, "grants should add to the stat, got %s" % profile.get_stat("best_faith"))

	codes["SOUS"] = restore
	done()


func _test_arms_lever() -> void:
	check(minitel.armed_events().is_empty(), "nothing is armed on a fresh profile")
	minitel.submit("3615", "OEIL")
	var armed: Array = minitel.armed_events()
	check(armed.size() == 1, "OEIL should arm exactly one event, got %d" % armed.size())
	if armed.size() == 1:
		check(bool(armed[0].get("secret", false)), "what it armed should be a secret event")
		check(str(armed[0].get("title", "")) == "The number nobody answers",
			"got '%s'" % armed[0].get("title", ""))
	done()


## The load-bearing one. A `secret` event must be unreachable until a code
## arms it — otherwise the reward for finding a code is something the player
## would have seen anyway, and the whole channel is pointless.
func _test_secret_events_stay_out_of_the_ordinary_pool() -> void:
	var secret_titles: Array = []
	for e in content.events:
		if bool(e.get("secret", false)):
			secret_titles.append(str(e.get("title", "")))
	check(not secret_titles.is_empty(), "the base game should ship at least one secret event to test with")

	for e in run.ordinary_events():
		check(not secret_titles.has(str(e.get("title", ""))),
			"secret event '%s' is in the ordinary pool — it can turn up without its code" % e.get("title", ""))

	# And it is genuinely offered once armed. Driven through the night's PLAN and
	# then through make_options(), because that is now the whole path: the roll
	# that decides an evening has a secret in it happens when the night is
	# planned (Run.make_plan), and the agenda promises it before the hour
	# arrives. Asking make_options() on its own — which an earlier version of
	# this test did — gets the no-plan fallback, which offers two callers and
	# nothing else, forever.
	minitel.submit("3615", "OEIL")
	run.state = run.fresh()
	run.pick_reader(0)
	var promised := false
	var seen := false
	for _i in 400:
		var plan: Array = run.make_plan(0)
		for step in plan.size():
			if not plan[step].get("offers", []).has("secret"):
				continue
			promised = true
			for o in run.make_options(0, step, [], plan):
				if o.get("kind", "") == "break" and secret_titles.has(str(o.get("rest", {}).get("title", ""))):
					seen = true
	check(promised, "once armed, a night's plan should eventually have a secret hour in it")
	check(seen, "once armed, the secret event should eventually be offered on the map")
	done()


## The third lever needs no code of its own: Profile.meets() already reads the
## list stat, so an `unlock` can be gated on a Minitel code today.
func _test_codes_can_gate_an_unlock() -> void:
	var cond := {"stat": "codes_entered", "includes": "OEIL"}
	check(not profile.meets(cond), "before dialling, a code-gated unlock is not met")
	minitel.submit("3615", "OEIL")
	check(profile.meets(cond), "after dialling, it is")
	# And the derived wording says what to do, rather than describing it as a
	# reader to finish a run with.
	var text: String = profile.unlock_text(cond)
	check(text.contains("3615"), "the unlock line should tell you to dial, got '%s'" % text)
	done()


## A code that names a stat or an event that is not there is a content mistake,
## and content mistakes in this port are reported, never silent.
func _test_broken_codes_are_reported() -> void:
	var codes: Dictionary = content.minitel_codes
	codes["BRKN"] = {"screen": ["TEST"], "grants": {"stat": "no_such_stat", "add": 1}, "arms": "no such event"}

	print("--- the next two WARNINGs are expected: a deliberately broken code ---")
	var res: Dictionary = minitel.submit("3615", "BRKN")
	# It still connects — a broken lever must not make the terminal look dead —
	# but it changed nothing and said so on the console.
	check(res["kind"] == minitel.OK, "a broken code still connects, got '%s'" % res["kind"])
	check(minitel.armed_events().is_empty(), "an event that does not exist arms nothing")

	# The list stats cannot be added to; naming one is the other easy mistake.
	codes["BRKN"] = {"screen": ["TEST"], "grants": {"stat": "readers_finished", "add": 1}}
	profile.set_stat("codes_entered", [])
	print("--- the next WARNING is expected: adding to a list stat ---")
	minitel.submit("3615", "BRKN")
	check(typeof(profile.get_stat("readers_finished")) == TYPE_ARRAY,
		"a list stat should survive a code trying to add to it")

	codes.erase("BRKN")
	done()


## A service's screen is an ARRAY, and each line needs its own translation key.
## Keying the block as a whole is the natural first cut and is invisible in
## English — every lookup misses and falls back to the line itself — so it only
## shows up once somebody translates a code, by which point it looks like a
## translator's mistake. Injects a translation and checks the lines came back
## distinct.
func _test_each_screen_line_has_its_own_key() -> void:
	var codes: Dictionary = content.minitel_codes
	var restore = codes.get("SOUS", {}).duplicate(true)
	codes["SOUS"] = {"screen": ["ONE", "TWO", "THREE"]}

	var strings: Dictionary = i18n._strings
	var saved := strings.duplicate()
	strings["minitel/SOUS/screen0"] = "UN"
	strings["minitel/SOUS/screen1"] = "DEUX"
	strings["minitel/SOUS/screen2"] = "TROIS"

	var lines: Array = minitel.submit("3615", "SOUS")["lines"]
	check(lines == ["UN", "DEUX", "TROIS"],
		"each screen line should resolve to its own key, got %s" % [lines])

	i18n._strings = saved
	codes["SOUS"] = restore
	done()


## A service of more than one page: every page comes back, in order, none of
## them empty, and a page after the first is translated under its own keys —
## the first cut of one key per block printed line one four times over, and a
## page keyed like the first would print page one twice.
func _test_a_service_has_pages() -> void:
	var said: Dictionary = minitel.submit("3615", "OEIL")
	var pages: Array = said.get("pages", [])
	var want: Array = content.minitel_codes["OEIL"].get("pages", [])
	check(pages.size() == 1 + want.size(), "OEIL should come back as %d pages, got %d" % [1 + want.size(), pages.size()])
	check(said["lines"] == pages[0], "`lines` should be the first page")
	check(pages.all(func(p): return p is Array and not p.is_empty()), "no page may be empty: %s" % [pages])
	if pages.size() > 1:
		check(pages[1] != pages[0], "the second page should not be the first again")
	# A page of its own in a locale: set a key for page two's first line and it
	# must be that line, and only that one, that changes.
	i18n._strings["minitel/OEIL/p1_0"] = "PAGE DEUX, TRADUITE"
	var again: Array = minitel.pages("OEIL", content.minitel_codes["OEIL"])
	check(again[1][0] == "PAGE DEUX, TRADUITE", "page two's first line should read its own key, got '%s'" % again[1][0])
	check(again[0][0] != "PAGE DEUX, TRADUITE", "and page one's first line should not")
	i18n.reload()
	# A refusal is one page, so the screen never has to ask.
	check(minitel.submit("3615", "ZZZZ").get("pages", []).size() == 1, "a refusal is a single page")
	done()


## THE SCREEN: the tube prints at the line's speed and a key finishes it; SUITE
## and RETOUR turn the pages and know where the ends are; with motion off the
## text is simply there.
func _test_the_screen_turns_pages_at_the_lines_speed() -> void:
	var settings: Node = root.get_node("Settings")
	var speed_before = settings.get_value("animation_scale")
	root.size = Vector2i(1280, 720)
	for motion in [true, false]:
		profile.reset()
		settings.set_value("animation_scale", 1.0 if motion else 0.0)
		var screen: Node = load("res://scenes/MinitelScreen.tscn").instantiate()
		root.add_child(screen)
		await process_frame
		screen._prefix_field.text = "3615"
		screen._code_field.text = "OEIL"
		screen._send()
		await process_frame
		var total: int = content.minitel_codes["OEIL"]["screen"].reduce(func(a, l): return a + str(l).length(), 0)
		if motion:
			check(screen.printing(), "a service should arrive at the line's speed, not all at once")
			var seconds: float = float(total) / minitel.chars_per_second()
			check(seconds > 0.2 and seconds < 3.0, "a first page of %d characters should take a moment to print, takes %.2fs" % [total, seconds])
			screen.finish_printing()
		check(not screen.printing(), "a key should finish the page (motion %s)" % motion)
		check(_all_shown(screen), "every character should be showing once the page is printed (motion %s)" % motion)
		check(screen._page_mark.text == "1/2", "the tube should say page 1/2, says '%s'" % screen._page_mark.text)
		check(screen._keys["retour"].disabled and not screen._keys["suite"].disabled, "on page one, RETOUR is off and SUITE is on")
		screen._turn(1)
		await process_frame
		screen.finish_printing()
		check(screen._page_mark.text == "2/2", "SUITE should turn to page 2/2, says '%s'" % screen._page_mark.text)
		check(_tube_text(screen).contains(str(content.minitel_codes["OEIL"]["pages"][0][0])), "page two should be on the tube: %s" % _tube_text(screen))
		check(screen._keys["suite"].disabled, "on the last page SUITE is off")
		screen._turn(1)
		check(screen._page == 1, "SUITE on the last page stays there")
		screen._turn(-1)
		await process_frame
		check(screen._page == 0, "RETOUR goes back a page")
		screen._home()
		await process_frame
		screen.finish_printing()
		check(_tube_text(screen).contains(minitel.SAY_DIRECTORY), "SOMMAIRE should go back to the directory: %s" % _tube_text(screen))
		screen.queue_free()
		await process_frame
	settings.set_value("animation_scale", speed_before)
	done()


## THE LIGHT IN THE MACHINE LIES ON THE MACHINE: the two pictures are the same
## size, the glow is off the glass so it never veils a line, it is steady with
## motion off, and a painted machine is not given the rendered one's light.
func _test_the_sap_lies_on_the_machine() -> void:
	var art: Node = root.get_node("Art")
	var front: Image = art.room_texture("minitel_front").get_image()
	var glow: Image = art.room_texture("minitel_glow").get_image()
	check(front.get_size() == glow.get_size(), "the glow is laid over the machine: %s on %s" % [glow.get_size(), front.get_size()])
	var part: Array = load("res://scenes/Table.gd").layout()["minitel_front"]["glass"]
	var brightest := 0.0
	for i in 400:
		var at := Vector2(part[0] + part[2] * (0.08 + 0.84 * (i % 20) / 19.0), part[1] + part[3] * (0.08 + 0.84 * (i / 20) / 19.0)) * Vector2(glow.get_size())
		brightest = maxf(brightest, glow.get_pixelv(Vector2i(at)).get_luminance())
	check(brightest < 0.06, "nothing shines over what is printed: %.3f on the glass" % brightest)

	var settings: Node = root.get_node("Settings")
	var speed_before = settings.get_value("animation_scale")
	settings.set_value("animation_scale", 0.0)
	var screen: Control = load("res://scenes/MinitelScreen.tscn").instantiate()
	root.add_child(screen)
	await process_frame
	screen._send()
	await create_timer(0.3).timeout
	check(get_processed_tweens().is_empty(), "with motion off nothing on the machine moves: %d still running" % get_processed_tweens().size())
	check(float(screen._glow.material.get_shader_parameter("rest")) > 0.1 and screen._glow.material.get_shader_parameter("clock") == null and screen._ring == 1.0, "with motion off the sap is lit, and the glass is still")
	check(screen.one_hand("a.webp", "b.webp") and screen.one_hand("a.png", "b.png"), "two renders, or two drawings, go together")
	check(not screen.one_hand("a.png", "b.webp"), "a drawing is not given a render's light")
	screen.queue_free()
	await process_frame
	settings.set_value("animation_scale", speed_before)
	done()


## EVERY PAGE OF EVERY SERVICE FITS THE GLASS, which clips: a line too many is
## a joke without its end. Measured on the built tube, at the largest text.
func _test_every_page_fits_the_glass() -> void:
	var settings: Node = root.get_node("Settings")
	var speed_before = settings.get_value("animation_scale")
	settings.set_value("animation_scale", 0.0)
	root.size = Vector2i(1280, 720)
	var screen: Node = load("res://scenes/MinitelScreen.tscn").instantiate()
	root.add_child(screen)
	await process_frame
	var glass: Control = screen._lines_box.get_parent()
	# And the directory with everything in it, page after page.
	profile.set_stat("codes_heard", content.minitel_codes.keys())
	var codes: Array = [""] + content.minitel_codes.keys()
	for code in codes:
		screen._last = {} if code == "" else {"kind": minitel.OK, "code": code, "pages": minitel.pages(code, content.minitel_codes[code]), "lines": []}
		for p in screen._page_count():
			screen._page = p
			screen._fill_tube()
			await process_frame
			await process_frame
			var needs: float = screen._lines_box.position.y + screen._lines_box.get_combined_minimum_size().y
			check(needs <= glass.size.y, "%s page %d is %d tall on a glass of %d" % [code if code != "" else "the directory", p + 1, needs, glass.size.y])
	screen.queue_free()
	await process_frame
	settings.set_value("animation_scale", speed_before)
	done()


## THERE IS NO DIRECTORY until something has been found; then it is what was found
## and what was dialled, and nothing else.
func _test_the_directory_is_what_was_found() -> void:
	var screen: Node = load("res://scenes/MinitelScreen.tscn").instantiate()
	root.add_child(screen)
	await process_frame
	check(minitel.directory().is_empty(), "a new player has no directory, has %s" % [minitel.directory()])
	check(not _tube_text(screen).contains(minitel.SAY_DIRECTORY), "and the glass does not speak of one: %s" % _tube_text(screen))
	check(screen._found() == null, "nor does the panel")
	minitel.hear("METEO")
	minitel.submit("3615", "LOTO")
	minitel.submit("3615", "ATEL")
	check(minitel.directory() == (["METEO", "LOTO"] as Array[String]), "found then dialled, and no tools: %s" % [minitel.directory()])
	screen._fill_tube()
	await process_frame
	check(_tube_text(screen).contains("METEO") and _tube_text(screen).contains("LOTO"), "the glass lists them: %s" % _tube_text(screen))
	# Built for the asking and hung nowhere, so it is this test's to free.
	var found: Node = screen._found()
	var keys: Array = found.find_children("*", "Button", true, false).map(func(b): return b.text)
	found.free()
	check(keys == ["METEO"], "what is not tried yet has a key: %s" % [keys])
	screen.queue_free()
	await process_frame
	root.get_node("Mode").unlocked = false
	root.get_node("Mode").work = false
	done()


## EVERY `found` NAMES SOMETHING THAT EXISTS, and playing through it gives the code,
## with a note in both languages. One an hour, whatever that hour could give.
func _test_codes_turn_up_where_they_say() -> void:
	var names := {"sitter": content.sitters.map(func(s): return s["name"]) + [content.boss["name"]],
		"sign": content.signs.map(func(s): return s["k"]), "event": run.ordinary_events().map(func(e): return e["title"]),
		"code": content.minitel_codes.keys(), "shop": [true], "secret": content.secrets.keys()}
	var found := 0
	for code in content.minitel_codes:
		var rec: Dictionary = content.minitel_codes[code]
		check(minitel.normalise(code) == code, "%s cannot be typed" % code)
		for other in rec.get("also", []):
			check(minitel.resolve(other) == code, "%s should reach %s" % [other, code])
		var where: Dictionary = rec.get("found", {})
		if where.is_empty():
			continue
		found += 1
		check(str(rec.get("note", "")) != "", "%s is found on nothing in particular" % code)
		var key: String = where.keys()[0]
		check(where.size() == 1 and names.has(key) and names[key].has(where[key]), "%s is found at %s, which is nowhere" % [code, where])
		profile.reset()
		if key == "code":
			minitel.submit("3615", where[key])
		elif key == "secret":
			root.get_node("Secrets")._solve(where[key])
		else:
			run.state = run.fresh()
			run.state["night"] = 0
			run.state["step"] = 0
			match key:
				"sitter": run.state["res"] = {"kind": "win", "sitter": {"name": where[key]}}
				"sign":
					run.state["res"] = {"kind": "win", "sitter": {"name": "nobody"}}
					run.state["f"] = {"quirk": {"k": where[key]}}
				_:
					run.state["screen"] = "pick"
					run.state["log"] = [{"kind": "break", "shop": key == "shop", "title": str(where[key])}]
			run.state_changed.emit()
			run.state_changed.emit()
			check(minitel.heard_of().size() == 1, "%s: one an hour, even drawn twice: %s" % [where, minitel.heard_of()])
			# A place with more than one gives the next on another visit.
			for hour in range(1, 5):
				run.state["step"] = hour
				run.state["log"] = run.state["log"] + run.state["log"].slice(0, 1) if key in ["event", "shop"] else []
				run.state_changed.emit()
		check(minitel.heard_of().has(code), "%s should turn up at %s: %s" % [code, where, minitel.heard_of()])
	check(found > 20, "most services should be there to find, %d are" % found)
	done()


## The keys are in the window, whatever shape the picture beside them is.
func _test_the_panel_is_in_the_window() -> void:
	root.size = Vector2i(1280, 720)
	var screen: Node = load("res://scenes/MinitelScreen.tscn").instantiate()
	root.add_child(screen)
	await process_frame
	await process_frame
	for b in screen.find_children("*", "PanelContainer", true, false):
		check(b.get_global_rect().end.x <= 1280.0 and b.get_global_rect().end.y <= 720.0, "%s is out of the window: %s" % [b.name, b.get_global_rect()])
	var tube: Control = screen.find_child("Glass", true, false)
	check(tube.get_global_rect().position.x >= 0.0, "and so is the glass: %s" % tube.get_global_rect())
	screen.queue_free()
	await process_frame
	done()


## A real reading, played to its end, hands over a real slip.
func _test_somebody_going_home_whole_leaves_one() -> void:
	run.state = run.fresh()
	run.pick_reader(0)
	var who: Dictionary = content.sitters[0]
	run.start_fight({"sitter": who, "quirk": content.signs[0], "kind": "normal"})
	check(minitel.heard_of().is_empty(), "nothing is found by somebody sitting down")
	run.win(run.state["f"])
	check(minitel.heard_of().size() == 1, "one is found when they go home whole: %s" % [minitel.heard_of()])
	var home: Node = load("res://scenes/ResultScreen.tscn").instantiate()
	root.add_child(home)
	await process_frame
	await process_frame
	var slip: Control = root.get_node("Slips").showing()
	check(slip != null, "and it is shown on a slip of paper")
	if slip != null:
		var said: String = " ".join(slip.find_children("*", "Label", true, false).map(func(l): return l.text))
		check(said.contains(minitel.heard_of()[0]), "with the number on it: %s" % said)
	root.get_node("Slips").clear()
	home.queue_free()
	profile.reset()
	run.lose(run.state["f"], "test")
	check(minitel.heard_of().is_empty(), "nobody who leaves as they came leaves one")
	done()


## A code remembered from when there were only four letters is the same service.
func _test_an_old_code_is_still_known() -> void:
	profile.set_stat("codes_entered", ["METE", "METEO", "HORO"])
	check(minitel.entered() == ["METEO", "HOROSCOPE"], "by the name it has now, once: %s" % [minitel.entered()])
	check(minitel.submit("3615", "mete")["code"] == "METEO", "and the old spelling still answers")
	done()


## EVERY PICTURE A PAGE NAMES IS THERE, and is on the page that names it.
func _test_pictures_come_up() -> void:
	var art: Node = root.get_node("Art")
	var settings: Node = root.get_node("Settings")
	var speed_before = settings.get_value("animation_scale")
	settings.set_value("animation_scale", 0.0)
	var screen: Node = load("res://scenes/MinitelScreen.tscn").instantiate()
	root.add_child(screen)
	await process_frame
	var seen := 0
	for code in content.minitel_codes:
		var ids: Array = minitel.pictures(code)
		var pages: Array = minitel.pages(code, content.minitel_codes[code])
		check(ids.size() == pages.size(), "%s has %d pages and %d places for a picture" % [code, pages.size(), ids.size()])
		for p in ids.size():
			screen._last = {"kind": minitel.OK, "code": code, "pages": pages}
			screen._page = p
			var on: Control = screen._picture()
			check((on != null) == (ids[p] != ""), "%s page %d should%s have a picture" % [code, p + 1, "" if ids[p] != "" else " not"])
			if on != null:
				seen += 1
				check(art.load_texture(art.path_of(ids[p])) != null, "%s names a picture that is not there: %s" % [code, ids[p]])
				on.free()
	check(seen > 0, "some service should have a picture")
	screen.queue_free()
	await process_frame
	settings.set_value("animation_scale", speed_before)
	done()


func _tube_labels(screen: Node) -> Array:
	return screen._lines_box.get_children().filter(func(c): return c is Label and not c.is_queued_for_deletion())


func _tube_text(screen: Node) -> String:
	return " / ".join(_tube_labels(screen).map(func(l): return l.text))


func _all_shown(screen: Node) -> bool:
	return _tube_labels(screen).all(func(l): return l.visible_characters == -1 or l.visible_characters >= l.get_total_character_count())
