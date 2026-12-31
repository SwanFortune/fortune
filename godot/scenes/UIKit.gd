## The house style, and the widgets built in it. Every screen in the game is
## assembled from this file in code rather than from hand-authored .tscn trees.
##
## Two things here are load-bearing rather than cosmetic, and both are traps
## Godot sets rather than choices: block() explains why a wrapping Label needs
## EXPAND to render at all, and panel_button() explains why the game's rows are
## PanelContainers rather than Buttons. Read those before adding a widget.
class_name UIKit
extends RefCounted

## The palette. `static var`, not `const`, so the high-contrast setting can
## swap it — every call site still reads `UIKit.INK` unchanged, which is the
## whole reason for doing it this way rather than threading a theme through
## forty constructors. Written only by apply_palette(), from Settings.
##
## Both palettes are defined below in NORMAL and HIGH; these are the live
## values, and they start as NORMAL so a screen built before Settings has run
## (the tools, a test that never touches Settings) still has real colours.
static var BG := Color("150c1c")
static var PANEL := Color("201129")
static var INK := Color("fff0cc")
static var DIM := Color(1.0, 0.94, 0.80, 0.76)
static var GOLD := Color("f2c274")
## The keyboard/gamepad focus ring. It is the lamp too, but paler than GOLD and
## half as thick again, so a focused row is tellable from one that is only edged.
static var FOCUS := Color("ffe9b4")

## What a card is printed on, and in. PAPER multiplies the sheet
## (assets/art/ui/paper.webp).
static var PAPER := Color(1, 1, 1)
static var PAPER_INK := Color("120b14")
static var PAPER_DIM := Color(0.07, 0.04, 0.08, 0.78)
## A card nobody can pay for is the whole card in the dark, words and all: ink on
## dusky paper is still ink on paper. It was the ink that faded, and the name went.
const IN_THE_DARK := Color(0.62, 0.55, 0.60)
## The wax a card's price is pressed into.
const WAX := Color("c23a2b")
## The outline of everything, and the flat of a lit button (art/ink/ink.py).
const CUT := Color("120b14")
const AMBER := Color("e0a23a")
const RIM := Color("ffd48a")

## Multiplies every font size handed out by label()/block(), and the card face
## with them so the words still fit inside it. Driven by Settings.text_scale.
static var text_scale := 1.0

## The game's own look, from art/ink/reference.webp: lamplight on plum so dark it
## is nearly ink. Secondary text is the same cream, carried at three quarters.
const NORMAL := {
	"paper": Color(1, 1, 1), "paper_ink": Color("120b14"), "paper_dim": Color(0.07, 0.04, 0.08, 0.78),
	"bg": Color("150c1c"),
	"panel": Color("201129"),
	"ink": Color("fff0cc"),
	"dim": Color(1.0, 0.94, 0.80, 0.76),
	"gold": Color("f2c274"),
	"focus": Color("ffe9b4"),
}

## High contrast. Not a filter over the above — a second set of chosen values.
## The ground goes to true black, the ink to true white, DIM keeps its role as
## "secondary" but at 85% rather than 55%, panels separate further from the
## ground, and gold and the focus ring are both brightened so they stay
## distinguishable from ink now that ink is white.
const HIGH := {
	"paper": Color(1.12, 1.14, 1.22), "paper_ink": Color(0, 0, 0), "paper_dim": Color(0, 0, 0, 0.9),
	"bg": Color(0.0, 0.0, 0.0),
	"panel": Color(0.18, 0.17, 0.2),
	"ink": Color(1.0, 1.0, 1.0),
	"dim": Color(1.0, 1.0, 1.0, 0.85),
	"gold": Color(1.0, 0.84, 0.31),
	"focus": Color(0.42, 0.85, 1.0),
}


## Points the live palette at one of the two sets. Called by Settings whenever
## `high_contrast` changes, and once at startup.
static func apply_palette(high: bool) -> void:
	var p: Dictionary = HIGH if high else NORMAL
	BG = p["bg"]
	PANEL = p["panel"]
	INK = p["ink"]
	DIM = p["dim"]
	GOLD = p["gold"]
	FOCUS = p["focus"]
	PAPER = p["paper"]
	PAPER_INK = p["paper_ink"]
	PAPER_DIM = p["paper_dim"]

## Ported from KEYS in Parlour v23.dc.html (~line 1131) — the words on a card
## that mean something exact. The source's object literal defines "once"
## twice; JS keeps the second, so this does too.
const KEYS := {
	"once": "ONCE — it can be said one time a sitter, then it is spoken for good.",
	"energy": "ENERGY — what a single reading can pay for. It comes back in full every reading.",
	"draw": "DRAW — take that many more cards into your hand, straight away.",
	"discard": "DISCARD — every reading, whatever is left in your hand goes. You draw a fresh one.",
	"denial": "WALL — it holds off the first points of a reading, and what it holds off wears it away.",
	"composure": "COMPOSURE — what you are filling. Fill it before they leave and they go home whole.",
	"faith": "FAITH — your score, and what the village says about you afterwards.",
	"centimes": "CENTIMES — money. It buys cards and ink from the apothecary.",
	"follows": "FOLLOWS — it only pays if the last card with an element said before it carried that one. Cards with none do not break the thread.",
	"first": "FIRST — it only pays if it opens the sentence.",
	"last": "LAST — it only pays if it closes the sentence.",
}


## Composes a tooltip out of whichever glossary terms actually apply to this
## card's mechanical fields — e.g. a card with draw:2 and exhaust:true gets
## the DRAW and ONCE definitions, nothing else. Empty string if none apply.
static func card_keyword_tooltip(c: Dictionary) -> String:
	if not Profile.knows_card(c):
		return ""
	var lines: Array = []
	if c.has("draw"):
		lines.append(I18n.t(KEYS["draw"]))
	if c.has("energy"):
		lines.append(I18n.t(KEYS["energy"]))
	if c.has("coin"):
		lines.append(I18n.t(KEYS["centimes"]))
	if c.get("exhaust", false):
		lines.append(I18n.t(KEYS["once"]))
	if c.has("follows"):
		lines.append(I18n.t(KEYS["follows"]))
	if c.has("opener"):
		lines.append(I18n.t(KEYS["first"]))
	if c.has("closer"):
		lines.append(I18n.t(KEYS["last"]))
	if c.get("pierce", false):
		lines.append(I18n.t(KEYS["denial"]))
	return "\n\n".join(lines)
const GREEN := Color("b4c777")
const RED := Color("e8745a")
## The denial wall's colour, taken from the source prototype's own bar
## (oklch(0.62 0.13 300), line ~728). Violet is not used anywhere else, which is
## the point: on the composure bar it is the one segment that is not yours.
const VIOLET := Color("9a7fd0")


## Every screen starts by calling this, which makes it the one hook that is
## guaranteed to run before anything is built and after every autoload exists —
## so it is where the look settings are read. See Settings._apply_look()'s
## comment for why they are pulled here rather than pushed from there.
static func refresh_look() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var settings := tree.root.get_node_or_null("Settings")
	if settings == null:
		return   # a tool running without the autoloads: keep the defaults
	apply_palette(bool(settings.get_value("high_contrast")))
	text_scale = float(settings.get_value("text_scale"))
	if Shape.low():
		# A phone's canvas is already half as big again, and has no room for more.
		text_scale = minf(text_scale, 1.1)


## `room` picks which view of the parlour is drawn behind the screen — see
## scenes/Table.gd. It is a parameter of THIS function and not something each
## screen does for itself, because "every screen is somewhere" is a rule, and a
## rule that each of thirteen screens has to remember is a rule that a
## fourteenth will break. tests/test_scenes.gd asserts the room is there.
##
## Table.gd is loaded by path rather than preloaded: this file is reached from
## autoloads, and preload() resolves at compile time, before `godot -s` has
## registered them. See autoload/Content.gd's header — seventh time.
static func root_control(room: String = "table", pan: float = 0.0) -> Control:
	refresh_look()
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Still here under the room. The room draws over all of it, but a screen
	# that somehow gets no room, or a frame before the room has been sized, must
	# not show whatever was on screen before it.
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(bg)
	if room != "none":
		c.add_child((load("res://scenes/Table.gd") as GDScript).background(room, pan))
	# The bare wall is behind the screens that are mostly words, and its paper is a
	# pattern the size of the words: small dim text went in and out of it.
	if room == "wall":
		var veil := ColorRect.new()
		veil.color = Color(BG, 0.86 if BG == HIGH["bg"] else 0.58)
		veil.set_anchors_preset(Control.PRESET_FULL_RECT)
		veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(veil)
	return c


## The dark gathered down one side of the screen, so a column of text can sit on
## a drawn room and still be read.
##
## The alternative is a scrim over the WHOLE backdrop, which is what a first
## pass reached for — and it quietens the part of the room nothing is written on
## just as much as the part that needs it, so you pay for the room and then hide
## it. This darkens only the side the words are on and leaves the rest alone.
static func side_scrim(width: float, strength: float = 0.55) -> Control:
	var c := Control.new()
	c.name = "Scrim"
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var steps := 26
		for i in steps:
			var f := float(i) / float(steps)
			# Solid at the edge, gone by `width`. Squared so it holds its
			# darkness under the text and falls away quickly past it.
			c.draw_rect(Rect2(0, 0, width * (1.0 - f), c.size.y),
				Color(BG, strength / float(steps)))
	)
	c.resized.connect(func(): c.queue_redraw())
	return c


# ── type ────────────────────────────────────────────────────────────────

## The game's three hands. Alegreya, a book face with a large x-height, for
## everything that is read; IM Fell English, cut from seventeenth-century type,
## for what is announced ("cry" is the same, spaced, for the one lit button of a
## screen); VT323 for the Minitel, which was never set in either.
## All three are under the SIL Open Font License (assets/fonts/OFL-*.txt) and
## credited in Version.credits().
const FONT_FILES := {
	"body": "Alegreya-Medium.ttf",
	"bold": "Alegreya-Bold.ttf",
	"italic": "Alegreya-MediumItalic.ttf",
	"title": "IMFellEnglish-Regular.ttf",
	"cry": "IMFellEnglish-Regular.ttf",
	"tube": "VT323-Regular.ttf",
}
static var _fonts := {}


## A face by its name in FONT_FILES, or the engine's own when it is not there.
##
## From BYTES first, like Art.load_texture() and for the same two cases: a fresh
## clone has the .ttf and no import, an exported build has the import and no
## .ttf. The engine's font stands behind each of them, for the element glyphs
## (△ ▽ ◇ □) and the arrows, which a book face does not carry.
static func font(name: String) -> Font:
	if _fonts.has(name):
		return _fonts[name]
	var path: String = "res://assets/fonts/" + str(FONT_FILES.get(name, ""))
	var f: Font = null
	if FileAccess.file_exists(path):
		var made := FontFile.new()
		if made.load_dynamic_font(path) == OK:
			f = made
	elif ResourceLoader.exists(path):
		f = load(path)
	if f == null:
		return ThemeDB.fallback_font
	# The title face has no figures of its own. The engine's stood in for them, and the
	# night, the scores and the records were in two families at once.
	f.fallbacks = [ThemeDB.fallback_font] if name not in ["title", "cry"] else [font("bold"), ThemeDB.fallback_font]
	var cut := FontVariation.new()
	cut.base_font = f
	# LINING FIGURES. Both book faces default to old-style ones, in which a zero
	# is a small round o — on a card game's numbers, "o / 28".
	var ts := TextServerManager.get_primary_interface()
	cut.opentype_features = {ts.name_to_tag("lnum"): 1}
	if name == "bold":
		# Set in capitals on buttons and captions, which want air between them.
		cut.spacing_glyph = 1
	elif name == "cry":
		cut.spacing_glyph = 2
	f = cut
	_fonts[name] = f
	return f


## Book faces run smaller than the engine's at the same size, so what was tuned
## by eye in the one is set a little larger in the other — and never below
## MIN_TYPE, which is as small as anything a player has to read should be.
const TYPE_SCALE := 1.16
const MIN_TYPE := 14
## From here up a line is announced rather than read.
const TITLE_FROM := 20


static func type_size(size: int) -> int:
	return maxi(int(round(maxf(size * TYPE_SCALE, MIN_TYPE) * text_scale * _zoom)), 1)


## Single-line label at its natural (unwrapped) width. Use for short fixed
## strings — captions, chip labels, anything sitting in an HBoxContainer row
## next to other content — where staying at natural width is the point.
## NOT for anything that might need to wrap: see block() for that, and read
## its doc comment before reaching for autowrap on a one-off Label — it's a
## sharper edge than it looks.
static func label(text: String, size: int = 16, color: Color = INK) -> Label:
	var l := Label.new()
	l.text = text
	# The one place font sizes are set, which is what makes text_scale a
	# one-line feature instead of forty.
	l.add_theme_font_size_override("font_size", type_size(size))
	l.add_theme_font_override("font", font("title" if size >= TITLE_FROM else ("bold" if _shouts(text) else "body")))
	l.add_theme_color_override("font_color", color)
	# The room behind the words is lit now, and words cross bright cloth and dark
	# wall in one line. A soft dark edge keeps them off both.
	# A thin one for running text, which sits on a plate: the wide one filled the
	# counters of small letters and made every paragraph look smudged.
	l.add_theme_color_override("font_shadow_color", Color(0.03, 0.015, 0.01, 0.75 if size >= TITLE_FROM else 0.5))
	l.add_theme_constant_override("shadow_outline_size", 5 if size >= TITLE_FROM else 1)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l


## Whether a line is all capitals: a caption, set in the bold with its spacing.
static func _shouts(text: String) -> bool:
	return text.length() > 2 and text == text.to_upper() and text != text.to_lower()


## The same label printed on paper: ink, and no shadow under it.
static func on_paper(l: Label, color: Color = PAPER_INK) -> Label:
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("shadow_outline_size", 0)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	return l


