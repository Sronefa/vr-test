extends "res://tools/her_shots.gd"
## Pictures of the last ending and the heavy scenes: tools/ending_shots.gd -- FOLDER kafka? PART@TIME[:YAW,PITCH] ...
## PART is a variant of "insole" from the ActionList, TIME is in seconds after it has begun.


func _run() -> void:
	load("res://scripts/game.gd").SETTINGS = "user://ending_shots.cfg"
	Character.chosen = "kafka" if "kafka" in OS.get_cmdline_user_args() else "evelyn"
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await wait(0.3)
	var was := ""
	var now := 0.0
	for shot in OS.get_cmdline_user_args().slice(1):
		if "@" not in shot:
			continue
		var what := shot.get_slice("@", 0)
		var rest := shot.get_slice("@", 1)
		var at := float(rest.get_slice(":", 0))
		if what != was or at < now:
			if what.begins_with("+"):
				game.rehearse(what.trim_prefix("+").get_slice("/", 0), what.get_slice("/", 1) if "/" in what else "")
			else:
				game.rehearse("insole", what)
			was = what
			now = 0.0
		# Nothing is drawn while it waits; needs --fixed-fps.
		RenderingServer.render_loop_enabled = false
		await wait(maxf(0.0, at - now - 0.15))
		RenderingServer.render_loop_enabled = true
		await wait(minf(0.15, at - now))
		now = at
		var way := Vector2(0, 30)
		if ":" in rest:
			var w := rest.get_slice(":", 1)
			way = Vector2(float(w.get_slice(",", 0)), float(w.get_slice(",", 1)))
		var e: Enthralled = game._enthralled
		print("SHOT ", shot, " ", "%s %.1f n %d steps %s" % [e._now, e._t, e._n, e._steps] if e != null else str(game.captivity.act if game.captivity != null else "-"), " eye room %.2f" % game.friend.body.eye_room(game.player.eyes()), " fx %s" % [game.player.fx._narrow])
		if "out" in shot.get_slice(":", 2):
			var p: Vector3 = game.player.head()
			await close(shot.replace("@", "_").replace(":", "_").replace("/", "-"), p + Vector3(-3.5, 1.0, 1.0) if "near" in shot else p + Vector3(-9, 7, 10), p, 60.0)
		else:
			await mine(shot.replace("@", "_").replace(":", "_").replace("/", "-").replace(",", "_"), way)
	quit()
