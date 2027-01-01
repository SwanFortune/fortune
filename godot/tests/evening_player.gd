## SOMETHING THAT PLAYS A WHOLE EVENING, shared by tests/run_sim.gd, which reports,
## and tests/test_evenings.gd, which fails. It drives the real Run from the first
## pick to the last knock: rewards, the apothecary, the events, all of it.
##
## Each turn it searches the orders its hand can be said in (the WIDTH best
## sentences, a card at a time), because order is what the game is about and a
## player who lays the best single card first is not playing it. `brave` answers
## the door whenever it can; `wise` takes a break when one is offered and the
## callers look harder than its deck; `greedy` lays one best card at a time,
## which is how a beginner plays.
extends RefCounted

const SimEngine := preload("res://tests/sim_engine.gd")
const WIDTH := 7
var run: Node
var rules: Node
var content: Node
var policy := "brave"
## Who it lets in when two knock: "easy", who asks least of a reading, or "hard", a
## difficult one whenever there is one, for the ring they leave.
var door := "easy"
## How many times it goes to the apothecary, when it can pay for a mark.
var shops := 0
var _shopped := 0


func _init(root: Node) -> void:
	content = root.get_node("Content")
	run = root.get_node("Run")
	rules = root.get_node("Rules")
	SimEngine.base_game(content)
	# Nobody played these evenings, so nobody's records may count them: two
	# hundred of them were found in a real profile, a streak of 196 included.
	var profile := root.get_node("Profile")
	if run.state_changed.is_connected(profile._on_state_changed):
		run.state_changed.disconnect(profile._on_state_changed)
		run.met.disconnect(profile.learn)


func play(seed_text: String, level: int, reader: String, i: int) -> Dictionary:
	run.state = run.fresh(seed_text)
	_shopped = 0
	run.state["level"] = level
	run.state["coin"] = maxi(0, int(run.state["coin"]) - int(run.level_fx().get("coin_sub", 0)))
	run.state["plan"] = run.make_plan(0)
	run.state["options"] = run.make_options(0, 0, [], run.state["plan"])
	var readers: Array = content.readers.filter(func(r): return str(r.get("_pack", "parlour.base")) == "parlour.base")
	var pick := i % readers.size()
	for k in readers.size():
		if str(readers[k]["k"]) == reader:
			pick = k
	run.pick_reader(content.readers.find(readers[pick]))
	var out := {"reader": readers[pick]["k"], "fights": 0, "night": 3, "step": 0, "faith": 0, "done": false, "elites": 0, "margin": [], "deck": 0, "marks": 0, "by": ""}
	var guard := 0
	while str(run.state["screen"]) != "over" and guard < 400:
		guard += 1
		out["faith"] = maxi(int(out["faith"]), int(run.state.get("faith", 0)))
		match str(run.state["screen"]):
			"pick": _pick()
			"map": _choose()
			"read":
				if not run.state["res"].is_empty():
					if run.state["res"]["kind"] == "lose":
						out["night"] = int(run.state["night"])
						out["step"] = int(run.state["step"])
						out["by"] = "%s/%s" % [run.state["f"]["quirk"]["k"], "boss" if run.state["f"].get("boss", false) else ("elite" if run.state["f"].get("elite", false) else "sitter")]
						out["deck"] = run.state["deck"].size()
						out["marks"] = run.state["marks"].size()
						return out
					run.after_res()
				else:
					var f: Dictionary = run.state["f"]
					out["fights"] += 1
					if f.get("elite", false): out["elites"] += 1
					_fight()
					var g: Dictionary = run.state["f"]
					# How close it was: readings left over, as a share of them all.
					out["margin"].append(snappedf(float(int(g["turns"]) - int(g["turn"])) / maxf(1.0, float(g["turns"])), 0.01))
			_: break
	out["faith"] = int(run.state.get("faith", 0))
	out["done"] = true
	out["deck"] = run.state["deck"].size()
	out["marks"] = run.state["marks"].size()
	return out


func _worth(c: Dictionary) -> float:
	var el := str(c.get("el", ""))
	var me := str(run.state["reader"].get("el", ""))
	var v := float(c.get("f", 0)) - 1.6 * float(c.get("cost", 0)) + 1.6 * float(c.get("draw", 0)) + 1.7 * float(c.get("energy", 0)) + 3.0 * float(c.get("turn", 0))
	for k in ["follows", "opener", "closer", "perEl", "perCard", "nextUp", "double"]:
		if c.has(k): v += 1.3
	if c.get("pierce", false): v += 0.8
	if el == me and el != "": v += 1.2
	if c.get("exhaust", false): v -= 0.6
	return v


