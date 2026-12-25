extends "res://tools/bedroom_shots.gd"
## Pictures of the hallway and the living room: tools/rooms_shots.gd -- FOLDER [film]


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var pl: Player = game.player
	var fr: Friend = game.friend
	await wait(0.5)
	game.start(Friend.Mode.HUNTER)
	fr.enabled = false
	pl.active = false  # nothing in here may hurt the photographer
	if "film" in OS.get_cmdline_user_args():
		await _film(pl, fr)
	else:
		await _rooms(pl)
	quit()


func _count(what: String) -> void:
	print("%s: %d draws, %d k triangles" % [what, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0)])


func _rooms(pl: Player) -> void:
	var k := Kitchen.K
	pl.global_position = Vector3(24.5, 0.05, 40) * Vector3(k, 1, k)
	for s: Array in [["hall_from_door", Vector3(24, 34, 33.5), Vector3(28, 6, 80)], ["hall_from_front", Vector3(28, 34, 90), Vector3(26, 8, 48)],
			["hall_low", Vector3(24, 0.6, 38), Vector3(27, 7, 80)], ["hall_mat", Vector3(24, 0.6, 82), Vector3(28, 6, 92)],
			["hall_umbrella", Vector3(30.5, 0.7, 37.5), Vector3(34.6, 0.6, 45)], ["hall_table", Vector3(21.5, 15.6, 76), Vector3(18.8, 15.8, 68)],
			["hall_rack", Vector3(25, 1.0, 60), Vector3(18, 5, 51)]]:
		await shot(s[0], s[1] * k, s[2] * k)
		_count(s[0])
	game.kitchen.hall.umbrella = Hall.OPEN
	await wait(0.5)
	await shot("hall_open_umbrella", Vector3(25, 3, 36) * k, Vector3(34, 4, 47) * k)
	pl.global_position = Vector3(60, 0.05, 55) * Vector3(k, 1, k)
	game.kitchen.living.lounge.light_candle()
	for s: Array in [["living_from_door", Vector3(43, 34, 62), Vector3(90, 5, 64)], ["living_from_window", Vector3(106, 34, 40), Vector3(58, 5, 78)],
			["living_from_sofa", Vector3(76, 22, 88), Vector3(76, 10, 36)], ["living_low", Vector3(46, 0.6, 62), Vector3(80, 7, 70)],
			["living_plants", Vector3(94.6, 0.9, 71), Vector3(103, 2.0, 73)], ["living_record", Vector3(47.6, 13.4, 75), Vector3(44.6, 13, 81.5)],
			["living_chair", Vector3(93, 1.0, 45), Vector3(103, 7, 54)], ["living_table", Vector3(84.5, 7.7, 67.8), Vector3(76, 7.8, 62.6)],
			["living_heater", Vector3(54, 0.8, 52), Vector3(43, 4, 46)], ["living_speaker", Vector3(94.5, 0.7, 47), Vector3(97.6, 2.4, 39)]]:
		await shot(s[0], s[1] * k, s[2] * k)
		_count(s[0])


func _film(pl: Player, fr: Friend) -> void:
	var k := Kitchen.K
	pl.global_position = Vector3(60, 0.05, 50) * Vector3(k, 1, k)
	fr._place_at(Vector3(56, 0, 58) * k, 0.0)
	fr.reset(Friend.Mode.CLUELESS)
	fr._place_at(Vector3(56, 0, 58) * k, 0.0)
	fr.film = true
	var sofa: Sofa = game.kitchen.living.sofa
	for i in 72 * 30:
		await physics_frame
		if sofa.phase == Sofa.Phase.SITTING and absf(sofa._t - 0.9) < 0.01:
			await still("film_sit", Vector3(94, 22, 66) * k, Vector3(70, 10, 80) * k)
		if sofa.phase == Sofa.Phase.WATCHING:
			break
	await wait(4.0)
	await still("film_feet_down", Vector3(94, 22, 62) * k, Vector3(70, 9, 78) * k)
	await wait(5.5)
	await still("film_feet_up", Vector3(92, 22, 56) * k, Vector3(70, 9, 76) * k)
	await still("film_heels", Vector3(76, 7.7, 61) * k, Vector3(69.5, 9.5, 68) * k)
	await still("film_from_rug", Vector3(80, 0.6, 52) * k, Vector3(71, 11, 78) * k)
