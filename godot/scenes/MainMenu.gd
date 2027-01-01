extends Control

## Loaded by path, not by `class_name` — a bare name does not resolve on a fresh
## clone. See autoload/Content.gd's header for why, and never change these back.
const UIKit := preload("res://scenes/UIKit.gd")
const Table := preload("res://scenes/Table.gd")

## How wide the menu column is. Scaled with the text, because at the top of the
## interface-size range the labels are 30% bigger and a fixed column clips them.
const MENU_WIDTH := 430.0

## Set once BEGIN has been pressed while a run was in progress, so the second
## press is the one that actually discards it. A two-step button rather than a
## modal: there is no dialog system here, and losing three nights to a misclick
## is exactly the kind of thing a confirmation exists for.
var _begin_armed := false

## How many cards the last CONTINUE could not resolve — cards from a pack that
## has since been switched off or removed. Save.restore() has always counted
## these, and nothing was reading the count, so a deck could quietly come back
## shorter than it went in. CONTINUE now stops on the first press to say so,
## and resumes on the second.
var _dropped := 0

var _root: Control


func _ready() -> void:
	_build()


func _build() -> void:
	if _root != null:
		_root.queue_free()
	_root = UIKit.root_control(Table.VIEW_DOOR, 0.17)
	add_child(_root)
	# The menu is a COLUMN down the left, not a stack of buttons stretched from
	# one side of the window to the other. Two reasons, and the second is the
	# one that matters: a 1100-pixel-wide button is bad at any resolution, and
	# leaving the right two thirds clear is what lets the room behind be a room
	# rather than a texture behind some widgets.
	_root.add_child(UIKit.side_scrim(MENU_WIDTH * UIKit.text_scale * 1.7, 0.85))
	var m := UIKit.margin(48)
	_root.add_child(m)
	var row := UIKit.hbox(0)
	m.add_child(row)
	# 12, not 18. With a resumable run the menu grows a CONTINUE and a line
	# describing it, and at the old spacing that pushed QUIT off the bottom of a
	# 720p window — a menu whose last entry you cannot reach is a bug, not a
	# tight layout.
	var v := UIKit.vbox(4 if Shape.low() else 12)
	v.custom_minimum_size.x = UIKit.fit(MENU_WIDTH * UIKit.text_scale * (0.88 if Shape.low() else 1.0))
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(v)

	var low := Shape.low()
	v.add_child(UIKit.label(I18n.t("PARLOUR"), 46 if low else 68, UIKit.GOLD))
	v.add_child(UIKit.moons((MENU_WIDTH * 0.88 if low else MENU_WIDTH) * UIKit.text_scale))
	# The prototype's own words. What this build IS — a port, the engine, the
	# version — belongs to the workshop, and the credits carry the version for a
	# player writing a bug report.
	if not low:
		v.add_child(UIKit.block(I18n.t("a fortune-teller's ledger, in card form"), 17, UIKit.INK))
	if Mode.is_work():
		v.add_child(UIKit.block(Version.full(), 11, UIKit.DIM))

	var saved: Dictionary = Save.peek()
	if not saved.is_empty():
		var again := UIKit.button(
			I18n.t("RESUME ANYWAY") if _dropped > 0 else I18n.t("CONTINUE"), _continue)
		UIKit.style_primary(again)
		v.add_child(again)
		v.add_child(UIKit.block(_saved_line(saved), 11, UIKit.DIM))
		if Save.restored_from_backup:
			# Quietly rolling a player back in time is the kind of thing they
			# would later describe as the game losing their progress. Saying it
			# costs one line.
			v.add_child(UIKit.block(I18n.t(
				"Your last save could not be read, so this is the one before it — you may have lost a step."
			), 11, UIKit.GOLD))
		if _dropped > 0:
			v.add_child(UIKit.block(I18n.t(
				"%s card(s) in this run came from content you no longer have and have been removed from the deck."
			) % _dropped, 11, UIKit.RED))
	elif Save.last_error != "":
		# A save that exists but cannot be read is worth saying out loud: the
		# alternative is a player whose run silently evaporates.
		v.add_child(UIKit.block("%s %s" % [I18n.t("Could not read your saved run."), Save.last_error], 11, UIKit.RED))

	# If user:// cannot be written, NOTHING persists — not the run, not the
	# settings, not the unlocks — and all three used to fail in silence. The run
	# says so in its own header while you are playing; this is the same news at
	# the point where a player would otherwise notice their settings resetting
	# every launch and have no idea why.
	var write_problem := ""
	for pair in [[Settings.last_error, "settings"], [Profile.last_error, "profile"]]:
		if str(pair[0]) != "":
			write_problem = str(pair[0])
	if write_problem != "" or Save.write_failed:
		v.add_child(UIKit.block(I18n.t(
			"NOTHING IS BEING SAVED — your run, settings and unlocks will all be lost when you close the game. %s"
		) % (write_problem if write_problem != "" else Save.last_error), 11, UIKit.RED))

	var begin := UIKit.button(_begin_label(), _begin)
	if saved.is_empty():
		UIKit.style_primary(begin)
	else:
		UIKit.quiet(begin, 18 if low else 21)
	v.add_child(begin)
	# WORDS ON THE WALL, NOT BOXES: seven bars were the only thing on this screen that was
	# not drawn. HOW TO PLAY first: a player who has just arrived needs it, and a rules
	# screen nobody finds is worth about as much as no rules screen.
	# Two by two on a phone, which has the height for four lines and not for seven, and in
	# the work view, which has three more doors under them.
	var others := GridContainer.new()
	others.name = "Places"
	others.columns = 2 if low or Mode.is_work() else 1
	others.add_theme_constant_override("h_separation", 8)
	others.add_theme_constant_override("v_separation", 0 if not low else 4)
	v.add_child(others)
	others.add_child(UIKit.button(I18n.t("HOW TO PLAY"), func(): Nav.goto_how_to_play()))
	var notebook := UIKit.button(I18n.t("THE NOTEBOOK"), func(): Nav.goto_records())
	UIKit.unread_dot(notebook)
	others.add_child(notebook)
	# Always shown, never teased. A hidden entry that appears once you already
	# know a code is a worse secret than an ordinary-looking machine that
	# happens to answer to codes.
	others.add_child(UIKit.button(I18n.t("MINITEL"), func(): Nav.goto_minitel()))
	others.add_child(UIKit.button(I18n.t("SETTINGS"), func(): Nav.goto_settings()))
	# A page in a browser is closed by closing it.
	if not OS.has_feature("web"):
		others.add_child(UIKit.button(I18n.t("QUIT"), _quit))
	for b: Button in others.get_children():
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIKit.quiet(b, 18 if low else 21)
	# THE WORKSHOP'S DOORS, in the work view only (Mode.gd): the studio, the
	# card editor, the mod packs.
	# ONE ROW for the three: as three more full-width entries they pushed QUIT
	# off the bottom of a 720p window (tests/test_resolutions.gd).
	if Mode.is_work():
		var doors := UIKit.hbox(8)
		for pair in [[I18n.t("STUDIO"), func(): Nav.goto_studio()],
				[I18n.t("LIBRARY"), func(): Nav.goto_library()],
				[I18n.t("MODS"), func(): Nav.goto_mods()]]:
			var b := UIKit.button(pair[0], pair[1])
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			doors.add_child(b)
		v.add_child(doors)

	var edits := CardEdits.edit_count()
	if edits > 0 and Mode.is_work():
		v.add_child(UIKit.block(I18n.t("%d card(s) changed in the Library.") % edits, 11, UIKit.GOLD))

	# A pack that failed to load is the workshop's news: a player can do
	# nothing about it, and "see MODS" points at a door they do not have.
	if not Content.load_errors.is_empty() and Mode.is_work():
		v.add_child(UIKit.block(
			"%d %s" % [Content.load_errors.size(), I18n.t("content warning(s) — see MODS.")], 12, UIKit.RED))
	# Asked to confirm, the player is still on the button that asked. The first
	# thing on the screen is CONTINUE, and a second press resumed the old run.
	UIKit.focus_first(begin if _begin_armed else self)