func _pick() -> void:
	var p: Dictionary = run.state["pick"]
	if p.get("kind", "") == "burn":
		run.take_pick(_least(p["opts"]))
		return
	var best := -1
	var top := -INF
	for i in p["opts"].size():
		var o: Dictionary = run.resolve_named(p["opts"][i])
		if int(o.get("cost", 0)) > int(run.state["coin"]): continue
		var v := -0.25 * float(o.get("cost", 0)) / 3.0
		if o.has("card"): v += _worth(o["card"])
		elif o.has("mark"): v += 5.0
		elif o.get("burn", false): v += 1.5
		v += float(o.get("reward", {}).get("coin", 0)) * 0.12 + float(o.get("reward", {}).get("faith", 0)) * 0.05
		if v > top:
			top = v
			best = i
	if best < 0 or (top < 0.4 and p.get("skippable", false)):
		run.skip_pick()
	else:
		run.take_pick(best)


## What to burn: what this deck would miss least.
func _least(opts: Array) -> int:
	var at := 0
	for i in opts.size():
		if _worth(opts[i]["card"]) < _worth(opts[at]["card"]): at = i
	return at


## How hard a caller looks from the door: what each reading has to restore.
func _asks(o: Dictionary) -> float:
	var s: Dictionary = o["sitter"]
	var fx := str(o["quirk"].get("fx", ""))
	var k := float(s["max"]) / float(maxi(1, int(s["turns"])))
	if fx == "shield": k += float(s["denial"])
	if fx == "tide": k += float(s["denial"]) * 0.7
	return k * float({"halfown": 1.15, "energydown": 1.25, "steal": 1.12}.get(fx, 1.0))


func _choose() -> void:
	var opts: Array = run.state["options"]
	var best := 0
	var least := INF
	var rest := -1
	for i in opts.size():
		if opts[i]["kind"] == "break":
			rest = i
			if opts[i]["rest"].get("kind", "") == "SHOP" and _shopped < shops and int(run.state["coin"]) >= int(content.shop["mark_price"]) + int(run.state.get("bought", 0)) * int(content.shop.get("price_step", 0)):
				_shopped += 1
				run.choose(i)
				return
			continue
		var a := _asks(opts[i]) - (1000.0 if door == "hard" and opts[i]["kind"] == "elite" else 0.0)
		if a < least:
			least = a
			best = i
	if policy == "shut" and rest >= 0:
		best = rest
	if policy == "wise" and rest >= 0 and least > 5.0 + 0.35 * (run.state["deck"].size() - 10) + 0.9 * run.state["marks"].size():
		best = rest
	run.choose(best)


func _score(f: Dictionary) -> float:
	var s: Dictionary = rules.simulate(run.run_ctx(), f)
	var need := float(int(f["max"]) - int(f["hp"]))
	var v := minf(float(s["applied"]), need) + float(s["bank"]) * 0.15 + (30.0 if float(s["applied"]) >= need else 0.0)
	for c in f["cross"]:
		v += float(c.get("draw", 0)) * 1.4 + float(c.get("turn", 0)) * 3.5 + float(c.get("coin", 0)) * 0.1
	return v


func _fight() -> void:
	var guard := 0
	while run.state["res"].is_empty() and guard < 40:
		guard += 1
		var laid := 0
		while laid < 14:
			var uid := _next()
			if uid == "": break
			run.lay_card(uid)
			laid += 1
		run.resolve_read(rules.simulate(run.run_ctx(), run.state["f"]))


## The first card of the best sentence this hand can make from here.
func _next() -> String:
	var f: Dictionary = run.state["f"]
	var base := _score(f)
	var beam: Array = [{"cross": f["cross"], "left": f["hand"], "energy": int(f["energy"]), "v": base, "first": ""}]
	var best := {"v": base + 0.01, "first": ""}
	var probe := f.duplicate()
	for depth in 6:
		# A BEGINNER LAYS ONE CARD AT A TIME, but can read the rule in front of them:
		# where a first card is worth nothing by itself (Aries, Leo), they lay the next
		# ones too. Without this they sat there with a full hand and said nothing, and
		# every figure about beginners was a figure about two signs.
		if policy == "greedy" and depth > 0 and (str(best["first"]) != "" or depth + f["cross"].size() >= 3):
			break
		var next: Array = []
		for b in beam:
			var tried := {}
			for c in b["left"]:
				if int(c.get("cost", 0)) > b["energy"] or tried.has(c["n"]): continue
				tried[c["n"]] = true
				probe["cross"] = b["cross"] + [c]
				var v := _score(probe)
				next.append({"cross": probe["cross"], "left": b["left"].filter(func(x): return x != c),
					"energy": b["energy"] - int(c.get("cost", 0)) + int(c.get("energy", 0)), "v": v,
					"first": b["first"] if b["first"] != "" else c["uid"]})
		if next.is_empty(): break
		next.sort_custom(func(a, b): return a["v"] > b["v"])
		beam = next.slice(0, WIDTH)
		if beam[0]["v"] > best["v"]:
			best = beam[0]
	return str(best["first"])
