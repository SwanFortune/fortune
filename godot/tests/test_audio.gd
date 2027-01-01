## Headless test for the audio layer.
##   godot --headless --path godot -s tests/test_audio.gd
##
## Runs under the dummy audio driver, so nothing is heard — what is under test
## is the wiring, which is the part that breaks silently:
##   - Audio.EVENTS and data/base/sounds.json cover exactly the same keys. A
##     renamed event would otherwise just stop making a sound, and a registry
##     entry for an event nobody fires would sit there looking like it worked;
##   - every registered sound resolves to a file that actually loads;
##   - an unknown event, and a registered sound whose file is missing, are both
##     silence rather than an error — the same contract Art.gd has for missing
##     art, and the reason the game is playable with no audio at all;
##   - the sounds registry rides the mod pipeline like every other category;
##   - each moment plays on the bus its volume slider drives. Three sliders are
##     only worth having if the sounds are actually split between them, and a
##     sound on the wrong bus is exactly the kind of thing nobody notices until
##     someone turns a slider down and the wrong things go quiet;
##   - what play() decides (which take, too soon, climbing), and what Audio notices for
##     itself: somebody coming in, going home, a card taken back;
##   - what can be measured in the files. Nobody has listened to them.
extends "res://tests/harness.gd"

var content: Node
var audio: Node


func setup() -> void:
	content = root.get_node("Content")
	audio = root.get_node("Audio")
	content.reload()


func summary() -> String:
	return "%d sound(s) and %d cue(s) registered" % [content.sounds.size(), content.music.size()]


## The drift guard. Audio.EVENTS is the authority on what the game announces;
## sounds.json is what it plays. Either list growing without the other is a
## bug that makes no noise — literally.
func _test_events_and_registry_agree() -> void:
	for event in audio.EVENTS:
		check(content.sounds.has(event),
			"Audio.EVENTS has '%s' but sounds.json does not — that moment is silent" % event)
	for key in content.sounds:
		check(audio.EVENTS.has(key),
			"sounds.json has '%s' but nothing fires it — dead registry entry" % key)
	done()


func _test_every_sound_resolves() -> void:
	for event in content.sounds:
		for take in audio.takes_of(event, content.sounds[event]).size():
			var stream = audio._stream_for(event, content.sounds[event], take)
			check(stream != null, "'%s' resolves to nothing at take %d — check its file" % [event, take + 1])
	done()


## The whole point of the fallback: no audio present must be a quiet game, not
## a broken one.
func _test_missing_and_unknown_are_silent() -> void:
	audio.play("no_such_event_at_all")
	audio.reload()
	# A registered sound whose file has gone (a mod uninstalled, an asset not
	# yet delivered) takes the same path.
	var stream = audio._stream_for("ghost", {"file": "res://assets/audio/does-not-exist.wav"})
	check(stream == null, "a missing file should resolve to null, got %s" % stream)
	audio.play("ghost")
	check(true, "reaching here at all means neither call errored")
	done()


## `sounds` rides the ordinary content pipeline, so a mod repoints one the same
## way it overrides a card — including pointing at its own folder.
##
## Deliberately checks this through Content rather than by instantiating
## ModLoader: a `-s` script is compiled before autoload globals are registered,
## and ModLoader names Workshop directly, so `ModLoader.new()` here fails to
## compile the whole test file. That is the same trap Nav.gd's header
## describes, and it is easy to walk into twice.
func _test_registry_is_moddable() -> void:
	check(not content.sounds.is_empty(), "sounds should have come through the registry pipeline")
	check(content.registries.has("sounds"), "'sounds' should be a registry like any other")

	# A res:// or user:// path is taken as-is; a bare filename resolves under
	# assets/audio/. Both matter: the first is how a mod ships its own audio.
	var own: AudioStream = audio._stream_for("x", {"file": "res://assets/audio/card_lay.wav"})
	check(own != null, "an explicit res:// path should load")
	audio.reload()
	var bare: AudioStream = audio._stream_for("x", {"file": "card_lay.wav"})
	check(bare != null, "a bare filename should resolve under assets/audio/")
	audio.reload()
	done()


