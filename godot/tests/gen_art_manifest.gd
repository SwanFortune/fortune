## Dev tool: (re)generates data/base/art_manifest.json from live Content, so
## the artist's checklist can never drift out of sync with what the game
## actually contains. Run after adding/renaming/removing any card, reader, or
## sitter:
##   godot --headless --path godot -s tests/gen_art_manifest.gd
##
## Existing entries are PRESERVED (status, notes, and any hand-edited fields
## survive a regen) — this only adds newly-discovered assets and reports what
## disappeared, rather than clobbering work in progress.
extends SceneTree

const OUT_PATH := "res://data/base/art_manifest.json"

var art: Node


func _initialize() -> void:
	var content: Node = root.get_node("Content")
	art = root.get_node("Art")
	# ModLoader.PACK_FIELD, written out: ModLoader is not an autoload, it is
	# loaded by Content, so there is no node to ask. tests/test_art.gd spells the
	# same field the same way for the same reason.
	var pack_field := "_pack"
	await process_frame
	content.reload()

	var existing := _load_existing()
	var assets := {}
	var added: Array[String] = []

	# THE BASE GAME'S ART LIST, not whatever packs happen to be enabled on the
	# machine that ran this. Content.reload() merges the player's mods, and a
	# run of this with the example pack on quietly added a mod reader to the
	# manifest an artist works from — a piece of art commissioned for content
	# that is not in the game.
	var add = func(rec_of: Dictionary, id: String, kind: String, display: String, extra: Dictionary):
		if str(rec_of.get(pack_field, "parlour.base")) != "parlour.base":
			return
		if existing.has(id):
			assets[id] = existing[id]
			# Keep the artist's own fields, but refresh the derived ones so a
			# renamed sitter/retyped element shows up correctly in the guide.
			assets[id]["kind"] = kind
			assets[id]["display"] = display
			for k in extra:
				assets[id][k] = extra[k]
			return
		var rec := {"kind": kind, "display": display, "status": "missing", "file": "", "notes": ""}
		for k in extra:
			rec[k] = extra[k]
		assets[id] = rec
		added.append(id)

	for pool_name in content.CARD_POOLS:
		for c in content.registries.get(pool_name, []):
			var el = c.get("el")
			add.call(
				c, "card/" + _slug(c["n"]), "card", c["n"],
				{
					"pool": pool_name,
					"element": el if el != null else "none",
					"rarity": c.get("r", ""),
					"archetype": c.get("a", ""),
					"spoken": c.get("sp", ""),
					"flavor": c.get("fl", ""),
				}
			)

	for r in content.readers:
		add.call(
			r, "reader/" + _slug(r["k"]), "reader", "%s — %s" % [r["name"], r["sign"]],
			{"element": r["el"], "planet": r.get("planet", ""), "flavor": r.get("line", "")}
		)

	for s in content.sitters:
		add.call(
			s, "sitter/" + _slug(s["name"]), "sitter", "%s · %s" % [s["name"], s["role"]],
			{"element": s["el"], "pronoun": s.get("p", "they"), "flavor": s.get("brings", "")}
		)
	# What the cards become in the room (data/base/room.json).
	# One that was rendered in place has the size the camera gave it.
	var sprites: Dictionary = (load("res://scenes/Table.gd") as GDScript).layout().get("sprites", {})
	for id in content.props:
		var about := {"draw": str(content.props[id].get("draw", "")), "anchor": str(content.props[id].get("anchor", "center"))}
		var shot: Texture2D = art.load_texture(art.path_of("prop/" + _slug(str(id)))) if sprites.has(id) else null
		if shot != null:
			about["pixels"] = "%dx%d" % [shot.get_width(), shot.get_height()]
		add.call(content.props[id], "prop/" + _slug(str(id)), "prop", str(id), about)

	# What the player wears on their hands (marks.json, relics.json): one
	# drawing per mark, shown where its `on` says (scenes/Table.gd).
	for pool in [content.marks, content.relics]:
		for m in pool:
			add.call(
				m, "mark/" + _slug(str(m["n"])), "mark", str(m["n"]),
				{"mark_kind": str(m.get("kind", "")), "on": str(m.get("on", "")), "flavor": str(m.get("text", ""))}
			)

	# The back of every card: on the deck on the table, and on each card as it
	# is dealt from it (scenes/Deck.gd).
	add.call({}, "ui/card-back", "ui", "The back of every card", {})
	add.call({}, "ui/seal", "ui", "The wax a card's price is pressed into", {"pixels": "128x128"})
	add.call({}, "ui/paper", "ui", "The paper every card is printed on", {"pixels": "366x552"})
	add.call({}, "ui/energy", "ui", "An energy still to be spent", {"pixels": "128x128"})
	add.call({}, "ui/energy-spent", "ui", "The place where an energy was", {"pixels": "128x128"})
	add.call({}, "ui/niche", "ui", "The place on the wall of a sign nobody has met", {"pixels": "768x1024"})
	for kind in ["fire", "water", "earth", "air", "shifting", "every"]:
		add.call({}, "ui/sign-" + kind, "ui", "The sign of a card's kind, on its face: " + kind, {"pixels": "64x64"})

	var boss: Dictionary = content.boss
	if not boss.is_empty():
		add.call(
			boss, "sitter/" + _slug(boss["name"]), "sitter", "%s · %s" % [boss["name"], boss["role"]],
			{"element": boss["el"], "pronoun": boss.get("p", "they"), "flavor": boss.get("brings", ""), "boss": true}
		)

	# A PICTURE THAT IS THERE IS NOT MISSING. Ours (art/ink/) are saved
	# as .webp beside where a drawing would go, and are `wip` by definition:
	# drawn, and waiting for the person who will draw the real one.
	for id in assets:
		var there: bool = FileAccess.file_exists(art.path_of(id)) or not art.frame_files(art.ART_ROOT + id).is_empty()
		if str(assets[id].get("status", "missing")) == "missing" and there:
			assets[id]["status"] = "wip"
		# AND ONE THE GAME DRAWS ITSELF, ON PURPOSE, IS NOT WAITING FOR ANYBODY. It has no
		# file, so it stays `missing`, and looks like one nobody has got round to: this
		# says what draws it instead.
		assets[id].erase("drawn_by")
		if not there and by_code(content, id) != "":
			assets[id]["drawn_by"] = by_code(content, id)

	var removed: Array = existing.keys().filter(func(k): return not assets.has(k))

	var doc := {
		"_comment": "GENERATED by tests/gen_art_manifest.gd from live Content — re-run it after adding or renaming any card/reader/sitter rather than hand-adding rows. Hand-edited fields (status, file, notes) on existing entries are preserved across regens. See docs/ART_GUIDE.md for what each field means and the spec every image must meet.",
		"spec": _spec(),
		"assets": assets,
	}

	var f := FileAccess.open(OUT_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(doc, "  ") + "\n")
	f.close()

	var by_status := {}
	for id in assets:
		var st: String = assets[id].get("status", "missing")
		by_status[st] = int(by_status.get(st, 0)) + 1
	print("wrote %s — %d assets (%d cards, %d readers, %d sitters, %d marks)" % [
		OUT_PATH, assets.size(),
		assets.keys().filter(func(k): return k.begins_with("card/")).size(),
		assets.keys().filter(func(k): return k.begins_with("reader/")).size(),
		assets.keys().filter(func(k): return k.begins_with("sitter/")).size(),
		assets.keys().filter(func(k): return k.begins_with("mark/")).size(),
	])
	print("  by status: ", by_status)
	if not added.is_empty():
		print("  added %d new: %s" % [added.size(), ", ".join(added.slice(0, 8)) + ("…" if added.size() > 8 else "")])
	if not removed.is_empty():
		printerr("  WARNING: %d entries no longer exist in Content and were dropped: %s" % [removed.size(), ", ".join(removed)])
	quit(0)


