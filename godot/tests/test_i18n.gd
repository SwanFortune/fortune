## Headless test for localization.
##   godot --headless --path godot -s tests/test_i18n.gd
##
## The guarantees under test:
##   - switching locale actually changes what lookups return;
##   - an untranslated string falls back to correct English rather than
##     showing a raw key (the reason the English source doubles as the key);
##   - locale data arrives through the ordinary mod pipeline, so a mod can
##     ship or override translations;
##   - the generated template covers every id the game derives at runtime,
##     so no string is unreachable by a translator.
extends "res://tests/harness.gd"

var content: Node
var i18n: Node
var settings: Node

## The player's own language, put back in teardown(): these tests switch locale
## for real, through the real Settings, which writes to disk.
var _locale_before := ""


func setup() -> void:
	content = root.get_node("Content")
	i18n = root.get_node("I18n")
	settings = root.get_node("Settings")
	content.reload()
	_locale_before = str(settings.get_value("locale"))


func teardown() -> void:
	settings.set_value("locale", _locale_before)
	i18n.reload()


func summary() -> String:
	var cov: Dictionary = i18n.coverage("fr")
	return "fr coverage %d/%d" % [cov["translated"], cov["total"]]


func _test_english_is_passthrough() -> void:
	_set_locale("en")
	check(i18n.t("SETTINGS") == "SETTINGS", "English should return the source string unchanged")
	var tea: Dictionary = content.get_card("Pour The Tea")
	check(i18n.card_name(tea) == "Pour The Tea", "English card name should be the base name")
	done()


## The double-quoted literal directly inside an I18n.t( call, on the same line
## or the next — the same narrow rule the template's scraper uses, and deliberately the same narrowness: a
## computed argument is a key from data, covered by the content half.
func _t_literals(text: String) -> Array[String]:
	var out: Array[String] = []
	# The opening quote may be on the next line — see the template's scraper,
	# which missed every such call. Found here by a pattern rather than by the
	# same loop, so the two still disagree if either is wrong.
	var opener := RegEx.create_from_string("I18n\\.t\\(\\s*\"")
	var at := 0
	while true:
		var m := opener.search(text, at)
		if m == null:
			break
		var i := m.get_end()
		var s := ""
		while i < text.length():
			var c := text[i]
			if c == "\\" and i + 1 < text.length():
				s += text[i + 1] if text[i + 1] != "n" else "\n"
				i += 2
				continue
			if c == "\"":
				break
			s += c
			i += 1
		at = i + 1
		if s != "":
			out.append(s)
	return out


## The source with its comments blanked out.
##
## The scrape below looks for the characters `I18n.t("`, and a comment that
## MENTIONS the idiom is indistinguishable from a call that uses it. That is not
## hypothetical: a doc comment written while fixing something else put the key
## `ui/…` into the template, and the same trick works in reverse — a plausible
## line in a comment can stand in for a call that is missing, which is exactly
## what this checklist exists to notice.
##
## Comments are blanked rather than cut out so every offset in the file stays
## where it was, and the scan is string-aware: `#` is an ordinary character
## inside a literal, and cutting at the first one would silently drop any call
## further along the same line.
##
## The other half of this pair (tests/test_i18n.gd and tests/gen_locale_template.gd)
## carries the same function on purpose — the test is a second opinion on the
## generator, and a second opinion that shares its code is not one.
static func _code_only(text: String) -> String:
	var lines := text.split("\n")
	for n in lines.size():
		var line: String = lines[n]
		var in_str := false
		var quote := ""
		var i := 0
		while i < line.length():
			var c := line[i]
			if in_str:
				if c == "\\":
					i += 2
					continue
				if c == quote:
					in_str = false
			elif c == "\"" or c == "'":
				in_str = true
				quote = c
			elif c == "#":
				lines[n] = line.substr(0, i) + " ".repeat(line.length() - i)
				break
			i += 1
	return "\n".join(lines)