## Interface moments on the UI bus, everything else on SFX. Played for real
## (under the dummy driver) and the voice inspected, rather than reading
## UI_EVENTS back at itself — the question is what play() does, not what the
## table says.
func _test_events_reach_the_right_bus() -> void:
	for event in audio.EVENTS:
		audio.play(event)
		# play() advances _next after using a voice, so the one it just used is
		# the previous index.
		var voice: AudioStreamPlayer = audio._players[(audio._next - 1 + audio.VOICES) % audio.VOICES]
		var want := "UI" if audio.UI_EVENTS.has(event) else "SFX"
		check(voice.bus == want, "'%s' should play on %s, played on %s" % [event, want, voice.bus])
		check(AudioServer.get_bus_index(voice.bus) >= 0, "bus '%s' should exist" % voice.bus)
	done()


## THE LOOPING HALF. Same promise as the one-shots: every cue the registry lists
## has to resolve to a real stream, or it is a track in a manifest that plays
## silence and nobody would ever know.
func _test_every_cue_resolves() -> void:
	check(not content.music.is_empty(), "there should be music and room tone registered")
	for cue in content.music:
		var rec: Dictionary = content.music[cue]
		check(str(rec.get("kind", "")) in ["music", "ambience"],
			"%s should say whether it is music or ambience, got '%s'" % [cue, rec.get("kind", "")])
		check(audio._loop_stream(cue, rec) != null,
			"%s is in the registry and resolves to nothing — it would play silence" % cue)
	done()


## ASKING FOR WHAT IS ALREADY PLAYING MUST COST NOTHING. Nav cues on every
## screen change, so "the same music as the last screen" is the common case; if
## that restarted the track, walking between two menus would stutter the score.
##
## And a real change has to be a CROSSFADE, which means the outgoing player is
## still audible while the incoming one comes up — checked as "two players, both
## carrying something" rather than by listening, which a headless test cannot do.
func _test_a_cue_is_idempotent_and_crossfades() -> void:
	audio.hush()
	audio.music("parlour")
	var pair: Array = audio._loops["music"]
	var up: AudioStreamPlayer = pair[0] if pair[0].playing else pair[1]
	check(up.playing, "asking for a track should start one playing")
	var stream := up.stream

	audio.music("parlour")
	check(up.stream == stream and up.playing,
		"asking again for what is playing must not restart it")

	audio.music("the_table")
	var other: AudioStreamPlayer = pair[1] if up == pair[0] else pair[0]
	check(other.playing, "a change should bring the other player up")
	check(up.playing, "and leave the old one running while it fades — that is the crossfade")
	check(str(audio.playing["music"]) == "the_table",
		"the channel should know what it is on, says '%s'" % audio.playing["music"])

	# A cue nothing is written for leaves what is playing alone, rather than
	# dropping the score to silence for a screen somebody forgot to fill in.
	audio.music("no_such_track")
	check(str(audio.playing["music"]) == "the_table",
		"an unwritten cue should change nothing, went to '%s'" % audio.playing["music"])
	audio.hush()
	done()


## EVERY SCREEN'S CUE NAMES A REAL TRACK. Nav's table is written by hand and a
## typo in it is silence on one screen — the exact failure this whole file
## exists to make impossible for the one-shots.
func _test_every_screen_asks_for_music_that_exists() -> void:
	var nav: Node = root.get_node("Nav")
	for path in nav.MUSIC_FOR:
		var cue: String = str(nav.MUSIC_FOR[path])
		check(content.music.has(cue),
			"%s asks for music '%s', which is not in the registry" % [path, cue])
	check(content.music.has(nav.AMBIENCE_DEFAULT),
		"the default room tone '%s' is not in the registry" % nav.AMBIENCE_DEFAULT)
	# The mayor's track is asked for by who is at the door rather than by a
	# screen, so it is in neither table and still has to exist.
	check(content.music.has("the_mayor"), "the mayor's own track should be registered")
	done()