## What draws `id` when it is better drawn by the code than by a picture, or "". Three
## things are. The first two were drawn as pictures too, and looked at on both hands:
##
##   - a ring goes round what it is on. The square a mark is given is the width of the
##     finger, and half the width of the wrist (Table.MARK_ART_SIZE), so a picture stops
##     at the edge of the skin, and a bracelet is a sticker on the back of an arm;
##   - what is under the nails is the shape of the nail it is under, which leans with the
##     finger. The square is upright, and centred on the very end of it;
##   - lamplight is light: it is laid over the room, and grows out of the wick.
func by_code(content: Node, id: String) -> String:
	for pool in [content.marks, content.relics]:
		for m in pool:
			if id == "mark/" + _slug(str(m["n"])):
				if (load("res://scenes/Table.gd") as GDScript).RINGS.has(str(m["n"])):
					return "scenes/Table.gd, RINGS"
				return "scenes/Table.gd, _draw_nail()" if str(m.get("on", "")) == "nails" else ""
	for p in content.props:
		if id == "prop/" + _slug(str(p)) and str(content.props[p].get("draw", "")) == "glow":
			return "scenes/RoomTraces.gd, _glow()"
	return ""


func _spec() -> Dictionary:
	return {
		# `applies_to` is what tests/test_art.gd holds each delivered file's
		# size against. It was in the manifest and NOT here, so running this
		# generator — which the docs tell you to do after adding a card —
		# silently took it out, and the size check then failed on every kind.
		"card_art": {
			"applies_to": ["card"],
			"pixels": "768x576", "aspect": "4:3 landscape",
			"format": "PNG, RGBA, transparent background allowed",
			"safe_zone": "None. The card holds a window of exactly this shape open and nothing is drawn over it — the numbers sit above it, the name and badges below.",
			"notes": "Displayed at roughly 108x81 in the hand at 1x, so it must still read at thumbnail size. 768 gives headroom for a zoomed card-inspect view later.",
		},
		"portrait_art": {
			"applies_to": ["sitter", "reader"],
			"pixels": "768x1024", "aspect": "3:4 portrait",
			"format": "PNG, RGBA",
			"safe_zone": "None. The slot is the same 3:4 shape, so the whole image is shown; the composure glow is a rim at the edges and never covers the face.",
			"notes": "Used for sitters (the villager across the table) and readers (your own fortune-teller on the sign-select screen).",
		},
		"prop_art": {
			"applies_to": ["prop"],
			"pixels": "512x512", "aspect": "1:1, square canvas",
			"format": "PNG, RGBA, transparent background",
			"safe_zone": "The thing itself, on a transparent square. It is centred on its spot on the table — or hung from it by its top edge when the prop says `anchor: top` (their coat, from the hook).",
			"notes": "What a card becomes in the room when it is laid (data/base/room.json): the cup of tea, their coat, the ash of the letter. Drawn about as tall as the prop's `size` times the screen height — a cup is roughly 55 px high at 720p.",
		},
		"mark_art": {
			"applies_to": ["mark"],
			"pixels": "256x256", "aspect": "1:1, square canvas",
			"format": "PNG, RGBA, transparent background",
			"safe_zone": "The mark alone, centred, on a transparent square, drawn with its TOP toward the fingertip: a ring is turned to lie across the finger it is on, and a tattoo along it.",
			"notes": "Worn on the player's hands at the bottom of the reading, where its `on` field says (a finger, the thumb, the nails, the back of the hand, the wrist, the knuckles, or held above). Small: the square is about a tenth to a fifth of the hands' height — a ring is roughly 10 px across at 720p — so it has to read as a shape and a colour, not as detail. A mark on the nails is drawn once and shown on all four fingertips.",
		},
		"cardback_art": {
			"applies_to": ["ui"],
			"pixels": "496x688", "aspect": "18:25 portrait, the card's own shape",
			"format": "PNG, RGBA",
			"safe_zone": "The whole card; it is shown entire. Round the corners yourself if you want them round — the stand-in does, and nothing is masked.",
			"notes": "The back of every card: the pile on the table (about 61x85 px at 720p, a little crooked) and each card as it flies from the pile to the hand and turns over (124x172 px). One drawing for the whole deck.",
		},
		"naming": "<kind>/<slug>.png under assets/art/ — e.g. assets/art/card/pour-the-tea.png, assets/art/sitter/mme-perrot.png. The slug is the asset id after the kind prefix; use it exactly as written in this file.",
		"status_values": ["missing", "wip", "final"],
	}


## Delegates to Art.slug() rather than keeping a second copy. These two used
## to be independent implementations of the same rule, pinned together only
## by a test — if they ever drifted, ids generated here would silently stop
## resolving at runtime and every asset would fall back to placeholder.
func _slug(s: String) -> String:
	return art.slug(s)


func _load_existing() -> Dictionary:
	if not FileAccess.file_exists(OUT_PATH):
		return {}
	var f := FileAccess.open(OUT_PATH, FileAccess.READ)
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed.get("assets", {})