## A wrapping, full-width label — use for any title/body/flavor-length text
## added directly to a vertical layout (a VBoxContainer, or a Container
## descended from one). Two things have to both be true for a wrapping Label
## to render sanely, and it's easy to only do one of them:
##   1. autowrap_mode has to be on (this is the part that's obvious).
##   2. size_flags_horizontal has to include EXPAND, or the Label has no way
##      to claim real width. This part is the trap: Godot sizes a Label's
##      *minimum* width from its content bottom-up, and a wrapping Label's
##      reported minimum is tiny — often one character — since by definition
##      it doesn't need width, it can always wrap more. A non-expand child in
##      any Container gets exactly its minimum size, no more. Put those two
##      sentences together and a wrapping Label with default size flags
##      renders as a single character-wide column, no matter how much space
##      its parent actually has to give it. (This is also true one level up:
##      a Control that isn't itself a Container — Button chief among them —
##      doesn't auto-size a manually-added child at all, wrapping or not; see
##      panel_button()'s doc comment for that half of the trap.)
static func block(text: String, size: int = 16, color: Color = INK) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## The default font size of Godot's Button theme. Buttons do not go through
## label(), so text_scale would otherwise leave every button in the game at
## 100% while the words around them grew — which looked, at 130%, exactly like
## a bug.
const BUTTON_FONT_SIZE := 16


## Applies the live text scale and palette to a Control whose text comes from
## the theme rather than from label() — Button and its subclasses.
static func style_text(c: Control, base: int = BUTTON_FONT_SIZE) -> void:
	c.add_theme_font_size_override("font_size", maxi(int(round(base * text_scale)), 1))
	c.add_theme_font_override("font", font("bold"))
	c.add_theme_color_override("font_color", INK)


# ── surfaces ────────────────────────────────────────────────────────────
#
# Everything in the game that is a box comes out of this section. The look is one
# sentence: a flat of near-black plum with square corners and a double rule of gold,
# the way a title is framed on a playing card. Nothing is textured, rounded or shaded.
#
# Every colour derives from the LIVE palette (see apply_palette) rather than
# being written out, so the high-contrast setting keeps working without a
# second set of boxes to maintain.

## Under this much height a box has one rule: two would be a frame round nothing.
const DOUBLE_FROM := 34.0
## How far inside the edge the second rule runs.
const RULE_IN := 5.0
## A row lower than this is one of many, and keeps to one rule.
const ROW_UNDER := 130.0

## The group every "leave this screen for the main menu" control belongs to.
##
## A group rather than a naming convention, because it is what a test can ask
## about without matching on words: tests/test_scenes.gd builds every screen a
## run can be on and fails if any of them has nothing in this group. A screen
## with no way out looks exactly like a screen, so nothing else catches it.
const WAY_OUT := "way_out"


## Warms a colour toward gold. What makes the panels read as lamplight on paper
## rather than as grey, without a second palette to keep in step.
static func warm(c: Color, amount: float) -> Color:
	return Color(c.r, c.g, c.b, c.a).lerp(Color(GOLD.r, GOLD.g, GOLD.b, c.a), amount)


