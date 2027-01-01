## Settings screen. A category rail down the left, the chosen category's rows
## on the right, actions along the bottom.
##
## Every control is bound directly to a Settings key and takes effect
## immediately. There is no Apply button and no staged copy of the values,
## because Settings already persists on every change — and because a video
## setting you cannot see the result of until you press Apply is a video
## setting you cannot judge.
extends Control

## Loaded by path, not by `class_name` — a bare name does not resolve on a fresh
## clone. See autoload/Content.gd's header for why, and never change these back.
const UIKit := preload("res://scenes/UIKit.gd")
const Table := preload("res://scenes/Table.gd")


var _return_scene: String = "res://scenes/MainMenu.tscn"
var _section := 0


func _ready() -> void:
	if Nav.settings_return_scene != "":
		_return_scene = Nav.settings_return_scene
	_build()


func _build() -> void:
	for c in get_children():
		c.queue_free()

	var root := UIKit.root_control(Table.VIEW_WALL)
	add_child(root)
	var m := UIKit.margin(32)
	root.add_child(m)
	var outer := UIKit.vbox(12)
	m.add_child(outer)

	UIKit.page_column(outer, PAGE)
	var head := UIKit.page_head(I18n.t("SETTINGS"), _back)
	outer.add_child(head)

	var body := UIKit.hbox(14 if Shape.low() else 24)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(body)
	body.add_child(_rail())

	# The settings on a sheet, with what the one you are on does at the foot of it.
	var sheet := UIKit.vbox(6)
	var plate := UIKit.on_plate(sheet, 14 if Shape.low() else 20, 0.86)
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plate.size_flags_vertical = Control.SIZE_FILL
	body.add_child(plate)
	var scroll := UIKit.scroll()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sheet.add_child(scroll)
	var pane := UIKit.vbox(2 if Shape.low() else 8)
	pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(pane)
	_build_pane(pane)

	sheet.add_child(_help_line(pane))
	sheet.add_child(_actions())
	# The settings, not the rail: the section open and the one the highlight was on were
	# two marked lines beside each other.
	UIKit.focus_first(scroll, self)


## How wide the page is held, rail and sheet together.
const PAGE := 1040.0


## What the setting you are on does, in one place under all of them.
func _help_line(pane: Control) -> Control:
	var line := UIKit.block("", 13, UIKit.INK)
	line.name = "Help"
	line.custom_minimum_size.y = (36 if Shape.low() else 44) * UIKit.text_scale
	for row in pane.get_children():
		if not row.has_meta("help"):
			continue
		var say := func():
			if is_instance_valid(line):
				line.text = str(row.get_meta("help"))
		row.mouse_entered.connect(say)
		for c in row.find_children("*", "Control", true, false):
			c.mouse_entered.connect(say)
			if c.focus_mode != Control.FOCUS_NONE:
				c.focus_entered.connect(say)
	return line


# ── the rail ────────────────────────────────────────────────────────────

## The sections this view offers — see Mode.gd. The workshop's own two
## (the prototype's knobs, the mod packs) are not a player's.
func _sections() -> Array:
	var all := Settings.sections_for(Mode.is_work())
	# A browser has the window and the driver, and a page has no say in either.
	return all.filter(func(s): return str(s["id"]) != "video") if OS.has_feature("web") else all


func _rail() -> Control:
	var v := UIKit.vbox(4)
	v.custom_minimum_size.x = 170 * UIKit.text_scale
	var sections := _sections()
	_section = clampi(_section, 0, sections.size() - 1)
	for i in sections.size():
		var idx := i
		var b := UIKit.button(I18n.t(str(sections[i]["title"])), func(): _select(idx))
		UIKit.quiet(b, 17 if Shape.low() else 19)
		# The selected entry is gold and cannot be re-pressed. Disabling it is
		# what keeps keyboard focus from parking on the row that does nothing,
		# and it reads as "you are here" without needing a separate marker.
		if i == _section:
			b.disabled = true
		v.add_child(b)
	return v


func _select(index: int) -> void:
	_section = index
	_build()


# ── the panes ───────────────────────────────────────────────────────────

func _build_pane(v: VBoxContainer) -> void:
	var sections := _sections()
	_section = clampi(_section, 0, sections.size() - 1)
	match str(sections[_section]["id"]):
		"gameplay": _pane_gameplay(v)
		"video": _pane_video(v)
		"audio": _pane_audio(v)
		"interface": _pane_interface(v)
		"controls": _pane_controls(v)
		"language": _pane_language(v)
		"content": _pane_content(v)


