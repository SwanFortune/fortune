## WHOLE EVENINGS, played by something that plans a sentence.
##   godot --headless --path godot -s tests/run_sim.gd -- [runs] [level=N] [reader=K] [policy=brave|wise|greedy] [door=hard] [shops=N] [from=I] [seed=S]
##
## tests/balance_sim.gd prices one fight at a time with the ten cards a run
## starts with, and that is not what a player meets. The deck grows and marks
## pile up while the callers get harder, and ONE of them leaving as they came is
## the end of the run — so the number that matters is how far an evening gets,
## and where it stops. This plays the real Run from the first pick to the last
## knock: rewards, the apothecary, the events, all of it.
##
## Who plays, and how: tests/evening_player.gd. `climb=a,b` and `wall=x` try another
## curve or thicker walls without touching the data.
extends SceneTree

const Player := preload("res://tests/evening_player.gd")


func _initialize() -> void:
	var content: Node = root.get_node("Content")
	await process_frame
	content.reload()
	var player := Player.new(root)
	var n := 40
	var from := 0
	var level := 0
	var reader := ""
	var tag := "r"
	for a in OS.get_cmdline_user_args():
		if a.is_valid_int(): n = int(a)
		elif a.begins_with("level="): level = int(a.substr(6))
		elif a.begins_with("reader="): reader = a.substr(7)
		elif a.begins_with("policy="): player.policy = a.substr(7)
		elif a.begins_with("door="): player.door = a.substr(5)
		elif a.begins_with("shops="): player.shops = int(a.substr(6))
		elif a.begins_with("from="): from = int(a.substr(5))
		elif a.begins_with("seed="): tag = a.substr(5)
		elif a.begins_with("climb="):
			var c := a.substr(6).split(",")
			content.fx["evening"] = {"per_knock": float(c[0]), "bend": float(c[1])}
		elif a.begins_with("wall="):
			for k in content.denial_shield: content.denial_shield[k] = float(content.denial_shield[k]) * float(a.substr(5))
	var rows: Array = []
	for i in range(from, from + n):
		rows.append(player.play("%s-%d" % [tag, i], level, reader, i))
	# One line of JSON a run, so several of these can be started side by side and
	# added up.
	for r in rows:
		print("RUN ", JSON.stringify(r))
	quit()
