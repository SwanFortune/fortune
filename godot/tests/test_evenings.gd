## AN EVENING IS WORTH SITTING DOWN TO.
##   godot --headless --path godot -s tests/test_evenings.gd
##
## tests/test_balance.gd asks whether the readers are fair to each other, one
## fight at a time. This asks whether the GAME is any contest, over whole
## evenings, because one caller leaving as they came is the end of the run and
## nothing that prices a single fight can see that. When it was first asked, a
## player who planned a sentence finished nineteen evenings in twenty with two
## readings in three to spare, and two of every three defeats, at any skill, came
## from one sign.
##
## The evenings are seeded, so this is the same evenings every time: it moves when
## the game does and not otherwise.
extends "res://tests/harness.gd"

const Player := preload("res://tests/evening_player.gd")
const EVENINGS := 39      # three for each of the thirteen readers
## The one who plans is held to a band, and on thirty-nine evenings the same game read
## 90% where a hundred and fifty-six said 78%.
const PLANNED := 117

var _planner: Array = []
var _beginner: Array = []
var _shut: Array = []
var _hard: Array = []
var _top: Array = []


func setup() -> void:
	root.get_node("Content").reload()
	var player := Player.new(root)
	# Everybody here goes to the apothecary when they can pay for a mark, four times at
	# most. Somebody who never goes finishes 42% where this one finishes 63%.
	player.shops = 4
	for i in PLANNED:
		_planner.append(player.play("evening-%d" % i, 0, "", i))
	player.door = "hard"
	for i in PLANNED:
		_hard.append(player.play("evening-%d" % i, 0, "", i))
	player.door = "easy"
	for i in EVENINGS:
		_top.append(player.play("evening-%d" % i, 5, "", i))
	player.policy = "shut"
	for i in EVENINGS:
		_shut.append(player.play("evening-%d" % i, 0, "", i))
	player.policy = "greedy"
	for i in EVENINGS:
		_beginner.append(player.play("evening-%d" % i, 0, "", i))


func _finished(rows: Array) -> float:
	return float(rows.filter(func(r): return r["done"]).size()) / rows.size()


func _test_a_good_player_can_lose_and_a_beginner_can_win() -> void:
	var good := _finished(_planner)
	var new := _finished(_beginner)
	print("--- a player who plans finishes %.0f%% of evenings, a beginner %.0f%% ---" % [good * 100.0, new * 100.0])
	check(good >= 0.45, "a player who plans every sentence finishes only %.0f%% of evenings — that is luck, not a game" % (good * 100.0))
	check(good <= 0.82, "a player who plans every sentence finishes %.0f%% of evenings — once learned, it asks nothing" % (good * 100.0))
	check(new >= 0.08, "a beginner finishes %.0f%% of evenings — nobody would come back" % (new * 100.0))
	check(good - new >= 0.15, "planning wins %.0f%% and not planning %.0f%% — the order cards are said in hardly matters" % [good * 100.0, new * 100.0])
	done()


## OPENING THE DOOR IS THE GAME. Somebody who takes every hour off they are offered must
## not do better than somebody who receives people: they used to, by a long way.
func _test_never_opening_is_not_the_best_way() -> void:
	var shut := _finished(_shut)
	print("--- one who takes every break finishes %.0f%% ---" % (shut * 100.0))
	check(shut <= _finished(_planner), "taking every break finishes %.0f%% of evenings, receiving people %.0f%%" % [shut * 100.0, _finished(_planner) * 100.0])
	done()


## WHO TO LET IN IS A QUESTION. A difficult caller leaves a ring, and while they asked a
## third more than anybody else the answer was always yes: 84% of evenings against 65%.
## It is 69 against 62 now, over 390. These evenings are seeded and say 68 and 57; with the
## old price they say 91 and 75, which is what the two lines below are set to tell apart.
func _test_the_difficult_one_is_not_always_the_answer() -> void:
	var hard := _finished(_hard)
	print("--- one who always lets the difficult one in finishes %.0f%% ---" % (hard * 100.0))
	check(hard <= 0.82 and hard <= _finished(_planner) + 0.14, "always the difficult caller finishes %.0f%% of evenings, the easiest %.0f%%" % [hard * 100.0, _finished(_planner) * 100.0])
	check(hard >= _finished(_planner) - 0.18, "a difficult caller is a trap: %.0f%% of evenings, the easiest %.0f%%" % [hard * 100.0, _finished(_planner) * 100.0])
	done()


## The top of the ladder is harder than the bottom, and still somewhere to get to.
func _test_the_top_of_the_ladder() -> void:
	var top := _finished(_top)
	print("--- on the hardest week a player who plans finishes %.0f%% ---" % (top * 100.0))
	check(top <= _finished(_planner) - 0.1, "the hardest week finishes %.0f%% of evenings, an ordinary one %.0f%%" % [top * 100.0, _finished(_planner) * 100.0])
	check(top >= 0.08, "the hardest week finishes %.0f%% of evenings" % (top * 100.0))
	done()


## The example pack is read whenever the game runs from its source, and these evenings are
## about the game a player is given.
func _test_these_are_evenings_of_the_game_itself() -> void:
	for c in root.get_node("Content").all_cards():
		check(str(c.get("_pack", "")) == "parlour.base", "%s is from %s, and was in the rewards" % [c["n"], c.get("_pack", "")])
	done()


## The first night is where the game is learned, and must not be where it ends.
func _test_the_first_night_lets_you_learn() -> void:
	var early := _beginner.filter(func(r): return not r["done"] and int(r["night"]) == 0).size()
	check(float(early) / EVENINGS <= 0.25, "%d of %d beginners never saw the second night" % [early, EVENINGS])
	done()


func _test_no_one_sign_ends_every_evening() -> void:
	var by := {}
	var lost := 0
	for r in _planner + _beginner:
		if r["done"]:
			continue
		lost += 1
		var sign := str(r["by"]).get_slice("/", 0)
		by[sign] = int(by.get(sign, 0)) + 1
	for sign in by:
		check(float(by[sign]) / maxi(1, lost) <= 0.45, "%s ends %d of the %d evenings that were lost" % [sign, by[sign], lost])
	print("--- ended by: %s ---" % by)
	done()