func _begin_label() -> String:
	if _begin_armed:
		return I18n.t("END THE RUN IN PROGRESS?")
	return I18n.t("BEGIN A READING")


func _saved_line(saved: Dictionary) -> String:
	var reader: Dictionary = Content.get_reader(str(saved.get("reader", "")))
	var who: String = I18n.reader_field(reader, "name") if not reader.is_empty() else "?"
	var line := I18n.t("night %s, knock %s · %s · %s faith") % [
		saved.get("night", 1), saved.get("step", 1), who, saved.get("faith", 0),
	]
	if int(saved.get("level", 0)) > 0:
		line += I18n.t(" · level %d") % int(saved.get("level", 0))
	if str(saved.get("seed", "")) != "":
		line += " · " + str(saved["seed"])
	return line


func _continue() -> void:
	var res: Dictionary = Save.restore()
	if not res.get("ok", false):
		_begin_armed = false
		_dropped = 0
		_build()
		return
	# A run that came back short is worth stopping for once. Losing cards out of
	# a deck silently is the sort of thing a player would later report as the
	# game cheating them.
	if int(res.get("dropped", 0)) > 0 and _dropped == 0:
		_dropped = int(res["dropped"])
		_build()
		return
	Nav.goto_for_state()


func _begin() -> void:
	if Save.has_save() and not _begin_armed:
		_begin_armed = true
		_build()
		return
	Save.clear()
	Run.state = Run.fresh()
	Nav.goto_for_state()


func _quit() -> void:
	get_tree().quit()
