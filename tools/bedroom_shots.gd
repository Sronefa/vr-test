extends "res://tools/shots.gd"
## Pictures of the bedroom, or of a night in it: tools/bedroom_shots.gd -- FOLDER [night]


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var pl: Player = game.player
	var fr: Friend = game.friend
	var k := Kitchen.K
	await wait(0.5)
	game.start(Friend.Mode.HUNTER)
	fr.enabled = false
	pl.active = false  # nothing in here may hurt the photographer
	var bed: Bed = game.kitchen.bedroom.bed
	pl.global_position = Vector3(-24, 0.05, 37) * Vector3(k, 1, k)
	if "night" in OS.get_cmdline_user_args():
		await _night(pl, fr, bed)
	else:
		await _room()
	quit()


func _room() -> void:
	var k := Kitchen.K
	await shot("room_from_door", Vector3(-19, 34, 33.5) * k, Vector3(-26, 6, 74) * k)
	await shot("room_from_bed", Vector3(-40, 34, 88) * k, Vector3(2, 8, 46) * k)
	await shot("room_east", Vector3(-34, 24, 60) * k, Vector3(14, 12, 62) * k)
	await shot("room_west", Vector3(-12, 26, 46) * k, Vector3(-58, 12, 62) * k)
	await shot("low_door", Vector3(-20, 0.6, 36) * k, Vector3(-28, 8, 74) * k)
	await shot("tacks", Vector3(-3.5, 0.9, 61) * k, Vector3(3, 0.4, 56.5) * k)
	await shot("trap", Vector3(-26.5, 0.9, 64.8) * k, Vector3(-30, 0.2, 67) * k)
	await shot("fan", Vector3(-46, 0.9, 47.5) * k, Vector3(-52, 4.6, 58) * k)
	await shot("cable", Vector3(1, 1.2, 80) * k, Vector3(-8, 5.5, 85) * k)
	await shot("tower", Vector3(-47, 1.0, 66) * k, Vector3(-51, 5.4, 75) * k)
	await shot("vanity", Vector3(3.4, 15.7, 51.6) * k, Vector3(11, 17, 42) * k)


func _night(pl: Player, fr: Friend, bed: Bed) -> void:
	var k := Kitchen.K
	fr._place_at(Vector3(-9, 0, 62) * k, 0.0)
	fr.enabled = true
	game.clock = 0.82 * Needs.DAY
	fr._go_to_bed()
	fr.sleepy = false
	pl.global_position = Vector3(-24, 0.05, 37) * Vector3(k, 1, k)
	var last := -1
	RenderingServer.render_loop_enabled = false
	for i in 72 * 40:
		await physics_frame
		if bed.phase != last:
			last = bed.phase
			print("phase %d after %.1f s" % [last, i / 72.0])
		if bed.phase == Bed.Phase.SITTING and absf(bed._t - 1.5) < 0.01:
			await still("night_sit", Vector3(2, 19, 56) * k, Vector3(-20, 9, 72) * k)
		if bed.phase == Bed.Phase.DOWN and absf(bed._t - 1.2) < 0.01:
			await still("night_down", Vector3(2, 20, 56) * k, Vector3(-20, 9, 72) * k)
		if bed.asleep():
			break
	RenderingServer.render_loop_enabled = true
	await wait(1.5)
	await still("night_side", Vector3(-4, 26, 58) * k, Vector3(-24, 10, 76) * k)
	await still("night_face", Vector3(-8.0, 10.6, 80.2) * k, Vector3(-19, 13, 82.5) * k)
	await still("night_mattress", Vector3(-17.5, 11.6, 56) * k, Vector3(-24, 13, 80) * k)
	for to in [1, 0]:
		bed._turn_to(to)
		await wait(0.7)
		await still("night_turn%d" % to, Vector3(-4, 26, 58) * k, Vector3(-28, 10, 76) * k)
		await wait(2.0)
		await still("night_stop%d" % to, Vector3(-4, 26, 58) * k, Vector3(-28, 10, 76) * k)
	bed._turn_to(2)
	await wait(2.5)
	bed.ringing = 3.0
	await wait(0.95)
	await still("night_reach", Vector3(-3, 16, 74) * k, Vector3(-15, 13, 82) * k)
	await wait(0.35)
	await still("night_slam", Vector3(-3, 16, 74) * k, Vector3(-15, 13, 82) * k)


## Nothing is drawn while time passes, which makes this many times faster.
func wait(seconds: float) -> void:
	RenderingServer.render_loop_enabled = false
	await super(seconds)
	RenderingServer.render_loop_enabled = true


func still(file: String, from: Vector3, at: Vector3) -> void:
	var drawing := RenderingServer.render_loop_enabled
	RenderingServer.render_loop_enabled = true
	paused = true
	await shot(file, from, at)
	paused = false
	await physics_frame
	await physics_frame
	RenderingServer.render_loop_enabled = drawing