## EVERY ENTRY SAYS WHETHER IT IS REAL YET, in a word the game knows.
##
## `status` is written into all seventeen entries and documented in Audio.gd's
## header as the reason the field exists — and nothing read it, so a typo
## ("finaal"), a missing field, or a fourth word somebody invented were all the
## same as saying "placeholder" and all silent. The credits now count against
## this field, which is the first thing that would have shown the mistake, and
## only after it had shipped.
func _test_every_entry_states_a_known_status() -> void:
	for where in [["sounds.json", content.sounds], ["music.json", content.music]]:
		for key in where[1]:
			var rec: Dictionary = where[1][key]
			var st := str(rec.get("status", ""))
			check(st != "", "%s: '%s' does not say whether it is a placeholder or the real thing" % [where[0], key])
			check(st == "" or audio.STATUSES.has(st),
				"%s: '%s' is marked '%s', which is not one of %s" % [where[0], key, st, audio.STATUSES.keys()])
	done()


## WHAT A COMPOSER DELIVERS AND WHAT THE GAME PLAYS ARE THE SAME FILE.
##
## The exact counterpart of test_art.gd's manifest reconciliation, and it exists
## for the same reason: seventeen cues will be recorded over weeks by somebody
## who will not run this suite, and EVERY WAY OF GETTING IT WRONG IS SILENT. A
## file named the_evening.ogg when the registry expects a name it has to look up,
## a track dropped into assets/audio/music/ because that seemed tidier, a `file`
## key pointing at a path that no longer exists — the loader returns null, the
## contract at the top of Audio.gd turns that into silence, and the game sounds
## exactly as it did before the file arrived.
##
## Two directions, and the first is the one nothing covered:
##
##   - a file under assets/audio/ that no cue names is a delivery nobody will
##     ever hear. Every other test here starts from the registry and can only
##     ever find cues with no file, never files with no cue;
##   - an entry the registry calls delivered with no file behind it is the same
##     mistake from the other end.
##
## The paths come from Audio.sound_path()/loop_path() — the game's own rule, not
## a second copy of it in here that would agree with the wrong answer.
##
## PASSES ON AN EMPTY assets/audio, which is a state this is meant to survive.
func _test_delivered_audio_and_the_registries_agree() -> void:
	var wanted := {}          # path -> [cue name, entry, which registry]
	for event in content.sounds:
		for path in audio.takes_of(event, content.sounds[event]):
			wanted[path] = [event, content.sounds[event], "sounds.json"]
	for cue in content.music:
		wanted[audio.loop_path(cue, content.music[cue])] = [cue, content.music[cue], "music.json"]

	var delivered := {}
	for path in _audio_files(audio.AUDIO_ROOT):
		if not wanted.has(path):
			check(false, ("%s is in assets/audio/ and no cue names it — the game will never play it. "
				+ "A cue with no \"file\" is looked for at assets/audio/<cue>.wav (or .ogg for a loop), "
				+ "so check the name against data/base/sounds.json and data/base/music.json.") % path)
			continue
		delivered[path] = true

	for path in wanted:
		var cue: String = str(wanted[path][0])
		var status := str(wanted[path][1].get("status", audio.UNDELIVERED))
		if status != audio.UNDELIVERED and not delivered.has(path):
			check(false, "%s calls '%s' '%s' and there is no file at %s"
				% [wanted[path][2], cue, status, path])
	done()


