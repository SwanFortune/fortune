## Autoload. Localization for both halves of the game's text.
##
## There are two kinds of translatable string here and they need different
## handling, so this exposes two lookups:
##
##  1. UI chrome — "SETTINGS", "BACK", "YOUR HAND". Written in .gd files.
##     Looked up with t(). The ENGLISH SOURCE STRING IS THE KEY (the gettext
##     approach) rather than an invented code like UI_SETTINGS_TITLE: the
##     call sites stay readable, no key registry has to be kept in sync, and
##     an untranslated string falls back to correct English instead of
##     showing a raw key to the player.
##
##  2. Content — card names, flavor, sitter dialogue, sign rules. Lives in
##     data/*.json, is moddable, and is addressed by the SAME slug ids the
##     art manifest uses (card/pour-the-tea, sitter/mme-perrot), plus the
##     field: "card/pour-the-tea/n". Looked up with content().
##
## Locale data rides the ordinary mod pipeline: a locale file is just another
## registry ("locale_fr") merged by ModLoader like any other, so a mod ships
## translations — of its own content or of the base game's — exactly the way
## it ships cards, with no separate mechanism.
extends Node

signal locale_changed

## The source language, which needs no locale file: the base JSON and the .gd
## string literals ARE English.
const SOURCE := "en"
const SOURCE_NAME := "English"

## The key a locale table uses to say what it is called, in itself. Underscored
## like every other non-content key in this project's data, so nothing mistakes
## it for a translation.
const LANGUAGE_NAME_KEY := "_language"

var _strings: Dictionary = {}


func _ready() -> void:
	# Re-sync whenever content is rebuilt; see Content.reloaded.
	Content.reloaded.connect(reload)
	reload()
	Settings.changed.connect(func(key: String):
		if key == "locale" or key == "":
			reload()
	)


## EVERY LANGUAGE THE GAME CAN ACTUALLY SPEAK, derived from what loaded rather
## than from a list in this file.
##
## docs/LOCALIZATION.md promises that "a mod ships translations exactly the way
## it ships cards" — and it could not. A pack could add a `locale_de` table, the
## loader would merge it like any other registry, and German would never appear
## in Settings, because the list of offered languages was a const here that only
## this file could change. A mod could improve a language and not add one, which
## is the half of the promise nobody would notice was missing until they tried.
##
## A language names ITSELF, in itself, through the `_language` key in its own
## table — so the menu reads "Español" and not "es", with nothing here to edit.
## A table that forgets to say gets its code, which is ugly enough to fix and
## still lets the language be chosen.
func locales() -> Dictionary:
	var out := {SOURCE: SOURCE_NAME}
	for key in Content.registries:
		var code := str(key)
		if not code.begins_with("locale_"):
			continue
		code = code.trim_prefix("locale_")
		if code == SOURCE or code == "":
			continue
		var table = Content.registries[key]
		var named := ""
		if table is Dictionary:
			named = str(table.get(LANGUAGE_NAME_KEY, ""))
		out[code] = named if named.strip_edges() != "" else code
	return out


func current() -> String:
	var loc: String = str(Settings.get_value("locale"))
	# Nobody has said yet: the language of the machine, when the game speaks it. A
	# French phone opened on a page in English.
	if not Settings.chosen("locale"):
		loc = OS.get_locale_language()
	return loc if locales().has(loc) else SOURCE


func reload() -> void:
	var loc := current()
	_strings = {} if loc == SOURCE else Content.registries.get("locale_" + loc, {})
	# TranslationServer isn't used for lookups (this class owns them) but
	# keeping it in step means any built-in Godot control that localizes
	# itself — file dialogs, default button text — follows the same setting.
	TranslationServer.set_locale(loc)
	locale_changed.emit()


## UI chrome. Pass the English source string; get the translation, or the
## source back unchanged when there isn't one.
func t(source: String) -> String:
	if source == "":
		return source
	return _lookup("ui/" + source, source)


## Content field. `id` is the art-manifest-style slug id, `field` the JSON
## key ("n" for name, "fl" for flavor, ...). `fallback` is the base-language
## value already loaded from the data files, returned unchanged when no
## translation exists.
func content(id: String, field: String, fallback: String) -> String:
	if id == "":
		return fallback
	return _lookup("%s/%s" % [id, field], fallback)


## An EMPTY value in a locale table means "not translated yet", not
## "translate this to nothing". The generated template pre-creates every key
## with an empty string so a translator can see the full checklist, so
## without this a half-finished locale would blank out most of the game
## rather than showing English for the parts nobody has reached yet.
func _lookup(key: String, fallback: String) -> String:
	var hit: String = str(_strings.get(key, ""))
	if hit.strip_edges() != "":
		return _masked(hit) if marking else hit
	if marking and fallback.strip_edges() != "" and not fallback.contains(MARK):
		missed[key] = fallback
		return _masked(fallback)
	return fallback


## For tests/test_leaks.gd, and off everywhere else. With `marking` on, every
## letter that came through here is replaced by MARK — all but the "%s" and the
## "{S}" a sentence is filled in by — so any word still readable on a screen was
## written there in English by hand, even inside a translated sentence; and
## `missed` keeps every key that was asked for and is not in the table.
const MARK := "¤"