## The one place a surface is described.
static func surface(fill: Color, border: Color = Color(0, 0, 0, 0), width: int = 1,
		pad: int = 10, shadow: float = 0.0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_content_margin_all(pad)
	box.border_color = border
	box.set_border_width_all(width if border.a > 0.0 else 0)
	if shadow > 0.0:
		# Not a shadow: the line of ink everything in the room is drawn inside.
		box.shadow_color = Color(CUT, 0.9)
		box.shadow_size = 3
	return box


## The second rule, inside the edge of a panel or a button. It takes its colour from
## the edge the box has at this moment, so hover and focus carry it with them.
##
## It is drawn on the control's own `draw`, over the box and under the children: a
## StyleBoxFlat has one border, and a second box to hold a line would be a node per panel.
static func ruled(c: Control) -> void:
	if c.has_meta("ruled"):
		return
	c.set_meta("ruled", true)
	c.draw.connect(_draw_rule.bind(c))


static func _draw_rule(c: Control) -> void:
	if c.size.y < DOUBLE_FROM or c.size.x < DOUBLE_FROM:
		return
	var state := "panel"
	if c is Button:
		var b: Button = c
		state = "disabled" if b.disabled else ("pressed" if b.button_pressed or b.get_draw_mode() == BaseButton.DRAW_PRESSED else ("hover" if b.is_hovered() else "normal"))
		# A dark button has one rule until it is about to be pressed.
		if not b.has_meta("primary") and state != "hover" and not b.has_focus():
			return
	var box := c.get_theme_stylebox(state) as StyleBoxFlat
	if box == null or box.border_color.a <= 0.0:
		return
	# A row of a list has one until it is pointed at: a list of them was a grille.
	if c.has_meta("row") and c.size.y < ROW_UNDER and box.border_color.a < 1.0:
		return
	var tone := Color(box.border_color, box.border_color.a * (0.9 if c.has_meta("primary") else 0.5))
	c.draw_rect(Rect2(Vector2.ZERO, c.size).grow(-RULE_IN - 0.5), tone, false, 1.0)


## Dresses a Button. Godot's default theme is a grey slab with square-ish
## corners and no relationship to anything else on screen; every Button in the
## game goes through here instead, including the two built outside button()
## (the run header's chips and the keybind rows).
##
## `weight` scales the whole treatment down for small chrome: 1.0 is a menu
## entry, 0.6 is a chip in the header that should not shout.
##
## The padding is WIDE AND SHALLOW, not square: a button is a line of text with
## air either side of it. Equal padding all round adds height to every button in
## the game, which is enough to push the last entry off the main menu.
static func style_button(b: Button, weight: float = 1.0) -> void:
	ruled(b)
	var pad_x := int(16 * weight)
	var pad_y := int(5 * weight)
	var edge := 2 if weight >= 1.0 else 1
	# Focus is drawn OVER the state box, so it is a ring and nothing else.
	var ring := surface(Color(0, 0, 0, 0), FOCUS, 3, 0)
	ring.set_expand_margin_all(2)
	var states := {
		"normal": surface(Color(PANEL, 0.96), Color(GOLD, 0.62), edge, 0, weight),
		"hover": surface(Color(PANEL.lerp(GOLD, 0.16), 1.0), GOLD, edge, 0, weight),
		"pressed": surface(BG, GOLD, edge, 0),
		"disabled": surface(Color(PANEL, 0.80), Color(INK, 0.16), edge, 0),
		"focus": ring,
	}
	for state in states:
		b.add_theme_stylebox_override(state, _padded(states[state], pad_x, pad_y))
	b.add_theme_font_override("font", font("bold"))
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.add_theme_color_override("font_focus_color", INK)
	b.add_theme_color_override("font_disabled_color", Color(INK, 0.45))
	if b is OptionButton:
		_style_list((b as OptionButton).get_popup())


## The list an OptionButton opens: the engine's was a grey slab with radio dots.
static func _style_list(list: PopupMenu) -> void:
	list.add_theme_stylebox_override("panel", surface(BG, Color(GOLD, 0.9), 2, 8, 1.0))
	list.add_theme_stylebox_override("hover", surface(AMBER, CUT, 2, 0))
	list.add_theme_font_override("font", font("bold"))
	list.add_theme_font_size_override("font_size", type_size(14))
	list.add_theme_color_override("font_color", INK)
	list.add_theme_color_override("font_hover_color", CUT)
	list.add_theme_constant_override("v_separation", 10)
	for pair in [["radio_checked", _knob(AMBER)], ["radio_unchecked", _knob(PANEL)]]:
		list.add_theme_icon_override(pair[0], pair[1])


## A switch: a lozenge at one end of a slot or at the other, lit when it is on.
static func style_switch(box: CheckButton) -> void:
	for pair in [["unchecked", false], ["checked", true]]:
		box.add_theme_icon_override(pair[0], _switch(pair[1]))
		box.add_theme_icon_override(pair[0] + "_disabled", _switch(pair[1]))
	var ring := surface(Color(0, 0, 0, 0), FOCUS, 2, 0)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		box.add_theme_stylebox_override(state, surface(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 4))
	box.add_theme_stylebox_override("focus", ring)


static func _switch(on: bool) -> Texture2D:
	var key := "%s %s" % [on, GOLD.to_html(false)]
	if not _knobs.has(key):
		var img := Image.new()
		var at := 34 if on else 10
		img.load_svg_from_string(('<svg xmlns="http://www.w3.org/2000/svg" width="44" height="20"><rect x="4" y="5" width="36" height="10" fill="#%s" stroke="#%s" stroke-width="1.6"/>'
			+ '<path d="M%d 1.5 l8.5 8.5 l-8.5 8.5 l-8.5 -8.5 Z" fill="#%s" stroke="#120b14" stroke-width="2.4"/></svg>')
			% ["8a5a3a" if on else "120b14", GOLD.to_html(false), at, (FOCUS if on else Color("b8a0a8")).to_html(false)])
		_knobs[key] = ImageTexture.create_from_image(img)
	return _knobs[key]


## THE TOP OF A PAGE: what it is, and the way out of it at the other end of the line, in
## the same place on every one of them. It was at the foot of some, where it took a row
## from the page, and at the top of others.
static func page_head(title: String, back: Callable, others: Array = []) -> HBoxContainer:
	var top := hbox(10)
	var heading := block(title, 26, GOLD)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(heading)
	for b: Button in others:
		top.add_child(b)
	var out := button(I18n.t("BACK"), back)
	out.name = "Back"
	out.add_to_group(WAY_OUT)
	top.add_child(out)
	for b in top.get_children():
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return top


## THE thing to do on a screen: a flat of amber in a double line of ink, its words in ink.
## At most one per screen, or it means nothing.
static func style_primary(b: Button) -> void:
	b.set_meta("primary", true)
	var lit := AMBER if BG != HIGH["bg"] else GOLD
	for pair in [["normal", lit], ["hover", lit.lerp(FOCUS, 0.45)], ["pressed", lit.darkened(0.18)]]:
		b.add_theme_stylebox_override(pair[0], _padded(surface(pair[1], CUT, 3, 0), 22, 6))
	# Out, and still where it was: the same button with the lamp off it.
	b.add_theme_stylebox_override("disabled", _padded(surface(Color("46272f"), CUT, 3, 0), 22, 6))
	b.add_theme_color_override("font_disabled_color", Color("c79f86"))
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(c, CUT)
	b.add_theme_font_override("font", font("cry"))
	b.add_theme_font_size_override("font_size", maxi(b.get_theme_font_size("font_size"), int(round(19 * text_scale))))


## A LINE OF A LIST RATHER THAN A BOX: the words alone, and beside the one you are on the
## lozenge every handle in the game is made of, with a rule under it. For a column of
## places to go, which as boxes were a form to fill in.
static func quiet(b: Button, size: int = 19) -> void:
	b.set_meta("quiet_line", true)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var none := surface(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0)
		_padded(none, 28, 4).content_margin_right = 6
		b.add_theme_stylebox_override(state, none)
	b.add_theme_font_override("font", font("cry"))
	b.add_theme_font_size_override("font_size", int(round(size * text_scale)))
	b.add_theme_color_override("font_color", INK)
	for state: String in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(state, GOLD)
	b.add_theme_color_override("font_outline_color", Color(BG, 0.85))
	b.add_theme_constant_override("outline_size", 6)
	b.custom_minimum_size.y = maxf(FINGER, size * text_scale * 1.7)
	b.draw.connect(func():
		var here := b.has_focus() or b.is_hovered() or b.disabled
		if not here:
			return
		var mid := b.size.y * 0.5
		var d := 7.0
		var at := Vector2(11.0, mid)
		var loz := PackedVector2Array([at - Vector2(0, d), at + Vector2(d, 0), at + Vector2(0, d), at - Vector2(d, 0)])
		b.draw_colored_polygon(loz, FOCUS if b.has_focus() else GOLD)
		var wide := b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
		b.draw_line(Vector2(28.0, b.size.y - 4.0), Vector2(28.0 + wide, b.size.y - 4.0), Color(GOLD, 0.9), 2.0))
	for s: String in ["focus_entered", "focus_exited", "mouse_entered", "mouse_exited"]:
		b.connect(s, b.queue_redraw)


## As low as anything a finger has to find should be, in the canvas's units.
const FINGER := 36.0


## The moon's month on a line, as round the door: under a title.
static func moons(width: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(width, 18)
	c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var y := c.size.y * 0.5
		var mid := width * 0.5
		for side: float in [-1.0, 1.0]:
			c.draw_line(Vector2(mid + side * 62.0, y), Vector2(mid + side * mid, y), AMBER, 2.0)
		for i in range(-2, 3):
			var at := Vector2(mid + i * 25.0, y)
			var r := 8.0 if i == 0 else 6.0
			c.draw_circle(at, r + 1.5, CUT, true, -1.0, true)
			c.draw_circle(at, r, Color("5a2c48"), true, -1.0, true)
			var lit := PackedVector2Array()
			# Lit from the right as it grows, from the left as it goes.
			var toward := -signf(float(i)) if i != 0 else 1.0
			var full := 1.0 if i == 0 else (0.0 if absi(i) == 1 else -0.55)
			for k in 13:
				var a := lerpf(-PI * 0.5, PI * 0.5, k / 12.0)
				lit.append(at + Vector2(cos(a) * toward, sin(a)) * r)
			for k in 13:
				var a := lerpf(PI * 0.5, -PI * 0.5, k / 12.0)
				lit.append(at + Vector2(-cos(a) * toward * full, sin(a)) * r)
			c.draw_colored_polygon(lit, FOCUS))
	return c


## `inside` on a plate of its own width, for a column of words over the wall.
static func on_plate(inside: Control, pad: int = 18, alpha: float = 0.80) -> PanelContainer:
	var p := plate(pad, alpha)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(inside)
	return p


## A card shown to be looked at: the same face as in the hand, built `zoom`
## times bigger rather than stretched, so its type is as sharp as anything.
static var _zoom := 1.0

static func big_card(c: Dictionary, zoom: float, enabled: bool = true) -> Control:
	_zoom = zoom
	var face := card_face(c, func(): pass, enabled, false)
	face.custom_minimum_size = card_face_size()
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_zoom = 1.0
	return face


## A card to be pressed, `zoom` times its size in the hand: a whole deck on a phone.
static func small_card(c: Dictionary, on_pressed: Callable, zoom: float) -> Control:
	_zoom = zoom
	var face := card_face(c, on_pressed)
	_zoom = 1.0
	return face


## One of several things to choose between, standing up: a picture over its
## words, in a column as wide as its neighbours. panel_button() with `leading`
## on top.
static func offer(lines: Array, on_pressed: Callable, enabled: bool, tooltip: String, top: Control) -> Control:
	var wrap := panel_button(lines, on_pressed, enabled, tooltip)
	wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var words: VBoxContainer = wrap.get_child(0)
	words.add_theme_constant_override("separation", 4)
	for l in words.get_children():
		(l as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if top != null:
		var gap := Control.new()
		gap.custom_minimum_size.y = 6
		words.add_child(gap)
		words.move_child(gap, 0)
		words.add_child(top)
		words.move_child(top, 0)
	else:
		# With nothing standing over them, in the middle of the sheet.
		words.alignment = BoxContainer.ALIGNMENT_CENTER
	return wrap


## A dark sheet to put words on where the room behind them is bright.
static func plate(pad: int = 14, alpha: float = 0.74) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# `alpha` is how much of the room a caller would let through. Most of what is asked
	# for is given up: a flat with the wallpaper in it is not a flat. Never a line of
	# one unit on a phone, where a unit is less than a pixel and the line went.
	var box := surface(Color(BG, lerpf(alpha, 1.0, 0.75)), Color(GOLD, 0.9), 2 if pad > 6 or Shape.low() else 1, pad, 1.0)
	p.add_theme_stylebox_override("panel", box)
	if pad > 6:
		ruled(p)
	return p


static func _padded(box: StyleBoxFlat, x: int, y: int) -> StyleBoxFlat:
	box.content_margin_left = x
	box.content_margin_right = x
	box.content_margin_top = y
	box.content_margin_bottom = y
	return box


## Dresses an HSlider. Godot's default is a hairline with a white dot on it,
## which is the one control on the settings screen that still looked like a
## dialog box. A flat track, amber as far as it goes, and a lozenge on it.
static func style_slider(sl: HSlider) -> void:
	var track := surface(Color("3a2036"), Color(0, 0, 0, 0), 0, 0)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	sl.add_theme_stylebox_override("slider", track)
	var filled := surface(AMBER, Color(0, 0, 0, 0), 0, 0)
	sl.add_theme_stylebox_override("grabber_area", filled)
	sl.add_theme_stylebox_override("grabber_area_highlight", filled)
	for pair in [["grabber", GOLD], ["grabber_highlight", FOCUS]]:
		sl.add_theme_icon_override(pair[0], _knob(pair[1]))
	var ring := surface(Color(0, 0, 0, 0), FOCUS, 2, 0)
	ring.set_expand_margin_all(4)
	sl.add_theme_stylebox_override("focus", ring)


static var _knobs := {}

## A slider's handle: a lozenge with an ink edge. HSlider draws a picture there, never
## a stylebox, and the engine's white dot stood on every slider while a box was styled.
static func _knob(tone: Color) -> Texture2D:
	if not _knobs.has(tone):
		var img := Image.new()
		img.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20"><path d="M10 1.5 L18.5 10 L10 18.5 L1.5 10 Z" fill="#%s" stroke="#120b14" stroke-width="2.4"/></svg>' % tone.to_html(false))
		_knobs[tone] = ImageTexture.create_from_image(img)
	return _knobs[tone]


## Dresses a LineEdit — the Minitel's two fields and the Library's search box.
## Same reason as style_button(): the default is a grey slab.
static func style_field(e: LineEdit) -> void:
	e.add_theme_stylebox_override("normal", surface(BG, Color(GOLD, 0.5), 1, 8))
	e.add_theme_stylebox_override("focus", surface(BG, FOCUS, 3, 8))
	e.add_theme_stylebox_override("read_only", surface(Color(BG, 0.5), Color(INK, 0.07), 1, 8))
	e.add_theme_font_override("font", font("body"))
	e.add_theme_font_size_override("font_size", type_size(14))
	e.add_theme_color_override("font_color", INK)
	e.add_theme_color_override("font_placeholder_color", Color(INK, 0.55))
	e.add_theme_color_override("caret_color", GOLD)


static func button(text: String, on_pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	style_text(b)
	# Sound goes on here rather than at each of the ~40 call sites, for the same
	# reason make_interactive() exists: one place to change, and no button that
	# somebody forgot to wire.
	b.pressed.connect(func():
		Audio.play("ui_press")
		on_pressed.call()
	)
	b.focus_entered.connect(func(): Audio.play("ui_move"))
	b.custom_minimum_size = Vector2(0, FINGER + 2.0)
	style_button(b)
	return b


static func vbox(sep: int = 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep: int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func scroll() -> ScrollContainer:
	var s := ScrollContainer.new()
	# set_anchors_preset is a no-op once this is placed inside a Container
	# parent (the parent's layout algorithm positions/sizes it directly) —
	# what actually matters is the size flag, so the parent VBoxContainer
	# stretches this to its own width instead of shrinking to content.
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# SCROLLS TO WHATEVER TAKES THE FOCUS. Godot leaves this off, and off means a
	# list only ever shows the rows it happened to start on: focus moves down
	# past the fold, the view does not follow, and Godot's own directional search
	# then refuses to hand focus to a control that is not on screen. So the ring
	# closes early. Measured by walking every screen with real key presses — 63
	# of the Library's 80 controls and the last four readers on the sign screen
	# could not be reached at all without a mouse.
	s.follow_focus = true
	var bar := s.get_v_scroll_bar()
	bar.add_theme_stylebox_override("scroll", _padded(surface(Color("3a2036"), Color(0, 0, 0, 0), 0, 0), 3, 0))
	for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(state, _padded(surface(Color("8a5a3a") if state == "grabber" else AMBER, Color(0, 0, 0, 0), 0, 0), 3, 0))
	return s


## `inside` with the room a mounted card needs round it. For cards in a list that
## scrolls: a list cuts what stands out of it, and the first card lost a side of its gold.
static func for_mounts(inside: Control) -> MarginContainer:
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, int(MOUNT) + 1)
	m.add_child(inside)
	return m


static func margin(px: int = 24) -> MarginContainer:
	var m := MarginContainer.new()
	if Shape.low():
		px = mini(px, 14)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, px)
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	return m


## `px` wide, or as wide as a phone has room for. `around` is what is already spent
## on either side of it.
static func fit(px: float, around: float = 28.0) -> float:
	return px if not Shape.low() else minf(px, Shape.LOW.x - around)


## Makes a PanelContainer row respond to the mouse AND to the keyboard/gamepad.
##
## Godot's Button is focusable and works out its own focus neighbours; a
## PanelContainer is neither, and the game's rows — every card in hand, every
## sitter, every reward — are PanelContainers. Without this they are mouse-only,
## and a keyboard or gamepad player can reach the menus and nothing else.
##
## `style` is mutated in place rather than swapped: a StyleBoxFlat handed to
## add_theme_stylebox_override stays live, so writing a property on it redraws
## the node.
static func make_interactive(wrap: Control, style: StyleBoxFlat, on_pressed: Callable, enabled: bool) -> void:
	if not enabled:
		# Still under the pointer: a card you cannot afford is one you may want to
		# read, and ignoring the mouse took its tip away with its click.
		wrap.mouse_filter = Control.MOUSE_FILTER_PASS
		wrap.focus_mode = Control.FOCUS_NONE
		return

	# Captured before anything changes them, so leaving hover or focus restores
	# whatever the caller set up rather than a hardcoded guess. card_face()
	# gives its border the card's element colour; panel_button() has no border
	# at all until one is focused.
	var base_bg: Color = style.bg_color
	var base_border: Color = style.border_color
	var base_width: int = style.border_width_left

	# PASS on a phone: a list is dragged by its rows, and a row that keeps the finger
	# to itself is a list that cannot be scrolled.
	wrap.mouse_filter = Control.MOUSE_FILTER_PASS if Shape.low() else Control.MOUSE_FILTER_STOP
	wrap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	wrap.focus_mode = Control.FOCUS_ALL

	wrap.mouse_entered.connect(func():
		style.bg_color = Color(base_bg.lerp(GOLD, 0.12), base_bg.a)
		if not wrap.has_focus():
			style.border_color = RIM if wrap.has_meta("mounted") else GOLD)
	wrap.mouse_exited.connect(func():
		style.bg_color = base_bg
		if not wrap.has_focus():
			style.border_color = base_border)
	wrap.focus_entered.connect(func():
		wrap.set_meta("since", Engine.get_process_frames())
		# A card is mounted in gold, not ringed: there is no gold on it to be told from.
		style.border_color = RIM if wrap.has_meta("mounted") else FOCUS
		style.set_border_width_all(maxi(base_width, 3))
		if not wrap.has_meta("quiet"):
			Audio.play("ui_move")
	)
	wrap.focus_exited.connect(func():
		style.border_color = base_border
		style.set_border_width_all(base_width)
	)
	wrap.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and Shape.by_touch:
			# A FINGER ACTS WHEN IT LEAVES, and only if it has not been dragging the
			# list. And a thing with something to say (a card in the hand) says it on
			# the first tap and is played on the second.
			if event.pressed:
				# THE ENGINE GIVES IT THE FOCUS BEFORE THIS RUNS, on the same press: asking
				# only whether it has it was always yes, and the first tap of every card
				# played it. It had to have it before this frame.
				wrap.set_meta("finger", [event.global_position,
					wrap.has_focus() and int(wrap.get_meta("since", -1)) != Engine.get_process_frames()])
				wrap.grab_focus()
			elif wrap.has_meta("finger"):
				var down: Array = wrap.get_meta("finger")
				wrap.remove_meta("finger")
				if event.global_position.distance_to(down[0]) < 14.0 and (down[1] or not wrap.has_meta("look_first")):
					Audio.play("ui_press")
					on_pressed.call()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			# Clicking moves focus too, so a player who starts with the mouse and
			# switches to the keyboard carries on from where they clicked rather
			# than from wherever focus happened to be left.
			wrap.grab_focus()
			# What takes something for good is looked at first, by a mouse as by a finger:
			# one click is on it, and two of them take it.
			if wrap.has_meta("two_clicks") and not event.double_click:
				wrap.accept_event()
				return
			Audio.play("ui_press")
			on_pressed.call()
			wrap.accept_event()
		elif event.is_action_pressed("ui_accept"):
			Audio.play("ui_press")
			on_pressed.call()
			wrap.accept_event()
	)


## Runs `what` in `seconds`, unless whoever owns it has gone by then.
##
## CONNECTED DIRECTLY, with no wrapper lambda. That is the whole point of this
## helper, and the reason it is not obvious:
##
## A guard wrapper — `connect(func(): if what.is_valid(): what.call())` — is the
## defensive shape everyone reaches for and it is exactly wrong. The wrapper
## CAPTURES `what`; Godot nulls a freed capture, prints an error, and calls the
## body anyway, so the guard never runs and the error is moved rather than
## removed. Connected straight to the timer, Godot's signal bookkeeping drops
## the connection when the callable's object is freed and nothing fires at all.
##
## Every deferred beat in the game goes through here: the deal, the knock, the
## ledger's pacing.
static func after(seconds: float, what: Callable) -> void:
	if seconds <= 0.0:
		what.call()
		return
	tree().create_timer(dur(seconds)).timeout.connect(what)


## Puts focus on the first thing inside `root` that can take it, so the first
## Tab or D-pad press does something visible. Deferred by a frame: grab_focus()
## needs the node in the tree with its visibility resolved, which is not yet
## true while a screen's _ready() is running.
##
## `fallback` is where to look when `root` holds nothing focusable — usually the
## whole screen, when `root` is the part a player would normally start on. Not a
## nicety: the reading screen aims focus at the HAND, and every card in a hand
## is disabled once the energy is spent, so without it nothing on the screen
## takes focus and a gamepad player cannot reach READ IT.
static func focus_first(root: Node, fallback: Node = null) -> void:
	# The node's ID, not the node. This is deferred by a frame, and a screen torn
	# down inside that frame — which happens constantly in the scene sweep, and
	# in the game whenever an action rebuilds the screen immediately — would
	# leave the lambda holding a freed capture, which Godot reports as an
	# engine-level ERROR and nulls out BEFORE the body runs, so the going_away()
	# guard inside _focus_first_now() could not prevent it.
	var id := root.get_instance_id()
	var spare := fallback.get_instance_id() if fallback != null else 0
	(func():
		if not is_instance_id_valid(id):
			return
		if _focus_first_now(instance_from_id(id)):
			return
		if spare != 0 and is_instance_id_valid(spare):
			_focus_first_now(instance_from_id(spare))
	).call_deferred()


static func _focus_first_now(node: Node) -> bool:
	if going_away(node):
		return false
	if node is Control:
		var c: Control = node
		# `disabled` matters as much as visibility: grab_focus() on a disabled
		# Button is a no-op that reports nothing, so treating it as focusable
		# ends the search having placed no focus at all. The settings rail
		# disables its selected entry, which is exactly that case.
		var usable: bool = not (c is BaseButton and (c as BaseButton).disabled)
		if c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and usable:
			c.grab_focus()
			_settle_the_scroll(c)
			return true
	for child in node.get_children():
		if _focus_first_now(child):
			return true
	return false


## Scrolls to the freshly focused control ONCE THE LAYOUT IS FINAL.
##
## ScrollContainer.follow_focus does this itself the moment focus arrives, and
## the moment focus arrives is too early: focus_first defers itself by a frame,
## which is enough for the tree but not for a GridContainer that has not yet
## worked out how tall thirteen reader tiles in two columns are. The scroll
## therefore measures itself against a content height it is about to outgrow,
## clamps, and lands at the far end — measured, the sign screen opened on
## readers seven to thirteen with the FIRST one focused ninety pixels above the
## top edge, and the mods screen opened at its own bottom.
##
## Re-asking alone does not fix it, and the reason is worth writing down:
## ensure_control_visible does NOTHING when the control is already on screen, so
## on the mods screen — where the first focusable pack is the second one, and
## visible from the top — the stale scroll simply stayed, and the screen opened
## with its first pack's title cut off above the edge. So the view is put back
## to the top FIRST and then asked to show the focused control. A screen opens
## at its top; that is the whole rule. Where the first focusable control really
## is below the fold, the second half scrolls to it, which is also right.
static func _settle_the_scroll(c: Control) -> void:
	var scroll: ScrollContainer = null
	var n: Node = c.get_parent()
	while n != null:
		if n is ScrollContainer:
			scroll = n
			break
		n = n.get_parent()
	if scroll == null:
		return
	# Bound to the scroll, so Godot drops it if the screen is gone by then —
	# see after()'s comment for why this is a connection and not a lambda.
	tree().create_timer(0.0).timeout.connect(_open_at_the_top.bind(scroll, c))


static func _open_at_the_top(scroll: ScrollContainer, c: Control) -> void:
	if not is_instance_valid(scroll) or not is_instance_valid(c):
		return
	scroll.scroll_vertical = 0
	scroll.ensure_control_visible(c)


## True if `node` or ANY ancestor is queued for deletion.
##
## is_queued_for_deletion() only reports on the node it is called ON, and these
## screens rebuild by queue_free()-ing their single root child — so every Button
## in the doomed subtree answers "no", stays in the tree until the end of the
## frame, and is the first thing a focus walk finds. Focus then lands on a node
## that vanishes, and the rebuilt screen has nothing focused.
static func going_away(node: Node) -> bool:
	var n := node
	while n != null:
		if n.is_queued_for_deletion():
			return true
		n = n.get_parent()
	return false


## A clickable multi-line row — used for every card/reader/sitter/reward
## option in the game. Deliberately built on PanelContainer + gui_input
## rather than Button: Button is a plain Control, not a Container, so a rich
## multi-Label child added to it isn't auto-sized the way a real Container's
## children are — its minimum size doesn't account for manually-added
## children at all, which (before this was rewritten) left every wrapping
## Label fighting for a ~20px column regardless of size flags. PanelContainer
## is a real Container top-to-bottom, so width flows down and each Label's
## wrapped height correctly flows back up into how tall this row ends up.
## `leading` is an optional Control placed to the left of the text — the sign
## icon on a reader row, the element badge on a sitter. It is a Control rather
## than another line because that is the whole point: these are the drawn icons
## from the design, not more characters.
## `accent`, when it has any alpha, replaces the hairline with the row's own
## colour — the element a reader belongs to, on a screen that is nothing but a
## list of them. Off by default: everywhere else these rows are a list of one
## kind of thing and a coloured edge would be noise.
static func panel_button(lines: Array, on_pressed: Callable, enabled: bool = true,
		tooltip: String = "", leading: Control = null,
		accent: Color = Color(0, 0, 0, 0)) -> Control:
	var wrap := PanelContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.tooltip_text = tooltip
	# The same flat and the same double rule as every other box: see the surfaces
	# section at the top of this file.
	var edge := Color(GOLD, 0.60 if enabled else 0.22)
	if accent.a > 0.0:
		edge = Color(accent, 0.9 if enabled else 0.35)
	var style := surface(PANEL if enabled else Color(BG, 0.94), edge, 2, 12, 1.0 if enabled else 0.0)
	wrap.add_theme_stylebox_override("panel", style)
	wrap.set_meta("row", true)
	ruled(wrap)

	make_interactive(wrap, style, on_pressed, enabled)

	var v := vbox(2)
	v.name = "Lines"
	for entry in lines:
		# A line may be something already built: a note, a row with a badge in it.
		if entry is Control:
			v.add_child(entry)
			continue
		var text: String = entry[0]
		# An empty line is a line NOT PRINTED, not a blank one. Callers build
		# these rows by appending whatever a card or a mark happens to have, and
		# a plain card — one with no rule beyond restoring — yields an empty
		# rules string. Printed, that is a visible gap between the price and the
		# flavour that reads as something missing, which is exactly what a player
		# would report it as.
		if text.strip_edges() == "":
			continue
		var size: int = entry[1] if entry.size() > 1 else 14
		var color: Color = entry[2] if entry.size() > 2 else INK
		v.add_child(block(text, size, color))
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	if leading == null:
		wrap.add_child(v)
		return wrap
	var row := hbox(12)
	# Top-aligned, not centred: the icon belongs beside the row's first line,
	# and a four-line row would otherwise float it halfway down the panel.
	leading.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(leading)
	row.add_child(v)
	wrap.add_child(row)
	return wrap


## The running SceneTree, for starting Tweens from a static helper.
##
## Node.create_tween() cannot be used here: the nodes these helpers build are
## not in the tree yet when they are constructed — the caller parents them a few
## lines later — and create_tween() goes through get_tree(), which is null until
## then. SceneTree.create_tween() only needs the tree to exist, and a Tween's
## writes land on whatever node it holds regardless of when that node was
## attached. Every screen builds and parents its whole subtree inside one
## _ready(), so the animation is correct from the first frame.
static func tree() -> SceneTree:
	return Engine.get_main_loop()


## Every animation helper below calls this immediately after create_tween().
##
## A SceneTree-level tween (see tree()) is NOT tied to any node's lifetime, and
## this UI tears down whole screens on every action — so an unbound tween
## outlives its target and writes to a freed node, which is a hard error rather
## than a silent no-op. bind_node() stops it the moment `target` leaves the tree.
static func bound_tween(target: Node) -> Tween:
	return tree().create_tween().bind_node(target)


## True when the player has turned animation off (Settings' animation_scale
## at 0). Every animate_* helper checks this and jumps straight to the end
## state instead of tweening — so "off" genuinely means no motion, not fast
## motion, which is the point for anyone who set it for motion sensitivity.
static func motion_off() -> bool:
	return Settings.animation_scale() <= 0.01


## A duration at the player's chosen game speed. Bigger speed, shorter duration.
##
## ZERO WHEN MOTION IS OFF, not a huge number. Every animation in the game is
## supposed to check motion_off() and jump to its end state, and today they all
## do — but dividing by a floor of 0.01 meant that the day one did not, its
## animation would take a hundred times as long instead of no time at all. An
## instant setting that makes something slower is the worst possible answer.
static func dur(seconds: float) -> float:
	if motion_off():
		return 0.0
	return seconds / maxf(Settings.animation_scale(), 0.01)


## The width of the caption column every settings row starts with. Scales with
## text_scale, or a 30% larger caption is clipped by a column sized for 100%.
static func caption_width() -> float:
	return 214.0 * text_scale


## A comfortable measure for prose: past roughly this width the eye loses the
## start of the next line. The rules, the credits and the mods list are the only
## screens that are paragraphs rather than columns of play, and all three want
## the same measure.
const READING_MEASURE := 780.0


## Centres a whole page — heading, body and buttons — instead of anchoring it to
## the left margin.
##
## Every reading screen already held its text to READING_MEASURE, which is the
## right call, but held it in the left corner: on a 1280 canvas that left four
## hundred pixels of nothing down the right-hand side, and an ultrawide window
## grew the emptiness while the words stayed where they were. The page looked
## cropped rather than composed.
##
## One of these screens had already set SIZE_SHRINK_CENTER on the text column
## and it did nothing, which is the trap worth writing down: **ScrollContainer
## does not centre its child.** It reads the horizontal size flag only to decide
## whether to stretch the child to its own width (EXPAND_FILL) or leave it at
## its minimum — the alignment half of SHRINK_CENTER is dropped, so the column
## sat at the left edge with the flag set. Centring therefore has to happen
## ABOVE the scroll — on the page vbox inside the MarginContainer, which is a
## plain Container and does honour it. Doing it there also moves the heading and
## the buttons with
## the text, which is what makes it read as one column rather than three things
## that happen to be near each other, and puts the scrollbar at the column's
## edge instead of the screen's.
##
## The measure scales with text_scale (a 30% larger font wants a proportionally
## wider line) and is clamped to the room actually available, so a canvas
## narrower than the measure gives up the centring rather than overflowing.
static func page_column(page: Control, measure: float = READING_MEASURE) -> void:
	page.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var fit := func() -> void:
		var room: float = page.get_parent_area_size().x
		# What the margins take is not room: a page as wide as the window had its way out
		# half off the side.
		if room > 0.0 and page.get_parent() is MarginContainer:
			for side in ["margin_left", "margin_right"]:
				room -= (page.get_parent() as Control).get_theme_constant(side)
		var want := measure * text_scale
		page.custom_minimum_size.x = minf(want, room) if room > 0.0 else want
	fit.call()
	var parent := page.get_parent()
	if parent is Control:
		(parent as Control).resized.connect(fit)


## A labelled row: caption on the left at a fixed width, `control` after it.
## The three setting_* helpers below all start this way; having it once means a
## row cannot drift out of alignment with its neighbours.
static func setting_row(caption: String, help: String) -> HBoxContainer:
	var row := hbox(12)
	# Said by the screen, once, for the row you are on: beside every control it was a
	# column of paragraphs.
	row.set_meta("help", help)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	# As tall as a finger, whatever is on it: the bars were eighteen units high.
	row.custom_minimum_size.y = FINGER
	var cap := label(caption, 14, INK)
	cap.custom_minimum_size.x = caption_width()
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(cap)
	return row


## A labelled dropdown bound to one string-valued Settings key. `values` are
## what gets stored; `labels` are what the player reads, already translated.
## `enabled` false greys the row out — used for a setting that is real but
## inapplicable right now (window size, in fullscreen), which is honest in a
## way that hiding the row would not be: it stays where the player remembers it.
static func setting_choice(key: String, caption: String, help: String, values: Array,
		labels: Array, enabled: bool = true, on_changed: Callable = Callable()) -> Control:
	var row := setting_row(caption, help)
	# Which setting this row is, so a test can ask whether every setting in a
	# section has a row — two once had none, and nothing noticed.
	row.set_meta("setting", key)
	var opt := OptionButton.new()
	style_button(opt)
	opt.disabled = not enabled
	var current = Settings.get_value(key)
	var selected := 0
	for i in values.size():
		opt.add_item(str(labels[i]) if i < labels.size() else str(values[i]))
		opt.set_item_metadata(i, values[i])
		if values[i] == current:
			selected = i
	opt.select(selected)
	style_text(opt, 14)
	opt.custom_minimum_size = Vector2(200, FINGER)
	opt.item_selected.connect(func(idx: int):
		Settings.set_value(key, opt.get_item_metadata(idx))
		if on_changed.is_valid():
			on_changed.call()
	)
	row.add_child(opt)
	return row


## A labelled slider row bound to one numeric Settings key. `fmt` turns the
## raw value into its readout ("80%", "1.2x", "3"); pass `whole` for keys
## whose value must stay an integer.
static func setting_slider(key: String, caption: String, help: String, fmt: Callable, whole: bool = false) -> Control:
	var def: Array = Settings.DEFS[key]
	var row := setting_row(caption, help)
	# Which setting this row is, so a test can ask whether every setting in a
	# section has a row — two once had none, and nothing noticed.
	row.set_meta("setting", key)

	var slider := HSlider.new()
	style_slider(slider)
	slider.min_value = float(def[1])
	slider.max_value = float(def[2])
	slider.step = 1.0 if whole else 0.05
	slider.value = float(Settings.get_value(key))
	slider.custom_minimum_size = Vector2(260, FINGER)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)

	var readout := label(str(fmt.call(Settings.get_value(key))), 13, GOLD)
	readout.custom_minimum_size.x = 70
	row.add_child(readout)

	# Sliders carry their explanation inline like the choice and toggle rows do,
	# rather than only in a tooltip: a pane where two row shapes explain
	# themselves and the third only does so on hover reads as unfinished, and a
	# tooltip is unreachable to a player on a gamepad.

	slider.value_changed.connect(func(v: float):
		Settings.set_value(key, int(round(v)) if whole else v)
		readout.text = str(fmt.call(Settings.get_value(key)))
	)
	return row