## THE GUIDE AND THE CODE OFFER THE SAME WORDS.
##
## docs/SOUND_GUIDE.md is what a composer reads and Audio.STATUSES is what the
## game accepts, and they had already drifted: the guide said `status` was
## "placeholder or final" while music.json's own comment offered a third,
## `wip`. Somebody with a take recorded but not mixed had no word for it in the
## document they were working from, and the word that does work was written down
## somewhere they would never look.
func _test_the_guide_states_the_same_vocabulary() -> void:
	var guide := FileAccess.get_file_as_string("res://docs/SOUND_GUIDE.md")
	check(guide != "", "docs/SOUND_GUIDE.md should be readable")
	for st in audio.STATUSES:
		check(guide.contains("`%s`" % st),
			"docs/SOUND_GUIDE.md never offers `%s`, which is a status the game accepts" % st)
	done()


## The credits screen reports the audio it can SEE.
##
## Its "Music and sound" line was a sentence typed once, saying everything was a
## placeholder — which is the sort of claim that is true when written and false
## for the rest of the project. See Version._art_and_sound().
func _test_the_credits_count_the_audio_rather_than_claiming() -> void:
	# Autoload names do not resolve in a `-s` script — see CLAUDE.md. Both of
	# these have to come through root.get_node().
	var version: Node = root.get_node("Version")
	var i18n: Node = root.get_node("I18n")
	var summary: Dictionary = audio.status_summary()
	var counted := 0
	for st in summary:
		counted += int(summary[st])
	check(counted == content.sounds.size() + content.music.size(),
		"the summary should count every cue in both registries: %d counted, %d registered"
		% [counted, content.sounds.size() + content.music.size()])

	# The counts are the workshop's (Mode.gd): asked for in the view that has
	# them, rather than whichever view this machine was left in.
	var mode: Node = root.get_node("Mode")
	var was: bool = mode.work
	var unlocked_before: bool = mode.unlocked
	mode.unlocked = true
	mode.work = true
	var said := ""
	for block in version.credits():
		if str(block[0]) == i18n.t("ART AND SOUND"):
			said = "\n".join(PackedStringArray(block[1]))
	check(said != "", "the credits should still have an art-and-sound block")
	check(said.contains(str(counted)),
		"the credits should say how many cues there are (%d); they say:\n%s" % [counted, said])
	mode.work = was
	mode.unlocked = unlocked_before
	done()


# ── what play() decides ──────────────────────────────────────────────────

func before_each(_which: String) -> void:
	audio._last_at.clear()
	audio._due.clear()
	audio.played.clear()
	audio._awake = true


func _voice() -> AudioStreamPlayer:
	return audio._players[(audio._next - 1 + audio.VOICES) % audio.VOICES]


## The one thing that gives a machine away is the same sound twice running.
func _test_no_take_comes_twice_running() -> void:
	var several := 0
	for event in content.sounds:
		var rec: Dictionary = content.sounds[event]
		if audio.takes_of(event, rec).size() < 2:
			continue
		several += 1
		var heard := {}
		var last: AudioStream = null
		for i in 40:
			audio._last_at.clear()
			audio.play(event)
			check(_voice().stream != last, "'%s' played the same take twice running" % event)
			last = _voice().stream
			heard[last] = true
		check(heard.size() == audio.takes_of(event, rec).size(), "'%s' has a take nobody ever hears" % event)
	for event: String in ["card_draw", "card_lay", "knock", "ui_move", "step"]:
		check(int(content.sounds[event].get("takes", 1)) >= 3, "'%s' comes often and wants several takes" % event)
	check(several >= 5, "only %d moments have more than one take" % several)
	done()


## A READING LANDS ONCE. It is announced as it lands and again as the screen changes, half
## a second later, and both used to be heard.
func _test_a_second_one_inside_the_gap_is_not_heard() -> void:
	audio.play("reading_resolve")
	audio.play("reading_resolve")
	check(int(audio.played.get("reading_resolve", 0)) == 1, "one reading was heard %d times" % audio.played.get("reading_resolve", 0))
	audio.play("knock")
	audio.play("knock")
	check(int(audio.played.get("knock", 0)) == 2, "two knocks are two knocks")
	done()