func _masked(text: String) -> String:
	var keep := RegEx.create_from_string("%[-+0-9.]*[a-z%]|\\{\\w+\\}")
	var letters := RegEx.create_from_string("\\p{L}")
	var out := ""
	var at := 0
	for m in keep.search_all(text):
		out += letters.sub(text.substr(at, m.get_start() - at), MARK, true) + m.get_string()
		at = m.get_end()
	return out + letters.sub(text.substr(at), MARK, true)

var marking := false
var missed := {}


# ── convenience wrappers for the shapes the UI actually passes around ────
# These take the record itself so callers don't have to know the id scheme.

func card_name(card: Dictionary) -> String:
	return content(Art.card_id(card), "n", str(card.get("n", "")))


func card_flavor(card: Dictionary) -> String:
	return content(Art.card_id(card), "fl", str(card.get("fl", "")))


## What a card SOUNDS LIKE when it is said out loud — "pour the tea" against the
## name "Pour The Tea". Every card carries one; see UIKit.spoken_pieces().
##
## Lowercase and without punctuation on purpose: these are clauses that get
## joined into one sentence, not titles.
func card_spoken(card: Dictionary) -> String:
	return content(Art.card_id(card), "sp", str(card.get("sp", card.get("n", ""))))


func sitter_field(sitter: Dictionary, field: String) -> String:
	return content(Art.sitter_id(sitter), field, str(sitter.get(field, "")))


func reader_field(reader: Dictionary, field: String) -> String:
	return content(Art.reader_id(reader), field, str(reader.get(field, "")))


func sign_field(sign: Dictionary, field: String) -> String:
	return content("sign/" + str(sign.get("k", "")), field, str(sign.get(field, "")))


## Port of fill()/PRON (Parlour v23.dc.html ~1156 and ~1187). Sign rules are
## written with {S}/{es}/{o}/... tokens, filled from the sitter's own pronoun at
## display time — unfilled, a rule reads "{S} need{es} it to be a performance."
##
## Substitution happens AFTER translation on purpose. The tokens are part of the
## sentence, so a translated rule carries its own — and a translated pronoun
## table (see pronoun_field) supplies the words, letting a locale decline them
## its own way instead of being handed finished English.
##
## An unrecognised token is left as-is rather than dropped, so a typo shows up
## as a visible {typo} instead of silently eating part of a sentence.
func fill(text: String, pronoun_key: String) -> String:
	if not text.contains("{"):
		return text
	var table: Dictionary = Content.pronouns.get(pronoun_key, Content.pronouns.get("they", {}))
	var re := RegEx.create_from_string("\\{(\\w+)\\}")
	var out := ""
	var at := 0
	for m in re.search_all(text):
		var token: String = m.get_string(1)
		if not table.has(token):
			continue
		out += text.substr(at, m.get_start() - at) + pronoun_field(pronoun_key, token, str(table[token]))
		at = m.get_end()
	return out + text.substr(at)


## One pronoun word, translatable like any other content string so a locale can
## supply e.g. il/elle/iel and its own verb agreement.
func pronoun_field(pronoun_key: String, token: String, fallback: String) -> String:
	return content("pronoun/" + pronoun_key, token, fallback)


## The common case: a sign's rule, with the tokens filled from the sitter it is
## being shown against. Callers that have both records should use this rather
## than sign_field(sign, "rule").
func sign_rule(sign: Dictionary, sitter: Dictionary) -> String:
	return fill(sign_field(sign, "rule"), str(sitter.get("p", "they")))


## The flavour half of a sign — the observation about the person, as opposed to
## `rule`, which is the mechanic. Two fields rather than one string cut at its
## first full stop: a mod author writes them, a translator translates them
## separately, and neither has to get the punctuation right for the game to know
## which half is the rule.
func sign_flavour(sign: Dictionary, sitter: Dictionary) -> String:
	return fill(sign_field(sign, "fl"), str(sitter.get("p", "they")))


## The same for a job. `t` is the mechanic, `fl` is what they are like.
func job_flavour(role: String, job: Dictionary) -> String:
	return content("job/" + Art.slug(role), "fl", str(job.get("fl", "")))


func twist_text(twist: Dictionary) -> String:
	return content("twist/" + Art.slug(str(twist.get("tag", ""))), "t", str(twist.get("t", "")))


func job_text(role: String, job: Dictionary) -> String:
	return content("job/" + Art.slug(role), "t", str(job.get("t", "")))


func element_field(el: String, field: String) -> String:
	var rec: Dictionary = Content.elements.get(el, {})
	return content("element/" + el, field, str(rec.get(field, "")))


## How complete a locale is, for the Settings readout and the generator's
## report. Returns {translated, total}.
func coverage(loc: String) -> Dictionary:
	if loc == "en":
		return {"translated": 0, "total": 0}
	var table: Dictionary = Content.registries.get("locale_" + loc, {})
	var translated := 0
	var total := 0
	for k in table:
		# Underscored keys are the table talking about ITSELF — `_language` is
		# the name the menu shows — not strings anybody translated. Counting
		# them inflates the number the credits screen prints, and this project
		# has already been bitten once by a coverage figure that was measuring
		# something other than what it said.
		if str(k).begins_with("_"):
			continue
		total += 1
		if str(table[k]).strip_edges() != "":
			translated += 1
	return {"translated": translated, "total": total}