func _gd_files(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	var d := DirAccess.open(dir_path)
	if d == null:
		return out
	d.list_dir_begin()
	var name := d.get_next()
	while name != "":
		var full := dir_path.path_join(name)
		if d.current_is_dir():
			if not name.begins_with("."):
				out.append_array(_gd_files(full))
		elif name.ends_with(".gd"):
			out.append(full)
		name = d.get_next()
	d.list_dir_end()
	return out


func _set_locale(loc: String) -> void:
	settings.set_value("locale", loc)
	i18n.reload()


func _test_french_translates() -> void:
	_set_locale("fr")
	check(i18n.t("SETTINGS") == "PARAMÈTRES", "UI string should translate, got '%s'" % i18n.t("SETTINGS"))
	check(i18n.t("BACK") == "RETOUR", "UI string should translate, got '%s'" % i18n.t("BACK"))
	var tea: Dictionary = content.get_card("Pour The Tea")
	check(i18n.card_name(tea) == "Servir le thé", "card name should translate, got '%s'" % i18n.card_name(tea))
	var aries: Dictionary = content.get_sign("aries")
	check(i18n.sign_field(aries, "n") == "BÉLIER", "sign name should translate, got '%s'" % i18n.sign_field(aries, "n"))
	check(i18n.element_field("fire", "label") == "FEU", "element label should translate, got '%s'" % i18n.element_field("fire", "label"))
	done()


## A RULE SAYS THE SAME NUMBER IN BOTH LANGUAGES. Three marks were raised to +5 and went on
## promising +1 and +2 in French, and nothing in the suite read both sides.
func _test_numbers_survive_translation() -> void:
	var pack: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/base/locale/fr.json"))
	var digits := RegEx.create_from_string("\\d+")
	var told := func(s: String) -> Array:
		var all: Array = digits.search_all(s).map(func(m): return m.get_string())
		all.sort()
		return all
	var read := 0
	for key: String in pack["_source"]:
		var ours := str(pack["locale_fr"].get(key, ""))
		# A figure of speech: "the N°1 reason" is "la première raison".
		if ours == "" or key == "reader/aries/line":
			continue
		read += 1
		check(told.call(str(pack["_source"][key])) == told.call(ours), "%s says '%s' and in French '%s'" % [key, pack["_source"][key], ours])
	check(read > 500, "only %d lines were compared" % read)
	done()


## The whole point of source-string-as-key: a string nobody has translated
## yet must render as readable English, never as a bare identifier.
func _test_untranslated_falls_back_to_english() -> void:
	_set_locale("fr")
	var never := "This string is deliberately not in any locale file."
	check(i18n.t(never) == never, "an unknown UI string should come back unchanged")
	# Card flavor is intentionally left untranslated in the shipped fr file
	# (it's the game's authorial voice — see docs/LOCALIZATION.md), so it is
	# a real example of the fallback path rather than a synthetic one.
	var tea: Dictionary = content.get_card("Pour The Tea")
	var flavor: String = i18n.card_flavor(tea)
	check(flavor != "", "flavor should never come back empty")
	check(not flavor.begins_with("card/"), "flavor must fall back to prose, not leak a key: '%s'" % flavor)
	done()


func _test_locale_rides_the_mod_pipeline() -> void:
	check(content.registries.has("locale_fr"), "the fr table should be a merged registry like any other content")
	var table: Dictionary = content.registries["locale_fr"]
	check(table.size() > 300, "fr table should carry the full key set, got %d" % table.size())
	done()


## Every id the game asks I18n for at runtime must exist in the template, or
## a translator has no way to reach that string.
func _test_template_covers_runtime_ids() -> void:
	var f := FileAccess.open("res://data/base/locale/fr.json", FileAccess.READ)
	check(f != null, "fr.json should exist")
	if f == null:
		done()
		return
	var doc = JSON.parse_string(f.get_as_text())
	f.close()
	var src: Dictionary = doc.get("_source", {})
	check(not src.is_empty(), "template should carry the English source block")

	var art: Node = root.get_node("Art")
	var missing: Array[String] = []
	for c in content.cards_minor:
		if not src.has(art.card_id(c) + "/n"):
			missing.append(art.card_id(c))
	for s in content.sitters:
		if not src.has(art.sitter_id(s) + "/brings"):
			missing.append(art.sitter_id(s))
	for r in content.readers:
		if not src.has(art.reader_id(r) + "/line"):
			missing.append(art.reader_id(r))
	for sg in content.signs:
		if not src.has("sign/%s/rule" % sg["k"]):
			missing.append("sign/" + str(sg["k"]))
	# The rarity words — "basic", "common", "uncommon", "rare" — which are
	# printed beside every card in the Library and on every reward row, and were
	# on no list of any kind: not the scrape (they reach I18n.t as a value, not a
	# literal) and not the hand list. A French player read "Bases · basic". The
	# vocabulary lives in the cards, so the check has to come from the cards too;
	# a list typed here would be the same kind of thing that failed.
	for pool in content.CARD_POOLS:
		for c in content.registries.get(pool, []):
			# Deduplicated: there are four rarity words and sixty cards, and a
			# failure that names "ui/basic" eight times has spent its whole
			# message saying one thing.
			var r := str(c.get("r", ""))
			if r != "" and not src.has("ui/" + r) and not missing.has("ui/" + r):
				missing.append("ui/" + r)
	check(missing.is_empty(), "template is missing ids: %s" % ", ".join(missing.slice(0, 8)))
	done()


## fill()/PRON, which the first porting pass missed entirely: sign rules are
## written with {S}/{es}/{o} tokens and were being shown to the player raw.
func _test_pronoun_tokens_are_filled() -> void:
	# Pin the locale: the tests above leave it on "fr", and with French pronoun
	# words now translated but the sentences around them not, the lookup would
	# correctly return "Elle needs it to be a performance" — right behaviour for
	# a half-finished locale, wrong thing to assert English agreement against.
	settings.set_value("locale", "en")
	i18n.reload()
	var leo: Dictionary = content.get_sign("leo")
	var she := {"p": "she"}
	var they := {"p": "they"}
	# The FLAVOUR half. A sign says two things — what they are like (`fl`) and
	# what that does (`rule`) — and the pronoun tokens are mostly in the first,
	# because it is the half that talks about the person.
	var f_she: String = i18n.sign_flavour(leo, she)
	var f_they: String = i18n.sign_flavour(leo, they)
	check(f_she.begins_with("She needs it"), "she/singular agreement, got '%s'" % f_she)
	check(f_they.begins_with("They need it"), "they/plural agreement, got '%s'" % f_they)
	# And the RULE half, which carries them too — Capricorn's is "Fire restores
	# nothing at {p} table." Both go through fill(), and a fix to one that
	# missed the other would have gone unnoticed with only the check above.
	var cap: Dictionary = content.get_sign("capricorn")
	var r_she: String = i18n.sign_rule(cap, she)
	var r_they: String = i18n.sign_rule(cap, they)
	check(r_she.contains("her table"), "she/possessive in a rule, got '%s'" % r_she)
	check(r_they.contains("their table"), "they/possessive in a rule, got '%s'" % r_they)
	# A job's flavour is filled by the same path and had no check at all.
	var laundress: Dictionary = content.get_job("THE LAUNDRESS")
	var j: String = i18n.fill(i18n.job_flavour("THE LAUNDRESS", laundress), "they")
	check(not j.contains("{"), "a job flavour still shows raw tokens: '%s'" % j)

	# A sitter with no pronoun field at all must not fall through to raw tokens.
	check(not i18n.sign_rule(leo, {}).contains("{"), "a sitter with no pronoun should still fill")

	# An unknown token stays visible rather than silently eating the sentence.
	check(i18n.fill("a {nosuchtoken} b", "she") == "a {nosuchtoken} b", "unknown tokens should be left alone")
	check(i18n.fill("no tokens here", "she") == "no tokens here", "token-free text should pass through")
	done()


## Nothing the player can be shown should still contain a {token}. This is the
## check that would have caught the missing fill() in the first place, so it
## covers every token-bearing field rather than just the one that was noticed.
func _test_no_unfilled_tokens_anywhere() -> void:
	# EVERY TOKEN A TRANSLATOR WROTE IS ONE THE TABLES CAN FILL. The loops below
	# walk the CONTENT, which only covers tokens the English source put there —
	# and a translation may need tokens the English does not. French writes
	# "repart comme {s} est venu{e}" for a sentence whose English, "leaves as
	# they came", needs no agreement at all. A typo in one of those, or a token
	# no pronoun table defines, is left in place by fill() on purpose (so a
	# mistake shows rather than blanking a sentence) and would reach the player
	# as a literal {ee}.
	var known := {}
	for pk in content.pronouns:
		for token in content.pronouns[pk]:
			known[token] = true
	var re := RegEx.create_from_string("\\{(\\w+)\\}")
	for locale_key in content.registries:
		if not str(locale_key).begins_with("locale_"):
			continue
		var table: Dictionary = content.registries[locale_key]
		for key in table:
			for m in re.search_all(str(table[key])):
				var token: String = m.get_string(1)
				check(known.has(token),
					"%s/%s uses {%s}, which no pronoun table defines — it will be shown to the player exactly like that" % [locale_key, key, token])

	for pronoun in ["she", "he", "they"]:
		for sg in content.signs:
			var out: String = i18n.fill(str(sg.get("rule", "")), pronoun)
			check(not out.contains("{"), "sign %s leaves a raw token for '%s': %s" % [sg.get("k", ""), pronoun, out])
		for tw in content.elite_twists:
			var out2: String = i18n.fill(str(tw.get("t", "")), pronoun)
			check(not out2.contains("{"), "twist %s leaves a raw token for '%s': %s" % [tw.get("tag", ""), pronoun, out2])
		for role in content.jobs:
			var out3: String = i18n.fill(str(content.jobs[role].get("t", "")), pronoun)
			check(not out3.contains("{"), "job %s leaves a raw token for '%s': %s" % [role, pronoun, out3])
	done()


## A PACK CAN ADD A LANGUAGE, not merely improve one.
##
## docs/LOCALIZATION.md promises that "a mod ships translations exactly the way
## it ships cards" — and it could not. A pack could add a `locale_de` table, the
## loader would merge it like any other registry, and German would never appear
## in Settings, because the list of offered languages was a const in I18n.gd
## that only that file could change. Half a promise: a mod could make a better
## French and could not make a German, and nobody would find out until they
## tried.
##
## Driven end to end — a real pack written to the real mods directory, loaded
## through the real loader — because every part of the claim is a seam between
## two pieces, and the failure was that one of those seams did not exist.
const FAKE_LANG := "zz"
const FAKE_DIR := "user://mods/zz_test_language"


## EVERY `I18n.t("…")` IN THE SOURCE IS ON THE CHECKLIST.
##
## The coverage number counts the locale table, and the table is what was
## incomplete: the UI strings were enumerated by hand in gen_locale_template.gd
## and the list had fallen about a hundred strings behind, most of the reading
## screen among them. So the French build showed "Left to draw 5" and "You have
## not said anything yet. Elle est looking at your hands." while the counter
## read 100%, because everything in the table was translated and the table did
## not know about them.
##
## The template scrapes now. This is the guard that the scrape and the source
## agree — a literal in a `.gd` file that is not a key is a string no translator
## will ever be shown.
func _test_every_t_call_is_on_the_checklist() -> void:
	var table: Dictionary = content.registries.get("locale_fr", {})
	if table.is_empty():
		failures.append("the fr table should be loaded")
		done()
		return
	var missing: Array[String] = []
	for path in _gd_files("res://scenes") + _gd_files("res://autoload"):
		for literal in _t_literals(_code_only(FileAccess.get_file_as_string(path))):
			if not table.has("ui/" + literal):
				missing.append("%s: \"%s\"" % [path.get_file(), literal.substr(0, 60)])
	if not missing.is_empty():
		failures.append("%d string(s) reach I18n.t() and are on no checklist — re-run tests/gen_locale_template.gd: %s"
			% [missing.size(), ", ".join(missing.slice(0, 5))])
	done()


func _test_a_pack_can_add_a_whole_language() -> void:
	DirAccess.make_dir_recursive_absolute(FAKE_DIR)
	_write_file(FAKE_DIR + "/mod.json", JSON.stringify({
		"id": "zz.test.language", "name": "A Whole Language",
		"version": "1.0.0", "files": ["locale.json"],
	}, "  "))
	_write_file(FAKE_DIR + "/locale.json", JSON.stringify({
		"locale_" + FAKE_LANG: {
			"_language": "Zzyzx",
			"ui/SETTINGS": "ZZSETTINGS",
		},
	}, "  "))
	content.reload()

	var offered: Dictionary = i18n.locales()
	check(offered.has(FAKE_LANG),
		"a pack that ships a locale_%s table should put that language in the menu — offered: %s"
			% [FAKE_LANG, str(offered.keys())])
	# NAMED BY ITSELF. A menu that lists "zz" is a menu nobody can use.
	check(str(offered.get(FAKE_LANG, "")) == "Zzyzx",
		"the language should be listed under the name it gives itself, got '%s'" % offered.get(FAKE_LANG, ""))

	# And it has to actually be selectable and actually translate.
	_set_locale(FAKE_LANG)
	check(i18n.current() == FAKE_LANG,
		"the language should survive being chosen, got '%s'" % i18n.current())
	check(i18n.t("SETTINGS") == "ZZSETTINGS",
		"a string the pack translated should come back translated, got '%s'" % i18n.t("SETTINGS"))
	# Everything it did NOT translate still falls back to English rather than
	# blanking, which is the property that lets a language ship half-finished.
	check(i18n.t("BACK") == "BACK",
		"an untranslated string should fall back to English, got '%s'" % i18n.t("BACK"))

	_set_locale("en")
	_remove_dir(FAKE_DIR)
	content.reload()
	check(not i18n.locales().has(FAKE_LANG), "removing the pack should remove the language again")
	done()


func _write_file(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _remove_dir(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	d.list_dir_begin()
	var name := d.get_next()
	while name != "":
		if not d.current_is_dir():
			d.remove(name)
		name = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(path)


## NO SENTENCE REACHES THE SCREEN WITHOUT GOING THROUGH I18n. The check above
## sees every literal handed to I18n.t(); it cannot see a literal that never is.
## The main menu's subtitle went straight into UIKit.block() as English, and was
## the first line a French player read. This looks for exactly that: a literal
## with a word in it, passed straight to UIKit.block/label/button. A literal
## with no word — "x%d", a count — is not a sentence and passes.
##
## NOT COVERED, and said rather than implied: English carried in data or built
## into an array before it is shown (the map's ELITE tag was that shape).
func _test_no_raw_sentence_reaches_a_label() -> void:
	var direct := RegEx.create_from_string("UIKit\\.(block|label|button)\\(\\s*\"([^\"]*)\"")
	var word := RegEx.create_from_string("[A-Za-z]{3,}")
	var raw: Array[String] = []
	for path in _gd_files("res://scenes"):
		var text := _code_only(FileAccess.get_file_as_string(path))
		for m in direct.search_all(text):
			if word.search(m.get_string(2)) != null:
				raw.append("%s: \"%s\"" % [path.get_file(), m.get_string(2)])
	check(raw.is_empty(), "%d sentence(s) go to the screen without I18n.t(): %s" % [raw.size(), ", ".join(raw)])
	done()


## EVERY WORD THE LEDGER READS OUT. They are made in Rules.gd, one or several to a
## card, and the screen looked the whole string up: "opens · past denial" is in no
## locale, so the screen that explains the score was half in English.
func _test_the_ledger_has_words() -> void:
	var content: Node = root.get_node("Content")
	var run: Node = root.get_node("Run")
	var fr: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/base/locale/fr.json"))["locale_fr"]
	var said := {}
	run.state = run.fresh()
	run.pick_reader(0)
	var pool: Array = content.cards_basics + content.cards_chroma + content.cards_minor
	for quirk in content.signs:
		run.start_fight({"sitter": content.sitters[0], "quirk": quirk, "kind": "normal"})
		var f: Dictionary = run.state["f"]
		for i in range(0, pool.size() - 3, 2):
			f["cross"] = pool.slice(i, i + 4)
			for row in root.get_node("Rules").simulate(run.run_ctx(), f)["rows"]:
				for word in [str(row["link"])] + Array(str(row["note"]).split(" · ")):
					if word not in ["", "flat"]:
						said[word] = true
	check(said.size() >= 9, "the hands tried should say most of them, said %s" % [said.keys()])
	for word in said:
		check(str(fr.get("ui/" + word, "")) != "", "'%s' is read out and has no French" % word)
	done()