## A card laid is not a button pressed and a card laid.
func _test_a_card_stands_in_for_the_click_that_laid_it() -> void:
	audio.play("ui_press")
	var click := _voice()
	check(click.playing, "the click should have started")
	audio.play("card_lay")
	check(not click.playing, "the click is still there under the card")
	check(_voice().playing, "and the card is not")
	done()


## The line climbs as it holds, never past the top of the box, and begins again after.
func _test_the_line_climbs() -> void:
	var was := 0.0
	for i in 5:
		audio.play("card_link")
		check(_voice().pitch_scale > was, "link %d did not climb" % (i + 1))
		was = _voice().pitch_scale
	for i in 9:
		audio.play("card_link")
	check(_voice().pitch_scale <= 2.01, "the line climbed to %.2f times its first note, which is shrill" % _voice().pitch_scale)
	audio._last_at["card_link"] = Time.get_ticks_msec() - 10000
	audio.play("card_link")
	check(is_equal_approx(_voice().pitch_scale, 1.0), "a new line should begin at the bottom")
	done()


## A browser keeps what it is asked for until it is touched, and lets it all go at once.
func _test_nothing_is_kept_for_the_first_touch() -> void:
	var at: int = audio._next
	audio._awake = false
	audio.set_process_input(true)
	audio.play("knock")
	check(audio._next == at, "a sound was handed to a browser that cannot play it yet")
	var tap := InputEventScreenTouch.new()
	tap.pressed = true
	audio._input(tap)
	audio.play("knock")
	check(audio._next != at, "and after the first touch there is still nothing")
	done()


# ── what is noticed ──────────────────────────────────────────────────────

## What sparks and shakes is heard, on the same instant, by the name feel.json gives.
func _test_what_feel_does_is_heard() -> void:
	var feel: Node = root.get_node("Feel")
	var named := 0
	for moment in content.feel:
		var said := str(content.feel[moment].get("sound", ""))
		if said == "":
			continue
		named += 1
		check(content.sounds.has(said), "feel.json gives '%s' the sound '%s', which nothing defines" % [moment, said])
		audio._last_at.clear()
		audio.played.clear()
		feel.clock += 0.01
		feel.play(moment)
		await process_frame
		await process_frame
		check(int(audio.played.get(said, 0)) == 1, "'%s' was felt, and '%s' heard %d times" % [moment, said, audio.played.get(said, 0)])
	check(named >= 6, "feel.json names only %d sounds" % named)
	done()


## Audio looks at one thing on each of three screens, by its name there. Renamed, it would
## read null for ever and that moment would go quiet.
func _test_the_screens_still_keep_what_is_watched() -> void:
	for path in audio.WATCHED:
		var there: Node = load(path).instantiate()
		var has: Array = there.get_property_list().map(func(p): return p["name"])
		for w in audio.WATCHED[path]:
			check(w[0] in has, "%s has no '%s' any more, so '%s' is never heard" % [path, w[0], w[1]])
			check(audio.EVENTS.has(w[1]), "'%s' is not a moment" % w[1])
		there.free()
	done()


func _a_visit() -> Node:
	var run: Node = root.get_node("Run")
	run.state = run.fresh("a visit")
	run.pick_reader(0)
	run.take_pick(0)
	var who: Array = range(run.state["options"].size()).filter(func(i): return run.state["options"][i]["kind"] != "break")
	run.choose(who[0])
	check(str(run.state.get("screen", "")) == "read", "somebody should be sitting down, and the screen is '%s'" % run.state.get("screen", ""))
	audio._visit = ""
	return run