## A labelled on/off row bound to one boolean Settings key. `on_toggled` runs
## after the setting is stored, for keys that need extra work (e.g. reloading
## content when the mod toggle flips).
static func setting_toggle(key: String, caption: String, help: String, on_toggled: Callable = Callable()) -> Control:
	var row := setting_row(caption, help)
	# Which setting this row is, so a test can ask whether every setting in a
	# section has a row — two once had none, and nothing noticed.
	row.set_meta("setting", key)

	var box := CheckButton.new()
	style_switch(box)
	box.custom_minimum_size.y = FINGER
	box.button_pressed = bool(Settings.get_value(key))
	row.add_child(box)


	box.toggled.connect(func(pressed: bool):
		Settings.set_value(key, pressed)
		if on_toggled.is_valid():
			on_toggled.call(pressed)
	)
	return row


## A plain two-rect meter (no Theme/StyleBox fuss) — used for composure and
## energy on the Reading screen. Animates from `from_ratio` to `to_ratio`
## (pass them equal for no animation); both clamped to [0, 1].
## `projected` and `absorbed` sit AFTER the fill, in that order: what the cards
## on the table would restore if you read them now, and how much of that the
## sitter's denial would eat before it got there.
##
## The three segments are the source prototype's own bar — `hpPct`, `projPct`,
## `absorbPct`, v23 line ~726. Drawing only the first asks the player to lay
## cards toward a number they cannot see coming.
static func bar(from_ratio: float, to_ratio: float, fg: Color, w: float = 260, h: float = 14,
		duration: float = 0.5, projected: float = 0.0, absorbed: float = 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	# A flat track and flats on it, square at the ends.
	var piece := func(tone: Color, at: float, span: float) -> Panel:
		var p := Panel.new()
		p.add_theme_stylebox_override("panel", surface(tone, Color(0, 0, 0, 0), 0, 0))
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.position = Vector2(at, 0)
		p.size = Vector2(span, h)
		c.add_child(p)
		return p
	var track: Panel = piece.call(Color("3a2036"), 0.0, w)
	track.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fill: Panel = piece.call(fg, 0.0, w * clampf(from_ratio, 0.0, 1.0))
	var target_w := w * clampf(to_ratio, 0.0, 1.0)

	# The two projection segments, stacked after the fill at its TARGET width —
	# not its current one, since the fill animates and these must not chase it.
	# What is promised is CUT, like a half-shadow: it is not there yet.
	var at := target_w
	for seg: Array in [[projected, GOLD], [absorbed, VIOLET]]:
		var span: float = w * clampf(seg[0], 0.0, 1.0)
		if span < 0.5:
			continue
		var promised: Panel = piece.call(Color(seg[1]), at, span)
		promised.clip_contents = true
		promised.draw.connect(func():
			for i in int((promised.size.x + h) / 5.0) + 1:
				promised.draw_line(Vector2(i * 5.0 - h, h + 1), Vector2(i * 5.0 + 1, -1), Color(CUT, 0.75), 1.4, true)
			promised.draw_line(Vector2(0.5, 0), Vector2(0.5, h), CUT, 1.5))
		if not motion_off():
			promised.modulate.a = 0.0
			bound_tween(promised).tween_property(promised, "modulate:a", 1.0, dur(0.25))
		at += span

	if not is_equal_approx(fill.size.x, target_w):
		if motion_off():
			fill.size.x = target_w
		else:
			bound_tween(fill).tween_property(fill, "size:x", target_w, dur(duration)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return c


const STAT_NAME := 84.0

static func stat_row(caption: String, value_text: String, from_ratio: float, to_ratio: float,
		fg: Color, tooltip: String = "", projected: float = 0.0, absorbed: float = 0.0,
		projected_text: String = "") -> Control:
	var row := hbox(10)
	row.tooltip_text = tooltip
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var named := label(caption, 12, DIM)
	# One column for the names, so the bars under each other start together.
	named.custom_minimum_size.x = STAT_NAME * text_scale
	row.add_child(named)
	row.add_child(bar(from_ratio, to_ratio, fg, 260, 14, 0.5, projected, absorbed))
	var value_l := label(value_text, 12, INK)
	row.add_child(value_l)
	# The projection as a number as well as a length. A bar says "about this
	# much"; a player deciding whether one more card is worth the energy wants
	# the figure.
	if projected_text != "":
		row.add_child(label(projected_text, 12, GOLD))
	if not is_equal_approx(from_ratio, to_ratio):
		pulse(value_l, GREEN if to_ratio > from_ratio else RED)
	return row


## A quick colour flash and scale bump on a value the instant it changes, so
## the change reads as an event rather than a different number after a rebuild.
##
## Pivots from the TOP-LEFT, not the centre: this is called before layout has
## run and a fresh Control reports size (0,0) until it has, so a true centre
## pivot is not available. The content is a few characters, so it does not show.
static func pulse(node: Control, flash_color: Color, duration: float = 0.5) -> void:
	if motion_off():
		return  # nothing to restore: the node is already in its end state
	if node is Label:
		var start_color: Color = node.get_theme_color("font_color") if node.has_theme_color("font_color") else INK
		# By ID, not by node. bind_node() stops the tween when the node goes, but
		# not necessarily before a step already queued for this frame runs — and
		# a lambda holding a freed capture is reported by the engine as an ERROR
		# before its body is entered, so a guard inside the body cannot help.
		# This screen rebuilds itself on every single action, so a stat pulsing
		# as the player plays a card is exactly the shape of it.
		var id := node.get_instance_id()
		bound_tween(node).tween_method(func(c: Color):
			if not is_instance_id_valid(id):
				return
			(instance_from_id(id) as Control).add_theme_color_override("font_color", c)
		, flash_color, start_color, dur(duration)).set_trans(Tween.TRANS_CUBIC)
	node.scale = Vector2(1.35, 1.35)
	bound_tween(node).tween_property(node, "scale", Vector2.ONE, dur(duration)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Fades and scales a node in, staggered by `delay` so a hand of five reads as
## a deal rather than a simultaneous pop.
##
## MODULATE AND SCALE, never position. Everything this is used on lives inside a
## Container, and a Container re-asserts its children's `position` on every
## layout pass — an animated position fights it and snaps back. modulate and
## scale are not part of Container layout and are safe to drive.
static func animate_in(node: Control, delay: float = 0.0, duration: float = 0.32) -> void:
	if motion_off():
		return  # leave it fully visible at rest scale; no fade-in to play
	node.modulate.a = 0.0
	node.scale = Vector2(0.75, 0.75)
	var t := bound_tween(node)
	t.set_parallel(true)
	t.tween_property(node, "modulate:a", 1.0, dur(duration)).set_delay(dur(delay)).set_trans(Tween.TRANS_QUAD)
	t.tween_property(node, "scale", Vector2.ONE, dur(duration)).set_delay(dur(delay)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The person sitting across the table: shoulders out of the bottom of the
## frame, a collar, a neck, a head, hair and a face. It follows the source's
## MOODS state machine (v23 ~1147) in spirit — composure legible on the face
## rather than only in a number.
##
## `art` is an optional delivered portrait (Art.sitter_texture); when present it
## replaces the drawing entirely, keeping only the composure glow behind it.
## Null — the state of every sitter until an artist delivers — falls through to
## the placeholder below.
##
## Everything drawn answers to two things and nothing else:
##
##   COMPOSURE  how far they have been mended, 0 to 1. The brows lift and arch,
##              the eyes open, the mouth goes from a flat line to something
##              close to a smile, the shoulders come down out of their hunch,
##              and their element warms behind them. Someone closing off and
##              someone reached should not need a number to tell apart.
##   WHO THEY ARE  a stable hash of the sitter's key picks the hair, the
##              colouring, the width of the face and the moustache. DERIVED,
##              never random: a face that changes between two screens is not a
##              person.
##
## PLACEHOLDER, on the same terms as scenes/Table.gd — geometry, not
## illustration. See docs/ART_GUIDE.md.
static func sitter_portrait(sitter: Dictionary, hp_ratio: float, art: Texture2D = null, was: Texture2D = null) -> Control:
	var el := str(sitter.get("el", ""))
	if art != null:
		return sitter_portrait_art(el, hp_ratio, art, was)
	var port := Control.new()
	# 3:4, the same shape the delivered portraits are authored at, so swapping
	# one in does not move the layout around it.
	port.custom_minimum_size = PORTRAIT_SLOT
	var r := clampf(hp_ratio, 0.0, 1.0)
	# name + role, because that is what a sitter is identified BY in the data —
	# there is no key field. An earlier version asked for one, got "" for every
	# sitter, and drew the same person ten times.
	var who := _face_of("%s/%s" % [sitter.get("name", ""), sitter.get("role", "")],
		str(sitter.get("p", "")))
	# The face this portrait actually got, hung on the node. A headless test has
	# no pixels to compare, and a test that derives the key for itself proves
	# only that two copies of one line agree — which is exactly the bug that
	# happened here, asking sitters for a `k` field they do not have. Reading it
	# back off the real portrait is the only version of this check that would
	# have caught that.
	port.set_meta("face", who)
	port.draw.connect(func(): _draw_bust(port, who, el, r))
	port.resized.connect(func(): port.queue_redraw())
	return port


## Skin, hair and clothes to pick from. Small palettes on purpose: a village in
## the rain, not a character creator.
const SKIN_TONES := [
	Color(0.80, 0.66, 0.55), Color(0.68, 0.53, 0.42),
	Color(0.86, 0.73, 0.63), Color(0.55, 0.41, 0.32),
	Color(0.74, 0.60, 0.50),
]
const HAIR_TONES := [
	Color(0.16, 0.12, 0.10), Color(0.30, 0.20, 0.13), Color(0.45, 0.33, 0.20),
	Color(0.62, 0.60, 0.58), Color(0.82, 0.80, 0.77), Color(0.35, 0.14, 0.09),
]
const CLOTH_TONES := [
	Color(0.17, 0.19, 0.24), Color(0.22, 0.18, 0.16), Color(0.15, 0.22, 0.20),
	Color(0.26, 0.22, 0.17), Color(0.19, 0.16, 0.22),
]
## 0 cropped · 1 long · 2 receding · 3 tied up · 4 headscarf
const HAIR_STYLES := 5


## Everything about a face that is not composure, derived from the sitter's key
## so it is the same face every time you meet them.
##
## `pronoun` is the sitter's own `p` field, and the ONLY thing it decides is the
## moustache. Everything else comes from the hash, for everybody — deriving more
## from a pronoun would invent people the writing did not write.
static func _face_of(key: String, pronoun: String = "") -> Dictionary:
	var h := _stable_hash(key)
	return {
		"skin": SKIN_TONES[h % SKIN_TONES.size()],
		"hair": HAIR_TONES[(h / 5) % HAIR_TONES.size()],
		"cloth": CLOTH_TONES[(h / 31) % CLOTH_TONES.size()],
		"style": (h / 173) % HAIR_STYLES,
		# A narrow face and a broad one at the extremes, most in between.
		"width": 0.88 + float((h / 907) % 5) * 0.06,
		"moustache": pronoun == "he" and (h / 3313) % 3 == 0,
		"nose": 0.9 + float((h / 11) % 4) * 0.1,
	}


## Deliberately NOT String.hash(). That is an engine detail with no promise
## attached, and a face that quietly rearranges itself on a Godot upgrade would
## be a very confusing bug to be handed. This is nine lines and it is ours.
static func _stable_hash(text: String) -> int:
	var h := 2166136261
	for i in text.length():
		h = (h ^ text.unicode_at(i)) * 16777619
		h = h & 0x7FFFFFFF
	return h


static func _draw_bust(c: Control, who: Dictionary, el: String, r: float) -> void:
	var w := c.size.x
	var h := c.size.y
	if w < 8.0 or h < 8.0:
		return
	var skin: Color = who["skin"]
	var hair: Color = who["hair"]
	var cloth: Color = who["cloth"]
	var shade := skin.darkened(0.28)
	var line := skin.darkened(0.62)
	var glow := el_color(el)

	# Their element behind them, warming as they are reached. This is the one
	# part of the old drawing worth keeping: it reads across the room.
	for i in range(6, 0, -1):
		var f := float(i) / 6.0
		c.draw_circle(Vector2(w * 0.5, h * 0.42), w * 0.56 * f, Color(glow, 0.020 + r * 0.030))

	# Shoulders. They come DOWN as composure climbs — a person who has been got
	# through to stops holding themselves up.
	var drop := h * 0.02 * r
	var shoulder_y := h * 0.76 + drop
	var shoulders := PackedVector2Array([
		Vector2(w * 0.20, shoulder_y), Vector2(w * 0.80, shoulder_y),
		Vector2(w * 1.02, h * 1.05), Vector2(-w * 0.02, h * 1.05),
	])
	c.draw_colored_polygon(_soft_poly(shoulders, w * 0.16), cloth)

	# Neck, then the collar over the bottom of it.
	c.draw_rect(Rect2(w * 0.41, h * 0.56, w * 0.18, h * 0.24), shade)
	var collar := PackedVector2Array([
		Vector2(w * 0.34, shoulder_y - h * 0.03), Vector2(w * 0.5, shoulder_y + h * 0.06),
		Vector2(w * 0.66, shoulder_y - h * 0.03), Vector2(w * 0.66, shoulder_y + h * 0.02),
		Vector2(w * 0.5, shoulder_y + h * 0.11), Vector2(w * 0.34, shoulder_y + h * 0.02),
	])
	c.draw_colored_polygon(collar, cloth.lightened(0.10))

	# The head.
	var cx := w * 0.5
	var cy := h * 0.37
	var rx: float = w * 0.27 * float(who["width"])
	var ry := h * 0.25
	_ellipse(c, Vector2(cx, cy + h * 0.012), rx * 1.03, ry * 1.03, line)
	_ellipse(c, Vector2(cx, cy), rx, ry, skin)
	# Ears, and the jaw shadow under the chin.
	for side: float in [-1.0, 1.0]:
		_ellipse(c, Vector2(cx + side * rx * 0.98, cy + ry * 0.12), rx * 0.13, ry * 0.16, shade)
	_ellipse(c, Vector2(cx, cy + ry * 0.86), rx * 0.55, ry * 0.10, Color(line, 0.18))

	_draw_hair(c, who, Vector2(cx, cy), rx, ry, hair)
	_draw_face(c, who, Vector2(cx, cy), rx, ry, r, line, shade, hair)


## Where the hair stops, per style, as multiples of (rx, ry) from the centre of
## the head — left temple, over the brow, and back down to the right. This is
## the whole difference between the styles that have a crown: a RECEDING
## hairline is a hairline further back, not a different kind of object.
const HAIRLINES := {
	0: [Vector2(0.86, -0.30), Vector2(0.44, -0.56), Vector2(0.0, -0.46), Vector2(-0.44, -0.56), Vector2(-0.86, -0.30)],
	1: [Vector2(0.86, -0.30), Vector2(0.44, -0.56), Vector2(0.0, -0.46), Vector2(-0.44, -0.56), Vector2(-0.86, -0.30)],
	2: [Vector2(0.98, -0.12), Vector2(0.42, -0.76), Vector2(0.0, -0.64), Vector2(-0.42, -0.76), Vector2(-0.98, -0.12)],
	3: [Vector2(0.84, -0.34), Vector2(0.42, -0.60), Vector2(0.0, -0.52), Vector2(-0.42, -0.60), Vector2(-0.84, -0.34)],
}


static func _draw_hair(c: Control, who: Dictionary, at: Vector2, rx: float, ry: float, hair: Color) -> void:
	var style: int = who["style"]
	if style == 4:
		# A headscarf: over the crown and down past the jaw, tied at the side.
		var scarf := PackedVector2Array([
			at + Vector2(-rx * 1.10, ry * 0.10), at + Vector2(-rx * 0.95, -ry * 0.80),
			at + Vector2(0, -ry * 1.14), at + Vector2(rx * 0.95, -ry * 0.80),
			at + Vector2(rx * 1.10, ry * 0.10), at + Vector2(rx * 0.86, ry * 0.92),
			at + Vector2(0, ry * 1.02), at + Vector2(-rx * 0.86, ry * 0.92),
		])
		c.draw_colored_polygon(_soft_poly(scarf, rx * 0.35), hair.lightened(0.18))
		_ellipse(c, at + Vector2(-rx * 1.02, ry * 0.30), rx * 0.22, ry * 0.16, hair.lightened(0.28))
		return

	# The crown, sitting a little proud of the skull, closed off by a HAIRLINE
	# rather than by a straight cut across the middle of the face. The first
	# version closed at head-centre height and read as a knitted hat pulled down
	# over the eyebrows; the second gave the receding style two side blobs that
	# read as earmuffs.
	var cap := PackedVector2Array()
	var steps := 18
	var span: float = 0.30 if style != 2 else 0.12
	for i in steps + 1:
		var a := (PI - span) + float(i) / float(steps) * (PI + span * 2.0)
		cap.append(at + Vector2(cos(a) * rx * 1.05, sin(a) * ry * 1.06))
	for point: Vector2 in HAIRLINES[style]:
		cap.append(at + Vector2(point.x * rx, point.y * ry))
	c.draw_colored_polygon(cap, hair)

	if style == 1:
		# Long: down both sides to below the jaw.
		for side: float in [-1.0, 1.0]:
			var fall := PackedVector2Array([
				at + Vector2(side * rx * 1.02, -ry * 0.55),
				at + Vector2(side * rx * 1.16, ry * 0.30),
				at + Vector2(side * rx * 1.02, ry * 1.30),
				at + Vector2(side * rx * 0.66, ry * 1.24),
				at + Vector2(side * rx * 0.80, ry * 0.10),
			])
			c.draw_colored_polygon(_soft_poly(fall, rx * 0.20), hair)
	elif style == 3:
		# Tied up, which from the front is a shape behind the head.
		_ellipse(c, at + Vector2(0, -ry * 1.16), rx * 0.34, ry * 0.28, hair.darkened(0.10))


static func _draw_face(c: Control, who: Dictionary, at: Vector2, rx: float, ry: float,
		r: float, line: Color, shade: Color, hair: Color) -> void:
	var eye_x := rx * 0.42
	var eye_y := at.y + ry * 0.06        # eyes sit ON the midline of a head
	var eye_rx := rx * 0.21
	var eye_ry := ry * 0.135

	# Brows: low and flat when they are closed off, lifted and arched when they
	# have been reached.
	var lift := ry * (0.30 + 0.12 * r)
	var arch := 0.06 + 0.26 * r
	for side: float in [-1.0, 1.0]:
		var bx := at.x + side * eye_x
		var by := eye_y - lift
		c.draw_line(Vector2(bx - rx * 0.24, by + side * arch * rx * 0.30),
			Vector2(bx + rx * 0.24, by - side * arch * rx * 0.30),
			Color(hair.darkened(0.15), 0.9), maxf(1.5, rx * 0.075), true)

	# Eyes. The eye is always the same SIZE; what changes is how much of it the
	# lid covers — which is how an eye actually works, and the only version of
	# this that reads. Scaling the whole eye down instead gave a one-pixel white
	# bar at low composure that looked like a pair of spectacles.
	var open := lerpf(0.30, 1.0, r)
	for side: float in [-1.0, 1.0]:
		var ex := at.x + side * eye_x
		var eye := Vector2(ex, eye_y)
		_ellipse(c, eye, eye_rx, eye_ry, Color(0.90, 0.88, 0.85))
		_ellipse(c, eye + Vector2(side * eye_rx * 0.10, 0), eye_rx * 0.46, eye_ry * 0.86,
			Color(0.17, 0.13, 0.11))
		if r > 0.4:
			c.draw_circle(eye + Vector2(-eye_rx * 0.22, -eye_ry * 0.30),
				maxf(0.8, eye_rx * 0.20), Color(1, 1, 1, (r - 0.4) * 1.1))
		# The lid, in skin, coming down over the top of it — the SAME ellipse
		# shifted up, so its lower edge is curved like an eyelid instead of the
		# straight cut a rectangle leaves across the eye.
		var cover := eye_ry * 2.0 * (1.0 - open)
		if cover > 0.4:
			_ellipse(c, Vector2(ex, eye_y - eye_ry * 2.0 + cover), eye_rx * 1.04, eye_ry * 1.04, shade)
		c.draw_line(Vector2(ex - eye_rx, eye_y - eye_ry * 1.02 + cover),
			Vector2(ex + eye_rx, eye_y - eye_ry * 1.02 + cover),
			Color(line, 0.75), maxf(1.0, rx * 0.055), true)

	# Nose: two short strokes, because a drawn nose at this size is a smudge.
	var nose_top := eye_y + ry * 0.14
	var nose_len: float = ry * 0.20 * float(who["nose"])
	c.draw_line(Vector2(at.x - rx * 0.05, nose_top), Vector2(at.x - rx * 0.11, nose_top + nose_len),
		Color(line, 0.38), maxf(1.0, rx * 0.05), true)
	c.draw_line(Vector2(at.x - rx * 0.11, nose_top + nose_len), Vector2(at.x + rx * 0.05, nose_top + nose_len),
		Color(line, 0.38), maxf(1.0, rx * 0.05), true)

	# Mouth: a flat line closed off, a small smile reached. Drawn as a curve
	# rather than an arc so the ends can stay put while the middle moves.
	var mouth_y := at.y + ry * 0.62
	var half := rx * lerpf(0.24, 0.36, r)
	var curve := ry * lerpf(-0.02, 0.17, r)
	var pts := PackedVector2Array()
	for i in 13:
		var t := float(i) / 12.0
		pts.append(Vector2(at.x - half + t * half * 2.0, mouth_y - sin(t * PI) * curve))
	c.draw_polyline(pts, Color(line, 0.85), maxf(1.6, rx * 0.065), true)

	if who["moustache"]:
		var my := mouth_y - ry * 0.14
		var m := PackedVector2Array([
			Vector2(at.x - rx * 0.32, my - ry * 0.02),
			Vector2(at.x, my - ry * 0.09),
			Vector2(at.x + rx * 0.32, my - ry * 0.02),
			Vector2(at.x + rx * 0.20, my + ry * 0.07),
			Vector2(at.x, my + ry * 0.02),
			Vector2(at.x - rx * 0.20, my + ry * 0.07),
		])
		c.draw_colored_polygon(_soft_poly(m, rx * 0.07), Color(hair, 0.92))


## A filled ellipse. draw_circle only does circles, and nothing about a head is.
static func _ellipse(c: Control, at: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var steps := 30
	for i in steps:
		var a := float(i) / float(steps) * TAU
		pts.append(at + Vector2(cos(a) * rx, sin(a) * ry))
	c.draw_colored_polygon(pts, col)


## A polygon with its corners rounded off — shoulders, a fall of hair, a
## moustache. Same construction as Table.gd's _soften(); kept here rather than
## reached for across files because UIKit is loaded from places Table is not.
static func _soft_poly(points: PackedVector2Array, radius: float) -> PackedVector2Array:
	var n := points.size()
	if n < 3 or radius <= 0.0:
		return points
	var out := PackedVector2Array()
	for i in n:
		var prev := points[(i - 1 + n) % n]
		var cur := points[i]
		var next := points[(i + 1) % n]
		var a := cur + (prev - cur).normalized() * minf(radius, (prev - cur).length() * 0.45)
		var b := cur + (next - cur).normalized() * minf(radius, (next - cur).length() * 0.45)
		for j in 5:
			var t := float(j) / 4.0
			out.append(a.lerp(cur, t).lerp(cur.lerp(b, t), t))
	return out


## The slot a delivered portrait gets, and the shape it is authored in: 3:4,
## the same rectangle the drawn placeholder occupies, so a portrait arriving
## moves nothing on the screen around it.
## EXACTLY 3:4, computed rather than typed: it was 112x148, which is 1.32 and
## not 1.33, so a 768x1024 portrait lost a sliver off the top and bottom — a
## detail nobody would ever have noticed, in a guide that now promises the whole
## image is shown.
const PORTRAIT_SLOT := Vector2(112, 112.0 * 4.0 / 3.0)


## Delivered-portrait variant of sitter_portrait(), for sitters and readers
## alike. The artwork carries the face; the composure glow is a RIM around it.
##
## THREE THINGS WERE WRONG HERE, and all three were invisible because no
## portrait has been delivered yet:
##
##   - the slot was 96x96 while the placeholder beside it is 112x148, so the
##     header would jump the day an artist finished one;
##   - the doc comment said the 3:4 image was cropped square "biased to the top
##     where the face is". KEEP_ASPECT_COVERED centres — there is no bias — so
##     it took the middle and cut the top of the head off. The slot is 3:4 now,
##     which is the shape the guide asks for, so nothing is cropped at all;
##   - the glow it promised "so the they're-softening read survives" was drawn
##     UNDER an opaque covering texture. It survived nowhere.
static func sitter_portrait_art(el: String, hp_ratio: float, art: Texture2D, was: Texture2D = null) -> Control:
	var port := Control.new()
	port.custom_minimum_size = PORTRAIT_SLOT
	var flush := clampf(hp_ratio, 0.0, 1.0)
	var glow := el_color(el)
	# They breathe, and the lamp is on them (sitter.gdshader).
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/sitter.gdshader")
	mat.set_shader_parameter("alive", 0.0 if motion_off() else 1.0)
	mat.set_shader_parameter("phase", float(hash(art.resource_path) % 628) / 100.0)

	var show := func(texture: Texture2D) -> TextureRect:
		var tex := TextureRect.new()
		tex.texture = texture
		tex.set_anchors_preset(Control.PRESET_FULL_RECT)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tex.material = mat
		port.add_child(tex)
		return tex
	# Their face CHANGES in front of you: what the last reading did to them, a
	# beat after its number has landed, rather than a different picture there.
	if was != null and was != art and not motion_off():
		show.call(was)
		var now: TextureRect = show.call(art)
		now.modulate.a = 0.0
		bound_tween(now).tween_property(now, "modulate:a", 1.0, dur(0.9)).set_delay(dur(0.35)).set_trans(Tween.TRANS_SINE)
		var sigh := bound_tween(port)
		sigh.tween_method(func(k: float): mat.set_shader_parameter("sigh", k), 0.0, 1.0, dur(0.8)).set_delay(dur(0.35))
		sigh.tween_method(func(k: float): mat.set_shader_parameter("sigh", k), 1.0, 0.0, dur(2.6))
	else:
		show.call(art)
	# A frame: the portrait is a picture on the plate, not a hole in it.
	var frame := Panel.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var edge := StyleBoxFlat.new()
	edge.draw_center = false
	edge.border_color = CUT
	edge.set_border_width_all(3)
	frame.add_theme_stylebox_override("panel", edge)
	port.add_child(frame)

	# ON TOP, and only at the edges: a rim that reaches a few pixels in and
	# fades out, so composure stays readable without the face being tinted.
	var rim := Control.new()
	rim.name = "Composure"
	rim.set_anchors_preset(Control.PRESET_FULL_RECT)
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rim.draw.connect(func():
		if flush <= 0.05:
			return
		var steps := 8
		for i in steps:
			var t := float(i) / float(steps)
			rim.draw_rect(Rect2(Vector2(i, i), rim.size - Vector2(i, i) * 2.0),
				Color(glow, (0.10 + flush * 0.22) * (1.0 - t) / float(steps)), false, 2.0)
	)
	rim.resized.connect(func(): rim.queue_redraw())
	port.add_child(rim)
	return port


## A tinted rounded-square badge holding one of the prototype's vector icons —
## its elIcon()/archIcon(), proportions and all: the icon at 68% of the box, a
## corner radius of 30%, the ground at 24% of the icon's colour and a hairline
## border at 52%.
##
## Returns null when there is no such icon, so a caller can fall back to the
## text glyph rather than leaving a hole. Never assume one exists: a mod can
## add elements without adding art for them.
static func icon_badge(kind: String, name: String, size: int, color: Color, paper: bool = false) -> Control:
	# On a card the badge is an enamel pin: solid, dark, the sign bright on it.
	# The see-through tile the panels use disappears into ivory.
	if paper:
		color = color.lightened(0.45)
	var px := int(round(size * Icons.ICON_FRACTION))
	var tex := Icons.texture(kind, name, px * 2, color)   # 2x, for a crisp downscale
	if tex == null:
		return null

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(size, size)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(color.darkened(0.72), 1.0) if paper else Color(color, Icons.BADGE_FILL_ALPHA)
	style.border_color = Color(color, Icons.BADGE_BORDER_ALPHA)
	style.set_border_width_all(1)
	var r := int(round(size * Icons.RADIUS_FRACTION))
	for corner in ["corner_radius_top_left", "corner_radius_top_right",
			"corner_radius_bottom_left", "corner_radius_bottom_right"]:
		style.set(corner, r)
	style.set_content_margin_all(int(round((size - px) * 0.5)))
	box.add_theme_stylebox_override("panel", style)

	var img := TextureRect.new()
	img.texture = tex
	img.custom_minimum_size = Vector2(px, px)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(img)
	return box


## The badge for a card's archetype, in the archetype's own colour. Null when
## the card has none — twenty-two of the base cards are plain.
static func archetype_badge(key: String, size: int = 16, paper: bool = false) -> Control:
	if key == "":
		return null
	var rec: Dictionary = Content.archetypes.get(key, {})
	if rec.is_empty():
		return null
	return icon_badge("archetype", key, size, Color(str(rec.get("color", "#eae4d7"))), paper)


## What an archetype means, for a card's tooltip — the source's own one-line
## description of each family.
static func archetype_text(key: String) -> String:
	var rec: Dictionary = Content.archetypes.get(key, {})
	if rec.is_empty():
		return ""
	# THE NAME TRANSLATES TOO. It was key.to_upper() — the raw registry id — so
	# a French card's tooltip read "TIMING — Une bonne syntaxe fait beaucoup",
	# half in each language. The name is a `name` field on the same locale
	# record, falling back to the id in upper case for a mod that adds an
	# archetype without one.
	return "%s — %s" % [
		I18n.content("archetype/" + key, "name", key.to_upper()),
		I18n.content("archetype/" + key, "text", str(rec.get("text", "")))]


## The badge for an element, in the element's own colour.
static func el_badge(el: String, size: int = 18, paper: bool = false) -> Control:
	if el == null or str(el) == "":
		return null
	return icon_badge("element", str(el), size, el_color(str(el)), paper)


## An element badge followed by its name, as a row — the Control counterpart of
## el_tag(), which stays for the places that genuinely need a String (tooltips,
## and text built by Run.gd). Falls back to el_tag() when there is no icon.
static func el_row(el: String, size: int = 16, color: Color = INK) -> Control:
	var row := hbox(6)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var badge := el_badge(el, size)
	if badge != null:
		row.add_child(badge)
		row.add_child(label(I18n.element_field(str(el), "label"), size - 3, color))
	else:
		row.add_child(label(el_tag(str(el)), size - 3, color))
	return row


static func el_color(el: String) -> Color:
	var elements: Dictionary = Content.elements
	var hex: String = elements.get(el, {}).get("color", "#EAE4D7")
	return Color(hex)


## WHAT KIND OF CARD THIS IS, one word for every card: an element, or one of the
## three things a card can be instead. The card's colour, its icon and the word
## on it all come from here, so no two screens can name the same card differently.
static func card_kind(c: Dictionary) -> String:
	if c.get("wild", false):
		return "every"
	if c.get("chroma", false) or c.get("any", false):
		return "shifting"
	var el = c.get("el")
	return str(el) if el != null and str(el) != "" else "neutral"


## The kinds that are not elements: what they are called and their colour.
const KINDS := {
	"neutral": ["NEUTRAL", Color(0.70, 0.66, 0.60)],
	"shifting": ["SHIFTING", Color(0.69, 0.56, 0.86)],
	"every": ["EVERY ELEMENT", Color(0.90, 0.74, 0.32)],
}


static func kind_color(kind: String) -> Color:
	return KINDS[kind][1] if KINDS.has(kind) else el_color(kind)


static func kind_name(kind: String) -> String:
	return I18n.t(KINDS[kind][0]) if KINDS.has(kind) else I18n.element_field(kind, "label")


## The kind as it is always shown: its icon, bare, in its colour, and never its word.
## The colour of the card has said it already, and a word on every card is a hand of
## words. Being of no element is not said at all. What the icons are is in the rules.
static func kind_row(kind: String, size: int = 15, color: Color = Color(0, 0, 0, 0)) -> Control:
	var tint := color if color.a > 0.0 else kind_color(kind)
	var icon: Control = null
	if kind != "neutral":
		icon = kind_icon(kind, int(round(size * text_scale * _zoom)), tint)
		if icon == null:
			icon = label(kind_name(kind), 11, tint)   # a mod's element, with no drawing
	if icon == null:
		icon = Control.new()
	icon.name = "Kind"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


## The icon alone, or null for a mod's element that has none.
static func kind_icon(kind: String, px: int, color: Color) -> TextureRect:
	var tex := Icons.texture("kind" if KINDS.has(kind) else "element", kind, px * 2, color)
	if tex == null:
		return null
	var img := TextureRect.new()
	img.texture = tex
	img.set_meta("kind", kind)
	img.custom_minimum_size = Vector2(px, px)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return img


## The element's name, for the places that need a String.
static func el_tag(el: String) -> String:
	if el == null or el == "":
		return ""
	return I18n.element_field(el, "label")


## The specification prints an element inside a rule as a shape (△ ▽ ◇ □), which
## a player has to have been told. Rules.auto_text() keeps them, because it is
## compared with the specification letter for letter; what is printed says the
## element's name.
static func in_words(text: String) -> String:
	for el in Content.elements:
		var glyph := str(Content.elements[el].get("glyph", ""))
		if glyph != "":
			text = text.replace(glyph, el_tag(str(el)))
	return text


## A RULE SOMEBODY BRINGS WITH THEM: a coloured edge, what it is called in small
## capitals, and the rule itself in plain ink. The colour says which kind of rule
## it is and is not asked to carry the words: violet and gold paragraphs on a
## dark ground are what nobody could read.
##
## With `kind`, the caption opens with that element's icon: a sign is OF an
## element, so the two are one line (sign_note()).
static func rule_note(caption: String, rule: String, flavour: String, tint: Color, kind: String = "", brief: bool = false) -> Control:
	var box := MarginContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("margin_left", 11)
	box.tooltip_text = flavour
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.draw.connect(func(): box.draw_rect(Rect2(0, 3, 3, box.size.y - 6), Color(tint, 0.9)))
	box.resized.connect(func(): box.queue_redraw())
	var col := vbox(0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(col)
	if brief:
		# The rule alone, on a line with its element: the reading, where it is read
		# over and over. What it is called goes to the hover with the flavour.
		# Unless the line opens with it already: a note saying CANCER over "CANCER."
		box.tooltip_text = "%s. %s" % [caption, flavour] if not rule.begins_with(caption) else flavour
		var line := hbox(6)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mark := kind_icon(kind, int(round(16 * text_scale)), tint.lightened(0.2)) if kind != "" else null
		if mark != null:
			mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			line.add_child(mark)
		line.add_child(block(rule, 14, INK))
		col.add_child(line)
		return box
	var name_l := block(caption, 10, tint.lightened(0.35))
	name_l.add_theme_font_override("font", font("bold"))
	var icon := kind_icon(kind, int(round(15 * text_scale)), tint) if kind != "" else null
	if icon != null:
		var named := hbox(5)
		named.mouse_filter = Control.MOUSE_FILTER_IGNORE
		named.add_child(icon)
		named.add_child(name_l)
		col.add_child(named)
	else:
		col.add_child(name_l)
	col.add_child(block(rule, 13, INK))
	return box


## WHAT THEIR SIGN DOES, under the element it belongs to: the icon of air, then
## "AQUARIUS — THE ABSENCE". The element is the SIGN's, the one Rules.simulate() pays +2 for.
## The sitter's own (`el` in sitters.json) is what their portrait is lit with and
## no rule reads it; it was printed beside their name as if it were the one to
## play to, and disagreed with this more often than not.
static func sign_note(q: Dictionary, sitter: Dictionary, brief: bool = false) -> Control:
	var el := str(q.get("el", ""))
	var caption := "%s — %s" % [I18n.sign_field(q, "n"), I18n.sign_field(q, "dn")]
	if el != "":
		# The icon in front of it is the element; a mod's may not have one.
		if Icons.texture("element", el, 32, Color.WHITE) == null:
			caption = "%s · %s" % [el_tag(el), caption]
	return rule_note(caption, I18n.sign_rule(q, sitter), I18n.sign_flavour(q, sitter),
		el_color(el) if el != "" else VIOLET, el, brief)


## What their work does, under what they are: "THE PRIEST" over the priest's
## rule. Null when it does nothing, and then somebody else has to say the role.
static func job_note(sitter: Dictionary, brief: bool = false) -> Control:
	var role := str(sitter.get("role", ""))
	var pronoun := str(sitter.get("p", "they"))
	var job: Dictionary = Content.get_job(role)
	var rule := I18n.fill(I18n.job_text(role, job), pronoun)
	if rule == "":
		return null
	return rule_note(I18n.sitter_field(sitter, "role"), rule, I18n.fill(I18n.job_flavour(role, job), pronoun), INK, "", brief)


## THE READING AS A SENTENCE — what the reader has actually said to the person
## across the table, built from each laid card's `sp` clause: "Light the lamp,
## pour the tea, and ask them why."
##
## This is the game's own fiction and the source composes it (sentence(), v23
## ~2131). Every card carries an `sp` for it. Without it a reading is a row of
## card names with numbers beside them, which is a different game.
##
## `cross` is the laid line in spoken order; `sitter` supplies the pronoun for
## the empty case, which is the one line here that is not made of card text.
static func spoken_line(cross: Array, sitter: Dictionary) -> String:
	var parts: Array[String] = []
	for c in cross:
		if c is Dictionary:
			var said := I18n.card_spoken(c)
			if said != "":
				parts.append(said)
	if parts.is_empty():
		return "%s %s" % [
			I18n.t("You have not said anything yet."),
			I18n.fill(I18n.t("{S} {is} looking at your hands."), str(sitter.get("p", "they"))),
		]
	var line := parts[0]
	if parts.size() > 1:
		line = "%s %s %s" % [
			", ".join(parts.slice(0, parts.size() - 1)),
			I18n.t("and"), parts[parts.size() - 1],
		]
	return line.substr(0, 1).to_upper() + line.substr(1) + "."


## The card's name, where a card has to be a String.
static func card_summary(c: Dictionary) -> String:
	return I18n.card_name(c)


## Resolves the display-string convention Run.gd emits (see its header):
## a String is a translation key; an Array is [format_key, arg, ...] whose
## key is translated first and then "%"-formatted. Anything else stringifies.
## Empty/null yields "" so callers can pass optional fields straight through.
static func tr_line(value) -> String:
	if value == null:
		return ""
	if value is Array:
		if value.is_empty():
			return ""
		var fmt: String = I18n.t(str(value[0]))
		var args: Array = value.slice(1).map(func(a): return tr_line(a) if a is Dictionary else a)
		if args.is_empty():
			return fmt
		return fmt % (args[0] if args.size() == 1 else args)
	# A name, by where it is written (Run._named()).
	if value is Dictionary:
		return I18n.content(str(value.get("id", "")), str(value.get("field", "")), str(value.get("en", "")))
	return I18n.t(str(value))


## What a card costs to say and what it restores before any rule applies — the
## two numbers printed on its face, as a sentence.
##
## One function because it is said in two places that must not drift: the hand
## card's tooltip and the reward row. It also guarantees a card ALWAYS has
## something to say, which card_face() relies on — see its tooltip.
static func card_price(c: Dictionary) -> String:
	if not Profile.knows_card(c):
		return I18n.t("%s energy") % c.get("cost", 0)
	return I18n.t("%s energy · restores %s") % [c.get("cost", 0), c.get("f", 0)]


static func card_text(c: Dictionary) -> String:
	if not Profile.knows_card(c):
		return I18n.t("You have never said this one.")
	return card_rule(c)


## What a card does, whether or not anybody here has found out.
static func card_rule(c: Dictionary) -> String:
	if c.get("custom", false):
		return in_words(str(c.get("text", "")))
	return in_words(Rules.auto_text(c))


## The card, and the window in it that belongs to the artist.
##
## The face was 122x158 with the name floating in the middle of it, which is a
## card with no room for a picture — and when a picture DID arrive it went
## behind the whole face with the name scrimmed over it, so the drawing was
## delivered and then half covered. Both are the same mistake: the layout had no
## place set aside, so art had to take somebody else's.
##
## Now there is a place. ART_WELL is a fixed window, always present whether or
## not there is anything in it yet, and NOTHING is ever drawn over it — not the
## name, not a badge, not a scrim. The card grew by 26px to pay for it — the
## height is the tallest a card face measures at the SMALLEST interface size,
## where the fixed paddings stop shrinking but the words do. Its
## shape (4:3 landscape, the full inner width) is the genre's own: at the size a
## hand is actually read, a wide window shows a subject and a tall one shows a
## sliver of one.
##
## docs/ART_GUIDE.md states the same numbers for whoever is drawing them. If
## either moves, both move.
const CARD_FACE_SIZE := Vector2(124, 172)

## The art window as a fraction of the card's INNER width — 1.0 wide, 0.75 tall.
const ART_WELL := Vector2(1.0, 0.75)

## Card panel padding, named because the art window is measured from it.
const CARD_PAD := 8


## How much bigger a card is at the current interface size. Less than the text
## scale itself (four fifths of it): the words inside a card have to grow with
## the setting, but a card that grew at the full rate would leave no table.
##
## A function rather than a number repeated in two files, because everything
## measured against a card — the band it sits in, the hands that hold it — has
## to move with it or the fingers grip thin air. That was the bug: the band was
## a fixed 176 and a card at the top of the range is 196.
static func card_scale() -> float:
	return lerpf(1.0, text_scale, 0.8) * _zoom


## The card face at the current text scale. A fixed 122x158 with 30% larger
## type in it clips the name, so the card grows with the words — checked
## visually at both ends of the range, which is the only way this kind of thing
## is ever actually checked.
static func card_face_size() -> Vector2:
	return CARD_FACE_SIZE * card_scale()


## THE ART WINDOW. A fixed rectangle held open on every card whether or not
## there is a drawing for it yet, so a card looks the same shape empty as full
## and the day art arrives nothing moves.
##
## Empty it is a recess and nothing else — no glyph, no motif, no placeholder
## illustration. A drawing put here to fill the gap is a drawing somebody has to
## argue with later; an empty frame is an invitation.
static func art_well(art: Texture2D, scale: float = 1.0) -> Control:
	var inner := (CARD_FACE_SIZE.x - 2.0 * CARD_PAD) * card_scale() * scale
	var well := PanelContainer.new()
	well.name = "ArtWell"
	well.custom_minimum_size = Vector2(inner * ART_WELL.x, inner * ART_WELL.y)
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.clip_contents = true
	var recess := StyleBoxFlat.new()
	recess.bg_color = Color(CUT, 0.0)
	well.add_theme_stylebox_override("panel", recess)
	if art != null:
		var tex := TextureRect.new()
		tex.texture = art
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		# COVERED, not scaled: the guide asks for this window's own shape, so a
		# correctly-sized drawing loses nothing here, and one that is the wrong
		# shape fills the window rather than leaving a gap beside itself.
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		well.add_child(tex)
	return well


## A fixed-size card face for the hand fan: cost top-left, base restore
## top-right, name centred, element-coloured border. Everything else — the
## mechanic text, the flavour, the keyword glossary — moves into the hover
## tooltip, which is the source's own rule for a card at this size. The roomier
## panel_button rows the reward and shop screens use are the other choice, and
## right for a decision made once.
##
## `enabled` and `interactive` are DIFFERENT. `enabled` false is a card you
## cannot afford: greyed, and saying so. `interactive` false is a card being
## shown as an illustration — full strength, but taking neither the pointer nor
## the focus. Without the second, ten deck cards are ten focus stops that do
## nothing when pressed, standing between the player and CLOSE.
static func card_face(c: Dictionary, on_pressed: Callable, enabled: bool = true,
		interactive: bool = true) -> Control:
	var wrap := PanelContainer.new()
	wrap.custom_minimum_size = card_face_size()
	var kind := card_kind(c)
	var el_c := kind_color(kind)
	# ALWAYS STARTS WITH THE PRICE, so a card can never have an empty tooltip.
	# A plain card — no extra rule, no archetype, no flavour, no keyword — has
	# nothing else to say, and an empty tooltip means the reading screen's hand
	# label stays blank when that card is focused. That label is the only channel
	# a keyboard player has for reading a card at all.
	var tip_lines: Array = [card_price(c)]
	if card_text(c) != "":
		tip_lines.append(card_text(c))
	var known := Profile.knows_card(c)
	var arch_tip := archetype_text(str(c.get("a", ""))) if known else ""
	if arch_tip != "":
		tip_lines.append(arch_tip)
	if I18n.card_flavor(c) != "":
		tip_lines.append(I18n.card_flavor(c))
	var kw := card_keyword_tooltip(c)
	if kw != "":
		tip_lines.append(kw)
	wrap.tooltip_text = "\n\n".join(tip_lines)
	# The same, set as a page (autoload/Tips.gd): what it does first, the terms it
	# uses under that, and the writing last.
	# "Once." is left off the rule: ONCE and what it means is two lines below.
	var does := card_text(c)
	if c.get("exhaust", false) and does.ends_with(I18n.t("Once.")):
		does = does.trim_suffix(I18n.t("Once.")).strip_edges()
	wrap.set_meta("tip", {"title": I18n.card_name(c), "kind": kind, "parts": [
		["rule", does if card_text(c) != "" else card_price(c)], ["note", arch_tip]]
		+ Array(kw.split("\n\n", false)).map(func(t): return ["note", t])
		+ [["flavour", I18n.card_flavor(c)]]})
	# What the reading prints under the pointer (Reading._inspect()): the rule and
	# only the rule. The terms are in the tip. A card with no rule says its line: the
	# price is on its corners, and was printed again over it.
	var says := card_text(c) if card_text(c) != "" else I18n.card_flavor(c)
	if not known:
		says = "%s %s" % [says, I18n.card_flavor(c)]
	wrap.set_meta("line", says if says != "" else card_price(c))

	# A CARD IS PAPER IN A LINE OF INK (_draw_paper()). The panel under it is only
	# what shows round it: a mount of gold when it is the one being read.
	var style := surface(Color(CUT, 0.0), Color(GOLD, 0.0), int(MOUNT) + 2, 0)
	style.set_expand_margin_all(MOUNT)
	wrap.set_meta("mounted", true)
	wrap.add_theme_stylebox_override("panel", style)

	if interactive:
		make_interactive(wrap, style, on_pressed, enabled)
	else:
		wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.focus_mode = Control.FOCUS_NONE

	var v := vbox(4)
	var top := hbox(0)
	var ink := PAPER_INK
	var cost_l := _seal(str(c.get("cost", 0)))
	var restore_l := on_paper(label("+%s" % c.get("f", 0) if known else "?", 17), ink)
	restore_l.add_theme_font_override("font", font("bold"))
	restore_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(cost_l)
	# Between the two numbers, nothing written: a card said once is burning there
	# (_sheet()), and one that pierces has a needle through it.
	var between := Control.new()
	between.name = "Between"
	between.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	between.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(between)
	var kind_l := _sign_on_paper(kind, int(round(17 * card_scale())))
	kind_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(kind_l)
	var beside := Control.new()
	beside.custom_minimum_size.x = 2.0 * card_scale()
	top.add_child(beside)
	var inner := card_face_size().x - 2.0 * CARD_PAD - 2.0
	top.add_child(restore_l)
	# Off the rule inside the edge: a figure that touches it reads as cut.
	var off_edge := Control.new()
	off_edge.custom_minimum_size.x = 3.0 * card_scale()
	top.add_child(off_edge)
	v.add_child(top)

	# The window that belongs to the artist. Above the name, because the drawn
	# hands in the reading screen reach up over the bottom of a card, and below
	# the numbers, because those are chrome. Nothing goes over it.
	var well := art_well(Art.card_texture(c))
	v.add_child(well)

	var name_l := on_paper(block(I18n.card_name(c), 12), ink)
	name_l.add_theme_font_override("font", font("bold"))
	name_l.add_theme_constant_override("line_spacing", -4)
	# A name never widens its card: one long word ("Mid-Sentence") did, and seven
	# cards that fit became a second row nobody could see. It is set smaller.
	var set_at := type_size(12)
	for word in name_l.text.split(" "):
		set_at = mini(set_at, _fits(word, type_size(12), inner - 8.0))
	name_l.add_theme_font_size_override("font_size", set_at)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(name_l)

	var sheet := _sheet(c.get("exhaust", false), hash(str(c.get("n", ""))), enabled)
	sheet.add_child(v)
	# Drawn by the sheet: the window clips whatever would be drawn round it.
	sheet.draw.connect(func(): _draw_frame(sheet, Rect2(v.position + well.position, well.size), sign_flat(kind)))
	well.item_rect_changed.connect(sheet.queue_redraw)
	if c.get("pierce", false):
		sheet.add_child(_needle())
	wrap.set_meta("between", between)
	if not enabled:
		sheet.modulate = IN_THE_DARK
	wrap.add_child(sheet)
	if c.get("exhaust", false):
		wrap.add_child(_ember(sheet))
	return wrap


## Whether what a card is worth stands beside its price rather than in the far corner.
## In a full hand each card lies over the right of the one before, and the far corner is
## what was under it: eight prices, and one figure to choose by.
static func pack_figures(face: Control, packed: bool) -> void:
	var between: Control = face.get_meta("between", null)
	if between == null or (between.size_flags_horizontal == Control.SIZE_FILL) == packed:
		return
	between.size_flags_horizontal = Control.SIZE_FILL if packed else Control.SIZE_EXPAND_FILL
	between.custom_minimum_size.x = 5.0 * card_scale() if packed else 0.0
	var needle: Control = face.find_child("Needle", true, false)
	if needle != null:
		needle.set_meta("along", 0.26 if packed else 0.0)
		needle.queue_redraw()


## The flats of the elements as they are on paper, which are the grounds of the card
## pictures too (art/ink/ink.py). A mod's element has its own colour, darkened to be
## read on ivory.
const FLATS := {"fire": Color("c23a2b"), "water": Color("2f5f94"), "earth": Color("5c7a3c"), "air": Color("e0a23a"),
	"neutral": Color("7d6470"), "shifting": Color("8a6fc0"), "every": Color("e0a23a")}


static func sign_flat(kind: String) -> Color:
	return FLATS[kind] if FLATS.has(kind) else kind_color(kind).darkened(0.35)


## A kind's sign on a card: painted, in its flat and an ink edge (art/ink/ui.py). The
## line icon the panels use stands in for a mod's element, which nobody has painted.
static func _sign_on_paper(kind: String, px: int) -> Control:
	var row := kind_row(kind, 14, sign_flat(kind))
	if row is TextureRect:
		var painted: Texture2D = Art.ui_texture("sign-" + kind)
		if painted != null:
			(row as TextureRect).texture = painted
		row.custom_minimum_size = Vector2(px, px)
	return row


## How far the gold mount of the card being read stands out from it.
const MOUNT := 4.0


## The mat round a card's picture: ink, the flat of its element, ink. With the ground of
## the picture and the sign over it that is three times the element is said, and no word.
static func _draw_frame(sheet: Control, well: Rect2, flat: Color) -> void:
	var k := card_scale()
	sheet.draw_rect(well.grow(3.8 * k), CUT)
	sheet.draw_rect(well.grow(2.6 * k), flat)
	sheet.draw_rect(well.grow(0.7 * k), CUT)


## The paper of a card, with everything on it inside. For a card that can be said
## ONCE its edge has been burnt back (burn.gdshader), and what is on it goes with it:
## the sheet clips its children to what is left of itself. That is the whole of how
## a card says so, besides its own rule.
static func _sheet(once: bool, seed_: int, enabled: bool) -> MarginContainer:
	var sheet := MarginContainer.new()
	sheet.name = "Sheet"
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		sheet.add_theme_constant_override("margin_" + side, CARD_PAD)
	sheet.draw.connect(_draw_paper.bind(sheet))
	if once:
		var fire := ShaderMaterial.new()
		fire.shader = load("res://assets/shaders/burn.gdshader")
		fire.set_shader_parameter("unit", card_scale())
		fire.set_shader_parameter("size", card_face_size())
		fire.set_shader_parameter("phase", float(absi(seed_) % 997) * 0.37)
		fire.set_shader_parameter("alive", 0.0 if motion_off() else 1.0)
		fire.set_shader_parameter("lit", 1.0 if enabled else 0.0)
		sheet.material = fire
		sheet.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		sheet.resized.connect(func(): fire.set_shader_parameter("size", sheet.size))
	return sheet


## The line the fire has got to: ink, ember, ink, following the burnt edge. Over the
## picture as well as over the paper, which is why it is not the sheet that draws it.
static func _ember(sheet: Control) -> Control:
	var line := ColorRect.new()
	line.name = "Ember"
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat: ShaderMaterial = sheet.material.duplicate()
	mat.set_shader_parameter("only_the_line", true)
	line.material = mat
	line.resized.connect(func(): mat.set_shader_parameter("size", line.size))
	return line


## A needle through the top of a card that PIERCES: in, under the paper, and out.
static func _needle() -> Control:
	var c := Control.new()
	c.name = "Needle"
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var k := card_scale()
		var along: float = c.size.x * float(c.get_meta("along", 0.0))
		var a := Vector2(c.size.x * 0.33 + along, 17.0 * k)
		var b := Vector2(c.size.x * 0.60 + along, 6.0 * k)
		var steel := Color("efe0bd")
		var way := (b - a).normalized()
		var across := Vector2(-way.y, way.x)
		for part: Array in [[0.0, 0.34], [0.60, 1.0]]:
			var p := a.lerp(b, part[0])
			var q := a.lerp(b, part[1])
			c.draw_line(p, q, CUT, 3.8 * k, true)
			c.draw_line(p, q, steel, 1.5 * k, true)
		for hole: float in [0.35, 0.59]:
			c.draw_circle(a.lerp(b, hole), 1.7 * k, CUT, true, -1.0, true)
		c.draw_colored_polygon(PackedVector2Array([b + across * 1.9 * k, b + way * 8.0 * k, b - across * 1.9 * k]), CUT)
		c.draw_arc(a - way * 2.6 * k, 2.6 * k, 0.0, TAU, 16, CUT, 3.4 * k, true)
		c.draw_arc(a - way * 2.6 * k, 2.6 * k, 0.0, TAU, 16, steel, 1.2 * k, true))
	return c


static var _paper: Texture2D


## The sheet and its line of ink, which are one drawing.
static func _draw_paper(wrap: Control) -> void:
	if _paper == null:
		_paper = Art.ui_texture("paper")
	var r := Rect2(Vector2.ZERO, wrap.size)
	if _paper != null:
		wrap.draw_texture_rect(_paper, r, false, PAPER)
	else:
		wrap.draw_rect(r, CUT)
		wrap.draw_rect(r.grow(-3), Color("efe0bd") * PAPER)


## The size, `at` or smaller, that `text` has to be set in to be no wider than
## `room` in the bold.
static func _fits(text: String, at: int, room: float) -> int:
	var wide := font("bold").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, at).x
	return at if wide <= room else maxi(1, int(floor(at * room / wide)))


## One energy: a seal of wax with a sun in it, or the place where one was.
static func wax(d: float, whole: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(d, d)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_meta("whole", whole)
	var tex: Texture2D = Art.ui_texture("energy" if whole else "energy-spent")
	c.draw.connect(func():
		if tex != null:
			c.draw_texture_rect(tex, Rect2(Vector2.ZERO, Vector2(d, d)).grow(d * 0.06), false)
		else:
			c.draw_circle(Vector2(d, d) * 0.5, d * 0.48, CUT, true, -1.0, true)
			c.draw_circle(Vector2(d, d) * 0.5, d * 0.40, WAX if whole else Color(WAX, 0.25), true, -1.0, true))
	return c


## A card's price, pressed into wax.
static func _seal(text: String) -> Control:
	var d := 24.0 * card_scale()
	var c := Control.new()
	c.custom_minimum_size = Vector2(d, d)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var wax: Texture2D = Art.ui_texture("seal")
		if wax != null:
			c.draw_texture_rect(wax, Rect2(Vector2.ZERO, Vector2(d, d)).grow(d * 0.12), false)
		else:
			c.draw_circle(Vector2(d, d) * 0.5, d * 0.52, WAX, true, -1.0, true))
	var l := label(text, 14, Color("fff0cc"))
	l.add_theme_font_override("font", font("bold"))
	l.add_theme_constant_override("shadow_outline_size", 1)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c.add_child(l)
	return c
