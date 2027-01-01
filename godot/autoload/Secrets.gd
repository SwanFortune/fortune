## Autoload. WHAT IS OPENED BY KNOWING, beside what is opened by playing (Profile.gd).
##
## Nothing here is earned. A secret has a key that anybody can turn at any time, on a
## profile made this minute, as a Minitel code can be dialled by whoever has been told it:
## what carries over from one run to the next is in the player's head. What is kept is only
## the notebook: the clues met, and what has been done.
##
## Three kinds of key (`key` in data/base/secrets.json): a code dialled, cards said in an
## order, things on the table touched one after another. What it opens names the secret: a
## reader's `unlock`, a code's `found`; and a secret may arm a secret event, as a code does.
## See docs/PROGRESSION.md.
extends Node

## A clue was met, or a secret done, for the first time. For whoever shows it.
signal noted(id: String)
signal solved_one(id: String)

const KEYS := ["dial", "say", "touch"]

## The last things touched, newest last. Not kept: a key is turned in one go.
var _touched: Array[String] = []


func _ready() -> void:
	Run.state_changed.connect(_look_around)
	Run.read_out.connect(said)


func all() -> Dictionary:
	return Content.secrets


## Done, ever, on this profile. Never because the settings tell everything: this is what
## happened, not what is known.
func solved(id: String) -> bool:
	if Profile.has_done("secret/" + id):
		return true
	# Dialled before there was a notebook to write it in.
	var code := str(Content.secrets.get(id, {}).get("key", {}).get("dial", ""))
	return code != "" and Minitel.entered().has(code)


func clue_met(id: String) -> bool:
	return Profile.has_done("clue/" + id)


## THE PAGES OF THE NOTEBOOK, oldest first: {id, clue, told}, `told` empty until it is done.
## One done without its clue has none: there is nothing to add to what somebody knew. How many are
## left is never said, as for the Minitel's codes.
func pages() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in Content.secrets:
		var did := solved(id)
		if did or clue_met(id):
			out.append({"id": id, "clue": words(id, "clue") if clue_met(id) else "", "told": words(id, "told") if did else ""})
	return out


## WHAT NOBODY HAS LOOKED AT YET: the secrets whose page has something on it that has not been
## opened since it was written. A clue read, then done, is unread again.
func unread() -> Array:
	var seen: Array = Profile.get_stat("pages_read")
	return pages().filter(func(p): return not seen.has(_as_it_stands(p["id"]))).map(func(p): return p["id"])


func read_page(id: String) -> void:
	var seen: Array = Profile.get_stat("pages_read")
	if (solved(id) or clue_met(id)) and not seen.has(_as_it_stands(id)):
		Profile.set_stat("pages_read", seen + [_as_it_stands(id)])


func _as_it_stands(id: String) -> String:
	return ("secret/" if solved(id) else "clue/") + id


func words(id: String, field: String) -> String:
	return I18n.content("secret/" + id, field, str(Content.secrets.get(id, {}).get(field, "")))


# ── the clues ───────────────────────────────────────────────────────────

## One an hour, like the codes, and beside them: somebody may leave both a number and a word.
func _look_around() -> void:
	var st: Dictionary = Run.state
	var now := Minitel.occasion(st)
	if now.is_empty():
		return
	var hour := "%s/%s" % [st.get("night", 0), st.get("step", 0)]
	if str(st.get("clue_at", "")) == hour:
		return
	st["clue_at"] = hour
	for id: String in Content.secrets:
		var where: Dictionary = Content.secrets[id].get("found", {})
		for key in now:
			if where.get(key, null) == now[key] and not clue_met(id) and not solved(id):
				Profile.learn(["clue/" + id])
				noted.emit(id)
				return


# ── the keys ────────────────────────────────────────────────────────────

func dialled(code: String) -> void:
	_turn("dial", func(key): return str(key) == code)


## The cards of a reading, in the order they were said. Others may come between, unless the
## secret says `only`.
func said(cards: Array) -> void:
	for id: String in Content.secrets:
		var key: Dictionary = Content.secrets[id].get("key", {})
		if not key.has("say"):
			continue
		var want: Array = key["say"]
		if in_order(want, cards) and (cards.size() == want.size() or not bool(key.get("only", false))):
			_solve(id)


static func in_order(want: Array, cards: Array) -> bool:
	var at := 0
	for c in cards:
		if at < want.size() and c == want[at]:
			at += 1
	return not want.is_empty() and at == want.size()


func touched(thing: String) -> void:
	_touched.append(thing)
	if _touched.size() > 12:
		_touched.pop_front()
	_turn("touch", func(key: Array): return _touched.size() >= key.size() and _touched.slice(-key.size()) == (key as Array))


func _turn(kind: String, fits: Callable) -> void:
	for id: String in Content.secrets:
		var key: Dictionary = Content.secrets[id].get("key", {})
		if key.has(kind) and fits.call(key[kind]):
			_solve(id)


func _solve(id: String) -> void:
	if Profile.has_done("secret/" + id):
		return
	Profile.learn(["secret/" + id])
	Minitel.find("secret", id)
	solved_one.emit(id)


## Secret events that a secret done has armed. See Minitel.armed_events().
func armed_events() -> Array:
	return Content.secrets.keys().filter(solved).map(func(id): return Minitel.secret_event(str(Content.secrets[id].get("arms", "")))).filter(func(e): return not e.is_empty())


# ── is it whole ─────────────────────────────────────────────────────────

## What is wrong with the secrets as written, a line each: a key nobody can turn, a clue
## nobody can meet, a door that opens on nothing. Read by the tests and by the Mods screen.
func problems() -> Array[String]:
	var out: Array[String] = []
	for id: String in Content.secrets:
		var rec: Dictionary = Content.secrets[id]
		var key: Dictionary = rec.get("key", {})
		if KEYS.filter(func(k): return key.has(k)).size() != 1:
			out.append("secret '%s' needs one key, of %s" % [id, ", ".join(KEYS)])
		if key.has("dial") and not Content.minitel_codes.has(str(key["dial"])):
			out.append("secret '%s' is opened by 3615 %s, which answers nobody" % [id, key["dial"]])
		for n in key.get("say", []):
			if not Content.has_card(str(n)):
				out.append("secret '%s' is said with '%s', which is not a card" % [id, n])
		for t in key.get("touch", []):
			if not Content.touch.has(str(t)):
				out.append("secret '%s' is opened by touching '%s', which is not on the table" % [id, t])
		if str(rec.get("told", "")) == "":
			out.append("secret '%s' says nothing once it is done" % id)
		if str(rec.get("arms", "")) != "" and Minitel.secret_event(str(rec["arms"])).is_empty():
			out.append("secret '%s' arms '%s', which is not a secret event" % [id, rec["arms"]])
		if opens(id).is_empty():
			out.append("secret '%s' opens nothing" % id)
	return out


## What `id` opens, by asking everything that can name a secret: {reader|code|event: which}.
func opens(id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in Content.readers:
		if r.get("unlock") is Dictionary and str(r["unlock"].get("secret", "")) == id:
			out.append({"reader": str(r.get("k", ""))})
	for code in Content.minitel_codes:
		if str(Content.minitel_codes[code].get("found", {}).get("secret", "")) == id:
			out.append({"code": code})
	if str(Content.secrets.get(id, {}).get("arms", "")) != "":
		out.append({"event": str(Content.secrets[id]["arms"])})
	return out