## SOMEBODY COMES IN: the door, the paper, two feet, the chair, the door. And only once,
## however many times their screen is built. With motion off, the chair says so and that
## is all: there is no walk to hear.
func _test_somebody_comes_in() -> void:
	var settings: Node = root.get_node("Settings")
	var speed: float = float(settings.get_value("animation_scale"))
	for motion: bool in [true, false]:
		settings.set_value("animation_scale", 1.0 if motion else 0.0)
		_a_visit()
		audio.played.clear()
		change_scene_to_file("res://scenes/Reading.tscn")
		await create_timer(1.5).timeout
		var want := {"door_open": 1, "unfold": 1, "step": 2, "sit": 1, "door_shut": 1} if motion else {"door_open": 0, "step": 0, "sit": 1}
		for event in want:
			check(int(audio.played.get(event, 0)) == want[event], "motion %s: '%s' was heard %d times and not %d"
				% ["on" if motion else "off", event, audio.played.get(event, 0), want[event]])
		audio.played.clear()
		audio._last_at.clear()
		change_scene_to_file("res://scenes/Reading.tscn")
		await create_timer(0.3).timeout
		check(not audio.played.has("door_open") and not audio.played.has("sit"), "they came in twice")
	settings.set_value("animation_scale", speed)
	var arrive: float = load("res://scenes/Sitter.gd").ARRIVE
	for c in audio.COMES_IN:
		check(c[0] <= arrive, "'%s' is heard at %.2f, after they have sat down" % [c[1], c[0]])
	done()


## AND GOES HOME: their feet are heard on the drawings Sitter.gd puts them down on.
func _test_somebody_goes_home() -> void:
	var people: GDScript = load("res://scenes/Sitter.gd")
	for how: Array in [["sitter_win", people.HOME, 3], ["sitter_lose", people.AWAY, 4]]:
		audio._due.clear()
		audio._last_at.clear()
		var feel: Node = root.get_node("Feel")
		audio.play(how[0])
		var feet: Array = audio._due.filter(func(d): return d[1] == "step")
		check(feet.size() == how[2], "'%s' walks out in %d steps" % [how[0], feet.size()])
		for i in feet.size():
			var t: float = float(feet[i][0]) - feel.clock
			var way := smoothstep(0.0, float(how[1][1]), t - float(how[1][0]))
			check(absf(way - float(i + 1) / how[2]) < 0.01, "'%s': foot %d falls at %.2f of the way" % [how[0], i + 1, way])
		check(audio._due.any(func(d): return d[1] == "door_shut"), "'%s': nobody shut the door" % how[0])
	audio._due.clear()
	done()


## A card taken back and a mark put on are heard off the state of the run, and a new run
## or a loaded one is neither.
func _test_what_changes_in_the_run_is_heard() -> void:
	var run: Node = _a_visit()
	var f: Dictionary = run.state["f"]
	f["energy"] = 9
	var card: Dictionary = f["hand"].filter(func(c): return not c.has("draw"))[0]
	run.lay_card(card["uid"])
	audio.played.clear()
	run.unlay()
	check(int(audio.played.get("card_back", 0)) == 1, "a card came back to the hand in silence")
	run.state["marks"] = run.state["marks"] + [content.marks[0]]
	run.state_changed.emit()
	audio._say_what_is_due()
	check(int(audio.played.get("mark_on", 0)) == 1, "a mark went on in silence")
	audio.played.clear()
	audio._last_at.clear()
	run.state = run.fresh("another")
	run.state["marks"] = [content.marks[0], content.marks[1], content.marks[2]]
	run.state_changed.emit()
	audio._say_what_is_due()
	check(not audio.played.has("mark_on"), "a run that was begun put its marks on again")
	# CONTINUE begins nothing: the evening is the same number and only the seed is not.
	audio._last_at.clear()
	var loaded: Dictionary = run.state.duplicate(true)
	loaded["seed"] = "off the disk"
	loaded["marks"] = content.marks.slice(0, 5)
	run.state = loaded
	run.state_changed.emit()
	audio._say_what_is_due()
	check(not audio.played.has("mark_on"), "a run that was loaded put its marks on again")
	done()