func _pane_gameplay(v: VBoxContainer) -> void:
	v.add_child(UIKit.block(I18n.t(
		"These two are the knobs the original prototype exposed. Changing them rebalances the whole game — the defaults (3 and 5) are what everything else is tuned against."
	), 11, UIKit.DIM))
	v.add_child(UIKit.setting_slider(
		"start_energy", I18n.t("Energy per reading"),
		I18n.t("Base energy each reading, before any reader, relic, job or sign modifier. Default 3."),
		func(x): return str(x), true))
	v.add_child(UIKit.setting_slider(
		"hand_size", I18n.t("Hand size"),
		I18n.t("Base cards dealt each reading, before modifiers. Default 5."),
		func(x): return str(x), true))


func _pane_video(v: VBoxContainer) -> void:
	if Settings.owns_window():
		_the_window(v)
	v.add_child(UIKit.setting_slider(
		"max_fps", I18n.t("Frame rate cap"),
		I18n.t("Caps the whole main loop. Useful on a laptop — this game does not need 240 frames a second."),
		func(x): return I18n.t("unlimited") if int(x) <= 0 else str(x), true))
	v.add_child(UIKit.setting_slider(
		"ui_scale", I18n.t("Interface scale"),
		I18n.t("Magnifies the whole interface, spacing included. For text alone, see INTERFACE."),
		func(x): return "%d%%" % round(float(x) * 100.0)))


## What a phone and a browser decide for themselves.
func _the_window(v: VBoxContainer) -> void:
	var mode := str(Settings.get_value("window_mode"))
	v.add_child(UIKit.setting_choice(
		"window_mode", I18n.t("Window mode"),
		I18n.t("Borderless is a window the size of your screen with no frame — it alt-tabs faster than exclusive fullscreen."),
		Settings.WINDOW_MODES,
		[I18n.t("Windowed"), I18n.t("Borderless"), I18n.t("Fullscreen")],
		true, _build))
	# Real but inapplicable outside windowed mode, so the row is greyed rather
	# than hidden: it stays where the player last saw it, and the reason it is
	# unavailable is a sentence they can read.
	v.add_child(UIKit.setting_choice(
		"resolution", I18n.t("Window size"),
		I18n.t("Sizes larger than your screen are not offered.") if mode == "windowed"
			else I18n.t("Only applies in windowed mode."),
		Settings.available_resolutions(), Settings.available_resolutions(),
		mode == "windowed"))
	var names := [I18n.t("Off"), I18n.t("On"), I18n.t("Adaptive")]
	v.add_child(UIKit.setting_choice(
		"vsync", I18n.t("V-Sync"),
		I18n.t("On removes tearing. Adaptive tears rather than halving the frame rate when a frame is missed."),
		Settings.VSYNC_MODES,
		names, true, _build))
	# WHAT THE DRIVER ACTUALLY DID. V-Sync is the one video setting a driver may
	# simply refuse — Godot warns on the console, which no player reads, and the
	# row then shows a choice the machine is not honouring. Said out loud only
	# when the two disagree, so it is news rather than furniture.
	var got := Settings.vsync_actual()
	if got != "" and got != str(Settings.get_value("vsync")):
		v.add_child(UIKit.block(I18n.t(
			"Your graphics driver reports V-Sync is %s and will not change it."
		) % (names[Settings.VSYNC_MODES.find(got)] if got in Settings.VSYNC_MODES else got), 11, UIKit.GOLD))


func _pane_audio(v: VBoxContainer) -> void:
	v.add_child(UIKit.setting_slider(
		"master_volume", I18n.t("Master volume"),
		I18n.t("Everything, at once."),
		func(x): return _pct(x)))
	v.add_child(UIKit.setting_slider(
		"sfx_volume", I18n.t("Sound effects"),
		I18n.t("Cards, coins, the sitter arriving and leaving."),
		func(x): return _pct(x)))
	v.add_child(UIKit.setting_slider(
		"ui_volume", I18n.t("Interface sounds"),
		I18n.t("The click as focus moves and as a button is pressed. Playing on the keyboard, this is the sound you hear most."),
		func(x): return _pct(x)))
	# THE MUSIC AND THE ROOM. Both settings existed, both drove their buses,
	# and neither had a row: this pane still said there was no music slider
	# because there was no music, long after the music arrived. Found when the
	# settings rows were tagged with their keys and asked to cover their
	# sections (tests/test_settings.gd).
	v.add_child(UIKit.setting_slider(
		"music_volume", I18n.t("Music"),
		I18n.t("The score, which changes with where you are in the evening."),
		func(x): return _pct(x)))
	v.add_child(UIKit.setting_slider(
		"ambience_volume", I18n.t("The room"),
		I18n.t("The rain on the window, and the fire."),
		func(x): return _pct(x)))
	v.add_child(UIKit.setting_toggle("muted", I18n.t("Mute"), I18n.t("Silence everything.")))
	if Mode.is_work():
		v.add_child(UIKit.block(I18n.t(
			"Every sound and every piece of music is still a placeholder. See docs/SOUND_GUIDE.md."
		), 11, UIKit.DIM))


