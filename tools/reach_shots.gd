extends "res://tools/bedroom_shots.gd"
## Pictures of her taking you off the furniture: tools/reach_shots.gd -- FOLDER [PLACE]


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var pl: Player = game.player
	var fr: Friend = game.friend
	var k := Kitchen.K
	await wait(0.5)
	for spot: Array in [["coffee_table", Vector3(74, 7, 65)], ["counter_back", Vector3(-10, 18, -27)],
			["kitchen_table", Vector3(12, 15, 13)], ["bed_edge", Vector3(-24, 10, 75)]]:
		var args := OS.get_cmdline_user_args()
		if args.size() > 1 and args[1] != spot[0]:
			continue
		game.to_menu()
		await wait(0.1)
		RenderingServer.render_loop_enabled = false  # drawing the hunt takes minutes
		game.start(Friend.Mode.HUNTER)
		fr.traits = Friend.PLAIN
		var at: Vector3 = spot[1] * k + Vector3(0, 0.3, 0)
		pl.put(at, 0.0)
		fr.stage(Vector3(32, 0, 22) * k, Vector3(40, 0, 22) * k, 0.0)
		var near: Vector2i = game.kitchen._nearest_free(at)
		fr._place_at(Vector3(near.x, 0, near.y) * Kitchen.CELL, 0.0)
		fr._set_state(Friend.State.ROUTINE)
		fr.knows = true
		fr.enabled = true
		for i in 72 * 25:
			fr.suspicion.see(1.0, pl.global_position, 5.0)
			await physics_frame
			if fr.state == Friend.State.GRAB:
				break
		fr.enabled = false
		var ahead := ((at - fr.body.ground) * Vector3(1, 0, 1)).normalized()
		var side := ahead.cross(Vector3.UP)
		var mid := fr.body.ground + ahead * 5.0 * k + Vector3(0, 11, 0) * k
		print("%s bend %.2f squat %.1f lunge %.1f" % [spot[0], fr.body.bend, fr.body.squat, fr.body.lunge])
		RenderingServer.render_loop_enabled = true
		await still(spot[0] + "_right", mid + (side * 20.0 - ahead * 10.0 + Vector3(0, 14, 0)) * k, mid)
		await still(spot[0] + "_left", mid + (side * -20.0 - ahead * 10.0 + Vector3(0, 14, 0)) * k, mid)
	quit()