## THE HAND IS SWEPT ONCE A READING. What was discarded stays said until a card is laid,
## and every screen built before that (back from the Minitel, the settings) swept it again.
func _test_the_hand_is_swept_once() -> void:
	var run: Node = _a_visit()
	run.state["f"]["_justDiscarded"] = ["Pour The Tea"]
	for time in 2:
		audio.played.clear()
		audio._last_at.clear()
		var reading: Node = load("res://scenes/Reading.tscn").instantiate()
		root.add_child(reading)
		check(int(audio.played.get("card_discard", 0)) == (1 if time == 0 else 0), "screen %d of one reading swept the hand %d times" % [time, audio.played.get("card_discard", 0)])
		reading.free()
		await process_frame
	run.state = run.fresh()
	done()


## NOTHING GOT THROUGH, and it did not sound as if it had.
func _test_a_reading_held_off_sounds_held_off() -> void:
	var run: Node = _a_visit()
	var f: Dictionary = run.state["f"]
	f["cross"] = []
	audio.play("reading_resolve")
	check(audio.played.has("reading_held") and not audio.played.has("reading_resolve"), "a reading that reached nobody rang: %s" % audio.played)
	check(audio._due.is_empty(), "and light ran down a face it never reached")
	audio.played.clear()
	audio._last_at.clear()
	f["denial"] = 0
	f["energy"] = 9
	f["hand"][0]["bonusFlat"] = 50
	run.lay_card(f["hand"][0]["uid"])
	audio.play("reading_resolve")
	check(audio.played.has("reading_resolve"), "one that did reach them was held: %s" % audio.played)
	check(audio._due.any(func(d): return d[1] == "light_runs"), "and no light ran")
	run.state = run.fresh()
	done()


## THE ROOM WARMS AS THEY DO. Two players on one clock, and the volume of the second is
## how mended they are; both gone when the table is.
func _test_the_music_follows_them() -> void:
	var run: Node = _a_visit()
	audio.hush()
	audio.music("the_table")
	var warm: AudioStreamPlayer = audio._layers["the_table_warm"]["player"]
	check(warm.playing, "the warm half of the table's music never started")
	var at := []
	for hp in [0.0, 0.5, 1.0]:
		run.state["f"]["hp"] = run.state["f"]["max"] * hp
		for i in 200:
			audio._follow(0.1)
		at.append(warm.volume_db)
	check(at[0] < -55.0, "nobody is mended and it is already warm (%.1f dB)" % at[0])
	check(at[1] > at[0] + 20.0 and at[2] > at[1] + 3.0, "it does not follow them: %s" % [at])
	check(is_equal_approx(at[2], float(content.music["the_table_warm"]["gain_db"])), "whole, it should be all there")
	audio.music("the_evening")
	for i in 200:
		audio._follow(0.1)
	check(not warm.playing, "they have gone and it is still playing")
	run.state = run.fresh()
	audio.hush()
	done()


# ── what is in the files ─────────────────────────────────────────────────
#
# Nobody has listened to these. What can be measured is held here, so that a sound made
# again, or a recording dropped in, cannot be late, clipped, cut off, or twice as loud as
# the one beside it. tests/hear_sounds.py is the longer look.

## `seconds` of `stream` as it is mixed, left ear. Past the end of a loop, round it.
func _mixed(stream: AudioStream, seconds: float) -> PackedFloat32Array:
	var playback := stream.instantiate_playback()
	playback.start()
	var got := playback.mix_audio(1.0, int(seconds * AudioServer.get_mix_rate()))
	var out := PackedFloat32Array()
	for v in got:
		out.append(v.x)
	return out


func _db(v: float) -> float:
	return linear_to_db(maxf(v, 0.00001))