func _pane_interface(v: VBoxContainer) -> void:
	v.add_child(UIKit.setting_choice(
		"animation_scale", I18n.t("Game speed"),
		I18n.t("How fast cards deal, bars fill and values pulse. INSTANT skips the motion entirely and jumps to each end state."),
		Settings.ANIMATION_SPEEDS,
		[I18n.t("1x"), I18n.t("2x"), I18n.t("4x"), I18n.t("Instant")]))
	v.add_child(UIKit.setting_slider(
		"text_scale", I18n.t("Text size"),
		I18n.t("Makes the words bigger without magnifying the layout around them. Cards grow to match."),
		func(x): return _pct(x)))
	v.add_child(UIKit.setting_toggle(
		"high_contrast", I18n.t("High contrast"),
		I18n.t("A black ground, white text, and stronger secondary text. The game's usual dim greys are a deliberate look and hard to read for some people."),
		func(_p): _build()))
	v.add_child(UIKit.setting_toggle(
		"particles", I18n.t("Particles"),
		I18n.t("Sparks, dust and embers around the cards. Always off when the game speed is Instant.")))
	v.add_child(UIKit.setting_toggle(
		"tell_everything", I18n.t("Tell me everything"),
		I18n.t("What a card, a mark or a sign does is written on it from the start, instead of being found out by using it.")))
	v.add_child(UIKit.setting_toggle(
		"open_everything", I18n.t("Open every door"),
		I18n.t("Every sign can be played from the start, instead of being opened by playing.")))


func _pane_controls(v: VBoxContainer) -> void:
	v.add_child(UIKit.block(I18n.t(
		"The whole game is playable from the keyboard or a gamepad: Tab and the arrow keys move between things, and Confirm activates whatever is highlighted."
	), 11, UIKit.DIM))
	for entry in Settings.ACTIONS:
		v.add_child(_keybind_row(entry[0], entry[1]))
	v.add_child(UIKit.block(I18n.t(
		"The gamepad button on the right is shown, not editable: only the keyboard key is rebindable, so changing one never costs you a controller button."
	), 11, UIKit.DIM))
	v.add_child(UIKit.setting_toggle(
		"haptics", I18n.t("Vibration"),
		I18n.t("The gamepad rumbles when a card lands, goes through a wall, and when the reading reaches them.")))
	v.add_child(UIKit.setting_slider(
		"haptic_strength", I18n.t("Vibration strength"),
		I18n.t("How hard it rumbles. Try it with the button below."),
		func(x): return _pct(x)))
	v.add_child(UIKit.button(I18n.t("TRY IT"), func(): Feel.rumble("swell")))


func _pane_language(v: VBoxContainer) -> void:
	v.add_child(_language_row())
	var cov := I18n.coverage(I18n.current())
	if int(cov["total"]) > 0:
		var pct := int(round(100.0 * float(cov["translated"]) / float(cov["total"])))
		v.add_child(UIKit.block(I18n.t(
			"%d%% translated (%d of %d strings). Anything untranslated falls back to English."
		) % [pct, cov["translated"], cov["total"]], 11, UIKit.DIM))


func _pane_content(v: VBoxContainer) -> void:
	v.add_child(UIKit.setting_toggle(
		"load_example_mods", I18n.t("Load example mods"),
		I18n.t("Loads the bundled demo mod in mods_example/. Your own mods in the user mods folder always load."),
		func(_p): Content.reload(); _build()))
	v.add_child(UIKit.block(I18n.t("Mods loaded: %s pack(s). %s") % [_pack_count(), _errors_line()],
		11, UIKit.RED if not Content.load_errors.is_empty() else UIKit.DIM))
	# `disabled_mods` is a real setting with no row of its own: which packs are
	# switched off is a decision made per pack, in front of the pack's name and
	# its load errors, which is the Mods screen. Sending the player there is
	# the honest version of listing it here.
	v.add_child(UIKit.block(I18n.t(
		"Individual packs are switched on and off in MODS, where each one's name, order and load messages are."
	), 11, UIKit.DIM))
	var mods := UIKit.button(I18n.t("MODS"), func(): Nav.goto_mods())
	# The row for `disabled_mods`: the packs are switched on and off in there.
	mods.set_meta("setting", "disabled_mods")
	v.add_child(mods)


func _pct(x) -> String:
	return "%d%%" % round(float(x) * 100.0)


# ── rows that are more than one control ─────────────────────────────────

## Switching locale rebuilds this screen so its own labels change with it —
## immediate feedback that the setting took, and the same rebuild every other
## screen gets when it is next constructed.
func _language_row() -> Control:
	var row := UIKit.setting_row(I18n.t("Language"), "", "locale")
	var opt := OptionButton.new()
	UIKit.style_button(opt)
	var i := 0
	var selected := 0
	var languages := I18n.locales()
	for code in languages:
		opt.add_item(languages[code])
		opt.set_item_metadata(i, code)
		if code == I18n.current():
			selected = i
		i += 1
	opt.select(selected)
	UIKit.style_text(opt, 14)
	opt.custom_minimum_size = Vector2(200, UIKit.FINGER)
	opt.item_selected.connect(func(idx: int):
		# No I18n.reload() here: I18n already listens to Settings.changed for
		# the locale key, so calling it would reload the tables twice.
		Settings.set_value("locale", opt.get_item_metadata(idx))
		_build()
	)
	row.add_child(opt)
	return row


## One rebindable action. Pressing the button arms a capture: the next key
## goes to that action. Escape cancels rather than binding itself, since a
## player who has just bound Confirm to something unreachable needs one key
## that always means "get me out of this".
func _keybind_row(action: String, caption: String) -> Control:
	var row := UIKit.setting_row(I18n.t(caption), "", "keybinds")

	var armed := false
	var b := Button.new()
	UIKit.style_text(b)
	UIKit.style_button(b)
	b.custom_minimum_size = Vector2(150 * UIKit.text_scale, UIKit.FINGER)
	b.text = Settings.key_label(action)
	b.pressed.connect(func():
		armed = true
		b.text = I18n.t("press a key…")
	)
	# A key press is only a rebind while this row is armed; the rest of the time
	# it must fall through, or arming one row would swallow the whole screen's
	# keyboard navigation.
	b.gui_input.connect(func(event: InputEvent):
		if not armed or not (event is InputEventKey) or not event.pressed or event.echo:
			return
		armed = false
		if event.keycode != KEY_ESCAPE:
			Settings.set_keybind(action, event.physical_keycode if event.physical_keycode != 0 else event.keycode)
		b.text = Settings.key_label(action)
		b.accept_event()
	)
	row.add_child(b)

	var reset := UIKit.button(I18n.t("DEFAULT"), func():
		Settings.clear_keybind(action)
		b.text = Settings.key_label(action)
	)
	reset.custom_minimum_size = Vector2(100, UIKit.FINGER)
	row.add_child(reset)

	# The pad button, shown and not editable. Only the keyboard binding is
	# rebindable (a rebind must never cost a controller player their button),
	# so showing this as a control would promise an edit that is not offered —
	# it is a label, next to the key it sits alongside on the same action.
	var pad := Settings.pad_label(action)
	row.add_child(UIKit.label(pad if pad != "" else "—", 11, UIKit.DIM))
	return row


# ── the footer ──────────────────────────────────────────────────────────

func _actions() -> Control:
	var row := UIKit.hbox(10)
	# Per-section reset first: it is the one someone actually wants after
	# breaking their video settings, and it does not cost them their keybinds.
	row.add_child(UIKit.button(I18n.t("RESET THIS SECTION"), _reset_section))
	row.add_child(UIKit.button(I18n.t("RESET EVERYTHING"), _reset_all))
	return row


func _reset_section() -> void:
	for key in _sections()[_section]["keys"]:
		Settings.set_value(key, Settings.default_for(key))
	if str(_sections()[_section]["id"]) == "content":
		Content.reload()
	_build()


func _reset_all() -> void:
	Settings.reset_to_defaults()
	Content.reload()
	_build()


## Content already records what discovery found; re-running it here meant a
## second, subtly different answer (it counted discovered dirs, not loaded
## packs, so a pack switched off in the Mods screen still counted).
func _pack_count() -> int:
	var live := 0
	for p in Content.packs:
		if bool(p.get("enabled", true)):
			live += 1
	return live


func _errors_line() -> String:
	if Content.load_errors.is_empty():
		return I18n.t("No content errors.")
	return I18n.t("%s content warning(s) — see MODS.") % Content.load_errors.size()


func _back() -> void:
	Nav.settings_return_scene = ""
	get_tree().change_scene_to_file(_return_scene)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		# First: going back takes this screen out of the tree, and it has no viewport after.
		get_viewport().set_input_as_handled()
		_back()