func _test_every_sound_is_fit_to_play() -> void:
	var rate := AudioServer.get_mix_rate()
	for event in content.sounds:
		var levels: Array[float] = []
		for take in audio.takes_of(event, content.sounds[event]).size():
			var called := "%s, take %d" % [event, take + 1]
			var stream: AudioStream = audio._stream_for(event, content.sounds[event], take)
			var x := _mixed(stream, stream.get_length())
			var top := 0.0
			for v in x:
				top = maxf(top, absf(v))
			check(_db(top) <= -2.5 and _db(top) >= -20.0, "%s: its peak is %.1f dB" % [called, _db(top)])
			var first := 0
			while first < x.size() and absf(x[first]) < top * 0.1:
				first += 1
			check(first / rate < 0.09, "%s: %d ms of nothing before it, which reads as a slow game" % [called, 1000.0 * first / rate])
			var sum := 0.0
			for i in range(maxi(0, x.size() - int(0.004 * rate)), x.size()):
				sum = maxf(sum, absf(x[i]))
			check(sum < top * 0.05 and absf(x[0]) < top * 0.05, "%s: it is cut off, which clicks" % called)
			var all := 0.0
			for v in x:
				all += v * v
			levels.append(_db(sqrt(all / x.size())))
		check(levels.max() - levels.min() < 3.5, "%s: one take is %.1f dB louder than another" % [event, levels.max() - levels.min()])
	for event: String in ["ui_move", "ui_press", "card_raise", "card_draw"]:
		check(audio._stream_for(event, content.sounds[event]).get_length() < 0.25, "'%s' comes often and is long" % event)
	done()


## The loop point is heard twice a minute for an hour. On a desktop the engine joins it on
## the exact sample; a browser starts the sound again a little late, and anything still
## sounding there is cut and struck again. So there must be nothing there to cut.
func _test_no_loop_clicks() -> void:
	var rate := AudioServer.get_mix_rate()
	for cue in content.music:
		var stream: AudioStream = audio._loop_stream(cue, content.music[cue])
		var long := stream.get_length()
		check(long >= 20.0, "'%s' comes round every %.0f seconds" % [cue, long])
		var x := _mixed(stream, long + 1.5)
		var top := 0.0
		for v in x:
			top = maxf(top, absf(v))
		var end := int(long * rate)
		var there := 0.0
		for i in range(end - int(0.012 * rate), end + int(0.012 * rate)):
			there = maxf(there, absf(x[i]))
		check(there < top * 0.01, "'%s' is still sounding where it comes round (%.1f%% of its loudest)" % [cue, 100.0 * there / top])
		var again := 0.0
		for i in range(end + int(0.5 * rate), x.size()):
			again = maxf(again, absf(x[i]))
		check(again > top * 0.03, "'%s' stopped at its end" % cue)
	var table: float = audio._loop_stream("the_table", content.music["the_table"]).get_length()
	check(is_equal_approx(audio._loop_stream("the_table_warm", content.music["the_table_warm"]).get_length(), table),
		"the two halves of the table's music are not of one length, and drift apart")
	done()


## THE PAGE IS DOWNLOADED ON PHONES. Packed, a .wav is a bit over a fifth of itself and an
## .ogg a tenth more than itself: measured in .godot/imported/.
func _test_the_sounds_weigh_little() -> void:
	var weight := 0.0
	for path in _audio_files(audio.AUDIO_ROOT):
		weight += FileAccess.open(path, FileAccess.READ).get_length() * (0.217 if path.ends_with(".wav") else 1.112)
	check(weight < 1350000.0, "the sounds weigh %.2f MB in the page, and 1.35 is what they may" % (weight / 1000000.0))
	done()


## Everything under assets/audio/ that could be a delivery — recursive, because a
## file dropped in a subfolder is a real way to get this wrong and is exactly the
## case a flat listing would report as nothing at all. `.import` files are
## Godot's, not the composer's.
func _audio_files(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	var d := DirAccess.open(dir_path)
	if d == null:
		return out
	d.list_dir_begin()
	var entry := d.get_next()
	while entry != "":
		var full := dir_path.path_join(entry)
		if d.current_is_dir():
			if not entry.begins_with("."):
				out.append_array(_audio_files(full))
		elif not entry.ends_with(".import") and not entry.ends_with(".md") and not entry.begins_with("."):
			out.append(full)
		entry = d.get_next()
	d.list_dir_end()
	return out
